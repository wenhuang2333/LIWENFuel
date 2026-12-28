///|
/// 已发布成本站点报告的严格读取与制品绑定（远期规划 §3.2 第三条）。
///
/// `gc-check-cost-sites --report FILE` 读取一份外部 `gc-cost-sites-v1`
/// 报告，从字段重建规范文本并重算 `report_sha256`，再用第二实现从模块
/// 字节重建站点并逐字段比对。字段不可解释时为畸形输入；报告自摘要、
/// 模块或成本模型绑定、任一站点不一致时返回 `mismatch`，不返回
/// `verified`。读取器不信任报告里的摘要或计数：摘要由重建的规范文本
/// 决定，绑定比较使用重算值而不是声明值。

///|
fn sitr_site(item : Json, index : Int32) -> GcCostSite raise @wasm.LfError {
  let what = "sites[" + index.to_string() + "]"
  let fields = match item {
    Object(inner) => inner
    _ => raise @wasm.LfError::Malformed(what + " is not an object", -1)
  }
  planr_require_keys(
    fields,
    [
      "body_index", "offset", "subopcode", "name", "source", "operand", "units",
      "base", "per_unit", "cost", "reason",
    ],
    what,
  )
  let source = planr_string(fields, "source", what)
  if source != "static" &&
    source != "operand-length" &&
    source != "immediate-count" {
    raise @wasm.LfError::Malformed(what + ".source is not a known kind", -1)
  }
  let reason = planr_string(fields, "reason", what)
  let known = reason == "static" ||
    reason == "immediate-count" ||
    reason == "literal-length" ||
    reason == "operand-length-not-literal" ||
    reason == "negative-length" ||
    reason == "cost-overflow" ||
    reason == "rule-absent"
  if !known {
    raise @wasm.LfError::Malformed(what + ".reason is not a known kind", -1)
  }
  {
    body_index: planr_int(fields, "body_index", what, 2147483647.0),
    offset: planr_int(fields, "offset", what, 2147483647.0),
    subopcode: planr_int(fields, "subopcode", what, 23.0),
    name: planr_string(fields, "name", what),
    source,
    operand: planr_string(fields, "operand", what),
    units: planr_i64(fields, "units", what),
    base: planr_int(fields, "base", what, 2147483647.0),
    per_unit: planr_int(fields, "per_unit", what, 2147483647.0),
    cost: planr_nullable_i64(fields, "cost", what),
    reason,
  }
}

///|
/// 严格读取一份 `gc-cost-sites-v1` JSON 报告。
///
/// 只校验格式与字段类型；Profile、成本模型与摘要是否绑定当前身份，由
/// `gc_cost_sites_report_check` 逐项比对。未知 `schema_version` 按不支持
/// 的格式拒绝，不按当前格式猜测。
pub fn parse_gc_cost_sites_report(
  text : String,
) -> GcCostSitesReport raise @wasm.LfError {
  if @utf8.encode(text).length() > GC_PLAN_REPORT_MAX_BYTES {
    raise @wasm.LfError::LimitExceeded(
      "GC cost-site report exceeds " +
      GC_PLAN_REPORT_MAX_BYTES.to_string() +
      " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ =>
      raise @wasm.LfError::Malformed(
        "GC cost-site report is not valid JSON", -1,
      )
  } noraise {
    json => json
  }
  let fields = match value {
    Object(inner) => inner
    _ =>
      raise @wasm.LfError::Malformed(
        "GC cost-site report must be a JSON object", -1,
      )
  }
  planr_require_keys(
    fields,
    [
      "schema_version", "profile_version", "cost_model", "cost_model_sha256", "module_sha256",
      "status", "body_count", "gc_instruction_count", "resolved_sites", "unresolved_sites",
      "total_cost", "sites", "report_sha256",
    ],
    "report",
  )
  let schema_version = planr_string(fields, "schema_version", "report")
  if schema_version != GC_COST_SITES_SCHEMA_VERSION {
    raise @wasm.LfError::Unsupported(
      "unsupported GC cost-site report schema: " + schema_version,
      -1,
    )
  }
  let status = planr_string(fields, "status", "report")
  if status != "no-gc-instructions" &&
    status != "cost-resolved" &&
    status != "cost-unresolved" {
    raise @wasm.LfError::Malformed("report.status is not a known state", -1)
  }
  let raw_sites = match planr_field(fields, "sites", "report") {
    Array(list) => list
    _ => raise @wasm.LfError::Malformed("report.sites must be an array", -1)
  }
  if raw_sites.length() > 1048576 {
    raise @wasm.LfError::LimitExceeded("report.sites has too many entries")
  }
  let sites : Array[GcCostSite] = []
  let mut i = 0
  for item in raw_sites {
    sites.push(sitr_site(item, i))
    i = i + 1
  }
  {
    schema_version,
    profile_version: planr_string(fields, "profile_version", "report"),
    cost_model: planr_string(fields, "cost_model", "report"),
    cost_model_sha256: planr_hex64(fields, "cost_model_sha256", "report"),
    module_sha256: planr_hex64(fields, "module_sha256", "report"),
    status,
    body_count: planr_int(fields, "body_count", "report", 2147483647.0),
    gc_instruction_count: planr_int(
      fields, "gc_instruction_count", "report", 1048576.0,
    ),
    resolved_sites: planr_int(fields, "resolved_sites", "report", 1048576.0),
    unresolved_sites: planr_int(fields, "unresolved_sites", "report", 1048576.0),
    total_cost: planr_nullable_i64(fields, "total_cost", "report"),
    sites,
    report_sha256: planr_hex64(fields, "report_sha256", "report"),
  }
}

///|
/// 读取已发布报告并绑定到模块字节：重算报告自摘要，核对 Profile 与
/// 成本模型绑定，再用第二实现重建站点并逐字段比对。
pub fn gc_cost_sites_report_check(
  text : String,
  bytes : Bytes,
) -> GcCostSitesCheck raise @wasm.LfError {
  let published = parse_gc_cost_sites_report(text)
  let canonical = gc_cost_sites_canonical(
    published.cost_model,
    published.cost_model_sha256,
    published.module_sha256,
    published.status,
    published.body_count,
    published.sites,
  )
  let recomputed = @cert.sha256_hex(@utf8.encode(canonical))
  let second = gc_cost_sites_second_v2(bytes)
  let check = gc_cost_sites_compare(published, second)
  let mismatches = check.mismatches.copy()
  if recomputed != published.report_sha256 {
    mismatches.push({
      field: "report_sha256.recomputed",
      expected: published.report_sha256,
      actual: recomputed,
    })
  }
  if published.profile_version != second.profile_version {
    mismatches.push({
      field: "profile_version",
      expected: published.profile_version,
      actual: second.profile_version,
    })
  }
  if published.cost_model != second.cost_model {
    mismatches.push({
      field: "cost_model",
      expected: published.cost_model,
      actual: second.cost_model,
    })
  }
  if published.cost_model_sha256 != second.cost_model_sha256 {
    mismatches.push({
      field: "cost_model_sha256",
      expected: published.cost_model_sha256,
      actual: second.cost_model_sha256,
    })
  }
  let status = if mismatches.length() == 0 { "verified" } else { "mismatch" }
  {
    schema_version: GC_COST_SITES_CHECK_SCHEMA_VERSION,
    status,
    module_sha256: published.module_sha256,
    expected_report_sha256: published.report_sha256,
    actual_report_sha256: second.report_sha256,
    expected_sites: published.sites.length(),
    actual_sites: second.sites.length(),
    mismatches,
  }
}
