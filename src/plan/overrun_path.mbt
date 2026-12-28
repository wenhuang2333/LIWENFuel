///|
/// bounded-lazy 超额上界的**路径级**计算（LFS-1 §4.4.2）。
///
/// 线性分段表在遇到检查点时就重置累计值，但检查点是否被某条路径经过取决于
/// 控制流：`if/else` 只有一支含内部调用时，另一支会跳过该检查点。线性扫描
/// 仍在那里重置，于是上界偏小——这是不可接受的方向。
///
/// 这里在分段级控制流图上做数据流计算：
/// - 节点 = 分段，边 = 真实控制转移；
/// - `val[s]` = 从 `s`（含）到下一个检查点（不含）之间可累计的最大成本；
/// - 检查点节点 `val = 0`，其自身成本计入“到达它的那条路径”；
/// - 从每个检查点出发，取 `cost + max(val[后继])`，全局取最大。
///
/// 实现上刻意与 `src/verify/overrun.mbt` 不同：验证器用带颜色的递归 DFS，
/// 这里用**工作表迭代**求不动点，并单独做非检查点回路检测。两套实现由
/// integration 的篡改测试与独立路径枚举 Oracle 交叉验证。
///
/// 无法证明（结构解析失败、可达的非检查点回路）时返回 -1。
pub fn max_overrun_paths(
  instrs : Array[@wasm.Instr],
  segs : Array[Segment],
) -> Int32 {
  let n = segs.length()
  if n == 0 {
    return 0
  }
  let cfg = build_path_cfg(instrs, segs)
  if !cfg.provable {
    return -1
  }
  // 一次性求出所有后继，后续步骤只读。
  let succ : Array[Array[Int32]] = []
  let mut si = 0
  while si < n {
    succ.push(path_succs(cfg, si))
    si = si + 1
  }
  if !cfg.provable {
    return -1
  }
  let reach = path_reachable(succ, n)
  // 可达的非检查点回路无法给出有限上界。
  let color : Array[Int32] = Array::make(n, 0)
  si = 0
  while si < n {
    if reach[si] && !path_is_check(cfg.segs[si]) {
      if path_cycle(si, cfg.segs, succ, color) {
        return -1
      }
    }
    si = si + 1
  }
  // 工作表：val 从已知节点向外放松，直到不再变化。
  let val : Array[Int32] = Array::make(n, -1)
  si = 0
  while si < n {
    if path_is_check(cfg.segs[si]) {
      val[si] = 0
    } else if succ[si].length() == 0 {
      val[si] = cfg.segs[si].cost
    }
    si = si + 1
  }
  let mut changed = true
  let mut round = 0
  let limit = n * n + n + 1
  while changed && round <= limit {
    changed = false
    si = 0
    while si < n {
      if reach[si] && !path_is_check(cfg.segs[si]) && succ[si].length() > 0 {
        let mut m = 0
        let mut ready = true
        for s in succ[si] {
          if val[s] < 0 {
            ready = false
          } else if val[s] > m {
            m = val[s]
          }
        }
        if ready {
          let cand = cfg.segs[si].cost + m
          if cand > val[si] {
            val[si] = cand
            changed = true
          }
        }
      }
      si = si + 1
    }
    round = round + 1
  }
  if round > limit {
    return -1
  }
  // 可达非检查点若仍未定值，说明存在无法消解的环。
  si = 0
  while si < n {
    if reach[si] && !path_is_check(cfg.segs[si]) && val[si] < 0 {
      return -1
    }
    si = si + 1
  }
  let mut best = 0
  si = 0
  while si < n {
    if reach[si] && path_is_check(cfg.segs[si]) {
      let mut pmax = 0
      for s in succ[si] {
        if s >= 0 && val[s] > pmax {
          pmax = val[s]
        }
      }
      if cfg.segs[si].cost + pmax > best {
        best = cfg.segs[si].cost + pmax
      }
    }
    si = si + 1
  }
  // 函数入口检查点可能不在分段表里：零成本结构前缀（`block` / `loop`）会被
  // 丢弃（R-02），但入口检查仍然存在且位于位置 0。它的后继是第一个登记分段，
  // 因此入口到下一检查点的累计成本就是 `val[0]`。漏掉这一项会让
  // `max_overrun_fuel` 偏小，恰好是“上界不可信”的方向。
  if n > 0 && cfg.segs[0].start_index > 0 && reach[0] && val[0] > best {
    best = val[0]
  }
  best
}

///|
/// 分段级控制流图（plan 侧）。
priv struct PathCfg {
  instrs : Array[@wasm.Instr]
  segs : Array[Segment]
  /// 指令位置 -> 分段下标
  seg_at : Array[Int32]
  /// if 开括号 -> else 位置（无 else 为 -1）
  else_of : Array[Int32]
  /// 开括号 -> end 位置
  end_of : Array[Int32]
  /// else 位置 -> end 位置
  else_after : Array[Int32]
  /// 分支位置 -> 目标指令下标
  jumps : Array[Array[Int32]]
  mut provable : Bool
}

///|
/// 解析结构与分支目标。
fn build_path_cfg(
  instrs : Array[@wasm.Instr],
  segs : Array[Segment],
) -> PathCfg {
  let n = instrs.length()
  let else_of : Array[Int32] = Array::make(n, -1)
  let end_of : Array[Int32] = Array::make(n, -1)
  let else_after : Array[Int32] = Array::make(n, -1)
  let stack : Array[Int32] = []
  let mut sp = 0
  let mut i = 0
  // 第一遍：配平结构。
  while i < n {
    let code = instrs[i].opcode
    if code == 0x02 || code == 0x03 || code == 0x04 {
      if sp < stack.length() {
        stack[sp] = i
      } else {
        stack.push(i)
      }
      sp = sp + 1
    } else if code == 0x05 {
      if sp > 0 {
        else_of[stack[sp - 1]] = i
      }
    } else if code == 0x0B {
      if sp > 0 {
        sp = sp - 1
        let op = stack[sp]
        end_of[op] = i
        if instrs[op].opcode == 0x04 && else_of[op] >= 0 {
          else_after[else_of[op]] = i
        }
      }
    }
    i = i + 1
  }
  // 第二遍：解析跳转。必须为每个指令分配独立的数组，避免 Array::make 共享引用。
  let jumps : Array[Array[Int32]] = Array::makei(n, fn(_) { [] })
  let mut provable = true
  sp = 0
  i = 0
  while i < n {
    let code = instrs[i].opcode
    if code == 0x02 || code == 0x03 || code == 0x04 {
      if sp < stack.length() {
        stack[sp] = i
      } else {
        stack.push(i)
      }
      sp = sp + 1
    } else if code == 0x0B {
      if sp > 0 {
        sp = sp - 1
      }
    } else if code == 0x0C || code == 0x0D || code == 0xD5 || code == 0xD6 {
      match instrs[i].imm {
        @wasm.Imm::Idx(l) => {
          let t = path_label_target(instrs, end_of, stack, sp, l)
          if t < 0 {
            provable = false
          } else {
            jumps[i].push(t)
          }
        }
        _ => provable = false
      }
    } else if code == 0x0E {
      match instrs[i].imm {
        @wasm.Imm::BrTable(ls, d) => {
          for l in ls {
            let t = path_label_target(instrs, end_of, stack, sp, l)
            if t < 0 {
              provable = false
            } else {
              jumps[i].push(t)
            }
          }
          let t = path_label_target(instrs, end_of, stack, sp, d)
          if t < 0 {
            provable = false
          } else {
            jumps[i].push(t)
          }
        }
        _ => provable = false
      }
    }
    i = i + 1
  }
  let seg_at : Array[Int32] = Array::make(n, -1)
  let mut si = 0
  for seg in segs {
    let mut p = seg.start_index
    let e = seg.start_index + seg.length
    while p < e && p < n {
      seg_at[p] = si
      p = p + 1
    }
    si = si + 1
  }
  { instrs, segs, seg_at, else_of, end_of, else_after, jumps, provable, }
}

///|
/// 标签深度 -> 目标指令下标。
fn path_label_target(
  instrs : Array[@wasm.Instr],
  end_of : Array[Int32],
  stack : Array[Int32],
  sp : Int32,
  depth : Int32,
) -> Int32 {
  if depth < 0 || depth > sp {
    return -1
  }
  if depth == sp {
    return instrs.length()
  }
  let op = stack[sp - 1 - depth]
  if instrs[op].opcode == 0x03 {
    op + 1
  } else if end_of[op] < 0 {
    -1
  } else {
    end_of[op] + 1
  }
}

///|
/// 从 `pos` 起找下一个有分段的指令。
fn path_next_seg(cfg : PathCfg, pos : Int32) -> Int32 {
  let mut p = if pos < 0 { 0 } else { pos }
  while p < cfg.instrs.length() {
    if cfg.seg_at[p] >= 0 {
      return cfg.seg_at[p]
    }
    p = p + 1
  }
  -1
}

///|
/// 追加后继（去重，忽略 -1）。
fn path_push(arr : Array[Int32], v : Int32) -> Unit {
  if v < 0 {
    return
  }
  for x in arr {
    if x == v {
      return
    }
  }
  arr.push(v)
}

///|
/// 分段的后继。
fn path_succs(cfg : PathCfg, si : Int32) -> Array[Int32] {
  let out : Array[Int32] = []
  let seg = cfg.segs[si]
  let last = seg.start_index + seg.length - 1
  if last < 0 || last >= cfg.instrs.length() {
    cfg.provable = false
    return out
  }
  let code = cfg.instrs[last].opcode
  if code == 0x04 {
    let end = cfg.end_of[last]
    if end < 0 {
      cfg.provable = false
      return out
    }
    let after = path_next_seg(cfg, end + 1)
    let els = cfg.else_of[last]
    if els >= 0 {
      let then_s = if last + 1 >= els {
        after
      } else {
        path_next_seg(cfg, last + 1)
      }
      let else_s = if els + 1 >= end {
        after
      } else {
        path_next_seg(cfg, els + 1)
      }
      path_push(out, then_s)
      path_push(out, else_s)
    } else {
      let then_s = if last + 1 >= end {
        after
      } else {
        path_next_seg(cfg, last + 1)
      }
      path_push(out, then_s)
      path_push(out, after)
    }
  } else if code == 0x05 {
    let end = cfg.else_after[last]
    if end < 0 {
      cfg.provable = false
    } else {
      path_push(out, path_next_seg(cfg, end + 1))
    }
  } else if code == 0x02 || code == 0x03 {
    path_push(out, path_next_seg(cfg, last + 1))
  } else if code == 0x0C ||
    code == 0x0D ||
    code == 0x0E ||
    code == 0xD5 ||
    code == 0xD6 {
    if cfg.jumps[last].length() == 0 {
      cfg.provable = false
    }
    for t in cfg.jumps[last] {
      path_push(out, path_next_seg(cfg, t))
    }
    if code == 0x0D || code == 0xD5 || code == 0xD6 {
      path_push(out, path_next_seg(cfg, last + 1))
    }
  } else if code == 0x0F ||
    code == 0x12 ||
    code == 0x13 ||
    code == 0x15 ||
    code == 0x00 {
    ()
  } else {
    path_push(out, path_next_seg(cfg, last + 1))
  }
  out
}

///|
/// 分段是否检查点。
fn path_is_check(seg : Segment) -> Bool {
  seg.is_loop_head || seg.is_entry || seg.call_target >= 0
}

///|
/// 从第一个分段出发的可达集合。
fn path_reachable(succ : Array[Array[Int32]], n : Int32) -> Array[Bool] {
  let seen : Array[Bool] = Array::make(n, false)
  if n == 0 {
    return seen
  }
  let queue : Array[Int32] = [0]
  seen[0] = true
  let mut q = 0
  while q < queue.length() {
    let si = queue[q]
    q = q + 1
    for s in succ[si] {
      if s >= 0 && s < n && !seen[s] {
        seen[s] = true
        queue.push(s)
      }
    }
  }
  seen
}

///|
/// 只沿非检查点节点走，检测是否存在回路。
fn path_cycle(
  si : Int32,
  segs : Array[Segment],
  succ : Array[Array[Int32]],
  color : Array[Int32],
) -> Bool {
  if color[si] == 1 {
    return true
  }
  if color[si] == 2 {
    return false
  }
  if path_is_check(segs[si]) {
    return false
  }
  color[si] = 1
  for s in succ[si] {
    if s >= 0 && s < segs.length() && !path_is_check(segs[s]) {
      if path_cycle(s, segs, succ, color) {
        return true
      }
    }
  }
  color[si] = 2
  false
}
