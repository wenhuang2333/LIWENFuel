///|
/// `src/liwenfuel` LFS-2 门面的端到端测试。
///
/// 模块字节手工拼装，避免让生产端编码器为它自己的输出作证。
fn lv2_push_section(
  out : Array[Byte],
  id : Int32,
  payload : Array[Byte],
) -> Unit {
  out.push(id.to_byte())
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    out.push(b)
  }
  for b in payload {
    out.push(b)
  }
}

///|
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

///|
fn lv2_policy() -> @cost.PolicyIdentity {
  @policy.PolicySpec::default_lfs2().to_identity()
}

///|
test "facade govern + verify_v2 is closed over bytes" {
  let orig = lv2_module()
  let governed = @liwenfuel.govern(orig, lv2_policy())
  assert_true(governed.bytes.length() > 0)
  assert_eq(governed.cert.schema_version, @cert.CERT_V2_SCHEMA_VERSION)
  let report = @liwenfuel.verify_v2(
    governed.bytes,
    lv2_policy(),
    original=orig,
    witness=governed.witness,
  )
  assert_true(report.ok)
  assert_eq(report.level, "original-bound")
  assert_true(report.functions_checked >= 1)
}

///|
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

///|
test "facade verify_gc_independent returns a V5 report" {
  let orig = lv2_module()
  let report = @liwenfuel.verify_gc_independent(orig, orig)
  assert_true(report.gc_checked)
}

///|
fn lv2_table_fill_module() -> Bytes {
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  // type 0: (i32) -> ()
  lv2_push_section(out, 0x01, b"\x01\x60\x01\x7f\x00".to_array())
  // func 0: type 0
  lv2_push_section(out, 0x03, b"\x01\x00".to_array())
  // table 0: funcref, min=4, max=8
  lv2_push_section(out, 0x04, [0x01, 0x70, 0x01, 0x04, 0x08])
  // export "fill" -> func 0
  let ep : Array[Byte] = [0x01, 0x04]
  for b in b"fill".to_array() {
    ep.push(b)
  }
  ep.push(0x00)
  ep.push(0x00)
  lv2_push_section(out, 0x07, ep)
  // body: i32.const 0; ref.null funcref; local.get 0; table.fill 0; end
  let body : Array[Byte] = [
    0x00, 0x41, 0x00, 0xD0, 0x70, 0x20, 0x00, 0xFC, 0x11, 0x00, 0x0B,
  ]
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

///|
fn lv2_import_module() -> Bytes {
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  // type 0: () -> ()
  lv2_push_section(out, 0x01, b"\x01\x60\x00\x00".to_array())
  // import env.ping : func 0
  let ip : Array[Byte] = [
    0x01, 0x03, 0x65, 0x6E, 0x76, 0x04, 0x70, 0x69, 0x6E, 0x67, 0x00, 0x00,
  ]
  lv2_push_section(out, 0x02, ip)
  // func 1: type 0
  lv2_push_section(out, 0x03, b"\x01\x00".to_array())
  // export "run" -> func 1
  let ep : Array[Byte] = [0x01, 0x03, 0x72, 0x75, 0x6E, 0x00, 0x01]
  lv2_push_section(out, 0x07, ep)
  // body: call 0; end
  let body : Array[Byte] = [0x00, 0x10, 0x00, 0x0B]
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

///|
test "tr05: govern + verify_v2 accepts table.fill in strict and bounded_lazy and rejects stripped helper" {
  let orig = lv2_table_fill_module()
  let strict_pol = lv2_policy()
  let g_strict = @liwenfuel.govern(orig, strict_pol)
  let r_strict = @liwenfuel.verify_v2(
    g_strict.bytes,
    strict_pol,
    original=orig,
    witness=g_strict.witness,
  )
  assert_true(r_strict.ok)
  let lazy_pol : @cost.PolicyIdentity = {
    ..strict_pol,
    fuel: match strict_pol.fuel {
      Some(f) => Some({ ..f, enforcement: "bounded_lazy", })
      None => None
    },
  }
  let g_lazy = @liwenfuel.govern(orig, lazy_pol)
  let r_lazy = @liwenfuel.verify_v2(
    g_lazy.bytes,
    lazy_pol,
    original=orig,
    witness=g_lazy.witness,
  )
  assert_true(r_lazy.ok)
  // 从受检函数体里剥离紧贴 0xFC11 之前的 call f_dyn_table_fill，verify_v2 必须拒绝（VF-205 / VF-301）。
  let m = @wasm.decode_module(g_strict.bytes)
  let body = m.codes[0]
  let tampered : Array[@wasm.Instr] = []
  let mut i = 0
  let mut stripped = false
  while i < body.instrs.length() {
    if !stripped &&
      i + 1 < body.instrs.length() &&
      body.instrs[i].opcode == 0x10 &&
      body.instrs[i + 1].opcode == 0xFC11 {
      stripped = true
      i = i + 1
      continue
    }
    tampered.push(body.instrs[i])
    i = i + 1
  }
  assert_true(stripped)
  let new_codes : Array[@wasm.FuncBody] = []
  for idx, c in m.codes {
    if idx == 0 {
      new_codes.push({ locals: c.locals, instrs: tampered, })
    } else {
      new_codes.push(c)
    }
  }
  let bad_bytes = @wasm.encode_module({ ..m, codes: new_codes, })
  let r_bad = @liwenfuel.verify_v2(
    bad_bytes,
    strict_pol,
    original=orig,
    witness=g_strict.witness,
  )
  assert_true(!r_bad.ok)
}

///|
test "cm14_1: verify_v2 rejects mem_guard with post-quota dyn_grow call" {
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  lv2_push_section(out, 0x01, b"\x01\x60\x01\x7f\x01\x7f".to_array())
  lv2_push_section(out, 0x03, b"\x01\x00".to_array())
  lv2_push_section(out, 0x05, [0x01, 0x01, 0x01, 0x04])
  lv2_push_section(out, 0x07, [0x01, 0x04, 0x67, 0x72, 0x6f, 0x77, 0x00, 0x00])
  let body : Array[Byte] = [0x00, 0x20, 0x00, 0x40, 0x00, 0x0B]
  let cp : Array[Byte] = [0x01, body.length().to_byte()]
  for b in body {
    cp.push(b)
  }
  lv2_push_section(out, 0x0A, cp)
  let orig = Bytes::from_array(out)
  let pol = lv2_policy()
  let gov = @liwenfuel.govern(orig, pol)
  assert_true(
    @liwenfuel.verify_v2(gov.bytes, pol, original=orig, witness=gov.witness).ok,
  )
  // 将 mem_grow_guard (func 1) 的前 3 条指令 (local.get 0; call dyn_grow; drop) 挪到 memory.grow 之前（旧模板）
  let m = @wasm.decode_module(gov.bytes)
  let guard_body = m.codes[1]
  assert_eq(guard_body.instrs[0].opcode, 0x20)
  assert_eq(guard_body.instrs[1].opcode, 0x10)
  assert_eq(guard_body.instrs[2].opcode, 0x1A)
  let old_guard : Array[@wasm.Instr] = []
  let mut k = 3
  while k < guard_body.instrs.length() {
    if guard_body.instrs[k].opcode == 0x40 {
      old_guard.push(guard_body.instrs[1])
    }
    old_guard.push(guard_body.instrs[k])
    k = k + 1
  }
  let new_codes : Array[@wasm.FuncBody] = []
  for idx, c in m.codes {
    if idx == 1 {
      new_codes.push({ locals: c.locals, instrs: old_guard, })
    } else {
      new_codes.push(c)
    }
  }
  let bad_bytes = @wasm.encode_module({ ..m, codes: new_codes, })
  assert_true(
    !@liwenfuel.verify_v2(bad_bytes, pol, original=orig, witness=gov.witness).ok,
  )
}

///|
test "cv14: govern and verify_v2 thread custom CostModel end-to-end" {
  let orig = lv2_import_module()
  let pol = lv2_policy()
  let custom = @liwenfuel.default_cost_model().with_import_call_cost(37)
  let g_def = @liwenfuel.govern(orig, pol)
  let g_cust = @liwenfuel.govern(orig, pol, cost=custom)
  assert_true(g_cust.cert.rule_sha256 != g_def.cert.rule_sha256)
  assert_true(
    @liwenfuel.verify_v2(
      g_cust.bytes,
      pol,
      original=orig,
      witness=g_cust.witness,
      cost=custom,
    ).ok,
  )
  assert_true(
    !@liwenfuel.verify_v2(
      g_cust.bytes,
      pol,
      original=orig,
      witness=g_cust.witness,
    ).ok,
  )
}
