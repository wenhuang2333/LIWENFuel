///|
/// 已发布 `gc-type-check-v1` 报告的严格读取与绑定核对
/// （远期规划 §3.2 / §4.2）。
///
/// `gc-check-type --type-check FILE` 读取一份外部类型检查报告，从报告
/// 字段重建规范文本并重算 `check_sha256`，再交给独立复查。字段不可解释
/// 时为畸形输入；摘要、模块或规则结果不一致时返回 `mismatch`，不返回
/// `verified`。

///|
fn tcr_string_array(
  fields : Map[String, Json],
  key : String,
  label : String,
) -> Array[String] raise @wasm.LfError {
  let raw = match planr_field(fields, key, label) {
    Array(list) => list
    _ => raise @wasm.LfError::Malformed(
      label + "." + key + " must be an array",
      -1,
    )
  }
  if raw.length() > 20 {
    raise @wasm.LfError::LimitExceeded(label + "." + key + " has too many entries")
  }
  let out : Array[String] = []
  for item in raw {
    match item {
      String(value) =>
        if value.length() == 0 {
          raise @wasm.LfError::Malformed(
            label + "." + key + " must not contain empty strings",
            -1,
          )
        } else if value.length() > 64 {
          raise @wasm.LfError::LimitExceeded(
            label + "." + key + " contains an overlong string",
          )
        } else {
          planr_reject_control(value, label + "." + key)
          out.push(value)
        }
      _ => raise @wasm.LfError::Malformed(
        label + "." + key + " must contain strings",
        -1,
      )
    }
  }
  out
}

///|
fn tcr_issue_code(value : String, label : String) -> String raise @wasm.LfError {
  let known = [
    "type-index-out-of-bounds",
    "forward-type-reference",
    "multiple-supertypes",
    "supertype-index-out-of-bounds",
    "supertype-kind-mismatch",
    "final-supertype",
    "field-subtyping-mismatch",
    "function-signature-mismatch",
    "runtime-type-index-out-of-bounds",
    "runtime-type-kind-mismatch",
    "field-index-out-of-bounds",
    "non-defaultable-field",
    "field-kind-mismatch",
    "immutable-field",
    "data-index-out-of-bounds",
    "global-index-out-of-bounds",
    "mutable-global-reference",
    "element-index-out-of-bounds",
    "segment-storage-mismatch",
    "element-type-mismatch",
    "cast-type-mismatch",
    "table-index-out-of-bounds",
    "table-type-mismatch",
    "non-defaultable-table",
    "function-index-out-of-bounds",
    "function-reference-undeclared",
    "constant-expression-type-mismatch",
    "immutable-global",
    "memory-index-out-of-bounds",
    "local-index-out-of-bounds",
    "duplicate-export-name",
    "memory-limit-min-greater-than-max",
    "table-limit-min-greater-than-max",
    "memory-limit-too-large",
  ]
  for code in known {
    if code == value {
      return value
    }
  }
  raise @wasm.LfError::Unsupported(
    label + " has unsupported GC type issue: " + value,
    -1,
  )
}

///|
fn tcr_issue(item : Json, index : Int, label : String) -> GcTypeIssue raise @wasm.LfError {
  let what = label + ".issues[" + index.to_string() + "]"
  let fields = match item {
    Object(inner) => inner
    _ => raise @wasm.LfError::Malformed(what + " is not an object", -1)
  }
  planr_require_keys(fields, ["code", "type_index", "offset", "detail"], what)
  {
    code: tcr_issue_code(planr_string(fields, "code", what), what),
    type_index: planr_int(fields, "type_index", what, 65535.0),
    offset: planr_int(fields, "offset", what, 2147483647.0),
    detail: planr_string(fields, "detail", what),
  }
}

///|
/// 严格读取一份 `gc-type-check-v1` JSON。
pub fn parse_gc_type_check_report(
  text : String,
) -> GcTypeCheckReport raise @wasm.LfError {
  if @utf8.encode(text).length() > GC_PLAN_REPORT_MAX_BYTES {
    raise @wasm.LfError::LimitExceeded(
      "GC type check exceeds " +
      GC_PLAN_REPORT_MAX_BYTES.to_string() +
      " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise @wasm.LfError::Malformed("GC type check is not valid JSON", -1)
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise @wasm.LfError::Malformed(
      "GC type check must be a JSON object",
      -1,
    )
  }
  planr_require_keys(
    top,
    [
      "schema_version", "profile_version", "status", "module_sha256",
      "type_count", "supertype_edges", "concrete_refs",
      "runtime_type_uses", "module_type_uses", "checks",
      "not_checked", "admission_unchanged", "receipt_ready", "issues",
      "check_sha256",
    ],
    "GC type check",
  )
  let schema = planr_string(top, "schema_version", "GC type check")
  if schema != GC_TYPE_CHECK_SCHEMA_VERSION {
    raise @wasm.LfError::Unsupported(
      "unsupported GC type check schema: " + schema,
      -1,
    )
  }
  let status = planr_string(top, "status", "GC type check")
  if status != "valid" && status != "invalid" {
    raise @wasm.LfError::Malformed(
      "GC type check.status must be valid or invalid",
      -1,
    )
  }
  let checks = tcr_string_array(top, "checks", "GC type check")
  if checks.length() != 20 {
    raise @wasm.LfError::Malformed(
      "GC type check.checks must have 20 entries",
      -1,
    )
  }
  let not_checked = tcr_string_array(top, "not_checked", "GC type check")
  if not_checked.length() != 1 {
    raise @wasm.LfError::Malformed(
      "GC type check.not_checked must have 1 entry",
      -1,
    )
  }
  if !planr_bool(top, "admission_unchanged", "GC type check") {
    raise @wasm.LfError::Malformed(
      "GC type check.admission_unchanged must be true",
      -1,
    )
  }
  if planr_bool(top, "receipt_ready", "GC type check") {
    raise @wasm.LfError::Malformed(
      "GC type check.receipt_ready must be false",
      -1,
    )
  }
  let raw_issues = match planr_field(top, "issues", "GC type check") {
    Array(list) => list
    _ => raise @wasm.LfError::Malformed(
      "GC type check.issues must be an array",
      -1,
    )
  }
  if raw_issues.length() > 65536 {
    raise @wasm.LfError::LimitExceeded("GC type check has too many issues")
  }
  let issues : Array[GcTypeIssue] = []
  let mut i = 0
  for item in raw_issues {
    issues.push(tcr_issue(item, i, "GC type check"))
    i = i + 1
  }
  {
    schema_version: schema,
    profile_version: planr_string(top, "profile_version", "GC type check"),
    status,
    module_sha256: planr_hex64(top, "module_sha256", "GC type check"),
    type_count: planr_int(top, "type_count", "GC type check", 65536.0),
    supertype_edges: planr_int(top, "supertype_edges", "GC type check", 2147483647.0),
    concrete_refs: planr_int(top, "concrete_refs", "GC type check", 2147483647.0),
    runtime_type_uses: planr_int(top, "runtime_type_uses", "GC type check", 2147483647.0),
    module_type_uses: planr_int(top, "module_type_uses", "GC type check", 2147483647.0),
    checks,
    not_checked,
    admission_unchanged: true,
    receipt_ready: false,
    issues,
    check_sha256: planr_hex64(top, "check_sha256", "GC type check"),
  }
}

///|
/// 用独立复查核对一份已发布类型检查报告，并检查摘要与模块绑定。
pub fn gc_type_report_check(
  bytes : Bytes,
  text : String,
) -> GcTypeRecheck raise @wasm.LfError {
  let report = parse_gc_type_check_report(text)
  let digest = @cert.sha256_hex(@utf8.encode(report.canonical()))
  let binding : Array[GcPlanMismatch] = []
  if report.check_sha256 != digest {
    binding.push({
      index: -1,
      field: "check_sha256",
      expected: report.check_sha256,
      actual: digest,
    })
  }
  let rebuilt = gc_type_recheck(bytes, report)
  let mismatches : Array[GcPlanMismatch] = []
  for item in binding {
    mismatches.push(item)
  }
  for item in rebuilt.mismatches {
    mismatches.push(item)
  }
  let base : GcTypeRecheck = {
    ..rebuilt,
    check_sha256: digest,
    status: if mismatches.length() == 0 { "verified" } else { "mismatch" },
    mismatches,
  }
  {
    ..base,
    second_sha256: @cert.sha256_hex(@utf8.encode(base.second_canonical())),
  }
}
