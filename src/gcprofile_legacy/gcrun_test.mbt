///|
/// GC C4 运行期差分的单元测试：形状、静态成本、评估规则与报告摘要。
///
/// 这些测试不执行引擎；引擎观测由 CLI 契约脚本在 V8 与 wasm5 上产生。

///|
fn gc4_test_uleb(n : Int) -> Bytes {
  let out : Array[Byte] = []
  let mut value = n
  while value >= 128 {
    out.push(((value % 128) + 128).to_byte())
    value = value / 128
  }
  out.push(value.to_byte())
  Bytes::from_array(out)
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
/// 一个 i32 参数的测试模块：`run(i32) -> i32`，单函数体。
fn gc12_test_i32_param_module(body : Bytes) -> Bytes {
  let funcs = b"\x01\x00"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x01" + gc4_test_uleb(body.length()) + body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x06\x01\x60\x01\x7f\x01\x7f" +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// 一个 i64 参数的测试模块：`run(i64) -> i32`，单函数体。
fn gc12_test_i64_param_module(body : Bytes) -> Bytes {
  let funcs = b"\x01\x00"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x01" + gc4_test_uleb(body.length()) + body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x06\x01\x60\x01\x7e\x01\x7f" +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// 两个函数体的测试模块：`run` 调用一个单 i32 参数、i32 结果的函数体。
/// `root_has_param` 控制 `run` 是否带一个 i32 参数；`helper_export` 控制
/// 辅助函数是否额外导出。
fn gc13_test_module(
  root_body : Bytes,
  helper_body : Bytes,
  root_has_param : Bool,
  helper_export : Bool,
) -> Bytes {
  let root_type = if root_has_param {
    b"\x60\x01\x7f\x01\x7f"
  } else {
    b"\x60\x00\x01\x7f"
  }
  let types = b"\x02" + root_type + b"\x60\x01\x7f\x01\x7f"
  let funcs = b"\x02\x00\x01"
  let exports = if helper_export {
    b"\x02" +
    b"\x03\x72\x75\x6e\x00\x00" +
    b"\x06\x68\x65\x6c\x70\x65\x72\x00\x01"
  } else {
    b"\x01\x03\x72\x75\x6e\x00\x00"
  }
  let code_payload = b"\x02" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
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
    let _ = @gcprofile_legacy.gc_run_shape(bytes, name)
    None
  } catch {
    e => Some(e.describe())
  } noraise {
    value => value
  }
}

///|
fn gc4_test_v8() -> @gcprofile_legacy.GcRunComparability {
  { semantics: true, ledger: true, trap_class: true }
}

///|
fn gc4_test_wasm5() -> @gcprofile_legacy.GcRunComparability {
  { semantics: true, ledger: false, trap_class: false }
}

///|
test "gc c4: flat shape carries the invoked body charge" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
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
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_four_casts(), "run")
  assert_eq(shape.shape, "flat")
  assert_eq(shape.site_count, 4)
  assert_eq(shape.static_cost_total, 8L)
  assert_eq(shape.expected_charge, 8L)
}

///|
test "gc c4: expected charge is per invoked body" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_two_bodies(), "run")
  assert_eq(shape.shape, "flat")
  assert_eq(shape.body_count, 2)
  assert_eq(shape.site_count, 2)
  assert_eq(shape.static_cost_total, 4L)
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c6: if takes the branch upper bound" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_if_module(), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "acyclic-branches")
  assert_eq(shape.site_count, 1)
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound_kind, "branch-upper-bound")
  assert_eq(shape.bound, 2L)
  assert_eq(shape.reachable_body_count, 1)
  assert_eq(shape.reachable_site_count, 1)
  assert_eq(shape.call_edge_count, 0)
  assert_eq(shape.max_body_executions, 1L)
  assert_eq(shape.control_flow_opcodes.length(), 1)
  assert_eq(shape.control_flow_opcodes[0], 0x04)
}

///|
test "gc c4: call marks control flow" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_call_module(), "run")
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
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999998",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "passed")
  assert_eq(report.mismatches.length(), 0)
  assert_eq(report.precharge_on_trap, None)
  assert_eq(report.metered.charged_text(), "2")
}

///|
test "gc c4: result mismatch fails" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "1", "100000000", "99999998",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("semantics mismatch"))
}

///|
test "gc c4: printed mismatch fails independently of result" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_observed(
    "completed", false, "0", "one\n", "0", "100000000", "99999998", "",
  )
  let metered = @gcprofile_legacy.gc_run_side_observed(
    "completed", false, "0", "two\n", "0", "100000000", "99999998", "",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("semantics mismatch"))
  assert_true(report.mismatches[0].contains("printed=one"))
  assert_true(report.mismatches[0].contains("printed=two"))
}

///|
test "gc c4: wrong completed charge fails" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999996",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("static charge"))
}

///|
test "gc c4: guest trap records precharge" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_trap(
    "unclassified_trap", "null", "null", "null",
  )
  let metered = @gcprofile_legacy.gc_run_side_trap(
    "guest_trap", "0", "100000000", "99999998",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "passed")
  assert_eq(report.precharge_on_trap, Some(true))
}

///|
test "gc c4: guest trap before any charge is reported without precharge" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_trap(
    "unclassified_trap", "null", "null", "null",
  )
  let metered = @gcprofile_legacy.gc_run_side_trap(
    "guest_trap", "0", "100000000", "100000000",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "passed")
  assert_eq(report.precharge_on_trap, Some(false))
}

///|
test "gc c4: budget below the static charge is an expected difference" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_trap(
    "fuel_exhausted", "1", "1", "-1",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 1L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "expected-difference")
  assert_eq(report.mismatches.length(), 0)
  assert_true(report.expected_differences[0].contains("below the static charge"))
}

///|
test "gc c4: exhaustion above the static charge fails" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_trap(
    "fuel_exhausted", "1", "100000000", "99999998",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("covers the static charge"))
}

///|
test "gc c4: control-flow exhaustion is not attributed to the budget" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_call_module(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_trap(
    "fuel_exhausted", "1", "100000000", "99999998",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "expected-difference")
  assert_true(report.expected_differences[0].contains("not attributable"))
}

///|
test "gc c4: wasm5 compares semantics only" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed("0")
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "wasm5", "test", original, metered, gc4_test_wasm5(),
  )
  assert_eq(report.assessment, "passed")
  assert_true(!report.comparable_ledger)
  assert_true(!report.comparable_trap_class)
  assert_eq(report.precharge_on_trap, None)
}

///|
test "gc c4: not executed is reported" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_not_executed("engine not configured")
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "wasm5", "test", original, metered, gc4_test_wasm5(),
  )
  assert_eq(report.assessment, "not-executed")
  assert_true(report.mismatches[0].contains("engine not configured"))
}

///|
test "gc c4: unclassified metered trap fails" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_trap(
    "unclassified_trap", "null", "null", "null",
  )
  let metered = @gcprofile_legacy.gc_run_side_trap(
    "unclassified_trap", "null", "null", "null",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("could not be classified"))
}

///|
test "gc c4: report digest binds the canonical text" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_one_cast(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999998",
  )
  let engine = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  let engines : Array[@gcprofile_legacy.GcRunEngineReport] = [engine]
  let incomparable : Array[@gcprofile_legacy.GcRunIncomparable] = []
  let report = @gcprofile_legacy.gc_run_report_build(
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

///|
/// 多函数体模块：全部函数共享 `() -> i32` 类型，导出指定的函数。
fn gc5_test_multi_module(bodies : Array[Bytes], export_index : Int) -> Bytes {
  let mut funcs = Bytes::from_array([bodies.length().to_byte()])
  for _ in bodies {
    funcs = funcs + b"\x00"
  }
  let exports = b"\x01\x03\x72\x75\x6e\x00" + gc4_test_uleb(export_index)
  let mut code_payload = Bytes::from_array([bodies.length().to_byte()])
  for body in bodies {
    code_payload = code_payload + gc4_test_uleb(body.length()) + body
  }
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x05\x01\x60\x00\x01\x7f" +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// 根函数调用另一个直线函数体。
fn gc5_test_call_chain() -> Bytes {
  gc5_test_multi_module(
    [
      b"\x00\xd0\x70\xfb\x14\x70\x1a\x10\x01\x1a\x41\x00\x0b",
      b"\x00\xd0\x70\xfb\x14\x70\x0b",
    ],
    0,
  )
}

///|
/// 两个调用者共享同一个被调函数体：被调体执行两次。
fn gc5_test_shared_callee() -> Bytes {
  gc5_test_multi_module(
    [
      b"\x00\x10\x01\x1a\x10\x02\x1a\x41\x00\x0b",
      b"\x00\xd0\x70\xfb\x14\x70\x1a\x10\x03\x1a\x41\x00\x0b",
      b"\x00\xd0\x70\xfb\x14\x70\x1a\x10\x03\x1a\x41\x00\x0b",
      b"\x00\xd0\x70\xfb\x14\x70\x0b",
    ],
    0,
  )
}

///|
/// 两个函数互相直接调用，形成环。
fn gc5_test_call_cycle() -> Bytes {
  gc5_test_multi_module(
    [
      b"\x00\x10\x01\x1a\x41\x00\x0b",
      b"\x00\x10\x00\x1a\x41\x00\x0b",
    ],
    0,
  )
}

///|
/// 根调用导入函数：模块含一个 `env.f` 导入，导出定义函数 0（导入索引 1）。
fn gc5_test_import_call() -> Bytes {
  let imports = b"\x01\x03\x65\x6e\x76\x01\x66\x00\x00"
  let funcs = b"\x01\x00"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x01"
  let body = b"\x00\x10\x00\x1a\x41\x00\x0b"
  let code_payload = b"\x01" + gc4_test_uleb(body.length()) + body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x05\x01\x60\x00\x01\x7f" +
  b"\x02" + gc4_test_uleb(imports.length()) + imports +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c5: direct call chain carries a reachable bound" {
  let shape = @gcprofile_legacy.gc_run_shape(gc5_test_call_chain(), "run")
  assert_eq(shape.shape, "call-graph")
  assert_eq(shape.shape_reason, "acyclic-calls")
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.reachable_site_count, 2)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.max_body_executions, 1L)
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound_kind, "reachable-call-cost")
  assert_eq(shape.bound, 4L)
  assert_eq(shape.static_cost_total, 4L)
}

///|
test "gc c5: shared callee executes once per incoming call edge" {
  let shape = @gcprofile_legacy.gc_run_shape(gc5_test_shared_callee(), "run")
  assert_eq(shape.shape, "call-graph")
  assert_eq(shape.reachable_body_count, 4)
  assert_eq(shape.reachable_site_count, 3)
  assert_eq(shape.call_edge_count, 4)
  assert_eq(shape.max_body_executions, 2L)
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.static_cost_total, 6L)
}

///|
test "gc c5: direct call cycle has no bound" {
  let shape = @gcprofile_legacy.gc_run_shape(gc5_test_call_cycle(), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "call-cycle")
  assert_eq(shape.bound_kind, "none")
  assert_eq(shape.bound, 0L)
  assert_eq(shape.reachable_body_count, 0)
}

///|
test "gc c5: imported call has no bound" {
  let shape = @gcprofile_legacy.gc_run_shape(gc5_test_import_call(), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "import-call")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c5: unreachable branch does not disqualify a reachable call chain" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc5_test_multi_module(
      [
        b"\x00\x10\x01\x1a\x41\x00\x0b",
        b"\x00\xd0\x70\xfb\x14\x70\x0b",
        b"\x00\x41\x01\x04\x40\xd0\x70\xfb\x14\x70\x1a\x0b\x41\x00\x0b",
      ],
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "call-graph")
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.bound, 2L)
}

///|
test "gc c5: completed charge must equal the reachable call bound" {
  let shape = @gcprofile_legacy.gc_run_shape(gc5_test_call_chain(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999996",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "passed")
  assert_eq(report.metered.charged_text(), "4")
}

///|
test "gc c5: report carries the shape reason and reachable counts" {
  let shape = @gcprofile_legacy.gc_run_shape(gc5_test_call_chain(), "run")
  assert_eq(shape.shape, "call-graph")
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.call_edge_count, 1)
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999996",
  )
  let engine = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  let engines : Array[@gcprofile_legacy.GcRunEngineReport] = [engine]
  let incomparable : Array[@gcprofile_legacy.GcRunIncomparable] = []
  let report = @gcprofile_legacy.gc_run_report_build(
    shape, [], 100000000L, false, "aa", "bb", "aa", true, "verified",
    engines, incomparable,
  )
  assert_eq(report.schema_version, "gc-run-report-v2")
  assert_eq(report.shape_reason, "acyclic-calls")
  assert_eq(report.reachable_body_count, 2)
  assert_true(report.canonical().contains("shape|call-graph|acyclic-calls"))
  assert_true(report.canonical().contains("reachable|2|2|1|1"))
  let json = report.to_json()
  assert_true(json.contains("\"shape_reason\": \"acyclic-calls\""))
  assert_true(json.contains("\"call_edge_count\": 1"))
}

///|
/// `if`/`else` 两支各一个站点。
fn gc6_test_if_else_module() -> Bytes {
  gc4_test_module(
    b"\x00\x41\x01\x04\x40\xd0\x70\xfb\x14\x70\x1a\x05" +
    b"\xd0\x70\xfb\x14\x70\x1a\x0b\x41\x00\x0b",
    1,
    0,
  )
}

///|
/// `block` 内一个站点。
fn gc6_test_block_module() -> Bytes {
  gc4_test_module(
    b"\x00\x02\x40\xd0\x70\xfb\x14\x70\x1a\x0b\x41\x00\x0b",
    1,
    0,
  )
}

///|
/// `loop` 内一个站点，没有回边。
fn gc6_test_loop_once_module() -> Bytes {
  gc4_test_module(
    b"\x00\x03\x40\xd0\x70\xfb\x14\x70\x1a\x0b\x41\x00\x0b",
    1,
    0,
  )
}

///|
/// `loop` 内 `br_if` 回边：条件为假时只执行一次，但形状不再成立。
fn gc6_test_loop_edge_module() -> Bytes {
  gc4_test_module(
    b"\x00\x03\x40\xd0\x70\xfb\x14\x70\x1a\x41\x00\x0d\x00\x0b" +
    b"\x41\x00\x0b",
    1,
    0,
  )
}

///|
/// 根函数的 `if` 一支含一个站点并调用第二个函数体。
fn gc6_test_branch_call_module() -> Bytes {
  gc5_test_multi_module(
    [
      b"\x00\x41\x01\x04\x40\xd0\x70\xfb\x14\x70\x1a\x10\x01\x1a" +
      b"\x0b\x41\x00\x0b",
      b"\x00\xd0\x70\xfb\x14\x70\x0b",
    ],
    0,
  )
}

///|
/// 含 `call_indirect` 的模块（只用于形状分析，不执行）。
fn gc6_test_indirect_module() -> Bytes {
  let body = b"\x00\x41\x00\x11\x00\x00\x0b"
  let code_payload = b"\x01" + gc4_test_uleb(body.length()) + body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x05\x01\x60\x00\x01\x7f" +
  b"\x03\x02\x01\x00" +
  b"\x04\x04\x01\x70\x00\x01" +
  b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00" +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c6: if/else bound is the heavier arm" {
  let shape = @gcprofile_legacy.gc_run_shape(gc6_test_if_else_module(), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "acyclic-branches")
  assert_eq(shape.site_count, 2)
  assert_eq(shape.static_cost_total, 4L)
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound_kind, "branch-upper-bound")
  assert_eq(shape.bound, 2L)
  assert_eq(shape.reachable_body_count, 1)
  assert_eq(shape.reachable_site_count, 2)
  assert_eq(shape.call_edge_count, 0)
  assert_eq(shape.max_body_executions, 1L)
}

///|
test "gc c6: block and loop without a back edge are bounded" {
  let block_shape = @gcprofile_legacy.gc_run_shape(gc6_test_block_module(), "run")
  assert_eq(block_shape.shape, "branch-graph")
  assert_eq(block_shape.bound, 2L)
  assert_eq(block_shape.control_flow_opcodes[0], 0x02)
  let loop_shape = @gcprofile_legacy.gc_run_shape(gc6_test_loop_once_module(), "run")
  assert_eq(loop_shape.shape, "branch-graph")
  assert_eq(loop_shape.shape_reason, "acyclic-branches")
  assert_eq(loop_shape.bound, 2L)
  assert_eq(loop_shape.control_flow_opcodes[0], 0x03)
}

///|
test "gc c6: loop back edge has no bound" {
  let shape = @gcprofile_legacy.gc_run_shape(gc6_test_loop_edge_module(), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
  assert_eq(shape.bound, 0L)
  assert_eq(shape.reachable_body_count, 0)
}

///|
test "gc c6: indirect call has no bound" {
  let shape = @gcprofile_legacy.gc_run_shape(gc6_test_indirect_module(), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "indirect-call")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c6: branch plus direct call weighs each body" {
  let shape = @gcprofile_legacy.gc_run_shape(gc6_test_branch_call_module(), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.reachable_site_count, 2)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.max_body_executions, 1L)
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound_kind, "branch-upper-bound")
  assert_eq(shape.bound, 4L)
}

///|
test "gc c6: completed charge above the branch upper bound fails" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_if_module(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999996",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("branch upper bound"))
}

///|
test "gc c6: completed charge below the branch upper bound passes" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_if_module(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "0", "100000000", "100000000",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "passed")
  assert_eq(report.mismatches.length(), 0)
}

///|
test "gc c6: branch exhaustion below the upper bound is an expected difference" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_if_module(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_trap(
    "fuel_exhausted", "1", "1", "-1",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 1L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "expected-difference")
  assert_true(report.expected_differences[0].contains("below the static charge"))
}

///|
test "gc c6: branch exhaustion above the upper bound fails" {
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_if_module(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_trap(
    "fuel_exhausted", "1", "100000000", "99999998",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("covers the static charge"))
}

///|
test "gc c6: report carries branch shape reason and reachable counts" {
  let shape = @gcprofile_legacy.gc_run_shape(gc6_test_if_else_module(), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999998",
  )
  let engine = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  let engines : Array[@gcprofile_legacy.GcRunEngineReport] = [engine]
  let incomparable : Array[@gcprofile_legacy.GcRunIncomparable] = []
  let report = @gcprofile_legacy.gc_run_report_build(
    shape, [], 100000000L, false, "aa", "bb", "aa", true, "verified",
    engines, incomparable,
  )
  assert_eq(report.schema_version, "gc-run-report-v2")
  assert_eq(report.shape_reason, "acyclic-branches")
  assert_eq(report.reachable_body_count, 1)
  assert_eq(report.reachable_site_count, 2)
  assert_eq(report.call_edge_count, 0)
  assert_true(report.canonical().contains("shape|branch-graph|acyclic-branches"))
  assert_true(report.canonical().contains("reachable|1|2|0|1"))
  let json = report.to_json()
  assert_true(json.contains("\"shape_reason\": \"acyclic-branches\""))
  assert_true(json.contains("\"reachable_site_count\": 2"))
}

///|
/// 一个 `ref.test func` + `drop` 站点。
fn gc7_test_site() -> Bytes {
  b"\xd0\x70\xfb\x14\x70\x1a"
}

///|
/// 规范递减循环：局部 0 从 `count` 递减到 0。
fn gc7_test_countdown_body(count : Int) -> Bytes {
  b"\x01\x01\x7f" +
  b"\x41" + gc4_test_uleb(count) + b"\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
fn gc7_test_countdown_module(count : Int) -> Bytes {
  gc4_test_module(gc7_test_countdown_body(count), 1, 0)
}

///|
/// 循环体里多写一次计数器：形状不可界。
fn gc7_test_countdown_extra_write_module() -> Bytes {
  gc4_test_module(
    b"\x01\x01\x7f" +
    b"\x41\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() + b"\x41\x05\x21\x00" +
    b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b",
    1,
    0,
  )
}

///|
/// 循环体里直接调用另一个函数体：循环上界不成立。
fn gc7_test_countdown_call_module() -> Bytes {
  gc5_test_multi_module(
    [
      b"\x01\x01\x7f" +
      b"\x41\x02\x21\x00" +
      b"\x03\x40" + gc7_test_site() + b"\x10\x01\x1a" +
      b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
      b"\x0b\x41\x00\x0b",
      b"\x00" + gc7_test_site() + b"\x0b",
    ],
    0,
  )
}

///|
/// 两层有界循环：外层 2 次、内层 2 次，单个站点每次成本 2。
fn gc7_test_nested_countdown_module() -> Bytes {
  gc4_test_module(
    b"\x01\x02\x7f" +
    b"\x41\x02\x21\x00" +
    b"\x03\x40" +
    b"\x41\x02\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x01\x6b\x22\x01\x0d\x00" +
    b"\x0b" +
    b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b",
    1,
    0,
  )
}

///|
test "gc c7: countdown loop multiplies the site bound" {
  let shape = @gcprofile_legacy.gc_run_shape(gc7_test_countdown_module(3), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.body_count, 1)
  assert_eq(shape.site_count, 1)
  assert_eq(shape.static_cost_total, 2L)
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound_kind, "branch-upper-bound")
  assert_eq(shape.bound, 6L)
  assert_eq(shape.reachable_body_count, 1)
  assert_eq(shape.reachable_site_count, 1)
  assert_eq(shape.call_edge_count, 0)
  assert_eq(shape.max_body_executions, 1L)
  assert_eq(shape.control_flow_opcodes[0], 0x03)
  assert_eq(shape.control_flow_opcodes[1], 0x0D)
}

///|
test "gc c7: one-trip countdown loop is still bounded" {
  let shape = @gcprofile_legacy.gc_run_shape(gc7_test_countdown_module(1), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound, 2L)
}

///|
test "gc c7: nested countdown loops multiply" {
  let shape = @gcprofile_legacy.gc_run_shape(gc7_test_nested_countdown_module(), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.site_count, 1)
  assert_eq(shape.static_cost_total, 2L)
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.reachable_site_count, 1)
}

///|
test "gc c7: zero-trip initializer is rejected" {
  let shape = @gcprofile_legacy.gc_run_shape(gc7_test_countdown_module(0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
  assert_eq(shape.bound, 0L)
  assert_eq(shape.reachable_body_count, 0)
}

///|
test "gc c7: additional counter write is rejected" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc7_test_countdown_extra_write_module(), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c10: direct call inside a loop is weighted by the trip count" {
  let shape = @gcprofile_legacy.gc_run_shape(gc7_test_countdown_call_module(), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.static_cost_total, 4L)
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound_kind, "branch-upper-bound")
  assert_eq(shape.bound, 8L)
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.reachable_site_count, 2)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.max_body_executions, 2L)
}

///|
test "gc c7: completed charge above the loop bound fails" {
  let shape = @gcprofile_legacy.gc_run_shape(gc7_test_countdown_module(1), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999996",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("branch upper bound"))
}

///|
test "gc c7: completed charge below the loop bound passes" {
  let shape = @gcprofile_legacy.gc_run_shape(gc7_test_countdown_module(3), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999996",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "passed")
  assert_eq(report.mismatches.length(), 0)
}

///|
test "gc c7: loop exhaustion below the bound is an expected difference" {
  let shape = @gcprofile_legacy.gc_run_shape(gc7_test_countdown_module(3), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_trap(
    "fuel_exhausted", "1", "1", "-1",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 1L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "expected-difference")
  assert_true(report.expected_differences[0].contains("below the static charge"))
}

///|
test "gc c7: report carries the bounded-loop reason" {
  let shape = @gcprofile_legacy.gc_run_shape(gc7_test_countdown_module(3), "run")
  let original = @gcprofile_legacy.gc_run_side_completed("0")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "0", "100000000", "99999994",
  )
  let engine = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  let engines : Array[@gcprofile_legacy.GcRunEngineReport] = [engine]
  let incomparable : Array[@gcprofile_legacy.GcRunIncomparable] = []
  let report = @gcprofile_legacy.gc_run_report_build(
    shape, [], 100000000L, false, "aa", "bb", "aa", true, "verified",
    engines, incomparable,
  )
  assert_eq(report.shape_reason, "bounded-loop")
  assert_eq(report.expected_charge, 6L)
  assert_eq(report.bound, 6L)
  assert_true(report.canonical().contains("shape|branch-graph|bounded-loop"))
  assert_true(report.canonical().contains("expected_charge|6"))
  let json = report.to_json()
  assert_true(json.contains("\"shape_reason\": \"bounded-loop\""))
}

///|
fn gc8_test_const(kind : Int, value : Int) -> Bytes {
  let op = if kind == 0x7f { b"\x41" } else { b"\x42" }
  op + Bytes::from_array([value.to_byte()])
}

///|
fn gc8_test_countdown_body(kind : Int, count : Int) -> Bytes {
  let decl = if kind == 0x7f { b"\x01\x01\x7f" } else { b"\x01\x01\x7e" }
  let tail = if kind == 0x7f {
    b"\x20\x00" + gc8_test_const(kind, 1) + b"\x6b\x22\x00\x0d\x00"
  } else {
    b"\x20\x00" + gc8_test_const(kind, 1) + b"\x7d\x22\x00\x50\x45\x0d\x00"
  }
  gc4_test_module(
    decl + gc8_test_const(kind, count) + b"\x21\x00" +
    b"\x03\x40" + gc7_test_site() + tail +
    b"\x0b\x41\x00\x0b",
    1,
    0,
  )
}

///|
fn gc8_test_ascending_body(kind : Int, count : Int, lt_op : Int) -> Bytes {
  let decl = if kind == 0x7f { b"\x01\x01\x7f" } else { b"\x01\x01\x7e" }
  let add = if kind == 0x7f { b"\x6a" } else { b"\x7c" }
  gc4_test_module(
    decl + gc8_test_const(kind, 0) + b"\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00" + gc8_test_const(kind, 1) + add + b"\x22\x00" +
    gc8_test_const(kind, count) + Bytes::from_array([lt_op.to_byte()]) +
    b"\x0d\x00\x0b\x41\x00\x0b",
    1,
    0,
  )
}

///|
fn gc8_test_mixed_nested_body() -> Bytes {
  gc4_test_module(
    b"\x02\x01\x7f\x01\x7e" +
    b"\x41\x00\x21\x00" +
    b"\x03\x40" +
    b"\x42\x02\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x01\x7d\x22\x01\x50\x45\x0d\x00" +
    b"\x0b" +
    b"\x20\x00\x41\x01\x6a\x22\x00\x41\x02\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b",
    1,
    0,
  )
}

///|
test "gc c8: i64 countdown loop multiplies the site bound" {
  let shape = @gcprofile_legacy.gc_run_shape(gc8_test_countdown_body(0x7e, 3), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
  assert_eq(shape.control_flow_opcodes[0], 0x03)
  assert_eq(shape.control_flow_opcodes[1], 0x0D)
}

///|
test "gc c8: i64 ascending loop multiplies the site bound" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc8_test_ascending_body(0x7e, 3, 0x54), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c8: i32 ascending loop multiplies the site bound" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc8_test_ascending_body(0x7f, 3, 0x49), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c8: mixed nested loops multiply" {
  let shape = @gcprofile_legacy.gc_run_shape(gc8_test_mixed_nested_body(), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.site_count, 1)
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c8: zero bound ascending loop is rejected" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc8_test_ascending_body(0x7f, 0, 0x49), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
  assert_eq(shape.bound, 0L)
}

///|
test "gc c8: signed ascending comparison is bounded since C86" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc8_test_ascending_body(0x7f, 3, 0x48), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.bound_kind, "branch-upper-bound")
  assert_eq(shape.bound, 6L)
  assert_eq(shape.expected_charge, 6L)
}

///|
test "gc c10: ascending step two is bounded by ceil(C/S)" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(
      b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x00\x41\x02\x6a\x22\x00\x41\x03\x49\x0d\x00" +
      b"\x0b\x41\x00\x0b",
      1,
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c10: countdown step that does not divide the count stays unbounded" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(
      b"\x01\x01\x7f" + b"\x41\x05\x21\x00" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
      b"\x0b\x41\x00\x0b",
      1,
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c8: counter type mismatch is rejected" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(
      b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x00\x42\x01\x7c\x22\x00\x42\x03\x56\x0d\x00" +
      b"\x0b\x41\x00\x0b",
      1,
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
/// C9 模块：`() -> i32`，`bodies` 个函数体，表 0 为 min 2 的 funcref，
/// 元素节使用给定的原始负载（用于活动/被动等形态）。
fn gc9_test_table_module_payload(
  bodies : Array[Bytes],
  export_index : Int,
  elem_payload : Bytes,
) -> Bytes {
  let mut funcs = Bytes::from_array([bodies.length().to_byte()])
  for _ in bodies {
    funcs = funcs + b"\x00"
  }
  let exports = b"\x01\x03\x72\x75\x6e\x00" + gc4_test_uleb(export_index)
  let mut code_payload = Bytes::from_array([bodies.length().to_byte()])
  for body in bodies {
    code_payload = code_payload + gc4_test_uleb(body.length()) + body
  }
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x05\x01\x60\x00\x01\x7f" +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x04\x04\x01\x70\x00\x02" +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x09" + gc4_test_uleb(elem_payload.length()) + elem_payload +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// C9 模块：活动索引式元素段把 `element_funcs` 放在表 0 的偏移 0。
fn gc9_test_table_module(
  bodies : Array[Bytes],
  export_index : Int,
  element_funcs : Array[Int],
) -> Bytes {
  let mut elem_payload = b"\x01\x00\x41\x00\x0b" +
    gc4_test_uleb(element_funcs.length())
  for f in element_funcs {
    elem_payload = elem_payload + gc4_test_uleb(f)
  }
  gc9_test_table_module_payload(bodies, export_index, elem_payload)
}

///|
/// 根函数体：`i32.const 0; call_indirect type 0 table 0; end`。
fn gc9_test_indirect_root() -> Bytes {
  b"\x00\x41\x00\x11\x00\x00\x0b"
}

///|
/// 单个站点，返回 1。
fn gc9_test_target_one() -> Bytes {
  b"\x00" + gc7_test_site() + b"\x41\x01\x0b"
}

///|
/// 两个站点，返回 2。
fn gc9_test_target_two() -> Bytes {
  b"\x00" + gc7_test_site() + gc7_test_site() + b"\x41\x02\x0b"
}

///|
test "gc c9: enumerable indirect targets join the call graph" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module(
      [gc9_test_indirect_root(), gc9_test_target_one(), gc9_test_target_two()],
      0, [1, 2],
    ),
    "run",
  )
  assert_eq(shape.shape, "call-graph")
  assert_eq(shape.shape_reason, "acyclic-calls")
  assert_eq(shape.site_count, 3)
  assert_eq(shape.static_cost_total, 6L)
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound_kind, "reachable-call-upper-bound")
  assert_eq(shape.bound, 6L)
  assert_eq(shape.reachable_body_count, 3)
  assert_eq(shape.reachable_site_count, 3)
  assert_eq(shape.call_edge_count, 2)
  assert_eq(shape.max_body_executions, 1L)
}

///|
test "gc c9: charge below the indirect call upper bound passes" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module(
      [gc9_test_indirect_root(), gc9_test_target_one(), gc9_test_target_two()],
      0, [1, 2],
    ),
    "run",
  )
  let original = @gcprofile_legacy.gc_run_side_completed("1")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "1", "100000000", "99999998",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "passed")
  assert_eq(report.mismatches.length(), 0)
}

///|
test "gc c9: charge above the indirect call upper bound fails" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module(
      [gc9_test_indirect_root(), gc9_test_target_one(), gc9_test_target_two()],
      0, [1, 2],
    ),
    "run",
  )
  let original = @gcprofile_legacy.gc_run_side_completed("1")
  let metered = @gcprofile_legacy.gc_run_side_completed_with_ledger(
    "1", "100000000", "99999992",
  )
  let report = @gcprofile_legacy.gc_run_assess(
    shape, 100000000L, "v8", "test", original, metered, gc4_test_v8(),
  )
  assert_eq(report.assessment, "failed")
  assert_true(report.mismatches[0].contains("call upper bound"))
}

///|
test "gc c9: enumerated targets that close a cycle stay unbound" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module(
      [gc9_test_indirect_root(), gc9_test_indirect_root(), gc9_test_target_two()],
      0, [1, 2],
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "call-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c9: passive element segment keeps indirect-call" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module_payload(
      [gc9_test_indirect_root(), gc9_test_target_one()],
      0,
      b"\x01\x01\x00\x02\x01\x02",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "indirect-call")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c9: imported table keeps indirect-call" {
  let body = b"\x00\x41\x00\x11\x00\x00\x0b"
  let import_payload = b"\x01\x01\x6d\x01\x74\x01\x70\x00\x02"
  let code_payload = b"\x01" + gc4_test_uleb(body.length()) + body
  let shape = @gcprofile_legacy.gc_run_shape(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x05\x01\x60\x00\x01\x7f" +
    b"\x02" + gc4_test_uleb(import_payload.length()) + import_payload +
    b"\x03\x02\x01\x00" +
    b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00" +
    b"\x09\x07\x01\x00\x41\x00\x0b\x01\x00" +
    b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload,
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "indirect-call")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c9: imported element target keeps import-call" {
  let body = b"\x00\x41\x00\x11\x00\x00\x0b"
  let import_payload = b"\x01\x01\x6d\x01\x66\x00\x00"
  let code_payload = b"\x01" + gc4_test_uleb(body.length()) + body
  let shape = @gcprofile_legacy.gc_run_shape(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x05\x01\x60\x00\x01\x7f" +
    b"\x02" + gc4_test_uleb(import_payload.length()) + import_payload +
    b"\x03\x02\x01\x00" +
    b"\x04\x04\x01\x70\x00\x02" +
    b"\x07\x07\x01\x03\x72\x75\x6e\x00\x01" +
    b"\x09\x08\x01\x00\x41\x00\x0b\x02\x00\x01" +
    b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload,
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "import-call")
  assert_eq(shape.bound_kind, "none")
  assert_eq(shape.reachable_body_count, 0)
}

///|
test "gc c9: table write in any body keeps indirect-call" {
  let grow_root = b"\x00\xd0\x70\x41\x01\xfc\x0f\x00\x1a\x41\x00\x11\x00\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module([grow_root, gc9_test_target_one()], 0, [1]),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "indirect-call")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c11: enumerated indirect call inside a canonical loop is weighted" {
  let loop_root = b"\x01\x01\x7f" +
    b"\x41\x03\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x41\x00\x11\x00\x00\x1a" +
    b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module([loop_root, gc9_test_target_one()], 0, [1]),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.static_cost_total, 4L)
  assert_eq(shape.expected_charge, 12L)
  assert_eq(shape.bound, 12L)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.max_body_executions, 3L)
}

///|
test "gc c9: start section keeps indirect-call" {
  let body = b"\x00\x41\x00\x11\x00\x00\x0b"
  let start_body = b"\x00\x0b"
  let code_payload = b"\x03" +
    gc4_test_uleb(body.length()) + body +
    gc4_test_uleb(gc9_test_target_one().length()) + gc9_test_target_one() +
    gc4_test_uleb(start_body.length()) + start_body
  let shape = @gcprofile_legacy.gc_run_shape(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x08\x02\x60\x00\x01\x7f\x60\x00\x00" +
    b"\x03\x04\x03\x00\x00\x01" +
    b"\x04\x04\x01\x70\x00\x02" +
    b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00" +
    b"\x08\x01\x02" +
    b"\x09\x08\x01\x00\x41\x00\x0b\x02\x01\x01" +
    b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload,
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "indirect-call")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c9: exported table keeps indirect-call" {
  let export_payload = b"\x02\x03\x72\x75\x6e\x00\x00" +
    b"\x03\x74\x62\x6c\x01\x00"
  let elem_payload = b"\x01\x00\x41\x00\x0b\x02\x01\x02"
  let bodies = [
    gc9_test_indirect_root(),
    gc9_test_target_one(),
    gc9_test_target_two(),
  ]
  let mut code_payload = Bytes::from_array([b"\x03"[0]])
  for body in bodies {
    code_payload = code_payload + gc4_test_uleb(body.length()) + body
  }
  let shape = @gcprofile_legacy.gc_run_shape(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x05\x01\x60\x00\x01\x7f" +
    b"\x03\x04\x03\x00\x00\x00" +
    b"\x04\x04\x01\x70\x00\x02" +
    b"\x07" + gc4_test_uleb(export_payload.length()) + export_payload +
    b"\x09" + gc4_test_uleb(elem_payload.length()) + elem_payload +
    b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload,
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "indirect-call")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c10: i32 countdown step two divides the count" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(
      b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
      b"\x0b\x41\x00\x0b",
      1,
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c10: i64 countdown step two divides the count" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(
      b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
      b"\x0b\x41\x00\x0b",
      1,
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c10: i64 ascending step two rounds the trip count up" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(
      b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x00\x42\x02\x7c\x22\x00\x42\x05\x54\x0d\x00" +
      b"\x0b\x41\x00\x0b",
      1,
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c10: zero step stays unbounded" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(
      b"\x01\x01\x7f" + b"\x41\x04\x21\x00" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x00\x41\x00\x6b\x22\x00\x0d\x00" +
      b"\x0b\x41\x00\x0b",
      1,
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c10: count copied from a prologue local is bounded by C14" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(
      b"\x01\x02\x7f" + b"\x41\x05\x21\x00" + b"\x20\x00\x21\x01" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x01\x41\x01\x6b\x22\x01\x0d\x00" +
      b"\x0b\x41\x00\x0b",
      1,
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 10L)
  assert_eq(shape.bound, 10L)
}

///|
test "gc c10: nested loops multiply the call edge weight" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc5_test_multi_module(
      [
        b"\x01\x02\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + b"\x41\x02\x21\x01" +
        b"\x03\x40" + gc7_test_site() + b"\x10\x01\x1a" +
        b"\x20\x01\x41\x01\x6b\x22\x01\x0d\x00" +
        b"\x0b" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b",
        b"\x00" + gc7_test_site() + b"\x0b",
      ],
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.static_cost_total, 4L)
  assert_eq(shape.expected_charge, 16L)
  assert_eq(shape.bound, 16L)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.max_body_executions, 4L)
}

///|
test "gc c10: callee loop cost is multiplied by the call weight" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc5_test_multi_module(
      [
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + b"\x10\x01\x1a" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b",
        b"\x01\x01\x7f" + b"\x41\x03\x21\x00" +
        b"\x03\x40" + gc7_test_site() +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b",
      ],
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.static_cost_total, 2L)
  assert_eq(shape.expected_charge, 12L)
  assert_eq(shape.bound, 12L)
  assert_eq(shape.max_body_executions, 2L)
}

///|
test "gc c11: enumerated indirect call inside a loop is weighted by the trip count" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module(
      [
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + gc7_test_site() + b"\x41\x00\x11\x00\x00\x1a" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b",
        gc9_test_target_one(),
        gc9_test_target_two(),
      ],
      0,
      [1, 2],
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.static_cost_total, 8L)
  assert_eq(shape.expected_charge, 16L)
  assert_eq(shape.bound, 16L)
  assert_eq(shape.reachable_body_count, 3)
  assert_eq(shape.reachable_site_count, 4)
  assert_eq(shape.call_edge_count, 2)
  assert_eq(shape.max_body_executions, 2L)
}

///|
test "gc c11: direct return_call joins the call graph" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc5_test_multi_module(
      [
        b"\x00" + gc7_test_site() + b"\x12\x01\x0b",
        b"\x00" + gc7_test_site() + b"\x0b",
      ],
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "call-graph")
  assert_eq(shape.shape_reason, "acyclic-calls")
  assert_eq(shape.static_cost_total, 4L)
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound_kind, "reachable-call-cost")
  assert_eq(shape.bound, 4L)
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.reachable_site_count, 2)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.max_body_executions, 1L)
}

///|
test "gc c11: direct return_call inside a loop is weighted by the trip count" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc5_test_multi_module(
      [
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + gc7_test_site() + b"\x12\x01" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b",
        b"\x00" + gc7_test_site() + b"\x0b",
      ],
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.static_cost_total, 4L)
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.max_body_executions, 2L)
}

///|
test "gc c11: enumerated return_call_indirect targets join the call graph" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module(
      [
        b"\x00\x41\x00\x13\x00\x00\x0b",
        gc9_test_target_one(),
        gc9_test_target_two(),
      ],
      0,
      [1, 2],
    ),
    "run",
  )
  assert_eq(shape.shape, "call-graph")
  assert_eq(shape.shape_reason, "acyclic-calls")
  assert_eq(shape.static_cost_total, 6L)
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound_kind, "reachable-call-upper-bound")
  assert_eq(shape.bound, 6L)
  assert_eq(shape.call_edge_count, 2)
  assert_eq(shape.max_body_executions, 1L)
}

///|
test "gc c11: passive return_call_indirect target stays indirect-call" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module_payload(
      [b"\x00\x41\x00\x13\x00\x00\x0b", gc9_test_target_one()],
      0,
      b"\x01\x01\x00\x02\x01\x02",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "indirect-call")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c11: call_ref stays indirect-call" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(b"\x00\xd0\x70\x14\x00\x0b", 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "indirect-call")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c11: return_call cycle stays unbound" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc5_test_multi_module(
      [b"\x00\x12\x01\x0b", b"\x00\x12\x00\x0b"],
      0,
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "call-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c11: return_call to an imported function stays import-call" {
  let shape = @gcprofile_legacy.gc_run_shape(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x05\x01\x60\x00\x01\x7f" +
    b"\x02\x07\x01\x01\x6d\x01\x66\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x07\x07\x01\x03\x72\x75\x6e\x00\x01" +
    b"\x0a\x06\x01\x04\x00\x12\x00\x0b",
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "import-call")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c11: passive indirect call inside a loop stays indirect-call" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module_payload(
      [
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + gc7_test_site() + b"\x41\x00\x11\x00\x00\x1a" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b",
        gc9_test_target_one(),
      ],
      0,
      b"\x01\x01\x00\x02\x01\x02",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "indirect-call")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c11: enumerated return_call_indirect inside a loop stays loop-cycle" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc9_test_table_module(
      [
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + gc7_test_site() + b"\x41\x00\x13\x00\x00" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b",
        gc9_test_target_one(),
        gc9_test_target_two(),
      ],
      0,
      [1, 2],
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c12: parameter countdown with a known argument is bounded" {
  let body = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["6"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.site_count, 1)
  assert_eq(shape.static_cost_total, 2L)
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
  assert_eq(shape.max_body_executions, 1L)
}

///|
test "gc c12: parameter countdown without an argument stays unbounded" {
  let body = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc12_test_i32_param_module(body), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c12: written parameter stays unbounded" {
  let body = b"\x01\x01\x7f" + b"\x41\x07\x21\x00" +
    b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x01\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["6"],
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c12: non-divisible parameter countdown stays unbounded" {
  let body = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["5"],
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c12: parameter ascending bound with a known argument is bounded" {
  let body = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["5"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c12: written ascending bound stays unbounded" {
  let body = b"\x01\x01\x7f" + b"\x41\x07\x21\x00" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["5"],
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c35: an i64 parameter feeds a countdown init" {
  let body = b"\x01\x01\x7e" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7d\x22\x01\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i64_param_module(body), "run", ["6"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c35: an i64 parameter folds an ascending bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i64_param_module(body), "run", ["5"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c35: i64 arithmetic on a parameter folds an ascending bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\x42\x03\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i64_param_module(body), "run", ["5"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c35: a written i64 parameter stays unknown" {
  let body = b"\x01\x01\x7e" + b"\x42\x07\x21\x00" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7d\x22\x01\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i64_param_module(body), "run", ["6"],
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c35: an i64 parameter without an argument stays unknown" {
  let body = b"\x01\x01\x7e" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7d\x22\x01\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc12_test_i64_param_module(body), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c35: a zero i64 argument stays unknown" {
  let body = b"\x01\x01\x7e" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7d\x22\x01\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i64_param_module(body), "run", ["0"],
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c36: i64.extend8_s folds a small bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x05\xc2\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c36: i64.extend16_s folds a small bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x05\xc3\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c36: i64.extend32_s folds a small bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x05\xc4\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c36: an i64.extend8_s sign bit stays unknown" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x42\xc8\x01\xc2\x42\x3e\x88\x42\x03\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c36: an i64.extend16_s sign bit stays unknown" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x42\xc0\xb8\x02\xc3\x42\x3e\x88\x42\x03\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c36: an i64.extend32_s sign bit stays unknown" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x42\x80\xbc\xc1\x96\x0b\xc4\x42\x3e\x88\x42\x03\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c36: an i64 parameter extends and folds a bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\xc2\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i64_param_module(body), "run", ["5"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c12: zero argument stays unbounded" {
  let body = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x01\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["0"],
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c13: callee countdown with a constant argument is bounded" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.site_count, 2)
  assert_eq(shape.static_cost_total, 4L)
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.reachable_site_count, 2)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.max_body_executions, 1L)
}

///|
test "gc c13: callee ascending bound with a constant argument is bounded" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x41\x05\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c13: two call sites with the same constant are bounded" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x06\x10\x01\x1a" + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
  assert_eq(shape.call_edge_count, 2)
  assert_eq(shape.max_body_executions, 2L)
}

///|
test "gc c17: differing call-site constants use the maximum body cost" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x10\x01\x1a" + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
  assert_eq(shape.call_edge_count, 2)
  assert_eq(shape.max_body_executions, 2L)
}

///|
test "gc c13: root parameter propagates to a callee" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc13_test_module(root, helper, true, false), "run", ["6"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c13: prologue local argument is bounded by C15" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x06\x21\x00\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c13: exported callee stays unbounded" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, true), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c19: two-parameter callee propagates adjacent constants" {
  let types = b"\x02" + b"\x60\x00\x01\x7f" + b"\x60\x02\x7f\x7f\x01\x7f"
  let funcs = b"\x02\x00\x01"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let root = b"\x00" + gc7_test_site() + b"\x41\x06\x41\x07\x10\x01\x0b"
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let code_payload = b"\x02" +
    gc4_test_uleb(root.length()) + root +
    gc4_test_uleb(helper.length()) + helper
  let wasm = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01" + gc4_test_uleb(types.length()) + types +
    b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
    b"\x07" + gc4_test_uleb(exports.length()) + exports +
    b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
  let shape = @gcprofile_legacy.gc_run_shape(wasm, "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.max_body_executions, 1L)
}

///|
test "gc c13: tail call with a constant argument is bounded" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00\x41\x06\x12\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c13: written caller parameter is not propagated" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00\x41\x06\x21\x00\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc13_test_module(root, helper, true, false), "run", ["4"],
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c14: prologue local constant bounds a countdown" {
  let body = b"\x01\x02\x7f" + b"\x41\x06\x21\x01" + b"\x20\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
  assert_eq(shape.site_count, 1)
}

///|
test "gc c14: prologue local constant bounds an ascending loop" {
  let body = b"\x01\x02\x7f" + b"\x41\x05\x21\x01" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00\x20\x01\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c14: prologue local copy of a root parameter bounds a countdown" {
  let body = b"\x01\x02\x7f" + b"\x20\x00\x21\x02" + b"\x20\x02\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["6"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c14: callee prologue local copy of a propagated parameter is bounded" {
  let helper = b"\x01\x02\x7f" + b"\x20\x00\x21\x02" + b"\x20\x02\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c40: a twice-written i32 local uses the last known write" {
  let body = b"\x01\x02\x7f" + b"\x41\x06\x21\x01" + b"\x41\x07\x21\x01" +
    b"\x20\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
}

///|
test "gc c14: local assigned after control flow stays unbounded" {
  let body = b"\x01\x02\x7f" + b"\x02\x40\x0b" + b"\x41\x06\x21\x01" +
    b"\x20\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c14: written parameter invalidates a local copy" {
  let body = b"\x01\x02\x7f" + b"\x41\x07\x21\x00" + b"\x20\x00\x21\x02" +
    b"\x20\x02\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x01\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["4"],
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c15: a known local is propagated as a call argument" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x06\x21\x00\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// 三个函数体的测试模块：`run` 调用 `first`，`first` 调用 `second`；
/// 后两者均为单 i32 参数、i32 结果。
fn gc15_test_three_module(
  root_body : Bytes,
  first_body : Bytes,
  second_body : Bytes,
) -> Bytes {
  let types = b"\x02\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f"
  let funcs = b"\x03\x00\x01\x01"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x03" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(first_body.length()) + first_body +
    gc4_test_uleb(second_body.length()) + second_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c15: root parameter copied to a local is propagated as an argument" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x20\x00\x21\x01\x20\x01\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc13_test_module(root, helper, true, false), "run", ["6"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c15: two call sites with the same local value are bounded" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x06\x21\x00" +
    b"\x20\x00\x10\x01\x1a" + b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
  assert_eq(shape.call_edge_count, 2)
  assert_eq(shape.max_body_executions, 2L)
}

///|
test "gc c17: differing local values use the maximum body cost" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x02\x7f" + gc7_test_site() +
    b"\x41\x04\x21\x00" + b"\x41\x06\x21\x01" +
    b"\x20\x00\x10\x01\x1a" + b"\x20\x01\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
  assert_eq(shape.call_edge_count, 2)
}

///|
test "gc c15: a local written twice is not a known argument" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x06\x21\x00" + b"\x41\x07\x21\x00" +
    b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c15: a local assigned after control flow is not a known argument" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x02\x40\x0b" + b"\x41\x06\x21\x00" + b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c15: a zero local value is not a known argument" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x00\x21\x00" + b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c15: tail call through a known local is bounded" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + b"\x41\x06\x21\x00" + b"\x20\x00\x12\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c15: exported callee ignores the local argument" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x06\x21\x00" + b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, true), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c15: a callee local copy propagates to the next callee" {
  let second = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let first = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" + b"\x20\x01\x10\x02\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc15_test_three_module(root, first, second), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.reachable_body_count, 3)
  assert_eq(shape.call_edge_count, 2)
}

///|
test "gc c16: prologue tee constant bounds a countdown" {
  let body = b"\x01\x02\x7f" + b"\x41\x06\x22\x01\x1a" +
    b"\x20\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c16: prologue tee copies a root parameter" {
  let body = b"\x01\x02\x7f" + b"\x20\x00\x22\x02\x1a" +
    b"\x20\x02\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["6"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c16: a tee stores and passes a constant argument" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x06\x22\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c16: a tee-written known local is passed as an argument" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x06\x22\x00\x1a" + b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c16: chained tee passes a constant argument" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x02\x7f" + gc7_test_site() +
    b"\x41\x06\x22\x00\x22\x01\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c16: a tee of a zero value is not a known argument" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x00\x22\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c16: two tee call sites with the same constant are bounded" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x06\x22\x00\x10\x01\x1a" +
    b"\x41\x06\x22\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
  assert_eq(shape.call_edge_count, 2)
  assert_eq(shape.max_body_executions, 2L)
}

///|
test "gc c17: differing tee call-site constants use the maximum body cost" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x04\x22\x00\x10\x01\x1a" +
    b"\x41\x06\x22\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
  assert_eq(shape.call_edge_count, 2)
}

///|
test "gc c16: tail call through a tee is bounded" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + b"\x41\x06\x22\x00\x12\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c17: three call-site values use the largest body cost" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x10\x01\x1a" + b"\x41\x06\x10\x01\x1a" +
    b"\x41\x08\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 26L)
  assert_eq(shape.bound, 26L)
  assert_eq(shape.call_edge_count, 3)
  assert_eq(shape.max_body_executions, 3L)
}

///|
test "gc c17: differing values on an ascending callee use the largest body cost" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x10\x01\x1a" + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
  assert_eq(shape.call_edge_count, 2)
}

///|
test "gc c18: differing values use the maximum cost through a non-leaf callee" {
  let second = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let first = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x20\x01\x10\x02\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x10\x01\x1a" + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc15_test_three_module(root, first, second), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
  assert_eq(shape.call_edge_count, 3)
  assert_eq(shape.max_body_executions, 2L)
  assert_eq(shape.reachable_body_count, 3)
}

///|
test "gc c17: one invalid candidate value keeps the callee unbounded" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x10\x01\x1a" + b"\x41\x05\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
/// 四个函数体的测试模块：`run` 经两个单 i32 参数的中转函数调用叶函数。
fn gc18_test_chain_module(
  root_body : Bytes,
  first_body : Bytes,
  second_body : Bytes,
  third_body : Bytes,
) -> Bytes {
  let types = b"\x02\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f"
  let funcs = b"\x04\x00\x01\x01\x01"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x04" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(first_body.length()) + first_body +
    gc4_test_uleb(second_body.length()) + second_body +
    gc4_test_uleb(third_body.length()) + third_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c18: differing values propagate through two non-leaf levels" {
  let leaf = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let second = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x20\x01\x10\x03\x0b"
  let first = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x20\x01\x10\x02\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x10\x01\x1a" + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc18_test_chain_module(root, first, second, leaf), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
  assert_eq(shape.call_edge_count, 4)
  assert_eq(shape.max_body_executions, 2L)
  assert_eq(shape.reachable_body_count, 4)
}

///|
test "gc c18: loop edge weight uses the largest candidate trip count" {
  let leaf = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let mid = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x41\x04\x10\x02\x1a" +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x10\x01\x1a" + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc15_test_three_module(root, mid, leaf), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 38L)
  assert_eq(shape.bound, 38L)
  assert_eq(shape.call_edge_count, 3)
  assert_eq(shape.max_body_executions, 6L)
}

///|
test "gc c18: unknown argument keeps the non-leaf chain unbounded" {
  let leaf = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let mid = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x20\x01\x10\x02\x0b"
  let root = b"\x01\x01\x7f" + b"\x41\x04\x10\x01\x1a" +
    b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc15_test_three_module(root, mid, leaf), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c18: non-canonical candidate in a non-leaf callee stays unbounded" {
  let leaf = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let mid = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x41\x04\x10\x02\x1a" +
    b"\x20\x01\x41\x03\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x10\x01\x1a" + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc15_test_three_module(root, mid, leaf), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c18: same value through a non-leaf callee keeps the exact weight" {
  let leaf = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let mid = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x20\x01\x10\x02\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x06\x10\x01\x1a" + b"\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc15_test_three_module(root, mid, leaf), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
  assert_eq(shape.call_edge_count, 3)
  assert_eq(shape.max_body_executions, 2L)
}

///|
/// 单 i32 参数与双 i32 参数被调函数的测试模块：`run` 调用一个双参数函数体。
fn gc19_test_two_param_module(root_body : Bytes, helper_body : Bytes) -> Bytes {
  let types = b"\x02" + b"\x60\x00\x01\x7f" + b"\x60\x02\x7f\x7f\x01\x7f"
  let funcs = b"\x02\x00\x01"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x02" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// 一个单 i32 参数被调函数的双函数模块。
fn gc20_test_one_param_module(root_body : Bytes, helper_body : Bytes) -> Bytes {
  let types = b"\x02" + b"\x60\x00\x01\x7f" + b"\x60\x01\x7f\x01\x7f"
  let funcs = b"\x02\x00\x01"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x02" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// 带一个可变 i32 全局（初值 5）的双函数模块：`run` 调用一个单 i32 参数
/// 函数体。可变全局的值不能被静态求值，用于构造已知值域外的除数。
fn gc20_test_one_param_global_module(
  root_body : Bytes,
  helper_body : Bytes,
) -> Bytes {
  let types = b"\x02" + b"\x60\x00\x01\x7f" + b"\x60\x01\x7f\x01\x7f"
  let funcs = b"\x02\x00\x01"
  let globals = b"\x01\x7f\x01\x41\x05\x0b"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x02" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x06" + gc4_test_uleb(globals.length()) + globals +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// 一个双 i32 参数中转函数与一个单 i32 参数叶函数的三函数模块。
fn gc19_test_chain_module(
  root_body : Bytes,
  mid_body : Bytes,
  leaf_body : Bytes,
) -> Bytes {
  let types = b"\x03" + b"\x60\x00\x01\x7f" + b"\x60\x02\x7f\x7f\x01\x7f" +
    b"\x60\x01\x7f\x01\x7f"
  let funcs = b"\x03\x00\x01\x02"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x03" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(mid_body.length()) + mid_body +
    gc4_test_uleb(leaf_body.length()) + leaf_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c19: differing constant tuples use the largest body cost" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x02" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x02\x41\x02\x6a\x22\x02\x20\x01\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x41\x06\x10\x01\x1a" + b"\x41\x06\x41\x08\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc19_test_two_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 18L)
  assert_eq(shape.bound, 18L)
  assert_eq(shape.call_edge_count, 2)
  assert_eq(shape.max_body_executions, 2L)
}

///|
test "gc c19: same constant tuple keeps the exact weight" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x02" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x02\x41\x02\x6a\x22\x02\x20\x01\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x41\x06\x10\x01\x1a" + b"\x41\x04\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc19_test_two_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
}

///|
test "gc c19: unknown tuple slot keeps the two-parameter callee unbounded" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x02" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x02\x41\x02\x6a\x22\x02\x20\x01\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + b"\x41\x04\x20\x00\x10\x01\x1a" +
    b"\x41\x04\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc19_test_two_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c20: local.set between producers keeps the tuple bounded" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x02" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x02\x41\x02\x6a\x22\x02\x20\x01\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x08\x41\x04\x21\x00\x41\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc19_test_two_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c20: i32.add folds a single-parameter argument" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x41\x02\x6a\x10\x01\x1a\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c20: i32.sub and i32.mul fold a two-parameter slot" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x02" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x02\x41\x02\x6a\x22\x02\x20\x01\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x41\x08\x41\x04\x6b\x41\x02\x6c\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc19_test_two_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 10L)
  assert_eq(shape.bound, 10L)
}

///|
test "gc c20: local.tee passes a known slot through a two-parameter window" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x02" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x02\x41\x02\x6a\x22\x02\x20\x01\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x04\x41\x06\x22\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc19_test_two_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c20: i32.sub yielding zero keeps the tuple unknown" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x41\x04\x6b\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c21: i32.div_u folds a single-parameter argument" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x08\x41\x04\x6e\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c21: signed division and unsigned remainder fold a tuple" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x02" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x02\x41\x02\x6a\x22\x02\x20\x01\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x0a\x41\x03\x6d" + b"\x41\x0a\x41\x03\x70" +
    b"\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc19_test_two_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c21: bitwise and or xor fold arguments" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let and_root = b"\x00" + gc7_test_site() +
    b"\x41\x06\x41\x03\x71\x10\x01\x0b"
  let and_shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(and_root, helper), "run",
  )
  assert_eq(and_shape.shape_reason, "bounded-loop")
  assert_eq(and_shape.expected_charge, 4L)
  let or_root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x41\x02\x72\x10\x01\x0b"
  let or_shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(or_root, helper), "run",
  )
  assert_eq(or_shape.shape_reason, "bounded-loop")
  assert_eq(or_shape.expected_charge, 8L)
  let xor_root = b"\x00" + gc7_test_site() +
    b"\x41\x06\x41\x02\x73\x10\x01\x0b"
  let xor_shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(xor_root, helper), "run",
  )
  assert_eq(xor_shape.shape_reason, "bounded-loop")
  assert_eq(xor_shape.expected_charge, 6L)
}

///|
test "gc c21: shifts mask the count and filter the result" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shl_root = b"\x00" + gc7_test_site() +
    b"\x41\x02\x41\x02\x74\x10\x01\x0b"
  let shl_shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(shl_root, helper), "run",
  )
  assert_eq(shl_shape.shape_reason, "bounded-loop")
  assert_eq(shl_shape.expected_charge, 10L)
  let masked_root = b"\x00" + gc7_test_site() +
    b"\x41\x01\x41\x21\x74\x10\x01\x0b"
  let masked_shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(masked_root, helper), "run",
  )
  assert_eq(masked_shape.shape_reason, "bounded-loop")
  assert_eq(masked_shape.expected_charge, 4L)
  let shr_root = b"\x00" + gc7_test_site() +
    b"\x41\x10\x41\x03\x76\x10\x01\x0b"
  let shr_shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(shr_root, helper), "run",
  )
  assert_eq(shr_shape.shape_reason, "bounded-loop")
  assert_eq(shr_shape.expected_charge, 4L)
}

///|
test "gc c21: rotations wrap within 32 bits" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let rotl_root = b"\x00" + gc7_test_site() +
    b"\x41\x01\x41\x01\x77\x10\x01\x0b"
  let rotl_shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(rotl_root, helper), "run",
  )
  assert_eq(rotl_shape.shape_reason, "bounded-loop")
  assert_eq(rotl_shape.expected_charge, 4L)
}

///|
test "gc c21: xor producing zero keeps the argument unknown" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x41\x04\x73\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c21: an unknown divisor keeps the argument unknown" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" + gc7_test_site() +
    b"\x41\x0a\x20\x00\x6e\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_global_module(root, helper), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c21: shl overflowing 31 bits stays unknown" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x03\x41\x1f\x74\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// 带全局节的单 i32 参数被调函数模块：`global_payload` 是完整的全局节载荷
/// （条目数 + 每个 globaltype 与初始化表达式）。
fn gc22_test_global_module(
  root_body : Bytes,
  helper_body : Bytes,
  global_payload : Bytes,
) -> Bytes {
  let types = b"\x02" + b"\x60\x00\x01\x7f" + b"\x60\x01\x7f\x01\x7f"
  let funcs = b"\x02\x00\x01"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x02" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x06" + gc4_test_uleb(global_payload.length()) + global_payload +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// 带全局节的双 i32 参数被调函数模块。
fn gc22_test_global_two_param_module(
  root_body : Bytes,
  helper_body : Bytes,
  global_payload : Bytes,
) -> Bytes {
  let types = b"\x02" + b"\x60\x00\x01\x7f" + b"\x60\x02\x7f\x7f\x01\x7f"
  let funcs = b"\x02\x00\x01"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x02" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x06" + gc4_test_uleb(global_payload.length()) + global_payload +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// 带一个导入全局（`env.g`，不可变 i32）的单 i32 参数被调函数模块。
fn gc22_test_imported_global_module(
  root_body : Bytes,
  helper_body : Bytes,
) -> Bytes {
  let types = b"\x02" + b"\x60\x00\x01\x7f" + b"\x60\x01\x7f\x01\x7f"
  let imports = b"\x01" + b"\x03\x65\x6e\x76" + b"\x01\x67" + b"\x03" +
    b"\x7f\x00"
  let funcs = b"\x02\x00\x01"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x02" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x02" + gc4_test_uleb(imports.length()) + imports +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c22: an immutable i32 global folds a single-parameter argument" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x00\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c22: two global constants fold a tuple" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x02" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x02\x41\x02\x6a\x22\x02\x20\x01\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x23\x00\x23\x01\x10\x01\x0b"
  let payload = b"\x02\x7f\x00\x41\x04\x0b\x7f\x00\x41\x06\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_two_param_module(root, helper, payload), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c22: global.get composes with i32.add" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x23\x00\x41\x02\x6a\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x00\x41\x04\x0b"),
    "run",
  )
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
}

///|
test "gc c22: a written mutable global stays unknown" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x24\x00" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c22: a zero global stays unknown" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x00\x41\x00\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c22: an imported global stays unknown" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_imported_global_module(root, helper), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// 无站点被调函数体：根循环夹具只让被调函数留在函数索引空间。
fn gc23_test_leaf_body() -> Bytes {
  b"\x00\x41\x00\x0b"
}

///|
test "gc c23: a global constant bounds a countdown init" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7f\x00\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
  assert_eq(shape.site_count, 1)
}

///|
test "gc c23: a global constant bounds an ascending loop" {
  let root = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00\x23\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7f\x00\x41\x05\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c23: a written mutable global keeps a countdown unbounded" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x06\x10\x01\x1a\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, b"\x00\x41\x00\x24\x00\x41\x00\x0b", b"\x01\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c23: a zero-valued global bound stays unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00\x23\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7f\x00\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c23: an imported global init stays unbounded" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_imported_global_module(root, gc23_test_leaf_body()), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c24: global plus constant bounds a countdown init" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x41\x02\x6a\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7f\x00\x41\x04\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c24: global plus constant bounds an ascending loop" {
  let root = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00\x23\x00\x41\x03\x6a\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7f\x00\x41\x02\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c24: a known local plus constant bounds an ascending loop" {
  let body = b"\x01\x02\x7f" + b"\x41\x05\x21\x01" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x20\x01\x41\x01\x6a" +
    b"\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c24: a bound expression reading the counter stays unbounded" {
  let body = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x20\x00\x41\x02\x6a" +
    b"\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c24: a tee in the init window stays unbounded" {
  let body = b"\x01\x01\x7f" + b"\x41\x06\x22\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c25: a true comparison folds a single-parameter argument" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x41\x04\x46\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c25: an unsigned comparison folds the same known one" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x03\x41\x04\x49\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c25: a false comparison keeps the callee unbounded" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x41\x05\x46\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c25: a true comparison bounds an ascending loop" {
  let body = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x01\x6a\x22\x00" + b"\x41\x04\x41\x03\x4a" +
    b"\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound, 2L)
}

///|
test "gc c25: a comparison against a global bounds an ascending loop" {
  let body = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x01\x6a\x22\x00" + b"\x23\x00\x41\x04\x46" +
    b"\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      body, gc23_test_leaf_body(), b"\x01\x7f\x00\x41\x04\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound, 2L)
}

///|
test "gc c25: i32.eqz stays unknown" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x41\x04\x45\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc20_test_one_param_module(root, helper), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c19: a two-parameter callee forwards one value to a leaf" {
  let leaf = b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let mid = b"\x00" + b"\x20\x00\x10\x02\x0b"
  let root = b"\x00" + gc7_test_site() +
    b"\x41\x04\x41\x06\x10\x01\x1a" + b"\x41\x06\x41\x08\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc19_test_chain_module(root, mid, leaf), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 14L)
  assert_eq(shape.bound, 14L)
  assert_eq(shape.call_edge_count, 3)
  assert_eq(shape.max_body_executions, 2L)
  assert_eq(shape.reachable_body_count, 3)
}

///|
test "gc c37: a mixed i32/i64 tuple feeds the callee" {
  let types = b"\x02" + b"\x60\x00\x01\x7f" + b"\x60\x02\x7f\x7e\x01\x7f"
  let funcs = b"\x02\x00\x01"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let root = b"\x00" + gc7_test_site() + b"\x41\x06\x42\x07\x10\x01\x0b"
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x21\x02" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x02\x41\x02\x6b\x22\x02\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let code_payload = b"\x02" +
    gc4_test_uleb(root.length()) + root +
    gc4_test_uleb(helper.length()) + helper
  let wasm = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01" + gc4_test_uleb(types.length()) + types +
    b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
    b"\x07" + gc4_test_uleb(exports.length()) + exports +
    b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
  let shape = @gcprofile_legacy.gc_run_shape(wasm, "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.reachable_body_count, 2)
}

///|
test "gc c26: an i64 global constant bounds an i64 countdown init" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7e\x00\x42\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
  assert_eq(shape.site_count, 1)
}

///|
test "gc c26: an i64 global constant bounds an i64 ascending loop" {
  let root = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x23\x00\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7e\x00\x42\x05\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c26: a written mutable i64 global keeps a countdown unbounded" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x06\x10\x01\x1a\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, b"\x00\x42\x00\x24\x00\x41\x00\x0b", b"\x01\x7e\x01\x42\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
  assert_eq(shape.bound_kind, "none")
}

///|
test "gc c26: a zero-valued i64 global bound stays unbounded" {
  let root = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x23\x00\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7e\x00\x42\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c26: an i32 global does not feed an i64 countdown init" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x01\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7f\x00\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c26: an i64 global does not feed an i32 countdown init" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7e\x00\x42\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c27: an i64 expression bounds an i64 countdown init" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x42\x02\x7c\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7e\x00\x42\x04\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c27: an i64 division expression bounds an ascending loop" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x0a\x42\x02\x80" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c27: an i64 left shift bounds an ascending loop" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x03\x42\x01\x86" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c27: a zero i64 expression bound stays unbounded" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x02\x42\x02\x7d" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c27: a negative i64 expression init stays unbounded" {
  let body = b"\x01\x01\x7e" + b"\x42\x01\x42\x02\x7d\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c27: an overflowing i64 shift stays unbounded" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x02\x42\x3e\x86" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c28: an i64 local.get feeds a countdown init" {
  let body = b"\x01\x02\x7e" + b"\x42\x06\x21\x01" + b"\x20\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c28: an i64 local.get is a direct ascending bound" {
  let body = b"\x01\x02\x7e" + b"\x42\x06\x21\x01" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x20\x01" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c28: an i64 local plus a constant bounds an ascending loop" {
  let body = b"\x01\x02\x7e" + b"\x42\x05\x21\x01" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x20\x01\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c28: a chained i64 local feeds a countdown init" {
  let body = b"\x01\x03\x7e" + b"\x42\x03\x21\x01" +
    b"\x20\x01\x42\x03\x7c\x21\x02" + b"\x20\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c40: a twice-written i64 local uses the last known write" {
  let body = b"\x01\x02\x7e" + b"\x42\x06\x21\x01" + b"\x42\x06\x21\x01" +
    b"\x20\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c28: an i64 local assigned after control flow stays unknown" {
  let body = b"\x01\x02\x7e" + b"\x02\x40\x0b" +
    b"\x42\x06\x21\x01" + b"\x20\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c28: a zero-valued i64 local bound stays unknown" {
  let body = b"\x01\x02\x7e" + b"\x42\x00\x21\x01" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x20\x01" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c30: an i32 local without extend stays unknown" {
  let body = b"\x02\x01\x7e\x01\x7f" + b"\x41\x06\x21\x01" +
    b"\x20\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c29: a true i64 equality folds into an ascending bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x05\x42\x05\x51\xad\x42\x05\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c29: a true unsigned i64 greater-than folds into a bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x05\x42\x04\x56\xad\x42\x05\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c29: a true i64 inequality feeds a countdown init" {
  let body = b"\x01\x01\x7e" + b"\x42\x05\x42\x04\x52\xad\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x01\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound, 2L)
}

///|
test "gc c29: a true signed i64 less-than folds to 1" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x03\x42\x05\x53\xad" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound, 2L)
}

///|
test "gc c38: a false i64 comparison folds to zero in the bound window" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x04\x42\x03\x53\xad\x42\x05\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c38: an i64 eqz of a nonzero folds to zero in the bound window" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x06\x50\xad\x42\x05\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c29: a true i64 less-or-equal is a direct bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x03\x42\x05\x58\xad" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound, 2L)
}

///|
test "gc c29: an i64 comparison without extend stays unbounded" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x05\x42\x05\x51" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c30: an i32 const extended to i64 bounds an ascending loop" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x41\x05\xad\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c30: an entry i32 local extended to i64 is a direct bound" {
  let body = b"\x02\x01\x7e\x01\x7f" + b"\x41\x05\x21\x01" +
    b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x20\x01\xad\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c30: an i32 global extended to i64 is a direct bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x23\x00\xad\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(body, gc23_test_leaf_body(), b"\x01\x7f\x00\x41\x05\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c30: an entry i32 local extended to i64 feeds a countdown init" {
  let body = b"\x02\x01\x7e\x01\x7f" + b"\x41\x06\x21\x01" +
    b"\x20\x01\xad\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c30: extended i32 comparison operands fold an i64 equality" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x41\x05\xad\x41\x05\xad\x51\xad\x42\x05\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c38: a zero i32 const extends into a known i64 bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x41\x00\xad\x42\x05\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c31: an i32 equality folds via extend into an ascending bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x41\x05\x41\x05\x46\xad\x42\x05\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c31: an i32 unsigned greater-than folds via extend" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x41\x05\x41\x04\x4b\xad\x42\x05\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c31: a true i32 inequality feeds a countdown init" {
  let body = b"\x01\x01\x7e" +
    b"\x41\x05\x41\x04\x47\xad\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x01\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound, 2L)
}

///|
test "gc c38: a false i32 comparison folds to zero via extend" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x41\x04\x41\x03\x49\xad\x42\x05\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c38: an i32 eqz of a nonzero folds to zero via extend" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x41\x06\x45\xad\x42\x05\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c31: an i32 comparison without extend stays unbounded" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x41\x05\x41\x05\x46" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c32: an i32 add folds via extend into an ascending bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x41\x02\x41\x03\x6a\xad\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c32: an i32 unsigned division folds via extend" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x41\x0a\x41\x02\x6e\xad\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c32: an i32 shift folds via extend" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x41\x03\x41\x01\x74\xad" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c38: an i32 zero difference extends into a known bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x41\x05\x41\x05\x6b\xad\x42\x05\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c32: an i32 product without extend stays unbounded" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x41\x02\x41\x03\x6c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c32: an i32 sum feeds a countdown init" {
  let body = b"\x01\x01\x7e" +
    b"\x41\x02\x41\x04\x6a\xad\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c33: an i32 parameter extended to i64 is a direct bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\xad\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["5"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c33: i32 arithmetic on a parameter folds into an ascending bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\x41\x03\x6a\xad" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["5"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c33: an extended i32 parameter feeds a countdown init" {
  let body = b"\x01\x01\x7e" + b"\x20\x00\xad\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7d\x22\x01\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["6"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c33: an i32 parameter without an argument stays unknown" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\xad\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc12_test_i32_param_module(body), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c33: a written i32 parameter stays unknown" {
  let body = b"\x01\x01\x7e" + b"\x41\x07\x21\x00" + b"\x42\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\xad\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(body), "run", ["5"],
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c33: a propagated i32 parameter folds a callee i64 bound" {
  let helper = b"\x01\x01\x7e" + b"\x42\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\xad\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + b"\x41\x05\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, helper, false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c34: an i64 rotl folds an ascending bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x42\x01\x42\x02\x89\x42\x02\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c34: an i64 rotr folds an ascending bound" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x42\x04\x42\x01\x8a\x42\x04\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c34: an i64 rotl into the sign bit stays unknown" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x42\x01\x42\x3f\x89" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c34: an i64 rotr into the sign bit stays unknown" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x42\x01\x42\x01\x8a" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c34: the i64 rotate amount uses the low six bits" {
  let body = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x42\x01\x42\xc1\x00\x89\x42\x04\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c34: an i64 rotl feeds a countdown init" {
  let body = b"\x01\x01\x7e" +
    b"\x42\x01\x42\x02\x89\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(gc4_test_module(body, 1, 0), "run")
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// 两个函数体的测试模块：`run` 导出为函数 0，`run` 与辅助函数体的类型由
/// 调用方给出。
fn gc37_test_module(
  root_type : Bytes,
  helper_type : Bytes,
  root_body : Bytes,
  helper_body : Bytes,
) -> Bytes {
  let types = b"\x02" + root_type + helper_type
  let funcs = b"\x02\x00\x01"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x02" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// i64 参数的规范递减被调函数体：局部 1 从参数递减，步长 2。
fn gc37_test_i64_countdown_body() -> Bytes {
  b"\x01\x01\x7e" + b"\x20\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x01\x42\x02\x7d\x22\x01\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
/// i64 参数的规范递增被调函数体：上界为参数加一，步长 2。
fn gc37_test_i64_ascending_body() -> Bytes {
  b"\x01\x01\x7e" + b"\x42\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\x42\x01\x7c" +
  b"\x54\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
/// 混合 `(i32, i64)` 参数的递减被调函数体：局部 2 从第二个参数递减。
fn gc37_test_mixed_countdown_body() -> Bytes {
  b"\x01\x01\x7e" + b"\x20\x01\x21\x02" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x02\x42\x02\x7d\x22\x02\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c37: a constant i64 argument bounds an i64 callee" {
  let root = b"\x00" + gc7_test_site() + b"\x42\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.site_count, 2)
  assert_eq(shape.static_cost_total, 4L)
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.reachable_site_count, 2)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.max_body_executions, 1L)
}

///|
test "gc c37: an i64 callee ascending bound follows the argument" {
  let root = b"\x00" + gc7_test_site() + b"\x42\x05\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, gc37_test_i64_ascending_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c37: i64 arithmetic at the call site bounds the callee" {
  let root = b"\x00" + gc7_test_site() + b"\x42\x03\x42\x02\x7c\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, gc37_test_i64_ascending_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c37: a mixed i32/i64 tuple bounds the callee" {
  let root = b"\x00" + gc7_test_site() + b"\x41\x07\x42\x06\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x02\x7f\x7e\x01\x7f",
      root, gc37_test_mixed_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c37: a root i64 parameter forwards to the callee" {
  let root = b"\x00" + gc7_test_site() + b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc37_test_module(
      b"\x60\x01\x7e\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, gc37_test_i64_ascending_body(),
    ),
    "run",
    ["5"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c38: a zero i64 argument feeds the ascending bound" {
  let root = b"\x00" + gc7_test_site() + b"\x42\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, gc37_test_i64_ascending_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c37: a written i64 callee parameter stays unknown" {
  let root = b"\x00" + gc7_test_site() + b"\x42\x06\x10\x01\x0b"
  let helper = b"\x01\x01\x7e" + b"\x42\x06\x21\x00" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x42\x02\x7d\x22\x01\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, helper,
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// i32 参数的规范递增被调函数体：上界为参数加一，步长 2。
fn gc37_test_i32_ascending_body() -> Bytes {
  b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x01\x41\x02\x6a\x22\x01" + b"\x20\x00\x41\x01\x6a" +
  b"\x49\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c37: a true i64 comparison at the call site feeds an i32 slot" {
  let root = b"\x00" + gc7_test_site() +
    b"\x42\x06\x42\x07\x54\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7f\x01\x7f",
      root, gc37_test_i32_ascending_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c38: a false i64 comparison at the call site feeds a zero i32 slot" {
  let root = b"\x00" + gc7_test_site() +
    b"\x42\x06\x42\x05\x54\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7f\x01\x7f",
      root, gc37_test_i32_ascending_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// i32 参数的规范递减被调函数体：初值为参数，步长 2。
fn gc38_test_i32_countdown_body() -> Bytes {
  b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
/// 双 i32 参数的规范递减被调函数体：初值为第一个参数，第二个参数不参与循环。
fn gc38_test_two_param_countdown_body() -> Bytes {
  b"\x01\x01\x7f" + b"\x20\x00\x21\x02" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x02\x41\x02\x6b\x22\x02\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
/// i32 参数的规范递增被调函数体：上界恰为参数，步长 2。
fn gc38_test_i32_direct_ascending_body() -> Bytes {
  b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x01\x41\x02\x6a\x22\x01" + b"\x20\x00" +
  b"\x49\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c38: a zero second slot keeps the tuple known" {
  let root = b"\x00" + gc7_test_site() + b"\x41\x04\x41\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x02\x7f\x7f\x01\x7f",
      root, gc38_test_two_param_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c38: a zero-valued local plus a constant feeds the callee" {
  let root = b"\x01\x01\x7f" + gc7_test_site() +
    b"\x41\x00\x21\x00" + b"\x20\x00\x41\x04\x6a\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7f\x01\x7f",
      root, gc38_test_i32_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c38: a zero root argument plus a constant feeds the callee" {
  let root = b"\x00" + gc7_test_site() + b"\x20\x00\x41\x04\x6a\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc37_test_module(
      b"\x60\x01\x7f\x01\x7f", b"\x60\x01\x7f\x01\x7f",
      root, gc38_test_i32_countdown_body(),
    ),
    "run",
    ["0"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c38: a zero i64 eqz folds to one at the call site" {
  let root = b"\x00" + gc7_test_site() + b"\x42\x00\x50\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7f\x01\x7f",
      root, gc37_test_i32_ascending_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c38: a zero-valued i64 local plus a constant feeds the callee" {
  let root = b"\x01\x01\x7e" + gc7_test_site() +
    b"\x42\x00\x21\x00" + b"\x20\x00\x42\x03\x7c\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, gc37_test_i64_ascending_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c38: a zero ascending bound stays loop-cycle" {
  let root = b"\x00" + gc7_test_site() + b"\x41\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7f\x01\x7f",
      root, gc38_test_i32_direct_ascending_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C39：i32 递减初值窗口内的 `local.set`/`local.get` 在窗口内重建已知值。
fn gc39_test_i32_set_get_init_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x02\x41\x02\x21\x01" +
  b"\x41\x02\x20\x01\x6a\x6a\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c39: a set and get inside the i32 init window rebuilds the value" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc39_test_i32_set_get_init_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 12L)
  assert_eq(shape.bound, 12L)
}

///|
/// C39：i32 递增上界窗口内的 `local.tee` 写入非计数器局部后继续求值。
fn gc39_test_i32_tee_bound_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x00\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x02\x6a\x22\x00" +
  b"\x41\x03\x22\x01\x41\x01\x6a" +
  b"\x49\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c39: a tee inside the i32 bound window writes a non-counter local" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc39_test_i32_tee_bound_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// C39：i64 递减初值窗口内的 `local.set`/`local.get` 在窗口内重建已知值。
fn gc39_test_i64_set_get_init_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x42\x02\x42\x02\x21\x01" +
  b"\x42\x02\x20\x01\x7c\x7c\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x42\x01\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c39: a set and get inside the i64 init window rebuilds the value" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc39_test_i64_set_get_init_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 12L)
  assert_eq(shape.bound, 12L)
}

///|
/// C39：i64 递增上界窗口内的 `local.tee` 写入非计数器局部后继续求值。
fn gc39_test_i64_tee_bound_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x42\x00\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x42\x02\x7c\x22\x00" +
  b"\x42\x03\x22\x01\x42\x01\x7c" +
  b"\x54\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c39: a tee inside the i64 bound window writes a non-counter local" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc39_test_i64_tee_bound_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// C39：初值窗口写入循环计数器仍按 `loop-cycle` 拒绝。
fn gc39_test_counter_write_body() -> Bytes {
  b"\x01\x01\x7f" +
  b"\x41\x09\x41\x05\x21\x00\x41\x01\x6a\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c39: a write to the counter inside the window stays loop-cycle" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc39_test_counter_write_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C39：窗口写入未知值后再读取该局部，窗口保持未知。
fn gc39_test_unknown_readback_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x09\x41\x05\x41\x00\x6e\x21\x01" +
  b"\x20\x01\x41\x01\x6a\x6a\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c39: reading back a window-written unknown keeps the loop unbounded" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc39_test_unknown_readback_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C40：入口直线段的后一次已知写入覆盖前一次未知写入。
fn gc40_test_restore_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x02\x21\x01" +
  b"\x41\x7f\x21\x01" +
  b"\x41\x04\x21\x01" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c40: a later known i32 write restores an unknown write" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc40_test_restore_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C40：入口直线段最后一次写入未知，初值保持未知。
fn gc40_test_final_unknown_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x04\x21\x01" +
  b"\x41\x7f\x21\x01" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c40: an unknown final i32 write stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc40_test_final_unknown_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C40：控制流之后的写入使同一直线段内的多次写入失效。
fn gc40_test_late_write_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x04\x21\x01" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() + b"\x41\x02\x21\x01" +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c40: an i32 write after control flow stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc40_test_late_write_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C40：i64 入口直线段的未知写入同样可被后一次已知写入恢复。
fn gc40_test_i64_restore_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x42\x02\x21\x01" +
  b"\x42\x7f\x21\x01" +
  b"\x42\x04\x21\x01" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c40: a later known i64 write restores an unknown write" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc40_test_i64_restore_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// C40：i64 最后一次写入未知时初值保持未知。
fn gc40_test_i64_final_unknown_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x42\x04\x21\x01" +
  b"\x42\x7f\x21\x01" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c40: an unknown final i64 write stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc40_test_i64_final_unknown_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C40：i64 局部在控制流之后的写入同样使该局部未知。
fn gc40_test_i64_late_write_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x42\x04\x21\x01" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() + b"\x42\x02\x21\x01" +
  b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c40: an i64 write after control flow stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc40_test_i64_late_write_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C40：i32 递增上界来自入口直线段中两次写入的局部，取最后一次已知值。
fn gc40_test_double_bound_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x02\x21\x01" +
  b"\x41\x04\x21\x01" +
  b"\x41\x00\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x20\x01" +
  b"\x49\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c40: a twice-written i32 local bounds an ascending loop" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc40_test_double_bound_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// C40：i64 递增上界来自入口直线段中两次写入的局部，取最后一次已知值。
fn gc40_test_i64_double_bound_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x42\x02\x21\x01" +
  b"\x42\x04\x21\x01" +
  b"\x42\x00\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x20\x01" +
  b"\x54\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c40: a twice-written i64 local bounds an ascending loop" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc40_test_i64_double_bound_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// C41：void `if`/`else` 两臂都把同一已知值写入同一 i32 局部，汇合后作为
/// 递减初值。
fn gc41_test_i32_merge_init_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x00\x04\x40" +
  b"\x41\x04\x21\x01\x05\x41\x04\x21\x01\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c41: an i32 if/else merge bounds a countdown loop" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc41_test_i32_merge_init_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C41：void `if`/`else` 两臂写入同一已知值，汇合后作为递增上界。
fn gc41_test_i32_merge_bound_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x00\x04\x40" +
  b"\x41\x04\x21\x01\x05\x41\x04\x21\x01\x0b" +
  b"\x41\x00\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x02\x6a\x22\x00\x20\x01\x49\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c41: an i32 if/else merge bounds an ascending loop" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc41_test_i32_merge_bound_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// C41：两臂写入不同值时汇合点保持未知。
fn gc41_test_i32_merge_differ_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x00\x04\x40" +
  b"\x41\x02\x21\x01\x05\x41\x04\x21\x01\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c41: different i32 arm values stay unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc41_test_i32_merge_differ_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C41：汇合后循环体内再次写入同一局部，汇合值不得穿过循环体。
fn gc41_test_i32_merge_late_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x00\x04\x40" +
  b"\x41\x04\x21\x01\x05\x41\x04\x21\x01\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() + b"\x41\x02\x21\x01" +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c41: an i32 write inside the loop clears the merge" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc41_test_i32_merge_late_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C41：i64 的 void `if`/`else` 汇合值作为递减初值。
fn gc41_test_i64_merge_init_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x41\x00\x04\x40" +
  b"\x42\x04\x21\x01\x05\x42\x04\x21\x01\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c41: an i64 if/else merge bounds a countdown loop" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc41_test_i64_merge_init_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// C41：i64 的 void `if`/`else` 汇合值作为递增上界。
fn gc41_test_i64_merge_bound_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x41\x00\x04\x40" +
  b"\x42\x04\x21\x01\x05\x42\x04\x21\x01\x0b" +
  b"\x42\x00\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x42\x02\x7c\x22\x00\x20\x01\x54\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c41: an i64 if/else merge bounds an ascending loop" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc41_test_i64_merge_bound_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// C41：i64 两臂写入不同值时汇合点保持未知。
fn gc41_test_i64_merge_differ_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x41\x00\x04\x40" +
  b"\x42\x02\x21\x01\x05\x42\x04\x21\x01\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c41: different i64 arm values stay unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc41_test_i64_merge_differ_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C41：i64 汇合后循环体内再次写入同一局部，汇合值不得穿过循环体。
fn gc41_test_i64_merge_late_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x41\x00\x04\x40" +
  b"\x42\x04\x21\x01\x05\x42\x04\x21\x01\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() + b"\x42\x02\x21\x01" +
  b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c41: an i64 write inside the loop clears the merge" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc41_test_i64_merge_late_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C42：无 `else` 的 void `if`，then 臂写入与汇合前相同的已知值。
fn gc42_test_i32_no_else_same_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x04\x21\x01" +
  b"\x41\x00\x04\x40" +
  b"\x41\x04\x21\x01" +
  b"\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c42: a no-else i32 branch keeps the same-value merge" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc42_test_i32_no_else_same_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C42：无 `else` 的 void `if`，then 臂写入与汇合前不同的值。
fn gc42_test_i32_no_else_differ_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x02\x21\x01" +
  b"\x41\x00\x04\x40" +
  b"\x41\x04\x21\x01" +
  b"\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c42: a no-else i32 branch with a different value stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc42_test_i32_no_else_differ_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C42：连续两个 void `if` 汇合，第一个带 `else`、第二个不带。
fn gc42_test_i32_chain_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x00\x04\x40" +
  b"\x41\x04\x21\x01\x05\x41\x04\x21\x01\x0b" +
  b"\x41\x00\x04\x40" +
  b"\x41\x04\x21\x01\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c42: two i32 branch merges chain before the loop" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc42_test_i32_chain_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C42：连续两个 if/else，第二个写入不同值，链在第二个汇合点失败。
fn gc42_test_i32_chain_differ_body() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x00\x04\x40" +
  b"\x41\x04\x21\x01\x05\x41\x04\x21\x01\x0b" +
  b"\x41\x00\x04\x40" +
  b"\x41\x02\x21\x01\x05\x41\x04\x21\x01\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c42: a different second i32 merge clears the chain" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc42_test_i32_chain_differ_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C42：无 `else` 的 i64 汇合，then 臂写入与汇合前相同的值。
fn gc42_test_i64_no_else_same_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x42\x04\x21\x01" +
  b"\x41\x00\x04\x40" +
  b"\x42\x04\x21\x01" +
  b"\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c42: a no-else i64 branch keeps the same-value merge" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc42_test_i64_no_else_same_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// C42：无 `else` 的 i64 汇合，then 臂写入不同值。
fn gc42_test_i64_no_else_differ_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x42\x02\x21\x01" +
  b"\x41\x00\x04\x40" +
  b"\x42\x04\x21\x01" +
  b"\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c42: a no-else i64 branch with a different value stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc42_test_i64_no_else_differ_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C42：连续两个 i64 if/else 汇合同值。
fn gc42_test_i64_chain_body() -> Bytes {
  b"\x01\x02\x7e" +
  b"\x41\x00\x04\x40" +
  b"\x42\x04\x21\x01\x05\x42\x04\x21\x01\x0b" +
  b"\x41\x00\x04\x40" +
  b"\x42\x04\x21\x01\x05\x42\x04\x21\x01\x0b" +
  b"\x20\x01\x21\x00" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c42: two i64 branch merges chain before the loop" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc4_test_module(gc42_test_i64_chain_body(), 1, 0),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
/// C43：单 i32 参数、步长 2 的规范递减被调函数体。
fn gc43_test_i32_helper() -> Bytes {
  b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c43: a same-value branch merge becomes a known call argument" {
  let root = b"\x01\x01\x7f" +
    b"\x41\x00\x04\x40\x41\x04\x21\x00\x05\x41\x04\x21\x00\x0b" +
    b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, gc43_test_i32_helper(), false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c43: a no-else merge becomes a known call argument" {
  let root = b"\x01\x01\x7f" +
    b"\x41\x04\x21\x00" +
    b"\x41\x00\x04\x40\x41\x04\x21\x00\x0b" +
    b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, gc43_test_i32_helper(), false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c43: two entry writes become a known call argument" {
  let root = b"\x01\x01\x7f" +
    b"\x41\x06\x21\x00\x41\x06\x21\x00" +
    b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, gc43_test_i32_helper(), false, false), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c43: a differing branch merge keeps the call argument unknown" {
  let root = b"\x01\x01\x7f" +
    b"\x41\x00\x04\x40\x41\x02\x21\x00\x05\x41\x04\x21\x00\x0b" +
    b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, gc43_test_i32_helper(), false, false), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c43: a write after the read keeps the call argument unknown" {
  let root = b"\x01\x01\x7f" +
    b"\x41\x00\x04\x40\x41\x04\x21\x00\x05\x41\x04\x21\x00\x0b" +
    b"\x20\x00\x10\x01" + b"\x21\x00\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(root, gc43_test_i32_helper(), false, false), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c43: an i64 branch merge becomes a known call argument" {
  let root = b"\x01\x01\x7e" +
    b"\x41\x00\x04\x40\x42\x04\x21\x00\x05\x42\x04\x21\x00\x0b" +
    b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c43: two i64 entry writes become a known call argument" {
  let root = b"\x01\x01\x7e" +
    b"\x42\x06\x21\x00\x42\x06\x21\x00" +
    b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c43: a differing i64 branch merge keeps the call argument unknown" {
  let root = b"\x01\x01\x7e" +
    b"\x41\x00\x04\x40\x42\x02\x21\x00\x05\x42\x04\x21\x00\x0b" +
    b"\x20\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C44：三函数测试模块。`run` 导出为函数 0，零参数常量辅助函数为 1，
/// 计数循环辅助函数为 2。
fn gc44_test_module(
  root_type : Bytes,
  root_body : Bytes,
  const_type : Bytes,
  const_body : Bytes,
  helper_type : Bytes,
  helper_body : Bytes,
) -> Bytes {
  let types = b"\x03" + root_type + const_type + helper_type
  let funcs = b"\x03\x00\x01\x02"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x03" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(const_body.length()) + const_body +
    gc4_test_uleb(helper_body.length()) + helper_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// C44：入口直线段内 `call` 零参数常量函数体，结果写入 i64 局部，再作为
/// 计数循环函数的 i64 实参读取。
fn gc44_test_local_root() -> Bytes {
  b"\x01\x01\x7e" +
  b"\x10\x01\x21\x00" +
  b"\x20\x00\x10\x02\x0b"
}

///|
/// C44：`call` 零参数常量函数体后，结果直接作为计数循环函数的 i64 实参。
fn gc44_test_nested_arg_root() -> Bytes {
  b"\x00\x10\x01\x10\x02\x0b"
}

///|
test "gc c44: a constant call result writes a known i64 local argument" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc44_test_module(
      b"\x60\x00\x01\x7f", gc44_test_local_root(),
      b"\x60\x00\x01\x7e", b"\x00\x42\x04\x0b",
      b"\x60\x01\x7e\x01\x7f", gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
  assert_eq(shape.call_edge_count, 2)
}

///|
test "gc c44: a constant call result becomes a known call argument" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc44_test_module(
      b"\x60\x00\x01\x7f", gc44_test_nested_arg_root(),
      b"\x60\x00\x01\x7e", b"\x00\x42\x04\x0b",
      b"\x60\x01\x7e\x01\x7f", gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
  assert_eq(shape.call_edge_count, 2)
}

///|
test "gc c44: a parameterized constant helper keeps the result unknown" {
  let root = b"\x01\x01\x7e" +
    b"\x42\x04\x10\x01\x21\x00" +
    b"\x20\x00\x10\x02\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc44_test_module(
      b"\x60\x00\x01\x7f", root,
      b"\x60\x01\x7e\x01\x7e", b"\x00\x42\x04\x0b",
      b"\x60\x01\x7e\x01\x7f", gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c48: a pure i64 expression helper body becomes a known result" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc44_test_module(
      b"\x60\x00\x01\x7f", gc44_test_local_root(),
      b"\x60\x00\x01\x7e", b"\x00\x42\x04\x42\x00\x7c\x0b",
      b"\x60\x01\x7e\x01\x7f", gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
  assert_eq(shape.call_edge_count, 2)
}

///|
test "gc c48: an i32 leaf extended to i64 becomes a known result" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc44_test_module(
      b"\x60\x00\x01\x7f", gc44_test_local_root(),
      b"\x60\x00\x01\x7e", b"\x00\x41\x04\xad\x0b",
      b"\x60\x01\x7e\x01\x7f", gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c48: an expression body with local.tee becomes a known result" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc44_test_module(
      b"\x60\x00\x01\x7f", gc44_test_local_root(),
      b"\x60\x00\x01\x7e", b"\x01\x01\x7e\x42\x02\x42\x02\x7e\x22\x00\x0b",
      b"\x60\x01\x7e\x01\x7f", gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c48: an unknown local leaf keeps the result unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc44_test_module(
      b"\x60\x00\x01\x7f", gc44_test_local_root(),
      b"\x60\x00\x01\x7e", b"\x01\x01\x7e\x20\x00\x42\x02\x7c\x0b",
      b"\x60\x01\x7e\x01\x7f", gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c48: an instruction before the expression keeps the result unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc44_test_module(
      b"\x60\x00\x01\x7f", gc44_test_local_root(),
      b"\x60\x00\x01\x7e", b"\x00\x42\x04\x1a\x42\x04\x0b",
      b"\x60\x01\x7e\x01\x7f", gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C48：四函数测试模块。`run`（函数 0）调用纯表达式函数（函数 1）与
/// 计数循环函数（函数 2）；表达式函数体是一条指向常量函数（函数 3）的
/// 直接调用。
fn gc48_test_call_module(
  root_body : Bytes,
  expr_body : Bytes,
  helper_body : Bytes,
  const_body : Bytes,
) -> Bytes {
  let types = b"\x04" + b"\x60\x00\x01\x7f" + b"\x60\x00\x01\x7e" +
    b"\x60\x01\x7e\x01\x7f" + b"\x60\x00\x01\x7e"
  let funcs = b"\x04\x00\x01\x02\x03"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x04" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(expr_body.length()) + expr_body +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(const_body.length()) + const_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c49: a direct call to an unknown callee keeps the result unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc48_test_call_module(
      b"\x00\x10\x01\x10\x02\x0b",
      b"\x00\x10\x03\x0b",
      gc37_test_i64_countdown_body(),
      b"\x01\x01\x7e\x20\x00\x42\x02\x7c\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c49: a direct call to a known callee composes the result" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc48_test_call_module(
      b"\x00\x10\x01\x10\x02\x0b",
      b"\x00\x42\x02\x10\x03\x7c\x0b",
      gc37_test_i64_countdown_body(),
      b"\x00\x42\x02\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
  assert_eq(shape.call_edge_count, 3)
}

///|
/// C49：五函数测试模块。`run`（函数 0）调用表达式函数（函数 1）与计数
/// 循环函数（函数 2）；函数 1 调用表达式函数 3，函数 3 调用常量函数 4。
fn gc49_test_chain_module(
  root_body : Bytes,
  expr_body : Bytes,
  helper_body : Bytes,
  expr3_body : Bytes,
  const_body : Bytes,
) -> Bytes {
  let types = b"\x05" + b"\x60\x00\x01\x7f" + b"\x60\x00\x01\x7e" +
    b"\x60\x01\x7e\x01\x7f" + b"\x60\x00\x01\x7e" + b"\x60\x00\x01\x7e"
  let funcs = b"\x05\x00\x01\x02\x03\x04"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x05" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(expr_body.length()) + expr_body +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(expr3_body.length()) + expr3_body +
    gc4_test_uleb(const_body.length()) + const_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c49: a two-level call chain resolves across passes" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc49_test_chain_module(
      b"\x00\x10\x01\x10\x02\x0b",
      b"\x00\x42\x01\x10\x03\x7c\x0b",
      gc37_test_i64_countdown_body(),
      b"\x00\x42\x01\x10\x04\x7c\x0b",
      b"\x00\x42\x02\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
  assert_eq(shape.call_edge_count, 4)
}

///|
test "gc c49: a mutually recursive call pair keeps the result unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc48_test_call_module(
      b"\x00\x10\x01\x10\x02\x0b",
      b"\x00\x10\x03\x0b",
      gc37_test_i64_countdown_body(),
      b"\x00\x10\x01\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "call-cycle")
}

///|
test "gc c48: a negative expression result keeps the result unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc44_test_module(
      b"\x60\x00\x01\x7f", gc44_test_local_root(),
      b"\x60\x00\x01\x7e", b"\x00\x42\x02\x42\x04\x7d\x0b",
      b"\x60\x01\x7e\x01\x7f", gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c44: a zero constant call result stays outside the loop domain" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc44_test_module(
      b"\x60\x00\x01\x7f", gc44_test_local_root(),
      b"\x60\x00\x01\x7e", b"\x00\x42\x00\x0b",
      b"\x60\x01\x7e\x01\x7f", gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c44: a negative constant helper keeps the result unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc44_test_module(
      b"\x60\x00\x01\x7f", gc44_test_local_root(),
      b"\x60\x00\x01\x7e", b"\x00\x42\x7f\x0b",
      b"\x60\x01\x7e\x01\x7f", gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C45：外层 i64 递减循环体内先写局部 1，再把局部 1 作为直接调用实参。
fn gc45_test_i64_loop_root(after_call : Bytes) -> Bytes {
  b"\x01\x02\x7e" +
  b"\x42\x04\x21\x00" +
  b"\x03\x40" +
  b"\x42\x04\x21\x01" +
  b"\x20\x01\x10\x01\x1a" + after_call +
  b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
/// C45：外层 i32 递减循环体内先写局部 1，再把局部 1 作为直接调用实参。
fn gc45_test_i32_loop_root() -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x04\x21\x00" +
  b"\x03\x40" +
  b"\x41\x04\x21\x01" +
  b"\x20\x01\x10\x01\x1a" +
  b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c45: an i64 loop-body write feeds a direct call argument" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc45_test_i64_loop_root(b""), gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
  assert_eq(shape.reachable_body_count, 2)
  assert_eq(shape.call_edge_count, 1)
  assert_eq(shape.max_body_executions, 2)
}

///|
test "gc c45: a loop-body write after the call still dominates the next read" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc45_test_i64_loop_root(b"\x42\x01\x21\x01"),
      gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c45: an i32 loop-body write feeds a direct call argument" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(gc45_test_i32_loop_root(), b"\x01\x01\x7f" + b"\x20\x00\x21\x01" + b"\x03\x40" + gc7_test_site() + b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" + b"\x0b\x41\x00\x0b", false, false),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c45: two loop-body writes before the call use the last one" {
  let root = b"\x01\x02\x7e" +
    b"\x42\x04\x21\x00" +
    b"\x03\x40" +
    b"\x42\x04\x21\x01\x42\x06\x21\x01" +
    b"\x20\x01\x10\x01\x1a" +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 12L)
  assert_eq(shape.bound, 12L)
}

///|
test "gc c45: a branch before the loop-body read keeps the argument unknown" {
  let root = b"\x01\x02\x7e" +
    b"\x42\x04\x21\x00" +
    b"\x03\x40" +
    b"\x41\x01\x04\x40\x42\x04\x21\x01\x0b" +
    b"\x20\x01\x10\x01\x1a" +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      root, gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C46：外层 i64 递减循环体内执行 `middle` 前缀，再把局部 1 作为直接调用实参。
fn gc46_test_i64_loop_root(middle : Bytes) -> Bytes {
  b"\x01\x02\x7e" +
  b"\x42\x04\x21\x00" +
  b"\x03\x40" + middle +
  b"\x20\x01\x10\x01\x1a" +
  b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
/// C46：外层 i32 递减循环体内执行 `middle` 前缀，再把局部 1 作为直接调用实参。
fn gc46_test_i32_loop_root(middle : Bytes) -> Bytes {
  b"\x01\x02\x7f" +
  b"\x41\x04\x21\x00" +
  b"\x03\x40" + middle +
  b"\x20\x01\x10\x01\x1a" +
  b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c46: a loop-body if/else merge of the same i64 value feeds a call argument" {
  let middle = b"\x41\x01\x04\x40" +
    b"\x42\x04\x21\x01" + b"\x05" + b"\x42\x04\x21\x01" + b"\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc46_test_i64_loop_root(middle), gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c46: differing loop-body if/else values keep the argument unknown" {
  let middle = b"\x41\x01\x04\x40" +
    b"\x42\x04\x21\x01" + b"\x05" + b"\x42\x06\x21\x01" + b"\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc46_test_i64_loop_root(middle), gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c46: a no-else loop-body arm keeping the prior i64 value feeds a call" {
  let middle = b"\x42\x04\x21\x01" +
    b"\x41\x01\x04\x40\x42\x04\x21\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc46_test_i64_loop_root(middle), gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c46: a no-else loop-body arm changing the value keeps the argument unknown" {
  let middle = b"\x42\x04\x21\x01" +
    b"\x41\x01\x04\x40\x42\x06\x21\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc46_test_i64_loop_root(middle), gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c46: a loop-body write after the merge uses the later value" {
  let middle = b"\x41\x01\x04\x40" +
    b"\x42\x04\x21\x01" + b"\x05" + b"\x42\x04\x21\x01" + b"\x0b" +
    b"\x42\x06\x21\x01"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc46_test_i64_loop_root(middle), gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 12L)
  assert_eq(shape.bound, 12L)
}

///|
test "gc c46: a loop-body i32 if/else merge feeds a call argument" {
  let middle = b"\x41\x01\x04\x40" +
    b"\x41\x04\x21\x01" + b"\x05" + b"\x41\x04\x21\x01" + b"\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc13_test_module(gc46_test_i32_loop_root(middle), b"\x01\x01\x7f" + b"\x20\x00\x21\x01" + b"\x03\x40" + gc7_test_site() + b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" + b"\x0b\x41\x00\x0b", false, false),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c47: a nested loop-body if/else merge of the same i64 value feeds a call" {
  let inner = b"\x41\x01\x04\x40" +
    b"\x42\x04\x21\x01" + b"\x05" + b"\x42\x04\x21\x01" + b"\x0b"
  let middle = b"\x41\x01\x04\x40" +
    inner + b"\x05" + inner + b"\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc46_test_i64_loop_root(middle), gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c47: differing nested loop-body values keep the argument unknown" {
  let inner = b"\x41\x01\x04\x40" +
    b"\x42\x04\x21\x01" + b"\x05" + b"\x42\x06\x21\x01" + b"\x0b"
  let middle = b"\x41\x01\x04\x40" +
    inner + b"\x05" + inner + b"\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc46_test_i64_loop_root(middle), gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c47: a nested no-else merge inside a loop-body arm keeps the value" {
  let then_arm = b"\x42\x04\x21\x01" +
    b"\x41\x01\x04\x40\x42\x04\x21\x01\x0b"
  let middle = b"\x41\x01\x04\x40" +
    then_arm + b"\x05" + b"\x42\x04\x21\x01" + b"\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc46_test_i64_loop_root(middle), gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c47: three nested loop-body if/else levels keep the same i64 value" {
  let inner = b"\x41\x01\x04\x40" +
    b"\x42\x04\x21\x01" + b"\x05" + b"\x42\x04\x21\x01" + b"\x0b"
  let level = b"\x41\x01\x04\x40" +
    inner + b"\x05" + inner + b"\x0b"
  let middle = b"\x41\x01\x04\x40" +
    level + b"\x05" + level + b"\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc46_test_i64_loop_root(middle), gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c47: a nested merge in a no-else loop-body arm feeds a call argument" {
  let inner = b"\x41\x01\x04\x40" +
    b"\x42\x04\x21\x01" + b"\x05" + b"\x42\x04\x21\x01" + b"\x0b"
  let middle = b"\x42\x04\x21\x01" +
    b"\x41\x01\x04\x40" + inner + b"\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc37_test_module(
      b"\x60\x00\x01\x7f", b"\x60\x01\x7e\x01\x7f",
      gc46_test_i64_loop_root(middle), gc37_test_i64_countdown_body(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C50：双函数测试模块。`run`（函数 0）含规范循环，循环初值或上界窗口
/// 调用纯表达式函数（函数 1）。
fn gc50_test_loop_call_module(
  root_body : Bytes,
  callee_body : Bytes,
) -> Bytes {
  let types = b"\x02" + b"\x60\x00\x01\x7f" + b"\x60\x00\x01\x7e"
  let funcs = b"\x02\x00\x01"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x02" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(callee_body.length()) + callee_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c50: a known call result bounds a countdown init" {
  let root = b"\x01\x01\x7e" + b"\x10\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c50: a known call result bounds an ascending loop" {
  let root = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x10\x01\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x06\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c50: a call result plus a constant bounds an ascending loop" {
  let root = b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x10\x01\x42\x01\x7c" +
    b"\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c50: an unknown call result keeps the init unbounded" {
  let root = b"\x01\x01\x7e" + b"\x10\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(
      root, b"\x01\x01\x7e\x20\x00\x42\x02\x7c\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c50: a zero call result keeps the init unbounded" {
  let root = b"\x01\x01\x7e" + b"\x10\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x00\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C51：带一个全局导出的双函数测试模块。`run` 导出函数 0，名称 `g` 以
/// kind 0x03 导出全局 0；其余布局与 `gc22_test_global_module` 相同。
fn gc51_test_exported_global_module(
  root_body : Bytes,
  helper_body : Bytes,
  global_payload : Bytes,
) -> Bytes {
  let types = b"\x02" + b"\x60\x00\x01\x7f" + b"\x60\x01\x7f\x01\x7f"
  let funcs = b"\x02\x00\x01"
  let exports = b"\x02" + b"\x03\x72\x75\x6e\x00\x00" + b"\x01\x67\x03\x00"
  let code_payload = b"\x02" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x06" + gc4_test_uleb(global_payload.length()) + global_payload +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c51: an unwritten mutable i32 global feeds a call argument" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c51: an unwritten mutable i64 global bounds a countdown init" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7e\x01\x42\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c51: a written mutable global stays unknown" {
  let helper = b"\x01\x01\x7f" + b"\x41\x00\x24\x00" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c51: an exported mutable global stays unknown" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc51_test_exported_global_module(
      root, gc23_test_leaf_body(), b"\x01\x7e\x01\x42\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c52: a same-value mutable i32 write keeps the global known" {
  let helper = b"\x01\x01\x7f" + b"\x41\x06\x24\x00" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c52: a different-value mutable write blocks the global" {
  let helper = b"\x01\x01\x7f" + b"\x41\x05\x24\x00" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c52: an unknown-value mutable write blocks the global" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x24\x00" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c52: a same-value mutable i64 write keeps the global known" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let helper = b"\x00\x42\x06\x24\x00\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7e\x01\x42\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c52: a different-value i64 write blocks the global" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x06\x10\x01\x1a\x41\x00\x0b"
  let helper = b"\x00\x42\x05\x24\x00\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7e\x01\x42\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c53: a constant-folded i32 sum write keeps the global known" {
  let helper = b"\x01\x01\x7f" + b"\x41\x06\x41\x00\x6a\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c53: a constant-folded i32 product write keeps the global known" {
  let helper = b"\x01\x01\x7f" + b"\x41\x02\x41\x03\x6c\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c53: a constant-folded write of another value blocks the global" {
  let helper = b"\x01\x01\x7f" + b"\x41\x07\x41\x02\x6b\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c53: a constant-folded i64 product write keeps the global known" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let helper = b"\x00\x42\x03\x42\x02\x7e\x24\x00\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7e\x01\x42\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c53: a local-valued write window blocks the global" {
  let helper = b"\x01\x01\x7f" + b"\x20\x00\x41\x00\x6a\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c53: a constant comparison write keeps the global known" {
  let helper = b"\x01\x01\x7f" + b"\x41\x06\x41\x06\x46\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x01\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c54: a same-run local write feeds a global arg" {
  let helper = b"\x02\x01\x7f\x01\x7f" + b"\x41\x06\x21\x01\x20\x01\x24\x00" +
    b"\x41\x00\x21\x02" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x02\x41\x02\x6a\x22\x02\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c54: a forwarded local combines with constants" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let helper = b"\x01\x01\x7f" + b"\x41\x06\x21\x01\x20\x01\x41\x00\x6a\x24\x00" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c54: a tee-written local is forwarded to the global" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let helper = b"\x01\x01\x7f" + b"\x41\x06\x22\x01\x1a\x20\x01\x24\x00" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c54: a forwarded i64 product keeps the global known" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let helper = b"\x01\x01\x7e" + b"\x42\x03\x42\x02\x7e\x21\x01\x20\x01\x24\x00" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7e\x01\x42\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c55: a write inside a block is not an entry write" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x06\x10\x01\x1a\x41\x00\x0b"
  let helper = b"\x01\x01\x7f" + b"\x02\x40\x41\x06\x21\x01\x0b\x20\x01\x24\x00" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c55: an entry write survives a block barrier" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let helper = b"\x01\x01\x7f" + b"\x41\x06\x21\x01\x02\x40\x20\x01\x24\x00\x0b" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c55: an entry i64 write survives a block barrier" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let helper = b"\x01\x01\x7e" + b"\x42\x06\x21\x01\x02\x40\x20\x01\x24\x00\x0b" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7e\x01\x42\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c56: two entry writes with the same value stay known" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let helper = b"\x01\x01\x7f" +
    b"\x41\x06\x21\x01\x41\x06\x21\x01\x02\x40\x20\x01\x24\x00\x0b" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c56: a branch write with the same value stays known" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let helper = b"\x01\x01\x7f" +
    b"\x41\x06\x21\x01\x02\x40\x41\x00\x04\x40\x41\x06\x21\x01\x0b" +
    b"\x20\x01\x24\x00\x0b" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c56: two entry writes with different values block" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x06\x10\x01\x1a\x41\x00\x0b"
  let helper = b"\x01\x01\x7f" +
    b"\x41\x06\x21\x01\x41\x04\x21\x01\x02\x40\x20\x01\x24\x00\x0b" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c56: a later block write with a different value blocks" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x06\x10\x01\x1a\x41\x00\x0b"
  let helper = b"\x01\x01\x7f" +
    b"\x41\x06\x21\x01\x02\x40\x41\x04\x21\x01\x0b\x20\x01\x24\x00" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c56: two entry i64 writes with the same value stay known" {
  let root = b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let helper = b"\x01\x01\x7e" +
    b"\x42\x06\x21\x01\x42\x06\x21\x01\x02\x40\x20\x01\x24\x00\x0b" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7e\x01\x42\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c55: a different sole entry write blocks the global" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x06\x10\x01\x1a\x41\x00\x0b"
  let helper = b"\x01\x01\x7f" + b"\x41\x04\x21\x01\x02\x40\x20\x01\x24\x00\x0b" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c55: a sole write after the read is not used" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x06\x10\x01\x1a\x41\x00\x0b"
  let helper = b"\x01\x01\x7f" +
    b"\x02\x40\x20\x01\x24\x00\x0b\x41\x06\x21\x01" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c54: the nearest same-run local write wins" {
  let root = b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x06\x10\x01\x1a\x41\x00\x0b"
  let helper = b"\x01\x01\x7f" + b"\x41\x06\x21\x01\x41\x07\x21\x01\x20\x01\x24\x00" +
    b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, helper, b"\x01\x7f\x01\x41\x06\x0b"),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}


///|
test "gc c57: an immutable global source keeps a global arg" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x00\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c57: an immutable i64 global source keeps the global known" {
  let root = b"\x01\x01\x7e" + b"\x23\x01\x24\x00" +
    b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let helper = b"\x00\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7e\x01\x42\x06\x0b\x7e\x00\x42\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c58: a never-written mutable global source keeps the global known" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c58: a same-value write keeps a mutable global source known" {
  let helper = b"\x01\x01\x7f" + b"\x41\x06\x24\x01" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c58: a different-value write blocks a mutable global source" {
  let helper = b"\x01\x01\x7f" + b"\x41\x04\x24\x01" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c58: a same-value mutable cycle keeps the global known" {
  let helper = b"\x01\x01\x7f" +
    b"\x23\x02\x24\x01" + b"\x23\x01\x24\x02" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c58: a cycle with a different initializer blocks the global" {
  let helper = b"\x01\x01\x7f" +
    b"\x23\x02\x24\x01" + b"\x23\x01\x24\x02" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x04\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c59: an unreachable write after return does not block a mutable source" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0f\x41\x04\x24\x01\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c59: an unreachable write after br does not block a mutable source" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x02\x40\x0c\x00\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c59: a write after br_if stays reachable and blocks a mutable source" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x02\x40\x41\x00\x0d\x00\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c59: an unreachable i64 write does not block a mutable source" {
  let root = b"\x01\x01\x7e" + b"\x23\x01\x24\x00" +
    b"\x23\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0f\x42\x04\x24\x01\x0b"
  let helper = b"\x00\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7e\x01\x42\x06\x0b\x7e\x01\x42\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c60: a false constant if leaves the then write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x04\x40\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c60: a true constant if leaves the else write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x01\x04\x40\x05\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c60: a true constant if keeps the then write reachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x01\x04\x40\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c60: an unknown condition keeps both if arms reachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x20\x00\x04\x40\x05\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c61: a nonzero constant br_if makes the following write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x02\x40\x41\x01\x0d\x00\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c61: a zero constant br_if keeps the following write reachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x02\x40\x41\x00\x0d\x00\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c61: an unknown br_if condition keeps the following write reachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x02\x40\x20\x00\x0d\x00\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c62: a false constant comparison if leaves the then write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x01\x41\x00\x46\x04\x40\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c62: a false constant eqz if leaves the then write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x01\x45\x04\x40\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c62: a taken constant arithmetic br_if leaves the following write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x02\x40\x41\x01\x41\x01\x6a\x0d\x00\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c62: a div-by-zero condition keeps both if arms reachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x01\x41\x00\x6e\x04\x40\x05\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c63: a false i64 comparison if leaves the then write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x42\x01\x42\x02\x51\x04\x40\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c63: a true i64 comparison if leaves the else write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x42\x01\x42\x02\x53\x04\x40\x05\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c63: an extended i32 constant comparison if leaves the else write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x01\xac\x42\x02\x53\x04\x40\x05\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c63: a negative i64 constant condition keeps both if arms reachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x42\x7f\x50\x04\x40\x05\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c64: an immutable zero global condition leaves the then write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x23\x02\x04\x40\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x00\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c64: an immutable one global condition leaves the else write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x23\x02\x04\x40\x05\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x00\x41\x01\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c64: an immutable one global br_if makes the following write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x02\x40\x23\x02\x0d\x00\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x00\x41\x01\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c64: an immutable zero i64 global with eqz leaves the else write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x23\x02\x50\x04\x40\x05\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7e\x00\x42\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c72: a never-written mutable zero global condition leaves the then write unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x23\x02\x04\x40\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c64: a negative immutable global condition keeps both if arms reachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x23\x02\x04\x40\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x00\x41\x7f\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c64: an immutable true global condition keeps the then write reachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x23\x02\x04\x40\x41\x04\x24\x01\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x00\x41\x01\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c57: a different immutable source blocks the global" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      root,
      helper,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x00\x41\x04\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C65 三函数模块：导出的 `run`、由 `run` 直接调用的 `helper`，以及可选的
/// `writer` 入口。`writer` 未进入入口时其函数体不执行；`writer_exported`
/// 把 `writer` 作为函数导出，`writer_start` 把它设为 start，`table_element`
/// 增加一张 funcref 表与引用 `writer` 的活动元素段（无间接调用）。全局节
/// 由调用方给出。
fn gc65_test_module(
  root_body : Bytes,
  helper_body : Bytes,
  writer_body : Bytes,
  global_payload : Bytes,
  writer_exported : Bool,
  writer_start : Bool,
  table_element : Bool,
) -> Bytes {
  let types = b"\x03\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x00\x00"
  let funcs = b"\x03\x00\x01\x02"
  let exports = if writer_exported {
    b"\x02\x03\x72\x75\x6e\x00\x00\x05\x77\x72\x69\x74\x65\x00\x02"
  } else {
    b"\x01\x03\x72\x75\x6e\x00\x00"
  }
  let table = if table_element {
    b"\x04\x04\x01\x70\x00\x01"
  } else {
    b""
  }
  let start = if writer_start {
    b"\x08\x01\x02"
  } else {
    b""
  }
  let elem = if table_element {
    b"\x09\x07\x01\x00\x41\x00\x0b\x01\x02"
  } else {
    b""
  }
  let code_payload = b"\x03" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(writer_body.length()) + writer_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  table +
  b"\x06" + gc4_test_uleb(global_payload.length()) + global_payload +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  start + elem +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c65: an uncalled writer body does not block the global" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc65_test_module(
      root,
      helper,
      writer,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
      false,
      false,
      false,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c65: an uncalled writer with two writes does not block the global" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x41\x05\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc65_test_module(
      root,
      helper,
      writer,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
      false,
      false,
      false,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c65: an uncalled writer with branch writes does not block the global" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x00\x04\x40\x41\x04\x24\x00\x0b" +
    b"\x41\x01\x04\x40\x41\x05\x24\x00\x0b\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc65_test_module(
      root,
      helper,
      writer,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
      false,
      false,
      false,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c65: an exported writer still blocks the global" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc65_test_module(
      root,
      helper,
      writer,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
      true,
      false,
      false,
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c65: a start writer still blocks the global" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc65_test_module(
      root,
      helper,
      writer,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
      false,
      true,
      false,
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c65: a directly called writer still blocks the global" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x10\x02\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc65_test_module(
      root,
      helper,
      writer,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
      false,
      false,
      false,
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c66: an unexported table and element segment leave the uncalled writer unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc65_test_module(
      root,
      helper,
      writer,
      b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b",
      false,
      false,
      true,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C66 表与元素段模块：导出的 `run`、由 `run` 直接调用的 `helper`、未被调用
/// 的 `writer`，一张 funcref 表与引用 `writer` 的活动元素段。表可以导出
/// （`export_table`）或导入（`import_table`），两者都使入口前提失败；不导出、
/// 不导入时表项只有模块内 `table.get` 能读取。
fn gc66_test_module(
  root_body : Bytes,
  helper_body : Bytes,
  writer_body : Bytes,
  export_table : Bool,
  import_table : Bool,
  element : Bool,
) -> Bytes {
  let types = b"\x03\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x00\x00"
  let funcs = b"\x03\x00\x01\x02"
  let imports = if import_table {
    b"\x02\x09\x01\x01\x6d\x01\x74\x01\x70\x00\x01"
  } else {
    b""
  }
  let table = if import_table {
    b""
  } else {
    b"\x04\x04\x01\x70\x00\x01"
  }
  let globals = b"\x06\x0b\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b"
  let export_items : Array[Bytes] = [b"\x03\x72\x75\x6e\x00\x00"]
  if export_table {
    export_items.push(b"\x03\x74\x61\x62\x01\x00")
  }
  let mut export_body = b""
  let mut e = 0
  while e < export_items.length() {
    export_body = export_body + export_items[e]
    e = e + 1
  }
  let export_payload = gc4_test_uleb(export_items.length()) + export_body
  let exports = b"\x07" + gc4_test_uleb(export_payload.length()) +
    export_payload
  let elem = if element {
    b"\x09\x07\x01\x00\x41\x00\x0b\x01\x02"
  } else {
    b""
  }
  let code_payload = b"\x03" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(writer_body.length()) + writer_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  imports +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  table + globals + exports + elem +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c66: an exported table keeps the whole-module scan" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc66_test_module(root, helper, writer, true, false, true),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c66: a table.get keeps the whole-module scan" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x41\x00\x25\x00\x1a" +
    b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc66_test_module(root, helper, writer, false, false, true),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c66: an imported table keeps the whole-module scan" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc66_test_module(root, helper, writer, false, true, true),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c67: an exported empty table leaves the uncalled writer unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc66_test_module(root, helper, writer, true, false, false),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c67: table.get on an empty table leaves the uncalled writer unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x41\x00\x25\x00\x1a" +
    b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc66_test_module(root, helper, writer, false, false, false),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c67: an imported empty table leaves the uncalled writer unreachable" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc66_test_module(root, helper, writer, false, true, false),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C68 表与元素段模块：导出的 `run`、由 `run` 直接调用的 `helper`、未被调用
/// 的 `writer`，一张 funcref 表（可导出或导入）与调用方给出的元素节载荷。
fn gc68_test_module(
  root_body : Bytes,
  helper_body : Bytes,
  writer_body : Bytes,
  export_table : Bool,
  import_table : Bool,
  elem : Bytes,
) -> Bytes {
  let types = b"\x03\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x00\x00"
  let funcs = b"\x03\x00\x01\x02"
  let imports = if import_table {
    b"\x02\x09\x01\x01\x6d\x01\x74\x01\x70\x00\x01"
  } else {
    b""
  }
  let table = if import_table {
    b""
  } else {
    b"\x04\x04\x01\x70\x00\x01"
  }
  let globals = b"\x06\x0b\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b"
  let export_items : Array[Bytes] = [b"\x03\x72\x75\x6e\x00\x00"]
  if export_table {
    export_items.push(b"\x03\x74\x61\x62\x01\x00")
  }
  let mut export_body = b""
  let mut e = 0
  while e < export_items.length() {
    export_body = export_body + export_items[e]
    e = e + 1
  }
  let export_payload = gc4_test_uleb(export_items.length()) + export_body
  let exports = b"\x07" + gc4_test_uleb(export_payload.length()) +
    export_payload
  let code_payload = b"\x03" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(writer_body.length()) + writer_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  imports +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  table + globals + exports + elem +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c68: an exported table's element target keeps the closure closed" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc68_test_module(
      root,
      helper,
      writer,
      true,
      false,
      b"\x09\x07\x01\x00\x41\x00\x0b\x01\x02",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c68: an imported table's element target keeps the closure closed" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc68_test_module(
      root,
      helper,
      writer,
      false,
      true,
      b"\x09\x07\x01\x00\x41\x00\x0b\x01\x02",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c68: an expression element segment contributes its ref.func target" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc68_test_module(
      root,
      helper,
      writer,
      true,
      false,
      b"\x09\x09\x01\x04\x41\x00\x0b\x01\xd2\x02\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c68: a passive element segment contributes its target" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc68_test_module(
      root,
      helper,
      writer,
      true,
      false,
      b"\x09\x05\x01\x01\x00\x01\x02",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c68: an unsupported element expression falls back to the whole-module scan" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let writer = b"\x00\x41\x04\x24\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc68_test_module(
      root,
      helper,
      writer,
      true,
      false,
      b"\x09\x09\x01\x04\x41\x00\x0b\x01\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C69 私有表模块：导出的 `run`、由 `run` 直接调用的 `helper`、未调用且写
/// 全局 0 的 `poison`、元素段指向的无害 `extra`，一张不导出、不导入的表与
/// 调用方给出的元素节载荷。函数 0、1、2、3 依次为 run、helper、poison、
/// extra；表项只有 `table.get` 能读取。
fn gc69_test_module(
  root_body : Bytes,
  helper_body : Bytes,
  poison_body : Bytes,
  extra_body : Bytes,
  elem : Bytes,
) -> Bytes {
  let types = b"\x03\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x00\x00"
  let funcs = b"\x04\x00\x01\x02\x02"
  let table = b"\x04\x04\x01\x70\x00\x01"
  let globals = b"\x06\x10\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b" +
    b"\x70\x00\xd0\x70\x0b"
  let exports = b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x04" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(poison_body.length()) + poison_body +
    gc4_test_uleb(extra_body.length()) + extra_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  table + globals + exports + elem +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
test "gc c69: table.get on a private table makes the element target an entry" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x41\x00\x25\x00\x1a" +
    b"\x23\x00\x10\x01\x0b"
  let poison = b"\x00\x41\x04\x24\x00\x0b"
  let extra = b"\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc69_test_module(
      root,
      helper,
      poison,
      extra,
      b"\x09\x07\x01\x00\x41\x00\x0b\x01\x03",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c69: an element target that writes a global still blocks it" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x41\x00\x25\x00\x1a" +
    b"\x23\x00\x10\x01\x0b"
  let poison = b"\x00\x41\x04\x24\x00\x0b"
  let extra = b"\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc69_test_module(
      root,
      helper,
      poison,
      extra,
      b"\x09\x07\x01\x00\x41\x00\x0b\x01\x02",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c69: an unsupported element expression still falls back" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x41\x00\x25\x00\x1a" +
    b"\x23\x00\x10\x01\x0b"
  let poison = b"\x00\x41\x04\x24\x00\x0b"
  let extra = b"\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc69_test_module(
      root,
      helper,
      poison,
      extra,
      b"\x09\x09\x01\x04\x41\x00\x0b\x01\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C70 全局引用模块：导出的 `run`、由 `run` 直接调用的 `helper`、未调用且写
/// 全局 0 的 `poison`、空的第四个函数，一张私有 funcref 表，全局 2 的初始化
/// 表达式由调用方给出，元素节载荷同样由调用方给出。
fn gc70_test_module(
  root_body : Bytes,
  helper_body : Bytes,
  poison_body : Bytes,
  extra_body : Bytes,
  global2_init : Bytes,
  elem : Bytes,
) -> Bytes {
  let types = b"\x03\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x00\x00"
  let funcs = b"\x04\x00\x01\x02\x02"
  let table = b"\x04\x04\x01\x70\x00\x01"
  let globals_payload = b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b" +
    b"\x70\x00" + global2_init
  let globals = b"\x06" + gc4_test_uleb(globals_payload.length()) +
    globals_payload
  let exports = b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x04" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(poison_body.length()) + poison_body +
    gc4_test_uleb(extra_body.length()) + extra_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  table + globals + exports + elem +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
fn gc70_test_elem(payload : Bytes) -> Bytes {
  b"\x09" + gc4_test_uleb(payload.length()) + payload
}

///|
test "gc c70: a global ref.func target keeps the closure closed" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let poison = b"\x00\x41\x04\x24\x00\x0b"
  let extra = b"\x00\x0b"
  let elem = gc70_test_elem(
    b"\x02" + b"\x04\x41\x00\x0b\x01\x23\x02\x0b" +
      b"\x05\x70\x01\xd2\x03\x0b",
  )
  let shape = @gcprofile_legacy.gc_run_shape(
    gc70_test_module(root, helper, poison, extra, b"\xd2\x03\x0b", elem),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c70: a global.get element expression is accepted" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let poison = b"\x00\x41\x04\x24\x00\x0b"
  let extra = b"\x00\x0b"
  let elem = gc70_test_elem(b"\x01\x04\x41\x00\x0b\x01\x23\x02\x0b")
  let shape = @gcprofile_legacy.gc_run_shape(
    gc70_test_module(root, helper, poison, extra, b"\xd0\x70\x0b", elem),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c70: a global ref.func target that writes a global blocks it" {
  let helper = b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let root = b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
  let poison = b"\x00\x41\x04\x24\x00\x0b"
  let extra = b"\x00\x0b"
  let elem = gc70_test_elem(
    b"\x02" + b"\x04\x41\x00\x0b\x01\x23\x02\x0b" +
      b"\x05\x70\x01\xd2\x02\x0b",
  )
  let shape = @gcprofile_legacy.gc_run_shape(
    gc70_test_module(root, helper, poison, extra, b"\xd2\x02\x0b", elem),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C71 夹具的公共循环体：两个 i32 局部（1 为计数器，2 为恒 0 的选择子），
/// 循环体开头是 `block` 与给定的 `br_table` 前缀，随后是规范递增循环尾。
fn gc71_test_body(selector : Bytes, br_table : Bytes) -> Bytes {
  b"\x01\x02\x7f" + b"\x41\x00\x21\x02" + b"\x41\x00\x21\x01" +
  b"\x03\x40" + b"\x02\x40" + selector + br_table + b"\x0b" +
  gc7_test_site() + b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
  b"\x0b\x41\x00\x0b"
}

///|
test "gc c71: a literal br_table index keeps only the selected block target" {
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(
      gc71_test_body(b"\x41\x00", b"\x0e\x01\x00\x01"),
    ),
    "run",
    ["6"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c71: a literal index above the target vector selects the default" {
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(
      gc71_test_body(b"\x41\x01", b"\x0e\x01\x01\x00"),
    ),
    "run",
    ["6"],
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c71: an unknown br_table selector keeps every target" {
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(
      gc71_test_body(b"\x20\x02", b"\x0e\x01\x00\x01"),
    ),
    "run",
    ["6"],
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c71: a negative literal br_table selector keeps every target" {
  let shape = @gcprofile_legacy.gc_run_shape_with_args(
    gc12_test_i32_param_module(
      gc71_test_body(b"\x41\x7f", b"\x0e\x01\x01\x00"),
    ),
    "run",
    ["6"],
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}
///|
/// C72 夹具用的全局导出模块：在 `gc22_test_global_module` 的基础上追加一个
/// 全局索引 2 的导出项 `g`，使宿主可以写入第三个全局。
fn gc72_test_global_export_module(
  root_body : Bytes,
  helper_body : Bytes,
  global_payload : Bytes,
) -> Bytes {
  let types = b"\x02" + b"\x60\x00\x01\x7f" + b"\x60\x01\x7f\x01\x7f"
  let funcs = b"\x02\x00\x01"
  let exports = b"\x02\x03\x72\x75\x6e\x00\x00\x01\x67\x03\x02"
  let code_payload = b"\x02" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01" + gc4_test_uleb(types.length()) + types +
  b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
  b"\x06" + gc4_test_uleb(global_payload.length()) + global_payload +
  b"\x07" + gc4_test_uleb(exports.length()) + exports +
  b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// C72 夹具的根函数体：根站点后读取全局 0 并调用辅助函数。
fn gc72_test_root() -> Bytes {
  b"\x00" + gc7_test_site() + b"\x23\x00\x10\x01\x0b"
}

///|
/// C72 夹具的三个全局：0 与 1 为可变 i32 6，2 为可变 i32 0。
fn gc72_test_globals() -> Bytes {
  b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b"
}

///|
/// C72 全局条件夹具的辅助函数体：入口把全局 1 折叠写入全局 0，规范递增
/// 循环后按给定条件执行写入全局 1 的 `if`。
fn gc72_test_global_helper(condition : Bytes, extra : Bytes) -> Bytes {
  b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
  b"\x41\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
  b"\x0b" + condition + b"\x04\x40\x41\x04\x24\x01\x0b" + extra +
  b"\x41\x00\x0b"
}

///|
/// C72 局部条件夹具的辅助函数体：两个 i32 局部（1 为计数器，2 为入口常量），
/// 循环后按给定条件执行写入全局 1 的 `if`。
fn gc72_test_local_helper(
  stable_init : Bytes,
  condition : Bytes,
  extra : Bytes,
) -> Bytes {
  b"\x01\x02\x7f" + stable_init + b"\x23\x01\x24\x00" +
  b"\x41\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
  b"\x0b" + condition + b"\x04\x40\x41\x04\x24\x01\x0b" + extra +
  b"\x41\x00\x0b"
}

///|
test "gc c72: a reachable differing write keeps the mutable global condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_global_helper(b"\x23\x02", b"\x41\x01\x24\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c72: an exported mutable global stays unknown in conditions" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc72_test_global_export_module(
      gc72_test_root(),
      gc72_test_global_helper(b"\x23\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c72: an uncalled writer does not keep the mutable global condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc65_test_module(
      gc72_test_root(),
      gc72_test_global_helper(b"\x23\x02", b""),
      b"\x00\x41\x01\x24\x02\x0b",
      gc72_test_globals(),
      false,
      false,
      false,
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c72: an entry zero local.get condition leaves the then write unreachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(b"\x41\x00\x21\x02", b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c72: an entry one local.get condition leaves the else write unreachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      b"\x01\x02\x7f" + b"\x41\x01\x21\x02" + b"\x23\x01\x24\x00" +
      b"\x41\x00\x21\x01" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
      b"\x0b\x20\x02\x04\x40\x05\x41\x04\x24\x01\x0b" +
      b"\x41\x00\x0b",
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c72: an entry one local.get br_if condition makes the following write unreachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      b"\x01\x02\x7f" + b"\x41\x01\x21\x02" + b"\x23\x01\x24\x00" +
      b"\x41\x00\x21\x01" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
      b"\x0b\x02\x40\x20\x02\x0d\x00\x41\x04\x24\x01\x0b" +
      b"\x41\x00\x0b",
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c74: a second same-value write after the condition keeps the entry constant" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(b"\x41\x00\x21\x02", b"\x20\x02", b"\x41\x00\x21\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c72: a local copied from a parameter keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(b"\x20\x00\x21\x02", b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c72: an entry i64 local with eqz leaves the then write unreachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      b"\x02\x01\x7f\x01\x7e" + b"\x42\x01\x21\x02" + b"\x23\x01\x24\x00" +
      b"\x41\x00\x21\x01" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
      b"\x0b\x20\x02\x50\x04\x40\x41\x04\x24\x01\x0b" +
      b"\x41\x00\x0b",
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C73 夹具用的不可变 i32 0 第三全局，与 `gc72_test_globals` 仅可变标志不同。
fn gc73_test_immutable_globals() -> Bytes {
  b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x00\x41\x00\x0b"
}

///|
test "gc c73: a constant expression zero local condition leaves the then write unreachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(b"\x41\x02\x41\x02\x6a\x41\x04\x6b\x21\x02",
        b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c73: a constant expression nonzero local condition keeps the write reachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(b"\x41\x01\x41\x02\x6a\x21\x02",
        b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c73: a negative constant expression keeps the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(b"\x41\x02\x41\x05\x6b\x21\x02",
        b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c73: a parameter in the write expression keeps the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(b"\x20\x00\x21\x02", b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c73: a constant expression through local.tee leaves the then write unreachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(b"\x41\x00\x22\x02\x1a", b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c73: two constant expression writes keep the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(
        b"\x41\x00\x21\x02\x41\x01\x21\x02", b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c73: an i64 comparison expression yields an i32 zero condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(b"\x42\x04\x42\x03\x51\x21\x02",
        b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c73: an i64 local from an i64 add expression leaves the then write unreachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      b"\x02\x01\x7f\x01\x7e" + b"\x42\x06\x42\x06\x7c\x21\x02" +
      b"\x23\x01\x24\x00" +
      b"\x41\x00\x21\x01" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
      b"\x0b\x20\x02\x50\x04\x40\x41\x04\x24\x01\x0b" +
      b"\x41\x00\x0b",
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c73: an immutable global leaf in the write expression leaves the then write unreachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(b"\x23\x02\x21\x02", b"\x20\x02", b""),
      gc73_test_immutable_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c73: a written mutable global leaf in the write expression keeps the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc72_test_local_helper(b"\x23\x00\x21\x02", b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c73: a write expression reading another entry local keeps the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      b"\x01\x03\x7f" + b"\x41\x00\x21\x03" + b"\x20\x03\x21\x02" +
      b"\x23\x01\x24\x00" +
      b"\x41\x00\x21\x01" +
      b"\x03\x40" + gc7_test_site() +
      b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
      b"\x0b\x20\x02\x04\x40\x41\x04\x24\x01\x0b" +
      b"\x41\x00\x0b",
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C74 局部条件夹具的辅助函数体：两个 i32 局部（1 为计数器，2 为条件局部），
/// 循环体前可插入额外指令，循环后按给定条件执行写入全局 1 的 `if`。
fn gc74_test_local_helper(
  stable_init : Bytes,
  condition : Bytes,
  loop_extra : Bytes,
  extra : Bytes,
) -> Bytes {
  b"\x01\x02\x7f" + stable_init + b"\x23\x01\x24\x00" +
  b"\x41\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() + loop_extra +
  b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
  b"\x0b" + condition + b"\x04\x40\x41\x04\x24\x01\x0b" + extra +
  b"\x41\x00\x0b"
}

///|
test "gc c74: two same-value entry writes leave the then write unreachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(b"\x41\x00\x21\x02\x41\x00\x21\x02",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c74: same-value writes in both merge arms keep the entry constant" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x00\x21\x02" +
        b"\x41\x01\x04\x40\x41\x00\x21\x02\x05\x41\x00\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c74: a same-value write inside the loop keeps the entry constant" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(b"\x41\x00\x21\x02", b"\x20\x02",
        b"\x41\x00\x21\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c74: a different-value second write keeps the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(b"\x41\x00\x21\x02", b"\x20\x02", b"",
        b"\x41\x01\x21\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c75: same-value merge arms without an entry write establish the local" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x01\x04\x40\x41\x00\x21\x02\x05\x41\x00\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c75: a later same-value write keeps the merge-established local constant" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x01\x04\x40\x41\x00\x21\x02\x05\x41\x00\x21\x02\x0b" +
        b"\x41\x00\x21\x02",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c76: a known-true if without an else establishes the arm constant" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x01\x04\x40\x41\x00\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c76: a known-false if executes only the else arm" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x00\x04\x40\x41\x01\x21\x02\x05\x41\x00\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c76: an unknown condition without an else keeps the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x20\x00\x04\x40\x41\x01\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c76: an unknown condition with differing arms keeps the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x20\x00\x04\x40\x41\x00\x21\x02\x05\x41\x01\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c77: an entry local in the first condition selects the else arm" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x00\x21\x02" +
        b"\x20\x02\x04\x40\x41\x01\x21\x02\x05\x41\x00\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c77: two same-value entry writes feed the first condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x00\x21\x02\x41\x00\x21\x02" +
        b"\x20\x02\x04\x40\x41\x01\x21\x02\x05\x41\x00\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c77: a known-true eqz condition prunes the else arm" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x00\x21\x02" +
        b"\x20\x02\x45\x04\x40\x41\x00\x21\x02\x05\x41\x01\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c77: a reachable else write conflicting with the entry stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x00\x21\x02" +
        b"\x20\x02\x04\x40\x41\x01\x21\x02\x05\x41\x02\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c77: conflicting entry writes keep the first condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x00\x21\x02\x41\x01\x21\x02" +
        b"\x20\x02\x04\x40\x41\x00\x21\x02\x05\x41\x00\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c77: a condition read before its entry write keeps the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x20\x02\x04\x40\x41\x00\x21\x02\x05\x41\x01\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
fn gc77_test_i64_entry_helper() -> Bytes {
  b"\x02\x01\x7f\x01\x7e" +
  b"\x42\x00\x21\x02" +
  b"\x20\x02\x42\x00\x52\x04\x40\x42\x01\x21\x02\x05\x42\x00\x21\x02\x0b" +
  b"\x23\x01\x24\x00" +
  b"\x41\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
  b"\x0b" +
  b"\x20\x02\x42\x00\x52\x04\x40\x41\x04\x24\x01\x0b" +
  b"\x41\x00\x0b"
}

///|
test "gc c77: an i64 entry local feeds the first condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc77_test_i64_entry_helper(),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
fn gc78_test_entry_helper(
  stable_init : Bytes,
  local_decl : Bytes,
  post_cond : Bytes,
  extra : Bytes,
) -> Bytes {
  local_decl + stable_init + b"\x23\x01\x24\x00" +
  b"\x41\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
  b"\x0b" + post_cond + b"\x04\x40\x41\x04\x24\x01\x0b" + extra +
  b"\x41\x00\x0b"
}

///|
test "gc c78: an entry copy feeds the first condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x41\x00\x21\x03" + b"\x20\x03\x21\x02" +
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x03", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c78: an entry expression over an entry local feeds the first condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x41\x00\x21\x03" + b"\x20\x03\x41\x00\x6a\x21\x02" +
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x03", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c78: a two-hop entry copy chain feeds the first condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x41\x00\x21\x04" + b"\x20\x04\x21\x03" + b"\x20\x03\x21\x02" +
        b"\x20\x02\x04\x40\x41\x01\x21\x04\x05\x41\x00\x21\x04\x0b",
        b"\x01\x05\x7f", b"\x20\x04", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c78: an eqz condition over a copied entry local selects the then arm" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x41\x00\x21\x03" + b"\x20\x03\x21\x02" +
        b"\x20\x02\x45\x04\x40\x41\x00\x21\x03\x05\x41\x01\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x03", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c78: an entry copy from a parameter stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x41\x00\x21\x03" + b"\x20\x00\x21\x02" +
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x03", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c78: conflicting entry writes keep the copied condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x41\x00\x21\x03\x41\x01\x21\x03" + b"\x20\x03\x21\x02" +
        b"\x20\x02\x04\x40\x41\x00\x21\x03\x05\x41\x01\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x03", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c78: a reachable differing write after the pruned arm stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x41\x00\x21\x03" + b"\x20\x03\x21\x02" +
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x03", b"\x41\x01\x21\x03"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c78: an entry copy from an unknown global window stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x23\x01\x21\x03" + b"\x20\x03\x21\x02" +
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x03", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c75: nested merge arms keep the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x01\x04\x40\x41\x01\x04\x40\x41\x01\x21\x02\x0b" +
        b"\x05\x41\x00\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c75: a condition read before the merge keeps the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x20\x02\x04\x40\x41\x05\x21\x02" +
        b"\x05\x41\x05\x21\x02\x41\x09\x24\x01\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
fn gc75_test_i64_merge_helper() -> Bytes {
  b"\x02\x01\x7f\x01\x7e" +
  b"\x41\x01\x04\x40\x42\x00\x21\x02\x05\x42\x00\x21\x02\x0b" +
  b"\x23\x01\x24\x00" +
  b"\x41\x00\x21\x01" +
  b"\x03\x40" + gc7_test_site() +
  b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
  b"\x0b" +
  b"\x20\x02\x42\x00\x52\x04\x40\x41\x04\x24\x01\x0b" +
  b"\x41\x00\x0b"
}

///|
test "gc c75: an i64 merge arm constant leaves the then write unreachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc75_test_i64_merge_helper(),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c74: a same-value write from a parameter keeps the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(b"\x41\x00\x21\x02", b"\x20\x02", b"",
        b"\x20\x00\x21\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c76: an unreachable different-value write is ignored" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc74_test_local_helper(
        b"\x41\x00\x21\x02\x41\x00\x04\x40\x41\x01\x21\x02\x0b",
        b"\x20\x02", b"", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c79: a zero-initialized local feeds the first condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x03", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c79: a zero-initialized local feeds a later condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x41\x00\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c79: an i64 zero-initialized local feeds the first condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x03\x50\x04\x40\x41\x00\x21\x02\x05\x41\x01\x21\x02\x0b",
        b"\x02\x02\x7f\x01\x7e", b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c79: a zero-initialized source feeds an entry copy" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x03\x21\x02" +
        b"\x20\x02\x04\x40\x41\x01\x21\x04\x05\x41\x00\x21\x04\x0b",
        b"\x01\x04\x7f", b"\x20\x04", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c79: a parameter stays unknown in the first condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x00\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x03", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c79: a parameter copy stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x00\x21\x02" +
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x03", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c79: a later write keeps the zero-initialized local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x02", b"\x41\x01\x21\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c79: an i64 zero-initialized local feeds a later condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x41\x00\x04\x40\x41\x00\x21\x02\x0b",
        b"\x02\x02\x7f\x01\x7e", b"\x20\x03\x42\x00\x52", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c80: a zero write after the read keeps the later condition at zero" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x02", b"\x41\x00\x21\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c80: a zero write in the dead arm keeps the later condition at zero" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x02\x04\x40\x41\x01\x21\x02\x05\x41\x00\x21\x02\x0b",
        b"\x01\x03\x7f", b"\x20\x02", b""),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c80: an i64 zero write keeps the later condition at zero" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x41\x00\x04\x40\x41\x00\x21\x02\x0b",
        b"\x02\x02\x7f\x01\x7e", b"\x20\x03\x42\x00\x52",
        b"\x42\x00\x21\x03"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c80: two zero writes agree" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x02",
        b"\x41\x00\x21\x02\x41\x00\x21\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c80: a later one write keeps the local unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x02", b"\x41\x01\x21\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c80: conflicting zero and one writes stay unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x02",
        b"\x41\x00\x21\x02\x41\x01\x21\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c80: an unknown window write stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x02", b"\x23\x01\x21\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c80: a parameter zero write stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"\x20\x02\x04\x40\x41\x01\x21\x03\x05\x41\x00\x21\x03\x0b",
        b"\x01\x03\x7f", b"\x20\x00", b"\x41\x00\x21\x00"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C81 夹具的四个全局：0 与 1 为可变 i32 6，2 为可变 i32 0，3 为可变 i64 0。
fn gc81_test_globals_i64() -> Bytes {
  b"\x04\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b" +
  b"\x7e\x01\x42\x00\x0b"
}

///|
test "gc c81: a same-value global write keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x00\x24\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
}

///|
test "gc c81: a differing write in the pruned arm keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02",
        b"\x23\x02\x04\x40\x41\x01\x24\x02\x05\x41\x00\x21\x03\x0b"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
}

///|
test "gc c81: an expression write folding to the initial value keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x00\x41\x00\x6a\x24\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
}

///|
test "gc c81: an i64 global write folding to zero keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x03\x42\x00\x52", b"\x42\x00\x24\x03"),
      gc81_test_globals_i64(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
}

///|
test "gc c81: a differing global write keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x01\x24\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c81: a same-value write followed by a differing write keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02",
        b"\x41\x00\x24\x02\x41\x01\x24\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c81: a write of a known non-initial constant keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x06\x24\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c81: a write of another known global keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x23\x00\x24\x02"),
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C82 夹具的全局节：全局 1 的可变 i32 初始化表达式为扩展常量表达式
/// `4 + 2`，其余与 C72 夹具一致。
fn gc82_test_globals_ext_global_one() -> Bytes {
  b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x04\x41\x02\x6a\x0b\x7f\x01\x41\x00\x0b"
}

///|
/// C82 夹具的全局节：全局 2 的可变 i32 初始化表达式为 `4 - 4`，折叠为 0。
fn gc82_test_globals_ext_global_two() -> Bytes {
  b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x04\x41\x04\x6b\x0b"
}

///|
/// C82 夹具的全局节：全局 2 的初始化表达式 `2 - 4` 折叠为负值，记为未知。
fn gc82_test_globals_ext_negative() -> Bytes {
  b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x02\x41\x04\x6b\x0b"
}

///|
/// C82 夹具的全局节：全局 2 的初始化表达式 `(2^31-1) * 2` 环绕，记为未知。
fn gc82_test_globals_ext_overflow() -> Bytes {
  b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b" +
  b"\x7f\x01\x41\xff\xff\xff\xff\x07\x41\x02\x6c\x0b"
}

///|
/// C82 夹具的全局节：全局 2 的初始化表达式折叠为非常量 6。
fn gc82_test_globals_ext_nonzero() -> Bytes {
  b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x04\x41\x02\x6a\x0b"
}

///|
/// C82 夹具的全局节：全局 2 为不可变 i32，初始化表达式 `4 - 4` 折叠为 0。
fn gc82_test_globals_ext_immutable() -> Bytes {
  b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x00\x41\x04\x41\x04\x6b\x0b"
}

///|
/// C82 夹具的四个全局：全局 3 为可变 i64，初始化表达式 `0 + 0` 折叠为 0。
fn gc82_test_globals_i64_ext() -> Bytes {
  b"\x04\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b" +
  b"\x7e\x01\x42\x00\x42\x00\x7c\x0b"
}

///|
test "gc c82: an extended initializer on a copied global keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x00\x24\x02"),
      gc82_test_globals_ext_global_one(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
}

///|
test "gc c82: an extended write folding to the extended initial value keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x04\x41\x04\x6b\x24\x02"),
      gc82_test_globals_ext_global_two(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
}

///|
test "gc c82: nested extended operands fold to the initial value" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02",
        b"\x41\x04\x41\x02\x41\x02\x6a\x6b\x24\x02"),
      gc82_test_globals_ext_global_two(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
}

///|
test "gc c82: an immutable extended initializer folding to zero keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b""),
      gc82_test_globals_ext_immutable(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
}

///|
test "gc c82: an extended i64 initializer folding to zero keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x03\x42\x00\x52", b"\x42\x00\x24\x03"),
      gc82_test_globals_i64_ext(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
}

///|
test "gc c82: a negative extended initializer stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x00\x24\x02"),
      gc82_test_globals_ext_negative(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c82: a wrapped extended initializer stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x00\x24\x02"),
      gc82_test_globals_ext_overflow(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c82: a differing write to an extended-initialized global stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x00\x24\x02"),
      gc82_test_globals_ext_nonzero(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c82: a differing i64 write to an extended-initialized global stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x03\x42\x00\x52", b"\x42\x01\x24\x03"),
      gc82_test_globals_i64_ext(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C83 夹具模块：三个函数（导出根、条件辅助、非入口写入者）。表节在全局节
/// 之前，元素节在导出节之后，数据节在代码节之后；空字节表示该节缺席。
fn gc83_test_module(
  root_body : Bytes,
  helper_body : Bytes,
  global_payload : Bytes,
  table_payload : Bytes,
  export_table : Bool,
  elem_payload : Bytes,
  memory_payload : Bytes,
  data_payload : Bytes,
  writer_body : Bytes,
) -> Bytes {
  let types = b"\x03" + b"\x60\x00\x01\x7f" + b"\x60\x01\x7f\x01\x7f" +
    b"\x60\x00\x01\x7f"
  let funcs = b"\x03\x00\x01\x02"
  let exports = if export_table {
    b"\x02\x03\x72\x75\x6e\x00\x00\x01\x74\x01\x00"
  } else {
    b"\x01\x03\x72\x75\x6e\x00\x00"
  }
  let code_payload = b"\x03" +
    gc4_test_uleb(root_body.length()) + root_body +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(writer_body.length()) + writer_body
  let mut out = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01" + gc4_test_uleb(types.length()) + types +
    b"\x03" + gc4_test_uleb(funcs.length()) + funcs
  if table_payload.length() > 0 {
    out = out + b"\x04" + gc4_test_uleb(table_payload.length()) + table_payload
  }
  if memory_payload.length() > 0 {
    out = out + b"\x05" + gc4_test_uleb(memory_payload.length()) + memory_payload
  }
  out = out + b"\x06" + gc4_test_uleb(global_payload.length()) + global_payload +
    b"\x07" + gc4_test_uleb(exports.length()) + exports
  if elem_payload.length() > 0 {
    out = out + b"\x09" + gc4_test_uleb(elem_payload.length()) + elem_payload
  }
  out = out + b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
  if data_payload.length() > 0 {
    out = out + b"\x0b" + gc4_test_uleb(data_payload.length()) + data_payload
  }
  out
}

///|
test "gc c83: a private table with an extended element offset keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x00\x24\x02"),
      gc72_test_globals(),
      b"\x01\x70\x00\x07", false,
      b"\x01\x00\x41\x04\x41\x02\x6a\x0b\x01\x02",
      b"", b"",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
}

///|
test "gc c83: an exported table makes the extended element target an entry" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x00\x24\x02"),
      gc72_test_globals(),
      b"\x01\x70\x00\x07", true,
      b"\x01\x00\x41\x04\x41\x02\x6a\x0b\x01\x02",
      b"", b"",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c83: table.get makes the extended element target an entry" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x00\x24\x02"),
      gc72_test_globals(),
      b"\x01\x70\x00\x07", false,
      b"\x01\x00\x41\x04\x41\x02\x6a\x0b\x01\x02",
      b"", b"",
      b"\x00\x41\x00\x25\x00\x1a\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c83: an extended data offset keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x00\x24\x02"),
      gc72_test_globals(),
      b"", false, b"",
      b"\x01\x00\x01",
      b"\x01\x00\x41\x04\x41\x02\x6a\x0b\x00",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
}

///|
test "gc c83: a differing write beside an extended data offset stays unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x01\x24\x02"),
      gc72_test_globals(),
      b"", false, b"",
      b"\x01\x00\x01",
      b"\x01\x00\x41\x04\x41\x02\x6a\x0b\x00",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c84: a wrapped i64 call result bounds an i32 countdown init" {
  let root = b"\x01\x01\x7f" + b"\x10\x01\xa7\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
}

///|
test "gc c84: a wrapped i64 call result bounds an i32 ascending loop" {
  let root = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x10\x01\xa7\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x06\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c84: a wrapped call plus a constant bounds an i32 ascending loop" {
  let root = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x10\x01\xa7\x41\x01\x6a" +
    b"\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c84: an unknown wrapped call result keeps the i32 bound unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x10\x01\xa7\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(
      root, b"\x01\x01\x7e\x20\x00\x42\x02\x7c\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c84: a zero wrapped call result keeps the i32 bound unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x10\x01\xa7\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x00\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c84: a wrapped negative call result keeps the i32 init unbounded" {
  let root = b"\x01\x01\x7f" + b"\x10\x01\xa7\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(
      root, b"\x00\x42\x80\x80\x80\x80\x08\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c85: a non-zero i32 init shortens the ascending trip count" {
  let root = b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x41\x06\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 4L)
  assert_eq(shape.bound, 4L)
  assert_eq(shape.call_edge_count, 0)
}

///|
test "gc c85: an init below the bound yields one execution" {
  let root = b"\x01\x01\x7f" + b"\x41\x04\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x41\x06\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 2L)
}

///|
test "gc c85: an init equal to or above the bound yields one execution" {
  let equal = b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x41\x06\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let above = b"\x01\x01\x7f" + b"\x41\x08\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x41\x06\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  for root in [equal, above] {
    let shape = @gcprofile_legacy.gc_run_shape(
      gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
    )
    assert_eq(shape.shape, "branch-graph")
    assert_eq(shape.expected_charge, 2L)
  }
}

///|
test "gc c85: a wrapped i32 call init shortens the ascending trip count" {
  let root = b"\x01\x01\x7f" + b"\x10\x01\xa7\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x41\x06\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.call_edge_count, 1)
}

///|
test "gc c85: a non-zero i64 init shortens the ascending trip count" {
  let root = b"\x01\x01\x7e" + b"\x42\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x06\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 4L)
}

///|
test "gc c85: an unknown ascending init keeps the loop unbounded" {
  let root = b"\x01\x01\x7f" + b"\x20\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x41\x06\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c86: a signed i32 compare bounds the ascending loop" {
  let zero = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x41\x06\x48\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let nonzero = b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x41\x06\x48\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let expected = [6L, 4L]
  let roots = [zero, nonzero]
  for i in 0..<2 {
    let shape = @gcprofile_legacy.gc_run_shape(
      gc50_test_loop_call_module(roots[i], b"\x00\x42\x04\x0b"), "run",
    )
    assert_eq(shape.shape, "branch-graph")
    assert_eq(shape.shape_reason, "bounded-loop")
    assert_eq(shape.expected_charge, expected[i])
  }
}

///|
test "gc c86: a signed i64 compare bounds the ascending loop" {
  let root = b"\x01\x01\x7e" + b"\x42\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x06\x53\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 4L)
}

///|
test "gc c86: a signed bound that could wrap keeps the i32 loop unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x08\x6a\x22\x00" +
    b"\x41\xfa\xff\xff\xff\x07\x48\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c86: an unknown signed init keeps the ascending loop unbounded" {
  let root = b"\x01\x01\x7f" + b"\x20\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x41\x06\x48\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c87: a signed i32 greater-than bounds a non-divisible countdown" {
  let root = b"\x01\x01\x7f" + b"\x41\x05\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c87: a signed i64 greater-than bounds a non-divisible countdown" {
  let root = b"\x01\x01\x7e" + b"\x42\x05\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x00\x55\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c87: a zero countdown init keeps the loop unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x01\x6b\x22\x00" + b"\x41\x00\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c87: a non-zero comparison constant keeps the countdown unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x05\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x02\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c87: an unknown countdown init keeps the loop unbounded" {
  let root = b"\x01\x01\x7f" + b"\x20\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c88: a known local step bounds an i32 countdown" {
  let root = b"\x01\x02\x7f" + b"\x41\x02\x21\x01" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x20\x01\x6b\x22\x00" + b"\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
test "gc c88: a known local step bounds a signed countdown" {
  let root = b"\x01\x02\x7f" + b"\x41\x02\x21\x01" + b"\x41\x05\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x20\x01\x6b\x22\x00" + b"\x41\x00\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
}

///|
test "gc c88: a known i64 local step bounds a signed countdown" {
  let root = b"\x01\x02\x7e" + b"\x42\x03\x21\x01" + b"\x42\x07\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x20\x01\x7d\x22\x00" + b"\x42\x00\x55\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
}

///|
test "gc c88: a written step local keeps the countdown unbounded" {
  let root = b"\x01\x02\x7f" + b"\x41\x02\x21\x01" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x41\x01\x21\x01" +
    b"\x20\x00\x20\x01\x6b\x22\x00" + b"\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c88: the counter as step keeps the countdown unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x20\x00\x6b\x22\x00" + b"\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c88: a known global step bounds an ascending loop" {
  let root = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x23\x00\x6a\x22\x00" + b"\x41\x06\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc22_test_global_module(root, b"\x00\x41\x00\x0b", b"\x01\x7f\x00\x41\x02\x0b"),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
}

///|
test "gc c88: a zero known step keeps the ascending loop unbounded" {
  let root = b"\x01\x02\x7f" + b"\x41\x00\x21\x01" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x20\x01\x6a\x22\x00" + b"\x41\x06\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c89: a signed non-negative countdown runs one extra iteration" {
  let root = b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x4e\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c89: a non-divisible init adds one floor iteration" {
  let root = b"\x01\x01\x7f" + b"\x41\x05\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x4e\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
}

///|
test "gc c89: an i64 non-negative countdown runs one extra iteration" {
  let root = b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x00\x59\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 8L)
}

///|
test "gc c89: an i64 non-divisible init adds one floor iteration" {
  let root = b"\x01\x01\x7e" + b"\x42\x09\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x04\x7d\x22\x00" + b"\x42\x00\x59\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
}

///|
test "gc c89: a known local step bounds the non-negative countdown" {
  let root = b"\x01\x02\x7f" + b"\x41\x02\x21\x01" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x20\x01\x6b\x22\x00" + b"\x41\x00\x4e\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 8L)
}

///|
test "gc c89: a zero init keeps the non-negative countdown unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x01\x6b\x22\x00" + b"\x41\x00\x4e\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c89: a non-zero comparison constant keeps the countdown unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x02\x4e\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c89: an unknown init keeps the non-negative countdown unbounded" {
  let root = b"\x01\x01\x7f" + b"\x20\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x4e\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c89: the largest i64 init with unit step overflows the bound" {
  let root = b"\x01\x01\x7e" +
    b"\x42\xff\xff\xff\xff\xff\xff\xff\xff\xff\x00\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x01\x7d\x22\x00" + b"\x42\x00\x59\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c90: a greater-than-one countdown stops after the ceil gap" {
  let root = b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x01\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
}

///|
test "gc c90: an equal init runs the greater-than-one countdown once" {
  let root = b"\x01\x01\x7f" + b"\x41\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x01\x6b\x22\x00" + b"\x41\x01\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 2L)
}

///|
test "gc c90: a non-negative countdown against one runs once on equality" {
  let root = b"\x01\x01\x7f" + b"\x41\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x01\x6b\x22\x00" + b"\x41\x01\x4e\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 2L)
}

///|
test "gc c90: an i64 greater-than-one countdown uses the same ceil gap" {
  let root = b"\x01\x01\x7e" + b"\x42\x09\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x04\x7d\x22\x00" + b"\x42\x01\x55\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 4L)
}

///|
test "gc c90: a less-than-zero countdown runs once" {
  let root = b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x48\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 2L)
}

///|
test "gc c90: an i64 less-than-one countdown runs once" {
  let root = b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x01\x53\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 2L)
}

///|
test "gc c90: a less-or-equal-zero countdown runs once" {
  let root = b"\x01\x01\x7f" + b"\x41\x03\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x4c\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 2L)
}

///|
test "gc c90: an i64 less-or-equal-one countdown runs once" {
  let root = b"\x01\x01\x7e" + b"\x42\x04\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x01\x57\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 2L)
}

///|
test "gc c90: an equality check against one adds a second iteration" {
  let root = b"\x01\x01\x7f" + b"\x41\x03\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x01\x46\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 4L)
}

///|
test "gc c90: an i64 equality check against zero adds a second iteration" {
  let root = b"\x01\x01\x7e" + b"\x42\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x00\x51\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 4L)
}

///|
test "gc c90: an inequality check against zero runs to the exact zero" {
  let root = b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x47\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
}

///|
test "gc c90: an i64 inequality check against one runs to the exact hit" {
  let root = b"\x01\x01\x7e" + b"\x42\x05\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x01\x52\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 4L)
}

///|
test "gc c90: a comparison constant above one keeps the countdown unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x02\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c90: a less-than-zero tail that never stops stays unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x01\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x48\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c90: a less-or-equal-zero tail that never stops stays unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x4c\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c90: an inequality that misses the constant stays unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x05\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x47\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c90: an i64 inequality that misses the constant stays unbounded" {
  let root = b"\x01\x01\x7e" + b"\x42\x05\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x42\x03\x7d\x22\x00" + b"\x42\x01\x52\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C91 夹具的公共辅助函数与写入者：辅助函数读取全局 2 作为循环后的条件，
/// 为真时向全局 1 写入 4，循环后把全局 2 写回 0；写入者把全局 2 置 1。
/// 与 C83 夹具逐字节相同，只有表节载荷不同。
fn gc91_test_helper() -> Bytes {
  gc78_test_entry_helper(b"", b"\x01\x03\x7f", b"\x23\x02", b"\x41\x00\x24\x02")
}

///|
test "gc c91: a private table initializer keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      gc72_test_globals(),
      b"\x01\x40\x00\x70\x00\x07\xd2\x02\x0b", false, b"", b"", b"",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c91: an exported table makes the initializer target an entry" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      gc72_test_globals(),
      b"\x01\x40\x00\x70\x00\x07\xd2\x02\x0b", true, b"", b"", b"",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c91: table.get makes the initializer target an entry" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      gc72_test_globals(),
      b"\x01\x40\x00\x70\x00\x07\xd2\x02\x0b", false, b"", b"", b"",
      b"\x00\x41\x00\x25\x00\x1a\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
test "gc c91: a harmless initializer target keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      gc72_test_globals(),
      b"\x01\x40\x00\x70\x00\x07\xd2\x02\x0b", true, b"", b"", b"",
      b"\x00\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
test "gc c91: a ref.null table initializer keeps the condition known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      gc72_test_globals(),
      b"\x01\x40\x00\x70\x00\x07\xd0\x70\x0b", true, b"", b"", b"",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// 对照：导出的普通表没有初始化表达式，也没有元素段，写入者仍不可达。
test "gc c91: an exported plain table without an initializer stays bounded" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      gc72_test_globals(),
      b"\x01\x70\x00\x07", true, b"", b"", b"",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C92 夹具模块：三个函数——导出根 `() -> i32`、带一个 i32 参数并返回 i32 的
/// 辅助函数、零参数被调函数（类型由 `callee_type` 选择，2 为 `() -> i64`、
/// 3 为 `(i32) -> i64`）。没有表与元素段，被调函数只经直接调用进入。
fn gc92_test_module(
  helper_body : Bytes,
  callee_body : Bytes,
  callee_type : Int,
  global_payload : Bytes,
) -> Bytes {
  let types = b"\x04" + b"\x60\x00\x01\x7f" + b"\x60\x01\x7f\x01\x7f" +
    b"\x60\x00\x01\x7e" + b"\x60\x01\x7f\x01\x7e"
  let funcs = b"\x03\x00\x01" + gc4_test_uleb(callee_type)
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x03" +
    gc4_test_uleb(gc72_test_root().length()) + gc72_test_root() +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(callee_body.length()) + callee_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01" + gc4_test_uleb(types.length()) + types +
    b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
    b"\x06" + gc4_test_uleb(global_payload.length()) + global_payload +
    b"\x07" + gc4_test_uleb(exports.length()) + exports +
    b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// C92 辅助函数体：入口把全局 1 写入全局 0，规范递增循环后执行参数给出的
/// 条件，条件为真时向全局 1 写入 4，随后把全局 2 写回 0。
fn gc92_test_helper(condition : Bytes) -> Bytes {
  gc78_test_entry_helper(b"", b"\x01\x03\x7f", condition, b"\x41\x00\x24\x02")
}

///|
/// C92 夹具的四个全局：0 与 1 为可变 i32 6，2 为可变 i32 0，3 由参数给出。
fn gc92_test_globals4(entry3 : Bytes) -> Bytes {
  b"\x04" + b"\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b" +
  entry3
}

///|
/// 条件为 `call 2; i64.eqz`：被调函数返回 5，条件恒假，写入全局 1 的臂
/// 不可达，循环有界 8。
test "gc c92: a known nonzero call result folds the equality condition to false" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\x50"), b"\x00\x42\x05\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// 对照：被调函数返回 0，条件为真，写入 4 可达，全局 1 不是常量。
test "gc c92: a known zero call result keeps the differing write reachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\x50"), b"\x00\x42\x00\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// 条件为 `call 2; i64.const 0; i64.ne`：被调结果 0 时 `0 != 0` 为假。
test "gc c92: an inequality against a zero call result folds to false" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\x42\x00\x52"), b"\x00\x42\x00\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// 对照：被调结果为 5，`5 != 0` 为真，写入可达。
test "gc c92: an inequality against a nonzero call result stays true" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\x42\x00\x52"), b"\x00\x42\x05\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// 条件为 `call 2; i64.const 0; i64.gt_s`：被调结果 0 时 `0 > 0` 为假。
test "gc c92: a signed greater-than against zero folds to false" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\x42\x00\x55"), b"\x00\x42\x00\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// 条件为 `call 2; i32.wrap_i64; i32.eqz`：`i32.wrap_i64`（0xA7）消费已知的
/// i64 调用结果，5 包裹后仍非零，条件假。
test "gc c92: a wrapped known call result folds an i32 condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\xa7\x45"), b"\x00\x42\x05\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// 对照：被调结果 0 包裹后为 0，`eqz` 为真，写入可达。
test "gc c92: a wrapped zero call result keeps the write reachable" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\xa7\x45"), b"\x00\x42\x00\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// 被调函数体是纯表达式 `i64.const 7; i64.const 7; i64.sub`，结果 0，`eqz`
/// 为真。表达式形式的函数体同样得到已知结果。
test "gc c92: a call result from a pure expression body is known" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\x50"), b"\x00\x42\x07\x42\x07\x7d\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// 被调函数读取不可变 i64 全局（初始值 6）：常量来源允许，`eqz(6)` 为假。
test "gc c92: an immutable global call result folds the condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\x50"), b"\x00\x23\x03\x0b", 2,
      gc92_test_globals4(b"\x7e\x00\x42\x06\x0b"),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// 对照：不可变 i64 全局的初始值为 0，`eqz(0)` 为真，写入可达。
test "gc c92: an immutable zero global call result stays true" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\x50"), b"\x00\x23\x03\x0b", 2,
      gc92_test_globals4(b"\x7e\x00\x42\x00\x0b"),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// 对照：被调函数读取可变 i64 全局（初始值 6，函数体内从未被写入）。即使
/// 该全局此刻被 `gc_run_blocked_globals` 证明为常量，结果也不进入条件
/// 窗口——条件窗口与写入不动点互相依赖，放进去会造成循环；这是 C92 的
/// 常量来源切片。判定与 C92 之前相同。
test "gc c92: a call result that reads a mutable global stays out of the condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\x50"), b"\x00\x23\x03\x0b", 2,
      gc92_test_globals4(b"\x7e\x01\x42\x06\x0b"),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C92 对照经 C98 改写：被调函数带一个 i32 参数（类型 3），实参 0 在 C98
/// 的调用上下文中求值为 0，`eqz` 为真，写入全局 1 的臂可达，循环保持
/// loop-cycle；判定与此前相同，但原因从“未知”变为“已知为真”。
test "gc c98: a parameterized call with a zero result folds the condition true" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x41\x00\x10\x02\x50"), b"\x00\x20\x00\xac\x0b", 3,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// 对照：自递归的被调函数拿不到自己的结果，条件未知；直接调用环按既有的
/// `call-cycle` 拒绝。
test "gc c92: a recursive callee keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x10\x02\x50"), b"\x00\x10\x02\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "call-cycle")
}

///|
/// C92 链式常量来源模块：四个函数，被调函数 2 直接调用被调函数 3。
fn gc92_test_chain_module(
  helper_body : Bytes,
  callee1_body : Bytes,
  callee2_body : Bytes,
  global_payload : Bytes,
) -> Bytes {
  let types = b"\x03" + b"\x60\x00\x01\x7f" + b"\x60\x01\x7f\x01\x7f" +
    b"\x60\x00\x01\x7e"
  let funcs = b"\x04\x00\x01\x02\x02"
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x04" +
    gc4_test_uleb(gc72_test_root().length()) + gc72_test_root() +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(callee1_body.length()) + callee1_body +
    gc4_test_uleb(callee2_body.length()) + callee2_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01" + gc4_test_uleb(types.length()) + types +
    b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
    b"\x06" + gc4_test_uleb(global_payload.length()) + global_payload +
    b"\x07" + gc4_test_uleb(exports.length()) + exports +
    b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// 常量来源沿调用链传递：被调函数 2 的结果来自被调函数 3 的常量 5，
/// `eqz(5)` 为假，循环有界。
test "gc c92: a constant result flows through a call chain" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_chain_module(
      gc92_test_helper(b"\x10\x02\x50"),
      b"\x00\x10\x03\x0b",
      b"\x00\x42\x05\x0b",
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// 写入窗口：`global.set 2` 的值来自 `call 2; i32.wrap_i64`，被调函数返回
/// 0 与全局 2 的初始值相同，写入成立，全局 2 保持常量，循环前的条件
/// `global.get 2` 仍为假，循环有界。
test "gc c92: a global write fed by a known call result keeps the global constant" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x10\x02\xa7\x24\x02"),
      b"\x00\x42\x00\x0b", 2, gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// 写入窗口对照：被调函数返回 5，写入 5 与初始值 0 不同，全局 2 被阻止，
/// 条件未知。
test "gc c92: a differing known call result in a write keeps the global unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc78_test_entry_helper(
        b"", b"\x01\x03\x7f", b"\x23\x02", b"\x10\x02\xa7\x24\x02"),
      b"\x00\x42\x05\x0b", 2, gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// `br_if` 条件：`call 2; i64.eqz` 在 `block` 内，条件为真时跳过向全局 1
/// 写入 4 的指令，循环有界；被调函数返回 5 时 `br_if` 不跳，写入可达。
test "gc c92: a true call-result br_if skips the differing write" {
  let body = b"\x01\x03\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x02\x40\x10\x02\x50\x0d\x00\x41\x04\x24\x01\x0b" +
    b"\x41\x00\x24\x02" + b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(body, b"\x00\x42\x00\x0b", 2, gc72_test_globals()),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// `br_if` 对照：被调函数返回 5，条件为假，`br_if` 不跳，写入 4 可达。
test "gc c92: a false call-result br_if keeps the write reachable" {
  let body = b"\x01\x03\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x02\x40\x10\x02\x50\x0d\x00\x41\x04\x24\x01\x0b" +
    b"\x41\x00\x24\x02" + b"\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(body, b"\x00\x42\x05\x0b", 2, gc72_test_globals()),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C92 修正：字面条件窗口里的 `i32.wrap_i64` 是 0xA7（此前不在许可表），
/// `i64.const 5; i32.wrap_i64; i32.eqz` 折叠为假。不带调用结果也能折叠。
test "gc c92: the real i32.wrap_i64 opcode folds a constant condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x42\x05\xa7\x45"), b"\x00\x42\x00\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C92 修正对照：`i64.const 0; i32.wrap_i64; i32.eqz` 为真，写入可达。
test "gc c92: a wrapped zero constant condition stays true" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x42\x00\xa7\x45"), b"\x00\x42\x00\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C92 修正：`i64.extend_i32_u` 是 0xAD（i32 到 i64 扩展）。此前字面窗口把
/// 0xAD 当作 i64 到 i32 包裹，合法的扩展输入因此保持未知；C92 起
/// `i32.const 5; i64.extend_i32_u; i64.eqz` 折叠为假。
test "gc c92: the real i64.extend_i32_u opcode folds a constant condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x41\x05\xad\x50"), b"\x00\x42\x00\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// 对照：`i64.extend_i32_s`（0xAC）的既有语义不变，`i32.const 0` 扩展后
/// `eqz` 为真，写入可达。
test "gc c92: an extended zero constant condition stays true" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc92_test_module(
      gc92_test_helper(b"\x41\x00\xac\x50"), b"\x00\x42\x00\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C93：入口与循环体都把步长局部写成同一个已知值时，递减形状的每轮步长
/// 相同，仍可界定。
test "gc c93: a same-value body write keeps the i32 countdown bounded" {
  let root = b"\x01\x02\x7f" + b"\x41\x02\x21\x01" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x41\x02\x21\x01" +
    b"\x20\x00\x20\x01\x6b\x22\x00" + b"\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
/// C93：i64 递减形状同样接受入口与体内同值的步长写入。
test "gc c93: a same-value body write keeps the i64 countdown bounded" {
  let root = b"\x01\x02\x7e" + b"\x42\x02\x21\x01" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x42\x02\x21\x01" +
    b"\x20\x00\x20\x01\x7d\x22\x00" + b"\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
/// C93：有符号递减形状的体内同值写入同样使循环有界。
test "gc c93: a same-value body write keeps the signed countdown bounded" {
  let root = b"\x01\x02\x7f" + b"\x41\x02\x21\x01" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x41\x02\x21\x01" +
    b"\x20\x00\x20\x01\x6b\x22\x00" + b"\x41\x00\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
/// C93：步长局部没有入口写入时，体内最近一次同值写入经空局部表求值即
/// 可作步长；递增形状从非零初值计数。
test "gc c93: a body-only step write bounds the ascending i32 loop" {
  let root = b"\x01\x02\x7f" + b"\x41\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x41\x02\x21\x01" +
    b"\x20\x00\x20\x01\x6a\x22\x00" + b"\x41\x08\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
/// C93：i64 递增形状的体内同值步长写入同样有界。
test "gc c93: a body-only step write bounds the ascending i64 loop" {
  let root = b"\x01\x02\x7e" + b"\x42\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x42\x02\x21\x01" +
    b"\x20\x00\x20\x01\x7c\x22\x00" + b"\x42\x08\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
/// C93 对照：体内的步长写入读取计数器，空局部表求值未知，保持
/// `loop-cycle`。
test "gc c93: a body step write reading the counter stays unbounded" {
  let root = b"\x01\x02\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x21\x01" +
    b"\x20\x00\x20\x01\x6b\x22\x00" + b"\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C93 对照：体内步长写入为零，至少为 1 的条件不满足，保持
/// `loop-cycle`。只做分析，不执行该模块。
test "gc c93: a zero body step write stays unbounded" {
  let root = b"\x01\x02\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x41\x00\x21\x01" +
    b"\x20\x00\x20\x01\x6b\x22\x00" + b"\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C93 对照：步长写入位于条件分支内，回扫遇到控制指令即停止，不能证明
/// 每轮执行，保持 `loop-cycle`。
test "gc c93: a conditional body step write stays unbounded" {
  let root = b"\x01\x02\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x04\x40\x41\x02\x21\x01\x0b" +
    b"\x20\x00\x20\x01\x6b\x22\x00" + b"\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C93 对照：体内两次步长写入折叠为不同值，结体扫描拒绝，保持
/// `loop-cycle`。
test "gc c93: differing body step writes stay unbounded" {
  let root = b"\x01\x02\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x41\x02\x21\x01\x41\x03\x21\x01" +
    b"\x20\x00\x20\x01\x6b\x22\x00" + b"\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x04\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C94：i64 递减形状的步长槽位是常量来源的零参数 i64 直接调用时，结果为
/// 2，初值 6 整除 2，循环有界。
test "gc c94: a direct i64 call step bounds the i64 countdown" {
  let root = b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x10\x01\x7d\x22\x00" + b"\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x02\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
/// C94：有符号 i64 递减形状同样接受直接调用结果作为步长。
test "gc c94: a direct i64 call step bounds the signed i64 countdown" {
  let root = b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x10\x01\x7d\x22\x00" + b"\x42\x00\x55\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x02\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
/// C94：i64 递增形状的步长槽位也可以直接调用常量来源的被调函数。
test "gc c94: a direct i64 call step bounds the ascending i64 loop" {
  let root = b"\x01\x01\x7e" + b"\x42\x02\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x10\x01\x7c\x22\x00" + b"\x42\x08\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x02\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 6L)
  assert_eq(shape.bound, 6L)
}

///|
/// C94 对照：被调函数结果为 0，步长至少为 1 的条件不满足，保持
/// `loop-cycle`。只做分析，不执行该模块（零步长运行期不终止）。
test "gc c94: a zero call step stays unbounded" {
  let root = b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x10\x01\x7d\x22\x00" + b"\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x00\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C94 对照：i32 形状的包裹调用结果占两个槽位，尾部位置不变式尚未重构，
/// 保持 `loop-cycle`。
test "gc c94: a wrapped i32 call step stays unbounded" {
  let root = b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x20\x00\x10\x01\xa7\x6b\x22\x00" + b"\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x02\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C95：i64 递减尾部由零参数直接调用的已知零结果刷新计数器，首轮刷新后
/// 条件退出，循环恰执行一轮。
test "gc c95: a zero call result refresh bounds the i64 countdown" {
  let root = b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x10\x01\x21\x00\x20\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x00\x0b"), "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 2L)
  assert_eq(shape.bound, 2L)
}

///|
/// C95 对照：刷新值为 1，条件每轮都继续，循环不终止，保持 `loop-cycle`。
/// 只做分析，不执行该模块（运行期不终止）。
test "gc c95: a nonzero call result refresh stays unbounded" {
  let root = b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x10\x01\x21\x00\x20\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x01\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C95 对照：被调函数函数体为 `block` 表达式，结果未知，保持 `loop-cycle`。
test "gc c95: a non-flat refresh callee stays unbounded" {
  let root = b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x10\x01\x21\x00\x20\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x02\x7e\x42\x00\x0b\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C95 对照：循环体内在刷新前还有一次计数器写入，保持 `loop-cycle`。
test "gc c95: an extra counter write keeps the refresh unbounded" {
  let root = b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() + b"\x42\x03\x21\x00" +
    b"\x10\x01\x21\x00\x20\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x00\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C95 对照：刷新写入与条件读取不是同一个计数器局部，保持 `loop-cycle`。
test "gc c95: a refresh of another local stays unbounded" {
  let root = b"\x01\x02\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + gc7_test_site() +
    b"\x10\x01\x21\x01\x20\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
  let shape = @gcprofile_legacy.gc_run_shape(
    gc50_test_loop_call_module(root, b"\x00\x42\x00\x0b"), "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C96：表达式段中的 `ref.func` 目标在表可访问时成为入口，宿主可调用
/// 该写入者，条件全局未知。
test "gc c96: an expression segment naming the writer makes it an entry" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      gc72_test_globals(),
      b"\x01\x70\x00\x07", true,
      b"\x01\x04\x41\x00\x0b\x01\xd2\x02\x0b", b"", b"",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C96 正例：导出表的表达式段指向不写条件全局的函数，条件保持已知。
test "gc c96: an expression segment naming a harmless function stays bounded" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      gc72_test_globals(),
      b"\x01\x70\x00\x07", true,
      b"\x01\x04\x41\x00\x0b\x01\xd2\x02\x0b", b"", b"",
      b"\x00\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C96 对照：私有表且无 `table.get` 时，表达式段目标不进入入口闭包。
test "gc c96: an expression segment on a private table keeps the writer out" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      gc72_test_globals(),
      b"\x01\x70\x00\x07", false,
      b"\x01\x04\x41\x00\x0b\x01\xd2\x02\x0b", b"", b"",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C96 正例：表达式段的 `ref.null` 没有函数目标，条件保持已知。
test "gc c96: an expression segment with ref.null stays bounded" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      gc72_test_globals(),
      b"\x01\x70\x00\x07", true,
      b"\x01\x04\x41\x00\x0b\x01\xd0\x70\x0b", b"", b"",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C96 正例：表达式段的 `global.get` 被接受且不追加函数目标。
test "gc c96: an expression segment with global.get stays bounded" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      b"\x04\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b" +
      b"\x70\x00\xd0\x70\x0b",
      b"\x01\x70\x00\x07", true,
      b"\x01\x04\x41\x00\x0b\x01\x23\x03\x0b", b"", b"",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C96：解析器集合之外的表达式（数值常量）按解析失败返回，入口闭包回退
/// 为全函数体扫描，写入者重新可达；模块本身类型不合法，只做分析。
test "gc c96: an expression outside the parser set falls back to the full scan" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc83_test_module(
      gc72_test_root(),
      gc91_test_helper(),
      gc72_test_globals(),
      b"\x01\x70\x00\x07", true,
      b"\x01\x04\x41\x00\x0b\x01\x41\x00\x0b", b"", b"",
      b"\x00\x41\x01\x24\x02\x41\x00\x0b",
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C96：funcref 段中的 GC 构造指令在常量表达式扫描处按 LF-E002 拒绝。
test "gc c96: a GC constructor in an element expression is LF-E002" {
  let error = try
    @gcprofile_legacy.gc_run_shape(
      gc83_test_module(
        gc72_test_root(),
        gc91_test_helper(),
        gc72_test_globals(),
        b"\x01\x70\x00\x07", true,
        b"\x01\x04\x41\x00\x0b\x01\x41\x01\xfb\x1c\x0b", b"", b"",
        b"\x00\x41\x01\x24\x02\x41\x00\x0b",
      ),
      "run",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected LF-E002")
  }
  assert_eq(error.code(), "LF-E002")
}

///|
/// C96：GC 引用类型在元素段 reftype 处按 LF-E002 拒绝，表达式不可达。
test "gc c96: a GC element reftype is LF-E002" {
  let error = try
    @gcprofile_legacy.gc_run_shape(
      gc83_test_module(
        gc72_test_root(),
        gc91_test_helper(),
        gc72_test_globals(),
        b"", false,
        b"\x01\x05\x63\x6c\x01\x41\x01\xfb\x1c\x0b", b"", b"",
        b"\x00\x41\x01\x24\x02\x41\x00\x0b",
      ),
      "run",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected LF-E002")
  }
  assert_eq(error.code(), "LF-E002")
}

///|
/// C96：core 类型 externref 段中的常量转换表达式同样按 LF-E002 拒绝
/// （类型合法但属于本阶段明确保持拒绝的类别）。
test "gc c96: a constant conversion in an externref segment is LF-E002" {
  let error = try
    @gcprofile_legacy.gc_run_shape(
      gc83_test_module(
        gc72_test_root(),
        gc91_test_helper(),
        gc72_test_globals(),
        b"", false,
        b"\x01\x05\x6f\x01\x41\x01\xfb\x1c\xfb\x1b\x0b", b"", b"",
        b"\x00\x41\x01\x24\x02\x41\x00\x0b",
      ),
      "run",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected LF-E002")
  }
  assert_eq(error.code(), "LF-E002")
}

///|
/// C98 夹具模块：三个函数——导出根 `() -> i32`、带一个 i32 参数并返回 i32
/// 的辅助函数、被调函数（类型由 `callee_type` 选择：2 为 `(i32) -> i64`、
/// 3 为 `(i32) -> (i64, i64)`、4 为 `(i32, i64) -> i64`、5 为
/// `(f32) -> i64`、6 为 `(i64) -> i64`）。被调函数只经直接调用进入。
fn gc98_test_module(
  helper_body : Bytes,
  callee_body : Bytes,
  callee_type : Int,
  global_payload : Bytes,
) -> Bytes {
  let types = b"\x07" + b"\x60\x00\x01\x7f" + b"\x60\x01\x7f\x01\x7f" +
    b"\x60\x01\x7f\x01\x7e" + b"\x60\x01\x7f\x02\x7e\x7e" +
    b"\x60\x02\x7f\x7e\x01\x7e" + b"\x60\x01\x7d\x01\x7e" +
    b"\x60\x01\x7e\x01\x7e"
  let funcs = b"\x03\x00\x01" + gc4_test_uleb(callee_type)
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x03" +
    gc4_test_uleb(gc72_test_root().length()) + gc72_test_root() +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(callee_body.length()) + callee_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01" + gc4_test_uleb(types.length()) + types +
    b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
    b"\x06" + gc4_test_uleb(global_payload.length()) + global_payload +
    b"\x07" + gc4_test_uleb(exports.length()) + exports +
    b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// C98：条件窗口里的带参数直接调用按已知实参求值：`i32.const 5; call 2;
/// i64.eqz`，被调函数把参数符号扩展为 i64 后返回 5，`eqz` 为假，写入
/// 全局 1 的臂不可达，循环有界 8。
test "gc c98: a parameterized call with a known nonzero result folds the condition false" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc92_test_helper(b"\x41\x05\x10\x02\x50"), b"\x00\x20\x00\xac\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C98：实参 0 时被调函数的 i64 结果来自参数运算 `(0 + 1)`，结果 1，
/// `eqz` 为假，循环同样有界。
test "gc c98: a parameterized callee computes over a zero argument" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc92_test_helper(b"\x41\x00\x10\x02\x50"),
      b"\x00\x20\x00\xac\x42\x01\x7c\x0b", 2, gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C98：实参 3 乘以 2 得 6，`eqz` 为假，i64 乘法在调用上下文内求值。
test "gc c98: an i64 multiplier over the argument folds the condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc92_test_helper(b"\x41\x03\x10\x02\x50"),
      b"\x00\x20\x00\xac\x42\x02\x7e\x0b", 2, gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C98：混合参数 `(i32, i64) -> i64` 按栈上类型逐位核对并分别种子；
/// `3 + 4` 得 7，`eqz` 为假。
test "gc c98: mixed i32 and i64 arguments seed the callee" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc92_test_helper(b"\x41\x03\x42\x04\x10\x02\x50"),
      b"\x00\x20\x00\xad\x20\x01\x7c\x0b", 4, gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C98：单 i64 参数的被调函数 (`(i64) -> i64`) 同样按实参种子；返回 5，
/// `eqz` 为假。
test "gc c98: an i64 parameter seeds the callee" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc92_test_helper(b"\x42\x05\x10\x02\x50"), b"\x00\x20\x00\x0b", 6,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C98 辅助函数体：与 `gc92_test_helper` 相同，另加调用方给出的尾随写入。
fn gc98_test_helper_extra(condition : Bytes, extra : Bytes) -> Bytes {
  gc78_test_entry_helper(b"", b"\x01\x03\x7f", condition, extra)
}

///|
/// C98 对照：实参来自被阻止的可变全局（尾随写入把全局 2 写为 7，不动点
/// 使 `global.get 2` 变为未知），调用窗口失败，条件未知，写入可达。
test "gc c98: an unknown global argument keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc98_test_helper_extra(b"\x23\x02\x10\x02\x50", b"\x41\x07\x24\x02"),
      b"\x00\x20\x00\xac\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C98 对照：被调函数返回多个结果（类型 3），不能作为单个 i64 结果使用，
/// 条件保持未知。
test "gc c98: a multi-result callee keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc92_test_helper(b"\x41\x00\x10\x02\x1a\x50"),
      b"\x00\x42\x05\x42\x07\x0b", 3, gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C98 对照：被调函数返回 i32（类型 1），不是 i64 结果形状，条件保持未知。
test "gc c98: a non-i64 callee keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc92_test_helper(b"\x41\x00\x10\x02\x45"), b"\x00\x20\x00\x0b", 1,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C98 对照：双参数被调函数只给一个实参，窗口无法闭合，条件未知。
test "gc c98: a missing argument keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc92_test_helper(b"\x41\x03\x10\x02\x50"),
      b"\x00\x20\x00\xad\x20\x01\x7c\x0b", 4, gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C98 对照：实参类型与参数类型不符（双参数情形第一个实参为 i64），
/// 窗口失败，条件未知。
test "gc c98: a mismatched argument kind keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc92_test_helper(b"\x42\x03\x42\x04\x10\x02\x50"),
      b"\x00\x20\x00\xad\x20\x01\x7c\x0b", 4, gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C98 对照：被调函数读取自己的未写入局部（非参数局部在调用上下文中保持
/// 未知初值），结果不可求，条件未知。
test "gc c98: an unwritten callee local keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc92_test_helper(b"\x41\x00\x10\x02\x50"),
      b"\x01\x01\x7f\x20\x01\xac\x0b", 2, gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C98：被调函数读取尚未被阻止的可变 i64 全局（全局 3 为可变 6，函数
/// 体内从未写入）时取值 6，`eqz` 为假，循环有界；该值随后由 C81 外层
/// 最大不动点复核。
test "gc c98: an assumed-constant mutable global in the callee folds the condition" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc92_test_helper(b"\x41\x00\x10\x02\x50"), b"\x00\x23\x03\x0b", 2,
      gc92_test_globals4(b"\x7e\x01\x42\x06\x0b"),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C98 对照：同一可变全局在可达位置被写入 7，不动点把它置为未知，被调
/// 函数的结果随之未知，`eqz` 条件回到未知，写入全局 1 的臂可达。若调用
/// 上下文读到首轮的 0，条件会折叠为假并误判有界。
test "gc c98: a blocked mutable global in the callee keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_test_module(
      gc98_test_helper_extra(b"\x41\x03\x10\x02\x50", b"\x41\x07\x24\x02"),
      b"\x00\x20\x00\xad\x23\x02\xad\x7c\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}

///|
/// C98 嵌套夹具：四个函数——导出根、辅助函数、带参数被调函数 A（类型 2）
/// 与其被调函数 B（`()` 或 `(i32) -> i64`，由 `callee_b_type` 选择）。
fn gc98_chain_module(
  helper_body : Bytes,
  callee_a_body : Bytes,
  callee_b_body : Bytes,
  callee_b_type : Int,
  global_payload : Bytes,
) -> Bytes {
  let types = b"\x04" + b"\x60\x00\x01\x7f" + b"\x60\x01\x7f\x01\x7f" +
    b"\x60\x01\x7f\x01\x7e" + b"\x60\x00\x01\x7e"
  let funcs = b"\x04\x00\x01\x02" + gc4_test_uleb(callee_b_type)
  let exports = b"\x01\x03\x72\x75\x6e\x00\x00"
  let code_payload = b"\x04" +
    gc4_test_uleb(gc72_test_root().length()) + gc72_test_root() +
    gc4_test_uleb(helper_body.length()) + helper_body +
    gc4_test_uleb(callee_a_body.length()) + callee_a_body +
    gc4_test_uleb(callee_b_body.length()) + callee_b_body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01" + gc4_test_uleb(types.length()) + types +
    b"\x03" + gc4_test_uleb(funcs.length()) + funcs +
    b"\x06" + gc4_test_uleb(global_payload.length()) + global_payload +
    b"\x07" + gc4_test_uleb(exports.length()) + exports +
    b"\x0a" + gc4_test_uleb(code_payload.length()) + code_payload
}

///|
/// C98：带参数被调函数 A 直接调用零参数被调函数 B（B 返回 5），A 的结果
/// 为 5，`eqz` 为假；嵌套的零参数调用仍按常量来源求值。
test "gc c98: a parameterized callee may read a zero-parameter constant" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_chain_module(
      gc92_test_helper(b"\x41\x00\x10\x02\x50"),
      b"\x00\x10\x03\x0b", b"\x00\x42\x05\x0b", 3, gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "branch-graph")
  assert_eq(shape.shape_reason, "bounded-loop")
  assert_eq(shape.expected_charge, 8L)
  assert_eq(shape.bound, 8L)
}

///|
/// C98 对照：带参数被调函数 A 调用另一个带参数被调函数 B，嵌套的带参数
/// 调用不在本轮切片内，A 的结果未知，条件保持未知。
test "gc c98: a nested parameterized call keeps the condition unknown" {
  let shape = @gcprofile_legacy.gc_run_shape(
    gc98_chain_module(
      gc92_test_helper(b"\x41\x00\x10\x02\x50"),
      b"\x00\x41\x09\x10\x03\x0b", b"\x00\x20\x00\xac\x0b", 2,
      gc72_test_globals(),
    ),
    "run",
  )
  assert_eq(shape.shape, "control-flow")
  assert_eq(shape.shape_reason, "loop-cycle")
}
