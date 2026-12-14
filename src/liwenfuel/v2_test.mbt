///|
/// `src/liwenfuel` LFS-2 门面的端到端测试。
///
/// 模块字节手工拼装，避免让生产端编码器为它自己的输出作证。

fn lv2_push_section(out : Array[Byte], id : Int, payload : Array[Byte]) -> Unit {
  out.push(id.to_byte())
  for b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    out.push(b)
  }
  for b in payload {
    out.push(b)
  }
}

fn lv2_module() -> Bytes {
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  // type 0: () -> i32
  lv2_push_section(out, 0x01, b"\x01\x60\x00\x01\x7f".to_array())
  // function 0 uses type 0
  lv2_push_section(out, 0x03, b"\x01\x00".to_array())
  // export "run" func 0
  let ep : Array[Byte] = [0x01, 0x03]
  for b in b"run".to_array() {
    ep.push(b)
  }
  ep.push(0x00)
  ep.push(0x00)
  lv2_push_section(out, 0x07, ep)
  // body: i32.const 42; end
  let body : Array[Byte] = [0x00, 0x41, 0x2A, 0x0B]
  let cp : Array[Byte] = [0x01]
  for b in @wasm.encode_uleb32(body.length().reinterpret_as_uint()).to_array() {
    cp.push(b)
  }
  for b in body {
    cp.push(b)
  }
  lv2_push_section(out, 0x0A, cp)
  Bytes::from_array(out)
}

fn lv2_policy() -> @cost.PolicyIdentity {
  @policy.PolicySpec::default_lfs2().to_identity()
}

test "facade govern + verify_v2 is closed over bytes" {
  let orig = lv2_module()
  let governed = @liwenfuel.govern(orig, lv2_policy())
  assert_true(governed.bytes.length() > 0)
  assert_eq(governed.cert.schema_version, @cert.CERT_V2_SCHEMA_VERSION)
  let report = @liwenfuel.verify_v2(
    governed.bytes, lv2_policy(), original=orig, witness=governed.witness,
  )
  assert_true(report.ok)
  assert_eq(report.level, "original-bound")
  assert_true(report.functions_checked >= 1)
}

test "facade bound_v2 + admit_v2 agrees on a straight-line export" {
  let orig = lv2_module()
  let bound = @liwenfuel.bound_v2(orig, "run", [])
  assert_eq(bound.schema_version, @wcet.BOUND_V2_SCHEMA)
  assert_eq(bound.status, "bounded")
  let budget : @wcet.AdmitV2Budget = {
    fuel: 1000000L,
    depth: 64,
    mem_pages: 16L,
  }
  let report = @liwenfuel.admit_v2(bound, orig, [], budget)
  assert_eq(report.decision, "admit")
  assert_eq(report.exit_code, @wcet.ADMIT_EXIT_OK)
}

test "facade verify_gc_independent returns a V5 report" {
  let orig = lv2_module()
  let report = @liwenfuel.verify_gc_independent(orig, orig)
  assert_true(report.gc_checked)
}
