///|
fn smoke_codes(report : @verify_v2.VerifyV2Report) -> String {
  let b = StringBuilder()
  for v in report.violations {
    b.write_string(v.code)
    b.write_string("@")
    b.write_string(v.func_index.to_string())
    b.write_string("#")
    b.write_string(v.instr_offset.to_string())
    b.write_string(" ")
  }
  b.to_string()
}

///|
fn smoke_check(input : Bytes, policy : @cost.PolicyIdentity) -> Unit raise {
  let result = @instrument.instrument_v2(input, policy)
  let report = @verify_v2.verify_v2(
    result.bytes,
    Some(input),
    policy,
    Some(result.witness),
    false,
  )
  if !report.ok {
    fail(smoke_codes(report))
  }
}

///|
test "verify_v2 smoke: simple module" {
  smoke_check(v2_simple(b"\x41\x01\x41\x02\x6a\x1a\x0b"), v2_full_policy())
}

///|
test "verify_v2 smoke: memory and table grow" {
  let input = v2_module([v2_type([], [])], [0], true, true, [("run", 0)], [
    v2_body(b"\x41\x01\x40\x00\x1a\x41\x01\xfc\x0f\x00\x1a\x0b"),
  ])
  smoke_check(input, v2_full_policy())
}

///|
test "verify_v2 smoke: early return" {
  let input = v2_simple(b"\x41\x01\x04\x40\x0f\x0b\x41\x02\x1a\x0b")
  smoke_check(input, v2_full_policy())
}

///|
test "verify_v2 smoke: loop and branch" {
  let input = v2_simple(
    b"\x02\x40\x03\x40\x41\x01\x41\x02\x6a\x1a\x0c\x00\x0b\x0b\x0b",
  )
  smoke_check(input, v2_full_policy())
}

///|
test "verify_v2 smoke: leaf elision" {
  let input = v2_module([v2_type([], [])], [0, 0], false, false, [("run", 0)], [
    v2_body(b"\x10\x01\x0b"),
    v2_body(b"\x41\x01\x1a\x0b"),
  ])
  smoke_check(input, v2_full_policy())
}

///|
test "verify_v2 smoke: nan elision" {
  let input = v2_module([v2_type([], [])], [0], false, false, [("run", 0)], [
    v2_body(
      b"\x43\x00\x00\x80\x3f\x43\x00\x00\x00\x40\x92\x43\x00\x00\x40\x40\x5d\x1a\x0b",
    ),
  ])
  smoke_check(input, v2_full_policy())
}

///|
test "verify_v2 smoke: imported function" {
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  v2_push_section(out, 0x01, b"\x01\x60\x00\x00".to_array())
  // import env.f: func type 0
  v2_push_section(out, 0x02, b"\x01\x03env\x01f\x00\x00".to_array())
  v2_push_section(out, 0x03, b"\x01\x00".to_array())
  v2_push_section(out, 0x07, b"\x01\x03run\x00\x01".to_array())
  let body = v2_body(b"\x10\x00\x0b")
  let cp : Array[Byte] = [0x01]
  @policy.push_uleb_bytes(cp, body.length())
  for b in body.to_array() {
    cp.push(b)
  }
  v2_push_section(out, 0x0A, cp)
  smoke_check(Bytes::from_array(out), v2_full_policy())
}

///|
test "verify_v2 smoke: if else and br_if" {
  let input = v2_simple(b"\x41\x01\x04\x40\x41\x02\x1a\x05\x41\x03\x1a\x0b\x0b")
  smoke_check(input, v2_full_policy())
}

///|
test "verify_v2 smoke: br_table" {
  let input = v2_simple(b"\x02\x40\x02\x40\x41\x01\x0e\x01\x00\x00\x0b\x0b\x0b")
  smoke_check(input, v2_full_policy())
}

///|
test "verify_v2 smoke: function parameters and results" {
  let input = v2_module(
    [v2_type([0x7f], [0x7f]), v2_type([], [0x7f])],
    [0, 1],
    false,
    false,
    [("run", 1)],
    [v2_body(b"\x20\x00\x41\x01\x6a\x0b"), v2_body(b"\x41\x02\x10\x00\x0b")],
  )
  smoke_check(input, v2_full_policy())
}

///|
test "verify_v2 smoke: exported leaf is not elided" {
  let input = v2_module(
    [v2_type([], [])],
    [0, 0],
    false,
    false,
    [("run", 0), ("leaf", 1)],
    [v2_body(b"\x10\x01\x0b"), v2_body(b"\x41\x01\x1a\x0b")],
  )
  smoke_check(input, v2_full_policy())
}

///|
test "verify_v2 smoke: partial policies bind their own certificates" {
  let simple = v2_simple(b"\x41\x01\x1a\x0b")
  smoke_check(simple, mv_policy_stack())
  smoke_check(simple, mv_policy_nan(false))
  smoke_check(mv_nan_elide_input(), mv_policy_nan(true))
  smoke_check(mv_trace_input(), mv_policy_trace())
  smoke_check(mv_opt_input(), mv_policy_opt())
  smoke_check(mv_memtbl_input(), mv_policy_memtbl())
}

///|
test "verify_v2 smoke: structural mode accepts genuine output" {
  let input = v2_simple(b"\x41\x01\x41\x02\x6a\x1a\x0b")
  // 无配额收紧时，结构模式也能逐字节重建原始业务模块。
  let p = mv_policy_stack()
  let result = @instrument.instrument_v2(input, p)
  let report = @verify_v2.verify_v2(
    result.bytes,
    None,
    p,
    Some(result.witness),
    false,
  )
  if !report.ok {
    fail(smoke_codes(report))
  }
  assert_eq(report.level, "structural")
  assert_eq(report.erased_sha256, result.cert.erased_sha256)
  // 有配额收紧时缺少原始字节，只能验证代码级擦除与证书绑定。
  let full = @instrument.instrument_v2(input, v2_full_policy())
  let report2 = @verify_v2.verify_v2(
    full.bytes,
    None,
    v2_full_policy(),
    Some(full.witness),
    false,
  )
  if !report2.ok {
    fail(smoke_codes(report2))
  }
  assert_eq(report2.level, "structural")
}

///|
test "verify_v2 smoke: dynamic cost site" {
  let input = v2_module([v2_type([], [])], [0], true, false, [("run", 0)], [
    v2_body(b"\x41\x01\x40\x00\x1a\x0b"),
  ])
  smoke_check(input, mv_policy_fuel())
}

///|
test "verify_v2 smoke: bounded_lazy overrun is independently recomputed" {
  let p : @cost.PolicyIdentity = {
    ..mv_policy_fuel(),
    fuel: Some(@cost.FuelPolicyIdentity::{
      enforcement: "bounded_lazy",
      start_fuel: 1000000L,
      max_segment_cost: 100000L,
    }),
  }
  smoke_check(
    v2_simple(b"\x41\x01\x04\x40\x41\x02\x1a\x05\x41\x03\x1a\x0b\x0b"),
    p,
  )
}
