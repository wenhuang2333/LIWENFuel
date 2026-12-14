///|
/// GC C3 插桩、擦除与独立复核的单元测试。

///|
fn gc3_test_size(n : Int) -> Bytes {
  if n >= 128 {
    abort("gc3_test_size only supports small sections")
  }
  Bytes::from_array([n.to_byte()])
}

///|
/// 最小模块：一个空函数类型、一个函数、一个函数体。
fn gc3_test_module(body : Bytes) -> Bytes {
  let size = body.length()
  let payload = 2 + size
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a" +
  gc3_test_size(payload) +
  b"\x01" +
  gc3_test_size(size) +
  body
}

///|
/// 一个 `ref.test func` 站点。
fn gc3_test_one_cast() -> Bytes {
  gc3_test_module(b"\x00\xd0\x70\xfb\x14\x70\x1a\x0b")
}

///|
/// 四个站点，覆盖两条指令 × 两种堆类型。
fn gc3_test_four_casts() -> Bytes {
  gc3_test_module(
    b"\x00\xd0\x70\xfb\x14\x70\x1a\xd0\x6f\xfb\x16\x6f\x1a" +
    b"\xd0\x70\xfb\x15\x70\x1a\xd0\x6f\xfb\x17\x6f\x1a\x0b",
  )
}

///|
fn gc3_test_instrument_error(bytes : Bytes) -> String? {
  try {
    let _ = @gcprofile_legacy.gc_instrument_v1(bytes)
    None
  } catch {
    e => Some(e.describe())
  } noraise {
    value => value
  }
}

///|
fn gc3_test_find_pair(bytes : Bytes, first : Byte, second : Byte) -> Int {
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
fn gc3_test_find_text(bytes : Bytes, text : String) -> Int {
  let needle = @utf8.encode(text)
  if needle.length() == 0 || needle.length() > bytes.length() {
    return -1
  }
  let mut i = 0
  while i + needle.length() <= bytes.length() {
    let mut j = 0
    let mut ok = true
    while j < needle.length() {
      if bytes[i + j] != needle[j] {
        ok = false
        break
      }
      j = j + 1
    }
    if ok {
      return i
    }
    i = i + 1
  }
  -1
}

///|
test "gc c3: one cast instrument, verify and erase" {
  let original = gc3_test_one_cast()
  let (metered, report) = @gcprofile_legacy.gc_instrument_v1(original)
  assert_eq(report.status, "instrumented-static")
  assert_eq(report.profile_version, "gc-restricted-1")
  assert_eq(report.cost_model, "gc-cost-v1")
  assert_eq(report.layout_id, "gc-metering-layout-v1")
  assert_eq(report.site_count, 1)
  assert_eq(report.charge_points, 1)
  assert_eq(report.static_cost_total, 2L)
  assert_true(!report.receipt_ready)
  assert_eq(report.sites[0].name, "ref.test")
  assert_eq(report.sites[0].cost, 2)
  assert_eq(report.original_sha256, @cert.sha256_hex(original))
  assert_eq(report.instrumented_sha256, @cert.sha256_hex(metered))
  let erased = @gcprofile_legacy.gc_erase_v1(metered)
  assert_eq(erased, original)
  let check = @gcprofile_legacy.gc_instrument_check_v1(original, metered, None)
  assert_eq(check.status, "verified")
  assert_true(check.erased_bytes_equal)
  assert_eq(check.expected_sites, 1)
  assert_eq(check.checked_sites, 1)
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc c3: four sites bind to gc-cost-v1" {
  let original = gc3_test_four_casts()
  let (metered, report) = @gcprofile_legacy.gc_instrument_v1(original)
  assert_eq(report.site_count, 4)
  assert_eq(report.static_cost_total, 8L)
  assert_eq(report.sites[0].name, "ref.test")
  assert_eq(report.sites[1].name, "ref.cast")
  assert_eq(report.sites[2].name, "ref.test null")
  assert_eq(report.sites[3].name, "ref.cast null")
  let check = @gcprofile_legacy.gc_instrument_check_v1(original, metered, Some(report))
  assert_eq(check.status, "verified")
  assert_true(check.report_bound)
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc c3: zero-site and out-of-profile modules are rejected" {
  let plain = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x06\x01\x04\x00\x41\x00\x0b"
  let plain_error = gc3_test_instrument_error(plain)
  assert_true(plain_error is Some(_))
  let any_heap = gc3_test_module(b"\x00\xd0\x6e\xfb\x14\x6e\x1a\x0b")
  let any_error = gc3_test_instrument_error(any_heap)
  assert_true(any_error is Some(_))
  let struct_new = gc3_test_module(b"\x00\xfb\x00\x00\x0b")
  let struct_error = gc3_test_instrument_error(struct_new)
  assert_true(struct_error is Some(_))
}

///|
test "gc c3: tampered fragment amount is a mismatch" {
  let original = gc3_test_one_cast()
  let (metered, _report) = @gcprofile_legacy.gc_instrument_v1(original)
  let index = gc3_test_find_pair(metered, b'\x42', b'\x02')
  assert_true(index >= 0)
  let bytes = metered.to_array()
  bytes[index + 1] = b'\x03'
  let tampered = Bytes::from_array(bytes)
  let check = @gcprofile_legacy.gc_instrument_check_v1(original, tampered, None)
  assert_eq(check.status, "mismatch")
  assert_true(!check.erased_bytes_equal)
  assert_true(check.mismatches.length() > 0)
}

///|
test "gc c3: tampered layout export is a mismatch" {
  let original = gc3_test_one_cast()
  let (metered, _report) = @gcprofile_legacy.gc_instrument_v1(original)
  let index = gc3_test_find_text(metered, "__lf_fuel_get")
  assert_true(index >= 0)
  let bytes = metered.to_array()
  bytes[index + 13 - 1] = b'\x68'
  let tampered = Bytes::from_array(bytes)
  let check = @gcprofile_legacy.gc_instrument_check_v1(original, tampered, None)
  assert_eq(check.status, "mismatch")
  assert_true(check.mismatches.length() > 0)
}

///|
test "gc c3: report JSON roundtrip keeps the canonical digest" {
  let original = gc3_test_four_casts()
  let (_metered, report) = @gcprofile_legacy.gc_instrument_v1(original)
  let text = report.to_json()
  let parsed = @gcprofile_legacy.parse_gc_instrument_report(text)
  assert_eq(parsed.schema_version, report.schema_version)
  assert_eq(parsed.site_count, report.site_count)
  assert_eq(parsed.sites.length(), report.sites.length())
  assert_eq(parsed.sites[1].name, report.sites[1].name)
  assert_eq(parsed.report_sha256, report.report_sha256)
  assert_eq(
    @cert.sha256_hex(@utf8.encode(parsed.canonical())),
    parsed.report_sha256,
  )
}

///|
test "gc c3: tampered report cost is a mismatch" {
  let original = gc3_test_one_cast()
  let (metered, report) = @gcprofile_legacy.gc_instrument_v1(original)
  let bad_site : @gcprofile_legacy.GcInstrumentSite = {
    body_index: report.sites[0].body_index,
    offset: report.sites[0].offset,
    subopcode: report.sites[0].subopcode,
    name: report.sites[0].name,
    cost: 3,
  }
  let bad_sites : Array[@gcprofile_legacy.GcInstrumentSite] = [bad_site]
  let draft = {
    ..report,
    sites: bad_sites,
    static_cost_total: 3L,
  }
  let bad_report = {
    ..draft,
    report_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())),
  }
  let check = @gcprofile_legacy.gc_instrument_check_v1(original, metered, Some(bad_report))
  assert_eq(check.status, "mismatch")
  assert_true(check.mismatches.length() > 0)
}
