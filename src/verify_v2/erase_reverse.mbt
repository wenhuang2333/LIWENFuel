///|
/// V3：逆序擦除 `Trace -> Fuel -> Stack -> Quota -> NaN`。
///
/// 每一步只识别并剥除该 Pass 在规范组合序中最后加入的片段。擦除是
/// 确定性的 $O(N)$ 线扫，不重跑任何生产端规划器；最后编码的结果必须与
/// 原始模块逐字节相同（定理 3.3）。

///|
/// 独立重新切分得到的分段。
pub(all) struct SegV2 {
  /// 起点
  start : Int32
  /// 长度
  length : Int32
  /// 成本
  cost : Int32
  /// 环头
  is_loop_head : Bool
  /// 函数入口
  is_entry : Bool
  /// 段内最后一条调用的目标（无则 -1）
  call_target : Int32
}

///|
/// Fuel 擦除与重切分结果。
pub(all) struct FuelScanV2 {
  /// 擦除全部 Fuel 片段后的函数体指令（即 M3）
  m3 : Array[@wasm.Instr]
  /// 扣费记录：(位置, 金额, 是否带检查)
  charges : Array[(Int32, Int64, Bool)]
  /// 重新切分的分段
  segments : Array[SegV2]
  /// 最大分段成本
  max_segment_cost : Int64
  /// 动态辅助调用：(位置, 函数索引)
  dyn_calls : Array[(Int32, Int32)]
  /// 动态成本指令：(位置, 操作码)
  dyn_sites : Array[(Int32, Int32)]
}

///|
/// 栈守卫剥离后提取的检查权重。
pub(all) struct StackInfoV2 {
  /// 提交权重
  commit_weight : Int32
  /// 检查权重
  check_weight : Int32
  /// 包裹 block 的位置
  wrapper_start : Int32
  /// 包裹 block 的匹配 end 位置
  wrapper_end : Int32
}

///|
/// LFS-1 片段成本（导入调用使用固定权重，动态常数部分并入分段）。
pub fn segment_cost_v2(
  cm : @cost.CostModel,
  imported_funcs : Int32,
  ins : @wasm.Instr,
) -> Int32 {
  if ins.opcode == 0x10 {
    match ins.imm {
      @wasm.Imm::Idx(i) =>
        if i < imported_funcs {
          cm.import_call_cost
        } else {
          cm.cost_of(0x10)
        }
      _ => cm.cost_of(0x10)
    }
  } else {
    cm.segment_cost(ins.opcode)
  }
}

///|
/// 是否为终结指令（与 LFS-1 §4.4 的切分口径一致）。
fn is_terminator_v2(code : Int32) -> Bool {
  match code {
    0x0C | 0x0D | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 | 0xD5 | 0xD6 => true
    _ => false
  }
}

///|
/// 是否为无条件转移。
fn is_unconditional_v2(code : Int32) -> Bool {
  match code {
    0x0C | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 => true
    _ => false
  }
}

///|
/// 累加分段成本（`Int64` 防溢出，超过 `i32::MAX` 时饱和到 `2147483648L` 哨兵）。
fn add_seg_cost_v2(cur : Int64, add : Int32) -> Int64 {
  let c = add.to_int64()
  if cur > 2147483647L || c < 0L || cur > 2147483647L - c {
    2147483648L
  } else {
    cur + c
  }
}

///|
/// 登记一个成本大于零的分段；溢出 `i32::MAX` 或负成本时以 `cost = -1` 标记。
fn flush_seg_v2(
  out : Array[SegV2],
  start : Int32,
  end_pos : Int32,
  cost : Int64,
  is_loop : Bool,
  entry_hint : Bool,
  call_target : Int32,
) -> Unit {
  if cost != 0L && end_pos > start {
    let stored = if cost < 0L || cost > 2147483647L {
      -1
    } else {
      cost.to_int()
    }
    out.push({
      start,
      length: end_pos - start,
      cost: stored,
      is_loop_head: is_loop,
      is_entry: entry_hint || start == 0,
      call_target,
    })
  }
}

///|
/// 平铺线扫重新切分 M3。
pub fn rescan_v2(
  instrs : Array[@wasm.Instr],
  cm : @cost.CostModel,
  imported_funcs : Int32,
) -> Array[SegV2] {
  let out : Array[SegV2] = []
  let mut seg_start = 0
  let mut seg_cost : Int64 = 0L
  let mut seg_is_loop = false
  let mut seen = false
  let mut seg_call_target = -1
  // 待标记环头的 loop 控制深度栈；零成本指令不消费，退出对应 loop 时弹出。
  let loop_head_depths : Array[Int32] = []
  let mut ctrl_depth = 0
  let mut dead = false
  let mut dead_depth = 0
  let mut i = 0
  while i < instrs.length() {
    let ins = instrs[i]
    let code = ins.opcode
    if code == 0x02 || code == 0x03 || code == 0x04 {
      if !dead {
        if !seen {
          seg_start = i
        }
        seg_cost = add_seg_cost_v2(
          seg_cost,
          segment_cost_v2(cm, imported_funcs, ins),
        )
        if loop_head_depths.length() > 0 && seg_cost > 0L {
          seg_is_loop = true
          loop_head_depths.clear()
        }
        seen = true
      } else {
        dead_depth = dead_depth + 1
      }
      flush_seg_v2(
        out,
        seg_start,
        i + 1,
        seg_cost,
        seg_is_loop,
        i == 0,
        seg_call_target,
      )
      seg_cost = 0L
      seg_is_loop = false
      seg_call_target = -1
      seen = false
      if !dead {
        ctrl_depth = ctrl_depth + 1
        if code == 0x03 {
          loop_head_depths.push(ctrl_depth)
        }
      }
      i = i + 1
    } else if code == 0x05 {
      if !dead {
        if !seen {
          seg_start = i
        }
        seg_cost = add_seg_cost_v2(
          seg_cost,
          segment_cost_v2(cm, imported_funcs, ins),
        )
        if loop_head_depths.length() > 0 && seg_cost > 0L {
          seg_is_loop = true
          loop_head_depths.clear()
        }
        seen = true
      }
      flush_seg_v2(
        out,
        seg_start,
        i + 1,
        seg_cost,
        seg_is_loop,
        i == 0,
        seg_call_target,
      )
      seg_cost = 0L
      seg_is_loop = false
      seg_call_target = -1
      seen = false
      if dead_depth == 0 {
        dead = false
      }
      i = i + 1
    } else if code == 0x0B {
      flush_seg_v2(
        out,
        seg_start,
        i,
        seg_cost,
        seg_is_loop,
        i == 0,
        seg_call_target,
      )
      seg_cost = 0L
      seg_is_loop = false
      seg_call_target = -1
      seen = false
      if dead_depth > 0 {
        dead_depth = dead_depth - 1
      } else {
        dead = false
        if loop_head_depths.length() > 0 &&
          loop_head_depths[loop_head_depths.length() - 1] == ctrl_depth {
          let _ = loop_head_depths.pop()
        }
        if ctrl_depth > 0 {
          ctrl_depth = ctrl_depth - 1
        }
      }
      i = i + 1
    } else if is_terminator_v2(code) {
      if !dead {
        if !seen {
          seg_start = i
        }
        seg_cost = add_seg_cost_v2(
          seg_cost,
          segment_cost_v2(cm, imported_funcs, ins),
        )
        if loop_head_depths.length() > 0 && seg_cost > 0L {
          seg_is_loop = true
          loop_head_depths.clear()
        }
        if code == 0x12 {
          match ins.imm {
            @wasm.Imm::Idx(t) => seg_call_target = t
            _ => seg_call_target = 0
          }
        } else if code == 0x13 || code == 0x15 {
          seg_call_target = 0
        }
        seen = true
      }
      flush_seg_v2(
        out,
        seg_start,
        i + 1,
        seg_cost,
        seg_is_loop,
        i == 0,
        seg_call_target,
      )
      seg_cost = 0L
      seg_is_loop = false
      seg_call_target = -1
      seen = false
      if is_unconditional_v2(code) {
        dead = true
      }
      i = i + 1
    } else {
      if !dead {
        if !seen {
          seg_start = i
        }
        seg_cost = add_seg_cost_v2(
          seg_cost,
          segment_cost_v2(cm, imported_funcs, ins),
        )
        if loop_head_depths.length() > 0 && seg_cost > 0L {
          seg_is_loop = true
          loop_head_depths.clear()
        }
        if code == 0x10 || code == 0x14 {
          match ins.imm {
            @wasm.Imm::Idx(t) => seg_call_target = t
            _ => seg_call_target = 0
          }
        } else if code == 0x11 {
          seg_call_target = 0
        }
        seen = true
      }
      i = i + 1
    }
  }
  flush_seg_v2(
    out,
    seg_start,
    instrs.length(),
    seg_cost,
    seg_is_loop,
    false,
    seg_call_target,
  )
  out
}

///|
/// 立即数是否等于指定索引。
fn imm_idx_eq(imm : @wasm.Imm, want : Int32) -> Bool {
  match imm {
    @wasm.Imm::Idx(i) => i == want
    _ => false
  }
}

///|
/// 立即数是否为空 blocktype。
fn imm_void_block(imm : @wasm.Imm) -> Bool {
  match imm {
    @wasm.Imm::BlockType(b) => b == b'\x40'
    _ => false
  }
}

///|
/// 动态成本操作码种类：0 = grow，1 = bulk8，2 = bulk1，-1 = 非动态。
pub fn dyn_kind_v2_verify(opcode : Int32) -> Int32 {
  match opcode {
    0x40 => 0
    0xFC0A | 0xFC0B => 1
    0xFC08 | 0xFC0C | 0xFC0E => 2
    0xFC11 => 3
    _ => -1
  }
}

///|
/// 识别一条 Fuel 片段。返回 `(种类, 金额, 长度)`。
fn match_fuel_fragment(
  instrs : Array[@wasm.Instr],
  i : Int32,
  g_fuel : Int32,
  f_exhaust : Int32,
  dyn_funcs : Array[Int32],
) -> (String, Int64, Int32)? {
  let n = instrs.length()
  if i + 9 < n &&
    instrs[i].opcode == 0x23 &&
    imm_idx_eq(instrs[i].imm, g_fuel) &&
    instrs[i + 1].opcode == 0x42 &&
    instrs[i + 2].opcode == 0x7D &&
    instrs[i + 3].opcode == 0x24 &&
    imm_idx_eq(instrs[i + 3].imm, g_fuel) &&
    instrs[i + 4].opcode == 0x23 &&
    imm_idx_eq(instrs[i + 4].imm, g_fuel) &&
    instrs[i + 5].opcode == 0x42 &&
    instrs[i + 6].opcode == 0x53 &&
    instrs[i + 7].opcode == 0x04 &&
    imm_void_block(instrs[i + 7].imm) &&
    instrs[i + 8].opcode == 0x10 &&
    imm_idx_eq(instrs[i + 8].imm, f_exhaust) &&
    instrs[i + 9].opcode == 0x0B {
    let zero = match instrs[i + 5].imm {
      @wasm.Imm::I64(v) => v == 0L
      _ => false
    }
    if !zero {
      return None
    }
    let amount = match instrs[i + 1].imm {
      @wasm.Imm::I64(v) => v
      _ => 0L
    }
    return Some(("eager", amount, 10))
  }
  if i + 3 < n &&
    instrs[i].opcode == 0x23 &&
    imm_idx_eq(instrs[i].imm, g_fuel) &&
    instrs[i + 1].opcode == 0x42 &&
    instrs[i + 2].opcode == 0x7D &&
    instrs[i + 3].opcode == 0x24 &&
    imm_idx_eq(instrs[i + 3].imm, g_fuel) {
    let amount = match instrs[i + 1].imm {
      @wasm.Imm::I64(v) => v
      _ => 0L
    }
    return Some(("charge", amount, 4))
  }
  if i + 5 < n &&
    instrs[i].opcode == 0x23 &&
    imm_idx_eq(instrs[i].imm, g_fuel) &&
    instrs[i + 1].opcode == 0x42 &&
    instrs[i + 2].opcode == 0x53 &&
    instrs[i + 3].opcode == 0x04 &&
    imm_void_block(instrs[i + 3].imm) &&
    instrs[i + 4].opcode == 0x10 &&
    imm_idx_eq(instrs[i + 4].imm, f_exhaust) &&
    instrs[i + 5].opcode == 0x0B {
    let zero = match instrs[i + 1].imm {
      @wasm.Imm::I64(v) => v == 0L
      _ => false
    }
    if !zero {
      return None
    }
    return Some(("check", 0L, 6))
  }
  if i < n && instrs[i].opcode == 0x10 {
    match instrs[i].imm {
      @wasm.Imm::Idx(t) =>
        for d in dyn_funcs {
          if d == t {
            return Some(("dyn", 0L, 1))
          }
        }
      _ => ()
    }
  }
  None
}

///|
/// 剥离 Fuel 片段并独立重新切分。
pub fn strip_fuel_v2(
  body : Array[@wasm.Instr],
  abi : AbiV2,
  cm : @cost.CostModel,
  flags : PolicyFlags,
) -> FuelScanV2 {
  if !flags.has_fuel {
    return {
      m3: body,
      charges: [],
      segments: rescan_v2(body, cm, abi.n_imp_f),
      max_segment_cost: 0L,
      dyn_calls: [],
      dyn_sites: [],
    }
  }
  let dyn_funcs : Array[Int32] = [
    abi.f_dyn_grow,
    abi.f_dyn_bulk8,
    abi.f_dyn_bulk1,
  ]
  if abi.f_dyn_table_fill >= 0 {
    dyn_funcs.push(abi.f_dyn_table_fill)
  }
  let m3 : Array[@wasm.Instr] = []
  let charges : Array[(Int32, Int64, Bool)] = []
  let dyn_calls : Array[(Int32, Int32)] = []
  let dyn_sites : Array[(Int32, Int32)] = []
  let mut dead = false
  let mut dead_depth = 0
  let mut i = 0
  while i < body.length() {
    match match_fuel_fragment(body, i, abi.g_fuel, abi.f_exhaust, dyn_funcs) {
      Some((kind, amount, len)) => {
        if kind == "dyn" {
          if !dead {
            let target = match body[i].imm {
              @wasm.Imm::Idx(t) => t
              _ => -1
            }
            dyn_calls.push((m3.length(), target))
          }
        } else {
          charges.push(
            (m3.length(), amount, kind == "eager" || kind == "check"),
          )
        }
        i = i + len
      }
      None => {
        let code = body[i].opcode
        let dk = dyn_kind_v2_verify(code)
        if dk >= 0 && !dead {
          dyn_sites.push((m3.length(), code))
        }
        m3.push(body[i])
        if dead {
          if code == 0x02 || code == 0x03 || code == 0x04 {
            dead_depth = dead_depth + 1
          } else if code == 0x05 {
            if dead_depth == 0 {
              dead = false
            }
          } else if code == 0x0B {
            if dead_depth > 0 {
              dead_depth = dead_depth - 1
            } else {
              dead = false
            }
          }
        } else if is_unconditional_v2(code) {
          dead = true
          dead_depth = 0
        }
        i = i + 1
      }
    }
  }
  let segments = rescan_v2(m3, cm, abi.n_imp_f)
  let mut max_seg = 0L
  for s in segments {
    if s.cost < 0 {
      max_seg = -1L
      break
    }
    let v = s.cost.to_int64()
    if v > max_seg {
      max_seg = v
    }
  }
  { m3, charges, segments, max_segment_cost: max_seg, dyn_calls, dyn_sites, }
}

///|
/// 追踪摘要片段是否为规范模板（边标识任意）。
fn match_trace_v2(
  instrs : Array[@wasm.Instr],
  i : Int32,
  g_hash : Int32,
  g_edges : Int32,
) -> Bool {
  if i + 11 >= instrs.length() {
    return false
  }
  instrs[i].opcode == 0x23 &&
  imm_idx_eq(instrs[i].imm, g_hash) &&
  instrs[i + 1].opcode == 0x42 &&
  instrs[i + 2].opcode == 0x85 &&
  instrs[i + 3].opcode == 0x42 &&
  instrs[i + 4].opcode == 0x7E &&
  instrs[i + 5].opcode == 0x42 &&
  instrs[i + 6].opcode == 0x7C &&
  instrs[i + 7].opcode == 0x24 &&
  imm_idx_eq(instrs[i + 7].imm, g_hash) &&
  instrs[i + 8].opcode == 0x23 &&
  imm_idx_eq(instrs[i + 8].imm, g_edges) &&
  instrs[i + 9].opcode == 0x42 &&
  instrs[i + 10].opcode == 0x7C &&
  instrs[i + 11].opcode == 0x24 &&
  imm_idx_eq(instrs[i + 11].imm, g_edges) &&
  ({
    let mul_ok = match instrs[i + 3].imm {
      @wasm.Imm::I64(v) => v == -4658895280553007687L
      _ => false
    }
    let one1 = match instrs[i + 5].imm {
      @wasm.Imm::I64(v) => v == 1L
      _ => false
    }
    let one2 = match instrs[i + 9].imm {
      @wasm.Imm::I64(v) => v == 1L
      _ => false
    }
    mul_ok && one1 && one2
  })
}

///|
fn trace_add_pos(positions : Array[Int32], p : Int32) -> Unit {
  if p >= 0 &&
    (positions.length() == 0 || positions[positions.length() - 1] < p) {
    positions.push(p)
  }
}

///|
fn trace_mark_target(
  k : Int32,
  kinds : Array[Int32],
  targeted : Array[Bool],
) -> Unit {
  if k >= 0 && k < kinds.length() {
    let frame = kinds.length() - 1 - k
    if kinds[frame] != 1 {
      targeted[frame] = true
    }
  }
}

///|
/// 独立重建 Pass 6 digest 追踪探测的期望注入位置（与 `trace/digest_pass` 一致）。
fn expected_trace_positions_v2(instrs : Array[@wasm.Instr]) -> Array[Int32] {
  let positions : Array[Int32] = []
  let n = instrs.length()
  if n == 0 {
    return positions
  }
  trace_add_pos(positions, 0)
  let kinds : Array[Int32] = []
  let entry_reach : Array[Bool] = []
  let then_fall : Array[Bool] = []
  let targeted : Array[Bool] = []
  let saw_else : Array[Bool] = []
  let mut reachable = true
  let mut i = 0
  while i < n {
    let ins = instrs[i]
    let opcode = ins.opcode
    let next = i + 1
    if opcode == 0x02 || opcode == 0x03 {
      if reachable {
        trace_add_pos(positions, next)
      }
      kinds.push(if opcode == 0x03 { 1 } else { 0 })
      entry_reach.push(reachable)
      then_fall.push(false)
      targeted.push(false)
      saw_else.push(false)
    } else if opcode == 0x04 {
      if reachable {
        trace_add_pos(positions, next)
      }
      kinds.push(2)
      entry_reach.push(reachable)
      then_fall.push(false)
      targeted.push(false)
      saw_else.push(false)
    } else if opcode == 0x05 {
      if kinds.length() > 0 {
        let top = kinds.length() - 1
        if kinds[top] == 2 {
          then_fall[top] = reachable
          saw_else[top] = true
          reachable = entry_reach[top]
          if reachable {
            trace_add_pos(positions, next)
          }
        }
      }
    } else if opcode == 0x0B {
      if kinds.length() > 0 {
        let top = kinds.length() - 1
        let kind = kinds[top]
        let after = if kind == 1 {
          reachable
        } else if kind == 2 {
          if saw_else[top] {
            then_fall[top] || reachable || targeted[top]
          } else {
            entry_reach[top] || reachable || targeted[top]
          }
        } else {
          reachable || targeted[top]
        }
        let _ = kinds.pop()
        let _ = entry_reach.pop()
        let _ = then_fall.pop()
        let _ = targeted.pop()
        let _ = saw_else.pop()
        reachable = after
      } else {
        reachable = false
      }
      if reachable {
        trace_add_pos(positions, next)
      }
    } else if opcode == 0x0C {
      match ins.imm {
        @wasm.Imm::Idx(k) => trace_mark_target(k, kinds, targeted)
        _ => ()
      }
      reachable = false
    } else if opcode == 0x0D || opcode == 0xD5 || opcode == 0xD6 {
      match ins.imm {
        @wasm.Imm::Idx(k) => trace_mark_target(k, kinds, targeted)
        _ => ()
      }
      if reachable {
        trace_add_pos(positions, next)
      }
    } else if opcode == 0xFB18 || opcode == 0xFB19 {
      match ins.imm {
        @wasm.Imm::BrOnCast(_, k, _, _) => trace_mark_target(k, kinds, targeted)
        _ => ()
      }
      if reachable {
        trace_add_pos(positions, next)
      }
    } else if opcode == 0x0E {
      match ins.imm {
        @wasm.Imm::BrTable(targets, default) => {
          for k in targets {
            trace_mark_target(k, kinds, targeted)
          }
          trace_mark_target(default, kinds, targeted)
        }
        _ => ()
      }
      reachable = false
    } else if opcode == 0x0F ||
      opcode == 0x00 ||
      opcode == 0x12 ||
      opcode == 0x13 ||
      opcode == 0x15 {
      reachable = false
    }
    i = i + 1
  }
  positions
}

///|
/// 剥离 Pass 6 的追踪片段，并核对全部期望可达块入口均带探测。
pub fn strip_trace_v2(
  body : Array[@wasm.Instr],
  abi : AbiV2,
  flags : PolicyFlags,
  violations : Array[ViolationV2],
  func_index : Int32,
) -> Array[@wasm.Instr] {
  if !flags.has_trace_digest || abi.g_trace_hash < 0 {
    return body
  }
  let out : Array[@wasm.Instr] = []
  let seen_positions : Map[Int32, Bool] = Map([])
  let mut i = 0
  while i < body.length() {
    if match_trace_v2(body, i, abi.g_trace_hash, abi.g_trace_edges) {
      let pos = out.length()
      if seen_positions.contains(pos) {
        push_violation(
          violations,
          VF_901,
          func_index,
          pos,
          "同一块入口存在重复追踪片段",
        )
      } else {
        seen_positions.set(pos, true)
      }
      i = i + 12
    } else if body[i].opcode == 0x23 &&
      imm_idx_eq(body[i].imm, abi.g_trace_hash) {
      push_violation(
        violations,
        VF_901,
        func_index,
        i,
        "追踪片段形态不完整或 SplitMix64 常量被篡改",
      )
      out.push(body[i])
      i = i + 1
    } else {
      out.push(body[i])
      i = i + 1
    }
  }
  let expected = expected_trace_positions_v2(out)
  for pos in expected {
    if !seen_positions.contains(pos) {
      push_violation(
        violations,
        VF_901,
        func_index,
        pos,
        "可达基本块入口缺少追踪片段",
      )
    }
  }
  out
}

///|
/// 找到 `start` 处控制结构的匹配 `end`；失败返回 -1。
pub fn matching_end_v2(instrs : Array[@wasm.Instr], start : Int32) -> Int32 {
  if start < 0 || start >= instrs.length() {
    return -1
  }
  let mut depth = 0
  let mut i = start
  while i < instrs.length() {
    let op = instrs[i].opcode
    if op == 0x02 || op == 0x03 || op == 0x04 {
      depth = depth + 1
    } else if op == 0x0B {
      depth = depth - 1
      if depth == 0 {
        return i
      }
    }
    i = i + 1
  }
  -1
}

///|
/// 检查 `pos` 起是否是指定权重的 `G_DEPTH -= w` 片段。
fn is_depth_decrement(
  instrs : Array[@wasm.Instr],
  pos : Int32,
  g_depth : Int32,
  weight : Int32,
) -> Bool {
  if pos + 3 >= instrs.length() {
    return false
  }
  instrs[pos].opcode == 0x23 &&
  imm_idx_eq(instrs[pos].imm, g_depth) &&
  instrs[pos + 1].opcode == 0x41 &&
  (match instrs[pos + 1].imm {
    @wasm.Imm::I32(v) => v == weight
    _ => false
  }) &&
  instrs[pos + 2].opcode == 0x6B &&
  instrs[pos + 3].opcode == 0x24 &&
  imm_idx_eq(instrs[pos + 3].imm, g_depth)
}

///|
/// 剥离 Pass 4 的栈深守卫，并提取检查权重。
pub fn strip_stack_v2(
  body : Array[@wasm.Instr],
  abi : AbiV2,
  flags : PolicyFlags,
  elided : Bool,
  violations : Array[ViolationV2],
  func_index : Int32,
) -> (Array[@wasm.Instr], StackInfoV2?) {
  if !flags.has_stack {
    return (body, None)
  }
  if elided {
    return (body, None)
  }
  let n = body.length()
  if n < 21 {
    push_violation(
      violations,
      VF_504,
      func_index,
      0,
      "栈深守卫缺失：函数体过短，无法容纳检查、提交、包裹 block 与统一收尾",
    )
    return (body, None)
  }
  // 固定前缀：global.get G_DEPTH / i32.const check / i32.add / global.get MAX /
  // i32.gt_u / if / i32.const 2 / global.set G_STATUS / unreachable / end /
  // global.get G_DEPTH / i32.const commit / i32.add / global.set G_DEPTH / block
  let check_w = match body[1].imm {
    @wasm.Imm::I32(v) => v
    _ => -1
  }
  let commit_w = match body[11].imm {
    @wasm.Imm::I32(v) => v
    _ => -1
  }
  let prefix_ok = body[0].opcode == 0x23 &&
    imm_idx_eq(body[0].imm, abi.g_depth) &&
    body[1].opcode == 0x41 &&
    body[2].opcode == 0x6A &&
    body[3].opcode == 0x23 &&
    imm_idx_eq(body[3].imm, abi.g_depth_max) &&
    body[4].opcode == 0x4B &&
    body[5].opcode == 0x04 &&
    imm_void_block(body[5].imm) &&
    body[6].opcode == 0x41 &&
    (match body[6].imm {
      @wasm.Imm::I32(v) => v == 2
      _ => false
    }) &&
    body[7].opcode == 0x24 &&
    imm_idx_eq(body[7].imm, abi.g_status) &&
    body[8].opcode == 0x00 &&
    body[9].opcode == 0x0B &&
    body[10].opcode == 0x23 &&
    imm_idx_eq(body[10].imm, abi.g_depth) &&
    body[11].opcode == 0x41 &&
    body[12].opcode == 0x6A &&
    body[13].opcode == 0x24 &&
    imm_idx_eq(body[13].imm, abi.g_depth) &&
    body[14].opcode == 0x02
  if !prefix_ok || check_w < 0 || commit_w < 0 {
    push_violation(
      violations,
      VF_504,
      func_index,
      0,
      "栈深守卫前缀不是 i32.gt_u + G_STATUS=2 + 包裹 block 的规范模板",
    )
    return (body, None)
  }
  let wrapper_start = 14
  let wrapper_end = matching_end_v2(body, wrapper_start)
  if wrapper_end < 0 || wrapper_end != n - 6 {
    push_violation(
      violations,
      VF_504,
      func_index,
      wrapper_start,
      "包裹 block 的匹配 end 位置不符合统一收尾布局",
    )
    return (body, None)
  }
  let epilogue_ok = is_depth_decrement(
      body,
      wrapper_end + 1,
      abi.g_depth,
      commit_w,
    ) &&
    body[wrapper_end + 5].opcode == 0x0B
  if !epilogue_ok {
    push_violation(
      violations,
      VF_504,
      func_index,
      wrapper_end + 1,
      "Unified Epilogue 不是 G_DEPTH -= weight 后接函数 end",
    )
    return (body, None)
  }
  let out : Array[@wasm.Instr] = []
  let mut i = wrapper_start + 1
  while i < wrapper_end {
    let op = body[i].opcode
    if op == 0x0F || op == 0x12 || op == 0x13 || op == 0x15 {
      if !is_depth_decrement(body, i - 4, abi.g_depth, commit_w) {
        push_violation(
          violations,
          VF_505,
          func_index,
          i,
          "return / 尾调用前缺少 G_DEPTH -= weight",
        )
      } else {
        let _ = out.pop()
        let _ = out.pop()
        let _ = out.pop()
        let _ = out.pop()
      }
      out.push(body[i])
      i = i + 1
    } else {
      out.push(body[i])
      i = i + 1
    }
  }
  out.push(body[n - 1])
  let info : StackInfoV2 = {
    commit_weight: commit_w,
    check_weight: check_w,
    wrapper_start,
    wrapper_end,
  }
  (out, Some(info))
}

///|
/// 剥离 Pass 3 的内存/表配额守卫，恢复原始 `memory.grow` / `table.grow`。
pub fn strip_quota_v2(
  body : Array[@wasm.Instr],
  abi : AbiV2,
  flags : PolicyFlags,
  violations : Array[ViolationV2],
  func_index : Int32,
) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  for ins in body {
    if ins.opcode == 0x10 {
      let target = match ins.imm {
        @wasm.Imm::Idx(t) => t
        _ => -1
      }
      if flags.has_mem && target == abi.f_mem_guard {
        out.push({
          opcode: 0x40,
          name: "memory.grow",
          imm: @wasm.Imm::U32(0),
          offset: -1,
        })
        continue
      }
      let mut matched = false
      let mut ti = 0
      while ti < abi.f_tbl_guards.length() {
        if target == abi.f_tbl_guards[ti] && flags.has_tbl {
          out.push({
            opcode: 0xFC0F,
            name: "table.grow",
            imm: @wasm.Imm::Idx(abi.tbl_indices[ti]),
            offset: -1,
          })
          matched = true
        }
        ti = ti + 1
      }
      if matched {
        continue
      }
    }
    if flags.has_mem && ins.opcode == 0x40 {
      push_violation(
        violations,
        VF_501,
        func_index,
        -1,
        "客体函数体中的 memory.grow 未经过配额守卫",
      )
    }
    if flags.has_tbl && ins.opcode == 0xFC0F {
      push_violation(
        violations,
        VF_503,
        func_index,
        -1,
        "客体函数体中的 table.grow 未经过配额守卫",
      )
    }
    out.push(ins)
  }
  out
}

///|
/// 剥离 Pass 2 的 NaN 规范化调用。
pub fn strip_nan_v2(
  body : Array[@wasm.Instr],
  abi : AbiV2,
  flags : PolicyFlags,
  elided : Array[Bool],
  violations : Array[ViolationV2],
  func_index : Int32,
) -> Array[@wasm.Instr] {
  if !flags.has_nan || !abi.need_canon {
    if flags.forbid_floats || (flags.has_nan && !abi.need_canon) {
      for i, ins in body {
        if flags.forbid_floats && @wasm.is_float_opcode(ins.opcode) {
          push_violation(
            violations,
            VF_703,
            func_index,
            i,
            "策略 forbid_floats 为真，但函数体含浮点指令",
          )
        }
        if flags.has_nan &&
          !abi.need_canon &&
          (
            @wasm.needs_nan_canon_f32(ins.opcode) ||
            @wasm.needs_nan_canon_f64(ins.opcode)
          ) {
          push_violation(
            violations,
            VF_701,
            func_index,
            i,
            "策略 canonicalize_nan 为真且含 A/B 类浮点产生指令，但缺少 $__lf_canon_f32/f64 辅助函数",
          )
        }
      }
    }
    return body
  }
  let out : Array[@wasm.Instr] = []
  let mut i = 0
  while i < body.length() {
    let ins = body[i]
    let is_f32 = @wasm.needs_nan_canon_f32(ins.opcode)
    let is_f64 = @wasm.needs_nan_canon_f64(ins.opcode)
    if flags.forbid_floats && @wasm.is_float_opcode(ins.opcode) {
      push_violation(
        violations,
        VF_703,
        func_index,
        i,
        "策略 forbid_floats 为真，但函数体含浮点指令",
      )
    }
    if is_f32 || is_f64 {
      let m0_idx = out.length()
      let want = if is_f32 { abi.f_canon_f32 } else { abi.f_canon_f64 }
      let next_is_canon = i + 1 < body.length() &&
        body[i + 1].opcode == 0x10 &&
        imm_idx_eq(body[i + 1].imm, want)
      let site_elided = m0_idx < elided.length() && elided[m0_idx]
      out.push(ins)
      if next_is_canon {
        // 规范化调用属于 Pass 2 的注入，剥离后 M0 逐字节还原。
        i = i + 2
      } else {
        if !site_elided {
          push_violation(
            violations,
            VF_701,
            func_index,
            i,
            "A/B 类浮点产生指令后缺少 $__lf_canon_f32/f64 调用",
          )
        }
        i = i + 1
      }
    } else {
      out.push(ins)
      i = i + 1
    }
  }
  out
}
