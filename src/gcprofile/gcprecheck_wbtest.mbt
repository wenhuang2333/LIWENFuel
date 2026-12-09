///|
/// 预扣计划第二实现与比对的单元测试（远期规划 §3.2 第三条）。

///|
fn pcc_test_site(cost : Int64?) -> GcPrechargeSite {
  {
    body_index: 0,
    offset: 20,
    subopcode: 0x06,
    name: "array.new",
    checkpoint: if cost is Some(_) { "precharge" } else { "runtime-precharge" },
    source: "operand-length",
    operand: "length",
    base: 3,
    per_unit: 1,
    unit: "element",
    units: if cost is Some(_) { Some(5L) } else { None },
    cost,
    runtime_operand: if cost is Some(_) { None } else { Some("length") },
    zero_length: "charge-base",
    overflow: "checked-i64",
    trap_order: "precharge-then-trap",
    reason: if cost is Some(_) { "literal-length" } else { "operand-length-not-literal" },
  }
}

///|
fn pcc_test_plan(cost : Int64?, sha : String) -> GcPrechargePlan {
  {
    schema_version: GC_PRECHARGE_PLAN_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: GC_COST_V2_MODEL_ID,
    cost_model_sha256: "2222222222222222222222222222222222222222222222222222222222222222",
    module_sha256: "1111111111111111111111111111111111111111111111111111111111111111",
    status: if cost is Some(_) { "precharge-complete" } else { "precharge-deferred" },
    body_count: 1,
    instruction_count: 1,
    precharge_sites: if cost is Some(_) { 1 } else { 0 },
    runtime_sites: if cost is Some(_) { 0 } else { 1 },
    precharge_total: cost,
    sites: [pcc_test_site(cost)],
    plan_sha256: sha,
  }
}

///|
test "gc precharge: identical plans verify" {
  let check = gc_precharge_compare(
    pcc_test_plan(Some(8L), "aaaa"),
    pcc_test_plan(Some(8L), "aaaa"),
  )
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
  assert_eq(check.expected_sites, 1)
  assert_eq(check.actual_sites, 1)
}

///|
test "gc precharge: a cost difference is reported" {
  let check = gc_precharge_compare(
    pcc_test_plan(Some(8L), "aaaa"),
    pcc_test_plan(Some(9L), "bbbb"),
  )
  assert_eq(check.status, "mismatch")
  let fields = check.mismatches.map(fn(item) { item.field })
  assert_true(fields.contains("sites[0].cost"))
  assert_true(fields.contains("precharge_total"))
  assert_true(fields.contains("plan_sha256"))
}

///|
test "gc precharge: a site-count difference is reported" {
  let expected = pcc_test_plan(None, "aaaa")
  let shortened : GcPrechargePlan = {
    schema_version: GC_PRECHARGE_PLAN_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: GC_COST_V2_MODEL_ID,
    cost_model_sha256: "2222222222222222222222222222222222222222222222222222222222222222",
    module_sha256: "1111111111111111111111111111111111111111111111111111111111111111",
    status: "precharge-deferred",
    body_count: 1,
    instruction_count: 0,
    precharge_sites: 0,
    runtime_sites: 0,
    precharge_total: None,
    sites: [],
    plan_sha256: "bbbb",
  }
  let check = gc_precharge_compare(expected, shortened)
  assert_eq(check.status, "mismatch")
  let fields = check.mismatches.map(fn(item) { item.field })
  assert_true(fields.contains("sites.length"))
  assert_true(fields.contains("instruction_count"))
}
