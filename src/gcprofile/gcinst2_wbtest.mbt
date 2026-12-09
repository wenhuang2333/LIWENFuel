///|
/// `gc-metering-layout-v2` 插桩、擦除与复核的单元测试。

///|
fn gc5_test_size(n : Int) -> Bytes {
  if n >= 128 {
    abort("gc5_test_size only supports small sections")
  }
  Bytes::from_array([n.to_byte()])
}

///|
fn gc5_test_module(body : Bytes) -> Bytes {
  let size = body.length()
  let payload = 2 + size
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a" +
  gc5_test_size(payload) +
  b"\x01" +
  gc5_test_size(size) +
  body
}

///|
fn gc5_test_one_cast() -> Bytes {
  gc5_test_module(b"\x00\xd0\x70\xfb\x14\x70\x1a\x0b")
}

///|
fn gc5_test_four_casts() -> Bytes {
  gc5_test_module(
    b"\x00\xd0\x70\xfb\x14\x70\x1a\xd0\x6f\xfb\x16\x6f\x1a" +
    b"\xd0\x70\xfb\x15\x70\x1a\xd0\x6f\xfb\x17\x6f\x1a\x0b",
  )
}

///|
fn gc5_test_find_pair(bytes : Bytes, first : Byte, second : Byte) -> Int {
  let mut i = 0
  while i + 1 < bytes.length() {
    if bytes[i] == first && bytes[i + 1] == second {
      return i
    }
    i = i + 1
  }
  -1
}

///|
test "gc c7: one cast instruments at v2 and erases" {
  let original = gc5_test_one_cast()
  let (metered, report) = gc_instrument_v2(original)
  assert_eq(report.schema_version, "gc-instrument-v2")
  assert_eq(report.profile_version, "gc-restricted-2")
  assert_eq(report.cost_model, "gc-cost-v2")
  assert_eq(report.layout_id, "gc-metering-layout-v2")
  assert_eq(report.status, "instrumented-static")
  assert_eq(report.site_count, 1)
  assert_eq(report.precharge_sites, 1)
  assert_eq(report.runtime_sites, 0)
  assert_eq(report.static_cost_total, Some(2L))
  assert_eq(report.sites[0].checkpoint, "precharge")
  assert_eq(report.sites[0].cost, Some(2L))
  assert_eq(report.sites[0].runtime_operand, None)
  assert_true(!report.receipt_ready)
  let erased = gc_erase_v2(metered)
  assert_eq(erased, original)
  let check = gc_instrument_check_v2(original, metered)
  assert_eq(check.status, "verified")
  assert_true(check.erased_bytes_equal)
  assert_eq(check.expected_sites, 1)
  assert_eq(check.checked_sites, 1)
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc c7: four casts bind at v2" {
  let original = gc5_test_four_casts()
  let (metered, report) = gc_instrument_v2(original)
  assert_eq(report.site_count, 4)
  assert_eq(report.static_cost_total, Some(8L))
  let erased = gc_erase_v2(metered)
  assert_eq(erased, original)
  let check = gc_instrument_check_v2(original, metered)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_sites, 4)
}

///|
test "gc c7: a tampered metered module fails the check" {
  let original = gc5_test_one_cast()
  let (metered, _report) = gc_instrument_v2(original)
  let at = gc5_test_find_pair(metered, b'\x42', b'\x02')
  assert_true(at >= 0)
  let patched : Array[Byte] = []
  let mut i = 0
  while i < metered.length() {
    if i == at + 1 {
      patched.push(b'\x03')
    } else {
      patched.push(metered[i])
    }
    i = i + 1
  }
  let tampered = Bytes::from_array(patched)
  let check = try gc_instrument_check_v2(original, tampered) catch {
    _ => None
  } noraise {
    value => Some(value)
  }
  match check {
    Some(value) => {
      assert_eq(value.status, "mismatch")
      assert_true(!value.erased_bytes_equal)
      assert_true(value.mismatches.length() > 0)
    }
    None => fail("tampered metered module should produce a mismatch report")
  }
}
