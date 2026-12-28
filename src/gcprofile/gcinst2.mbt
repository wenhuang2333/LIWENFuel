///|
/// `gc-metering-layout-v2`：把 `gc-cost-v2` 的 `precharge` 与
/// `runtime-precharge` 站点都变成模块内部的燃料扣减。
///
/// 静态、立即数与字面长度站点在指令前扣固定金额；运行期长度站点先用
/// 暂存全局保存栈顶长度，按 `checked-i64` 检查 `base + per_unit × length`
/// 不溢出，再扣费，最后把长度放回栈顶，指令本身看到的数据不变。
///
/// 追加块在 `gc-metering-layout-v1` 的基础上多一个暂存全局与一个溢出
/// 入口函数；原有索引前缀不变，擦除后与原模块逐字节相等。

///|
/// `gc-instrument-v2` 报告 schema 版本。
pub const GC_INSTRUMENT2_SCHEMA_VERSION : String = "gc-instrument-v2"

///|
/// `gc-instrument-check-v2` 独立复核报告 schema 版本。
pub const GC_INSTRUMENT2_CHECK_SCHEMA_VERSION : String = "gc-instrument-check-v2"

///|
/// `gc-metering-layout-v2` 追加布局标识。
pub const GC_METERING_LAYOUT_V2_ID : String = "gc-metering-layout-v2"

///|
/// 仅含静态/字面/立即数 GC 站点的插桩报告状态。
pub const GC_INSTRUMENT2_STATUS_STATIC : String = "instrumented-static"

///|
/// 含运行期长度 GC 站点的插桩报告状态。
pub const GC_INSTRUMENT2_STATUS_DYNAMIC : String = "instrumented-dynamic"

///|
/// v2 独立复核通过状态。
pub const GC_INSTRUMENT2_CHECK_STATUS : String = "verified"

///|
/// v2 独立复核失败状态。
pub const GC_INSTRUMENT2_MISMATCH_STATUS : String = "mismatch"

///|
/// 运行期动态成本默认操作数名称。
pub const GC_INSTRUMENT2_RUNTIME_OPERAND : String = "length"

///|
/// `gc-metering-layout-v2` 的规范文本。
pub fn gc_metering_layout_v2_canonical() -> String {
  let b = StringBuilder()
  b.write_string("gc-metering-layout-v2\n")
  b.write_string("version|gc-restricted-2\n")
  b.write_string("order|append-only|types,funcs,globals,exports\n")
  b.write_string("type|0|()->()\n")
  b.write_string("type|1|()->i64\n")
  b.write_string("type|2|(i64)->()\n")
  b.write_string("type|3|()->i32\n")
  b.write_string("function|F_EXHAUST|0\n")
  b.write_string("function|F_OVERFLOW|0\n")
  b.write_string("function|fuel_get|1\n")
  b.write_string("function|fuel_set|2\n")
  b.write_string("function|status|3\n")
  b.write_string("global|G_FUEL|mut|i64\n")
  b.write_string("global|G_STATUS|mut|i32\n")
  b.write_string("global|G_LEN|mut|i32\n")
  b.write_string("export|fuel_get|function|2\n")
  b.write_string("export|fuel_set|function|3\n")
  b.write_string("export|status|function|4\n")
  b.write_string("indices|original-prefix-preserved\n")
  b.to_string()
}

///|
/// `gc-metering-layout-v2` 规范文本的 SHA-256 摘要。
pub fn gc_metering_layout_v2_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(gc_metering_layout_v2_canonical()))
}

///|
/// 一个被插桩的 GC 站点。
pub(all) struct GcInstrument2Site {
  body_index : Int32
  offset : Int32
  subopcode : Int32
  name : String
  checkpoint : String
  units : Int64?
  cost : Int64?
  runtime_operand : String?
  zero_length : String
  overflow : String
  trap_order : String
}

///|
/// 一次 v2 GC 插桩报告。
pub(all) struct GcInstrument2Report {
  schema_version : String
  profile_version : String
  cost_model : String
  cost_model_sha256 : String
  layout_id : String
  layout_sha256 : String
  status : String
  original_sha256 : String
  instrumented_sha256 : String
  erased_sha256 : String
  start_fuel : Int64
  body_count : Int32
  instruction_count : Int32
  site_count : Int32
  /// GC 静态预扣点与 Core 分段预扣点合计
  precharge_sites : Int32
  runtime_sites : Int32
  /// GC 扣费片段与 Core 分段预扣点合计
  charge_points : Int32
  static_cost_total : Int64?
  /// Core 预扣分段数量（`cost-v1` R1–R6，遇到 GC 站点截断）
  core_charge_sites : Int32
  /// Core 指令静态预扣总额
  core_static_cost_total : Int64
  runtime_operand : String
  receipt_ready : Bool
  sites : Array[GcInstrument2Site]
  report_sha256 : String
}

///|
/// 一次 v2 插桩独立复核报告。
pub(all) struct GcInstrument2CheckReport {
  schema_version : String
  profile_version : String
  cost_model : String
  cost_model_sha256 : String
  layout_id : String
  layout_sha256 : String
  status : String
  original_sha256 : String
  instrumented_sha256 : String
  erased_sha256 : String
  erased_bytes_equal : Bool
  report_bound : Bool
  expected_sites : Int32
  checked_sites : Int32
  /// 原模块应计费的 Core 指令数
  expected_core_sites : Int32
  /// 擦除时识别到的 Core 预扣片段数
  checked_core_sites : Int32
  mismatches : Array[String]
  check_sha256 : String
}

///|
/// v2 追加布局使用的索引。
priv struct Gc5Indices {
  fuel_global : Int32
  status_global : Int32
  len_global : Int32
  exhaust_func : Int32
  overflow_func : Int32
  fuel_get : Int32
  fuel_set : Int32
  status_fget : Int32
}

///|
/// v2 索引转换出 v1 辅助函数体所需的字段。
fn gc5_as_v1(idx : Gc5Indices) -> Gc3Indices {
  {
    fuel_global: idx.fuel_global,
    status_global: idx.status_global,
    exhaust_func: idx.exhaust_func,
    fuel_get: idx.fuel_get,
    fuel_set: idx.fuel_set,
    status_fget: idx.status_fget,
  }
}

///|
fn gc5_indices(
  imported_funcs : Int32,
  defined_funcs : Int32,
  imported_globals : Int32,
  defined_globals : Int32,
) -> Gc5Indices {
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
fn gc5_eager_fragment(
  fuel_global : Int32,
  exhaust_func : Int32,
  amount : Int64,
  offset : Int32,
) -> Array[@wasm.Instr] {
  [
    gc3_mk(0x23, @wasm.Imm::Idx(fuel_global), offset),
    gc3_mk(0x42, @wasm.Imm::I64(amount), offset),
    gc3_op(0x7D),
    gc3_mk(0x24, @wasm.Imm::Idx(fuel_global), offset),
    gc3_mk(0x23, @wasm.Imm::Idx(fuel_global), offset),
    gc3_mk(0x42, @wasm.Imm::I64(0L), offset),
    gc3_op(0x53),
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), offset),
    gc3_mk(0x10, @wasm.Imm::Idx(exhaust_func), offset),
    gc3_op(0x0B),
  ]
}

///|
/// 运行期站点允许的最大长度；超过即按 `checked-i64` 溢出拒绝。
fn gc5_threshold(base : Int32, per_unit : Int32) -> Int64 {
  let max : Int64 = 9223372036854775807L
  let b = base.to_int64()
  if per_unit > 0 {
    (max - b) / per_unit.to_int64()
  } else {
    max - b
  }
}

///|
/// 运行期扣费片段：暂存长度、检查溢出、扣费、放回长度。
fn gc5_runtime_fragment(
  idx : Gc5Indices,
  base : Int32,
  per_unit : Int32,
  offset : Int32,
) -> Array[@wasm.Instr] {
  let threshold = gc5_threshold(base, per_unit)
  [
    gc3_mk(0x24, @wasm.Imm::Idx(idx.len_global), offset), // 保存 length
    gc3_mk(0x23, @wasm.Imm::Idx(idx.len_global), offset),
    gc3_op(0xAD), // i64.extend_i32_u
    gc3_mk(0x42, @wasm.Imm::I64(threshold), offset),
    gc3_op(0x56), // i64.gt_u
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), offset),
    gc3_mk(0x10, @wasm.Imm::Idx(idx.overflow_func), offset),
    gc3_op(0x0B),
    gc3_mk(0x23, @wasm.Imm::Idx(idx.fuel_global), offset),
    gc3_mk(0x42, @wasm.Imm::I64(per_unit.to_int64()), offset),
    gc3_mk(0x23, @wasm.Imm::Idx(idx.len_global), offset),
    gc3_op(0xAD), // i64.extend_i32_u
    gc3_op(0x7E), // i64.mul
    gc3_mk(0x42, @wasm.Imm::I64(base.to_int64()), offset),
    gc3_op(0x7C), // i64.add
    gc3_op(0x7D), // i64.sub
    gc3_mk(0x24, @wasm.Imm::Idx(idx.fuel_global), offset),
    gc3_mk(0x23, @wasm.Imm::Idx(idx.fuel_global), offset),
    gc3_mk(0x42, @wasm.Imm::I64(0L), offset),
    gc3_op(0x53), // i64.lt_s
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), offset),
    gc3_mk(0x10, @wasm.Imm::Idx(idx.exhaust_func), offset),
    gc3_op(0x0B),
    gc3_mk(0x23, @wasm.Imm::Idx(idx.len_global), offset), // 恢复 length
  ]
}

///|
fn gc5_overflow_body(idx : Gc5Indices) -> Array[@wasm.Instr] {
  [
    gc3_mk(0x41, @wasm.Imm::I32(2), -1),
    gc3_mk(0x24, @wasm.Imm::Idx(idx.status_global), -1),
    gc3_op(0x00),
    gc3_op(0x0B),
  ]
}

///|
fn gc5_append_layout(
  m : @wasm.Module,
  idx : Gc5Indices,
  new_codes : Array[@wasm.FuncBody],
) -> @wasm.Module {
  let types = []
  for t in m.types {
    types.push(t)
  }
  let t_base = @wasm.type_index_count(m.types)
  let mut k = 0
  while k < 4 {
    types.push(gc3_layout_type_bytes(k))
    k = k + 1
  }
  let funcs = []
  for t in m.funcs {
    funcs.push(t)
  }
  funcs.push(t_base)
  funcs.push(t_base)
  funcs.push(t_base + 1)
  funcs.push(t_base + 2)
  funcs.push(t_base + 3)
  let globals = []
  for g in m.globals {
    globals.push(g)
  }
  globals.push(gc3_global_i64(GC_INSTRUMENT_START_FUEL))
  globals.push(gc3_global_i32(0))
  globals.push(gc3_global_i32(0))
  let codes = []
  for c in new_codes {
    codes.push(c)
  }
  codes.push({ locals: [], instrs: gc3_exhaust_body(gc5_as_v1(idx)), })
  codes.push({ locals: [], instrs: gc5_overflow_body(idx), })
  codes.push({ locals: [], instrs: gc3_fuel_get_body(gc5_as_v1(idx)), })
  codes.push({ locals: [], instrs: gc3_fuel_set_body(gc5_as_v1(idx)), })
  codes.push({ locals: [], instrs: gc3_status_body(gc5_as_v1(idx)), })
  let exports = []
  for e in m.exports {
    exports.push(e)
  }
  exports.push({ name: "__lf_fuel_get", kind: 0x00, index: idx.fuel_get, })
  exports.push({ name: "__lf_fuel_set", kind: 0x00, index: idx.fuel_set, })
  exports.push({ name: "__lf_status", kind: 0x00, index: idx.status_fget, })
  {
    types,
    imports: m.imports,
    funcs,
    globals,
    exports,
    start: m.start,
    codes,
    passthrough: m.passthrough,
    customs: m.customs,
  }
}

///|
/// 判定一个指令是否属于 `gc-cost-v2` 覆盖的 GC 指令。
fn gc5_is_gc(instr : @wasm.Instr) -> Bool {
  if instr.opcode < 0xFB00 {
    return false
  }
  let sub = instr.opcode - 0xFB00
  match gc_cost_rule_v2(sub) {
    Some(_) => true
    None => false
  }
}

///|
/// `cost-v1` 中成本由运行期操作数决定的 Core 指令（K6）。它们在
/// `gc-restricted-2` 中没有对应的运行期预扣片段，必须 fail-closed，
/// 不能按静态 0 放行。
fn gc5_is_dynamic_core_opcode(opcode : Int32) -> Bool {
  opcode == 0x40 || // memory.grow
  opcode == 0xFC08 || // memory.init
  opcode == 0xFC0A || // memory.copy
  opcode == 0xFC0B || // memory.fill
  opcode == 0xFC0C || // table.init
  opcode == 0xFC0E || // table.copy
  opcode == 0xFC0F || // table.grow
  opcode == 0xFC11 // table.fill
}

///|
/// 一条 Core 指令在 `cost-v1` 下的静态预扣额。
///
/// 返回 `None` 表示该指令不可静态计费（未登记或 K6 动态成本），调用方必须
/// 拒绝该模块。GC 指令（`0xFB` 前缀）返回 `None`，由 `gc-cost-v2` 站点单独计费。
fn gc5_core_cost(
  cm : @cost.CostModel,
  ins : @wasm.Instr,
  imported_funcs : Int32,
) -> Int32? {
  if ins.opcode >= 0xFB00 {
    return None
  }
  if gc5_is_dynamic_core_opcode(ins.opcode) {
    return None
  }
  match cm.static_cost(ins.opcode) {
    None => None
    Some(cost) =>
      // 与 `cost-v1`（`src/verify/scan.mbt` 的 `cost_of`、`src/plan/bound.mbt`
      // 的 `instr_cost`）一致：调用导入函数时整条 `call`/`return_call` 按
      // `import_call_cost`（20）计，而不是静态 5 再叠加 20。
      if ins.opcode == 0x10 || ins.opcode == 0x12 {
        match ins.imm {
          @wasm.Imm::Idx(target) =>
            if target < imported_funcs {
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
/// 一个 Core 预扣分段：在平铺指令流的下标 `start` 之前一次性预扣
/// `amount`。分段的一端由 `cost-v1` 的 R1–R6 决定，另一端由运行期 GC
/// 站点截断——GC 站点自带预扣片段，位于其后的 Core 指令必须单独成段，
/// 以免在 GC 站点 trap 之前先扣掉未执行的成本。
priv struct Gc5CoreRun {
  start : Int32
  amount : Int64
}

///|
/// 计算一个函数体的 Core 预扣分段。
///
/// 复用 `@plan` 的 R1–R6 分段规划（死区不计量、`block`/`loop` 后开新段、
/// 终结指令后开新段），再在每个 GC 站点处截断。分段金额是段内 Core
/// 指令静态成本之和（含导入调用的固定权重）。
fn gc5_core_runs(
  instrs : Array[@wasm.Instr],
  cm : @cost.CostModel,
  imported_funcs : Int32,
) -> Array[Gc5CoreRun] raise @wasm.LfError {
  for ins in instrs {
    if !gc5_is_gc(ins) {
      if ins.opcode >= 0xFB00 {
        raise @wasm.LfError::Unsupported(
          "GC instruction without a gc-cost-v2 rule: " + ins.name,
          ins.offset,
        )
      }
      match gc5_core_cost(cm, ins, imported_funcs) {
        Some(_) => ()
        None =>
          raise @wasm.LfError::Unsupported(
            "core instruction cannot be metered under gc-restricted-2: " +
            ins.name,
            ins.offset,
          )
      }
    }
  }
  // 先让树解析失败显式暴露，而不是被 `plan_func` 归为“无分段”。
  let _tree = @plan.build_tree(instrs)
  let body : @wasm.FuncBody = { locals: [], instrs, }
  let plan = @plan.Planner::new(cm, imported_funcs).plan_func(0, body)
  if plan.dynamic_sites.length() > 0 {
    let (pos, _) = plan.dynamic_sites[0]
    let ins = instrs[pos]
    raise @wasm.LfError::Unsupported(
      "core instruction cannot be metered under gc-restricted-2: " + ins.name,
      ins.offset,
    )
  }
  let runs : Array[Gc5CoreRun] = []
  for seg in plan.segments {
    let mut run_start = seg.start_index
    let mut amount : Int64 = 0L
    let end = seg.start_index + seg.length
    for j in seg.start_index..<end {
      let ins = instrs[j]
      if gc5_is_gc(ins) {
        if amount > 0L {
          runs.push({ start: run_start, amount, })
        }
        run_start = j + 1
        amount = 0L
      } else {
        match gc5_core_cost(cm, ins, imported_funcs) {
          Some(cost) => amount = amount + cost.to_int64()
          None =>
            raise @wasm.LfError::Unsupported(
              "core instruction cannot be metered under gc-restricted-2: " +
              ins.name,
              ins.offset,
            )
        }
      }
    }
    if amount > 0L {
      runs.push({ start: run_start, amount, })
    }
  }
  runs
}

///|
/// 读取 Core 指令的静态成本；未登记或动态 Core 指令直接 fail-closed。
fn gc5_require_core_cost(
  cm : @cost.CostModel,
  ins : @wasm.Instr,
  imported_funcs : Int32,
) -> Int32 raise @wasm.LfError {
  match gc5_core_cost(cm, ins, imported_funcs) {
    Some(cost) => cost
    None =>
      raise @wasm.LfError::Unsupported(
        "core instruction cannot be metered under gc-restricted-2: " + ins.name,
        ins.offset,
      )
  }
}

///|
/// 精确零松弛合并（`B_max = 0`）的 Core 分段：静态 GC 站点成本并入所在
/// 分段的单一预扣，运行期站点与原有控制流边界仍然切段。重建规则与
/// `src/verify_v2` 的独立线扫一一对应。
fn gc5_core_runs_coalesced(
  instrs : Array[@wasm.Instr],
  cm : @cost.CostModel,
  imported_funcs : Int32,
  static_costs : Map[Int32, Int64],
) -> Array[Gc5CoreRun] raise @wasm.LfError {
  for ins in instrs {
    if !gc5_is_gc(ins) {
      if ins.opcode >= 0xFB00 {
        raise @wasm.LfError::Unsupported(
          "GC instruction without a gc-cost-v2 rule: " + ins.name,
          ins.offset,
        )
      }
      match gc5_core_cost(cm, ins, imported_funcs) {
        Some(_) => ()
        None =>
          raise @wasm.LfError::Unsupported(
            "core instruction cannot be metered under gc-restricted-2: " +
            ins.name,
            ins.offset,
          )
      }
    }
  }
  let runs : Array[Gc5CoreRun] = []
  let mut run_start = 0
  let mut amount : Int64 = 0L
  let mut seen = false
  let mut dead = false
  let mut dead_depth = 0
  let mut i = 0
  while i < instrs.length() {
    let ins = instrs[i]
    let code = ins.opcode
    if gc5_is_gc(ins) {
      let mut folded = false
      if !dead {
        match static_costs.get(i) {
          Some(cost) => {
            if !seen {
              run_start = i
              seen = true
            }
            amount = amount + cost
            folded = true
          }
          None => ()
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
        let cost = gc5_require_core_cost(cm, ins, imported_funcs)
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
        let cost = gc5_require_core_cost(cm, ins, imported_funcs)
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
    } else if gc5_is_core_terminator(code) {
      if !dead {
        let cost = gc5_require_core_cost(cm, ins, imported_funcs)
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
      if !dead && gc5_is_unconditional(code) {
        dead = true
        dead_depth = 0
      }
    } else if !dead {
      let cost = gc5_require_core_cost(cm, ins, imported_funcs)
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
  gc5_hoist_if_else_runs(instrs, runs, static_costs)
}

///|
/// 零松弛合并的 `if`/`else` 公共下界上提（`B_max = 0`）：
/// 当 `if` 之前已有同一存活直线段（中间无控制流与运行期 GC 站点），且
/// `then`/`else` 两个分支首段均为正成本时，把 `m = min(c_then, c_else)`
/// 提前到 `if` 之前的预扣点（仍在条件求值之后），保留精确语义与 Trap
/// 次序，并按嵌套自底向上消除多余预扣片段。
fn gc5_hoist_if_else_runs(
  instrs : Array[@wasm.Instr],
  runs : Array[Gc5CoreRun],
  static_costs : Map[Int32, Int64],
) -> Array[Gc5CoreRun] {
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
    if gc5_is_gc(ins) {
      if !static_costs.contains(i) {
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
    } else if gc5_is_core_terminator(code) {
      cur_pre = -1
    }
    i = i + 1
  }
  let hoisted : Array[Gc5CoreRun] = []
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
fn gc5_is_core_terminator(code : Int32) -> Bool {
  match code {
    0x0C | 0x0D | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 | 0xD5 | 0xD6 => true
    _ => false
  }
}

///|
fn gc5_is_unconditional(code : Int32) -> Bool {
  match code {
    0x0C | 0x0E | 0x0F | 0x12 | 0x13 | 0x00 => true
    _ => false
  }
}

///|
/// 独立验证器专用的平铺线扫 Core 分段重建（不依赖 `@plan` 树形规划器，避免共模错误）。
fn gc5_rescan_core_runs(
  instrs : Array[@wasm.Instr],
  cm : @cost.CostModel,
  imported_funcs : Int32,
) -> Array[Gc5CoreRun] raise @wasm.LfError {
  let runs : Array[Gc5CoreRun] = []
  let mut run_start = 0
  let mut amount : Int64 = 0L
  let mut seen = false
  let mut dead = false
  let mut dead_depth = 0
  let mut i = 0
  while i < instrs.length() {
    let ins = instrs[i]
    let code = ins.opcode
    if !gc5_is_gc(ins) {
      if code >= 0xFB00 {
        raise @wasm.LfError::Unsupported(
          "GC instruction without a gc-cost-v2 rule: " + ins.name,
          ins.offset,
        )
      }
      if gc5_core_cost(cm, ins, imported_funcs) is None {
        raise @wasm.LfError::Unsupported(
          "core instruction cannot be metered under gc-restricted-2: " +
          ins.name,
          ins.offset,
        )
      }
    }
    if gc5_is_gc(ins) {
      if !dead && amount > 0L {
        runs.push({ start: run_start, amount, })
      }
      amount = 0L
      seen = false
    } else if code == 0x02 || code == 0x03 || code == 0x04 {
      if !dead {
        let cost = gc5_require_core_cost(cm, ins, imported_funcs)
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
        let cost = gc5_require_core_cost(cm, ins, imported_funcs)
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
    } else if gc5_is_core_terminator(code) {
      if !dead {
        let cost = gc5_require_core_cost(cm, ins, imported_funcs)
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
      if !dead && gc5_is_unconditional(code) {
        dead = true
        dead_depth = 0
      }
    } else if !dead {
      let cost = gc5_require_core_cost(cm, ins, imported_funcs)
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
  runs
}

///|
/// 独立验证器使用的 Core 分段计数（走平铺线扫）。
fn gc5_core_charge_count_independent(
  m : @wasm.Module,
  cm : @cost.CostModel,
  imported_funcs : Int32,
) -> Int32 raise @wasm.LfError {
  let mut count = 0
  for body in m.codes {
    count = count +
      gc5_rescan_core_runs(body.instrs, cm, imported_funcs).length()
  }
  count
}

///|
/// 公开的 Core 预扣汇总：返回 (站点数, 静态成本总额)。运行期报告用它把
/// Core 指令的预扣计入 `site_count` 与 `static_cost_total`。
pub fn gc_core_charge_summary_v2(
  bytes : Bytes,
) -> (Int32, Int64) raise @wasm.LfError {
  let m = @wasm.decode_module_gc_v2(bytes)
  let cm = @cost.default_cost_model()
  let imported_funcs = m.imported_func_count()
  let mut sites = 0
  let mut total : Int64 = 0L
  for body in m.codes {
    for run in gc5_core_runs(body.instrs, cm, imported_funcs) {
      sites = sites + 1
      total = total + run.amount
    }
  }
  (sites, total)
}

///|
fn gc5_site_key(body_index : Int32, offset : Int32) -> String {
  body_index.to_string() + ":" + offset.to_string()
}

///|
/// 站点检查点、单位与成本由成本站点报告给出；负长度和溢出站点 fail-closed。
fn gc5_site_from_cost(
  site : GcCostSite,
) -> GcInstrument2Site raise @wasm.LfError {
  let rule = match gc_cost_rule_v2(site.subopcode) {
    Some(value) => value
    None =>
      raise @wasm.LfError::Unsupported(
        "GC instruction without a gc-cost-v2 rule: " + site.name,
        site.offset,
      )
  }
  match site.reason {
    "static" =>
      {
        body_index: site.body_index,
        offset: site.offset,
        subopcode: site.subopcode,
        name: site.name,
        checkpoint: "precharge",
        units: None,
        cost: Some(rule.base.to_int64()),
        runtime_operand: None,
        zero_length: rule.zero_length,
        overflow: rule.overflow,
        trap_order: rule.trap_order,
      }
    "immediate-count" | "literal-length" =>
      {
        body_index: site.body_index,
        offset: site.offset,
        subopcode: site.subopcode,
        name: site.name,
        checkpoint: "precharge",
        units: Some(site.units),
        cost: site.cost,
        runtime_operand: None,
        zero_length: rule.zero_length,
        overflow: rule.overflow,
        trap_order: rule.trap_order,
      }
    "operand-length-not-literal" =>
      {
        body_index: site.body_index,
        offset: site.offset,
        subopcode: site.subopcode,
        name: site.name,
        checkpoint: "runtime-precharge",
        units: None,
        cost: None,
        runtime_operand: Some(rule.source.operand()),
        zero_length: rule.zero_length,
        overflow: rule.overflow,
        trap_order: rule.trap_order,
      }
    reason =>
      raise @wasm.LfError::Unsupported(
        "GC site cannot be precharged (" + reason + "): " + site.name,
        site.offset,
      )
  }
}

///|
/// 插桩 `gc-restricted-2` 模块；输入必须是规范编码。
pub fn gc_instrument_v2(
  bytes : Bytes,
) -> (Bytes, GcInstrument2Report) raise @wasm.LfError {
  gc_instrument_v2_opts(bytes, false)
}

///|
/// `gc-restricted-2` 插桩核心；`coalesce` 开启零松弛精确合并。
pub fn gc_instrument_v2_opts(
  bytes : Bytes,
  coalesce : Bool,
) -> (Bytes, GcInstrument2Report) raise @wasm.LfError {
  let m = @wasm.decode_module_gc_v2(bytes)
  let canonical = @wasm.encode_module(m)
  if canonical != bytes {
    raise @wasm.LfError::Unsupported(
      "module encoding is not canonical; erase equivalence cannot be proven", -1,
    )
  }
  let reserved = ["__lf_fuel_get", "__lf_fuel_set", "__lf_status"]
  for name in reserved {
    for e in m.exports {
      if e.name == name {
        raise @wasm.LfError::ExportCollision(name)
      }
    }
  }
  let costs = gc_cost_sites_v2(bytes)
  if costs.sites.length() == 0 {
    raise @wasm.LfError::Unsupported(
      "module has no gc-restricted-2 cost sites", -1,
    )
  }
  let sites : Array[GcInstrument2Site] = []
  let site_index : Map[String, Int32] = Map([])
  let mut static_total : Int64 = 0L
  let mut runtime_count = 0
  for item in costs.sites {
    let site = gc5_site_from_cost(item)
    let key = gc5_site_key(site.body_index, site.offset)
    if site_index.contains(key) {
      raise @wasm.LfError::Malformed("duplicate GC site", site.offset)
    }
    site_index.set(key, sites.length())
    match site.cost {
      Some(value) => static_total = static_total + value
      None => runtime_count = runtime_count + 1
    }
    sites.push(site)
  }
  let idx = gc5_indices(
    m.imported_func_count(),
    m.func_count(),
    m.imported_global_count(),
    m.global_count(),
  )
  let new_codes : Array[@wasm.FuncBody] = []
  let mut inserted = 0
  let mut instruction_count = 0
  // Core 指令与 GC 站点共用同一个燃料全局与耗尽入口。Core 按 `cost-v1`
  // 的 R1–R6 分段，在控制流边界与 GC 站点处切段，每段只在起点插入一次
  // 静态预扣片段；这堵住“Core 零计费”的边界，同时把体积膨胀从逐指令的
  // ~4× 压回分段级。任何无法静态计费的 Core 指令仍然直接拒绝。
  let cm = @cost.default_cost_model()
  let imported_funcs = m.imported_func_count()
  let mut core_sites = 0
  let mut core_total : Int64 = 0L
  let mut fi = 0
  while fi < m.codes.length() {
    let body = m.codes[fi]
    let static_costs : Map[Int32, Int64] = Map([])
    if coalesce {
      let mut sj = 0
      for ins in body.instrs {
        match site_index.get(gc5_site_key(fi, ins.offset)) {
          Some(k) =>
            match sites[k].cost {
              Some(cost) => static_costs.set(sj, cost)
              None => ()
            }
          None => ()
        }
        sj = sj + 1
      }
    }
    let core_runs = if coalesce {
      gc5_core_runs_coalesced(body.instrs, cm, imported_funcs, static_costs)
    } else {
      gc5_core_runs(body.instrs, cm, imported_funcs)
    }
    let precharge : Array[Int64] = Array::make(body.instrs.length(), 0L)
    for run in core_runs {
      precharge[run.start] = run.amount
      core_sites = core_sites + 1
      core_total = core_total + run.amount
    }
    let instrs : Array[@wasm.Instr] = []
    let mut ji = 0
    for ins in body.instrs {
      instruction_count = instruction_count + 1
      if precharge[ji] > 0L {
        for
          fragment in gc5_eager_fragment(
            idx.fuel_global,
            idx.exhaust_func,
            precharge[ji],
            ins.offset,
          ) {
          instrs.push(fragment)
        }
      }
      match site_index.get(gc5_site_key(fi, ins.offset)) {
        Some(index) => {
          let site = sites[index]
          if site.subopcode != ins.opcode - 0xFB00 || !gc5_is_gc(ins) {
            raise @wasm.LfError::Malformed(
              "GC site does not match the decoded instruction",
              ins.offset,
            )
          }
          match site.cost {
            Some(amount) =>
              if !coalesce {
                for
                  fragment in gc5_eager_fragment(
                    idx.fuel_global,
                    idx.exhaust_func,
                    amount,
                    ins.offset,
                  ) {
                  instrs.push(fragment)
                }
              }
            None => {
              let rule = match gc_cost_rule_v2(site.subopcode) {
                Some(value) => value
                None =>
                  raise @wasm.LfError::Unsupported(
                    "GC instruction without a gc-cost-v2 rule: " + site.name,
                    site.offset,
                  )
              }
              for
                fragment in gc5_runtime_fragment(
                  idx,
                  rule.base,
                  rule.per_unit,
                  ins.offset,
                ) {
                instrs.push(fragment)
              }
            }
          }
          inserted = inserted + 1
        }
        None =>
          if ins.opcode >= 0xFB00 {
            raise @wasm.LfError::Unsupported(
              "GC instruction without a gc-cost-v2 rule: " + ins.name,
              ins.offset,
            )
          }
      }
      instrs.push(ins)
      ji = ji + 1
    }
    new_codes.push({ locals: body.locals, instrs, })
    fi = fi + 1
  }
  if inserted != sites.length() {
    raise @wasm.LfError::Malformed("scan and decoder disagree on GC sites", -1)
  }
  let out = gc5_append_layout(m, idx, new_codes)
  let metered = @wasm.encode_module(out)
  let model = gc_cost_model_report_v2()
  let original_sha = @cert.sha256_hex(bytes)
  let instrumented_sha = @cert.sha256_hex(metered)
  let status = if runtime_count > 0 {
    GC_INSTRUMENT2_STATUS_DYNAMIC
  } else {
    GC_INSTRUMENT2_STATUS_STATIC
  }
  let static_cost_total = if runtime_count > 0 {
    None
  } else {
    Some(static_total)
  }
  let mut runtime_operand = GC_INSTRUMENT2_RUNTIME_OPERAND
  if runtime_count == 0 {
    runtime_operand = "-"
  } else {
    let mut found = false
    for site in sites {
      if !found {
        match site.runtime_operand {
          Some(name) => {
            runtime_operand = name
            found = true
          }
          None => ()
        }
      }
    }
  }
  let draft : GcInstrument2Report = {
    schema_version: GC_INSTRUMENT2_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: model.cost_model,
    cost_model_sha256: model.model_sha256,
    layout_id: GC_METERING_LAYOUT_V2_ID,
    layout_sha256: gc_metering_layout_v2_sha256(),
    status,
    original_sha256: original_sha,
    instrumented_sha256: instrumented_sha,
    erased_sha256: original_sha,
    start_fuel: GC_INSTRUMENT_START_FUEL,
    body_count: m.codes.length(),
    instruction_count,
    site_count: sites.length(),
    precharge_sites: if coalesce {
      core_sites
    } else {
      sites.length() - runtime_count + core_sites
    },
    runtime_sites: runtime_count,
    charge_points: if coalesce {
      core_sites + runtime_count
    } else {
      sites.length() + core_sites
    },
    static_cost_total,
    core_charge_sites: core_sites,
    core_static_cost_total: core_total,
    runtime_operand,
    receipt_ready: false,
    sites,
    report_sha256: "",
  }
  let report = {
    ..draft,
    report_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())),
  }
  (metered, report)
}

///|
/// 匹配运行期扣费片段；返回 `Some((base, per_unit, threshold))`。
fn gc5_match_runtime(
  instrs : Array[@wasm.Instr],
  i : Int32,
  idx : Gc5Indices,
) -> (Int64, Int64, Int64)? {
  if i + 24 >= instrs.length() {
    return None
  }
  let len = idx.len_global
  let fuel = idx.fuel_global
  if instrs[i].opcode != 0x24 || gc3_imm_idx(instrs[i].imm) != Some(len) {
    return None
  }
  if instrs[i + 1].opcode != 0x23 || gc3_imm_idx(instrs[i + 1].imm) != Some(len) {
    return None
  }
  if instrs[i + 2].opcode != 0xAD {
    return None
  }
  let threshold = match gc3_imm_i64(instrs[i + 3].imm) {
    Some(value) => value
    None => return None
  }
  if instrs[i + 3].opcode != 0x42 || instrs[i + 4].opcode != 0x56 {
    return None
  }
  if !gc5_void_if(instrs[i + 5]) {
    return None
  }
  if instrs[i + 6].opcode != 0x10 ||
    gc3_imm_idx(instrs[i + 6].imm) != Some(idx.overflow_func) ||
    instrs[i + 7].opcode != 0x0B {
    return None
  }
  if instrs[i + 8].opcode != 0x23 ||
    gc3_imm_idx(instrs[i + 8].imm) != Some(fuel) {
    return None
  }
  let per_unit = match gc3_imm_i64(instrs[i + 9].imm) {
    Some(value) => value
    None => return None
  }
  if instrs[i + 9].opcode != 0x42 {
    return None
  }
  if instrs[i + 10].opcode != 0x23 ||
    gc3_imm_idx(instrs[i + 10].imm) != Some(len) {
    return None
  }
  if instrs[i + 11].opcode != 0xAD || instrs[i + 12].opcode != 0x7E {
    return None
  }
  let base = match gc3_imm_i64(instrs[i + 13].imm) {
    Some(value) => value
    None => return None
  }
  if instrs[i + 13].opcode != 0x42 ||
    instrs[i + 14].opcode != 0x7C ||
    instrs[i + 15].opcode != 0x7D {
    return None
  }
  if instrs[i + 16].opcode != 0x24 ||
    gc3_imm_idx(instrs[i + 16].imm) != Some(fuel) {
    return None
  }
  if instrs[i + 17].opcode != 0x23 ||
    gc3_imm_idx(instrs[i + 17].imm) != Some(fuel) {
    return None
  }
  if instrs[i + 18].opcode != 0x42 ||
    gc3_imm_i64(instrs[i + 18].imm) != Some(0L) ||
    instrs[i + 19].opcode != 0x53 {
    return None
  }
  if !gc5_void_if(instrs[i + 20]) {
    return None
  }
  if instrs[i + 21].opcode != 0x10 ||
    gc3_imm_idx(instrs[i + 21].imm) != Some(idx.exhaust_func) ||
    instrs[i + 22].opcode != 0x0B {
    return None
  }
  if instrs[i + 23].opcode != 0x23 ||
    gc3_imm_idx(instrs[i + 23].imm) != Some(len) {
    return None
  }
  Some((base, per_unit, threshold))
}

///|
fn gc5_void_if(instr : @wasm.Instr) -> Bool {
  if instr.opcode != 0x04 {
    return false
  }
  match instr.imm {
    @wasm.Imm::BlockType(value) => value == b'\x40'
    _ => false
  }
}

///|
/// 擦除阶段记录到的一枚预扣片段，按逻辑位置（擦除后指令流的下标）登记。
priv enum Gc5ErasedCharge {
  /// Core 分段预扣：擦除后下标、金额、片段偏移
  Core(Int32, Int64, Int32)
  /// GC 静态预扣：擦除后下标、子操作码、金额、片段偏移
  GcStatic(Int32, Int32, Int64, Int32)
  /// GC 运行期预扣：擦除后下标、子操作码、base、per_unit、阈值、片段偏移
  GcRuntime(Int32, Int32, Int64, Int64, Int64, Int32)
}

///|
/// 独立重建的 GC 站点预期扣费。
priv enum Gc5ExpectedCharge {
  Static(Int64)
  Runtime(Int32, Int32, Int64)
}

///|
/// 一条 GC 指令在擦除后指令流里应使用哪种扣费片段。
///
/// 与插桩阶段 `gc_cost_sites_v2` 的判定一致：静态规则、立即数计数、以及
/// 长度操作数是紧邻 `i32.const` 字面量的 `operand-length` 站点走静态预扣；
/// 其余 `operand-length` 站点走运行期片段。
fn gc5_gc_expect(
  instrs : Array[@wasm.Instr],
  j : Int32,
  rule : GcCostRule,
) -> Gc5ExpectedCharge raise @wasm.LfError {
  let offset = instrs[j].offset
  match rule.source {
    GcCostSource::Static =>
      match rule.cost_for(0L) {
        Some(amount) => Gc5ExpectedCharge::Static(amount)
        None =>
          raise @wasm.LfError::Malformed(
            "gc-cost-v2 rule cannot price a static site", offset,
          )
      }
    GcCostSource::ImmediateCount =>
      match instrs[j].imm {
        @wasm.Imm::Idx2(_, count) =>
          match rule.cost_for(count.to_int64()) {
            Some(amount) => Gc5ExpectedCharge::Static(amount)
            None =>
              raise @wasm.LfError::Malformed(
                "gc-cost-v2 immediate count overflows", offset,
              )
          }
        _ =>
          raise @wasm.LfError::Malformed(
            "immediate-count site has no element count", offset,
          )
      }
    GcCostSource::OperandLength(_) => {
      let literal = if j > 0 && instrs[j - 1].opcode == 0x41 {
        match instrs[j - 1].imm {
          @wasm.Imm::I32(value) => if value >= 0 { Some(value) } else { None }
          _ => None
        }
      } else {
        None
      }
      match literal {
        Some(value) =>
          match rule.cost_for(value.to_int64()) {
            Some(amount) => Gc5ExpectedCharge::Static(amount)
            None =>
              raise @wasm.LfError::Malformed(
                "gc-cost-v2 operand length overflows", offset,
              )
          }
        None =>
          Gc5ExpectedCharge::Runtime(
            rule.base,
            rule.per_unit,
            gc5_threshold(rule.base, rule.per_unit),
          )
      }
    }
  }
}

///|
/// 静态 GC 站点报告里的 `units`；运行期站点为 `None`。
fn gc5_gc_units(
  instrs : Array[@wasm.Instr],
  j : Int32,
  rule : GcCostRule,
) -> Int64? {
  match rule.source {
    GcCostSource::Static => None
    GcCostSource::ImmediateCount =>
      match instrs[j].imm {
        @wasm.Imm::Idx2(_, count) => Some(count.to_int64())
        _ => None
      }
    GcCostSource::OperandLength(_) =>
      if j > 0 && instrs[j - 1].opcode == 0x41 {
        match instrs[j - 1].imm {
          @wasm.Imm::I32(value) =>
            if value >= 0 {
              Some(value.to_int64())
            } else {
              None
            }
          _ => None
        }
      } else {
        None
      }
  }
}

///|
/// 对擦除后的完整函数体独立重建两套期望：Core 分段起点与金额、每个 GC
/// 站点的扣费形态与金额。
fn gc5_expect_charges(
  instrs : Array[@wasm.Instr],
  cm : @cost.CostModel,
  imported_funcs : Int32,
) -> (Map[Int32, Int64], Map[Int32, Gc5ExpectedCharge]) raise @wasm.LfError {
  let core : Map[Int32, Int64] = Map([])
  for run in gc5_rescan_core_runs(instrs, cm, imported_funcs) {
    core.set(run.start, run.amount)
  }
  let gc : Map[Int32, Gc5ExpectedCharge] = Map([])
  let mut j = 0
  for ins in instrs {
    if gc5_is_gc(ins) {
      let sub = ins.opcode - 0xFB00
      let rule = match gc_cost_rule_v2(sub) {
        Some(value) => value
        None =>
          raise @wasm.LfError::Unsupported(
            "GC instruction without a gc-cost-v2 rule: " + ins.name,
            ins.offset,
          )
      }
      gc.set(j, gc5_gc_expect(instrs, j, rule))
    }
    j = j + 1
  }
  (core, gc)
}

///|
/// 取一条 GC 指令的 `gc-cost-v2` 规则；未登记即 fail-closed。
fn gc5_rule_for_site(ins : @wasm.Instr) -> GcCostRule raise @wasm.LfError {
  match gc_cost_rule_v2(ins.opcode - 0xFB00) {
    Some(value) => value
    None =>
      raise @wasm.LfError::Unsupported(
        "GC instruction without a gc-cost-v2 rule: " + ins.name,
        ins.offset,
      )
  }
}

///|
/// 追加一条擦除阶段识别到的 GC 站点记录。
fn gc5_push_site(
  sites : Array[GcInstrument2Site],
  body_index : Int32,
  ins : @wasm.Instr,
  sub : Int32,
  checkpoint : String,
  units : Int64?,
  cost : Int64?,
  runtime_operand : String?,
  rule : GcCostRule,
) -> Unit {
  sites.push({
    body_index,
    offset: ins.offset,
    subopcode: sub,
    name: ins.name,
    checkpoint,
    units,
    cost,
    runtime_operand,
    zero_length: rule.zero_length,
    overflow: rule.overflow,
    trap_order: rule.trap_order,
  })
}

///|
/// 擦除一个函数体中的全部 v2 片段。
fn gc5_strip_body(
  body : @wasm.FuncBody,
  body_index : Int32,
  idx : Gc5Indices,
  sites : Array[GcInstrument2Site],
  cm : @cost.CostModel,
  imported_funcs : Int32,
) -> (Array[@wasm.Instr], Int32) raise @wasm.LfError {
  let out : Array[@wasm.Instr] = []
  let records : Array[Gc5ErasedCharge] = []
  let instrs = body.instrs
  let mut i = 0
  let mut pending = false
  let mut core_count = 0
  while i < instrs.length() {
    if pending &&
      (
        gc3_match_fragment(instrs, i, idx.fuel_global, idx.exhaust_func)
        is Some(_) ||
        gc5_match_runtime(instrs, i, idx) is Some(_)
      ) {
      raise @wasm.LfError::Malformed(
        "charge fragment is stacked after another fragment",
        instrs[i].offset,
      )
    }
    match gc3_match_fragment(instrs, i, idx.fuel_global, idx.exhaust_func) {
      Some(amount) => {
        let next = i + 10
        if next >= instrs.length() {
          raise @wasm.LfError::Malformed(
            "charge fragment is not followed by an instruction",
            instrs[i].offset,
          )
        }
        if gc5_is_gc(instrs[next]) {
          records.push(
            Gc5ErasedCharge::GcStatic(
              out.length(),
              instrs[next].opcode - 0xFB00,
              amount,
              instrs[i].offset,
            ),
          )
        } else {
          records.push(
            Gc5ErasedCharge::Core(out.length(), amount, instrs[i].offset),
          )
        }
        pending = true
        i = next
      }
      None =>
        match gc5_match_runtime(instrs, i, idx) {
          Some((base, per_unit, threshold)) => {
            let next = i + 24
            if next >= instrs.length() || !gc5_is_gc(instrs[next]) {
              raise @wasm.LfError::Malformed(
                "runtime fragment is not followed by a GC instruction",
                instrs[i].offset,
              )
            }
            records.push(
              Gc5ErasedCharge::GcRuntime(
                out.length(),
                instrs[next].opcode - 0xFB00,
                base,
                per_unit,
                threshold,
                instrs[i].offset,
              ),
            )
            pending = true
            i = next
          }
          None => {
            out.push(instrs[i])
            pending = false
            i = i + 1
          }
        }
    }
  }
  if pending {
    raise @wasm.LfError::Malformed(
      "charge fragment is not followed by an instruction", -1,
    )
  }
  // 独立重建整段函数体的期望扣费点：Core 分段（`cost-v1` R1–R6，遇到 GC
  // 站点截断）与每个 GC 站点的静态/运行期形态。片段必须恰好落在这些点上，
  // 金额必须与重建结果一致——这样才不能把片段挪出循环或堆叠而不改变擦除
  // 字节。
  let (core_exp, gc_exp) = gc5_expect_charges(out, cm, imported_funcs)
  let core_seen : Map[Int32, Bool] = Map([])
  let gc_seen : Map[Int32, Bool] = Map([])
  for record in records {
    match record {
      Gc5ErasedCharge::Core(index, amount, offset) => {
        if core_seen.contains(index) {
          raise @wasm.LfError::Malformed(
            "duplicate core charge fragment", offset,
          )
        }
        match core_exp.get(index) {
          Some(expected) =>
            if expected != amount {
              raise @wasm.LfError::Malformed(
                "core charge fragment amount does not match cost-v1 segments", offset,
              )
            }
          None =>
            raise @wasm.LfError::Malformed(
              "core charge fragment is not at a cost-v1 segment start", offset,
            )
        }
        core_seen.set(index, true)
        core_count = core_count + 1
      }
      Gc5ErasedCharge::GcStatic(index, sub, amount, offset) => {
        if gc_seen.contains(index) {
          raise @wasm.LfError::Malformed("duplicate GC charge fragment", offset)
        }
        if index >= out.length() ||
          !gc5_is_gc(out[index]) ||
          out[index].opcode - 0xFB00 != sub {
          raise @wasm.LfError::Malformed(
            "charge fragment is not followed by the matching GC instruction", offset,
          )
        }
        match gc_exp.get(index) {
          Some(Gc5ExpectedCharge::Static(expected)) =>
            if expected != amount {
              raise @wasm.LfError::Malformed(
                "charge fragment amount does not match gc-cost-v2", offset,
              )
            }
          Some(Gc5ExpectedCharge::Runtime(_, _, _)) =>
            raise @wasm.LfError::Malformed(
              "runtime site was instrumented as a static charge", offset,
            )
          None =>
            raise @wasm.LfError::Malformed(
              "GC charge fragment is not at a gc-cost-v2 site", offset,
            )
        }
        let rule = gc5_rule_for_site(out[index])
        gc5_push_site(
          sites,
          body_index,
          out[index],
          sub,
          "precharge",
          gc5_gc_units(out, index, rule),
          Some(amount),
          None,
          rule,
        )
        gc_seen.set(index, true)
      }
      Gc5ErasedCharge::GcRuntime(index, sub, base, per_unit, threshold, offset) => {
        if gc_seen.contains(index) {
          raise @wasm.LfError::Malformed(
            "duplicate GC runtime fragment", offset,
          )
        }
        if index >= out.length() ||
          !gc5_is_gc(out[index]) ||
          out[index].opcode - 0xFB00 != sub {
          raise @wasm.LfError::Malformed(
            "runtime fragment is not followed by the matching GC instruction", offset,
          )
        }
        match gc_exp.get(index) {
          Some(Gc5ExpectedCharge::Runtime(eb, ep, et)) =>
            if eb.to_int64() != base ||
              ep.to_int64() != per_unit ||
              et != threshold {
              raise @wasm.LfError::Malformed(
                "runtime fragment does not match gc-cost-v2", offset,
              )
            }
          Some(Gc5ExpectedCharge::Static(_)) =>
            raise @wasm.LfError::Malformed(
              "static site was instrumented as a runtime charge", offset,
            )
          None =>
            raise @wasm.LfError::Malformed(
              "runtime fragment is not at a gc-cost-v2 site", offset,
            )
        }
        let rule = gc5_rule_for_site(out[index])
        gc5_push_site(
          sites,
          body_index,
          out[index],
          sub,
          "runtime-precharge",
          None,
          None,
          Some(rule.source.operand()),
          rule,
        )
        gc_seen.set(index, true)
      }
    }
  }
  for key in core_exp.keys() {
    if !core_seen.contains(key) {
      raise @wasm.LfError::Malformed("core segment has no charge fragment", -1)
    }
  }
  for key in gc_exp.keys() {
    if !gc_seen.contains(key) {
      raise @wasm.LfError::Malformed(
        "GC instruction has no charge fragment", -1,
      )
    }
  }
  (out, core_count)
}

///|
/// 校验模块末尾的 `gc-metering-layout-v2`。
fn gc5_validate_layout(
  m : @wasm.Module,
  orig_types : Int32,
  orig_funcs : Int32,
  orig_globals : Int32,
  orig_exports : Int32,
  orig_codes : Int32,
) -> Unit raise @wasm.LfError {
  if m.types.length() != orig_types + 4 ||
    m.funcs.length() != orig_funcs + 5 ||
    m.globals.length() != orig_globals + 3 ||
    m.exports.length() != orig_exports + 3 ||
    m.codes.length() != orig_codes + 5 {
    raise @wasm.LfError::Malformed(
      "module does not carry gc-metering-layout-v2 appends", -1,
    )
  }
  let mut k = 0
  while k < 4 {
    if m.types[orig_types + k] != gc3_layout_type_bytes(k) {
      raise @wasm.LfError::Malformed(
        "gc-metering-layout-v2 type entry mismatch", -1,
      )
    }
    k = k + 1
  }
  let prefix : Array[Bytes] = []
  let mut ti = 0
  while ti < orig_types {
    prefix.push(m.types[ti])
    ti = ti + 1
  }
  let t_base = @wasm.type_index_count(prefix)
  if m.funcs[orig_funcs] != t_base ||
    m.funcs[orig_funcs + 1] != t_base ||
    m.funcs[orig_funcs + 2] != t_base + 1 ||
    m.funcs[orig_funcs + 3] != t_base + 2 ||
    m.funcs[orig_funcs + 4] != t_base + 3 {
    raise @wasm.LfError::Malformed(
      "gc-metering-layout-v2 function type index mismatch", -1,
    )
  }
  if m.globals[orig_globals] != gc3_global_i64(GC_INSTRUMENT_START_FUEL) ||
    m.globals[orig_globals + 1] != gc3_global_i32(0) ||
    m.globals[orig_globals + 2] != gc3_global_i32(0) {
    raise @wasm.LfError::Malformed(
      "gc-metering-layout-v2 global entry mismatch", -1,
    )
  }
  let idx = gc5_indices(
    m.imported_func_count(),
    orig_funcs,
    m.imported_global_count(),
    orig_globals,
  )
  let e0 = m.exports[orig_exports]
  let e1 = m.exports[orig_exports + 1]
  let e2 = m.exports[orig_exports + 2]
  if e0.name != "__lf_fuel_get" ||
    e0.kind != b'\x00' ||
    e0.index != idx.fuel_get ||
    e1.name != "__lf_fuel_set" ||
    e1.kind != b'\x00' ||
    e1.index != idx.fuel_set ||
    e2.name != "__lf_status" ||
    e2.kind != b'\x00' ||
    e2.index != idx.status_fget {
    raise @wasm.LfError::Malformed(
      "gc-metering-layout-v2 export entry mismatch", -1,
    )
  }
  gc3_compare_body(m.codes[orig_codes], gc3_exhaust_body(gc5_as_v1(idx)))
  gc3_compare_body(m.codes[orig_codes + 1], gc5_overflow_body(idx))
  gc3_compare_body(m.codes[orig_codes + 2], gc3_fuel_get_body(gc5_as_v1(idx)))
  gc3_compare_body(m.codes[orig_codes + 3], gc3_fuel_set_body(gc5_as_v1(idx)))
  gc3_compare_body(m.codes[orig_codes + 4], gc3_status_body(gc5_as_v1(idx)))
}

///|
fn gc5_erase_module(
  metered : @wasm.Module,
) -> (@wasm.Module, Array[GcInstrument2Site], Int32, Int32) raise @wasm.LfError {
  if metered.types.length() < 4 ||
    metered.funcs.length() < 5 ||
    metered.globals.length() < 3 ||
    metered.exports.length() < 3 ||
    metered.codes.length() < 5 {
    raise @wasm.LfError::Malformed(
      "module does not carry gc-metering-layout-v2 appends", -1,
    )
  }
  let orig_types = metered.types.length() - 4
  let orig_funcs = metered.funcs.length() - 5
  let orig_globals = metered.globals.length() - 3
  let orig_exports = metered.exports.length() - 3
  let orig_codes = metered.codes.length() - 5
  gc5_validate_layout(
    metered, orig_types, orig_funcs, orig_globals, orig_exports, orig_codes,
  )
  let idx = gc5_indices(
    metered.imported_func_count(),
    orig_funcs,
    metered.imported_global_count(),
    orig_globals,
  )
  let sites : Array[GcInstrument2Site] = []
  let erased_codes : Array[@wasm.FuncBody] = []
  let cm = @cost.default_cost_model()
  let imported_funcs = metered.imported_func_count()
  let mut core_count = 0
  let mut fi = 0
  while fi < orig_codes {
    let body = metered.codes[fi]
    let (instrs, body_core) = gc5_strip_body(
      body, fi, idx, sites, cm, imported_funcs,
    )
    core_count = core_count + body_core
    erased_codes.push({ locals: body.locals, instrs, })
    fi = fi + 1
  }
  let types = []
  let mut i = 0
  while i < orig_types {
    types.push(metered.types[i])
    i = i + 1
  }
  let funcs = []
  let mut i = 0
  while i < orig_funcs {
    funcs.push(metered.funcs[i])
    i = i + 1
  }
  let globals = []
  let mut i = 0
  while i < orig_globals {
    globals.push(metered.globals[i])
    i = i + 1
  }
  let exports = []
  let mut i = 0
  while i < orig_exports {
    exports.push(metered.exports[i])
    i = i + 1
  }
  let erased : @wasm.Module = {
    types,
    imports: metered.imports,
    funcs,
    globals,
    exports,
    start: metered.start,
    codes: erased_codes,
    passthrough: metered.passthrough,
    customs: metered.customs,
  }
  (erased, sites, orig_codes, core_count)
}

///|
pub fn gc_erase_v2(metered : Bytes) -> Bytes raise @wasm.LfError {
  let m = @wasm.decode_module_gc_v2(metered)
  let (erased, _sites, _count, _core) = gc5_erase_module(m)
  @wasm.encode_module(erased)
}

///|
fn gc5_site_equal(a : GcInstrument2Site, b : GcInstrument2Site) -> Bool {
  a.body_index == b.body_index &&
  a.subopcode == b.subopcode &&
  a.name == b.name &&
  a.checkpoint == b.checkpoint &&
  a.units == b.units &&
  a.cost == b.cost &&
  a.runtime_operand == b.runtime_operand &&
  a.zero_length == b.zero_length &&
  a.overflow == b.overflow &&
  a.trap_order == b.trap_order
}

///|
fn gc5_sites_equal(
  a : Array[GcInstrument2Site],
  b : Array[GcInstrument2Site],
) -> Bool {
  if a.length() != b.length() {
    return false
  }
  let mut i = 0
  while i < a.length() {
    if !gc5_site_equal(a[i], b[i]) {
      return false
    }
    i = i + 1
  }
  true
}

///|
fn gc5_check_prefix(
  orig : @wasm.Module,
  met : @wasm.Module,
  mismatches : Array[String],
) -> Unit {
  if met.types.length() != orig.types.length() + 4 {
    mismatches.push("append layout: type count is not original + 4")
    return
  }
  if met.funcs.length() != orig.funcs.length() + 5 {
    mismatches.push("append layout: function count is not original + 5")
    return
  }
  if met.globals.length() != orig.globals.length() + 3 {
    mismatches.push("append layout: global count is not original + 3")
    return
  }
  if met.exports.length() != orig.exports.length() + 3 {
    mismatches.push("append layout: export count is not original + 3")
    return
  }
  if met.codes.length() != orig.codes.length() + 5 {
    mismatches.push("append layout: code count is not original + 5")
    return
  }
  let mut i = 0
  while i < orig.types.length() {
    if met.types[i] != orig.types[i] {
      mismatches.push("type entry changed at index " + i.to_string())
      break
    }
    i = i + 1
  }
  let mut i = 0
  while i < orig.funcs.length() {
    if met.funcs[i] != orig.funcs[i] {
      mismatches.push("function entry changed at index " + i.to_string())
      break
    }
    i = i + 1
  }
  let mut i = 0
  while i < orig.globals.length() {
    if met.globals[i] != orig.globals[i] {
      mismatches.push("global entry changed at index " + i.to_string())
      break
    }
    i = i + 1
  }
  let mut i = 0
  while i < orig.exports.length() {
    if !gc3_export_equal(met.exports[i], orig.exports[i]) {
      mismatches.push("export entry changed at index " + i.to_string())
      break
    }
    i = i + 1
  }
  if orig.imports.length() != met.imports.length() {
    mismatches.push("import count changed")
  } else {
    let mut i = 0
    while i < orig.imports.length() {
      if !gc3_import_equal(met.imports[i], orig.imports[i]) {
        mismatches.push("import entry changed at index " + i.to_string())
        break
      }
      i = i + 1
    }
  }
  if orig.start != met.start {
    mismatches.push("start entry changed")
  }
  if !gc3_passthrough_equal(orig.passthrough, met.passthrough) {
    mismatches.push("table/memory/element/data passthrough changed")
  }
  if orig.customs.length() != met.customs.length() {
    mismatches.push("custom section count changed")
  } else {
    let mut i = 0
    while i < orig.customs.length() {
      if !gc3_custom_equal(met.customs[i], orig.customs[i]) {
        mismatches.push("custom section changed at index " + i.to_string())
        break
      }
      i = i + 1
    }
  }
}

///|
/// 从第二实现的成本站点重建期望站点；不可插桩的站点直接拒绝。
fn gc5_expected_sites(
  bytes : Bytes,
) -> Array[GcInstrument2Site] raise @wasm.LfError {
  let costs = gc_cost_sites_second_v2(bytes)
  let sites : Array[GcInstrument2Site] = []
  for item in costs.sites {
    sites.push(gc5_site_from_cost(item))
  }
  sites
}

///|
/// 独立复核 v2 插桩制品：第二实现重建站点，擦除结果必须逐字节等于原模块。
pub fn gc_instrument_check_v2(
  original : Bytes,
  metered : Bytes,
) -> GcInstrument2CheckReport raise @wasm.LfError {
  let orig = @wasm.decode_module_gc_v2(original)
  let met = @wasm.decode_module_gc_v2(metered)
  let mismatches : Array[String] = []
  let expected = gc5_expected_sites(original)
  if expected.length() == 0 {
    mismatches.push("original module has no gc-restricted-2 cost sites")
  }
  let core_cm = @cost.default_cost_model()
  let expected_core = gc5_core_charge_count_independent(
    orig,
    core_cm,
    orig.imported_func_count(),
  )
  let mut erased_bytes = b""
  let mut found : Array[GcInstrument2Site] = []
  let mut erased_body_count = 0
  let mut checked_core = 0
  let mut erase_ok = false
  try {
    let (erased, sites, count, core) = gc5_erase_module(met)
    erased_bytes = @wasm.encode_module(erased)
    found = sites
    erased_body_count = count
    checked_core = core
    erase_ok = true
  } catch {
    error => mismatches.push("erasure failed: " + error.describe())
  } noraise {
    _ => ()
  }
  let erased_equal = erase_ok && erased_bytes == original
  if erase_ok {
    if !erased_equal {
      mismatches.push("erased module is not byte-equal to the original")
    }
    if erased_body_count != orig.codes.length() {
      mismatches.push("erased function count does not match the original")
    }
    if checked_core != expected_core {
      mismatches.push(
        "core charge fragments " +
        checked_core.to_string() +
        " do not match the " +
        expected_core.to_string() +
        " rebuilt from the original",
      )
    }
    if !gc5_sites_equal(found, expected) {
      mismatches.push(
        "charge fragment sites do not match the sites rebuilt from the original",
      )
    }
    if erased_equal {
      found = expected
    }
  }
  gc5_check_prefix(orig, met, mismatches)
  // V5：独立于 `@plan.Planner` 的扁平线扫复核。任何 VF-801..VF-804 都必须
  // 让检查失败，防止插桩器与检查器共享同一规划器而共模失明。
  let v5 = check_gc_instrument_v2_independent(original, metered)
  if !v5.ok {
    for v in v5.violations {
      mismatches.push("V5 " + v.code + ": " + v.detail)
    }
  }
  let model = gc_cost_model_report_v2()
  let erased_sha = if erase_ok { @cert.sha256_hex(erased_bytes) } else { "" }
  let status = if mismatches.length() == 0 && erased_equal {
    GC_INSTRUMENT2_CHECK_STATUS
  } else {
    GC_INSTRUMENT2_MISMATCH_STATUS
  }
  let draft : GcInstrument2CheckReport = {
    schema_version: GC_INSTRUMENT2_CHECK_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: GC_COST_V2_MODEL_ID,
    cost_model_sha256: model.model_sha256,
    layout_id: GC_METERING_LAYOUT_V2_ID,
    layout_sha256: gc_metering_layout_v2_sha256(),
    status,
    original_sha256: @cert.sha256_hex(original),
    instrumented_sha256: @cert.sha256_hex(metered),
    erased_sha256: erased_sha,
    erased_bytes_equal: erased_equal,
    report_bound: false,
    expected_sites: expected.length(),
    checked_sites: found.length(),
    expected_core_sites: expected_core,
    checked_core_sites: checked_core,
    mismatches,
    check_sha256: "",
  }
  { ..draft, check_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())), }
}

///|
/// `gc-restricted-2` 运行差分的报告身份。
pub const GC_RUN_V2_SCHEMA_VERSION : String = "gc-run-report-v3"

///|
/// 构造 v2 运行差分报告；成本与布局身份来自 v2 插桩。
pub fn gc_run_report_build_v2(
  shape : GcRunShape,
  arguments : Array[String],
  budget : Int64,
  budget_explicit : Bool,
  original_sha256 : String,
  metered_sha256 : String,
  erased_sha256 : String,
  erased_bytes_equal : Bool,
  instrument_check : String,
  engines : Array[GcRunEngineReport],
  incomparable : Array[GcRunIncomparable],
) -> GcRunReport {
  let cost_model = gc_cost_model_report_v2()
  let draft : GcRunReport = {
    schema_version: GC_RUN_V2_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: cost_model.cost_model,
    cost_model_sha256: cost_model.model_sha256,
    layout_id: GC_METERING_LAYOUT_V2_ID,
    layout_sha256: gc_metering_layout_v2_sha256(),
    status: gc_run_overall_status(engines),
    export_name: shape.export_name,
    arguments,
    budget,
    budget_explicit,
    start_fuel: GC_INSTRUMENT_START_FUEL,
    shape: shape.shape,
    shape_reason: shape.shape_reason,
    body_count: shape.body_count,
    site_count: shape.site_count,
    static_cost_total: shape.static_cost_total,
    expected_charge: shape.expected_charge,
    bound_kind: shape.bound_kind,
    bound: shape.bound,
    reachable_body_count: shape.reachable_body_count,
    reachable_site_count: shape.reachable_site_count,
    call_edge_count: shape.call_edge_count,
    max_body_executions: shape.max_body_executions,
    original_sha256,
    metered_sha256,
    erased_sha256,
    erased_bytes_equal,
    instrument_check,
    engines,
    incomparable,
    run_sha256: "",
  }
  { ..draft, run_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())), }
}

///|
fn gc5_json_opt(value : Int64?) -> String {
  match value {
    Some(v) => v.to_string()
    None => "null"
  }
}

///|
fn gc5_json_str_opt(value : String?) -> String {
  match value {
    Some(v) => json_q(v)
    None => "null"
  }
}

///|
pub fn GcInstrument2Site::canonical(self : GcInstrument2Site) -> String {
  "site|" +
  self.body_index.to_string() +
  "|" +
  self.offset.to_string() +
  "|" +
  self.subopcode.to_string() +
  "|" +
  self.name +
  "|" +
  self.checkpoint +
  "|" +
  gc5_json_opt(self.units) +
  "|" +
  gc5_json_opt(self.cost) +
  "|" +
  gc5_json_str_opt(self.runtime_operand) +
  "|" +
  self.zero_length +
  "|" +
  self.overflow +
  "|" +
  self.trap_order
}

///|
pub fn GcInstrument2Report::canonical(self : GcInstrument2Report) -> String {
  let b = StringBuilder()
  b.write_string("gc-instrument-v2\n")
  b.write_string("profile|" + self.profile_version + "\n")
  b.write_string(
    "cost_model|" + self.cost_model + "|" + self.cost_model_sha256 + "\n",
  )
  b.write_string("layout|" + self.layout_id + "|" + self.layout_sha256 + "\n")
  b.write_string("status|" + self.status + "\n")
  b.write_string("original|" + self.original_sha256 + "\n")
  b.write_string("instrumented|" + self.instrumented_sha256 + "\n")
  b.write_string("erased|" + self.erased_sha256 + "\n")
  b.write_string("start_fuel|" + self.start_fuel.to_string() + "\n")
  b.write_string("bodies|" + self.body_count.to_string() + "\n")
  b.write_string("instructions|" + self.instruction_count.to_string() + "\n")
  b.write_string("sites|" + self.site_count.to_string() + "\n")
  b.write_string("precharge|" + self.precharge_sites.to_string() + "\n")
  b.write_string("runtime|" + self.runtime_sites.to_string() + "\n")
  b.write_string("charge_points|" + self.charge_points.to_string() + "\n")
  b.write_string(
    "static_cost_total|" + gc5_json_opt(self.static_cost_total) + "\n",
  )
  b.write_string(
    "core_charge_sites|" + self.core_charge_sites.to_string() + "\n",
  )
  b.write_string(
    "core_static_cost_total|" + self.core_static_cost_total.to_string() + "\n",
  )
  b.write_string("runtime_operand|" + self.runtime_operand + "\n")
  let ready = if self.receipt_ready { "true" } else { "false" }
  b.write_string("receipt_ready|" + ready + "\n")
  for site in self.sites {
    b.write_string(site.canonical() + "\n")
  }
  b.to_string()
}

///|
pub fn GcInstrument2Report::to_json(self : GcInstrument2Report) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"cost_model\": " + json_q(self.cost_model) + ",\n")
  b.write_string(
    "  \"cost_model_sha256\": " + json_q(self.cost_model_sha256) + ",\n",
  )
  b.write_string("  \"layout_id\": " + json_q(self.layout_id) + ",\n")
  b.write_string("  \"layout_sha256\": " + json_q(self.layout_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string(
    "  \"original_sha256\": " + json_q(self.original_sha256) + ",\n",
  )
  b.write_string(
    "  \"instrumented_sha256\": " + json_q(self.instrumented_sha256) + ",\n",
  )
  b.write_string("  \"erased_sha256\": " + json_q(self.erased_sha256) + ",\n")
  b.write_string("  \"start_fuel\": " + self.start_fuel.to_string() + ",\n")
  b.write_string("  \"body_count\": " + self.body_count.to_string() + ",\n")
  b.write_string(
    "  \"instruction_count\": " + self.instruction_count.to_string() + ",\n",
  )
  b.write_string("  \"site_count\": " + self.site_count.to_string() + ",\n")
  b.write_string(
    "  \"precharge_sites\": " + self.precharge_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"runtime_sites\": " + self.runtime_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"charge_points\": " + self.charge_points.to_string() + ",\n",
  )
  b.write_string(
    "  \"static_cost_total\": " + gc5_json_opt(self.static_cost_total) + ",\n",
  )
  b.write_string(
    "  \"core_charge_sites\": " + self.core_charge_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"core_static_cost_total\": " +
    self.core_static_cost_total.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"runtime_operand\": " + json_q(self.runtime_operand) + ",\n",
  )
  let ready = if self.receipt_ready { "true" } else { "false" }
  b.write_string("  \"receipt_ready\": " + ready + ",\n")
  b.write_string("  \"sites\": [")
  let mut i = 0
  for site in self.sites {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    {")
    b.write_string(" \"body_index\": " + site.body_index.to_string())
    b.write_string(", \"offset\": " + site.offset.to_string())
    b.write_string(", \"subopcode\": " + site.subopcode.to_string())
    b.write_string(", \"name\": " + json_q(site.name))
    b.write_string(", \"checkpoint\": " + json_q(site.checkpoint))
    b.write_string(", \"units\": " + gc5_json_opt(site.units))
    b.write_string(", \"cost\": " + gc5_json_opt(site.cost))
    b.write_string(
      ", \"runtime_operand\": " + gc5_json_str_opt(site.runtime_operand),
    )
    b.write_string(", \"zero_length\": " + json_q(site.zero_length))
    b.write_string(", \"overflow\": " + json_q(site.overflow))
    b.write_string(", \"trap_order\": " + json_q(site.trap_order))
    b.write_string(" }")
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"report_sha256\": " + json_q(self.report_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}

///|
pub fn GcInstrument2CheckReport::canonical(
  self : GcInstrument2CheckReport,
) -> String {
  let b = StringBuilder()
  b.write_string("gc-instrument-check-v2\n")
  b.write_string("profile|" + self.profile_version + "\n")
  b.write_string(
    "cost_model|" + self.cost_model + "|" + self.cost_model_sha256 + "\n",
  )
  b.write_string("layout|" + self.layout_id + "|" + self.layout_sha256 + "\n")
  b.write_string("status|" + self.status + "\n")
  b.write_string("original|" + self.original_sha256 + "\n")
  b.write_string("instrumented|" + self.instrumented_sha256 + "\n")
  b.write_string("erased|" + self.erased_sha256 + "\n")
  let equal = if self.erased_bytes_equal { "true" } else { "false" }
  b.write_string("erased_bytes_equal|" + equal + "\n")
  let bound = if self.report_bound { "true" } else { "false" }
  b.write_string("report_bound|" + bound + "\n")
  b.write_string("expected_sites|" + self.expected_sites.to_string() + "\n")
  b.write_string("checked_sites|" + self.checked_sites.to_string() + "\n")
  b.write_string(
    "expected_core_sites|" + self.expected_core_sites.to_string() + "\n",
  )
  b.write_string(
    "checked_core_sites|" + self.checked_core_sites.to_string() + "\n",
  )
  for m in self.mismatches {
    b.write_string("mismatch|" + m + "\n")
  }
  b.to_string()
}

///|
pub fn GcInstrument2CheckReport::to_json(
  self : GcInstrument2CheckReport,
) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"cost_model\": " + json_q(self.cost_model) + ",\n")
  b.write_string(
    "  \"cost_model_sha256\": " + json_q(self.cost_model_sha256) + ",\n",
  )
  b.write_string("  \"layout_id\": " + json_q(self.layout_id) + ",\n")
  b.write_string("  \"layout_sha256\": " + json_q(self.layout_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string(
    "  \"original_sha256\": " + json_q(self.original_sha256) + ",\n",
  )
  b.write_string(
    "  \"instrumented_sha256\": " + json_q(self.instrumented_sha256) + ",\n",
  )
  b.write_string("  \"erased_sha256\": " + json_q(self.erased_sha256) + ",\n")
  let equal = if self.erased_bytes_equal { "true" } else { "false" }
  b.write_string("  \"erased_bytes_equal\": " + equal + ",\n")
  let bound = if self.report_bound { "true" } else { "false" }
  b.write_string("  \"report_bound\": " + bound + ",\n")
  b.write_string(
    "  \"expected_sites\": " + self.expected_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"checked_sites\": " + self.checked_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"expected_core_sites\": " + self.expected_core_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"checked_core_sites\": " + self.checked_core_sites.to_string() + ",\n",
  )
  b.write_string("  \"mismatches\": [")
  let mut i = 0
  for m in self.mismatches {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    " + json_q(m))
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"check_sha256\": " + json_q(self.check_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}
