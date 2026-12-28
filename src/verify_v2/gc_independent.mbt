///|
/// V5：`gc-restricted-2` 的完全独立扫描。
///
/// 本文件不导入 `gcprofile` 或 `plan`：成本规则、Core 分段与 GC 站点形态
/// 都在这里按 `gc-cost-v2` 与 `gc-metering-layout-v2` 的文字定义重新实现。

///|
/// 一条 `gc-cost-v2` 规则。
pub(all) struct GcRuleV2 {
  /// `0xFB` 之后的子操作码
  subopcode : Int32
  /// 来源：0 静态、1 操作数长度、2 立即数计数
  source : Int32
  /// 固定基价
  base : Int32
  /// 每单位增量
  per_unit : Int32
}

///|
/// 查找 `gc-cost-v2` 规则。
pub fn gc_rule_v2(sub : Int32) -> GcRuleV2? {
  let r = match sub {
    0x00 | 0x01 =>
      GcRuleV2::{ subopcode: sub, source: 0, base: 3, per_unit: 0, }
    0x02 | 0x03 | 0x04 | 0x05 =>
      GcRuleV2::{ subopcode: sub, source: 0, base: 1, per_unit: 0, }
    0x06 | 0x07 | 0x09 | 0x0A =>
      GcRuleV2::{ subopcode: sub, source: 1, base: 3, per_unit: 1, }
    0x08 => GcRuleV2::{ subopcode: sub, source: 2, base: 3, per_unit: 1, }
    0x0B | 0x0C | 0x0D | 0x0E | 0x0F =>
      GcRuleV2::{ subopcode: sub, source: 0, base: 1, per_unit: 0, }
    0x10 | 0x11 | 0x12 | 0x13 =>
      GcRuleV2::{ subopcode: sub, source: 1, base: 3, per_unit: 1, }
    0x14 | 0x15 | 0x16 | 0x17 | 0x18 | 0x19 =>
      GcRuleV2::{ subopcode: sub, source: 0, base: 2, per_unit: 0, }
    0x1A | 0x1B | 0x1C | 0x1D | 0x1E =>
      GcRuleV2::{ subopcode: sub, source: 0, base: 1, per_unit: 0, }
    _ => return None
  }
  Some(r)
}

///|
/// 是否为已登记 GC 指令。
fn gc_is_gc_v2(ins : @wasm.Instr) -> Bool {
  if ins.opcode < 0xFB00 {
    return false
  }
  match gc_rule_v2(ins.opcode - 0xFB00) {
    Some(_) => true
    None => false
  }
}

///|
/// Core 动态成本操作码（`gc-restricted-2` 拒绝）。
fn gc_is_dynamic_core_v2(op : Int32) -> Bool {
  op == 0x40 ||
  op == 0xFC08 ||
  op == 0xFC0A ||
  op == 0xFC0B ||
  op == 0xFC0C ||
  op == 0xFC0E ||
  op == 0xFC0F ||
  op == 0xFC11
}

///|
/// Core 指令静态成本；动态或未登记返回 `None`。
fn gc_core_cost_v2(
  cm : @cost.CostModel,
  ins : @wasm.Instr,
  imported_funcs : Int32,
) -> Int32? {
  if ins.opcode >= 0xFB00 || gc_is_dynamic_core_v2(ins.opcode) {
    return None
  }
  match cm.static_cost(ins.opcode) {
    None => None
    Some(cost) =>
      if ins.opcode == 0x10 || ins.opcode == 0x12 {
        match ins.imm {
          @wasm.Imm::Idx(t) =>
            if t < imported_funcs {
              Some(cm.import_call_cost)
            } else {
              Some(cost)
            }
          _ => Some(cost)
        }
      } else {
        Some(cost)
      }
  }
}

///|
/// Core 预扣分段。
pub(all) struct GcCoreRunV2 {
  /// 起点
  start : Int32
  /// 金额
  amount : Int64
}

///|
/// 平铺线扫独立重建 Core 预扣分段。
pub fn gc_core_runs_v2(
  instrs : Array[@wasm.Instr],
  cm : @cost.CostModel,
  imported_funcs : Int32,
) -> Array[GcCoreRunV2] raise @wasm.LfError {
  gc_core_runs_v2_mode(instrs, cm, imported_funcs, false)
}

///|
/// Core 分段重建的精确合并模式。
///
/// `coalesce = true` 时，静态 GC 站点的成本并入所在分段的单次 Core 预扣，
/// 与 `gc-restricted-2` 的零松弛合并输出对应；运行期站点仍然独立成段。
pub fn gc_core_runs_v2_mode(
  instrs : Array[@wasm.Instr],
  cm : @cost.CostModel,
  imported_funcs : Int32,
  coalesce : Bool,
) -> Array[GcCoreRunV2] raise @wasm.LfError {
  // 先检查所有非 GC 指令都可静态计费，GC 指令必须有规则。
  for ins in instrs {
    if !gc_is_gc_v2(ins) {
      if ins.opcode >= 0xFB00 {
        raise @wasm.LfError::Unsupported(
          "GC instruction without a gc-cost-v2 rule: " + ins.name,
          ins.offset,
        )
      }
      if gc_core_cost_v2(cm, ins, imported_funcs) is None {
        raise @wasm.LfError::Unsupported(
          "core instruction cannot be metered under gc-restricted-2: " +
          ins.name,
          ins.offset,
        )
      }
    }
  }
  let runs : Array[GcCoreRunV2] = []
  let mut run_start = 0
  let mut amount : Int64 = 0L
  let mut seen = false
  let mut dead = false
  let mut dead_depth = 0
  let mut i = 0
  while i < instrs.length() {
    let ins = instrs[i]
    let code = ins.opcode
    if gc_is_gc_v2(ins) {
      let mut folded = false
      if coalesce && !dead {
        let sub = ins.opcode - 0xFB00
        let rule = match gc_rule_v2(sub) {
          Some(r) => r
          None =>
            raise @wasm.LfError::Unsupported(
              "GC instruction without a gc-cost-v2 rule: " + ins.name,
              ins.offset,
            )
        }
        match gc_expect_v2(instrs, i, rule) {
          GcExpectedV2::Static(amount_gc) => {
            if !seen {
              run_start = i
              seen = true
            }
            amount = amount + amount_gc
            folded = true
          }
          GcExpectedV2::Runtime(_, _, _) => ()
        }
      }
      if !folded {
        if !dead && amount > 0L {
          runs.push({ start: run_start, amount, })
        }
        amount = 0L
        seen = false
      }
    } else if code == 0x02 || code == 0x03 || code == 0x04 {
      if !dead {
        let cost = match gc_core_cost_v2(cm, ins, imported_funcs) {
          Some(v) => v
          None => 0
        }
        if !seen {
          run_start = i
          seen = true
        }
        amount = amount + cost.to_int64()
      } else {
        dead_depth = dead_depth + 1
      }
      if amount > 0L {
        runs.push({ start: run_start, amount, })
      }
      amount = 0L
      seen = false
    } else if code == 0x05 {
      if !dead {
        let cost = match gc_core_cost_v2(cm, ins, imported_funcs) {
          Some(v) => v
          None => 0
        }
        if !seen {
          run_start = i
          seen = true
        }
        amount = amount + cost.to_int64()
      }
      if amount > 0L {
        runs.push({ start: run_start, amount, })
      }
      amount = 0L
      seen = false
      if dead && dead_depth == 0 {
        dead = false
      }
    } else if code == 0x0B {
      if amount > 0L {
        runs.push({ start: run_start, amount, })
      }
      amount = 0L
      seen = false
      if dead {
        if dead_depth > 0 {
          dead_depth = dead_depth - 1
        } else {
          dead = false
        }
      }
    } else if gc_is_core_terminator_v2(code) {
      if !dead {
        let cost = match gc_core_cost_v2(cm, ins, imported_funcs) {
          Some(v) => v
          None => 0
        }
        if !seen {
          run_start = i
          seen = true
        }
        amount = amount + cost.to_int64()
      }
      if amount > 0L {
        runs.push({ start: run_start, amount, })
      }
      amount = 0L
      seen = false
      if !dead && gc_is_unconditional_v2b(code) {
        dead = true
        dead_depth = 0
      }
    } else if !dead {
      let cost = match gc_core_cost_v2(cm, ins, imported_funcs) {
        Some(v) => v
        None => 0
      }
      if !seen {
        run_start = i
        seen = true
      }
      amount = amount + cost.to_int64()
    }
    i = i + 1
  }
  if amount > 0L {
    runs.push({ start: run_start, amount, })
  }
  if coalesce {
    gc_hoist_if_else_runs_v2(instrs, runs)
  } else {
    runs
  }
}

///|
/// V5 独立实现的 `if`/`else` 公共下界上提，与 `gc-restricted-2` 零松弛合并
/// 的 `gc5_hoist_if_else_runs` 对应：不共享生产端代码，只在 `coalesce = true`
/// 时把 `m = min(c_then, c_else)` 上提至 `if` 前的存活直线段预扣点。
fn gc_hoist_if_else_runs_v2(
  instrs : Array[@wasm.Instr],
  runs : Array[GcCoreRunV2],
) -> Array[GcCoreRunV2] raise @wasm.LfError {
  let n = instrs.length()
  if n == 0 || runs.length() == 0 {
    return runs
  }
  let amounts : Array[Int64] = Array::make(n, 0L)
  for run in runs {
    if run.start >= 0 && run.start < n {
      amounts[run.start] = run.amount
    }
  }
  let frame_kind : Array[Int32] = []
  let frame_start : Array[Int32] = []
  let frame_else : Array[Int32] = []
  let frame_pre : Array[Int32] = []
  let mut cur_pre = -1
  let mut i = 0
  while i < n {
    let ins = instrs[i]
    let code = ins.opcode
    if amounts[i] > 0L && cur_pre < 0 {
      cur_pre = i
    }
    if gc_is_gc_v2(ins) {
      let mut is_static = false
      match gc_rule_v2(ins.opcode - 0xFB00) {
        Some(rule) =>
          match gc_expect_v2(instrs, i, rule) {
            GcExpectedV2::Static(_) => is_static = true
            GcExpectedV2::Runtime(_, _, _) => ()
          }
        None => ()
      }
      if !is_static {
        cur_pre = -1
      }
    } else if code == 0x02 || code == 0x03 {
      frame_kind.push(code)
      frame_start.push(i)
      frame_else.push(-1)
      frame_pre.push(-1)
      cur_pre = -1
    } else if code == 0x04 {
      frame_kind.push(code)
      frame_start.push(i)
      frame_else.push(-1)
      frame_pre.push(cur_pre)
      cur_pre = -1
    } else if code == 0x05 {
      if frame_kind.length() > 0 && frame_kind[frame_kind.length() - 1] == 0x04 {
        frame_else[frame_else.length() - 1] = i
      }
      cur_pre = -1
    } else if code == 0x0B {
      if frame_kind.length() > 0 {
        let kind = frame_kind.pop().unwrap_or(0)
        let if_i = frame_start.pop().unwrap_or(-1)
        let else_i = frame_else.pop().unwrap_or(-1)
        let pre_i = frame_pre.pop().unwrap_or(-1)
        if kind == 0x04 && else_i >= 0 && pre_i >= 0 && pre_i < n {
          let then_start = if_i + 1
          let else_start = else_i + 1
          let c_then = if then_start < else_i {
            amounts[then_start]
          } else {
            0L
          }
          let c_else = if else_start < i { amounts[else_start] } else { 0L }
          if c_then > 0L && c_else > 0L {
            let m = if c_then < c_else { c_then } else { c_else }
            if m <= 9223372036854775807L - amounts[pre_i] {
              amounts[pre_i] = amounts[pre_i] + m
              amounts[then_start] = c_then - m
              amounts[else_start] = c_else - m
            }
          }
        }
      }
      cur_pre = -1
    } else if gc_is_core_terminator_v2(code) {
      cur_pre = -1
    }
    i = i + 1
  }
  let hoisted : Array[GcCoreRunV2] = []
  let mut j = 0
  while j < n {
    if amounts[j] > 0L {
      hoisted.push({ start: j, amount: amounts[j], })
    }
    j = j + 1
  }
  hoisted
}

///|
/// Core 终结指令。
fn gc_is_core_terminator_v2(code : Int32) -> Bool {
  match code {
    0x0C | 0x0D | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 | 0xD5 | 0xD6 => true
    _ => false
  }
}

///|
/// Core 无条件转移。
fn gc_is_unconditional_v2b(code : Int32) -> Bool {
  match code {
    0x0C | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 => true
    _ => false
  }
}

///|
/// GC 站点的期望扣费形态。
pub(all) enum GcExpectedV2 {
  /// 静态金额
  Static(Int64)
  /// 运行期 base/per_unit/threshold
  Runtime(Int32, Int32, Int64)
}

///|
/// `gc-cost-v2` 的运行期阈值。
fn gc_threshold_v2(base : Int32, per_unit : Int32) -> Int64 {
  let max : Int64 = 9223372036854775807L
  let b = base.to_int64()
  if per_unit > 0 {
    (max - b) / per_unit.to_int64()
  } else {
    max - b
  }
}

///|
/// GC 站点期望形态（长度操作数是紧邻 `i32.const` 字面量时走静态）。
fn gc_expect_v2(
  instrs : Array[@wasm.Instr],
  j : Int32,
  rule : GcRuleV2,
) -> GcExpectedV2 raise @wasm.LfError {
  let base = rule.base.to_int64()
  if rule.source == 0 {
    return GcExpectedV2::Static(base)
  }
  if rule.source == 2 {
    match instrs[j].imm {
      @wasm.Imm::Idx2(_, count) =>
        return GcExpectedV2::Static(
          base + rule.per_unit.to_int64() * count.to_int64(),
        )
      _ =>
        raise @wasm.LfError::Malformed(
          "immediate-count site has no element count",
          instrs[j].offset,
        )
    }
  }
  let literal : Int32? = if j > 0 && instrs[j - 1].opcode == 0x41 {
    match instrs[j - 1].imm {
      @wasm.Imm::I32(v) => if v >= 0 { Some(v) } else { None }
      _ => None
    }
  } else {
    None
  }
  match literal {
    Some(v) =>
      GcExpectedV2::Static(base + rule.per_unit.to_int64() * v.to_int64())
    None =>
      GcExpectedV2::Runtime(
        rule.base,
        rule.per_unit,
        gc_threshold_v2(rule.base, rule.per_unit),
      )
  }
}

///|
/// GC 指令的期望形态。
fn gc_expected_map_v2(
  instrs : Array[@wasm.Instr],
) -> Map[Int32, GcExpectedV2] raise @wasm.LfError {
  let out : Map[Int32, GcExpectedV2] = Map([])
  let mut j = 0
  for ins in instrs {
    if gc_is_gc_v2(ins) {
      let sub = ins.opcode - 0xFB00
      let rule = match gc_rule_v2(sub) {
        Some(r) => r
        None =>
          raise @wasm.LfError::Unsupported(
            "GC instruction without a gc-cost-v2 rule: " + ins.name,
            ins.offset,
          )
      }
      out.set(j, gc_expect_v2(instrs, j, rule))
    }
    j = j + 1
  }
  out
}

///|
/// 匹配静态 GC/Core 预扣片段，返回金额。
fn gc_match_eager_v2(
  instrs : Array[@wasm.Instr],
  i : Int32,
  g_fuel : Int32,
  f_exhaust : Int32,
) -> Int64? {
  if i + 9 >= instrs.length() {
    return None
  }
  if instrs[i].opcode != 0x23 ||
    !imm_idx_eq(instrs[i].imm, g_fuel) ||
    instrs[i + 1].opcode != 0x42 ||
    instrs[i + 2].opcode != 0x7D ||
    instrs[i + 3].opcode != 0x24 ||
    !imm_idx_eq(instrs[i + 3].imm, g_fuel) ||
    instrs[i + 4].opcode != 0x23 ||
    !imm_idx_eq(instrs[i + 4].imm, g_fuel) ||
    instrs[i + 5].opcode != 0x42 ||
    (match instrs[i + 5].imm {
      @wasm.Imm::I64(v) => v != 0L
      _ => true
    }) ||
    instrs[i + 6].opcode != 0x53 ||
    instrs[i + 7].opcode != 0x04 ||
    !imm_void_block(instrs[i + 7].imm) ||
    instrs[i + 8].opcode != 0x10 ||
    !imm_idx_eq(instrs[i + 8].imm, f_exhaust) ||
    instrs[i + 9].opcode != 0x0B {
    return None
  }
  match instrs[i + 1].imm {
    @wasm.Imm::I64(v) => Some(v)
    _ => None
  }
}

///|
/// 匹配运行期预扣片段，返回 base/per_unit/threshold。
fn gc_match_runtime_v2(
  instrs : Array[@wasm.Instr],
  i : Int32,
  g_fuel : Int32,
  g_len : Int32,
  f_exhaust : Int32,
  f_overflow : Int32,
) -> (Int64, Int64, Int64)? {
  if i + 24 >= instrs.length() {
    return None
  }
  if instrs[i].opcode != 0x24 ||
    !imm_idx_eq(instrs[i].imm, g_len) ||
    instrs[i + 1].opcode != 0x23 ||
    !imm_idx_eq(instrs[i + 1].imm, g_len) ||
    instrs[i + 2].opcode != 0xAD ||
    instrs[i + 3].opcode != 0x42 ||
    instrs[i + 4].opcode != 0x56 ||
    instrs[i + 5].opcode != 0x04 ||
    !imm_void_block(instrs[i + 5].imm) ||
    instrs[i + 6].opcode != 0x10 ||
    !imm_idx_eq(instrs[i + 6].imm, f_overflow) ||
    instrs[i + 7].opcode != 0x0B ||
    instrs[i + 8].opcode != 0x23 ||
    !imm_idx_eq(instrs[i + 8].imm, g_fuel) ||
    instrs[i + 9].opcode != 0x42 ||
    instrs[i + 10].opcode != 0x23 ||
    !imm_idx_eq(instrs[i + 10].imm, g_len) ||
    instrs[i + 11].opcode != 0xAD ||
    instrs[i + 12].opcode != 0x7E ||
    instrs[i + 13].opcode != 0x42 ||
    instrs[i + 14].opcode != 0x7C ||
    instrs[i + 15].opcode != 0x7D ||
    instrs[i + 16].opcode != 0x24 ||
    !imm_idx_eq(instrs[i + 16].imm, g_fuel) ||
    instrs[i + 17].opcode != 0x23 ||
    !imm_idx_eq(instrs[i + 17].imm, g_fuel) ||
    instrs[i + 18].opcode != 0x42 ||
    (match instrs[i + 18].imm {
      @wasm.Imm::I64(v) => v != 0L
      _ => true
    }) ||
    instrs[i + 19].opcode != 0x53 ||
    instrs[i + 20].opcode != 0x04 ||
    !imm_void_block(instrs[i + 20].imm) ||
    instrs[i + 21].opcode != 0x10 ||
    !imm_idx_eq(instrs[i + 21].imm, f_exhaust) ||
    instrs[i + 22].opcode != 0x0B ||
    instrs[i + 23].opcode != 0x23 ||
    !imm_idx_eq(instrs[i + 23].imm, g_len) {
    return None
  }
  let per_unit = match instrs[i + 9].imm {
    @wasm.Imm::I64(v) => v
    _ => return None
  }
  let base = match instrs[i + 13].imm {
    @wasm.Imm::I64(v) => v
    _ => return None
  }
  let threshold = match instrs[i + 3].imm {
    @wasm.Imm::I64(v) => v
    _ => return None
  }
  Some((base, per_unit, threshold))
}

///|
/// 一个已识别的扣费记录。
priv enum GcChargeV2 {
  /// Core：擦除后位置、金额
  Core(Int32, Int64)
  /// GC 静态：擦除后位置、子操作码、金额
  Static(Int32, Int32, Int64)
  /// GC 运行期：擦除后位置、子操作码、base、per_unit、threshold
  Runtime(Int32, Int32, Int64, Int64, Int64)
}

///|
/// GC 模块的独立验证结果。
pub(all) struct GcVerifyResultV2 {
  /// 是否执行并通过结构扫描
  checked : Bool
  /// GC 站点数
  sites : Int32
  /// Core 预扣段数
  core_runs : Int32
  /// 擦除后模块摘要
  erased_sha256 : String
}

///|
/// 校验末尾的 `gc-metering-layout-v2`。
fn gc_validate_layout_v2(
  m : @wasm.Module,
  idx : GcIndicesV2,
  orig_types : Int32,
  orig_funcs : Int32,
  orig_globals : Int32,
  orig_exports : Int32,
  violations : Array[ViolationV2],
) -> Bool {
  if m.types.length() != orig_types + 4 ||
    m.funcs.length() != orig_funcs + 5 ||
    m.globals.length() != orig_globals + 3 ||
    m.exports.length() != orig_exports + 3 ||
    m.codes.length() != orig_funcs + 5 {
    push_violation(
      violations,
      VF_804,
      -1,
      -1,
      "模块末尾不是完整的 gc-metering-layout-v2 追加布局",
    )
    return false
  }
  let expected_types : Array[Bytes] = [
    b"\x60\x00\x00", b"\x60\x00\x01\x7e", b"\x60\x01\x7e\x00", b"\x60\x00\x01\x7f",
  ]
  let mut k = 0
  while k < 4 {
    if !bytes_eq(m.types[orig_types + k], expected_types[k]) {
      push_violation(violations, VF_804, -1, -1, "追加类型条目不一致")
      return false
    }
    k = k + 1
  }
  let prefix = m.types[0:orig_types].to_owned()
  let t_base = @wasm.type_index_count(prefix)
  let want_func_types = [t_base, t_base, t_base + 1, t_base + 2, t_base + 3]
  let mut fi = 0
  while fi < 5 {
    if m.funcs[orig_funcs + fi] != want_func_types[fi] {
      push_violation(
        violations,
        VF_804,
        -1,
        -1,
        "追加函数类型索引不一致",
      )
      return false
    }
    fi = fi + 1
  }
  if !bytes_eq(m.globals[orig_globals], i64_global_v2(100000000L)) ||
    !bytes_eq(m.globals[orig_globals + 1], i32_global_v2(0)) ||
    !bytes_eq(m.globals[orig_globals + 2], i32_global_v2(0)) {
    push_violation(violations, VF_804, -1, -1, "追加全局不一致")
    return false
  }
  let e0 = m.exports[orig_exports]
  let e1 = m.exports[orig_exports + 1]
  let e2 = m.exports[orig_exports + 2]
  if e0.name != "__lf_fuel_get" ||
    e0.kind != 0x00 ||
    e0.index != idx.fuel_get ||
    e1.name != "__lf_fuel_set" ||
    e1.kind != 0x00 ||
    e1.index != idx.fuel_set ||
    e2.name != "__lf_status" ||
    e2.kind != 0x00 ||
    e2.index != idx.status_fget {
    push_violation(violations, VF_804, -1, -1, "追加导出不一致")
    return false
  }
  // 辅助函数体模板。
  let expected_bodies : Array[@wasm.FuncBody] = [
    gc_exhaust_body_v2(idx),
    gc_overflow_body_v2(idx),
    gc_fuel_get_body_v2(idx),
    gc_fuel_set_body_v2(idx),
    gc_status_body_v2(idx),
  ]
  let mut bi = 0
  while bi < 5 {
    let got = m.codes[orig_funcs + bi]
    let want = expected_bodies[bi]
    if !locals_equal(got.locals, want.locals) ||
      !instrs_equal(got.instrs, want.instrs) {
      push_violation(
        violations,
        VF_804,
        -1,
        -1,
        "追加辅助函数体模板不一致",
      )
      return false
    }
    bi = bi + 1
  }
  true
}

///|
/// GC 布局索引。
pub(all) struct GcIndicesV2 {
  /// G_FUEL
  fuel_global : Int32
  /// G_STATUS
  status_global : Int32
  /// G_LEN
  len_global : Int32
  /// F_EXHAUST
  exhaust_func : Int32
  /// F_OVERFLOW
  overflow_func : Int32
  /// fuel_get
  fuel_get : Int32
  /// fuel_set
  fuel_set : Int32
  /// status
  status_fget : Int32
}

///|
/// 按追加布局计算索引。
fn gc_indices_v2(
  imported_funcs : Int32,
  defined_funcs : Int32,
  imported_globals : Int32,
  defined_globals : Int32,
) -> GcIndicesV2 {
  let g_fuel = imported_globals + defined_globals
  let f_base = imported_funcs + defined_funcs
  {
    fuel_global: g_fuel,
    status_global: g_fuel + 1,
    len_global: g_fuel + 2,
    exhaust_func: f_base,
    overflow_func: f_base + 1,
    fuel_get: f_base + 2,
    fuel_set: f_base + 3,
    status_fget: f_base + 4,
  }
}

///|
/// 辅助函数 `$__lf_exhaust`。
fn gc_exhaust_body_v2(idx : GcIndicesV2) -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [a_i32(1), a_idx(0x24, idx.status_global), a_op(0x00), a_end()],
  }
}

///|
/// 辅助函数 `$__lf_overflow`。
fn gc_overflow_body_v2(idx : GcIndicesV2) -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [a_i32(2), a_idx(0x24, idx.status_global), a_op(0x00), a_end()],
  }
}

///|
/// 辅助函数 `$__lf_fuel_get`。
fn gc_fuel_get_body_v2(idx : GcIndicesV2) -> @wasm.FuncBody {
  { locals: [], instrs: [a_idx(0x23, idx.fuel_global), a_end()], }
}

///|
/// 辅助函数 `$__lf_fuel_set`。
fn gc_fuel_set_body_v2(idx : GcIndicesV2) -> @wasm.FuncBody {
  let fuel_max = 4611686018427387903L
  {
    locals: [],
    instrs: [
      a_i64(0L),
      a_i64(fuel_max),
      a_idx(0x20, 0),
      a_idx(0x20, 0),
      a_i64(fuel_max),
      a_op(0x55),
      a_op(0x1B),
      a_idx(0x20, 0),
      a_i64(0L),
      a_op(0x53),
      a_op(0x1B),
      a_idx(0x24, idx.fuel_global),
      a_i32(0),
      a_idx(0x24, idx.status_global),
      a_end(),
    ],
  }
}

///|
/// 辅助函数 `$__lf_status`。
fn gc_status_body_v2(idx : GcIndicesV2) -> @wasm.FuncBody {
  { locals: [], instrs: [a_idx(0x23, idx.status_global), a_end()], }
}

///|
/// 擦除一个 GC 客体函数体，并逐点核对扣费片段。
fn gc_strip_body_v2(
  body : @wasm.FuncBody,
  idx : GcIndicesV2,
  cm : @cost.CostModel,
  imported_funcs : Int32,
  violations : Array[ViolationV2],
  body_index : Int32,
  out_sites : Array[Int32],
  coalesce : Bool,
) -> Array[@wasm.Instr] raise @wasm.LfError {
  let out : Array[@wasm.Instr] = []
  let records : Array[GcChargeV2] = []
  let instrs = body.instrs
  let mut i = 0
  while i < instrs.length() {
    match gc_match_eager_v2(instrs, i, idx.fuel_global, idx.exhaust_func) {
      Some(amount) => {
        let next = i + 10
        if next >= instrs.length() {
          push_violation(
            violations,
            VF_803,
            body_index,
            i,
            "静态预扣片段之后没有指令",
          )
          return out
        }
        if coalesce || !gc_is_gc_v2(instrs[next]) {
          // 精确合并模式下，GC 指令前的静态片段是分段的合并预扣，
          // 不是逐站点预扣。
          records.push(GcChargeV2::Core(out.length(), amount))
        } else {
          records.push(
            GcChargeV2::Static(
              out.length(),
              instrs[next].opcode - 0xFB00,
              amount,
            ),
          )
        }
        i = next
      }
      None =>
        match
          gc_match_runtime_v2(
            instrs,
            i,
            idx.fuel_global,
            idx.len_global,
            idx.exhaust_func,
            idx.overflow_func,
          ) {
          Some((base, per_unit, threshold)) => {
            let next = i + 24
            if next >= instrs.length() || !gc_is_gc_v2(instrs[next]) {
              push_violation(
                violations,
                VF_803,
                body_index,
                i,
                "运行期预扣片段之后不是 GC 指令",
              )
              return out
            }
            records.push(
              GcChargeV2::Runtime(
                out.length(),
                instrs[next].opcode - 0xFB00,
                base,
                per_unit,
                threshold,
              ),
            )
            i = next
          }
          None => {
            out.push(instrs[i])
            i = i + 1
          }
        }
    }
  }
  // VF-801：擦除后的业务指令中不得残留任何未计量动态 Core 指令，也不得
  // 出现未在 `gc-cost-v2` 登记的 `0xFBxx` 指令。先于分段重算报告，避免
  // 分段器因无法定价而提前中止。
  let mut unmetered = false
  for ins in out {
    if ins.opcode >= 0xFB00 && !gc_is_gc_v2(ins) {
      push_violation(
        violations,
        VF_801,
        body_index,
        ins.offset,
        "未登记的 GC 指令：" + ins.name,
      )
      unmetered = true
    } else if gc_is_dynamic_core_v2(ins.opcode) {
      push_violation(
        violations,
        VF_801,
        body_index,
        ins.offset,
        "未计量动态 Core 指令：" + ins.name,
      )
      unmetered = true
    }
  }
  if unmetered {
    return out
  }
  // 独立重算期望点。
  let core_exp = Map([])
  for run in gc_core_runs_v2_mode(out, cm, imported_funcs, coalesce) {
    core_exp.set(run.start, run.amount)
  }
  let gc_exp = gc_expected_map_v2(out)
  let core_seen : Map[Int32, Bool] = Map([])
  let gc_seen : Map[Int32, Bool] = Map([])
  for rec in records {
    match rec {
      GcChargeV2::Core(pos, amount) => {
        if core_seen.contains(pos) {
          push_violation(
            violations,
            VF_802,
            body_index,
            pos,
            "重复的 Core 预扣片段",
          )
          continue
        }
        match core_exp.get(pos) {
          Some(want) =>
            if want != amount {
              push_violation(
                violations,
                VF_802,
                body_index,
                pos,
                "Core 预扣金额与 cost-v1 分段不一致",
              )
            }
          None =>
            push_violation(
              violations,
              VF_802,
              body_index,
              pos,
              "Core 预扣片段不在任何 cost-v1 分段起点",
            )
        }
        core_seen.set(pos, true)
      }
      GcChargeV2::Static(pos, sub, amount) => {
        if gc_seen.contains(pos) {
          push_violation(
            violations,
            VF_803,
            body_index,
            pos,
            "重复的 GC 预扣片段",
          )
          continue
        }
        if pos >= out.length() ||
          !gc_is_gc_v2(out[pos]) ||
          out[pos].opcode - 0xFB00 != sub {
          push_violation(
            violations,
            VF_803,
            body_index,
            pos,
            "预扣片段后不是匹配的 GC 指令",
          )
          continue
        }
        match gc_exp.get(pos) {
          Some(GcExpectedV2::Static(want)) =>
            if want != amount {
              push_violation(
                violations,
                VF_803,
                body_index,
                pos,
                "GC 静态预扣金额与 gc-cost-v2 不一致",
              )
            }
          Some(GcExpectedV2::Runtime(_, _, _)) =>
            push_violation(
              violations,
              VF_803,
              body_index,
              pos,
              "运行期站点被插成静态预扣",
            )
          None =>
            push_violation(
              violations,
              VF_803,
              body_index,
              pos,
              "GC 预扣片段不在 gc-cost-v2 站点",
            )
        }
        out_sites.push(pos)
        gc_seen.set(pos, true)
      }
      GcChargeV2::Runtime(pos, sub, base, per_unit, threshold) => {
        if gc_seen.contains(pos) {
          push_violation(
            violations,
            VF_803,
            body_index,
            pos,
            "重复的 GC 运行期片段",
          )
          continue
        }
        if pos >= out.length() ||
          !gc_is_gc_v2(out[pos]) ||
          out[pos].opcode - 0xFB00 != sub {
          push_violation(
            violations,
            VF_803,
            body_index,
            pos,
            "运行期片段后不是匹配的 GC 指令",
          )
          continue
        }
        match gc_exp.get(pos) {
          Some(GcExpectedV2::Runtime(eb, ep, et)) =>
            if eb.to_int64() != base ||
              ep.to_int64() != per_unit ||
              et != threshold {
              push_violation(
                violations,
                VF_803,
                body_index,
                pos,
                "运行期片段的 base/per_unit/threshold 与 gc-cost-v2 不一致",
              )
            }
          Some(GcExpectedV2::Static(_)) =>
            push_violation(
              violations,
              VF_803,
              body_index,
              pos,
              "静态站点被插成运行期预扣",
            )
          None =>
            push_violation(
              violations,
              VF_803,
              body_index,
              pos,
              "运行期片段不在 gc-cost-v2 站点",
            )
        }
        out_sites.push(pos)
        gc_seen.set(pos, true)
      }
    }
  }
  for key in core_exp.keys() {
    if !core_seen.contains(key) {
      push_violation(
        violations,
        VF_802,
        body_index,
        key,
        "Core 分段起点缺少预扣片段",
      )
    }
  }
  for key in gc_exp.keys() {
    let mut must = true
    if coalesce {
      // 静态站点已并入分段预扣；只有运行期站点仍需独立片段。
      match gc_exp.get(key) {
        Some(GcExpectedV2::Runtime(_, _, _)) => ()
        _ => must = false
      }
    }
    if must && !gc_seen.contains(key) {
      push_violation(
        violations,
        VF_803,
        body_index,
        key,
        "GC 指令缺少预扣片段",
      )
    }
  }
  out
}

///|
/// 独立验证 `gc-restricted-2` 计量模块。
pub fn verify_gc_v2(
  metered_bytes : Bytes,
  original : Bytes?,
  violations : Array[ViolationV2],
  cost? : @cost.CostModel,
) -> GcVerifyResultV2 {
  match cost {
    Some(cm) =>
      verify_gc_v2_mode(metered_bytes, original, violations, false, cost=cm)
    None => verify_gc_v2_mode(metered_bytes, original, violations, false)
  }
}

///|
/// 独立验证 `gc-restricted-2` 计量模块；`coalesce` 对应零松弛精确合并输出。
pub fn verify_gc_v2_mode(
  metered_bytes : Bytes,
  original : Bytes?,
  violations : Array[ViolationV2],
  coalesce : Bool,
  cost? : @cost.CostModel,
) -> GcVerifyResultV2 {
  let m = try @wasm.decode_module_gc_v2(metered_bytes) catch {
    e => {
      push_violation(
        violations,
        VF_804,
        -1,
        -1,
        "gc-restricted-2 模块解码失败：" + e.describe(),
      )
      return { checked: false, sites: 0, core_runs: 0, erased_sha256: "", }
    }
  } noraise {
    v => v
  }
  if m.types.length() < 4 ||
    m.funcs.length() < 5 ||
    m.globals.length() < 3 ||
    m.exports.length() < 3 ||
    m.codes.length() < 5 {
    push_violation(
      violations,
      VF_804,
      -1,
      -1,
      "模块末尾缺少 gc-metering-layout-v2 追加布局",
    )
    return { checked: false, sites: 0, core_runs: 0, erased_sha256: "", }
  }
  let orig_types = m.types.length() - 4
  let orig_funcs = m.funcs.length() - 5
  let orig_globals = m.globals.length() - 3
  let orig_exports = m.exports.length() - 3
  let idx = gc_indices_v2(
    m.imported_func_count(),
    orig_funcs,
    m.imported_global_count(),
    orig_globals,
  )
  if !gc_validate_layout_v2(
      m, idx, orig_types, orig_funcs, orig_globals, orig_exports, violations,
    ) {
    return { checked: false, sites: 0, core_runs: 0, erased_sha256: "", }
  }
  let cm = cost.unwrap_or(@cost.default_cost_model())
  let imported_funcs = m.imported_func_count()
  let erased_codes : Array[@wasm.FuncBody] = []
  let sites : Array[Int32] = []
  let mut core_runs = 0
  let mut fi = 0
  while fi < orig_funcs {
    let body = m.codes[fi]
    let instrs = try
      gc_strip_body_v2(
        body, idx, cm, imported_funcs, violations, fi, sites, coalesce,
      )
    catch {
      @wasm.LfError::Unsupported(msg, off) => {
        push_violation(
          violations,
          VF_801,
          fi,
          off,
          "GC 擦除遇到未计量指令：" + msg,
        )
        body.instrs
      }
      e => {
        push_violation(
          violations,
          VF_802,
          fi,
          -1,
          "GC 擦除失败：" + e.describe(),
        )
        body.instrs
      }
    } noraise {
      v => v
    }
    let runs = try
      gc_core_runs_v2_mode(instrs, cm, imported_funcs, coalesce)
    catch {
      e => {
        push_violation(
          violations,
          VF_802,
          fi,
          -1,
          "GC Core 区间重切失败：" + e.describe(),
        )
        []
      }
    } noraise {
      v => v
    }
    core_runs = core_runs + runs.length()
    erased_codes.push({ locals: body.locals, instrs, })
    fi = fi + 1
  }
  let erased : @wasm.Module = {
    types: m.types[0:orig_types].to_owned(),
    imports: m.imports,
    funcs: m.funcs[0:orig_funcs].to_owned(),
    globals: m.globals[0:orig_globals].to_owned(),
    exports: m.exports[0:orig_exports].to_owned(),
    start: m.start,
    codes: erased_codes,
    passthrough: m.passthrough,
    customs: m.customs,
  }
  let erased_bytes = @wasm.encode_module(erased)
  let erased_sha = @cert.sha256_hex(erased_bytes)
  match original {
    Some(orig) =>
      if !bytes_eq(erased_bytes, orig) {
        push_violation(
          violations,
          VF_804,
          -1,
          -1,
          "GC 逆序擦除后的字节与原模块不一致",
        )
      }
    None => ()
  }
  {
    checked: true,
    sites: sites.length(),
    core_runs,
    erased_sha256: erased_sha,
  }
}
