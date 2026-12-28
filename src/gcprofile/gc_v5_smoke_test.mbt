///|
fn gc_smoke_codes(report : @verify_v2.VerifyV2Report) -> String {
  let b = StringBuilder()
  for v in report.violations {
    b.write_string(v.code)
    b.write_string("@")
    b.write_string(v.func_index.to_string())
    b.write_string(":")
    b.write_string(v.detail)
    b.write_string(" ")
  }
  b.to_string()
}

///|
fn gc_smoke_policy() -> @cost.PolicyIdentity {
  @cost.PolicyIdentity::{
    schema_version: @cost.POLICY_V1_SCHEMA_VERSION,
    fuel: None,
    memory_quota: None,
    table_quota: None,
    stack_depth: None,
    determinism: None,
    capability: None,
    opt: None,
    trace: None,
  }
}

///|
test "verify_v2 smoke: gc-restricted-2 module is accepted" {
  let bytes = Bytes::from_array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x01, 0x04, 0x01, 0x60, 0x00,
    0x00, 0x03, 0x02, 0x01, 0x00, 0x0a, 0x0a, 0x01, 0x08, 0x00, 0xd0, 0x70, 0xfb,
    0x14, 0x70, 0x1a, 0x0b,
  ])
  let (metered, _report) = @gcprofile.gc_instrument_v2(bytes)
  let report = @verify_v2.verify_v2(
    metered,
    Some(bytes),
    gc_smoke_policy(),
    None,
    true,
  )
  if !report.ok {
    fail(gc_smoke_codes(report))
  }
}
