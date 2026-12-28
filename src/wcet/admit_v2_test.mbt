///|
/// `admit-v2` 三维准入边界、实际参数求值与 sha 绑定测试。

///|
fn loop_admit_fixture() -> (@wcet.BoundV2Report, Bytes) raise @wcet.WcetError {
  let body = wc_inc_loop_body(i32c(1), 0, i32c(10), 0x49)
  let bytes = wc_single_function([], body)
  let report = @wcet.analyze_bound_v2(bytes, "run", [])
  (report, bytes)
}

///|
fn param_admit_fixture() -> (@wcet.BoundV2Report, Bytes) raise @wcet.WcetError {
  let body = wc_param_inc_loop_body(0, i32c(1), 0x49)
  let bytes = wc_module(
    [wc_func_type([0x7F], [])],
    [0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let report = @wcet.analyze_bound_v2(bytes, "run", [
    { param_idx: 0, min: 0L, max: 1000L, },
  ])
  (report, bytes)
}

///|
fn exact_budget(r : @wcet.BoundV2Report) -> @wcet.AdmitV2Budget {
  {
    fuel: must_fuel(r),
    depth: match r.max_depth {
      Some(d) => d
      None => 0
    },
    mem_pages: match r.max_mem_pages {
      Some(v) => v
      None => 0L
    },
  }
}

///|
test "admit-v2 accepts an exactly sufficient budget" {
  let (report, bytes) = loop_admit_fixture()
  let b = exact_budget(report)
  let a = @wcet.admit_v2(report, bytes, [], b)
  assert_eq(a.decision, "admit")
  assert_eq(a.exit_code, @wcet.ADMIT_EXIT_OK)
  assert_eq(a.violations.length(), 0)
  assert_eq(a.schema_version, "admit-v2")
  assert_eq(a.req_fuel, b.fuel)
  assert_eq(a.req_depth, b.depth)
  assert_eq(a.req_mem_pages, b.mem_pages)
}

///|
test "admit-v2 rejects one unit short on each dimension" {
  let (report, bytes) = loop_admit_fixture()
  let b = exact_budget(report)
  let fuel_short = @wcet.admit_v2(report, bytes, [], {
    fuel: b.fuel - 1L,
    depth: b.depth,
    mem_pages: b.mem_pages,
  })
  assert_eq(fuel_short.decision, "reject")
  assert_eq(fuel_short.exit_code, @wcet.ADMIT_EXIT_REJECT)
  assert_true(fuel_short.violations[0].contains("fuel_exceeded"))
  assert_true(fuel_short.violations[0].contains("deficit 1"))
  let depth_short = @wcet.admit_v2(report, bytes, [], {
    fuel: b.fuel,
    depth: b.depth - 1,
    mem_pages: b.mem_pages,
  })
  assert_eq(depth_short.decision, "reject")
  assert_true(depth_short.violations[0].contains("depth_exceeded"))
  let mem_short = @wcet.admit_v2(report, bytes, [], {
    fuel: b.fuel,
    depth: b.depth,
    mem_pages: b.mem_pages - 1L,
  })
  assert_eq(mem_short.decision, "reject")
  assert_true(mem_short.violations[0].contains("mem_pages_exceeded"))
}

///|
test "admit-v2 rejects a sha mismatch" {
  let (report, _bytes) = loop_admit_fixture()
  let b = exact_budget(report)
  let a = @wcet.admit_v2(report, b"\x00\x01\x02", [], b)
  assert_eq(a.decision, "reject")
  assert_true(a.violations[0].contains("orig_sha256_mismatch"))
}

///|
test "admit-v2 evaluates the fuel polynomial at the actual arguments" {
  let (report, bytes) = param_admit_fixture()
  let body = wc_param_inc_loop_body(0, i32c(1), 0x49)
  let req_100 = wc_expected_loop_fuel(body, 100L, false)
  let worst = must_fuel(report)
  assert_true(req_100 < worst)
  let exact = @wcet.admit_v2(report, bytes, [100L], {
    fuel: req_100,
    depth: 1,
    mem_pages: 0L,
  })
  assert_eq(exact.decision, "admit")
  assert_eq(exact.req_fuel, req_100)
  assert_eq(exact.req_depth, 1)
  assert_eq(exact.req_mem_pages, 0L)
}

///|
test "admit-v2 rejects arguments outside the declared domain" {
  let (report, bytes) = param_admit_fixture()
  let a = @wcet.admit_v2(report, bytes, [2000L], exact_budget(report))
  assert_eq(a.decision, "reject")
  let mut seen = false
  for v in a.violations {
    if v.contains("param_out_of_domain") {
      seen = true
    }
  }
  assert_true(seen)
}

///|
test "admit-v2 rejects an unbounded report" {
  let body = wc_param_inc_loop_body(0, i32c(1), 0x49)
  let bytes = wc_module(
    [wc_func_type([0x7F], [])],
    [0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let report = @wcet.analyze_bound_v2(bytes, "run", [])
  assert_eq(report.status, "unbounded")
  let a = @wcet.admit_v2(report, bytes, [10L], {
    fuel: 1000000L,
    depth: 10,
    mem_pages: 10L,
  })
  assert_eq(a.decision, "reject")
  assert_true(a.violations[0].contains("unbounded_export"))
}

///|
test "admit-v2 JSON emits the reference checker field names" {
  let (report, bytes) = loop_admit_fixture()
  let a = @wcet.admit_v2(report, bytes, [], exact_budget(report))
  let text = @wcet.encode_admit_v2_json(a)
  for
    key in [
      "\"schema_version\": \"admit-v2\"", "\"export\": \"run\"", "\"orig_sha256\"",
      "\"args\": []", "\"budget_fuel\"", "\"budget_depth\"", "\"budget_mem_pages\"",
      "\"req_fuel\"", "\"req_depth\"", "\"req_mem_pages\"", "\"decision\": \"admit\"",
    ] {
    assert_true(text.contains(key))
  }
}

///|
test "admit-v2 rejects negative actual arguments" {
  let (report, bytes) = loop_admit_fixture()
  let a = @wcet.admit_v2(report, bytes, [-1L], exact_budget(report))
  assert_eq(a.decision, "reject")
  let mut seen = false
  for v in a.violations {
    if v.contains("negative_argument") {
      seen = true
    }
  }
  assert_true(seen)
}

///|
test "admit-v2 rejects a report without a numeric memory bound" {
  let body = wc_body(wc_cat([lget(0), memgrow(), dropv(), [0x0B]]))
  let bytes = wc_module(
    [wc_func_type([0x7F], [])],
    [0],
    1,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let report = @wcet.analyze_bound_v2(bytes, "run", [])
  assert_eq(report.status, "bounded")
  assert_eq(report.max_mem_pages, None)
  let a = @wcet.admit_v2(report, bytes, [10L], {
    fuel: 1000000L,
    depth: 10,
    mem_pages: 100L,
  })
  assert_eq(a.decision, "reject")
  let mut seen = false
  for v in a.violations {
    if v.contains("mem_bound_unavailable") {
      seen = true
    }
  }
  assert_true(seen)
}

///|
/// CV-19 回归：bounded 报告同时缺少 fuel_poly 与 fuel_upper 时必须拒收。
test "cv19: admit-v2 rejects bounded report missing both fuel_poly and fuel_upper" {
  let (report, bytes) = loop_admit_fixture()
  let forged = { ..report, fuel_poly: None, fuel_upper: None, }
  let a = @wcet.admit_v2(forged, bytes, [], {
    fuel: 1000000L,
    depth: 10,
    mem_pages: 100L,
  })
  assert_eq(a.decision, "reject")
  let mut seen = false
  for v in a.violations {
    if v.contains("fuel_bound_missing") {
      seen = true
    }
  }
  assert_true(seen)
}

///|
/// TR-04 回归：含 start 函数的模块不得返回 bounded。
test "tr04: bound-v2 marks modules with start function unbounded" {
  // type ()->(), func 0, export "run"=0, start=0, code [end]
  let bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x07\x07\x01\x03run\x00\x00" +
    b"\x08\x01\x00" +
    b"\x0a\x04\x01\x02\x00\x0b"
  let r = @wcet.analyze_bound_v2(bytes, "run", [])
  assert_eq(r.status, "unbounded")
  match r.explanation {
    Some(e) => assert_eq(e.reason_code, "START_FUNCTION")
    None => fail("expected START_FUNCTION explanation")
  }
}

///|
/// CV-04 回归：仿射循环体内含 br_on_null 回边时不得判为 bounded。
test "cv04: br_on_null back-edge inside affine loop is unbounded" {
  // i32.const 0; local.set 0; loop; ref.null func; br_on_null 0; i+=1; i<10; br_if 0; end; end
  let body = wc_body(
    wc_cat([
      i32c(0),
      lset(0),
      [0x03, 0x40, 0xD0, 0x70, 0xD5, 0x00],
      lget(0),
      i32c(1),
      [0x6A],
      lset(0),
      lget(0),
      i32c(10),
      [0x49, 0x0D, 0x00, 0x0B, 0x0B],
    ]),
  )
  let bytes = wc_single_function([0x7F], body)
  let r = @wcet.analyze_bound_v2(bytes, "run", [])
  assert_eq(r.status, "unbounded")
}
