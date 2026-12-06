///|
/// GC C4 运行期差分的单元测试：形状、静态成本、评估规则与报告摘要。
///
/// 这些测试不执行引擎；引擎观测由 CLI 契约脚本在 V8 与 wasm5 上产生。

///|
fn gc4_test_uleb(n : Int) -> Bytes {
  if n >= 128 {
    abort("gc4_test_uleb only supports small values")
  }
  Bytes::from_array([n.to_byte()])
}

///|
/// 最小模块：`() -> i32` 类型、`function_count` 个函数、导出的 `run`。
fn gc4_test_module(body : Bytes, function_count : Int, export_index : Int) -> Bytes {
  let funcs = if function_count == 1 {
    b"\x01\x00"
  } else {
    b"\x02\x00\x00"
  }
  let exports = b"\x01\x03\x72\x75\x6e\x00" + gc4_test_uleb(export_index)
  let code_payload = b"\x01" + gc4_test_uleb(body.length()) + body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x05\x01\x60\x00\x01\x7f" +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// 一个 `ref.test func` 站点，返回 i32。
fn gc4_test_one_cast() -> Bytes {
  gc4_test_module(b"\x00\xd0\x70\xfb\x14\x70\x0b", 1, 0)
}

///|
/// 四个站点，覆盖两条指令 × 两种堆类型，返回 i32。
fn gc4_test_four_casts() -> Bytes {
  gc4_test_module(
    b"\x00\xd0\x70\xfb\x14\x70\x1a\xd0\x70\xfb\x15\x70\x1a" +
    b"\xd0\x6f\xfb\x16\x6f\x1a\xd0\x6f\xfb\x17\x6f\x1a\x41\x00\x0b",
    1,
    0,
  )
}

///|
/// 两个函数体：body 0 也含站点，被调的是 body 1。
fn gc4_test_two_bodies() -> Bytes {
  let body0 = b"\x00\xd0\x70\xfb\x14\x70\x0b"
  let body1 = b"\x00\xd0\x70\xfb\x14\x70\x1a\x41\x00\x0b"
  let code_payload = b"\x02" +
    gc4_test_uleb(body0.length()) + body0 +
    gc4_test_uleb(body1.length()) + body1
  let funcs = b"\x02\x00\x00"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x01"
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x05\x01\x60\x00\x01\x7f" +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// 含 `if` 的控制流模块。
fn gc4_test_if_module() -> Bytes {
  gc4_test_module(
    b"\x00\x41\x01\x04\x40\xd0\x70\xfb\x14\x70\x1a\x0b\x41\x00\x0b",
    1,
    0,
  )
}

///|
/// 含 `call` 的控制流模块（只用于形状分析，不执行）。
fn gc4_test_call_module() -> Bytes {
  gc4_test_module(b"\x00\x41\x00\x10\x00\x1a\x41\x00\x0b", 1, 0)
}

///|
fn gc4_test_shape_error(bytes : Bytes, name : String) -> String? {
  try {
    let _ = @gcprofile.gc_run_shape(bytes, name)
    None
  } catch {
    e => Some(e.describe())
  } noraise {
    value => value
  }
}

///|
fn gc4_test_v8() -> @gcprofile.GcRunComparability {
  { semantics: true, ledger: true, trap_class: true }
}

///|
fn gc4_test_wasm5() -> @gcprofile.GcRunComparability {
  { semantics: true, ledger: false, trap_class: false }
}

///|
test "gc c4: flat shape carries the invoked body charge" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  assert_eq(shape.shape, "flat")
  assert_eq(shape.export_name, "run")
  assert_eq(shape.func_index, 0)
  assert_eq(shape.body_index, 0)
  assert_eq(shape.body_count, 1)
  assert_eq(shape.site_count, 1)
  assert_eq(shape.static_cost_total, 2L)
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound_kind, "static-cost-total")
  assert_eq(shape.bound, 2L)
  assert_eq(shape.control_flow_opcodes.length(), 0)
}

///|
test "gc c4: four sites total eight" {
  let shape = @gcprofile.gc_run_shape(gc4_test_four_casts(), "run")
  assert_eq(shape.shape, "flat")
  assert_eq(shape.site_count, 4)
  assert_eq(shape.static_cost_total, 8L)
  assert_eq(shape.expected_charge, 8L)
}

///|
test "gc c4: expected charge is per invoked body" {
  let shape = @gcprofile.gc_run_shape(gc4_test_two_bodies(), "run")
  assert_eq(shape.shape, "flat")
  assert_eq(shape.body_count, 2)
  assert_eq(shape.site_count, 2)
  assert_eq(shape.static_cost_total, 4L)
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c4: if marks control flow" {
  let shape = @gcprofile.gc_run_shape(gc4_test_if_module(), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.site_count, 1)
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound_kind, "none")
  assert_eq(shape.bound, 0L)
  assert_eq(shape.control_flow_opcodes.length(), 1)
  assert_eq(shape.control_flow_opcodes[0], 0x04)
}

///|
test "gc c4: call marks control flow" {
  let shape = @gcprofile.gc_run_shape(gc4_test_call_module(), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.control_flow_opcodes.length(), 1)
  assert_eq(shape.control_flow_opcodes[0], 0x10)
}

///|
test "gc c4: missing export is rejected" {
  let err = gc4_test_shape_error(gc4_test_one_cast(), "absent")
  match err {
    Some(message) =>
      assert_true(message.contains("LF-E002") && message.contains("export not found"))
    None => abort("expected an export rejection")
  }
}

///|
test "gc c4: completed run charged equals the straight-line charge" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile.gc_run_side_completed("0")
  let metered = @gcprofile.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999998",
  )
  let report = @gcprofile.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "passed")
  assert_eq(report.mismatches.length(), 0)
  assert_eq(report.precharge_on_trap, None)
  assert_eq(report.metered.charged_text(), "2")
}

///|
test "gc c4: result mismatch fails" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile.gc_run_side_completed("0")
  let metered = @gcprofile.gc_run_side_completed_with_ledger(
    "1", "100000000", "99999998",
  )
  let report = @gcprofile.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("semantics mismatch"))
}

///|
test "gc c4: wrong completed charge fails" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile.gc_run_side_completed("0")
  let metered = @gcprofile.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999996",
  )
  let report = @gcprofile.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("straight-line static charge"))
}

///|
test "gc c4: guest trap records precharge" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile.gc_run_side_trap(
    "unclassified_trap", "null", "null", "null",
  )
  let metered = @gcprofile.gc_run_side_trap(
    "guest_trap", "0", "100000000", "99999998",
  )
  let report = @gcprofile.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "passed")
  assert_eq(report.precharge_on_trap, Some(true))
}

///|
test "gc c4: guest trap before any charge is reported without precharge" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile.gc_run_side_trap(
    "unclassified_trap", "null", "null", "null",
  )
  let metered = @gcprofile.gc_run_side_trap(
    "guest_trap", "0", "100000000", "100000000",
  )
  let report = @gcprofile.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "passed")
  assert_eq(report.precharge_on_trap, Some(false))
}

///|
test "gc c4: budget below the static charge is an expected difference" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile.gc_run_side_completed("0")
  let metered = @gcprofile.gc_run_side_trap(
    "fuel_exhausted", "1", "1", "-1",
  )
  let report = @gcprofile.gc_run_assess(
    shape, 1L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "expected-difference")
  assert_eq(report.mismatches.length(), 0)
  assert_true(report.expected_differences[0].contains("below the straight-line"))
}

///|
test "gc c4: exhaustion above the static charge fails" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile.gc_run_side_completed("0")
  let metered = @gcprofile.gc_run_side_trap(
    "fuel_exhausted", "1", "100000000", "99999998",
  )
  let report = @gcprofile.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("covers the straight-line"))
}

///|
test "gc c4: control-flow exhaustion is not attributed to the budget" {
  let shape = @gcprofile.gc_run_shape(gc4_test_if_module(), "run")
  let original = @gcprofile.gc_run_side_completed("0")
  let metered = @gcprofile.gc_run_side_trap(
    "fuel_exhausted", "1", "100000000", "99999998",
  )
  let report = @gcprofile.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "expected-difference")
  assert_true(report.expected_differences[0].contains("not attributable"))
}

///|
test "gc c4: wasm5 compares semantics only" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile.gc_run_side_completed("0")
  let metered = @gcprofile.gc_run_side_completed("0")
  let report = @gcprofile.gc_run_assess(
    shape, 100000000L, "wasm5", "test", original, metered, gc4_test_wasm5(),
  )
  assert_eq(report.assessment, "passed")
  assert_true(!report.comparable_ledger)
  assert_true(!report.comparable_trap_class)
  assert_eq(report.precharge_on_trap, None)
}

///|
test "gc c4: not executed is reported" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile.gc_run_side_completed("0")
  let metered = @gcprofile.gc_run_side_not_executed("engine not configured")
  let report = @gcprofile.gc_run_assess(
    shape, 100000000L, "wasm5", "test", original, metered, gc4_test_wasm5(),
  )
  assert_eq(report.assessment, "not-executed")
  assert_true(report.mismatches[0].contains("engine not configured"))
}

///|
test "gc c4: unclassified metered trap fails" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile.gc_run_side_trap(
    "unclassified_trap", "null", "null", "null",
  )
  let metered = @gcprofile.gc_run_side_trap(
    "unclassified_trap", "null", "null", "null",
  )
  let report = @gcprofile.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("could not be classified"))
}

///|
test "gc c4: report digest binds the canonical text" {
  let shape = @gcprofile.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile.gc_run_side_completed("0")
  let metered = @gcprofile.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999998",
  )
  let engine = @gcprofile.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  let engines : Array[@gcprofile.GcRunEngineReport] = [engine]
  let incomparable : Array[@gcprofile.GcRunIncomparable] = []
  let report = @gcprofile.gc_run_report_build(
    shape,
    [],
    100000000L,
    false,
    "aa",
    "bb",
    "aa",
    true,
    "verified",
    engines,
    incomparable,
  )
  assert_eq(report.status, "passed")
  assert_eq(report.run_sha256.length(), 64)
  assert_eq(
    report.run_sha256,
    @cert.sha256_hex(@utf8.encode(report.canonical())),
  )
  let json = report.to_json()
  assert_true(json.contains("\"run_sha256\""))
  assert_true(json.contains("\"precharge_on_trap\": null"))
}
