///|
fn facade_const_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00\x01\x05\x01\x60\x00\x01\x7f\x03\x02\x01\x00\x07\x07\x01\x03\x72\x75\x6e\x00\x00\x0a\x06\x01\x04\x00\x41\x01\x0b"
}

///|
fn facade_gc_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00\x01\x04\x01\x60\x00\x00\x03\x02\x01\x00\x0a\x0a\x01\x08\x00\xd0\x70\xfb\x14\x70\x1a\x0b"
}

///|
test "facade bound returns a typed report" {
  let report = @liwenfuel.bound(facade_const_module())
  assert_eq(report.exports.length(), 1)
  let (name, value) = report.exports[0]
  assert_eq(name, "run")
  match value {
    @plan.Bounded(amount) => assert_eq(amount, 1L)
    @plan.Unbounded(_) => fail("expected a bounded export")
  }
}

///|
test "facade analyse covers the same module" {
  let results = @liwenfuel.analyse(facade_const_module())
  assert_eq(results.length(), 1)
  match results[0] {
    @plan.Bounded(amount) => assert_eq(amount, 1L)
    @plan.Failed(_) => fail("expected a bounded function")
  }
}

///|
test "facade default config instruments and verifies" {
  let input = facade_const_module()
  let result = @liwenfuel.instrument_default(input)
  assert_eq(result.charge_points, 1)
  let report = @liwenfuel.verify(result.bytes, original=input)
  assert_true(report.ok)
  assert_eq(report.verification_level, "original-bound")
  let (checked, check) = @liwenfuel.instrument_checked_default(input)
  assert_true(check.ok)
  assert_eq(checked.bytes.length(), result.bytes.length())
  assert_eq(@liwenfuel.default_config().prefix, "__lf_")
}

///|
test "facade identity manifest publishes the GC profiles" {
  let manifest = @liwenfuel.identity_manifest()
  let ids = []
  for entry in manifest.identities {
    ids.push(entry.id)
  }
  assert_true(ids.contains("gc-restricted-1"))
  assert_true(ids.contains("gc-restricted-2"))
  assert_true(ids.contains("gc-cost-v2"))
}

///|
fn facade_component(name : String) -> Bytes {
  let out : Array[Byte] = [
    b'\x00', b'\x61', b'\x73', b'\x6d', b'\x0d', b'\x00', b'\x01', b'\x00', b'\x01',
    b'\x08', b'\x00', b'\x61', b'\x73', b'\x6d', b'\x01', b'\x00', b'\x00', b'\x00',
    b'\x02', b'\x04', b'\x01', b'\x00', b'\x00', b'\x00', b'\x06', b'\x0a', b'\x01',
    b'\x00', b'\x00', b'\x01', b'\x00', b'\x04', b'\x61', b'\x64', b'\x64', b'\x33',
    b'\x08', b'\x06', b'\x01', b'\x00', b'\x00', b'\x00', b'\x00', b'\x00',
  ]
  out.push(b'\x0b')
  out.push((6 + name.length()).to_byte())
  out.push(b'\x01')
  out.push(b'\x00')
  out.push(name.length().to_byte())
  for i in 0..<name.length() {
    out.push(name[i].to_int().to_byte())
  }
  out.push(b'\x01')
  out.push(b'\x00')
  out.push(b'\x00')
  Bytes::from_array(out)
}

///|
test "facade component graph and diff localize an export change" {
  let expected = facade_component("add3")
  let actual = facade_component("mul3")
  let graph = @liwenfuel.component_graph(expected)
  assert_eq(graph.version, 13)
  assert_eq(graph.exports[0].name, "add3")
  let same = @liwenfuel.component_graph_diff(expected, expected)
  assert_eq(same.status, "identical")
  let changed = @liwenfuel.component_graph_diff(expected, actual)
  assert_eq(changed.status, "changed")
  assert_true(
    changed.differences.join(",").contains("exports[0].name: add3 -> mul3"),
  )
}

///|
test "facade gc bound reports an unbounded export" {
  let report = @liwenfuel.gc_bound(facade_gc_module())
  assert_eq(report.kind, "unbounded")
  assert_eq(report.reason, "export-not-found")
}

///|
test "facade gc instrument and check round-trip" {
  let original = facade_gc_module()
  let (metered, report) = @liwenfuel.gc_instrument(original)
  assert_eq(report.site_count, 1)
  assert_eq(report.core_charge_sites, 2)
  let check = @liwenfuel.gc_check_instrument(original, metered)
  assert_eq(check.status, "verified")
  assert_true(check.erased_bytes_equal)
  let (sites, cost) = @liwenfuel.gc_core_charge_summary(original)
  assert_eq(sites, 2)
  assert_eq(cost, 2L)
}

///|
fn facade_import_call_module() -> Bytes {
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  // type 0: () -> ()
  out.push(b'\x01')
  out.push(b'\x04')
  out.push(b'\x01')
  out.push(b'\x60')
  out.push(b'\x00')
  out.push(b'\x00')
  // import env.ping : func 0
  let imp : Array[Byte] = [
    0x01, 0x03, 0x65, 0x6E, 0x76, 0x04, 0x70, 0x69, 0x6E, 0x67, 0x00, 0x00,
  ]
  out.push(b'\x02')
  out.push(imp.length().to_byte())
  for b in imp {
    out.push(b)
  }
  // func section: 1 defined func (index 1), type 0
  out.push(b'\x03')
  out.push(b'\x02')
  out.push(b'\x01')
  out.push(b'\x00')
  // export "run" -> func 1
  let exp : Array[Byte] = [0x01, 0x03, 0x72, 0x75, 0x6E, 0x00, 0x01]
  out.push(b'\x07')
  out.push(exp.length().to_byte())
  for b in exp {
    out.push(b)
  }
  // code: call 0; end
  let body : Array[Byte] = [0x00, 0x10, 0x00, 0x0B]
  out.push(b'\x0A')
  out.push((body.length() + 2).to_byte())
  out.push(b'\x01')
  out.push(body.length().to_byte())
  for b in body {
    out.push(b)
  }
  Bytes::from_array(out)
}

///|
test "cv14: facade threads custom CostModel through instrument_checked, bound, and analyse" {
  let input = facade_import_call_module()
  let custom = @liwenfuel.default_cost_model().with_import_call_cost(37)
  let (_, report) = @liwenfuel.instrument_checked(
    input,
    @liwenfuel.default_config(),
    cost=custom,
  )
  assert_true(report.ok)
  let default_report = @liwenfuel.verify(
    @liwenfuel.instrument(input, @liwenfuel.default_config(), cost=custom).bytes,
    original=input,
  )
  assert_true(!default_report.ok)
  let b = @liwenfuel.bound(input, cost=custom)
  match b.exports[0].1 {
    @plan.Bounded(amount) => assert_eq(amount, 37L)
    @plan.Unbounded(_) => fail("expected bounded export")
  }
  let a = @liwenfuel.analyse(input, cost=custom)
  match a[0] {
    @plan.Bounded(amount) => assert_eq(amount, 37L)
    @plan.Failed(_) => fail("expected bounded function")
  }
}
