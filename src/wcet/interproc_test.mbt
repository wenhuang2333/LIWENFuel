///|
/// 调用图 SCC 与跨函数三维摘要测试。

///|
fn three_level_module(tail : Bool) -> Bytes {
  let f2 = wc_param_inc_loop_body(0, i32c(1), 0x49)
  let f1 = wc_body(
    wc_cat([lget(0), if tail { rcall(2) } else { callf(2) }, [0x0B]]),
  )
  let f0 = wc_body(
    wc_cat([lget(0), if tail { rcall(1) } else { callf(1) }, [0x0B]]),
  )
  wc_module(
    [wc_func_type([0x7F], [])],
    [0, 0, 0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [f0, f1, f2],
  )
}

///|
test "interprocedural chain propagates fuel and depth three levels" {
  let bytes = three_level_module(false)
  let r = @wcet.analyze_bound_v2(bytes, "run", [
    { param_idx: 0, min: 0L, max: 100L, },
  ])
  assert_eq(r.status, "bounded")
  let f1_body = wc_body(wc_cat([lget(0), callf(2), [0x0B]]))
  let f0_body = wc_body(wc_cat([lget(0), callf(1), [0x0B]]))
  let f2_body = wc_param_inc_loop_body(0, i32c(1), 0x49)
  let f2_fuel = wc_expected_loop_fuel(f2_body, 100L, false)
  let expected = wc_body_static_sum(f0_body) +
    wc_body_static_sum(f1_body) +
    f2_fuel
  assert_eq(must_fuel(r), expected)
  assert_eq(r.max_depth, Some(3))
  assert_eq(r.max_mem_pages, Some(0L))
  assert_eq(r.loop_proofs.length(), 1)
}

///|
test "tail calls do not add to the stack depth" {
  let bytes = three_level_module(true)
  let r = @wcet.analyze_bound_v2(bytes, "run", [
    { param_idx: 0, min: 0L, max: 100L, },
  ])
  assert_eq(r.status, "bounded")
  assert_eq(r.max_depth, Some(1))
  assert_eq(r.loop_proofs.length(), 1)
}

///|
test "mutual recursion is rejected" {
  let f0 = wc_body(wc_cat([callf(1), [0x0B]]))
  let f1 = wc_body(wc_cat([callf(0), [0x0B]]))
  let bytes = wc_module(
    [wc_func_type([], [])],
    [0, 0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [f0, f1],
  )
  let r = @wcet.analyze_bound_v2(bytes, "run", [])
  assert_eq(r.status, "unbounded")
  assert_eq(must_explanation(r).reason_code, "RECURSION_DETECTED")
}

///|
test "unreachable recursive function does not poison the export" {
  let f0 = wc_body(wc_cat([callf(1), [0x0B]]))
  let f1 = wc_body([0x0B])
  let f2 = wc_body(wc_cat([callf(2), [0x0B]]))
  let bytes = wc_module(
    [wc_func_type([], [])],
    [0, 0, 0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [f0, f1, f2],
  )
  let r = @wcet.analyze_bound_v2(bytes, "run", [])
  assert_eq(r.status, "bounded")
  assert_eq(r.max_depth, Some(2))
}

///|
test "indirect call is rejected" {
  let body = wc_body(wc_cat([i32c(0), [0x11, 0x00, 0x00], [0x0B]]))
  let bytes = wc_single_function([], body)
  let r = @wcet.analyze_bound_v2(bytes, "run", [])
  assert_eq(r.status, "unbounded")
  assert_eq(must_explanation(r).reason_code, "INDIRECT_CALL")
}

///|
test "memory grow from a constant raises the page bound" {
  let body = wc_body(wc_cat([i32c(3), memgrow(), dropv(), [0x0B]]))
  let bytes = wc_module(
    [wc_func_type([], [])],
    [0],
    2,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let r = @wcet.analyze_bound_v2(bytes, "run", [])
  assert_eq(r.status, "bounded")
  assert_eq(r.max_mem_pages, Some(5L))
  let cm = @cost.default_cost_model()
  let expected = @cost.dynamic_cost(0x40, 3L) +
    cm.segment_cost(0x41).to_int64() +
    cm.segment_cost(0x1A).to_int64() +
    cm.segment_cost(0x0B).to_int64()
  assert_eq(must_fuel(r), expected)
}

///|
test "memory grow from a stable parameter is symbolic" {
  let body = wc_body(wc_cat([lget(0), memgrow(), dropv(), [0x0B]]))
  let bytes = wc_module(
    [wc_func_type([0x7F], [])],
    [0],
    2,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let r = @wcet.analyze_bound_v2(bytes, "run", [
    { param_idx: 0, min: 0L, max: 100L, },
  ])
  assert_eq(r.status, "bounded")
  assert_eq(r.max_mem_pages, Some(102L))
  let cm = @cost.default_cost_model()
  let expected = @cost.dynamic_cost(0x40, 100L) +
    cm.segment_cost(0x20).to_int64() +
    cm.segment_cost(0x1A).to_int64() +
    cm.segment_cost(0x0B).to_int64()
  assert_eq(must_fuel(r), expected)
}

///|
test "memory grow from a computed operand is rejected" {
  let body = wc_body(
    wc_cat([lget(0), lget(0), op(0x6A), memgrow(), dropv(), [0x0B]]),
  )
  let bytes = wc_module(
    [wc_func_type([0x7F], [])],
    [0],
    2,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let r = @wcet.analyze_bound_v2(bytes, "run", [
    { param_idx: 0, min: 0L, max: 10L, },
  ])
  assert_eq(r.status, "unbounded")
  assert_eq(must_explanation(r).reason_code, "MEMORY_GROW_UNBOUNDED")
}

///|
test "data-dependent call argument is rejected" {
  let callee = wc_body(wc_cat([lget(0), memgrow(), dropv(), [0x0B]]))
  let caller = wc_body(wc_cat([lget(0), lget(0), op(0x6A), callf(1), [0x0B]]))
  let bytes = wc_module(
    [wc_func_type([0x7F], [])],
    [0, 0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [caller, callee],
  )
  let r = @wcet.analyze_bound_v2(bytes, "run", [
    { param_idx: 0, min: 0L, max: 10L, },
  ])
  assert_eq(r.status, "unbounded")
  assert_eq(must_explanation(r).reason_code, "DATA_DEPENDENT_CALL_ARG")
}
