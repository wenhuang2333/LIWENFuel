///|
/// 运行差分报告的公开类型、引擎评估与规范编码。
///
/// 这些定义被活跃的 `gc-restricted-2` 路径（`gcinst2` / `gcreceipt`）
/// 与 CLI 复用；`gc-restricted-1` 的形状分析与具体运行观测留在
/// `src/gcprofile_legacy`。
pub const GC_RUN_SCHEMA_VERSION : String = "gc-run-report-v2"

///|
/// 运行差分报告通过状态。
pub const GC_RUN_STATUS_PASSED : String = "passed"

///|
/// 差分观察到不一致。
pub const GC_RUN_STATUS_FAILED : String = "failed"

///|
/// 差分与文档一致：预算低于静态扣费时的耗尽或控制流下的耗尽。
pub const GC_RUN_STATUS_EXPECTED : String = "expected-difference"

///|
/// 请求的引擎没有产生观测。
pub const GC_RUN_STATUS_NOT_EXECUTED : String = "not-executed"

///|
/// 直线型模块形状（无分支、无循环、无调用）。
pub const GC_RUN_SHAPE_FLAT : String = "flat"

///|
/// 无环直接调用图形状。
pub const GC_RUN_SHAPE_CALL_GRAPH : String = "call-graph"

///|
/// 无环分支图形状。
pub const GC_RUN_SHAPE_BRANCH_GRAPH : String = "branch-graph"

///|
/// 含一般控制流、无法归入上述形状的模块。
pub const GC_RUN_SHAPE_CONTROL_FLOW : String = "control-flow"

///|
/// 静态总成本上界类别。
pub const GC_RUN_BOUND_STATIC : String = "static-cost-total"

///|
/// 精确可达调用成本类别。
pub const GC_RUN_BOUND_CALL_GRAPH : String = "reachable-call-cost"

///|
/// 可达调用成本上界类别（含可枚举间接目标等）。
pub const GC_RUN_BOUND_CALL_GRAPH_UPPER : String = "reachable-call-upper-bound"

///|
/// 分支上界类别。
pub const GC_RUN_BOUND_BRANCH_GRAPH : String = "branch-upper-bound"

///|
/// `gc-bound` 的直线型静态上界：模块全部静态成本，覆盖一次无控制流调用。
pub const GC_RUN_BOUND_STRAIGHT_LINE_UPPER : String = "straight-line-static-upper"

///|
/// 无循环、无调用但含分支的导出：模块静态成本之和是完成扣费的上界。
pub const GC_RUN_BOUND_ACYCLIC_UPPER : String = "acyclic-static-upper"

///|
/// 无可用上界类别。
pub const GC_RUN_BOUND_NONE : String = "none"

///|
/// 直线型判定原因。
pub const GC_RUN_REASON_STRAIGHT_LINE : String = "straight-line"

///|
/// 无环调用图判定原因。
pub const GC_RUN_REASON_ACYCLIC_CALLS : String = "acyclic-calls"

///|
/// 无环分支判定原因。
pub const GC_RUN_REASON_ACYCLIC_BRANCHES : String = "acyclic-branches"

///|
/// 有界递减计数器循环：`i32.const C; local.set L; loop … end`，循环体末尾
/// 为 `local.get L; i32.const 1; i32.sub; local.tee L; br_if 0`，C ≥ 1。
pub const GC_RUN_REASON_BOUNDED_LOOP : String = "bounded-loop"

///|
/// 因出现不支持的控制操作码而拒绝上界。
pub const GC_RUN_REASON_CONTROL_OPCODE : String = "control-opcode"

///|
/// 因存在不可界循环回边而拒绝上界。
pub const GC_RUN_REASON_LOOP_CYCLE : String = "loop-cycle"

///|
/// 因存在不可枚举间接调用而拒绝上界。
pub const GC_RUN_REASON_INDIRECT_CALL : String = "indirect-call"

///|
/// 因直接调用图存在环而拒绝上界。
pub const GC_RUN_REASON_CALL_CYCLE : String = "call-cycle"

///|
/// 因可达路径包含导入函数调用而拒绝上界。
pub const GC_RUN_REASON_IMPORT_CALL : String = "import-call"

///|
/// 因导出项直接指向导入函数而拒绝上界。
pub const GC_RUN_REASON_IMPORTED_EXPORT : String = "imported-export"

///|
/// 执行结果分类：正常完成。
pub const GC_RUN_CLASS_COMPLETED : String = "completed"

///|
/// 执行结果分类：燃料耗尽。
pub const GC_RUN_CLASS_FUEL_EXHAUSTED : String = "fuel_exhausted"

///|
/// 执行结果分类：客体触发 Trap。
pub const GC_RUN_CLASS_GUEST_TRAP : String = "guest_trap"

///|
/// 执行结果分类：未分类 Trap。
pub const GC_RUN_CLASS_UNCLASSIFIED : String = "unclassified_trap"

///|
/// V8 运行时标识。
pub const GC_RUN_ENGINE_V8 : String = "v8"

///|
/// wasm5 运行时标识。
pub const GC_RUN_ENGINE_WASM5 : String = "wasm5"

///|
/// 原模块的形状与静态成本。
pub(all) struct GcRunShape {
  export_name : String
  /// 导出的函数索引（含导入函数的索引空间）
  func_index : Int32
  /// 定义函数体序号；导出的是导入函数时为 -1
  body_index : Int32
  /// `flat` / `call-graph` / `branch-graph` / `control-flow`
  shape : String
  /// 形状的判定原因
  shape_reason : String
  body_count : Int32
  site_count : Int32
  /// 模块全部站点的静态成本之和
  static_cost_total : Int64
  /// 完成路径的精确扣费；分支图与含可枚举间接目标的调用图为上界；
  /// 不可声明时为被调函数体内的静态合计
  expected_charge : Int64
  /// `static-cost-total` / `reachable-call-cost` /
  /// `reachable-call-upper-bound` / `branch-upper-bound` / `none`
  bound_kind : String
  /// 直线型时为 `static_cost_total`；调用图为加权可达成本（含可枚举间接
  /// 目标时按全部目标集计为上界）；分支图为分支上界；否则为 0
  bound : Int64
  /// 可达函数体数量
  reachable_body_count : Int32
  /// 可达函数体内的站点数量
  reachable_site_count : Int32
  /// 可达调用图的直接调用边数量
  call_edge_count : Int32
  /// 单个函数体的最大执行次数
  max_body_executions : Int64
  /// 函数体中出现的控制流操作码，升序去重
  control_flow_opcodes : Array[Int32]
}

///|
/// 一次模块执行观测（单侧）。
pub(all) struct GcRunSide {
  /// 引擎是否产生了观测
  executed : Bool
  /// `completed` / `fuel_exhausted` / `guest_trap` / `unclassified_trap` / `not-executed`
  class_name : String
  trapped : Bool
  /// 十进制文本；不可得为 `null`
  result : String
  /// 打印流文本；不可得为 `null`
  printed : String
  /// 十进制文本；不可得为 `null`
  status : String
  /// 调用前余额；不可得为 `null`
  fuel_before : String
  /// 调用后余额；不可得为 `null`
  fuel_after : String
  /// 引擎错误或 trap 文本；无则空串
  error : String
}

///|
/// 一个引擎上的差分可比性。
pub(all) struct GcRunComparability {
  /// 语义（返回结果与是否 trap）可比
  semantics : Bool
  /// 燃料账本可比（同实例适配器）
  ledger : Bool
  /// Trap 分类可比（同实例适配器）
  trap_class : Bool
}

///|
/// 一个引擎上的差分报告。
pub(all) struct GcRunEngineReport {
  engine : String
  engine_version : String
  original : GcRunSide
  metered : GcRunSide
  comparable_semantics : Bool
  comparable_ledger : Bool
  comparable_trap_class : Bool
  /// Trap 前是否已有扣费；无账本或未 trap 时为 `None`
  precharge_on_trap : Bool?
  /// `passed` / `failed` / `expected-difference` / `not-executed`
  assessment : String
  mismatches : Array[String]
  expected_differences : Array[String]
}

///|
/// 一项不可比较的观测。
pub(all) struct GcRunIncomparable {
  /// `v8` / `wasm5` / `static`
  engine : String
  field : String
  reason : String
}

///|
/// 一次 `gc-run` 报告。
pub(all) struct GcRunReport {
  schema_version : String
  profile_version : String
  cost_model : String
  cost_model_sha256 : String
  layout_id : String
  layout_sha256 : String
  status : String
  export_name : String
  arguments : Array[String]
  budget : Int64
  budget_explicit : Bool
  start_fuel : Int64
  shape : String
  shape_reason : String
  body_count : Int32
  site_count : Int32
  static_cost_total : Int64
  expected_charge : Int64
  bound_kind : String
  bound : Int64
  reachable_body_count : Int32
  reachable_site_count : Int32
  call_edge_count : Int32
  max_body_executions : Int64
  original_sha256 : String
  metered_sha256 : String
  erased_sha256 : String
  erased_bytes_equal : Bool
  instrument_check : String
  engines : Array[GcRunEngineReport]
  incomparable : Array[GcRunIncomparable]
  run_sha256 : String
}

///|
/// 解析十进制 i64（允许前导负号）。
fn gc_run_parse_i64(text : String) -> Int64? {
  if text.length() == 0 || text == "null" {
    return None
  }
  let mut i = 0
  let mut neg = false
  if text[0].to_int() == 0x2D {
    neg = true
    i = 1
  }
  if i >= text.length() {
    return None
  }
  let mut value : Int64 = 0L
  while i < text.length() {
    let c = text[i].to_int()
    if c < 0x30 || c > 0x39 {
      return None
    }
    let digit = (c - 0x30).to_int64()
    if value > (9223372036854775807L - digit) / 10L {
      return None
    }
    value = value * 10L + digit
    i = i + 1
  }
  if neg {
    Some(-value)
  } else {
    Some(value)
  }
}

///|
/// 一次观测的扣费文本；余额不可得时为 `null`。
pub fn GcRunSide::charged_text(self : GcRunSide) -> String {
  match
    (gc_run_parse_i64(self.fuel_before), gc_run_parse_i64(self.fuel_after)) {
    (Some(before), Some(after)) => (before - after).to_string()
    _ => "null"
  }
}

///|
/// 成功完成的观测（无账本）。
pub fn gc_run_side_completed(result : String) -> GcRunSide {
  {
    executed: true,
    class_name: GC_RUN_CLASS_COMPLETED,
    trapped: false,
    result,
    printed: "null",
    status: "null",
    fuel_before: "null",
    fuel_after: "null",
    error: "",
  }
}

///|
/// 带账本的成功完成观测。
pub fn gc_run_side_completed_with_ledger(
  result : String,
  fuel_before : String,
  fuel_after : String,
) -> GcRunSide {
  {
    executed: true,
    class_name: GC_RUN_CLASS_COMPLETED,
    trapped: false,
    result,
    printed: "null",
    status: "0",
    fuel_before,
    fuel_after,
    error: "",
  }
}

///|
/// Trap 观测。
pub fn gc_run_side_trap(
  class_name : String,
  status : String,
  fuel_before : String,
  fuel_after : String,
) -> GcRunSide {
  {
    executed: true,
    class_name,
    trapped: true,
    result: "null",
    printed: "null",
    status,
    fuel_before,
    fuel_after,
    error: "",
  }
}

///|
/// 由引擎输出构造观测。
pub fn gc_run_side_observed(
  class_name : String,
  trapped : Bool,
  result : String,
  printed : String,
  status : String,
  fuel_before : String,
  fuel_after : String,
  error : String,
) -> GcRunSide {
  {
    executed: true,
    class_name,
    trapped,
    result,
    printed,
    status,
    fuel_before,
    fuel_after,
    error,
  }
}

///|
/// 引擎没有执行的观测。
pub fn gc_run_side_not_executed(error : String) -> GcRunSide {
  {
    executed: false,
    class_name: GC_RUN_STATUS_NOT_EXECUTED,
    trapped: false,
    result: "null",
    printed: "null",
    status: "null",
    fuel_before: "null",
    fuel_after: "null",
    error,
  }
}

///|
/// 观测的简短描述，用于差分不一致文本。
fn gc_run_side_brief(side : GcRunSide) -> String {
  let trapped = if side.trapped { "trapped" } else { "completed" }
  side.class_name +
  "(" +
  trapped +
  ", result=" +
  side.result +
  ", printed=" +
  side.printed +
  ")"
}

///|
fn gc_run_error_suffix(error : String) -> String {
  if error == "" {
    ""
  } else {
    ": " + error
  }
}

///|
/// 形状是否给出完成路径的精确扣费与上界。
fn gc_run_exact_bound(shape : GcRunShape) -> Bool {
  shape.bound_kind == GC_RUN_BOUND_STATIC ||
  shape.bound_kind == GC_RUN_BOUND_CALL_GRAPH
}

///|
/// 形状是否声明了扣费上界（精确或分支上界）。
fn gc_run_upper_bound(shape : GcRunShape) -> Bool {
  gc_run_exact_bound(shape) ||
  shape.bound_kind == GC_RUN_BOUND_CALL_GRAPH_UPPER ||
  shape.bound_kind == GC_RUN_BOUND_BRANCH_GRAPH ||
  shape.bound_kind == GC_RUN_BOUND_STRAIGHT_LINE_UPPER ||
  shape.bound_kind == GC_RUN_BOUND_ACYCLIC_UPPER
}

///|
/// 对一对观测做差分评估。
///
/// 语义不一致一律失败。燃料账本只在同实例适配器上可比；直线型模块的
/// 完成扣费必须等于被调函数体的静态成本，Trap 扣费必须落在静态成本内。
/// 预算低于直线型静态扣费时的 `fuel_exhausted`、以及控制流模块的耗尽，
/// 记为 `expected-difference`；其余耗尽按失败处理。
pub fn gc_run_assess(
  shape : GcRunShape,
  budget : Int64,
  engine : String,
  engine_version : String,
  original : GcRunSide,
  metered : GcRunSide,
  comparability : GcRunComparability,
) -> GcRunEngineReport {
  let mismatches : Array[String] = []
  let expected_differences : Array[String] = []
  let mut assessment = GC_RUN_STATUS_PASSED
  if !original.executed || !metered.executed {
    assessment = GC_RUN_STATUS_NOT_EXECUTED
    if !original.executed {
      mismatches.push(
        "original module was not executed" + gc_run_error_suffix(original.error),
      )
    }
    if !metered.executed {
      mismatches.push(
        "metered module was not executed" + gc_run_error_suffix(metered.error),
      )
    }
  } else {
    let charged = gc_run_parse_i64(metered.charged_text())
    let sem_match = original.trapped == metered.trapped &&
      (
        original.trapped ||
        (
          original.result == metered.result &&
          original.printed == metered.printed
        )
      )
    if metered.class_name == GC_RUN_CLASS_FUEL_EXHAUSTED {
      if gc_run_upper_bound(shape) && budget < shape.expected_charge {
        match charged {
          Some(value) =>
            if value < 1L {
              assessment = GC_RUN_STATUS_FAILED
              mismatches.push(
                "metered run exhausted fuel without charging the exhausting site",
              )
            } else if value > shape.expected_charge {
              assessment = GC_RUN_STATUS_FAILED
              mismatches.push(
                "exhausted run charged " +
                value.to_string() +
                ", above the static charge " +
                shape.expected_charge.to_string(),
              )
            } else {
              assessment = GC_RUN_STATUS_EXPECTED
              expected_differences.push(
                "budget " +
                budget.to_string() +
                " is below the static charge " +
                shape.expected_charge.to_string() +
                "; the metered run exhausted after charging " +
                value.to_string(),
              )
            }
          None => {
            assessment = GC_RUN_STATUS_FAILED
            mismatches.push("metered fuel_exhausted has no comparable ledger")
          }
        }
      } else if shape.shape == GC_RUN_SHAPE_CONTROL_FLOW {
        match charged {
          Some(value) =>
            if value < 1L {
              assessment = GC_RUN_STATUS_FAILED
              mismatches.push(
                "metered run exhausted fuel without charging the exhausting site",
              )
            } else {
              assessment = GC_RUN_STATUS_EXPECTED
              expected_differences.push(
                "control-flow module: fuel exhaustion is not attributable to the budget " +
                "(charged " +
                value.to_string() +
                "); no upper bound is claimed",
              )
            }
          None => {
            assessment = GC_RUN_STATUS_FAILED
            mismatches.push("metered fuel_exhausted has no comparable ledger")
          }
        }
      } else {
        assessment = GC_RUN_STATUS_FAILED
        mismatches.push(
          "metered run exhausted fuel although budget " +
          budget.to_string() +
          " covers the static charge " +
          shape.expected_charge.to_string(),
        )
      }
    } else if !sem_match {
      assessment = GC_RUN_STATUS_FAILED
      mismatches.push(
        "semantics mismatch: original " +
        gc_run_side_brief(original) +
        " vs metered " +
        gc_run_side_brief(metered),
      )
    } else if metered.class_name == GC_RUN_CLASS_UNCLASSIFIED &&
      comparability.trap_class {
      assessment = GC_RUN_STATUS_FAILED
      mismatches.push("metered trap could not be classified")
    } else if comparability.ledger {
      match charged {
        None => {
          assessment = GC_RUN_STATUS_FAILED
          mismatches.push(
            "metered ledger is not comparable although the module exports the metering ABI",
          )
        }
        Some(value) =>
          if value < 0L {
            assessment = GC_RUN_STATUS_FAILED
            mismatches.push("metered charge is negative")
          } else if value > budget {
            assessment = GC_RUN_STATUS_FAILED
            mismatches.push(
              "charged fuel " +
              value.to_string() +
              " exceeds budget " +
              budget.to_string() +
              " on a non-exhausted run",
            )
          } else if gc_run_upper_bound(shape) {
            if metered.class_name == GC_RUN_CLASS_GUEST_TRAP {
              if value > shape.expected_charge {
                assessment = GC_RUN_STATUS_FAILED
                let label = if gc_run_exact_bound(shape) {
                  "the static charge"
                } else if shape.bound_kind == GC_RUN_BOUND_BRANCH_GRAPH {
                  "the branch upper bound"
                } else if shape.bound_kind == GC_RUN_BOUND_STRAIGHT_LINE_UPPER {
                  "the straight-line upper bound"
                } else if shape.bound_kind == GC_RUN_BOUND_ACYCLIC_UPPER {
                  "the acyclic upper bound"
                } else {
                  "the call upper bound"
                }
                mismatches.push(
                  "guest trap charged " +
                  value.to_string() +
                  ", above " +
                  label +
                  " " +
                  shape.expected_charge.to_string(),
                )
              }
            } else if gc_run_exact_bound(shape) {
              if value != shape.expected_charge {
                assessment = GC_RUN_STATUS_FAILED
                mismatches.push(
                  "completed run charged " +
                  value.to_string() +
                  ", static charge is " +
                  shape.expected_charge.to_string(),
                )
              }
            } else if value > shape.expected_charge {
              assessment = GC_RUN_STATUS_FAILED
              let label = if shape.bound_kind == GC_RUN_BOUND_BRANCH_GRAPH {
                "the branch upper bound"
              } else if shape.bound_kind == GC_RUN_BOUND_STRAIGHT_LINE_UPPER {
                "the straight-line upper bound"
              } else if shape.bound_kind == GC_RUN_BOUND_ACYCLIC_UPPER {
                "the acyclic upper bound"
              } else {
                "the call upper bound"
              }
              mismatches.push(
                "completed run charged " +
                value.to_string() +
                ", above " +
                label +
                " " +
                shape.expected_charge.to_string(),
              )
            }
          }
      }
    }
  }
  let precharge = if metered.executed && metered.trapped && comparability.ledger {
    match
      (
        gc_run_parse_i64(metered.fuel_before),
        gc_run_parse_i64(metered.fuel_after),
      ) {
      (Some(before), Some(after)) => Some(before - after > 0L)
      _ => None
    }
  } else {
    None
  }
  {
    engine,
    engine_version,
    original,
    metered,
    comparable_semantics: comparability.semantics,
    comparable_ledger: comparability.ledger,
    comparable_trap_class: comparability.trap_class,
    precharge_on_trap: precharge,
    assessment,
    mismatches,
    expected_differences,
  }
}

///|
/// 由各引擎评估汇总整体状态。
fn gc_run_overall_status(engines : Array[GcRunEngineReport]) -> String {
  let mut failed = false
  let mut not_executed = false
  let mut passed = false
  let mut expected = false
  for engine in engines {
    if engine.assessment == GC_RUN_STATUS_FAILED {
      failed = true
    } else if engine.assessment == GC_RUN_STATUS_NOT_EXECUTED {
      not_executed = true
    } else if engine.assessment == GC_RUN_STATUS_PASSED {
      passed = true
    } else if engine.assessment == GC_RUN_STATUS_EXPECTED {
      expected = true
    }
  }
  if failed {
    GC_RUN_STATUS_FAILED
  } else if not_executed {
    GC_RUN_STATUS_NOT_EXECUTED
  } else if passed {
    GC_RUN_STATUS_PASSED
  } else if expected {
    GC_RUN_STATUS_EXPECTED
  } else {
    GC_RUN_STATUS_NOT_EXECUTED
  }
}

///|
/// 构造报告并计算摘要。
pub fn gc_run_report_build(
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
  let cost_model = gc_cost_model_report_v1()
  let draft : GcRunReport = {
    schema_version: GC_RUN_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V1_VERSION,
    cost_model: GC_COST_V1_MODEL_ID,
    cost_model_sha256: cost_model.model_sha256,
    layout_id: GC_METERING_LAYOUT_V1_ID,
    layout_sha256: gc_metering_layout_v1_sha256(),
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
/// 观测的规范文本片段。
fn gc_run_side_canonical(side : GcRunSide) -> String {
  let trapped = if side.trapped { "true" } else { "false" }
  side.class_name +
  "|" +
  trapped +
  "|" +
  side.result +
  "|" +
  @cert.json_escape(side.printed) +
  "|" +
  side.status +
  "|" +
  side.fuel_before +
  "|" +
  side.fuel_after
}

///|
/// 报告的规范文本。
pub fn GcRunReport::canonical(self : GcRunReport) -> String {
  let b = StringBuilder()
  b.write_string(self.schema_version + "\n")
  b.write_string("profile|" + self.profile_version + "\n")
  b.write_string(
    "cost_model|" + self.cost_model + "|" + self.cost_model_sha256 + "\n",
  )
  b.write_string("layout|" + self.layout_id + "|" + self.layout_sha256 + "\n")
  b.write_string("status|" + self.status + "\n")
  b.write_string("export|" + self.export_name + "\n")
  b.write_string(
    "arguments|" +
    (if self.arguments.length() == 0 { "-" } else { self.arguments.join(",") }) +
    "\n",
  )
  b.write_string("budget|" + self.budget.to_string() + "\n")
  b.write_string(
    "budget_explicit|" +
    (if self.budget_explicit { "true" } else { "false" }) +
    "\n",
  )
  b.write_string("start_fuel|" + self.start_fuel.to_string() + "\n")
  b.write_string("shape|" + self.shape + "|" + self.shape_reason + "\n")
  b.write_string(
    "reachable|" +
    self.reachable_body_count.to_string() +
    "|" +
    self.reachable_site_count.to_string() +
    "|" +
    self.call_edge_count.to_string() +
    "|" +
    self.max_body_executions.to_string() +
    "\n",
  )
  b.write_string("bodies|" + self.body_count.to_string() + "\n")
  b.write_string("sites|" + self.site_count.to_string() + "\n")
  b.write_string(
    "static_cost_total|" + self.static_cost_total.to_string() + "\n",
  )
  b.write_string("expected_charge|" + self.expected_charge.to_string() + "\n")
  b.write_string(
    "bound|" + self.bound_kind + "|" + self.bound.to_string() + "\n",
  )
  b.write_string("original|" + self.original_sha256 + "\n")
  b.write_string("metered|" + self.metered_sha256 + "\n")
  b.write_string("erased|" + self.erased_sha256 + "\n")
  b.write_string(
    "erased_bytes_equal|" +
    (if self.erased_bytes_equal { "true" } else { "false" }) +
    "\n",
  )
  b.write_string("instrument_check|" + self.instrument_check + "\n")
  for engine in self.engines {
    let precharge = match engine.precharge_on_trap {
      Some(value) => if value { "true" } else { "false" }
      None => "null"
    }
    b.write_string(
      "engine|" +
      engine.engine +
      "|" +
      engine.engine_version +
      "|original|" +
      gc_run_side_canonical(engine.original) +
      "|metered|" +
      gc_run_side_canonical(engine.metered) +
      "|precharge|" +
      precharge +
      "|assessment|" +
      engine.assessment +
      "\n",
    )
  }
  for engine in self.engines {
    for mismatch in engine.mismatches {
      b.write_string("mismatch|" + engine.engine + "|" + mismatch + "\n")
    }
    for difference in engine.expected_differences {
      b.write_string(
        "expected_difference|" + engine.engine + "|" + difference + "\n",
      )
    }
  }
  for item in self.incomparable {
    b.write_string(
      "incomparable|" +
      item.engine +
      "|" +
      item.field +
      "|" +
      item.reason +
      "\n",
    )
  }
  b.to_string()
}

///|
/// 观测的规范 JSON。
fn gc_run_side_json(
  b : StringBuilder,
  indent : String,
  side : GcRunSide,
) -> Unit {
  let trapped = if side.trapped { "true" } else { "false" }
  b.write_string("{\n")
  b.write_string(
    indent +
    "  \"executed\": " +
    (if side.executed { "true" } else { "false" }) +
    ",\n",
  )
  b.write_string(indent + "  \"class\": " + json_q(side.class_name) + ",\n")
  b.write_string(indent + "  \"trapped\": " + trapped + ",\n")
  b.write_string(indent + "  \"result\": " + json_q(side.result) + ",\n")
  b.write_string(indent + "  \"printed\": " + json_q(side.printed) + ",\n")
  b.write_string(indent + "  \"status\": " + json_q(side.status) + ",\n")
  b.write_string(
    indent + "  \"fuel_before\": " + json_q(side.fuel_before) + ",\n",
  )
  b.write_string(
    indent + "  \"fuel_after\": " + json_q(side.fuel_after) + ",\n",
  )
  b.write_string(
    indent + "  \"charged\": " + json_q(side.charged_text()) + ",\n",
  )
  b.write_string(indent + "  \"error\": " + json_q(side.error) + "\n")
  b.write_string(indent + "}")
}

///|
/// 报告的规范 JSON。
pub fn GcRunReport::to_json(self : GcRunReport) -> String {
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
  b.write_string("  \"export\": " + json_q(self.export_name) + ",\n")
  b.write_string("  \"arguments\": [")
  let mut i = 0
  for argument in self.arguments {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(argument))
    i = i + 1
  }
  b.write_string("],\n")
  b.write_string("  \"budget\": " + self.budget.to_string() + ",\n")
  b.write_string(
    "  \"budget_explicit\": " +
    (if self.budget_explicit { "true" } else { "false" }) +
    ",\n",
  )
  b.write_string("  \"start_fuel\": " + self.start_fuel.to_string() + ",\n")
  b.write_string("  \"shape\": " + json_q(self.shape) + ",\n")
  b.write_string("  \"shape_reason\": " + json_q(self.shape_reason) + ",\n")
  b.write_string("  \"body_count\": " + self.body_count.to_string() + ",\n")
  b.write_string("  \"site_count\": " + self.site_count.to_string() + ",\n")
  b.write_string(
    "  \"static_cost_total\": " + self.static_cost_total.to_string() + ",\n",
  )
  b.write_string(
    "  \"expected_charge\": " + self.expected_charge.to_string() + ",\n",
  )
  b.write_string("  \"bound_kind\": " + json_q(self.bound_kind) + ",\n")
  b.write_string("  \"bound\": " + self.bound.to_string() + ",\n")
  b.write_string(
    "  \"reachable_body_count\": " +
    self.reachable_body_count.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"reachable_site_count\": " +
    self.reachable_site_count.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"call_edge_count\": " + self.call_edge_count.to_string() + ",\n",
  )
  b.write_string(
    "  \"max_body_executions\": " + self.max_body_executions.to_string() + ",\n",
  )
  b.write_string(
    "  \"original_sha256\": " + json_q(self.original_sha256) + ",\n",
  )
  b.write_string("  \"metered_sha256\": " + json_q(self.metered_sha256) + ",\n")
  b.write_string("  \"erased_sha256\": " + json_q(self.erased_sha256) + ",\n")
  b.write_string(
    "  \"erased_bytes_equal\": " +
    (if self.erased_bytes_equal { "true" } else { "false" }) +
    ",\n",
  )
  b.write_string(
    "  \"instrument_check\": " + json_q(self.instrument_check) + ",\n",
  )
  b.write_string("  \"engines\": [")
  let mut e = 0
  for engine in self.engines {
    if e > 0 {
      b.write_string(",")
    }
    b.write_string("\n    {\n")
    b.write_string("      \"engine\": " + json_q(engine.engine) + ",\n")
    b.write_string(
      "      \"engine_version\": " + json_q(engine.engine_version) + ",\n",
    )
    b.write_string("      \"comparable\": {")
    b.write_string(
      " \"semantics\": " +
      (if engine.comparable_semantics { "true" } else { "false" }),
    )
    b.write_string(
      ", \"ledger\": " +
      (if engine.comparable_ledger { "true" } else { "false" }),
    )
    b.write_string(
      ", \"trap_class\": " +
      (if engine.comparable_trap_class { "true" } else { "false" }) +
      " },\n",
    )
    b.write_string("      \"original\": ")
    gc_run_side_json(b, "      ", engine.original)
    b.write_string(",\n")
    b.write_string("      \"metered\": ")
    gc_run_side_json(b, "      ", engine.metered)
    b.write_string(",\n")
    let precharge = match engine.precharge_on_trap {
      Some(value) => if value { "true" } else { "false" }
      None => "null"
    }
    b.write_string("      \"precharge_on_trap\": " + precharge + ",\n")
    b.write_string("      \"assessment\": " + json_q(engine.assessment) + ",\n")
    b.write_string("      \"mismatches\": [")
    let mut m = 0
    for mismatch in engine.mismatches {
      if m > 0 {
        b.write_string(",")
      }
      b.write_string("\n        " + json_q(mismatch))
      m = m + 1
    }
    b.write_string("\n      ],\n")
    b.write_string("      \"expected_differences\": [")
    let mut d = 0
    for difference in engine.expected_differences {
      if d > 0 {
        b.write_string(",")
      }
      b.write_string("\n        " + json_q(difference))
      d = d + 1
    }
    b.write_string("\n      ]\n")
    b.write_string("    }")
    e = e + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"incomparable\": [")
  let mut k = 0
  for item in self.incomparable {
    if k > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { ")
    b.write_string("\"engine\": " + json_q(item.engine))
    b.write_string(", \"field\": " + json_q(item.field))
    b.write_string(", \"reason\": " + json_q(item.reason))
    b.write_string(" }")
    k = k + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"run_sha256\": " + json_q(self.run_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}
