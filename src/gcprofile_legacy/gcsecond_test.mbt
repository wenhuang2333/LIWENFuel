///|
/// GC 计划第二实现与比对的单元测试（远期规划 §3.2）。

///|
fn check_module(body : Bytes) -> Bytes {
  let size = body.length()
  let payload_size = 2 + size
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a" +
  Bytes::from_array([payload_size.to_byte()]) +
  b"\x01" +
  Bytes::from_array([size.to_byte()]) +
  body
}

///|
test "gc plan check: the second implementation agrees on a mixed plan" {
  let bytes = check_module(
    b"\x00" + b"\xfb\x02\x00\x00" + b"\xfb\x08\x00\x03" + b"\xfb\x06\x00" + b"\x0b",
  )
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let check = @gcprofile_legacy.gc_plan_check(bytes, plan)
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
  assert_eq(check.expected_sites, 3)
  assert_eq(check.actual_sites, 3)
  assert_eq(check.plan_sha256, plan.plan_sha256)
}

///|
test "gc plan check: the analysis profile agrees on a cast" {
  let bytes = check_module(b"\x00" + b"\xfb\x14\x70" + b"\x1a" + b"\x0b")
  let plan = @gcprofile_legacy.gc_metering_plan_v1(bytes)
  let check = @gcprofile_legacy.gc_plan_check_for(bytes, plan, "gc-restricted-1")
  assert_eq(check.status, "verified")
  assert_eq(check.profile_version, "gc-restricted-1")
  assert_eq(check.mismatches.length(), 0)
  assert_eq(check.expected_sites, 1)
  assert_eq(check.actual_sites, 1)
}

///|
test "gc plan check: the analysis profile reports an out-of-profile use" {
  let bytes = check_module(b"\x00" + b"\xfb\x00\x00" + b"\x0b")
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let check = @gcprofile_legacy.gc_plan_check_for(bytes, plan, "gc-restricted-1")
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches[0].field, "profile-instruction")
}

///|
test "gc plan check: a tampered total is reported" {
  let bytes = check_module(b"\x00" + b"\xfb\x02\x00\x00" + b"\x0b")
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let tampered = { ..plan, static_precharge_total: plan.static_precharge_total + 1L }
  let check = @gcprofile_legacy.gc_plan_check(bytes, tampered)
  assert_eq(check.status, "mismatch")
  assert_true(check.mismatches.length() > 0)
  assert_eq(check.mismatches[0].field, "static_precharge_total")
}

///|
test "gc plan check: a tampered site name is reported" {
  let bytes = check_module(b"\x00" + b"\xfb\x02\x00\x00" + b"\x0b")
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let bad_site = { ..plan.sites[0], name: "struct.get_s" }
  let tampered = { ..plan, sites: [bad_site] }
  let check = @gcprofile_legacy.gc_plan_check(bytes, tampered)
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches[0].field, "site")
}

///|
test "gc plan check: an empty Core module verifies" {
  let bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x06\x01\x04\x00\x41\x00\x0b"
  let plan = @gcprofile_legacy.gc_metering_plan(bytes)
  let check = @gcprofile_legacy.gc_plan_check(bytes, plan)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_sites, 0)
}
