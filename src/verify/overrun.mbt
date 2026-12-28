///|
/// V5：bounded-lazy 超额上界的独立重算（第二轮基线 R-04）。
///
/// 证书里的 `max_overrun_fuel` 不能只是插桩器自称的数字。这里从**擦除后的
/// 函数体**独立重建检查点划分，并在**分段级控制流图**上按真实可执行路径
/// 重算：从任一检查点之后到下一个真正经过的检查点之前，最多还会执行多少成本。
///
/// 旧实现按线性分段表累计，遇到检查点就重置。问题在于“表里有检查点”不等于
/// “这条路径会经过它”：`if/else` 只有一支含调用时，另一支会跳过该检查点，
/// 而线性扫描仍在那里重置，得到**偏小**的上界。现在改为：
/// - 分支按后继边合并，检查点只在路径真正到达时重置；
/// - `br` / `br_if` / `br_table` 的跳转目标按结构化标签解析；
/// - 不可达分段不参与计算；
/// - 非检查点回路（若存在）一律判“不可证明”，返回 -1，由 V4 拒绝。
///
/// 关键点是数据来源不同：插桩器用树形递归的规划结果；这里用平铺线扫的
/// `ScanResult.segments` 与独立的标签栈。两者是本项目里已有的两条独立实现
/// 路径（ADR-008 的结构隔离）。
///
/// 口径与 `plan::FuncPlan::max_overrun_fuel` 一致：
/// - 检查点 = 环头 ∪ 函数入口 ∪ 含内部调用的分段；
/// - 从检查点开始累计（含该检查点自身成本），遇到下一个检查点即重置；
/// - 全部函数的路径上界取最大值。
///
/// strict 下恒为 0：检查紧跟扣费，耗尽发生在该段业务指令之前。
pub fn recompute_max_overrun(
  scans : Array[ScanResult],
  is_lazy : Bool,
) -> Int32 {
  // strict：检查紧跟扣费，耗尽发生在该段业务指令执行之前，超额恒为 0。
  // 这与 `instrument` 在 strict 下把 `max_overrun_fuel` 记为 0 的口径一致。
  if !is_lazy {
    return 0
  }
  let mut global_best = 0
  for scan in scans {
    let v = max_overrun_one(scan)
    if v < 0 {
      return -1
    }
    if v > global_best {
      global_best = v
    }
  }
  global_best
}

///|
/// 分段级控制流图。
priv struct OverCfg {
  /// 擦除后的指令序列
  instrs : Array[@wasm.Instr]
  /// 重新切分得到的分段
  segs : Array[SegReq]
  /// 指令位置 -> 所属分段下标（不属于任何分段为 -1）
  seg_at : Array[Int32]
  /// `if` 开括号位置 -> 匹配的 `else` 位置（无 else 为 -1）
  else_of : Array[Int32]
  /// 结构开括号位置 -> 匹配的 `end` 位置
  end_of : Array[Int32]
  /// `else` 位置 -> 匹配的 `end` 位置
  else_after : Array[Int32]
  /// 分支位置 -> 解析后的跳转目标（指令下标；函数末尾为指令总数）
  jumps : Array[Array[Int32]]
  /// 结构无法解析时为 false；此时上界不可证明
  mut provable : Bool
}

///|
/// 构造一个函数的分段级 CFG。
fn build_over_cfg(instrs : Array[@wasm.Instr], segs : Array[SegReq]) -> OverCfg {
  let n = instrs.length()
  let else_of : Array[Int32] = Array::make(n, -1)
  let end_of : Array[Int32] = Array::make(n, -1)
  let else_after : Array[Int32] = Array::make(n, -1)
  let stack : Array[Int32] = []
  let mut sp = 0
  // 第一遍：配平结构开闭，记录 else/end 位置。
  let mut i = 0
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
  // 第二遍：解析分支目标。标签栈与第一遍同构，但此时 end 位置已全部就绪。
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
          let t = label_target(instrs, end_of, stack, sp, l)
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
            let t = label_target(instrs, end_of, stack, sp, l)
            if t < 0 {
              provable = false
            } else {
              jumps[i].push(t)
            }
          }
          let t = label_target(instrs, end_of, stack, sp, d)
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
  // 指令位置 -> 分段下标
  let seg_at : Array[Int32] = Array::make(n, -1)
  let mut si = 0
  for seg in segs {
    let mut p = seg.start
    let e = seg.start + seg.length
    while p < e && p < n {
      seg_at[p] = si
      p = p + 1
    }
    si = si + 1
  }
  { instrs, segs, seg_at, else_of, end_of, else_after, jumps, provable, }
}

///|
/// 把标签深度解析为跳转目标（指令下标）。
///
/// - 指向 `loop` 的标签：目标为循环体第一条指令（环头之前的那条 `loop`
///   已属于上一分段，环头分段从 `op + 1` 开始）；
/// - 指向 block / if 的标签：目标为匹配 `end` 之后；
/// - 指向函数级标签：目标为指令总数（等价于 `return`）。
fn label_target(
  instrs : Array[@wasm.Instr],
  end_of : Array[Int32],
  stack : Array[Int32],
  sp : Int32,
  depth : Int32,
) -> Int32 {
  if depth < 0 {
    return -1
  }
  if depth == sp {
    // 函数体自身的标签
    return instrs.length()
  }
  if depth > sp {
    return -1
  }
  let k = sp - 1 - depth
  let op = stack[k]
  if instrs[op].opcode == 0x03 {
    op + 1
  } else if end_of[op] < 0 {
    -1
  } else {
    end_of[op] + 1
  }
}

///|
/// 从 `pos` 起找下一个有分段的指令，返回分段下标；没有则返回 -1（退出）。
fn next_seg(cfg : OverCfg, pos : Int32) -> Int32 {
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
/// 追加一个后继（去重，忽略 -1）。
fn push_unique(arr : Array[Int32], v : Int32) -> Unit {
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
/// 分段的后继集合。
fn succs(cfg : OverCfg, si : Int32) -> Array[Int32] {
  let out : Array[Int32] = []
  let seg = cfg.segs[si]
  let last = seg.start + seg.length - 1
  if last < 0 || last >= cfg.instrs.length() {
    cfg.provable = false
    return out
  }
  let code = cfg.instrs[last].opcode
  if code == 0x04 {
    // if：then 与 else（无 else 时两条路径汇合到 end 之后）
    let end = cfg.end_of[last]
    if end < 0 {
      cfg.provable = false
      return out
    }
    let after = next_seg(cfg, end + 1)
    let els = cfg.else_of[last]
    if els >= 0 {
      let then_s = if last + 1 >= els { after } else { next_seg(cfg, last + 1) }
      let else_s = if els + 1 >= end { after } else { next_seg(cfg, els + 1) }
      push_unique(out, then_s)
      push_unique(out, else_s)
    } else {
      let then_s = if last + 1 >= end { after } else { next_seg(cfg, last + 1) }
      push_unique(out, then_s)
      push_unique(out, after)
    }
  } else if code == 0x05 {
    // else 段结束于 then 分支末尾：落到 if 的 end 之后
    let end = cfg.else_after[last]
    if end < 0 {
      cfg.provable = false
    } else {
      push_unique(out, next_seg(cfg, end + 1))
    }
  } else if code == 0x02 || code == 0x03 {
    // block / loop：进入分支体
    push_unique(out, next_seg(cfg, last + 1))
  } else if code == 0x0C ||
    code == 0x0D ||
    code == 0x0E ||
    code == 0xD5 ||
    code == 0xD6 {
    // br / br_if / br_table / br_on_null / br_on_non_null：跳到解析后的目标
    if cfg.jumps[last].length() == 0 {
      cfg.provable = false
    }
    for t in cfg.jumps[last] {
      push_unique(out, next_seg(cfg, t))
    }
    if code == 0x0D || code == 0xD5 || code == 0xD6 {
      // 条件分支不成立时落到下一条
      push_unique(out, next_seg(cfg, last + 1))
    }
  } else if code == 0x0F || code == 0x12 || code == 0x13 || code == 0x00 {
    // return / return_call / return_call_indirect / unreachable：没有后继
    ()
  } else {
    // 普通指令：落到下一条所在分段
    push_unique(out, next_seg(cfg, last + 1))
  }
  out
}

///|
/// 分段是否检查点（与 `Segment::is_check_point` 同口径，独立写出）。
fn seg_is_check(seg : SegReq) -> Bool {
  seg.is_loop_head || seg.is_entry || seg.call_target >= 0
}

///|
/// 从函数入口分段出发的可达分段集合。
fn reachable_from_entry(cfg : OverCfg) -> Array[Bool] {
  let n = cfg.segs.length()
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
    for s in succs(cfg, si) {
      if s >= 0 && s < n && !seen[s] {
        seen[s] = true
        queue.push(s)
      }
    }
  }
  seen
}

///|
/// 从 `si`（含）到下一个检查点（不含）之间可累计的最大成本（迭代 DFS，无栈溢出风险）。
///
/// 检查点本身返回 0：它的成本由到达它的那条路径的上界式子计入。
/// 非检查点回路、负成本（溢出哨兵）或累加溢出 `i32::MAX` 均返回 -1（不可证明）。
/// `color` 为 1 表示正在显式 DFS 栈上，2 表示已完成并写入 `memo`。
fn pre_of(
  cfg : OverCfg,
  start : Int32,
  color : Array[Int32],
  memo : Array[Int32],
) -> Int32 {
  if start < 0 || start >= cfg.segs.length() {
    return 0
  }
  if seg_is_check(cfg.segs[start]) {
    return 0
  }
  if color[start] == 2 {
    return memo[start]
  }
  if color[start] == 1 {
    return -1
  }
  // 显式帧：(节点, 邻接表, 下一个待访问后继下标, 当前最大后继成本)
  let stack : Array[(Int32, Array[Int32], Int32, Int64)] = []
  color[start] = 1
  stack.push((start, succs(cfg, start), 0, 0L))
  while stack.length() > 0 {
    let top = stack.length() - 1
    let (si, ss, idx, best) = stack[top]
    if idx < ss.length() {
      stack[top] = (si, ss, idx + 1, best)
      let s = ss[idx]
      if s < 0 || s >= cfg.segs.length() || seg_is_check(cfg.segs[s]) {
        continue
      }
      if color[s] == 1 {
        return -1
      }
      if color[s] == 2 {
        let v = memo[s].to_int64()
        if v < 0L {
          return -1
        }
        if v > best {
          stack[top] = (si, ss, idx + 1, v)
        }
      } else {
        color[s] = 1
        stack.push((s, succs(cfg, s), 0, 0L))
      }
    } else {
      let cost = cfg.segs[si].cost.to_int64()
      if cost < 0L || best > 2147483647L - cost {
        return -1
      }
      let val = (cost + best).to_int()
      memo[si] = val
      color[si] = 2
      let _ = stack.pop()
      if stack.length() > 0 {
        let ptop = stack.length() - 1
        let (psi, pss, pidx, pbest) = stack[ptop]
        if val.to_int64() > pbest {
          stack[ptop] = (psi, pss, pidx, val.to_int64())
        }
      }
    }
  }
  memo[start]
}

///|
/// 单函数路径级超额上界；不可证明返回 -1。
fn max_overrun_one(scan : ScanResult) -> Int32 {
  if scan.segments.length() == 0 {
    return 0
  }
  for seg in scan.segments {
    if seg.cost < 0 {
      return -1
    }
  }
  let cfg = build_over_cfg(scan.erased, scan.segments)
  if !cfg.provable {
    return -1
  }
  let reach = reachable_from_entry(cfg)
  let color : Array[Int32] = Array::make(cfg.segs.length(), 0)
  let memo : Array[Int32] = Array::make(cfg.segs.length(), 0)
  let mut best : Int64 = 0L
  let mut si = 0
  while si < cfg.segs.length() {
    if reach[si] && seg_is_check(cfg.segs[si]) {
      let cost = cfg.segs[si].cost.to_int64()
      let mut pmax : Int64 = 0L
      for s in succs(cfg, si) {
        let v = pre_of(cfg, s, color, memo)
        if v < 0 {
          return -1
        }
        if v.to_int64() > pmax {
          pmax = v.to_int64()
        }
      }
      if cost < 0L || pmax > 2147483647L - cost {
        return -1
      }
      let total = cost + pmax
      if total > best {
        best = total
      }
    }
    si = si + 1
  }
  // 入口检查点不在分段表里时（零成本前缀被丢弃，R-02），它位于位置 0，
  // 后继是第一个登记分段；入口到下一检查点的累计成本是 `pre_of(0)`。
  if cfg.segs.length() > 0 && cfg.segs[0].start > 0 && reach[0] {
    let v = pre_of(cfg, 0, color, memo)
    if v < 0 {
      return -1
    }
    if v.to_int64() > best {
      best = v.to_int64()
    }
  }
  if !cfg.provable || best > 2147483647L {
    return -1
  }
  best.to_int()
}
