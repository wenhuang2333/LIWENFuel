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
  imported_funcs : Int
}

///|
/// 新建规划器。
pub fn Planner::new(cost : @cost.CostModel, imported_funcs : Int) -> Planner {
  { cost, imported_funcs }
}

///|
/// 一个分段。
pub struct Segment {
  /// 分段起点在原函数体中的指令下标
  start_index : Int
  /// 分段的指令条数
  length : Int
  /// 分段成本（静态成本之和）
  cost : Int
  /// 分段起点在原函数体中的字节偏移
  offset : Int
  /// 该分段是否含循环头（用于 lazy 策略的检查点判定）
  is_loop_head : Bool
  /// 该分段是否位于函数入口
  is_entry : Bool
}

///|
/// 一个函数的分段计划。
pub struct FuncPlan {
  /// 函数索引
  func_index : Int
  /// 各分段的计量点
  segments : Array[Segment]
  /// 最大分段成本（eager 策略的超支上界，LFS-1 §4.4.2）
  max_segment_cost : Int
  /// 动态指令站点数量
  dynamic_sites : Array[(Int, Int)]
}

///|
/// 规划一个函数的分段。
pub fn Planner::plan_func(self : Planner, func_index : Int, body : @wasm.FuncBody) -> FuncPlan {
  let tree = build_tree(body.instrs) catch {
    _ => return { func_index, segments: [], max_segment_cost: 0, dynamic_sites: [] }
  }
  let ctx = PlanCtx::{
    cost: self.cost,
    imported_funcs: self.imported_funcs,
    segments: [],
    dynamic_sites: [],
    max_segment_cost: 0,
  }
  plan_seq(ctx, tree, 0, true)
  let dyn_sites = []
  for s in ctx.dynamic_sites {
    dyn_sites.push(s)
  }
  {
    func_index,
    segments: ctx.segments,
    max_segment_cost: ctx.max_segment_cost,
    dynamic_sites: dyn_sites,
  }
}

///|
/// 规划过程中的可变状态。
priv struct PlanCtx {
  cost : @cost.CostModel
  imported_funcs : Int
  segments : Array[Segment]
  dynamic_sites : Array[(Int, Int)]
  mut max_segment_cost : Int
}

///|
/// 递归切分一段序列，并把首个分段标记为环头（若 `mark_head`）。
fn plan_seq_marked(
  ctx : PlanCtx,
  items : Array[Tree],
  base_index : Int,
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
    }
  }
}

///|
/// 递归切分一段序列（DOC-06 §6.2 的 `plan_seq`）。
fn plan_seq(ctx : PlanCtx, items : Array[Tree], base_index : Int, is_entry : Bool) -> Unit {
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
  start_index : Int
  mut length : Int
  mut cost : Int
  mut offset : Int
  is_loop_head : Bool
  is_entry : Bool
  mut closed : Bool
}

///|
/// 新建分段。
fn SegState::new(start_index : Int, is_entry : Bool) -> SegState {
  { start_index, length: 0, cost: 0, offset: -1, is_loop_head: false, is_entry, closed: false }
}

///|
/// 把一条指令加入分段。
fn SegState::add(self : SegState, ctx : PlanCtx, instr : @wasm.Instr) -> Unit {
  if self.length == 0 {
    self.offset = instr.offset
  }
  self.length = self.length + 1
  self.cost = self.cost + instr_cost(ctx, instr)
}

///|
/// 关闭分段；若成本 > 0 则登记计量点（R6）。
fn SegState::close(self : SegState, ctx : PlanCtx) -> Unit {
  if self.closed {
    return
  }
  self.closed = true
  if self.cost > 0 {
    ctx.segments.push({
      start_index: self.start_index,
      length: self.length,
      cost: self.cost,
      offset: self.offset,
      is_loop_head: self.is_loop_head,
      is_entry: self.is_entry,
    })
    if self.cost > ctx.max_segment_cost {
      ctx.max_segment_cost = self.cost
    }
  }
}

///|
/// 指令的静态成本。`call` 指向导入函数时用固定权重（LFS-1 §4.5）。
fn instr_cost(ctx : PlanCtx, instr : @wasm.Instr) -> Int {
  if instr.opcode == 0x10 {
    match instr.imm {
      @wasm.Imm::Idx(idx) => {
        if idx < ctx.imported_funcs {
          ctx.cost.import_call_cost
        } else {
          ctx.cost.cost_of(0x10)
        }
      }
      _ => ctx.cost.cost_of(0x10)
    }
  } else {
    ctx.cost.cost_of(instr.opcode)
  }
}

///|
/// 指令是否终结当前分段。
fn is_terminator(instr : @wasm.Instr) -> Bool {
  match instr.opcode {
    0x0C | 0x0D | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 | 0x04 | 0x05 | 0x0B => true
    _ => false
  }
}

///|
/// 指令是否是无条件转移（其后为死区）。
fn is_unconditional(instr : @wasm.Instr) -> Bool {
  match instr.opcode {
    0x0C | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 => true
    _ => false
  }
}

///|
/// 指令是否是动态成本指令。
fn is_dynamic_instr(instr : @wasm.Instr) -> Bool {
  match instr.opcode {
    0x40 | 0xFC08 | 0xFC0A | 0xFC0B | 0xFC0C | 0xFC0E | 0xFC0F | 0xFC11 => true
    _ => false
  }
}

///|
/// 数一棵树包含的指令条数。
fn count_instrs(items : Array[Tree]) -> Int {
  let mut n = 0
  for it in items {
    match it {
      Tree::Plain(_) => n = n + 1
      Tree::End(_) => n = n + 1
      // block/loop/if 本身 + 分支体 + 其 `end`（`end` 不进树，但占平铺位置）
      Tree::Block(_, body) => n = n + 2 + count_instrs(body)
      Tree::If(_, then_body, else_body) => {
        n = n + 2 + count_instrs(then_body) + count_instrs(else_body)
        // 含 else 时 `else` 已在 then_body 末尾计入；`end` 已由 +2 计入
      }
    }
  }
  n
}
