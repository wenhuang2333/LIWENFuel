///|
/// LFS-2 Trap 分类与跨引擎一致性测试（Doc 02 §3.2、Doc 08 §2.2）。

///|
test "classify v2: every G_STATUS maps to its dimension" {
  assert_eq(@engine.classify_status_v2(false, None).name(), "completed")
  assert_eq(@engine.classify_status_v2(true, Some(0)).name(), "guest_trap")
  assert_eq(@engine.classify_status_v2(true, Some(1)).name(), "fuel_exhausted")
  assert_eq(
    @engine.classify_status_v2(true, Some(2)).name(),
    "stack_depth_exceeded",
  )
  assert_eq(
    @engine.classify_status_v2(true, Some(3)).name(),
    "memory_quota_exceeded",
  )
  assert_eq(
    @engine.classify_status_v2(true, Some(4)).name(),
    "table_quota_exceeded",
  )
  assert_eq(
    @engine.classify_status_v2(true, Some(5)).name(),
    "policy_violation_trap",
  )
  assert_eq(@engine.classify_status_v2(true, None).name(), "unclassified_trap")
  assert_eq(
    @engine.classify_status_v2(true, Some(9)).name(),
    "unclassified_trap",
  )
}

///|
test "classify v2: status constants match the ABI table" {
  assert_eq(@engine.STATUS_OK, 0)
  assert_eq(@engine.STATUS_FUEL_EXHAUSTED, 1)
  assert_eq(@engine.STATUS_STACK_EXCEEDED, 2)
  assert_eq(@engine.STATUS_MEMORY_QUOTA, 3)
  assert_eq(@engine.STATUS_TABLE_QUOTA, 4)
  assert_eq(@engine.STATUS_POLICY_TRAP, 5)
}

///|
test "classify v2: only Completed is reusable and legacy projection stays honest" {
  assert_false(@engine.CallClassV2::Completed.must_discard())
  assert_true(@engine.CallClassV2::StackDepthExceeded.must_discard())
  assert_true(@engine.CallClassV2::PolicyViolationTrap.must_discard())
  assert_eq(
    @engine.CallClassV2::FuelExhausted.to_call_class().name(),
    "fuel_exhausted",
  )
  assert_eq(
    @engine.CallClassV2::StackDepthExceeded.to_call_class().name(),
    "unclassified_trap",
  )
}

///|
/// 构造一台引擎的观测。
fn obs(
  engine : String,
  ret : Int64,
  fuel : Int64,
  stack : Int32,
  quota : Int32,
  trace : Int64,
) -> @engine.EngineObservation {
  {
    engine,
    return_bits: [ret],
    fuel_used: Some(fuel),
    stack_cutoff_status: Some(stack),
    quota_status: Some(quota),
    trace_hash: Some(trace),
  }
}

///|
test "conformance v2: identical engines agree on all five dimensions" {
  let a = obs("v8", 0x7FC00000L, 120L, 2, 3, 0x1234L)
  let b = obs("wasmoon", 0x7FC00000L, 120L, 2, 3, 0x1234L)
  let report = @engine.compare_observations([a, b])
  assert_eq(report.checks.length(), 5)
  assert_true(report.all_agree)
  assert_eq(@engine.disagreements(report).length(), 0)
}

///|
test "conformance v2: NaN bit or fuel mismatch is reported" {
  let a = obs("v8", 0x7FC00000L, 120L, 2, 3, 0x1234L)
  let b = obs("wasmoon", 0x7FC00001L, 121L, 2, 3, 0x1234L)
  let report = @engine.compare_observations([a, b])
  assert_false(report.all_agree)
  let bad = @engine.disagreements(report)
  assert_eq(bad.length(), 2)
  assert_eq(bad[0].dimension, "return_value")
  assert_eq(bad[1].dimension, "fuel_ledger")
}

///|
test "conformance v2: missing dimensions are not treated as disagreement" {
  let a = @engine.EngineObservation::{
    engine: "v8",
    return_bits: [1L],
    fuel_used: Some(10L),
    stack_cutoff_status: None,
    quota_status: None,
    trace_hash: None,
  }
  let b = @engine.EngineObservation::{
    engine: "wasm5",
    return_bits: [1L],
    fuel_used: Some(10L),
    stack_cutoff_status: None,
    quota_status: None,
    trace_hash: None,
  }
  let report = @engine.compare_observations([a, b])
  assert_true(report.all_agree)
  // 栈深 / 配额 / trace 维度数据不足，标记为不可比而不是分歧。
  assert_false(report.checks[2].comparable)
  assert_false(report.checks[3].comparable)
  assert_false(report.checks[4].comparable)
}

///|
test "conformance v2: a single engine never claims agreement" {
  let a = obs("v8", 1L, 1L, 2, 3, 1L)
  let report = @engine.compare_observations([a])
  assert_false(report.all_agree)
}

///|
test "conformance v2: zero comparable dimensions never claim agreement" {
  let a = @engine.EngineObservation::{
    engine: "v8",
    return_bits: [],
    fuel_used: None,
    stack_cutoff_status: None,
    quota_status: None,
    trace_hash: None,
  }
  let b = @engine.EngineObservation::{
    engine: "wasm5",
    return_bits: [],
    fuel_used: None,
    stack_cutoff_status: None,
    quota_status: None,
    trace_hash: None,
  }
  let report = @engine.compare_observations([a, b])
  assert_false(report.all_agree)
}
