///|
/// 成本站点第二实现与比对的单元测试（远期规划 §3.2 第三条）。

///|
fn test_site(cost : Int64?) -> GcCostSite {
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
    cost,
    reason: "literal-length",
  }
}

///|
fn test_report(cost : Int64?, sha : String) -> GcCostSitesReport {
  {
    schema_version: GC_COST_SITES_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: GC_COST_V2_MODEL_ID,
    cost_model_sha256: "0000000000000000000000000000000000000000000000000000000000000000",
    module_sha256: "1111111111111111111111111111111111111111111111111111111111111111",
    status: "cost-resolved",
    body_count: 1,
    gc_instruction_count: 1,
    resolved_sites: 1,
    unresolved_sites: 0,
    total_cost: cost,
    sites: [test_site(cost)],
    report_sha256: sha,
  }
}

///|
test "gc cost sites: identical reports verify" {
  let report = test_report(Some(8L), "aaaa")
  let check = gc_cost_sites_compare(report, test_report(Some(8L), "aaaa"))
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc cost sites: a site cost difference is reported" {
  let check = gc_cost_sites_compare(
    test_report(Some(8L), "aaaa"),
    test_report(Some(9L), "bbbb"),
  )
  assert_eq(check.status, "mismatch")
  let fields = check.mismatches.map(fn(item) { item.field })
  assert_true(fields.contains("sites[0].cost"))
  assert_true(fields.contains("total_cost"))
  assert_true(fields.contains("report_sha256"))
}

///|
test "gc cost sites: a site count difference is reported" {
  let base = test_report(Some(8L), "aaaa")
  let empty : GcCostSitesReport = {
    schema_version: GC_COST_SITES_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: GC_COST_V2_MODEL_ID,
    cost_model_sha256: "0000000000000000000000000000000000000000000000000000000000000000",
    module_sha256: "1111111111111111111111111111111111111111111111111111111111111111",
    status: "no-gc-instructions",
    body_count: 1,
    gc_instruction_count: 0,
    resolved_sites: 0,
    unresolved_sites: 0,
    total_cost: None,
    sites: [],
    report_sha256: "cccc",
  }
  let check = gc_cost_sites_compare(base, empty)
  assert_eq(check.status, "mismatch")
  let fields = check.mismatches.map(fn(item) { item.field })
  assert_true(fields.contains("sites.length"))
  assert_true(fields.contains("gc_instruction_count"))
}
