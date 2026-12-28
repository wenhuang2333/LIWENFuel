///|
/// 分段规划（LFS-1 §4.4.1，FR-04）。
///
/// 分段规则：
/// - **R1** 函数体起点开启一个分段。
/// - **R2** `br`、`br_if`、`br_table`、`return`、`return_call*`、`unreachable`、
///   `if`、`else`、`end` 是终结指令，属于当前分段且是其最后一条；其后开启新分段。
/// - **R3** `block`、`loop` 属于当前分段，其后开启新分段。
/// - **R4** 无条件转移之后到匹配的 `else`/`end` 之间是死区，不放置计量，成本视为 0。
/// - **R5** 分段成本 = 段内全部指令静态成本之和。
/// - **R6** 成本为 0 的分段不放置计量点。
pub struct Planner {
  cost : @cost.CostModel
  /// 导入函数数量；`call` 指向导入函数时用固定权重
  imported_funcs : Int32
}

///|
/// 新建规划器。
pub fn Planner::new(cost : @cost.CostModel, imported_funcs : Int32) -> Planner {
  { cost, imported_funcs, }
}

///|
/// 一个分段。
pub struct Segment {
  /// 分段起点在原函数体中的指令下标
  start_index : Int32
  /// 分段的指令条数
  length : Int32
  /// 分段成本（静态成本之和）
  cost : Int32
  /// 分段起点在原模块中的零起点字节偏移
  offset : Int32
  /// 该分段是否含循环头（用于 lazy 策略的检查点判定）
  is_loop_head : Bool
  /// 该分段是否位于函数入口
  is_entry : Bool
  /// 命中该分段的最后一条 `call` 的目标索引（无调用为 -1）。
  /// 用于判断入口检查是否足以覆盖函数体内全部调用（LFS-1 §4.4.2）。
  call_target : Int32
}

///|
/// 一个函数的分段计划。
pub struct FuncPlan {
  /// 函数索引
  func_index : Int32
  /// 各分段的计量点
  segments : Array[Segment]
  /// 最大分段成本（strict 策略的超支上界，LFS-1 §4.4.2）
  max_segment_cost : Int32
  /// 动态指令站点数量
  dynamic_sites : Array[(Int32, Int32)]
  /// 是否含有“无法静态限定成本”的动态指令。
  /// 只要出现，bounded-lazy 就无法给出可证明的超额上界，必须拒绝或退化为 strict。
  dynamic_unbounded : Bool
  /// 按真实控制流路径算出的 bounded-lazy 超额上界；
  /// 无法证明（含非检查点回路或结构无法解析）为 -1。
  overrun : Int32
}

///|
/// 分段是否为检查点（LFS-1 §4.4.2）。
///
/// 检查点集合（strict 与 bounded-lazy 共用）：环头、函数入口，
/// 以及含内部调用（`call_target >= 0`）的分段——任何 `call` 之前先检查。
/// 入口分段在任何直线/分支结构下都最先执行，入口检查覆盖了“函数内全部调用”
/// 与“函数返回前”的边界，因此不需要在 Return/End 额外放检查。
pub fn Segment::is_check_point(self : Segment) -> Bool {
  self.is_loop_head || self.is_entry || self.call_target >= 0
}

///|
/// 动态指令中成本无法静态限定的那些（依赖运行期数据）。
///
/// `table.grow` / `table.fill` 不在此列：cost-v1 给它们是常数 100，
/// 常数成本并入分段预扣费，因此静态可限定，bounded-lazy 也能证明其超额上界。
fn is_unbounded_dynamic(opcode : Int32) -> Bool {
  match opcode {
    0x40 | 0xFC08 | 0xFC0A | 0xFC0B | 0xFC0C | 0xFC0E => true
    _ => false
  }
}

///|
/// 一个函数的 bounded-lazy 超额上界（LFS-1 §4.4.2）。
///
/// 检查点把函数体切成若干块；燃料恰在块内耗尽时，块内剩余指令仍会执行，
/// 因此块内累计成本就是该函数的最大可能超额。取**所有真实可执行路径**上
/// 各块的最大值即 `max_overrun_fuel`：任一检查点处剩余燃料 ≥ 0，其后未检查的
/// 累计成本不超过它。路径级计算在 `overrun_path.mbt`；线性表在遇到被跳过的
/// 检查点时会错误重置，因此不能直接用。
///
/// 含无法静态限定的动态指令、或存在非检查点回路而无法证明时返回 -1
/// （调用方必须拒绝或退化为 strict）。
pub fn FuncPlan::max_overrun_fuel(self : FuncPlan) -> Int32 {
  if self.dynamic_unbounded {
    return -1
  }
  self.overrun
}

///|
/// 规划一个函数的分段。
pub fn Planner::plan_func(
  self : Planner,
  func_index : Int32,
  body : @wasm.FuncBody,
) -> FuncPlan {
  let tree = build_tree(body.instrs) catch {
    _ =>
      return {
        func_index,
        segments: [],
        max_segment_cost: 0,
        dynamic_sites: [],
        dynamic_unbounded: false,
        overrun: -1,
      }
  }
  let ctx = PlanCtx::{
    cost: self.cost,
    imported_funcs: self.imported_funcs,
    segments: [],
    dynamic_sites: [],
    max_segment_cost: 0,
    cost_overflow: false,
  }
  plan_seq(ctx, tree, 0, true)
  let dyn_sites = []
  for s in ctx.dynamic_sites {
    dyn_sites.push(s)
  }
  let mut dyn_unbounded = false
  for (_, opcode) in dyn_sites {
    if is_unbounded_dynamic(opcode) {
      dyn_unbounded = true
    }
  }
  // 路径级超额上界必须用完整的平铺指令流解析分支目标；
  // 无动态指令且未溢出时才有必要算（否则调用方会直接拒绝）。
  let overrun = if dyn_unbounded || ctx.cost_overflow {
    -1
  } else {
    max_overrun_paths(body.instrs, ctx.segments)
  }
  {
    func_index,
    segments: ctx.segments,
    max_segment_cost: if ctx.cost_overflow {
      -1
    } else {
      ctx.max_segment_cost
    },
    dynamic_sites: dyn_sites,
    dynamic_unbounded: dyn_unbounded,
    overrun,
  }
}

///|
/// 规划过程中的可变状态。
priv struct PlanCtx {
  cost : @cost.CostModel
  imported_funcs : Int32
  segments : Array[Segment]
  dynamic_sites : Array[(Int32, Int32)]
  mut max_segment_cost : Int32
  mut cost_overflow : Bool
}

///|
/// 递归切分一段序列，并把首个分段标记为环头（若 `mark_head`）。
fn plan_seq_marked(
  ctx : PlanCtx,
  items : Array[Tree],
  base_index : Int32,
  is_entry : Bool,
  mark_head : Bool,
) -> Unit {
  let before = ctx.segments.length()
  plan_seq(ctx, items, base_index, is_entry)
  if mark_head && ctx.segments.length() > before {
    ctx.segments[before] = {
      start_index: ctx.segments[before].start_index,
      length: ctx.segments[before].length,
      cost: ctx.segments[before].cost,
      offset: ctx.segments[before].offset,
      is_loop_head: true,
      is_entry: ctx.segments[before].is_entry,
      call_target: ctx.segments[before].call_target,
    }
  }
}

///|
/// 递归切分一段序列（DOC-06 §6.2 的 `plan_seq`）。
fn plan_seq(
  ctx : PlanCtx,
  items : Array[Tree],
  base_index : Int32,
  is_entry : Bool,
) -> Unit {
  let mut seg = SegState::new(base_index, is_entry)
  let mut idx = base_index
  let mut i = 0
  while i < items.length() {
    match items[i] {
      Tree::Plain(instr) => {
        if is_dynamic_instr(instr) {
          ctx.dynamic_sites.push((idx, instr.opcode))
        }
        seg.add(ctx, instr)
        idx = idx + 1
        if is_terminator(instr) {
          // R2：终结指令后开启新分段
          seg.close(ctx)
          seg = SegState::new(idx, false)
        }
        if is_unconditional(instr) {
          // R4：其余元素为死区，跳过到序列末尾
          i = items.length()
          continue
        }
      }
      Tree::Block(instr, body) => {
        // R3：block / loop 属于当前分段，其后开启新分段。
        // `end` 不进入树，但占据一个平铺指令位置，索引必须跳过它，
        // 否则 `start_index` 会与验证器的线扫结果错位。
        seg.add(ctx, instr)
        idx = idx + 1
        seg.close(ctx)
        // 循环体起点是环头：lazy 策略必须在此放置检查点（LFS-1 §4.4.2）。
        let head = instr.opcode == 0x03
        plan_seq_marked(ctx, body, idx, false, head)
        // +1：本层 block/loop 自己的 `end`
        idx = idx + count_instrs(body) + 1
        seg = SegState::new(idx, false)
      }
      Tree::If(instr, then_body, else_body) => {
        // R2：if 是终结指令，属于当前分段。
        // then 序列的末项是 `else`（已计入 then_body），`end` 不进树但占位置。
        seg.add(ctx, instr)
        idx = idx + 1
        seg.close(ctx)
        plan_seq(ctx, then_body, idx, false)
        idx = idx + count_instrs(then_body)
        if else_body.length() > 0 {
          plan_seq(ctx, else_body, idx, false)
          idx = idx + count_instrs(else_body)
        }
        // +1：本层 if 自己的 `end`
        idx = idx + 1
        seg = SegState::new(idx, false)
      }
      Tree::End(instr) => {
        // R2：end 是终结指令
        seg.add(ctx, instr)
        idx = idx + 1
        seg.close(ctx)
        seg = SegState::new(idx, false)
      }
    }
    i = i + 1
  }
  seg.close(ctx)
}

///|
/// 正在构造中的分段。
priv struct SegState {
  start_index : Int32
  mut length : Int32
  mut cost : Int64
  mut offset : Int32
  is_loop_head : Bool
  is_entry : Bool
  mut closed : Bool
  /// 本段内最后一条 `call` 的目标索引（间接/引用调用记 0 以触发检查点；无调用为 -1）
  mut call_target : Int32
}

///|
/// 新建分段。
fn SegState::new(start_index : Int32, is_entry : Bool) -> SegState {
  {
    start_index,
    length: 0,
    cost: 0L,
    offset: -1,
    is_loop_head: false,
    is_entry,
    closed: false,
    call_target: -1,
  }
}

///|
/// 把一条指令加入分段。
fn SegState::add(self : SegState, ctx : PlanCtx, instr : @wasm.Instr) -> Unit {
  if self.length == 0 {
    self.offset = instr.offset
  }
  self.length = self.length + 1
  let c = instr_cost(ctx, instr).to_int64()
  if c < 0L || self.cost > 2147483647L - c {
    ctx.cost_overflow = true
    self.cost = 2147483647L
  } else {
    self.cost = self.cost + c
  }
  // 记下段内最后一条调用指令；间接/引用调用同样必须先检查燃料（LFS-1 §4.4.2）。
  if instr.opcode == 0x10 || instr.opcode == 0x12 {
    match instr.imm {
      @wasm.Imm::Idx(t) => self.call_target = t
      _ => ()
    }
  } else if instr.opcode == 0x11 ||
    instr.opcode == 0x13 ||
    instr.opcode == 0x14 ||
    instr.opcode == 0x15 {
    if self.call_target < 0 {
      self.call_target = 0
    }
  }
}

///|
/// 关闭分段；若成本 > 0 则登记计量点（R6）。
fn SegState::close(self : SegState, ctx : PlanCtx) -> Unit {
  if self.closed {
    return
  }
  self.closed = true
  if self.cost > 0L {
    let seg_cost = if self.cost > 2147483647L {
      ctx.cost_overflow = true
      2147483647
    } else {
      self.cost.to_int()
    }
    ctx.segments.push({
      start_index: self.start_index,
      length: self.length,
      cost: seg_cost,
      offset: self.offset,
      is_loop_head: self.is_loop_head,
      is_entry: self.is_entry,
      call_target: self.call_target,
    })
    if seg_cost > ctx.max_segment_cost {
      ctx.max_segment_cost = seg_cost
    }
  }
}

///|
/// 指令的静态成本。`call` 指向导入函数时用固定权重（LFS-1 §4.5）。
///
/// 动态指令中成本为常数的那些（`table.grow` / `table.fill`，固定 100）
/// 由 `segment_cost` 并入分段成本：它们的值不依赖操作数，可以和静态成本一样
/// 在段首预扣。其余动态指令的静态部分为 0，真实成本由辅助函数在执行前计算。
fn instr_cost(ctx : PlanCtx, instr : @wasm.Instr) -> Int32 {
  if instr.opcode == 0x10 {
    match instr.imm {
      @wasm.Imm::Idx(idx) =>
        if idx < ctx.imported_funcs {
          ctx.cost.import_call_cost
        } else {
          ctx.cost.cost_of(0x10)
        }
      _ => ctx.cost.cost_of(0x10)
    }
  } else {
    ctx.cost.segment_cost(instr.opcode)
  }
}

///|
/// 指令是否终结当前分段。
fn is_terminator(instr : @wasm.Instr) -> Bool {
  match instr.opcode {
    0x0C
    | 0x0D
    | 0x0E
    | 0x0F
    | 0x12
    | 0x13
    | 0x15
    | 0x00
    | 0x04
    | 0x05
    | 0x0B
    | 0xD5
    | 0xD6 => true
    _ => false
  }
}

///|
/// 指令是否是无条件转移（其后为死区）。
fn is_unconditional(instr : @wasm.Instr) -> Bool {
  match instr.opcode {
    0x0C | 0x0E | 0x0F | 0x12 | 0x13 | 0x15 | 0x00 => true
    _ => false
  }
}

///|
/// 指令是否是动态成本指令（LFS-1 §4.6 K6）。
///
/// 这里包含 `table.grow` / `table.fill`：它们的成本虽然是常数，仍属 K6，
/// 因此 `--dynamic reject` 要拒绝它们、`flat_table_ops` 要统计它们。
/// 它们是否“有界”由 `is_unbounded_dynamic` 单独判断（常数即有界）。
fn is_dynamic_instr(instr : @wasm.Instr) -> Bool {
  match instr.opcode {
    0x40 | 0xFC08 | 0xFC0A | 0xFC0B | 0xFC0C | 0xFC0E | 0xFC0F | 0xFC11 => true
    _ => false
  }
}

///|
/// 数一棵树包含的指令条数。
fn count_instrs(items : Array[Tree]) -> Int32 {
  let mut n = 0
  for it in items {
    match it {
      Tree::Plain(_) => n = n + 1
      Tree::End(_) => n = n + 1
      // block/loop/if 本身 + 分支体 + 其 `end`（`end` 不进树，但占平铺位置）
      Tree::Block(_, body) => n = n + 2 + count_instrs(body)
      Tree::If(_, then_body, else_body) =>
        n = n + 2 + count_instrs(then_body) + count_instrs(else_body)
      // 含 else 时 `else` 已在 then_body 末尾计入；`end` 已由 +2 计入
    }
  }
  n
}
