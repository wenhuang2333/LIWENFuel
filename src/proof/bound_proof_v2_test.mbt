///|
/// `BoundProofV2` 编码、解析与独立检查器测试。

///|
fn bp2_push(res : Array[Byte], items : Array[Byte]) -> Unit {
  for b in items {
    res.push(b)
  }
}

///|
fn bp2_uleb(v : Int32) -> Array[Byte] {
  @wasm.encode_uleb32(v.reinterpret_as_uint()).to_array()
}

///|
fn bp2_section(res : Array[Byte], id : Int32, payload : Array[Byte]) -> Unit {
  res.push(id.to_byte())
  bp2_push(res, bp2_uleb(payload.length()))
  bp2_push(res, payload)
}

///|
/// n 个 `() -> ()` 函数，导出第 0 个为 `run`，可选内存。
fn bp2_module(mem_min : Int32, bodies : Array[Array[Byte]]) -> Bytes {
  let res : Array[Byte] = []
  bp2_push(res, b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array())
  bp2_section(res, 1, [0x01, 0x60, 0x00, 0x00])
  let funcs : Array[Byte] = bp2_uleb(bodies.length())
  for _ in bodies {
    funcs.push(0x00)
  }
  bp2_section(res, 3, funcs)
  if mem_min >= 0 {
    bp2_section(res, 5, [0x01, 0x00, mem_min.to_byte()])
  }
  let export_payload : Array[Byte] = [0x01, 0x03, 0x72, 0x75, 0x6E, 0x00, 0x00]
  bp2_section(res, 7, export_payload)
  let code_payload : Array[Byte] = bp2_uleb(bodies.length())
  for b in bodies {
    bp2_push(code_payload, bp2_uleb(b.length() + 1))
    code_payload.push(0x00)
    bp2_push(code_payload, b)
  }
  bp2_section(res, 10, code_payload)
  Bytes::from_array(res)
}

///|
fn bp2_loop_bytes() -> Array[Byte] {
  [
    0x41, 0x00, 0x21, 0x00, 0x03, 0x40, 0x20, 0x00, 0x41, 0x01, 0x6A, 0x21, 0x00,
    0x20, 0x00, 0x41, 0x0A, 0x49, 0x0D, 0x00, 0x0B, 0x0B,
  ]
}

///|
fn bp2_loop_offset(bytes : Bytes) -> Int32 {
  let m = try @wasm.decode_module(bytes) catch {
    _ => abort("test module failed to decode")
  } noraise {
    x => x
  }
  for ins in m.codes[0].instrs {
    if ins.opcode == 0x03 {
      return ins.offset
    }
  }
  abort("test module has no loop")
}

///|
fn bp2_loop_cert(bytes : Bytes) -> @proof.LoopCertV2 {
  {
    func_index: 0,
    loop_offset: bp2_loop_offset(bytes),
    iv_local: 0,
    step: 1L,
    is_increment: true,
    cmp_op: "lt_u32",
    upper_bound: 10L,
    iter_upper: 10L,
    wrap_free_proved: true,
  }
}

///|
fn bp2_proof(bytes : Bytes) -> @proof.BoundProofV2 {
  {
    schema_version: @proof.BOUND_PROOF_V2_SCHEMA,
    export_name: "run",
    orig_sha256: @cert.sha256_hex(bytes),
    fuel_upper: 100L,
    max_depth: 1,
    max_mem_pages: 0L,
    loops: [bp2_loop_cert(bytes)],
    calls: [],
  }
}

///|
test "bound-proof-v2 round-trips and verifies a loop certificate" {
  let bytes = bp2_module(-1, [bp2_loop_bytes()])
  let p = bp2_proof(bytes)
  let text = @proof.encode_bound_proof_v2(p)
  let back = @proof.parse_bound_proof_v2(text)
  assert_eq(back.schema_version, "bound-proof-v2")
  assert_eq(back.export_name, "run")
  assert_eq(back.orig_sha256, p.orig_sha256)
  assert_eq(back.fuel_upper, 100L)
  assert_eq(back.loops.length(), 1)
  assert_eq(back.loops[0].loop_offset, p.loops[0].loop_offset)
  assert_eq(back.loops[0].upper_bound, 10L)
  let check = @proof.verify_bound_proof_v2(bytes, back)
  assert_true(check.ok)
  assert_eq(check.result, "verified")
  assert_eq(check.code, "verified")
}

///|
test "bound-proof-v2 rejects a wrong module digest" {
  let bytes = bp2_module(-1, [bp2_loop_bytes()])
  let p = bp2_proof(bytes)
  let check = @proof.verify_bound_proof_v2(b"\x00\x01", p)
  assert_false(check.ok)
  assert_eq(check.code, "BP2-101")
}

///|
test "bound-proof-v2 rejects a loop offset that is not a loop" {
  let bytes = bp2_module(-1, [bp2_loop_bytes()])
  let p = bp2_proof(bytes)
  let bad = { ..p, loops: [{ ..p.loops[0], loop_offset: 0, }], }
  let check = @proof.verify_bound_proof_v2(bytes, bad)
  assert_false(check.ok)
  assert_eq(check.code, "BP2-202")
}

///|
test "bound-proof-v2 rejects non-positive step and unproven wrap freedom" {
  let bytes = bp2_module(-1, [bp2_loop_bytes()])
  let p = bp2_proof(bytes)
  let zero_step = { ..p, loops: [{ ..p.loops[0], step: 0L, }], }
  assert_eq(@proof.verify_bound_proof_v2(bytes, zero_step).code, "BP2-203")
  let unproved = { ..p, loops: [{ ..p.loops[0], wrap_free_proved: false, }], }
  assert_eq(@proof.verify_bound_proof_v2(bytes, unproved).code, "BP2-204")
}

///|
test "bound-proof-v2 rejects a wrap-around inequality violation" {
  let bytes = bp2_module(-1, [bp2_loop_bytes()])
  let p = bp2_proof(bytes)
  let bad = {
    ..p,
    loops: [
      {
        ..p.loops[0],
        cmp_op: "le_u32",
        upper_bound: 4294967295L,
        iter_upper: 1L,
      },
    ],
  }
  let check = @proof.verify_bound_proof_v2(bytes, bad)
  assert_false(check.ok)
  assert_eq(check.code, "BP2-205")
}

///|
test "bound-proof-v2 rejects non-negative and initial-page violations" {
  let bytes = bp2_module(2, [bp2_loop_bytes()])
  let p = bp2_proof(bytes)
  let negative_fuel = { ..p, fuel_upper: -1L, }
  assert_eq(@proof.verify_bound_proof_v2(bytes, negative_fuel).code, "BP2-104")
  let zero_depth = { ..p, max_depth: 0, }
  assert_eq(@proof.verify_bound_proof_v2(bytes, zero_depth).code, "BP2-105")
  let low_mem = { ..p, max_mem_pages: 1L, }
  assert_eq(@proof.verify_bound_proof_v2(bytes, low_mem).code, "BP2-106")
}

///|
test "bound-proof-v2 verifies call edges and rejects cycles" {
  let call_one : Array[Byte] = [0x10, 0x01, 0x0B]
  let plain : Array[Byte] = [0x0B]
  let backcall : Array[Byte] = [0x10, 0x00, 0x0B]
  let bytes = bp2_module(-1, [call_one, plain])
  let p : @proof.BoundProofV2 = {
    schema_version: @proof.BOUND_PROOF_V2_SCHEMA,
    export_name: "run",
    orig_sha256: @cert.sha256_hex(bytes),
    fuel_upper: 50L,
    max_depth: 2,
    max_mem_pages: 0L,
    loops: [],
    calls: [{ caller_func: 0, callee_func: 1, is_tail: false, }],
  }
  let ok = @proof.verify_bound_proof_v2(bytes, p)
  assert_true(ok.ok)
  let ghost = {
    ..p,
    calls: [{ caller_func: 0, callee_func: 0, is_tail: false, }],
  }
  assert_eq(@proof.verify_bound_proof_v2(bytes, ghost).code, "BP2-302")
  // 双向调用：两条边都存在，但形成环。
  let cyclic_bytes = bp2_module(-1, [call_one, backcall])
  let cyclic : @proof.BoundProofV2 = {
    ..p,
    orig_sha256: @cert.sha256_hex(cyclic_bytes),
    calls: [
      { caller_func: 0, callee_func: 1, is_tail: false, },
      { caller_func: 1, callee_func: 0, is_tail: false, },
    ],
  }
  let check = @proof.verify_bound_proof_v2(cyclic_bytes, cyclic)
  assert_false(check.ok)
  assert_eq(check.code, "BP2-303")
}

///|
test "bound-proof-v2 parsing keeps integers above 2^53 exact" {
  let bytes = bp2_module(-1, [bp2_loop_bytes()])
  let big = 9007199254740993L
  let p = { ..bp2_proof(bytes), fuel_upper: big, max_mem_pages: big, }
  let back = @proof.parse_bound_proof_v2(@proof.encode_bound_proof_v2(p))
  assert_eq(back.fuel_upper, big)
  assert_eq(back.max_mem_pages, big)
}

///|
test "bound-proof-v2 parser rejects a bad schema" {
  let kind = try {
    let _ = @proof.parse_bound_proof_v2(
      "{\"schema_version\":\"nope\",\"export\":\"run\",\"orig_sha256\":\"" +
      "0000000000000000000000000000000000000000000000000000000000000000" +
      "\",\"fuel_upper\":0,\"max_depth\":1,\"max_mem_pages\":0,\"loops\":[],\"calls\":[]}",
    )
    "none"
  } catch {
    @proof.ProofError::ProofUnsupported(_) => "unsupported"
    _ => "other"
  } noraise {
    x => x
  }
  assert_eq(kind, "unsupported")
}

///|
/// CV-02 回归：空 loops / 空 calls / 过小 max_depth 不能绕过 verify_bound_proof_v2。
test "cv02: bound-proof-v2 rejects uncovered loops, uncovered calls and shallow max_depth" {
  let loop_bytes = bp2_module(-1, [bp2_loop_bytes()])
  let no_loops : @proof.BoundProofV2 = { ..bp2_proof(loop_bytes), loops: [], }
  let c1 = @proof.verify_bound_proof_v2(loop_bytes, no_loops)
  assert_false(c1.ok)
  assert_eq(c1.code, "BP2-202")
  let call_bytes = bp2_module(-1, [[0x10, 0x01, 0x0B], [0x0B]])
  let no_calls : @proof.BoundProofV2 = {
    schema_version: @proof.BOUND_PROOF_V2_SCHEMA,
    export_name: "run",
    orig_sha256: @cert.sha256_hex(call_bytes),
    fuel_upper: 50L,
    max_depth: 2,
    max_mem_pages: 0L,
    loops: [],
    calls: [],
  }
  let c2 = @proof.verify_bound_proof_v2(call_bytes, no_calls)
  assert_false(c2.ok)
  assert_eq(c2.code, "BP2-302")
  let shallow : @proof.BoundProofV2 = {
    ..no_calls,
    max_depth: 1,
    calls: [{ caller_func: 0, callee_func: 1, is_tail: false, }],
  }
  let c3 = @proof.verify_bound_proof_v2(call_bytes, shallow)
  assert_false(c3.ok)
  assert_eq(c3.code, "BP2-105")
}
