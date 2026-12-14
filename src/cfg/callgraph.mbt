///|
/// 调用图与 Tarjan SCC（Doc 04 §2 Pass 3）。
///
/// 叶函数栈守卫消除需要两个事实：函数是否含任何调用，以及递归 SCC 的
/// 自底向上顺序。这里用迭代式 Tarjan（避免深递归爆栈）在线性时间内给出
/// 强连通分量，并按“被调者先于调用者”的顺序排列。

///|
/// 一条直接调用边。
pub(all) struct CallEdge {
  /// 调用方函数索引（绝对索引，导入函数在前）
  caller : Int
  /// 被调方函数索引（绝对索引）
  callee : Int
  /// 是否为尾调用（`return_call`）
  is_tail : Bool
  /// 调用指令在函数体中的下标
  instr_idx : Int
}

///|
/// 调用图。
pub(all) struct CallGraph {
  /// 导入函数数量
  num_imports : Int
  /// 定义函数数量
  num_defined : Int
  /// 可解析的直接调用边
  edges : Array[CallEdge]
  /// 每个函数是否含无法静态解析的调用（`call_indirect` / `call_ref` 等）
  has_indirect_call : Array[Bool]
  /// 每个函数是否含任意调用指令
  has_any_call : Array[Bool]
  /// 强连通分量；Tarjan 产出顺序即自底向上（被调者在前）
  sccs : Array[Array[Int]]
  /// 每个函数所属 SCC 下标
  scc_of : Array[Int]
  /// 每个 SCC 是否递归（大小 > 1 或含自环）
  is_recursive_scc : Array[Bool]
  /// SCC 的自底向上顺序（叶子分量在前）
  topo_bottom_up : Array[Int]
}

///|
/// 从定义函数体构建调用图。
///
/// 函数索引空间与 Wasm 一致：导入函数占 `0 .. num_imports`，
/// 定义函数紧随其后。
pub fn build_call_graph(
  num_imports : Int,
  bodies : Array[@wasm.FuncBody],
) -> CallGraph {
  let total = num_imports + bodies.length()
  let edges : Array[CallEdge] = []
  let has_indirect = Array::make(total, false)
  let has_any = Array::make(total, false)
  let adj : Array[Array[Int]] = []
  let mut k = 0
  while k < total {
    adj.push([])
    k = k + 1
  }
  let mut bi = 0
  for body in bodies {
    let caller = num_imports + bi
    let mut idx = 0
    for ins in body.instrs {
      let op = ins.opcode
      if op == 0x10 || op == 0x12 {
        match ins.imm {
          @wasm.Imm::Idx(callee) => {
            edges.push({
              caller,
              callee,
              is_tail: op == 0x12,
              instr_idx: idx,
            })
            has_any[caller] = true
            if callee >= 0 && callee < total {
              adj[caller].push(callee)
            }
          }
          _ => ()
        }
      } else if op == 0x11 || op == 0x13 || op == 0x14 || op == 0x15 {
        has_indirect[caller] = true
        has_any[caller] = true
      }
      idx = idx + 1
    }
    bi = bi + 1
  }
  let (sccs, scc_of) = tarjan_scc(total, adj)
  let is_recursive : Array[Bool] = []
  let mut s = 0
  while s < sccs.length() {
    is_recursive.push(sccs[s].length() > 1)
    s = s + 1
  }
  // 单元素 SCC 的自环。
  let mut v = 0
  while v < total {
    if adj[v].contains(v) {
      is_recursive[scc_of[v]] = true
    }
    v = v + 1
  }
  let topo : Array[Int] = []
  let mut t = 0
  while t < sccs.length() {
    topo.push(t)
    t = t + 1
  }
  {
    num_imports,
    num_defined: bodies.length(),
    edges,
    has_indirect_call: has_indirect,
    has_any_call: has_any,
    sccs,
    scc_of,
    is_recursive_scc: is_recursive,
    topo_bottom_up: topo,
  }
}

///|
/// 迭代式 Tarjan SCC。
///
/// 返回 `(sccs, scc_of)`；`sccs` 的产出顺序天然是反向拓扑序：
/// 被调用的叶子分量先出栈，调用者分量后出栈。
fn tarjan_scc(n : Int, adj : Array[Array[Int]]) -> (Array[Array[Int]], Array[Int]) {
  let index = Array::make(n, -1)
  let low = Array::make(n, 0)
  let on_stack = Array::make(n, false)
  let scc_of = Array::make(n, -1)
  let sccs : Array[Array[Int]] = []
  let tarjan_stack : Array[Int] = []
  let mut next_index = 0
  let mut v = 0
  while v < n {
    if index[v] < 0 {
      // 帧：(节点, 下一条待检查的邻接边下标)
      let frames : Array[(Int, Int)] = [(v, 0)]
      while frames.length() > 0 {
        let top = frames[frames.length() - 1]
        let u = top.0
        let pos = top.1
        if pos == 0 {
          index[u] = next_index
          low[u] = next_index
          next_index = next_index + 1
          tarjan_stack.push(u)
          on_stack[u] = true
        }
        let mut advanced = false
        let mut p = pos
        while p < adj[u].length() {
          let w = adj[u][p]
          p = p + 1
          if index[w] < 0 {
            frames[frames.length() - 1] = (u, p)
            frames.push((w, 0))
            advanced = true
            break
          } else if on_stack[w] {
            if index[w] < low[u] {
              low[u] = index[w]
            }
          }
        }
        if advanced {
          continue
        }
        let _ = frames.pop()
        if frames.length() > 0 {
          let parent = frames[frames.length() - 1].0
          if low[u] < low[parent] {
            low[parent] = low[u]
          }
        }
        if low[u] == index[u] {
          let comp : Array[Int] = []
          let comp_id = sccs.length()
          let mut done = false
          while !done {
            match tarjan_stack.pop() {
              Some(w) => {
                on_stack[w] = false
                scc_of[w] = comp_id
                comp.push(w)
                if w == u {
                  done = true
                }
              }
              None => done = true
            }
          }
          sccs.push(comp)
        }
      }
    }
    v = v + 1
  }
  (sccs, scc_of)
}

///|
/// 定义函数是否为**纯叶函数**：函数体内没有任何调用指令，且不是导入函数。
///
/// 参数是绝对函数索引（导入函数在前）。导入函数返回 `false`：它们没有
/// 函数体，不能参与插桩侧的栈守卫消除。
pub fn CallGraph::is_pure_leaf(self : CallGraph, func_def_idx : Int) -> Bool {
  let total = self.num_imports + self.num_defined
  if func_def_idx < self.num_imports || func_def_idx >= total {
    return false
  }
  !self.has_any_call[func_def_idx] && !self.has_indirect_call[func_def_idx]
}

///|
/// 函数所属 SCC 是否递归。
pub fn CallGraph::func_is_recursive(self : CallGraph, func_index : Int) -> Bool {
  if func_index < 0 || func_index >= self.scc_of.length() {
    return false
  }
  let s = self.scc_of[func_index]
  s >= 0 && s < self.is_recursive_scc.length() && self.is_recursive_scc[s]
}
