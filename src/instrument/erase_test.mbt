///|
test "INV-7 instrumented output re-encodes byte-identically" {
  let input = module_with_body(b"\x41\x01\x41\x02\x6a\x0b")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  assert_eq(@wasm.encode_module(m), out.bytes)
}

///|
test "V3 erase: stripping fragments recovers original function body" {
  let input = module_with_body(b"\x41\x01\x41\x02\x6a\x0b")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m_in = @wasm.decode_module(input)
  let m_out = @wasm.decode_module(out.bytes)
  // 原函数体指令序列是输出序列的子序列，且去掉片段后逐指令相等
  let erased = @instrument.erase_eager(m_out.codes[0].instrs)
  assert_eq(erased.length(), m_in.codes[0].instrs.length())
  for i in 0..<erased.length() {
    assert_eq(erased[i].opcode, m_in.codes[0].instrs[i].opcode)
  }
}

///|
test "V3 erase: loop body and entry fragments removed" {
  // loop ; i32.const 1 ; br 0 ; end ; end
  let input = module_with_body(b"\x03\x40\x41\x01\x0c\x00\x0b\x0b")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m_in = @wasm.decode_module(input)
  let m_out = @wasm.decode_module(out.bytes)
  let erased = @instrument.erase_eager(m_out.codes[0].instrs)
  assert_eq(erased.length(), m_in.codes[0].instrs.length())
  for i in 0..<erased.length() {
    assert_eq(erased[i].opcode, m_in.codes[0].instrs[i].opcode)
  }
}

///|
test "V3 erase: dynamic helper call removed" {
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
  let body = b"\x41\x01\x40\x00\x1a\x0b"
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
  let input = Bytes::from_array(res)
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m_out = @wasm.decode_module(out.bytes)
  // 输出的原函数体里应有一个 call 指向 F_DYN_GROW。
  // 模块有 1 个定义函数，新增函数自索引 1 起：F_EXHAUST=1, fuel_get=2,
  // fuel_set=3, status=4, F_DYN_GROW=5。
  let mut found_dyn_call = false
  for instr in m_out.codes[0].instrs {
    if instr.opcode == 0x10 {
      match instr.imm {
        @wasm.Imm::Idx(i) => {
          if i == 5 {
            found_dyn_call = true
          }
        }
        _ => ()
      }
    }
  }
  assert_true(found_dyn_call)
}
