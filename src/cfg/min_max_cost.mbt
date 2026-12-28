///|
/// 区域最短 / 最长路径成本递推（Doc 04 §1）。
///
/// 对不含内部循环与动态成本指令的区域，计算进入区域到离开区域的所有路径
/// 的成本极值。递推是自底向上的单趟扫描：节点 id 是前序编号，逆序处理即
/// 保证子区域先于父区域完成。
///
/// 支持的控制流形态：
/// - `if` / `if-else` 的分支合并；
/// - 提前 `br` / `br_if` / `br_table` 出口；
/// - `return` / `return_call*` 的函数出口；
/// - 无条件终结指令之后的死代码（不计成本，但仍计入结构标志）。

///|
/// 一条出口路径的相对深度。
///
/// `depth == 0` 表示到达当前区域末尾（正常 fallthrough）；
/// `depth >= 1` 表示跳出当前区域并继续跳出 `depth` 层祖先标签。
priv struct CfgExit {
  depth : Int32
  mut min : Int64
  mut max : Int64
}

///|
/// 一个区域（或一段指令序列）的成本摘要。
priv struct CfgAnalysis {
  mut end_reachable : Bool
  mut end_min : Int64
  mut end_max : Int64
  exits : Array[CfgExit]
  mut func_exit : Bool
  mut func_min : Int64
  mut func_max : Int64
  mut has_loop : Bool
  mut has_dynamic : Bool
  mut has_side_effect : Bool
  mut has_call : Bool
}

///|
/// 空摘要。
fn empty_analysis() -> CfgAnalysis {
  {
    end_reachable: false,
    end_min: 0L,
    end_max: 0L,
    exits: [],
    func_exit: false,
    func_min: 0L,
    func_max: 0L,
    has_loop: false,
    has_dynamic: false,
    has_side_effect: false,
    has_call: false,
  }
}

///|
/// 是否为调用类指令（`call` / `call_indirect` / `call_ref` 及尾调用）。
fn cfg_is_call(opcode : Int32) -> Bool {
  opcode >= 0x10 && opcode <= 0x15
}

///|
/// 是否为动态成本指令（与 `cost-v1` 的 K6 集合一致，外加调用）。
fn cfg_is_dynamic(opcode : Int32) -> Bool {
  opcode == 0x40 ||
  (opcode >= 0xFC08 && opcode <= 0xFC11) ||
  cfg_is_call(opcode)
}

///|
/// 是否具有外部可见写副作用（存储、全局写、扩容、批量内存/表与调用）。
fn cfg_is_side_effect(opcode : Int32) -> Bool {
  (opcode >= 0x36 && opcode <= 0x3E) || // 各类 store
  opcode == 0x24 || // global.set
  opcode == 0x26 || // table.set
  opcode == 0x40 || // memory.grow
  (opcode >= 0xFC08 && opcode <= 0xFC11) ||
  cfg_is_call(opcode)
}

///|
/// 记录一条正常到达区域末尾的路径。
fn record_end(acc : CfgAnalysis, mn : Int64, mx : Int64) -> Unit {
  if acc.end_reachable {
    if mn < acc.end_min {
      acc.end_min = mn
    }
    if mx > acc.end_max {
      acc.end_max = mx
    }
  } else {
    acc.end_reachable = true
    acc.end_min = mn
    acc.end_max = mx
  }
}

///|
/// 记录一条跳出 `depth` 层祖先的路径。
fn record_exit(
  acc : CfgAnalysis,
  depth : Int32,
  mn : Int64,
  mx : Int64,
) -> Unit {
  let mut i = 0
  while i < acc.exits.length() {
    if acc.exits[i].depth == depth {
      if mn < acc.exits[i].min {
        acc.exits[i].min = mn
      }
      if mx > acc.exits[i].max {
        acc.exits[i].max = mx
      }
      return
    }
    i = i + 1
  }
  acc.exits.push({ depth, min: mn, max: mx, })
}

///|
/// 记录一条函数出口路径。
fn record_func(acc : CfgAnalysis, mn : Int64, mx : Int64) -> Unit {
  if acc.func_exit {
    if mn < acc.func_min {
      acc.func_min = mn
    }
    if mx > acc.func_max {
      acc.func_max = mx
    }
  } else {
    acc.func_exit = true
    acc.func_min = mn
    acc.func_max = mx
  }
}

///|
/// 给摘要中的每条路径加上区域头成本。
fn add_head(acc : CfgAnalysis, head : Int64) -> Unit {
  if acc.end_reachable {
    acc.end_min = acc.end_min + head
    acc.end_max = acc.end_max + head
  }
  let mut i = 0
  while i < acc.exits.length() {
    acc.exits[i].min = acc.exits[i].min + head
    acc.exits[i].max = acc.exits[i].max + head
    i = i + 1
  }
  if acc.func_exit {
    acc.func_min = acc.func_min + head
    acc.func_max = acc.func_max + head
  }
}

///|
/// 合并一个区域的结构标志。
fn merge_flags(dst : CfgAnalysis, src : CfgAnalysis) -> Unit {
  dst.has_loop = dst.has_loop || src.has_loop
  dst.has_dynamic = dst.has_dynamic || src.has_dynamic
  dst.has_side_effect = dst.has_side_effect || src.has_side_effect
  dst.has_call = dst.has_call || src.has_call
}

///|
/// 按分支合并两个摘要（用于 `if` / `if-else`）。
fn combine_branches(a : CfgAnalysis, b : CfgAnalysis) -> CfgAnalysis {
  let out = empty_analysis()
  merge_flags(out, a)
  merge_flags(out, b)
  // 正常结束：两条分支取 min/max；只有一条可达时用那一条。
  if a.end_reachable && b.end_reachable {
    out.end_reachable = true
    out.end_min = if a.end_min < b.end_min { a.end_min } else { b.end_min }
    out.end_max = if a.end_max > b.end_max { a.end_max } else { b.end_max }
  } else if a.end_reachable {
    out.end_reachable = true
    out.end_min = a.end_min
    out.end_max = a.end_max
  } else if b.end_reachable {
    out.end_reachable = true
    out.end_min = b.end_min
    out.end_max = b.end_max
  }
  // 出口：按深度取 min/min 与 max/max。
  for e in a.exits {
    record_exit(out, e.depth, e.min, e.max)
  }
  for e in b.exits {
    record_exit(out, e.depth, e.min, e.max)
  }
  // 函数出口同理。
  if a.func_exit {
    record_func(out, a.func_min, a.func_max)
  }
  if b.func_exit {
    record_func(out, b.func_min, b.func_max)
  }
  out
}

///|
/// 记录一条分支出口。`l` 是相对当前区域的标签深度。
fn record_branch(
  acc : CfgAnalysis,
  is_loop : Bool,
  l : Int32,
  mn : Int64,
  mx : Int64,
) -> Unit {
  if l == 0 {
    // 循环体的 `br 0` 是回边，不是出口：它不产生新的 end/exit 路径。
    if !is_loop {
      record_end(acc, mn, mx)
    }
  } else {
    record_exit(acc, l, mn, mx)
  }
}

///|
/// 分析节点 `node_id` 的一段直接指令序列 `[lo, hi]`（含端点）。
///
/// `analyses` 已按逆序填好所有子区域的结果；这里只读取，不递归。
fn analyze_sequence(
  tree : RegionTree,
  instrs : Array[@wasm.Instr],
  analyses : Array[CfgAnalysis],
  node_id : Int32,
  lo : Int32,
  hi : Int32,
  is_loop : Bool,
  cost_fn : (@wasm.Instr) -> Int64,
) -> CfgAnalysis {
  let acc = empty_analysis()
  if lo > hi {
    acc.end_reachable = true
    return acc
  }
  // 只保留落在 [lo, hi] 内的直接子区域，按 start_idx 升序。
  let kids : Array[Int32] = []
  for cid in tree.nodes[node_id].children {
    let c = tree.nodes[cid]
    if c.start_idx >= lo && c.start_idx <= hi {
      kids.push(cid)
    }
  }
  let mut cur_has = true
  let mut cur_min : Int64 = 0L
  let mut cur_max : Int64 = 0L
  let mut i = lo
  let mut ci = 0
  while i <= hi {
    if ci < kids.length() && tree.nodes[kids[ci]].start_idx == i {
      let child = analyses[kids[ci]]
      merge_flags(acc, child)
      if cur_has {
        if child.func_exit {
          record_func(acc, cur_min + child.func_min, cur_max + child.func_max)
        }
        for e in child.exits {
          if e.depth == 1 {
            // 循环体的 `depth == 1` 是回边，不是正常离开循环；仅非循环区域记为结束。
            if !is_loop {
              record_end(acc, cur_min + e.min, cur_max + e.max)
            }
          } else {
            record_exit(acc, e.depth - 1, cur_min + e.min, cur_max + e.max)
          }
        }
        if child.end_reachable {
          cur_min = cur_min + child.end_min
          cur_max = cur_max + child.end_max
        } else {
          cur_has = false
        }
      }
      i = tree.nodes[kids[ci]].end_idx + 1
      ci = ci + 1
    } else {
      let ins = instrs[i]
      let op = ins.opcode
      let c = cost_fn(ins)
      if cur_has {
        cur_min = cur_min + c
        cur_max = cur_max + c
      }
      // 结构标志即使在死代码中也记录：优化器不得因为“看起来不可达”而
      // 合并含调用或循环的区域。
      if cfg_is_call(op) {
        acc.has_call = true
        acc.has_dynamic = true
        acc.has_side_effect = true
      } else {
        if cfg_is_dynamic(op) {
          acc.has_dynamic = true
        }
        if cfg_is_side_effect(op) {
          acc.has_side_effect = true
        }
      }
      if cur_has {
        if op == 0x0C {
          // br
          match ins.imm {
            @wasm.Imm::Idx(l) => {
              record_branch(acc, is_loop, l, cur_min, cur_max)
              cur_has = false
            }
            _ => ()
          }
        } else if op == 0x0D || op == 0xD5 || op == 0xD6 {
          // br_if / br_on_null / br_on_non_null：条件出口 + fallthrough 都保留
          match ins.imm {
            @wasm.Imm::Idx(l) =>
              record_branch(acc, is_loop, l, cur_min, cur_max)
            _ => ()
          }
        } else if op == 0x0E {
          // br_table：所有目标都是出口
          match ins.imm {
            @wasm.Imm::BrTable(targets, default) => {
              for t in targets {
                record_branch(acc, is_loop, t, cur_min, cur_max)
              }
              record_branch(acc, is_loop, default, cur_min, cur_max)
              cur_has = false
            }
            _ => ()
          }
        } else if op == 0x0F || op == 0x12 || op == 0x13 || op == 0x15 {
          // return / return_call*：函数出口
          record_func(acc, cur_min, cur_max)
          cur_has = false
        } else if op == 0x00 {
          // unreachable：trap 出口，不落入外层顺序后继
          record_func(acc, cur_min, cur_max)
          cur_has = false
        }
      }
      i = i + 1
    }
  }
  if cur_has {
    record_end(acc, cur_min, cur_max)
  }
  acc
}

///|
/// 分析一个节点，返回其成本摘要并写入节点的静态字段。
fn analyze_node(
  tree : RegionTree,
  instrs : Array[@wasm.Instr],
  analyses : Array[CfgAnalysis],
  node_id : Int32,
  cost_fn : (@wasm.Instr) -> Int64,
) -> CfgAnalysis {
  let node = tree.nodes[node_id]
  let res = match node.kind {
    RegionKind::FuncRoot =>
      analyze_sequence(
        tree,
        instrs,
        analyses,
        node_id,
        0,
        node.end_idx - 1,
        false,
        cost_fn,
      )
    RegionKind::Block =>
      analyze_sequence(
        tree,
        instrs,
        analyses,
        node_id,
        node.start_idx + 1,
        node.end_idx - 1,
        false,
        cost_fn,
      )
    RegionKind::Loop => {
      let r = analyze_sequence(
        tree,
        instrs,
        analyses,
        node_id,
        node.start_idx + 1,
        node.end_idx - 1,
        true,
        cost_fn,
      )
      r.has_loop = true
      r
    }
    RegionKind::IfThenElse => {
      let then_hi = if node.else_idx >= 0 {
        node.else_idx - 1
      } else {
        node.end_idx - 1
      }
      let then_a = analyze_sequence(
        tree,
        instrs,
        analyses,
        node_id,
        node.start_idx + 1,
        then_hi,
        false,
        cost_fn,
      )
      let else_a = if node.else_idx >= 0 {
        analyze_sequence(
          tree,
          instrs,
          analyses,
          node_id,
          node.else_idx + 1,
          node.end_idx - 1,
          false,
          cost_fn,
        )
      } else {
        let empty = empty_analysis()
        empty.end_reachable = true
        empty
      }
      combine_branches(then_a, else_a)
    }
  }
  let head = if node.kind == RegionKind::FuncRoot {
    0L
  } else if node.start_idx >= 0 && node.start_idx < instrs.length() {
    cost_fn(instrs[node.start_idx])
  } else {
    0L
  }
  add_head(res, head)
  // 汇总 min/max：正常结束、所有出口与函数出口都算一条路径。
  let mut minv : Int64? = None
  let mut maxv : Int64? = None
  if res.end_reachable {
    minv = Some(res.end_min)
    maxv = Some(res.end_max)
  }
  for e in res.exits {
    minv = match minv {
      Some(v) => Some(if e.min < v { e.min } else { v })
      None => Some(e.min)
    }
    maxv = match maxv {
      Some(v) => Some(if e.max > v { e.max } else { v })
      None => Some(e.max)
    }
  }
  if res.func_exit {
    minv = match minv {
      Some(v) => Some(if res.func_min < v { res.func_min } else { v })
      None => Some(res.func_min)
    }
    maxv = match maxv {
      Some(v) => Some(if res.func_max > v { res.func_max } else { v })
      None => Some(res.func_max)
    }
  }
  let min_cost = match minv {
    Some(v) => v
    None => 0L
  }
  let max_cost = match maxv {
    Some(v) => v
    None => 0L
  }
  let n = tree.nodes[node_id]
  n.static_min_cost = min_cost
  n.static_max_cost = if res.has_loop || res.has_dynamic {
    -1L
  } else {
    max_cost
  }
  n.has_inner_loop = res.has_loop
  n.has_dynamic_op = res.has_dynamic
  n.has_side_effect = res.has_side_effect
  n.has_call = res.has_call
  tree.nodes[node_id] = n
  res
}

///|
/// 自底向上填充整棵区域树的 `static_min_cost` / `static_max_cost` 与结构标志。
///
/// 含循环或动态成本指令的区域，`static_max_cost = -1L`（无界，不能参与
/// 无环区域合并）；其余区域给出精确的最短/最长无环路径成本。
pub fn compute_region_costs(
  tree : RegionTree,
  instrs : Array[@wasm.Instr],
  cost_fn : (@wasm.Instr) -> Int64,
) -> Unit {
  let n = tree.nodes.length()
  let analyses : Array[CfgAnalysis] = []
  let mut i = 0
  while i < n {
    analyses.push(empty_analysis())
    i = i + 1
  }
  // 前序编号的逆序保证子节点先于父节点。
  let mut id = n - 1
  while id >= 0 {
    analyses[id] = analyze_node(tree, instrs, analyses, id, cost_fn)
    id = id - 1
  }
}

///|
/// 区域的松弛量 `max - min`；无界区域返回 -1。
pub fn region_slack(node : RegionNode) -> Int64 {
  if node.static_max_cost < 0L {
    -1L
  } else {
    node.static_max_cost - node.static_min_cost
  }
}
