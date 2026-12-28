///|
/// `gc-restricted-2` 选项：精确零松弛合并、栈深守卫与 NaN 规范化。

///|
fn gvo_input() -> Bytes {
  Bytes::from_array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x01, 0x04, 0x01, 0x60, 0x00,
    0x00, 0x03, 0x02, 0x01, 0x00, 0x0a, 0x0d, 0x01, 0x0b, 0x00, 0x41, 0x00, 0x1a,
    0xd0, 0x70, 0xfb, 0x14, 0x70, 0x1a, 0x0b,
  ])
}

///|
test "gc v5 options: default equals strict v2" {
  let input = gvo_input()
  let (strict, _) = @gcprofile.gc_instrument_v2(input)
  let (default, report) = @gcprofile.instrument_gc_restricted_2_v2(
    input,
    @gcprofile.gc_v2_default_options(),
  )
  assert_eq(default, strict)
  assert_eq(report.report_sha256.length(), 64)
}

///|
test "gc v5 options: exact coalescing shrinks and verifies" {
  let input = gvo_input()
  let (strict, strict_report) = @gcprofile.gc_instrument_v2(input)
  let (exact, exact_report) = @gcprofile.instrument_gc_restricted_2_v2(input, {
    exact_coalesce: true,
    stack_depth: None,
    determinism: None,
  })
  assert_true(exact.length() < strict.length())
  assert_true(exact_report.charge_points < strict_report.charge_points)
  let report = @gcprofile.verify_gc_restricted_2_coalesced(input, exact)
  assert_true(report.ok)
  assert_eq(report.violations.length(), 0)
  assert_true(exact_report.receipt_ready)
}

///|
test "gc v5 options: exact coalescing still rejects tampering" {
  let input = gvo_input()
  let (exact, _) = @gcprofile.instrument_gc_restricted_2_v2(input, {
    exact_coalesce: true,
    stack_depth: None,
    determinism: None,
  })
  let bytes = exact.to_array()
  bytes[bytes.length() - 6] = b'\x7f'
  let tampered = Bytes::from_array(bytes)
  let report = @gcprofile.verify_gc_restricted_2_coalesced(input, tampered)
  assert_true(!report.ok)
}

///|
test "gc v5 options: stack guard and nan canon keep a decodable module" {
  let input = gvo_input()
  let opts : @gcprofile.GcV2Options = {
    exact_coalesce: true,
    stack_depth: Some(@cost.StackDepthPolicy::{
      mode: @cost.StackLimitMode::UnitDepth,
      max_limit: 64,
      elide_leaf: true,
    }),
    determinism: Some(@cost.DeterminismPolicy::{
      canonicalize_nan: true,
      reject_nondet_imports: false,
      reject_mutable_imported_globals: false,
      forbid_floats: false,
    }),
  }
  let (metered, report) = @gcprofile.instrument_gc_restricted_2_v2(input, opts)
  let decoded = @wasm.decode_module_gc_v2(metered)
  assert_true(decoded.codes.length() > 0)
  assert_eq(report.instrumented_sha256, @cert.sha256_hex(metered))
}
