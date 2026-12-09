///|
/// 已发布成本站点报告的读取与摘要重算单元测试（远期规划 §3.2 第三条）。

///|
fn sitr_test_report() -> GcCostSitesReport {
  let sites : Array[GcCostSite] = [
    {
      body_index: 0,
      offset: 20,
      subopcode: 0x06,
      name: "array.new",
      source: "operand-length",
      operand: "length",
      units: 5L,
      base: 3,
      per_unit: 1,
      cost: Some(8L),
      reason: "literal-length",
    },
    {
      body_index: 1,
      offset: 41,
      subopcode: 0x11,
      name: "array.new_data",
      source: "operand-length",
      operand: "length",
      units: 0L,
      base: 4,
      per_unit: 1,
      cost: None,
      reason: "operand-length-not-literal",
    },
  ]
  let canonical = gc_cost_sites_canonical(
    GC_COST_V2_MODEL_ID,
    "2222222222222222222222222222222222222222222222222222222222222222",
    "1111111111111111111111111111111111111111111111111111111111111111",
    "cost-unresolved",
    2,
    sites,
  )
  {
    schema_version: GC_COST_SITES_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: GC_COST_V2_MODEL_ID,
    cost_model_sha256: "2222222222222222222222222222222222222222222222222222222222222222",
    module_sha256: "1111111111111111111111111111111111111111111111111111111111111111",
    status: "cost-unresolved",
    body_count: 2,
    gc_instruction_count: 2,
    resolved_sites: 1,
    unresolved_sites: 1,
    total_cost: None,
    sites,
    report_sha256: @cert.sha256_hex(@utf8.encode(canonical)),
  }
}

///|
fn sitr_parse_error(text : String) -> String? {
  try {
    let _ = parse_gc_cost_sites_report(text)
    None
  } catch {
    e => Some(e.describe())
  } noraise {
    value => value
  }
}

///|
test "gc cost sites report: JSON round trip preserves every field" {
  let report = sitr_test_report()
  let parsed = parse_gc_cost_sites_report(report.to_json())
  assert_eq(parsed.schema_version, report.schema_version)
  assert_eq(parsed.profile_version, report.profile_version)
  assert_eq(parsed.cost_model, report.cost_model)
  assert_eq(parsed.cost_model_sha256, report.cost_model_sha256)
  assert_eq(parsed.module_sha256, report.module_sha256)
  assert_eq(parsed.status, report.status)
  assert_eq(parsed.body_count, report.body_count)
  assert_eq(parsed.gc_instruction_count, report.gc_instruction_count)
  assert_eq(parsed.resolved_sites, report.resolved_sites)
  assert_eq(parsed.unresolved_sites, report.unresolved_sites)
  assert_eq(parsed.total_cost, report.total_cost)
  assert_eq(parsed.report_sha256, report.report_sha256)
  assert_eq(parsed.sites.length(), report.sites.length())
  let first = parsed.sites[0]
  assert_eq(first.body_index, 0)
  assert_eq(first.offset, 20)
  assert_eq(first.subopcode, 0x06)
  assert_eq(first.name, "array.new")
  assert_eq(first.source, "operand-length")
  assert_eq(first.operand, "length")
  assert_eq(first.units, 5L)
  assert_eq(first.base, 3)
  assert_eq(first.per_unit, 1)
  assert_eq(first.cost, Some(8L))
  assert_eq(first.reason, "literal-length")
  assert_eq(parsed.sites[1].cost, None)
}

///|
test "gc cost sites report: recomputed digest exposes a re-signed lie" {
  let report = sitr_test_report()
  let parsed = parse_gc_cost_sites_report(report.to_json())
  let canonical = gc_cost_sites_canonical(
    parsed.cost_model,
    parsed.cost_model_sha256,
    parsed.module_sha256,
    parsed.status,
    parsed.body_count,
    parsed.sites,
  )
  let recomputed = @cert.sha256_hex(@utf8.encode(canonical))
  assert_eq(recomputed, parsed.report_sha256)
  let tampered = report.to_json().replace(old="\"base\": 3", new="\"base\": 4")
  let edited = parse_gc_cost_sites_report(tampered)
  let canonical_edited = gc_cost_sites_canonical(
    edited.cost_model,
    edited.cost_model_sha256,
    edited.module_sha256,
    edited.status,
    edited.body_count,
    edited.sites,
  )
  assert_true(
    @cert.sha256_hex(@utf8.encode(canonical_edited)) != edited.report_sha256,
  )
}

///|
test "gc cost sites report: unknown schema and malformed JSON are refused" {
  let report = sitr_test_report()
  let unknown = report.to_json().replace(
    old="\"schema_version\": \"gc-cost-sites-v1\"",
    new="\"schema_version\": \"gc-cost-sites-v0\"",
  )
  let unknown_error = sitr_parse_error(unknown)
  assert_true(unknown_error is Some(_))
  assert_true(
    match unknown_error {
      Some(text) => text.contains("unsupported")
      None => false
    },
  )
  let malformed_error = sitr_parse_error("{\"schema_version\": ")
  assert_true(malformed_error is Some(_))
}
