///|
/// Pass 1：有界松弛无环区域计费合并（Doc 04 §2 Pass 1，定理 4.1）。
///
/// 本文件只做**规划**：从 `@cfg` 的区域树选出可合并区域，并给出每个计费点
/// 的位置与金额。真正的指令重写由 `src/instrument/instrument_v2.mbt` 完成，
/// 这样优化器不依赖插桩器的字节编码，验证器也不用重跑优化器（ADR-104）。
///
/// ## `CoalesceRegion` 下标约定（`src/verify_v2` 必须逐字一致）
///
/// 所有下标都指向 **pre-Fuel 函数体**（Pass 5 运行前的函数体，即 Pass 2–4
/// 重写后的 `M3`）。`end_idx` 一律**左闭右开**：
///
/// - `Block` / `IfThenElse` 区域：`[start_idx, end_idx)` 覆盖控制头、内部
///   指令与匹配的 `end`（`end_idx = node.end_idx + 1`）。因此这块切片是
///   一个自平衡的控制结构，验证器可以独立结构化扫描。
/// - `Loop` 区域：`[start_idx, end_idx)` 只覆盖循环体内部（不含 `loop`
///   头，也不含匹配的 `end`；`start_idx = node.start_idx + 1`,
///   `end_idx = node.end_idx`）。循环头必须保留独立检查点（T-Halt）。
///
/// 计费点放在 `start_idx` **之前**（即在该下标指令执行前预扣）。对 `if`
/// 区域而言这一点尤其关键：`if` 的两条分支都必经该预扣点，而把预扣点放在
/// `then` 分支内部会漏掉 `else` 路径。

///|
/// 一个 Fuel 计费点。
pub(all) struct FuelPoint {
  /// 在 pre-Fuel 函数体中的插入位置（在该指令之前）
  instr_idx : Int32
  /// 预扣金额
  cost : Int64
  /// 只检查、不扣费（BoundedLazy 的入口检查）
  is_check_only : Bool
  /// 只扣费、不检查（BoundedLazy 的普通计量点）
  is_charge_only : Bool
}

///|
/// 单函数的优化后 Fuel 计划。
pub(all) struct OptFuelPlan {
  /// 计费点，按 `instr_idx` 升序
  points : Array[FuelPoint]
  /// 本函数登记的可合并区域，按 `start_idx` 升序
  regions : Array[@cert.CoalesceRegion]
  /// 计划中的最大单点金额
  max_segment_cost : Int64
  /// BoundedLazy 的可证明超额上界；strict 为 0；无法证明为 -1
  max_overrun_fuel : Int64
  /// 未优化时（同一 pre-Fuel 函数体）LFS-1 基础计费点数量，用于统计对比
  base_charge_points : Int32
}

///|
/// 构造一条无立即数指令。
fn opt_op(opcode : Int32) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm: @wasm.Imm::None, offset: -1, }
}

///|
/// 构造一条 `block`。
fn opt_block_void() -> @wasm.Instr {
  {
    opcode: 0x02,
    name: "block",
    imm: @wasm.Imm::BlockType(b'\x40'),
    offset: -1,
  }
}

///|
/// 构造一条 `end`。
fn opt_end() -> @wasm.Instr {
  opt_op(0x0B)
}

///|
/// 与 LFS-1 分段器完全一致的指令成本函数（含导入调用固定权重）。
pub fn make_cost_fn(
  cm : @cost.CostModel,
  imported_funcs : Int32,
) -> (@wasm.Instr) -> Int64 {
  fn(instr : @wasm.Instr) -> Int64 {
    if instr.opcode == 0x10 {
      match instr.imm {
        @wasm.Imm::Idx(i) =>
          if i < imported_funcs {
            cm.import_call_cost.to_int64()
          } else {
            cm.cost_of(0x10).to_int64()
          }
        _ => cm.cost_of(0x10).to_int64()
      }
    } else {
      cm.segment_cost(instr.opcode).to_int64()
    }
  }
}

///|
/// 统计 `[lo, hi)` 内是否含控制分裂点。
///
/// 控制头、`else`、`end` 与任意终结/跳转指令都会让 LFS-1 切出新分段；
/// 只有至少一个分裂点，合并才真正减少计费点。
fn has_control_split(
  instrs : Array[@wasm.Instr],
  lo : Int32,
  hi : Int32,
) -> Bool {
  let mut i = lo
  while i < hi && i < instrs.length() {
    let op = instrs[i].opcode
    if op == 0x02 ||
      op == 0x03 ||
      op == 0x04 ||
      op == 0x05 ||
      op == 0x0B ||
      (op >= 0x0C && op <= 0x0F) ||
      op == 0x12 ||
      op == 0x13 ||
      op == 0x15 ||
      op == 0xD5 ||
      op == 0xD6 {
      return true
    }
    i = i + 1
  }
  false
}

///|
/// 取出 `[lo, hi)` 的指令切片。
fn slice_of(
  instrs : Array[@wasm.Instr],
  lo : Int32,
  hi : Int32,
) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  let mut i = lo
  while i < hi && i < instrs.length() {
    out.push(instrs[i])
    i = i + 1
  }
  out
}

///|
/// 对一段**自平衡**指令切片求最短 / 最长无环路径成本。
///
/// 做法：把切片包进一个合成 `block ... end`，再复用 `@cfg` 的极值递推。
/// 切片中的 `br 0` 语义上表示“结束本次迭代 / 跳出该切片”，合成 `block`
/// 正好为它提供标签；更外层的 `br k` 仍然作为出口，成本口径一致。
pub fn slice_minmax(
  slice : Array[@wasm.Instr],
  cost_fn : (@wasm.Instr) -> Int64,
) -> (Int64, Int64) {
  if slice.length() == 0 {
    return (0L, 0L)
  }
  let wrapped : Array[@wasm.Instr] = [opt_block_void()]
  for ins in slice {
    wrapped.push(ins)
  }
  wrapped.push(opt_end())
  wrapped.push(opt_end())
  let tree = @cfg.build_region_tree(wrapped)
  @cfg.compute_region_costs(tree, wrapped, cost_fn)
  let node = tree.nodes[1]
  // 合成 block 头的成本恒为 0（K0）。
  (node.static_min_cost, node.static_max_cost)
}

///|
/// 判断区域节点是否满足 Pass 1 的四条准入条件，并给出内部成本。
///
/// 返回 `Some((start_idx, end_idx, min_cost, max_cost))`；不满足返回 `None`。
fn coalesce_candidate(
  node : @cfg.RegionNode,
  instrs : Array[@wasm.Instr],
  cost_fn : (@wasm.Instr) -> Int64,
  max_coalesce_slack : Int64,
  max_segment_cost : Int64,
  strict_exact_trap : Bool,
) -> (Int32, Int32, Int64, Int64)? {
  match node.kind {
    @cfg.RegionKind::Block => ()
    @cfg.RegionKind::IfThenElse => ()
    _ => return None
  }
  // 条件 1：无环；条件 2：无动态指令 / 调用。
  if node.has_inner_loop || node.has_dynamic_op || node.has_call {
    return None
  }
  if node.static_max_cost < 0L || node.static_min_cost < 0L {
    return None
  }
  let end_idx = node.end_idx
  if end_idx < 0 || end_idx >= instrs.length() {
    return None
  }
  // 条件 3：松弛有界；条件 4：Trap 侧效应守恒。
  let end_cost = cost_fn(instrs[end_idx])
  let min_cost = node.static_min_cost + end_cost
  let max_cost = node.static_max_cost + end_cost
  if max_cost < min_cost {
    return None
  }
  if max_cost - min_cost > max_coalesce_slack {
    return None
  }
  if max_cost > max_segment_cost {
    return None
  }
  if strict_exact_trap && max_cost != min_cost && node.has_side_effect {
    return None
  }
  if max_cost <= 0L {
    return None
  }
  // 必须真的至少省下一个计费点。
  let split = match node.kind {
    @cfg.RegionKind::IfThenElse => true
    _ => has_control_split(instrs, node.start_idx + 1, end_idx)
  }
  if !split {
    return None
  }
  Some((node.start_idx, end_idx + 1, min_cost, max_cost))
}

///|
/// 从区域树选出**极大互不重叠**的 `Block` / `IfThenElse` 合并区域。
///
/// `excluded` 是已被其他 Pass（例如循环体合并）占用的区间，左闭右开。
/// 区域 id 是前序编号，因此按 id 升序扫描即可保证“祖先先于后代”，
/// 选中祖先之后跳过其全部后代即可得到极大区域。
pub fn select_block_regions(
  tree : @cfg.RegionTree,
  instrs : Array[@wasm.Instr],
  cost_fn : (@wasm.Instr) -> Int64,
  max_coalesce_slack : Int64,
  max_segment_cost : Int64,
  strict_exact_trap : Bool,
  excluded : Array[(Int32, Int32)],
) -> Array[@cert.CoalesceRegion] {
  let selected : Array[(Int32, Int32)] = []
  let out : Array[@cert.CoalesceRegion] = []
  let mut id = 1
  while id < tree.nodes.length() {
    let node = tree.nodes[id]
    let mut skip = false
    for (s, e) in excluded {
      if node.start_idx >= s && node.start_idx < e {
        skip = true
      }
    }
    for (s, e) in selected {
      if node.start_idx >= s && node.start_idx < e {
        skip = true
      }
    }
    if !skip {
      match
        coalesce_candidate(
          node, instrs, cost_fn, max_coalesce_slack, max_segment_cost, strict_exact_trap,
        ) {
        Some((start_idx, end_idx, min_cost, max_cost)) => {
          selected.push((start_idx, end_idx))
          out.push({
            start_idx,
            end_idx,
            hoisted_cost: max_cost,
            min_cost,
            max_cost,
          })
        }
        None => ()
      }
    }
    id = id + 1
  }
  out
}

///|
/// Pass 1 的公开入口：只做无环区域合并，不含循环体合并。
pub fn plan_coalesce(
  tree : @cfg.RegionTree,
  instrs : Array[@wasm.Instr],
  cost_fn : (@wasm.Instr) -> Int64,
  max_coalesce_slack : Int64,
  max_segment_cost : Int64,
  strict_exact_trap : Bool,
) -> Array[@cert.CoalesceRegion] {
  select_block_regions(
    tree,
    instrs,
    cost_fn,
    max_coalesce_slack,
    max_segment_cost,
    strict_exact_trap,
    [],
  )
}

///|
/// 按 `start_idx` 升序插入排序（区域数量很小，避免依赖自定义比较器）。
fn sort_regions(
  regions : Array[@cert.CoalesceRegion],
) -> Array[@cert.CoalesceRegion] {
  let out : Array[@cert.CoalesceRegion] = []
  for r in regions {
    out.push(r)
    let mut i = out.length() - 1
    while i > 0 && out[i - 1].start_idx > r.start_idx {
      out[i] = out[i - 1]
      i = i - 1
    }
    out[i] = r
  }
  out
}

///|
/// 按 `instr_idx` 升序插入排序。
fn sort_points(points : Array[FuelPoint]) -> Array[FuelPoint] {
  let out : Array[FuelPoint] = []
  for p in points {
    out.push(p)
    let mut i = out.length() - 1
    while i > 0 && out[i - 1].instr_idx > p.instr_idx {
      out[i] = out[i - 1]
      i = i - 1
    }
    out[i] = p
  }
  out
}

///|
/// 计算单个函数的完整 Fuel 计划：先做循环体合并，再做无环区域合并。
///
/// 返回的点直接对应 `src/instrument` 的 LFS-1 片段：
/// - 普通点 -> `eager_fragment`
/// - `is_charge_only` -> `charge_only_fragment`
/// - `is_check_only` -> `check_only_fragment`
pub fn plan_fuel(
  instrs : Array[@wasm.Instr],
  cm : @cost.CostModel,
  imported_funcs : Int32,
  max_coalesce_slack : Int64,
  max_segment_cost : Int64,
  strict_exact_trap : Bool,
  enable_coalesce : Bool,
  enable_loop_consolidate : Bool,
  bounded_lazy : Bool,
) -> OptFuelPlan {
  let cost_fn = make_cost_fn(cm, imported_funcs)
  let tree = @cfg.build_region_tree(instrs)
  @cfg.compute_region_costs(tree, instrs, cost_fn)
  // Pass 2：循环体合并。先算，占用的区间从 Pass 1 中排除。
  let loop_regions = if enable_loop_consolidate {
    plan_loop_regions(
      tree, instrs, cost_fn, max_coalesce_slack, max_segment_cost, strict_exact_trap,
    )
  } else {
    []
  }
  let loop_intervals : Array[(Int32, Int32)] = []
  for r in loop_regions {
    loop_intervals.push((r.start_idx, r.end_idx))
  }
  let block_regions = if enable_coalesce {
    select_block_regions(
      tree, instrs, cost_fn, max_coalesce_slack, max_segment_cost, strict_exact_trap,
      loop_intervals,
    )
  } else {
    []
  }
  let all_regions : Array[@cert.CoalesceRegion] = []
  for r in loop_regions {
    all_regions.push(r)
  }
  for r in block_regions {
    all_regions.push(r)
  }
  let regions = sort_regions(all_regions)
  // LFS-1 基础分段，作为未合并部分的骨架。
  let planner = @plan.Planner::new(cm, imported_funcs)
  let base = planner.plan_func(0, { locals: [], instrs, })
  let base_charge_points = base.segments.length()
  let segs = base.segments
  let removed : Array[Bool] = Array::make(segs.length(), false)
  let delta : Array[Int64] = Array::make(segs.length(), 0L)
  // 每个区域把内部基础分段折叠成一个入口预扣点。
  for r in regions {
    // `if` 头的成本原先计入“包含该 if 的前一个分段”。现在它被提升到区域
    // 入口，必须从前一个分段扣掉，保证精确账本（B_max = 0 时逐比特一致）。
    if r.start_idx >= 0 && r.start_idx < instrs.length() {
      let op = instrs[r.start_idx].opcode
      if op == 0x02 || op == 0x04 {
        let header_cost = cost_fn(instrs[r.start_idx])
        if header_cost > 0L {
          let mut j = 0
          while j < segs.length() {
            let s = segs[j]
            if r.start_idx >= s.start_index &&
              r.start_idx < s.start_index + s.length {
              if s.start_index == r.start_idx {
                removed[j] = true
              } else {
                delta[j] = delta[j] - header_cost
              }
            }
            j = j + 1
          }
        }
      }
    }
    let mut j = 0
    while j < segs.length() {
      let s = segs[j]
      if s.start_index >= r.start_idx && s.start_index < r.end_idx {
        removed[j] = true
      }
      j = j + 1
    }
  }
  let points : Array[FuelPoint] = []
  for r in regions {
    points.push({
      instr_idx: r.start_idx,
      cost: r.hoisted_cost,
      is_check_only: false,
      is_charge_only: false,
    })
  }
  let mut has_entry_point = false
  let mut j = 0
  while j < segs.length() {
    if !removed[j] {
      let s = segs[j]
      let cost = s.cost.to_int64() + delta[j]
      if s.start_index == 0 {
        has_entry_point = true
      }
      if cost > 0L {
        let lazy_charge_only = bounded_lazy && !s.is_check_point()
        points.push({
          instr_idx: s.start_index,
          cost,
          is_check_only: false,
          is_charge_only: lazy_charge_only,
        })
      }
    }
    j = j + 1
  }
  for r in regions {
    if r.start_idx == 0 {
      has_entry_point = true
    }
  }
  if bounded_lazy && instrs.length() > 0 && !has_entry_point {
    points.push({
      instr_idx: 0,
      cost: 0L,
      is_check_only: true,
      is_charge_only: false,
    })
  }
  let sorted = sort_points(points)
  let mut max_seg = 0L
  for p in sorted {
    if p.cost > max_seg {
      max_seg = p.cost
    }
  }
  let overrun = if bounded_lazy {
    base.max_overrun_fuel().to_int64()
  } else {
    0L
  }
  {
    points: sorted,
    regions,
    max_segment_cost: max_seg,
    max_overrun_fuel: overrun,
    base_charge_points,
  }
}
