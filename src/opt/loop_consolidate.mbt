///|
/// Pass 2：循环体检查点精简（Doc 04 §2 Pass 2）。
///
/// 对最内层、无子循环、无动态指令 / 调用的循环，把循环体内全部分支折叠到
/// **循环体入口的单一预扣 + 检查点**。循环头本身（`loop` 指令）仍由
/// LFS-1 分段覆盖并于每轮进入时执行一次检查，因此停机性（T-Halt）不变：
/// 任何无限循环仍会在有限燃料内触发 `STATUS_FUEL_EXHAUSTED`。
///
/// ## 下标约定
///
/// 区域 `[start_idx, end_idx)` 指向 **pre-Fuel 函数体**，且只覆盖循环体
/// 内部：`start_idx = loop.start_idx + 1`, `end_idx = loop.end_idx`
/// （匹配 `end` 不计入切片）。切片本身是自平衡的，验证器可直接独立扫描。

///|
/// 节点 `id` 的子树中是否还含另一个 `Loop`（自身不算）。
fn has_descendant_loop(tree : @cfg.RegionTree, id : Int32) -> Bool {
  let mut j = 0
  while j < tree.nodes.length() {
    if j != id &&
      tree.nodes[j].kind == @cfg.RegionKind::Loop &&
      tree.dominates(id, j) {
      return true
    }
    j = j + 1
  }
  false
}

///|
/// 选出最内层循环并计算循环体合并区域。
///
/// 准入条件与 Pass 1 相同（无环、无动态 / 调用、松弛有界、段成本有界），
/// 只是成本来自循环体切片的独立极值计算（`@cfg` 对 `Loop` 节点返回 -1）。
pub fn plan_loop_regions(
  tree : @cfg.RegionTree,
  instrs : Array[@wasm.Instr],
  cost_fn : (@wasm.Instr) -> Int64,
  max_coalesce_slack : Int64,
  max_segment_cost : Int64,
  strict_exact_trap : Bool,
) -> Array[@cert.CoalesceRegion] {
  let out : Array[@cert.CoalesceRegion] = []
  let mut id = 0
  while id < tree.nodes.length() {
    let node = tree.nodes[id]
    if node.kind == @cfg.RegionKind::Loop &&
      !has_descendant_loop(tree, id) &&
      !node.has_dynamic_op &&
      !node.has_call {
      let start_idx = node.start_idx + 1
      let end_idx = node.end_idx
      if end_idx > start_idx && end_idx <= instrs.length() {
        // 循环体是连续切片；如果其中还有 `loop`（理论上已被上面排除），
        // `slice_minmax` 会返回 -1，从而被下面的条件拒绝。
        let slice = slice_of(instrs, start_idx, end_idx)
        let (min_cost, max_cost) = slice_minmax(slice, cost_fn)
        if max_cost >= 0L &&
          min_cost >= 0L &&
          max_cost > 0L &&
          max_cost - min_cost <= max_coalesce_slack &&
          max_cost <= max_segment_cost &&
          (!strict_exact_trap || max_cost == min_cost || !node.has_side_effect) &&
          has_control_split(instrs, start_idx, end_idx) {
          out.push({
            start_idx,
            end_idx,
            hoisted_cost: max_cost,
            min_cost,
            max_cost,
          })
        }
      }
    }
    id = id + 1
  }
  out
}
