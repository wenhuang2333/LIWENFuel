///|
/// 第二扫描器结构比较的白盒测试。
///
/// 不需要插桩器：直接解码两个手写模块，把其中一个的函数体当作擦除结果，
/// 验证比较逻辑接受相等结构、拒绝不同的指令与局部变量。

///|
fn scw_module_with_body(body : Bytes) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  for b in b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00".to_array() {
    res.push(b)
  }
  let fb : Array[Byte] = []
  fb.push(b'\x00')
  for b in body.to_array() {
    fb.push(b)
  }
  let payload : Array[Byte] = []
  payload.push(b'\x01')
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
    payload.push(b)
  }
  for b in fb {
    payload.push(b)
  }
  res.push(b'\x0a')
  for b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
fn scw_body(bytes : Bytes) -> Array[@wasm.Instr] {
  let m = @wasm.decode_module(bytes) catch {
    _ => abort("test module must decode")
  }
  m.codes[0].instrs
}

///|
fn scw_evidence_from_module(bytes : Bytes) -> SecondCoverageEvidence {
  let m = @wasm.decode_module(bytes) catch {
    _ => abort("test module must decode")
  }
  let bodies : Array[Array[@wasm.Instr]] = [m.codes[0].instrs]
  let locals : Array[Array[@wasm.LocalDecl]] = [m.codes[0].locals]
  {
    witnesses: [],
    erased_sha256: "",
    erased_bodies: bodies,
    erased_locals: locals,
    invariant_errors: [],
  }
}

///|
fn scw_scan(
  segments : Array[SecondSeg],
  charges : Array[SecondCharge],
  dyn_calls : Array[(Int, Int)],
  dyn_sites : Array[(Int, Int)],
) -> SecondScan {
  {
    erased: [],
    charges,
    segments,
    max_segment_cost: 0,
    dyn_calls,
    dyn_sites,
  }
}

///|
fn scw_abi() -> SecondCoverageAbi {
  {
    original_functions: 1,
    imported_functions: 0,
    fuel_global: 0,
    exhaust_function: 1,
    dyn_functions: [1, 2, 3],
  }
}

///|
test "second coverage invariant rejects a segment without a charge" {
  let seg : SecondSeg = {
    start: 0,
    length: 1,
    cost: 1,
    is_loop_head: false,
    is_entry: true,
    call_target: -1,
  }
  let scan = scw_scan([seg], [], [], [])
  match second_coverage_invariant_error(scan, scw_abi()) {
    Some(message) => assert_true(message.contains("no charge"))
    None => abort("a segment without a charge must be rejected")
  }
}

///|
test "second coverage invariant rejects a dynamic site without a helper" {
  let seg : SecondSeg = {
    start: 1,
    length: 1,
    cost: 1,
    is_loop_head: false,
    is_entry: false,
    call_target: -1,
  }
  let charge : SecondCharge = { pos: 1, amount: 1L, has_check: false }
  let scan = scw_scan([seg], [charge], [], [(1, 0x40)])
  match second_coverage_invariant_error(scan, scw_abi()) {
    Some(message) => assert_true(message.contains("no helper call"))
    None => abort("a dynamic site without a helper must be rejected")
  }
}

///|
test "second coverage edge check rejects an uncharged entry" {
  let erased = scw_body(scw_module_with_body(b"\x41\x01\x0b"))
  let scan = scw_scan([], [], [], [])
  let scan = { ..scan, erased, }
  let abi = scw_abi()
  match second_coverage_edge_error(scan, abi) {
    Some(message) => assert_true(message.contains("entry position 0"))
    None => abort("an uncharged entry must be rejected")
  }
}

///|
test "second coverage edge check rejects an uncovered branch target" {
  // block { br 0 }; 1; end
  let erased = scw_body(
    scw_module_with_body(b"\x02\x40\x0c\x00\x0b\x41\x01\x0b"),
  )
  let seg : SecondSeg = {
    start: 1,
    length: 1,
    cost: 2,
    is_loop_head: false,
    is_entry: true,
    call_target: -1,
  }
  let scan = scw_scan([seg], [], [], [])
  let scan = { ..scan, erased, }
  match second_coverage_edge_error(scan, scw_abi()) {
    Some(message) => assert_true(message.contains("branch at 1"))
    None => abort("an uncovered branch target must be rejected")
  }
}

///|
test "independent erasure comparison accepts an identical body" {
  let original = scw_module_with_body(b"\x41\x01\x41\x02\x6a\x0b")
  let second = scw_evidence_from_module(original)
  assert_eq(second_coverage_structure_error(original, second), None)
}

///|
test "independent erasure comparison rejects a changed instruction" {
  let original = scw_module_with_body(b"\x41\x01\x41\x02\x6a\x0b")
  let other = scw_module_with_body(b"\x41\x01\x41\x03\x6a\x0b")
  let second = scw_evidence_from_module(other)
  match second_coverage_structure_error(original, second) {
    Some((func, message)) => {
      assert_eq(func, 0)
      assert_true(message.contains("differs"))
    }
    None => abort("changed instruction must not match the original")
  }
}
