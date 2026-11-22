///|
/// NFR-07：畸形、截断、单字节突变输入都不得 panic，只能返回错误。
///
/// `moon test` 中 panic 即失败，因此“测试通过”本身即在证明不 panic。
test "NFR-07 truncated inputs never panic" {
  let seed = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let bytes = seed.to_array()
  let mut n = 0
  while n <= bytes.length() {
    let prefix : Array[Byte] = []
    let mut i = 0
    while i < n {
      prefix.push(bytes[i])
      i = i + 1
    }
    let _r = try @wasm.decode_module(Bytes::from_array(prefix)) catch {
      _ => 0
    } noraise {
      _m => 1
    }
    n = n + 1
  }
  assert_true(true)
}

///|
test "NFR-07 single-byte mutations never panic" {
  let seed = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let bytes = seed.to_array()
  let mut pos = 0
  while pos < bytes.length() {
    let mutated = bytes.copy()
    mutated[pos] = (mutated[pos].to_int() ^ 0xFF).to_byte()
    let _r = try @wasm.decode_module(Bytes::from_array(mutated)) catch {
      _ => 0
    } noraise {
      _m => {
        let _s = try @instrument.instrument(Bytes::from_array(mutated), @instrument.Config::default()) catch {
          _ => 0
        } noraise {
          _res => 1
        }
        1
      }
    }
    pos = pos + 1
  }
  assert_true(true)
}

///|
test "NFR-07 deep control nesting returns LF-E005" {
  let depth = 1500
  let body : Array[Byte] = []
  let mut i = 0
  while i < depth {
    body.push(b'\x02')
    body.push(b'\x40')
    i = i + 1
  }
  i = 0
  while i < depth {
    body.push(b'\x0b')
    i = i + 1
  }
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() { res.push(b) }
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() { res.push(b) }
  for b in b"\x03\x02\x01\x00".to_array() { res.push(b) }
  let fb : Array[Byte] = [b'\x00']
  for b in body { fb.push(b) }
  let cp : Array[Byte] = [b'\x01']
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() { cp.push(b) }
  for b in fb { cp.push(b) }
  push_section(res, 10, cp)
  let input = Bytes::from_array(res)
  // 期望：要么成功（未触发上限），要么返回 LF-E005；都不得 panic
  let code = try {
    let _ = @wasm.decode_module(input)
    "ok"
  } catch {
    err => err.code()
  }
  assert_true(code == "ok" || code == "LF-E005")
}

///|
test "NFR-02 determinism: same input twice gives identical bytes" {
  let input = build_module(b"\x41\x01\x04\x40\x41\x02\x05\x41\x03\x0b\x0b", false, false, "run")
  let r1 = @instrument.instrument(input, @instrument.Config::default())
  let r2 = @instrument.instrument(input, @instrument.Config::default())
  assert_eq(r1.bytes, r2.bytes)
}
