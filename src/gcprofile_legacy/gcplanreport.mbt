///|
/// 已发布 GC 计量计划的严格读取与制品绑定（远期规划 §3.2 / §4.2）。
///
/// `gc-check-plan --plan FILE` 读取第三方或旧版本发布的
/// `gc-metering-plan-v1` 报告，先从报告字段重建规范文本并重算摘要，再把
/// 声明绑定（模块、Profile、成本模型）与实际输入逐项比对，最后交给第二
/// 实现重建并比对站点。报告字段不可解释时为畸形输入；字段可解释但与本次
/// 模块或身份不一致时为 `mismatch`，不返回 `verified`。
///
/// 读取器不信任报告里的摘要或计数：`plan_sha256` 由重建的规范文本决定，
/// 绑定比较使用重算值而不是声明值。

///|
pub const GC_PLAN_REPORT_MAX_BYTES : Int = 1048576

///|
pub const GC_PLAN_REPORT_MAX_SITES : Int = 1048576

///|
fn planr_require_keys(
  fields : Map[String, Json],
  keys : Array[String],
  what : String,
) -> Unit raise @wasm.LfError {
  if fields.length() != keys.length() {
    raise @wasm.LfError::Malformed(
      what + " has " + fields.length().to_string() + " fields, expected " +
      keys.length().to_string(),
      -1,
    )
  }
  for key in keys {
    if !fields.contains(key) {
      raise @wasm.LfError::Malformed(what + " is missing " + key, -1)
    }
  }
}

///|
fn planr_field(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Json raise @wasm.LfError {
  match fields.get(key) {
    Some(value) => value
    None => raise @wasm.LfError::Malformed(what + " is missing " + key, -1)
  }
}

///|
fn planr_reject_control(value : String, what : String) -> Unit raise @wasm.LfError {
  for i in 0..<value.length() {
    let c = value[i].to_int()
    if c < 0x20 || c == 0x7F {
      raise @wasm.LfError::Malformed(what + " contains a control character", -1)
    }
  }
}

///|
fn planr_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise @wasm.LfError {
  match planr_field(fields, key, what) {
    String(value) => {
      if value.length() == 0 {
        raise @wasm.LfError::Malformed(what + "." + key + " must not be empty", -1)
      }
      if value.length() > 256 {
        raise @wasm.LfError::LimitExceeded(what + "." + key + " is too long")
      }
      planr_reject_control(value, what + "." + key)
      value
    }
    _ => raise @wasm.LfError::Malformed(what + "." + key + " must be a string", -1)
  }
}

///|
fn planr_hex64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise @wasm.LfError {
  let value = planr_string(fields, key, what)
  if value.length() != 64 {
    raise @wasm.LfError::Malformed(
      what + "." + key + " must be 64 lowercase hex",
      -1,
    )
  }
  for i in 0..<64 {
    let c = value[i].to_int()
    let ok = (c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x66)
    if !ok {
      raise @wasm.LfError::Malformed(
        what + "." + key + " must be 64 lowercase hex",
        -1,
      )
    }
  }
  value
}

///|
fn planr_bool(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Bool raise @wasm.LfError {
  match planr_field(fields, key, what) {
    True => true
    False => false
    _ => raise @wasm.LfError::Malformed(
      what + "." + key + " must be a boolean",
      -1,
    )
  }
}

///|
fn planr_int(
  fields : Map[String, Json],
  key : String,
  what : String,
  max : Double,
) -> Int raise @wasm.LfError {
  match planr_field(fields, key, what) {
    Number(d, ..) =>
      if d < 0.0 || d > max || d.to_int().to_double() != d {
        raise @wasm.LfError::Malformed(
          what + "." + key + " must be a non-negative integer",
          -1,
        )
      } else {
        d.to_int()
      }
    _ => raise @wasm.LfError::Malformed(
      what + "." + key + " must be an integer",
      -1,
    )
  }
}

///|
fn planr_i64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise @wasm.LfError {
  match planr_field(fields, key, what) {
    Number(d, ..) =>
      if d < 0.0 || d > 9007199254740992.0 || d.to_int64().to_double() != d {
        raise @wasm.LfError::Malformed(
          what + "." + key + " must be a non-negative integer",
          -1,
        )
      } else {
        d.to_int64()
      }
    _ => raise @wasm.LfError::Malformed(
      what + "." + key + " must be an integer",
      -1,
    )
  }
}

///|
fn planr_nullable_i64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64? raise @wasm.LfError {
  match planr_field(fields, key, what) {
    Null => None
    Number(d, ..) =>
      if d < 0.0 || d > 9007199254740992.0 || d.to_int64().to_double() != d {
        raise @wasm.LfError::Malformed(
          what + "." + key + " must be a non-negative integer or null",
          -1,
        )
      } else {
        Some(d.to_int64())
      }
    _ => raise @wasm.LfError::Malformed(
      what + "." + key + " must be an integer or null",
      -1,
    )
  }
}

///|
fn planr_nullable_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String? raise @wasm.LfError {
  match planr_field(fields, key, what) {
    Null => None
    String(value) => {
      if value.length() == 0 {
        raise @wasm.LfError::Malformed(
          what + "." + key + " must not be empty",
          -1,
        )
      }
      if value.length() > 256 {
        raise @wasm.LfError::LimitExceeded(what + "." + key + " is too long")
      }
      planr_reject_control(value, what + "." + key)
      Some(value)
    }
    _ => raise @wasm.LfError::Malformed(
      what + "." + key + " must be a string or null",
      -1,
    )
  }
}

///|
fn planr_site(item : Json, index : Int) -> GcMeteringSite raise @wasm.LfError {
  let what = "sites[" + index.to_string() + "]"
  let fields = match item {
    Object(inner) => inner
    _ => raise @wasm.LfError::Malformed(what + " is not an object", -1)
  }
  planr_require_keys(
    fields,
    [
      "body_index", "offset", "subopcode", "name", "source", "checkpoint",
      "base", "per_unit", "unit", "units", "static_cost", "runtime_operand",
      "receipt_ready",
    ],
    what,
  )
  {
    body_index: planr_int(fields, "body_index", what, 2147483647.0),
    offset: planr_int(fields, "offset", what, 2147483647.0),
    subopcode: planr_int(fields, "subopcode", what, 30.0),
    name: planr_string(fields, "name", what),
    source: planr_string(fields, "source", what),
    checkpoint: planr_string(fields, "checkpoint", what),
    base: planr_int(fields, "base", what, 2147483647.0),
    per_unit: planr_int(fields, "per_unit", what, 2147483647.0),
    unit: planr_string(fields, "unit", what),
    units: planr_nullable_i64(fields, "units", what),
    static_cost: planr_nullable_i64(fields, "static_cost", what),
    runtime_operand: planr_nullable_string(fields, "runtime_operand", what),
    receipt_ready: planr_bool(fields, "receipt_ready", what),
  }
}

///|
/// 严格读取一份 `gc-metering-plan-v1` JSON。
///
/// 只校验字段集合与类型；声明值是否与本模块、Profile 和成本模型一致，
/// 由 `gc_plan_report_check` 逐项比对。未知 `schema_version` 按不支持的
/// 格式拒绝，不按当前格式猜测。
pub fn parse_gc_metering_plan(text : String) -> GcMeteringPlan raise @wasm.LfError {
  if @utf8.encode(text).length() > GC_PLAN_REPORT_MAX_BYTES {
    raise @wasm.LfError::LimitExceeded(
      "GC metering plan exceeds " +
      GC_PLAN_REPORT_MAX_BYTES.to_string() +
      " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise @wasm.LfError::Malformed("GC metering plan is not valid JSON", -1)
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise @wasm.LfError::Malformed(
      "GC metering plan must be a JSON object",
      -1,
    )
  }
  planr_require_keys(
    top,
    [
      "schema_version", "profile_version", "cost_model", "cost_model_sha256",
      "module_sha256", "status", "body_count", "instruction_count",
      "static_sites", "immediate_sites", "dynamic_sites",
      "static_precharge_total", "static_complete", "receipt_ready", "sites",
      "plan_sha256",
    ],
    "GC metering plan",
  )
  let schema = planr_string(top, "schema_version", "GC metering plan")
  if schema != GC_METERING_PLAN_SCHEMA_VERSION {
    raise @wasm.LfError::Unsupported(
      "unsupported GC metering plan schema: " + schema,
      -1,
    )
  }
  let items = match planr_field(top, "sites", "GC metering plan") {
    Array(list) => list
    _ => raise @wasm.LfError::Malformed(
      "GC metering plan.sites must be an array",
      -1,
    )
  }
  if items.length() > GC_PLAN_REPORT_MAX_SITES {
    raise @wasm.LfError::LimitExceeded(
      "GC metering plan has too many sites: " +
      items.length().to_string(),
    )
  }
  let sites : Array[GcMeteringSite] = []
  let mut i = 0
  for item in items {
    sites.push(planr_site(item, i))
    i = i + 1
  }
  {
    schema_version: schema,
    profile_version: planr_string(top, "profile_version", "GC metering plan"),
    cost_model: planr_string(top, "cost_model", "GC metering plan"),
    cost_model_sha256: planr_hex64(top, "cost_model_sha256", "GC metering plan"),
    module_sha256: planr_hex64(top, "module_sha256", "GC metering plan"),
    status: planr_string(top, "status", "GC metering plan"),
    body_count: planr_int(top, "body_count", "GC metering plan", 2147483647.0),
    instruction_count: planr_int(
      top,
      "instruction_count",
      "GC metering plan",
      GC_PLAN_REPORT_MAX_SITES.to_double(),
    ),
    static_sites: planr_int(
      top,
      "static_sites",
      "GC metering plan",
      GC_PLAN_REPORT_MAX_SITES.to_double(),
    ),
    immediate_sites: planr_int(
      top,
      "immediate_sites",
      "GC metering plan",
      GC_PLAN_REPORT_MAX_SITES.to_double(),
    ),
    dynamic_sites: planr_int(
      top,
      "dynamic_sites",
      "GC metering plan",
      GC_PLAN_REPORT_MAX_SITES.to_double(),
    ),
    static_precharge_total: planr_i64(
      top,
      "static_precharge_total",
      "GC metering plan",
    ),
    static_complete: planr_bool(top, "static_complete", "GC metering plan"),
    receipt_ready: planr_bool(top, "receipt_ready", "GC metering plan"),
    sites,
    plan_sha256: planr_hex64(top, "plan_sha256", "GC metering plan"),
  }
}

///|
/// 用第二实现核对一份已发布计划，并检查它与输入模块、Profile 和成本
/// 模型的绑定。绑定不一致和站点差异都进入同一份差异列表。
pub fn gc_plan_report_check(
  bytes : Bytes,
  text : String,
) -> GcPlanCheck raise @wasm.LfError {
  gc_plan_report_check_for(bytes, text, GC_PROFILE_VERSION)
}

///|
/// 用第二实现核对一份已发布计划，并绑定指定 Profile 的成本身份。
pub fn gc_plan_report_check_for(
  bytes : Bytes,
  text : String,
  profile_version : String,
) -> GcPlanCheck raise @wasm.LfError {
  let model = match gc_cost_model_report_for_profile(profile_version) {
    Some(value) => value
    None =>
      raise @wasm.LfError::Unsupported(
        "unknown GC profile: " + profile_version,
        -1,
      )
  }
  let plan = parse_gc_metering_plan(text)
  let plan_digest = @cert.sha256_hex(@utf8.encode(plan.canonical()))
  let module_sha = @cert.sha256_hex(bytes)
  let binding : Array[GcPlanMismatch] = []
  if plan.plan_sha256 != plan_digest {
    binding.push({
      index: -1,
      field: "plan_sha256",
      expected: plan.plan_sha256,
      actual: plan_digest,
    })
  }
  if plan.module_sha256 != module_sha {
    binding.push({
      index: -1,
      field: "module_sha256",
      expected: plan.module_sha256,
      actual: module_sha,
    })
  }
  if plan.cost_model != model.cost_model {
    binding.push({
      index: -1,
      field: "cost_model",
      expected: plan.cost_model,
      actual: model.cost_model,
    })
  }
  if plan.cost_model_sha256 != model.model_sha256 {
    binding.push({
      index: -1,
      field: "cost_model_sha256",
      expected: plan.cost_model_sha256,
      actual: model.model_sha256,
    })
  }
  if plan.profile_version != profile_version {
    binding.push({
      index: -1,
      field: "profile_version",
      expected: plan.profile_version,
      actual: profile_version,
    })
  }
  let rebuilt = gc_plan_check_for(bytes, plan, profile_version)
  let mismatches : Array[GcPlanMismatch] = []
  for item in binding {
    mismatches.push(item)
  }
  for item in rebuilt.mismatches {
    mismatches.push(item)
  }
  {
    ..rebuilt,
    plan_sha256: plan_digest,
    status: if mismatches.length() == 0 { "verified" } else { "mismatch" },
    mismatches,
  }
}
