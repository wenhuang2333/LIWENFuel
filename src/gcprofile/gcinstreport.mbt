///|
/// `gc-instrument-v1` 报告的严格读取。
///
/// 只校验字段集合与类型；字段是否与本模块、成本模型和布局绑定一致，
/// 由 `gc_instrument_check_v1` 逐项比对。未知 `schema_version` 按不支持的
/// 格式拒绝，不按当前格式猜测。

///|
pub const GC_INSTRUMENT_REPORT_MAX_BYTES : Int32 = 1048576

///|
pub const GC_INSTRUMENT_REPORT_MAX_SITES : Int32 = 1048576

///|
fn gcir_site(
  item : Json,
  index : Int32,
) -> GcInstrumentSite raise @wasm.LfError {
  let what = "sites[" + index.to_string() + "]"
  let fields = match item {
    Object(inner) => inner
    _ => raise @wasm.LfError::Malformed(what + " is not an object", -1)
  }
  planr_require_keys(
    fields,
    ["body_index", "offset", "subopcode", "name", "cost"],
    what,
  )
  {
    body_index: planr_int(fields, "body_index", what, 2147483647.0),
    offset: planr_int(fields, "offset", what, 2147483647.0),
    subopcode: planr_int(fields, "subopcode", what, 30.0),
    name: planr_string(fields, "name", what),
    cost: planr_int(fields, "cost", what, 2147483647.0),
  }
}

///|
/// 严格读取一份 `gc-instrument-v1` JSON。
pub fn parse_gc_instrument_report(
  text : String,
) -> GcInstrumentReport raise @wasm.LfError {
  if @utf8.encode(text).length() > GC_INSTRUMENT_REPORT_MAX_BYTES {
    raise @wasm.LfError::LimitExceeded(
      "GC instrument report exceeds " +
      GC_INSTRUMENT_REPORT_MAX_BYTES.to_string() +
      " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ =>
      raise @wasm.LfError::Malformed(
        "GC instrument report is not valid JSON", -1,
      )
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ =>
      raise @wasm.LfError::Malformed(
        "GC instrument report must be a JSON object", -1,
      )
  }
  planr_require_keys(
    top,
    [
      "schema_version", "profile_version", "cost_model", "cost_model_sha256", "layout_id",
      "layout_sha256", "status", "original_sha256", "instrumented_sha256", "erased_sha256",
      "start_fuel", "body_count", "instruction_count", "site_count", "charge_points",
      "static_cost_total", "receipt_ready", "sites", "report_sha256",
    ],
    "GC instrument report",
  )
  let schema = planr_string(top, "schema_version", "GC instrument report")
  if schema != GC_INSTRUMENT_SCHEMA_VERSION {
    raise @wasm.LfError::Unsupported(
      "unsupported GC instrument report schema: " + schema,
      -1,
    )
  }
  let items = match planr_field(top, "sites", "GC instrument report") {
    Array(list) => list
    _ =>
      raise @wasm.LfError::Malformed(
        "GC instrument report.sites must be an array", -1,
      )
  }
  if items.length() > GC_INSTRUMENT_REPORT_MAX_SITES {
    raise @wasm.LfError::LimitExceeded(
      "GC instrument report has too many sites: " + items.length().to_string(),
    )
  }
  let sites : Array[GcInstrumentSite] = []
  let mut i = 0
  while i < items.length() {
    sites.push(gcir_site(items[i], i))
    i = i + 1
  }
  {
    schema_version: schema,
    profile_version: planr_string(
      top, "profile_version", "GC instrument report",
    ),
    cost_model: planr_string(top, "cost_model", "GC instrument report"),
    cost_model_sha256: planr_hex64(
      top, "cost_model_sha256", "GC instrument report",
    ),
    layout_id: planr_string(top, "layout_id", "GC instrument report"),
    layout_sha256: planr_hex64(top, "layout_sha256", "GC instrument report"),
    status: planr_string(top, "status", "GC instrument report"),
    original_sha256: planr_hex64(top, "original_sha256", "GC instrument report"),
    instrumented_sha256: planr_hex64(
      top, "instrumented_sha256", "GC instrument report",
    ),
    erased_sha256: planr_hex64(top, "erased_sha256", "GC instrument report"),
    start_fuel: planr_i64(top, "start_fuel", "GC instrument report"),
    body_count: planr_int(
      top, "body_count", "GC instrument report", 2147483647.0,
    ),
    instruction_count: planr_int(
      top, "instruction_count", "GC instrument report", 2147483647.0,
    ),
    site_count: planr_int(
      top, "site_count", "GC instrument report", 2147483647.0,
    ),
    charge_points: planr_int(
      top, "charge_points", "GC instrument report", 2147483647.0,
    ),
    static_cost_total: planr_i64(
      top, "static_cost_total", "GC instrument report",
    ),
    receipt_ready: planr_bool(top, "receipt_ready", "GC instrument report"),
    sites,
    report_sha256: planr_hex64(top, "report_sha256", "GC instrument report"),
  }
}
