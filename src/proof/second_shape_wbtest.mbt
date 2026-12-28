///|
fn wb_module_with_body(body : Bytes) -> Bytes {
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
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
fn wb_countdown_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00\x01\x06\x01\x60\x01\x7f\x01\x7f\x03\x02\x01\x00\x07\x07\x01\x03\x72\x75\x6e\x00\x00\x0a\x1d\x01\x1b\x00\x02\x40\x03\x40\x20\x00\x45\x0d\x01\x41\x07\x1a\x20\x00\x41\x01\x6b\x21\x00\x0c\x00\x0b\x0b\x20\x00\x0b"
}

///|
fn wb_module_with_memory_body(body : Bytes) -> Bytes {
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
  for b in b"\x05\x03\x01\x00\x01".to_array() {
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
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
test "second analyzer derives the same countdown expression" {
  let m = @wasm.decode_module(wb_countdown_module())
  let memo : Array[SecondShape?] = Array::make(m.codes.length(), None)
  let visiting : Array[Bool] = Array::make(m.codes.length(), false)
  let shape = second_shape(m, 0, memo, visiting)
  assert_eq(second_canonical(second_expression(shape)), "(5 + (n0 * 12))")
  assert_eq(shape.loops.length(), 1)
  assert_eq(shape.loops[0].counter, 0)
  assert_eq(shape.loops[0].zero_check_cost, 4L)
  assert_eq(shape.loops[0].iteration_cost, 12L)
}

///|
test "second analyzer evaluates ceil_div on non-negative values" {
  let expr = SecondExpr::CeilDiv(SecondExpr::Const(9L), 8L)
  assert_eq(second_eval(expr, []), 2L)
  let zero = SecondExpr::CeilDiv(SecondExpr::Const(0L), 8L)
  assert_eq(second_eval(zero, []), 0L)
}

///|
test "second analyzer rejects an indirect call" {
  let input = wb_module_with_body(b"\x41\x00\x11\x00\x00\x0b")
  let m = @wasm.decode_module(input)
  let memo : Array[SecondShape?] = Array::make(m.codes.length(), None)
  let visiting : Array[Bool] = Array::make(m.codes.length(), false)
  let err = try second_shape(m, 0, memo, visiting) catch {
    e => e
  } noraise {
    _ => abort("expected the second analyzer to reject an indirect call")
  }
  match err {
    SecondUnsupported(message) => assert_true(message.contains("indirect call"))
  }
}

///|
test "second call reachability follows a two-level chain" {
  let input = b"\x00\x61\x73\x6d\x01\x00\x00\x00\x01\x10\x03\x60\x01\x7f\x01\x7f\x60\x01\x7f\x01\x7f\x60\x01\x7f\x01\x7f\x03\x04\x03\x00\x00\x00\x07\x07\x01\x03\x72\x75\x6e\x00\x00\x0a\x17\x03\x06\x00\x20\x00\x10\x01\x0b\x06\x00\x20\x00\x10\x02\x0b\x07\x00\x20\x00\x41\x01\x6a\x0b"
  let m = @wasm.decode_module(input)
  let calls = second_reachable_calls(m, 0)
  assert_eq(calls.length(), 2)
  assert_eq(calls[0].func, 0)
  assert_eq(calls[0].target, 1)
  assert_eq(calls[1].func, 1)
  assert_eq(calls[1].target, 2)
}

///|
test "second analyzer rejects a dynamic size that is not a parameter" {
  let input = wb_module_with_memory_body(
    b"\x41\x00\x41\x00\x41\x01\x6a\xfc\x0b\x00\x0b",
  )
  let m = @wasm.decode_module(input)
  let memo : Array[SecondShape?] = Array::make(m.codes.length(), None)
  let visiting : Array[Bool] = Array::make(m.codes.length(), false)
  let err = try second_shape(m, 0, memo, visiting) catch {
    e => e
  } noraise {
    _ => abort("expected the second analyzer to reject the dynamic operand")
  }
  match err {
    SecondUnsupported(message) => assert_true(message.contains("dynamic cost"))
  }
}

///|
/// br_on_null 不是间接调用；第二分析器拒绝它时，诊断必须指向引用值条件分支。
test "second analyzer rejects a reference-value conditional branch" {
  let input = wb_module_with_body(b"\x02\x40\xd0\x70\xd5\x00\x1a\x0b\x0b")
  let m = @wasm.decode_module(input)
  let memo : Array[SecondShape?] = Array::make(m.codes.length(), None)
  let visiting : Array[Bool] = Array::make(m.codes.length(), false)
  let err = try second_shape(m, 0, memo, visiting) catch {
    e => e
  } noraise {
    _ => abort("expected the second analyzer to reject br_on_null")
  }
  match err {
    SecondUnsupported(message) =>
      assert_true(message.contains("conditional branch on a reference value"))
  }
}
