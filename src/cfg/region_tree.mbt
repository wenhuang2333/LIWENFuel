///|
/// WebAssembly 结构化控制流的 $O(N)$ 区域树（Doc 04 §1，ADR-105）。
///
/// Wasm 的 `br` / `br_if` / `br_table` 只能跳向外层 `block` / `loop` / `if`
/// 标签，控制流天然可归约。因此不需要通用 CFG 的 Lengauer-Tarjan 支配树：
/// 单趟栈扫描指令即可精确构建区域树、支配关系与循环嵌套。
///
/// 本包属于**不可信构建侧**：`src/cfg` 只依赖 `src/wasm`，绝不进入 TCB。

///|
/// 结构化区域类型。
#derive(Eq)
pub(all) enum RegionKind {
  /// 函数根（隐含最外层 block）
  FuncRoot
  /// `block ... end`
  Block
  /// `loop ... end`
  Loop
  /// `if ... [else ...] end`
  IfThenElse
}

///|
/// 区域的稳定名称。
pub fn RegionKind::name(self : RegionKind) -> String {
  match self {
    RegionKind::FuncRoot => "func_root"
    RegionKind::Block => "block"
    RegionKind::Loop => "loop"
    RegionKind::IfThenElse => "if_then_else"
  }
}

///|
/// 区域树节点。
///
/// `id` 就是区域树数组下标（前序编号）；`children` 按 `start_idx` 升序。
/// 成本字段由 `min_max_cost.mbt` 的递推填充。
pub(all) struct RegionNode {
  /// 唯一区域 id
  id : Int32
  /// 区域类型
  kind : RegionKind
  /// 父区域 id；`FuncRoot` 为 -1
  parent : Int32
  /// 控制头指令下标
  start_idx : Int32
  /// 匹配 `end` 的指令下标
  mut end_idx : Int32
  /// `else` 指令下标；非 `if` 或没有 `else` 时为 -1
  mut else_idx : Int32
  /// 子树内是否含任意 `Loop`
  mut has_inner_loop : Bool
  /// 子树内是否含动态成本指令或调用
  mut has_dynamic_op : Bool
  /// 子树内是否含外部可见写副作用
  mut has_side_effect : Bool
  /// 子树内是否含任意调用指令
  mut has_call : Bool
  /// 最短正常路径静态成本
  mut static_min_cost : Int64
  /// 最长无环路径静态成本；含循环或动态指令时为 -1
  mut static_max_cost : Int64
  /// 直接子区域 id
  children : Array[Int32]
}

///|
/// 区域树。
pub(all) struct RegionTree {
  /// 节点数组，`id` 即下标
  nodes : Array[RegionNode]
  /// 根区域 id（恒为 0）
  root : Int32
}

///|
/// 新建一个空区域节点。
fn make_node(
  id : Int32,
  kind : RegionKind,
  parent : Int32,
  start_idx : Int32,
  end_idx : Int32,
) -> RegionNode {
  {
    id,
    kind,
    parent,
    start_idx,
    end_idx,
    else_idx: -1,
    has_inner_loop: false,
    has_dynamic_op: false,
    has_side_effect: false,
    has_call: false,
    static_min_cost: 0L,
    static_max_cost: 0L,
    children: [],
  }
}

///|
/// 单趟 $O(N)$ 构建区域树。
///
/// 约定：函数体指令数组的最后一条是函数的 `end`。解码器已保证控制结构
/// 配对；这里仍对未闭合结构做收尾，避免畸形输入让 `end_idx` 悬空。
pub fn build_region_tree(instrs : Array[@wasm.Instr]) -> RegionTree {
  let last = if instrs.length() == 0 { -1 } else { instrs.length() - 1 }
  let nodes : Array[RegionNode] = [
    make_node(0, RegionKind::FuncRoot, -1, 0, last),
  ]
  let stack : Array[Int32] = [0]
  let mut i = 0
  while i < instrs.length() {
    let op = instrs[i].opcode
    if op == 0x02 || op == 0x03 || op == 0x04 {
      let parent = stack[stack.length() - 1]
      let kind = if op == 0x02 {
        RegionKind::Block
      } else if op == 0x03 {
        RegionKind::Loop
      } else {
        RegionKind::IfThenElse
      }
      let id = nodes.length()
      nodes.push(make_node(id, kind, parent, i, last))
      let p = nodes[parent]
      p.children.push(id)
      stack.push(id)
    } else if op == 0x05 {
      // else：只对当前 if 帧有效
      let id = stack[stack.length() - 1]
      let n = nodes[id]
      if n.kind == RegionKind::IfThenElse {
        n.else_idx = i
        nodes[id] = n
      }
    } else if op == 0x0B {
      if stack.length() > 1 {
        match stack.pop() {
          Some(id) => {
            let n = nodes[id]
            n.end_idx = i
            nodes[id] = n
          }
          None => ()
        }
      } else {
        let n = nodes[0]
        n.end_idx = i
        nodes[0] = n
      }
    }
    i = i + 1
  }
  // 未闭合结构（理论上解码器已拒绝）：把 end_idx 收到最后一条指令。
  while stack.length() > 1 {
    match stack.pop() {
      Some(id) => {
        let n = nodes[id]
        n.end_idx = last
        nodes[id] = n
      }
      None => ()
    }
  }
  { nodes, root: 0, }
}

///|
/// 节点的嵌套深度（根为 0）。
pub fn RegionTree::depth(self : RegionTree, node_id : Int32) -> Int32 {
  let mut d = 0
  let mut cur = node_id
  while cur >= 0 && cur < self.nodes.length() {
    let p = self.nodes[cur].parent
    if p < 0 {
      return d
    }
    d = d + 1
    cur = p
  }
  d
}

///|
/// 支配关系：`a` 是否支配 `b`。
///
/// 结构化 Wasm 中，区域祖先关系就是支配关系：控制流只能从外层区域进入
/// 内层区域，不能绕过父区域直接跳到子区域内部。
pub fn RegionTree::dominates(self : RegionTree, a : Int32, b : Int32) -> Bool {
  if a < 0 || b < 0 || a >= self.nodes.length() || b >= self.nodes.length() {
    return false
  }
  let mut cur = b
  while cur >= 0 {
    if cur == a {
      return true
    }
    cur = self.nodes[cur].parent
  }
  false
}

///|
/// 最近公共祖先（根为 0，总是存在）。
pub fn RegionTree::lca(self : RegionTree, a : Int32, b : Int32) -> Int32 {
  if a < 0 || b < 0 || a >= self.nodes.length() || b >= self.nodes.length() {
    return 0
  }
  let mut da = self.depth(a)
  let mut db = self.depth(b)
  let mut x = a
  let mut y = b
  while da > db {
    x = self.nodes[x].parent
    da = da - 1
  }
  while db > da {
    y = self.nodes[y].parent
    db = db - 1
  }
  while x != y && x >= 0 && y >= 0 {
    x = self.nodes[x].parent
    y = self.nodes[y].parent
  }
  if x < 0 {
    0
  } else {
    x
  }
}

///|
/// 从根到该节点经过的 `Loop` 区域数量（含自身）。
pub fn RegionTree::loop_depth(self : RegionTree, node_id : Int32) -> Int32 {
  let mut n = 0
  let mut cur = node_id
  while cur >= 0 && cur < self.nodes.length() {
    if self.nodes[cur].kind == RegionKind::Loop {
      n = n + 1
    }
    cur = self.nodes[cur].parent
  }
  n
}

///|
/// 包含该指令的最内层 `Loop` 区域；不在任何循环中返回 `None`。
pub fn RegionTree::enclosing_loop(
  self : RegionTree,
  instr_idx : Int32,
) -> Int32? {
  let mut best : Int32? = None
  let mut best_depth = -1
  let mut i = 0
  while i < self.nodes.length() {
    let n = self.nodes[i]
    if n.kind == RegionKind::Loop &&
      instr_idx >= n.start_idx &&
      instr_idx <= n.end_idx {
      let d = self.depth(i)
      if d > best_depth {
        best_depth = d
        best = Some(i)
      }
    }
    i = i + 1
  }
  best
}

///|
/// 节点的所有祖先 id（由近到远），不含自身。
pub fn RegionTree::ancestors(
  self : RegionTree,
  node_id : Int32,
) -> Array[Int32] {
  let out : Array[Int32] = []
  let mut cur = if node_id >= 0 && node_id < self.nodes.length() {
    self.nodes[node_id].parent
  } else {
    -1
  }
  while cur >= 0 {
    out.push(cur)
    cur = self.nodes[cur].parent
  }
  out
}
