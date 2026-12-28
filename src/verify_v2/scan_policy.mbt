///|
/// V2：多维度策略覆盖与 `OptWitness` 的 $O(N)$ 独立校验。
///
/// 合并区域的 $c_{\min}$ / $c_{\max}$ 由本文件的结构化递推独立重算，
/// 不使用 `@cfg` 或 `@opt`。下标空间是逆序擦除 Trace 与 Fuel 后的 M3。

///|
/// 结构化配对表。
pub(all) struct StructMapV2 {
  /// 控制头 -> 匹配 end
  end_of : Array[Int32]
  /// if -> else（无则 -1）
  else_of : Array[Int32]
  /// 每条指令处的外层结构数量
  depth_at : Array[Int32]
  /// 每条指令处的外层结构起始下标栈快照（展平）
  frame_starts : Array[Array[Int32]]
}

///|
/// 建立结构化配对表。
pub fn build_struct_map_v2(instrs : Array[@wasm.Instr]) -> StructMapV2 {
  let n = instrs.length()
  let end_of : Array[Int32] = Array::make(n, -1)
  let else_of : Array[Int32] = Array::make(n, -1)
  let depth_at : Array[Int32] = Array::make(n, 0)
  // 保持 StructMapV2 公共字段不变，避免每条指令复制整个控制栈造成的 O(N*D) 内存放大。
  // 分支目标逃逸检查在 check_coverage_v2 内以单次 O(N) 流式栈扫描完成。
  let frame_starts : Array[Array[Int32]] = Array::make(n, [])
  let stack : Array[Int32] = []
  let mut i = 0
  while i < n {
    depth_at[i] = stack.length()
    let op = instrs[i].opcode
    if op == 0x02 || op == 0x03 || op == 0x04 {
      stack.push(i)
    } else if op == 0x05 {
      if stack.length() > 0 {
        else_of[stack[stack.length() - 1]] = i
      }
    } else if op == 0x0B {
      if stack.length() > 0 {
        let s = stack.pop()
        match s {
          Some(v) => end_of[v] = i
          None => ()
        }
      }
    }
    i = i + 1
  }
  { end_of, else_of, depth_at, frame_starts, }
}

///|
/// 成本摘要。
priv struct MMV2 {
  mut end_reach : Bool
  mut end_min : Int64
  mut end_max : Int64
  exits : Array[(Int32, Int64, Int64)]
  mut func_reach : Bool
  mut func_min : Int64
  mut func_max : Int64
  mut has_loop : Bool
  mut has_call : Bool
  mut malformed : Bool
}

///|
/// 空摘要。
fn mm_empty_v2() -> MMV2 {
  {
    end_reach: false,
    end_min: 0L,
    end_max: 0L,
    exits: [],
    func_reach: false,
    func_min: 0L,
    func_max: 0L,
    has_loop: false,
    has_call: false,
    malformed: false,
  }
}

///|
/// 记录正常到达区域末尾的路径。
fn mm_record_end(mm : MMV2, mn : Int64, mx : Int64) -> Unit {
  if mm.end_reach {
    if mn < mm.end_min {
      mm.end_min = mn
    }
    if mx > mm.end_max {
      mm.end_max = mx
    }
  } else {
    mm.end_reach = true
    mm.end_min = mn
    mm.end_max = mx
  }
}

///|
/// 记录一条跳出 `depth` 层祖先的路径。
fn mm_record_exit(mm : MMV2, depth : Int32, mn : Int64, mx : Int64) -> Unit {
  let mut i = 0
  while i < mm.exits.length() {
    let (d, emn, emx) = mm.exits[i]
    if d == depth {
      let nmin = if mn < emn { mn } else { emn }
      let nmax = if mx > emx { mx } else { emx }
      mm.exits[i] = (d, nmin, nmax)
      return
    }
    i = i + 1
  }
  mm.exits.push((depth, mn, mx))
}

///|
/// 记录函数出口。
fn mm_record_func(mm : MMV2, mn : Int64, mx : Int64) -> Unit {
  if mm.func_reach {
    if mn < mm.func_min {
      mm.func_min = mn
    }
    if mx > mm.func_max {
      mm.func_max = mx
    }
  } else {
    mm.func_reach = true
    mm.func_min = mn
    mm.func_max = mx
  }
}

///|
/// 给所有路径加上区域头成本。
fn mm_add_head(mm : MMV2, head : Int64) -> Unit {
  if mm.end_reach {
    mm.end_min = mm.end_min + head
    mm.end_max = mm.end_max + head
  }
  let mut i = 0
  while i < mm.exits.length() {
    let (d, mn, mx) = mm.exits[i]
    mm.exits[i] = (d, mn + head, mx + head)
    i = i + 1
  }
  if mm.func_reach {
    mm.func_min = mm.func_min + head
    mm.func_max = mm.func_max + head
  }
}

///|
/// 合并两个分支摘要。
fn mm_combine_v2(a : MMV2, b : MMV2) -> MMV2 {
  let out = mm_empty_v2()
  out.has_loop = a.has_loop || b.has_loop
  out.has_call = a.has_call || b.has_call
  out.malformed = a.malformed || b.malformed
  if a.end_reach && b.end_reach {
    out.end_reach = true
    out.end_min = if a.end_min < b.end_min { a.end_min } else { b.end_min }
    out.end_max = if a.end_max > b.end_max { a.end_max } else { b.end_max }
  } else if a.end_reach {
    out.end_reach = true
    out.end_min = a.end_min
    out.end_max = a.end_max
  } else if b.end_reach {
    out.end_reach = true
    out.end_min = b.end_min
    out.end_max = b.end_max
  }
  for e in a.exits {
    let (d, mn, mx) = e
    mm_record_exit(out, d, mn, mx)
  }
  for e in b.exits {
    let (d, mn, mx) = e
    mm_record_exit(out, d, mn, mx)
  }
  if a.func_reach {
    mm_record_func(out, a.func_min, a.func_max)
  }
  if b.func_reach {
    mm_record_func(out, b.func_min, b.func_max)
  }
  out
}

///|
/// 显式帧状态：把 `analyze_range_v2` / `analyze_struct_v2` 改为迭代，避免深嵌套爆栈。
priv struct RangeFrameV2 {
  hi : Int32
  mut i : Int32
  is_loop : Bool
  mut cur_has : Bool
  mut cur_min : Int64
  mut cur_max : Int64
  acc : MMV2
  /// 0=root, 1=block, 2=if_then, 3=if_else
  kind : Int32
  head : Int64
  else_pos : Int32
  struct_end : Int32
  then_mm : MMV2?
}

///|
/// 把子结构摘要折入父帧。
fn fold_sub_into_frame_v2(parent : RangeFrameV2, sub : MMV2) -> Unit {
  parent.acc.has_loop = parent.acc.has_loop || sub.has_loop
  parent.acc.has_call = parent.acc.has_call || sub.has_call
  parent.acc.malformed = parent.acc.malformed || sub.malformed
  if parent.cur_has {
    if sub.func_reach {
      mm_record_func(
        parent.acc,
        parent.cur_min + sub.func_min,
        parent.cur_max + sub.func_max,
      )
    }
    for e in sub.exits {
      let (d, mn, mx) = e
      if d == 1 {
        if !parent.is_loop {
          mm_record_end(parent.acc, parent.cur_min + mn, parent.cur_max + mx)
        }
      } else {
        mm_record_exit(
          parent.acc,
          d - 1,
          parent.cur_min + mn,
          parent.cur_max + mx,
        )
      }
    }
    if sub.end_reach {
      parent.cur_min = parent.cur_min + sub.end_min
      parent.cur_max = parent.cur_max + sub.end_max
    } else {
      parent.cur_has = false
    }
  }
}

///|
/// 分析一段直接指令序列 `[lo, hi)`（迭代显式栈实现）。
fn analyze_range_v2(
  instrs : Array[@wasm.Instr],
  lo : Int32,
  hi : Int32,
  sm : StructMapV2,
  cm : @cost.CostModel,
  imported_funcs : Int32,
  is_loop : Bool,
) -> MMV2 {
  let stack : Array[RangeFrameV2] = [
    {
      hi,
      i: lo,
      is_loop,
      cur_has: true,
      cur_min: 0L,
      cur_max: 0L,
      acc: mm_empty_v2(),
      kind: 0,
      head: 0L,
      else_pos: -1,
      struct_end: -1,
      then_mm: None,
    },
  ]
  while stack.length() > 0 {
    let top = stack.length() - 1
    let f = stack[top]
    if f.i < f.hi {
      let idx = f.i
      let ins = instrs[idx]
      let op = ins.opcode
      if op == 0x02 || op == 0x03 || op == 0x04 {
        let j = if idx >= 0 && idx < sm.end_of.length() {
          sm.end_of[idx]
        } else {
          -1
        }
        if j < 0 || j >= f.hi {
          f.acc.malformed = true
          f.cur_has = false
          f.i = f.hi
        } else {
          let head = segment_cost_v2(cm, imported_funcs, ins).to_int64()
          f.i = j + 1
          if op == 0x02 {
            stack.push({
              hi: j,
              i: idx + 1,
              is_loop: false,
              cur_has: true,
              cur_min: 0L,
              cur_max: 0L,
              acc: mm_empty_v2(),
              kind: 1,
              head,
              else_pos: -1,
              struct_end: j,
              then_mm: None,
            })
          } else if op == 0x04 {
            let else_pos = sm.else_of[idx]
            let then_hi = if else_pos >= idx + 1 && else_pos < j {
              else_pos
            } else {
              j
            }
            stack.push({
              hi: then_hi,
              i: idx + 1,
              is_loop: false,
              cur_has: true,
              cur_min: 0L,
              cur_max: 0L,
              acc: mm_empty_v2(),
              kind: 2,
              head,
              else_pos: if else_pos >= idx + 1 && else_pos < j {
                else_pos
              } else {
                -1
              },
              struct_end: j,
              then_mm: None,
            })
          } else {
            let sub = mm_empty_v2()
            sub.has_loop = true
            fold_sub_into_frame_v2(f, sub)
          }
        }
      } else {
        let c = segment_cost_v2(cm, imported_funcs, ins).to_int64()
        if f.cur_has {
          f.cur_min = f.cur_min + c
          f.cur_max = f.cur_max + c
        }
        if op >= 0x10 && op <= 0x15 {
          f.acc.has_call = true
        }
        if f.cur_has {
          if op == 0x0C {
            match ins.imm {
              @wasm.Imm::Idx(l) => {
                mm_record_branch_v2(f.acc, f.is_loop, l, f.cur_min, f.cur_max)
                f.cur_has = false
              }
              _ => ()
            }
          } else if op == 0x0D || op == 0xD5 || op == 0xD6 {
            match ins.imm {
              @wasm.Imm::Idx(l) =>
                mm_record_branch_v2(f.acc, f.is_loop, l, f.cur_min, f.cur_max)
              _ => ()
            }
          } else if op == 0x0E {
            match ins.imm {
              @wasm.Imm::BrTable(targets, default) => {
                for t in targets {
                  mm_record_branch_v2(f.acc, f.is_loop, t, f.cur_min, f.cur_max)
                }
                mm_record_branch_v2(
                  f.acc,
                  f.is_loop,
                  default,
                  f.cur_min,
                  f.cur_max,
                )
                f.cur_has = false
              }
              _ => ()
            }
          } else if op == 0x0F || op == 0x12 || op == 0x13 || op == 0x15 {
            mm_record_func(f.acc, f.cur_min, f.cur_max)
            f.cur_has = false
          } else if op == 0x00 {
            mm_record_func(f.acc, f.cur_min, f.cur_max)
            f.cur_has = false
          }
        }
        f.i = idx + 1
      }
    } else {
      if f.cur_has {
        mm_record_end(f.acc, f.cur_min, f.cur_max)
      }
      let _ = stack.pop()
      if f.kind == 0 {
        return f.acc
      } else if f.kind == 1 {
        mm_add_head(f.acc, f.head)
        fold_sub_into_frame_v2(stack[stack.length() - 1], f.acc)
      } else if f.kind == 2 {
        if f.else_pos >= 0 {
          stack.push({
            hi: f.struct_end,
            i: f.else_pos + 1,
            is_loop: false,
            cur_has: true,
            cur_min: 0L,
            cur_max: 0L,
            acc: mm_empty_v2(),
            kind: 3,
            head: f.head,
            else_pos: f.else_pos,
            struct_end: f.struct_end,
            then_mm: Some(f.acc),
          })
        } else {
          let else_mm = mm_empty_v2()
          else_mm.end_reach = true
          let out = mm_combine_v2(f.acc, else_mm)
          mm_add_head(out, f.head)
          fold_sub_into_frame_v2(stack[stack.length() - 1], out)
        }
      } else {
        let then_mm = match f.then_mm {
          Some(m) => m
          None => mm_empty_v2()
        }
        let out = mm_combine_v2(then_mm, f.acc)
        mm_add_head(out, f.head)
        fold_sub_into_frame_v2(stack[stack.length() - 1], out)
      }
    }
  }
  mm_empty_v2()
}

///|
/// 记录一条分支出口。
fn mm_record_branch_v2(
  mm : MMV2,
  is_loop : Bool,
  label : Int32,
  mn : Int64,
  mx : Int64,
) -> Unit {
  if label == 0 {
    if !is_loop {
      mm_record_end(mm, mn, mx)
    }
  } else {
    mm_record_exit(mm, label, mn, mx)
  }
}

///|
/// 分析一个控制结构 `[i, j]`（含头与匹配 end）。
fn analyze_struct_v2(
  instrs : Array[@wasm.Instr],
  i : Int32,
  j : Int32,
  sm : StructMapV2,
  cm : @cost.CostModel,
  imported_funcs : Int32,
) -> MMV2 {
  let op = instrs[i].opcode
  let head = segment_cost_v2(cm, imported_funcs, instrs[i]).to_int64()
  if op == 0x02 {
    let sub = analyze_range_v2(instrs, i + 1, j, sm, cm, imported_funcs, false)
    mm_add_head(sub, head)
    return sub
  }
  if op == 0x04 {
    let else_pos = sm.else_of[i]
    let then_hi = if else_pos >= 0 { else_pos } else { j }
    let then_mm = analyze_range_v2(
      instrs,
      i + 1,
      then_hi,
      sm,
      cm,
      imported_funcs,
      false,
    )
    let else_mm = if else_pos >= 0 {
      analyze_range_v2(instrs, else_pos + 1, j, sm, cm, imported_funcs, false)
    } else {
      let m = mm_empty_v2()
      m.end_reach = true
      m
    }
    let out = mm_combine_v2(then_mm, else_mm)
    mm_add_head(out, head)
    return out
  }
  let out = mm_empty_v2()
  out.has_loop = true
  out
}

///|
/// 摘要的最短路径。
fn mm_min_v2(mm : MMV2) -> Int64 {
  let mut best : Int64? = None
  if mm.end_reach {
    best = Some(mm.end_min)
  }
  for e in mm.exits {
    let (_, mn, _) = e
    best = match best {
      Some(v) => Some(if mn < v { mn } else { v })
      None => Some(mn)
    }
  }
  if mm.func_reach {
    best = match best {
      Some(v) => Some(if mm.func_min < v { mm.func_min } else { v })
      None => Some(mm.func_min)
    }
  }
  match best {
    Some(v) => v
    None => 0L
  }
}

///|
/// 摘要的最长路径。
fn mm_max_v2(mm : MMV2) -> Int64 {
  let mut best : Int64? = None
  if mm.end_reach {
    best = Some(mm.end_max)
  }
  for e in mm.exits {
    let (_, _, mx) = e
    best = match best {
      Some(v) => Some(if mx > v { mx } else { v })
      None => Some(mx)
    }
  }
  if mm.func_reach {
    best = match best {
      Some(v) => Some(if mm.func_max > v { mm.func_max } else { v })
      None => Some(mm.func_max)
    }
  }
  match best {
    Some(v) => v
    None => 0L
  }
}

///|
/// 区域分类。
#derive(Eq)
pub(all) enum RegionClassV2 {
  /// `block` / `if` 自平衡区域
  BlockRegion
  /// 循环体区域（不含 loop 头与匹配 end）
  LoopBody
  /// 不对齐
  Invalid
}

///|
/// 判定区域是否是规范结构区域。
pub fn classify_region_v2(
  m3 : Array[@wasm.Instr],
  sm : StructMapV2,
  start : Int32,
  end : Int32,
) -> RegionClassV2 {
  if start < 0 || end > m3.length() || start >= end {
    return RegionClassV2::Invalid
  }
  if m3[start].opcode == 0x02 || m3[start].opcode == 0x04 {
    let j = sm.end_of[start]
    if j + 1 == end {
      return RegionClassV2::BlockRegion
    }
  }
  if start > 0 && m3[start - 1].opcode == 0x03 {
    let j = sm.end_of[start - 1]
    if j == end {
      return RegionClassV2::LoopBody
    }
  }
  RegionClassV2::Invalid
}

///|
/// 独立重算一个合并区域的最短/最长无环成本。
pub fn region_minmax_v2(
  m3 : Array[@wasm.Instr],
  sm : StructMapV2,
  cm : @cost.CostModel,
  imported_funcs : Int32,
  start : Int32,
  end : Int32,
  class : RegionClassV2,
) -> (Int64, Int64, Bool) {
  match class {
    RegionClassV2::Invalid => (0L, 0L, false)
    RegionClassV2::BlockRegion => {
      let mm = analyze_struct_v2(
        m3,
        start,
        sm.end_of[start],
        sm,
        cm,
        imported_funcs,
      )
      if mm.malformed || mm.has_loop || mm.has_call {
        return (0L, 0L, false)
      }
      let end_cost = segment_cost_v2(cm, imported_funcs, m3[end - 1]).to_int64()
      (mm_min_v2(mm) + end_cost, mm_max_v2(mm) + end_cost, true)
    }
    RegionClassV2::LoopBody => {
      let mm = analyze_range_v2(m3, start, end, sm, cm, imported_funcs, false)
      if mm.malformed || mm.has_loop || mm.has_call {
        return (0L, 0L, false)
      }
      (mm_min_v2(mm), mm_max_v2(mm), true)
    }
  }
}

///|
/// V2 覆盖检查的结果。
pub(all) struct CoverageV2 {
  /// 计费点数量
  charge_points : Int64
  /// 独立重算的最大单点金额
  max_segment_cost : Int64
}

///|
/// 检查一个函数的计费覆盖、合并区域与动态成本调用。
pub fn check_coverage_v2(
  m3 : Array[@wasm.Instr],
  scan : FuelScanV2,
  fw : @cert.FuncOptWitness?,
  policy : @cost.PolicyIdentity,
  flags : PolicyFlags,
  abi : AbiV2,
  cm : @cost.CostModel,
  violations : Array[ViolationV2],
  func_index : Int32,
) -> CoverageV2 {
  if !flags.has_fuel {
    return { charge_points: 0L, max_segment_cost: 0L, }
  }
  let sm = build_struct_map_v2(m3)
  let regions : Array[@cert.CoalesceRegion] = match fw {
    Some(w) => w.coalesced_regions
    None => []
  }
  let max_slack = match policy.opt {
    Some(o) => o.max_coalesce_slack
    None => 0L
  }
  let policy_seg_max = match policy.fuel {
    Some(f) => f.max_segment_cost
    None => 0L
  }
  if regions.length() > m3.length() + 1 {
    push_violation(
      violations,
      VF_604,
      func_index,
      -1,
      "合并区域数量超过函数体指令数，见证不可信",
    )
  }
  let coalesce_allowed = match policy.opt {
    Some(o) => o.coalesce
    None => false
  }
  let loop_allowed = match policy.opt {
    Some(o) => o.loop_consolidate
    None => false
  }
  if regions.length() > 0 && !coalesce_allowed {
    push_violation(
      violations,
      VF_604,
      func_index,
      -1,
      "策略未启用区域合并，见证却登记了合并区域",
    )
    return { charge_points: 0L, max_segment_cost: 0L, }
  }
  // 区域互不重叠。
  let valid_regions : Array[Bool] = Array::make(regions.length(), true)
  let mut ri = 0
  while ri < regions.length() {
    let r = regions[ri]
    if r.start_idx < 0 || r.end_idx > m3.length() || r.start_idx >= r.end_idx {
      push_violation(
        violations,
        VF_604,
        func_index,
        r.start_idx,
        "合并区域越界",
      )
      valid_regions[ri] = false
    }
    let mut rj = ri + 1
    while rj < regions.length() {
      let q = regions[rj]
      if r.start_idx < q.end_idx && q.start_idx < r.end_idx {
        push_violation(
          violations,
          VF_604,
          func_index,
          r.start_idx,
          "合并区域相互重叠",
        )
        valid_regions[ri] = false
      }
      rj = rj + 1
    }
    ri = ri + 1
  }
  // 扣费表：同一位置取第一次出现。
  let charge_map : Map[Int32, (Int64, Bool)] = Map([])
  for (pos, amount, has_check) in scan.charges {
    if !charge_map.contains(pos) {
      charge_map.set(pos, (amount, has_check))
    } else {
      push_violation(
        violations,
        VF_203,
        func_index,
        pos,
        "同一位置存在多条扣费记录",
      )
    }
  }
  let used : Map[Int32, Bool] = Map([])
  // 先单次 O(N) 流式扫描各有效非重叠区域的分支目标，避免 O(N*D) 控制栈快照克隆。
  let class_of : Array[RegionClassV2] = Array::make(
    regions.length(),
    RegionClassV2::Invalid,
  )
  let region_start_map : Map[Int32, Int32] = Map([])
  ri = 0
  while ri < regions.length() {
    let r = regions[ri]
    if valid_regions[ri] {
      let class = classify_region_v2(m3, sm, r.start_idx, r.end_idx)
      class_of[ri] = class
      if class == RegionClassV2::Invalid {
        push_violation(
          violations,
          VF_604,
          func_index,
          r.start_idx,
          "合并区域不是对齐的 block/if 或循环体区域",
        )
        valid_regions[ri] = false
      } else if class == RegionClassV2::LoopBody && !loop_allowed {
        push_violation(
          violations,
          VF_604,
          func_index,
          r.start_idx,
          "策略未启用循环体检查点精简，见证却登记了循环体区域",
        )
        valid_regions[ri] = false
      } else {
        region_start_map.set(r.start_idx, ri)
      }
    }
    ri = ri + 1
  }
  let live_frames : Array[Int32] = []
  let mut active_ri = -1
  let mut active_end = -1
  let mut active_lower = 0
  let mut sk = 0
  while sk < m3.length() {
    if active_ri >= 0 && sk >= active_end {
      active_ri = -1
    }
    if active_ri < 0 {
      match region_start_map.get(sk) {
        Some(cand) => {
          let r = regions[cand]
          if r.end_idx > sk {
            active_ri = cand
            active_end = r.end_idx
            active_lower = if class_of[cand] == RegionClassV2::LoopBody {
              -1
            } else {
              r.start_idx
            }
          }
        }
        None => ()
      }
    }
    let op = m3[sk].opcode
    if active_ri >= 0 {
      if op == 0x03 {
        push_violation(
          violations,
          VF_601,
          func_index,
          sk,
          "合并区域含 loop，违反无环前提",
        )
        valid_regions[active_ri] = false
      }
      if op >= 0x10 && op <= 0x15 {
        push_violation(
          violations,
          VF_602,
          func_index,
          sk,
          "合并区域含调用指令",
        )
        valid_regions[active_ri] = false
      }
      if dyn_kind_v2_verify(op) >= 0 {
        push_violation(
          violations,
          VF_602,
          func_index,
          sk,
          "合并区域含动态成本指令",
        )
        valid_regions[active_ri] = false
      }
      if op == 0x0C ||
        op == 0x0D ||
        op == 0x0E ||
        op == 0xD5 ||
        op == 0xD6 ||
        op == 0xFB18 ||
        op == 0xFB19 {
        let labels : Array[Int32] = []
        match m3[sk].imm {
          @wasm.Imm::Idx(l) => labels.push(l)
          @wasm.Imm::BrOnCast(_, l, _, _) => labels.push(l)
          @wasm.Imm::BrTable(ts, d) => {
            for t in ts {
              labels.push(t)
            }
            labels.push(d)
          }
          _ => ()
        }
        for l in labels {
          let ti = live_frames.length() - 1 - l
          if ti < 0 {
            push_violation(
              violations,
              VF_601,
              func_index,
              sk,
              "合并区域内的分支目标越界",
            )
            valid_regions[active_ri] = false
          } else if live_frames[ti] < active_lower {
            push_violation(
              violations,
              VF_601,
              func_index,
              sk,
              "合并区域内的分支跳出区域",
            )
            valid_regions[active_ri] = false
          }
        }
      }
    }
    if op == 0x02 || op == 0x03 || op == 0x04 {
      live_frames.push(sk)
    } else if op == 0x0B {
      if live_frames.length() > 0 {
        let _ = live_frames.pop()
      }
    }
    sk = sk + 1
  }
  // 区域成本与见证校验。
  ri = 0
  while ri < regions.length() {
    let r = regions[ri]
    if valid_regions[ri] {
      let class = class_of[ri]
      let (min_cost, max_cost, ok) = region_minmax_v2(
        m3,
        sm,
        cm,
        abi.n_imp_f,
        r.start_idx,
        r.end_idx,
        class,
      )
      if !ok {
        push_violation(
          violations,
          VF_602,
          func_index,
          r.start_idx,
          "合并区域含循环/调用/动态成本或结构无法解析",
        )
        valid_regions[ri] = false
      } else {
        if r.min_cost != min_cost || r.max_cost != max_cost {
          push_violation(
            violations,
            VF_604,
            func_index,
            r.start_idx,
            "见证的 min_cost/max_cost 与独立重算不一致",
          )
        }
        if r.hoisted_cost < max_cost {
          push_violation(
            violations,
            VF_603,
            func_index,
            r.start_idx,
            "hoisted_cost 小于独立重算的最长路径成本",
          )
        }
        if r.hoisted_cost > policy_seg_max || max_cost - min_cost > max_slack {
          push_violation(
            violations,
            VF_604,
            func_index,
            r.start_idx,
            "预扣超过最大段成本或松弛超过 max_coalesce_slack",
          )
        }
        match charge_map.get(r.start_idx) {
          Some((amount, has_check)) => {
            used.set(r.start_idx, true)
            if amount < r.hoisted_cost {
              push_violation(
                violations,
                VF_202,
                func_index,
                r.start_idx,
                "区域入口扣费低于 hoisted_cost",
              )
            }
            if !has_check {
              push_violation(
                violations,
                VF_204,
                func_index,
                r.start_idx,
                "区域入口缺少检查",
              )
            }
          }
          None =>
            push_violation(
              violations,
              VF_201,
              func_index,
              r.start_idx,
              "区域入口缺少扣费点",
            )
        }
      }
    }
    ri = ri + 1
  }
  // 非区域分段。
  let mut max_charge : Int64 = 0L
  for seg in scan.segments {
    let mut removed = false
    for r in regions {
      if seg.start >= r.start_idx && seg.start < r.end_idx {
        removed = true
      }
    }
    if removed {
      continue
    }
    if seg.cost < 0 {
      push_violation(
        violations,
        VF_202,
        func_index,
        seg.start,
        "分段成本超出 i32 上界",
      )
      continue
    }
    let mut expected = seg.cost.to_int64()
    for r in regions {
      if r.start_idx != seg.start &&
        r.start_idx >= seg.start &&
        r.start_idx < seg.start + seg.length &&
        r.start_idx < m3.length() &&
        (m3[r.start_idx].opcode == 0x02 || m3[r.start_idx].opcode == 0x04) {
        expected = expected -
          segment_cost_v2(cm, abi.n_imp_f, m3[r.start_idx]).to_int64()
      }
    }
    if expected < 0L {
      expected = 0L
    }
    let needs_check = if flags.is_lazy {
      seg.is_loop_head || seg.is_entry || seg.call_target >= 0
    } else {
      true
    }
    match charge_map.get(seg.start) {
      Some((amount, has_check)) => {
        used.set(seg.start, true)
        if amount < expected {
          push_violation(
            violations,
            VF_202,
            func_index,
            seg.start,
            "分段扣费低于独立重算的分段成本",
          )
        }
        if policy_seg_max > 0L && amount > expected && amount > policy_seg_max {
          push_violation(
            violations,
            VF_202,
            func_index,
            seg.start,
            "非合并分段被超额扣费且超过策略 max_segment_cost",
          )
        }
        if needs_check && !has_check {
          push_violation(
            violations,
            VF_204,
            func_index,
            seg.start,
            "检查点分段缺少检查",
          )
        }
      }
      None =>
        push_violation(
          violations,
          VF_201,
          func_index,
          seg.start,
          "分段起点缺少扣费点",
        )
    }
  }
  // 入口检查：LFS-1 §4.8 要求 lazy 模式下函数第一条指令前必须有检查，不受零成本前缀影响。
  if m3.length() > 0 {
    if flags.is_lazy {
      match charge_map.get(0) {
        Some((amount, has_check)) =>
          if !has_check {
            push_violation(
              violations,
              VF_204,
              func_index,
              0,
              "函数入口缺少检查",
            )
          } else if amount == 0L {
            // S-LAZY 零金额入口检查点不属于任何分段，标记为已消费避免误报 VF_203。
            used.set(0, true)
          }
        None =>
          push_violation(
            violations,
            VF_201,
            func_index,
            0,
            "函数入口缺少扣费点",
          )
      }
    } else {
      let mut has_entry_point = false
      for r in regions {
        if r.start_idx == 0 {
          has_entry_point = true
        }
      }
      for seg in scan.segments {
        if seg.start == 0 {
          has_entry_point = true
        }
      }
      if has_entry_point {
        match charge_map.get(0) {
          Some((_, has_check)) =>
            if !has_check {
              push_violation(
                violations,
                VF_204,
                func_index,
                0,
                "函数入口缺少检查",
              )
            }
          None =>
            push_violation(
              violations,
              VF_201,
              func_index,
              0,
              "函数入口缺少扣费点",
            )
        }
      }
    }
  }
  // 游离扣费点。
  for (pos, _, _) in scan.charges {
    let mut known = match used.get(pos) {
      Some(v) => v
      None => false
    }
    if !known {
      for r in regions {
        if r.start_idx == pos {
          known = true
        }
      }
    }
    if !known {
      push_violation(
        violations,
        VF_203,
        func_index,
        pos,
        "扣费点不在任何分段或区域入口",
      )
    }
  }
  // 动态成本辅助调用：每个动态点前必须恰有一条正确种类的辅助调用（重复即报 VF_205）。
  let dyn_by_pos : Map[Int32, Int32] = Map([])
  let dyn_counts : Map[Int32, Int32] = Map([])
  for (pos, target) in scan.dyn_calls {
    let prev = match dyn_counts.get(pos) {
      Some(c) => c
      None => 0
    }
    dyn_counts.set(pos, prev + 1)
    if prev == 0 {
      dyn_by_pos.set(pos, target)
    }
  }
  let site_positions : Map[Int32, Bool] = Map([])
  for (pos, code) in scan.dyn_sites {
    site_positions.set(pos, true)
    let want = match dyn_kind_v2_verify(code) {
      0 => abi.f_dyn_grow
      1 => abi.f_dyn_bulk8
      2 => abi.f_dyn_bulk1
      _ => abi.f_dyn_table_fill
    }
    let count = match dyn_counts.get(pos) {
      Some(c) => c
      None => 0
    }
    if count == 0 {
      push_violation(
        violations,
        VF_205,
        func_index,
        pos,
        "动态成本指令前缺少辅助调用",
      )
    } else if count > 1 {
      push_violation(
        violations,
        VF_205,
        func_index,
        pos,
        "动态成本指令前存在重复辅助调用",
      )
    } else {
      match dyn_by_pos.get(pos) {
        Some(target) =>
          if target != want {
            push_violation(
              violations,
              VF_205,
              func_index,
              pos,
              "动态成本指令前的辅助调用种类错误",
            )
          }
        None => ()
      }
    }
  }
  for (pos, _) in scan.dyn_calls {
    if !site_positions.contains(pos) {
      push_violation(
        violations,
        VF_205,
        func_index,
        pos,
        "辅助调用不在任何动态成本指令之前",
      )
    }
  }
  for (_, amount, _) in scan.charges {
    if amount > max_charge {
      max_charge = amount
    }
  }
  {
    charge_points: scan.charges.length().to_int64(),
    max_segment_cost: max_charge,
  }
}

///|
/// 独立校验 NaN 格省略站点。
pub fn check_nan_elision_v2(
  m0 : Array[@wasm.Instr],
  sites : Array[@cert.ElidedNanSite],
  violations : Array[ViolationV2],
  func_index : Int32,
) -> Unit {
  for s in sites {
    let idx = s.instr_idx
    if idx < 0 || idx >= m0.length() {
      push_violation(
        violations,
        VF_606,
        func_index,
        idx,
        "省略站点下标越界",
      )
      continue
    }
    let op = m0[idx].opcode
    let is_f32 = @wasm.needs_nan_canon_f32(op)
    let is_f64 = @wasm.needs_nan_canon_f64(op)
    if !is_f32 && !is_f64 {
      push_violation(
        violations,
        VF_606,
        func_index,
        idx,
        "省略站点不是 A/B 类浮点产生指令",
      )
      continue
    }
    let mut consumer = idx + 1
    if consumer < m0.length() {
      let cop = m0[consumer].opcode
      if cop == 0x20 ||
        cop == 0x23 ||
        cop == 0x41 ||
        cop == 0x42 ||
        cop == 0x43 ||
        cop == 0x44 {
        consumer = consumer + 1
      }
    }
    let valid = if consumer < m0.length() {
      let cop = m0[consumer].opcode
      if is_f32 {
        cop >= 0x5B && cop <= 0x60
      } else {
        cop >= 0x61 && cop <= 0x66
      }
    } else {
      false
    }
    if !valid {
      push_violation(
        violations,
        VF_606,
        func_index,
        idx,
        "省略站点未直接流入同类型浮点比较，结果可能泄漏",
      )
    }
  }
}
