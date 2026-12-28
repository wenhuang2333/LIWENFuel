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
        let _s = try
          @instrument.instrument(
            Bytes::from_array(mutated),
            @instrument.Config::default(),
          )
        catch {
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
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  let fb : Array[Byte] = [b'\x00']
  for b in body {
    fb.push(b)
  }
  let cp : Array[Byte] = [b'\x01']
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
    cp.push(b)
  }
  for b in fb {
    cp.push(b)
  }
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
  let input = build_module(
    b"\x41\x01\x04\x40\x41\x02\x05\x41\x03\x0b\x0b", false, false, "run",
  )
  let r1 = @instrument.instrument(input, @instrument.Config::default())
  let r2 = @instrument.instrument(input, @instrument.Config::default())
  assert_eq(r1.bytes, r2.bytes)
}

///|
/// 路线图 T5：对 verify 与证书解析做确定性变异扫描，任何输入都不得 panic。
/// `moon test` 中 panic 即失败，因此“通过”本身即在证明不 panic。
test "T5 fuzz: verify and certificate parsing never panic" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let bytes = out.bytes.to_array()
  let mut pos = 0
  while pos < bytes.length() {
    // 单字节翻转后交给 verify（带原模块），只要求不 panic。
    let mut1 = bytes.copy()
    mut1[pos] = (mut1[pos].to_int() ^ 0xFF).to_byte()
    let _r1 = @verify.verify(
      Bytes::from_array(mut1),
      Some(input),
      @verify.VerifyConfig::default(),
    )
    pos = pos + 1
  }
  // 证书解析：任意截断/篡改都只应返回 None，不得 panic。
  let mut cut = 0
  let cert = match @wasm.decode_module(out.bytes) {
    m => {
      let mut p = b""
      for c in m.customs {
        if c.name == "liwenfuel.cert" {
          p = c.payload
        }
      }
      p
    }
  }
  let cb = cert.to_array()
  while cut <= cb.length() {
    let prefix : Array[Byte] = []
    let mut i = 0
    while i < cut {
      prefix.push(cb[i])
      i = i + 1
    }
    let _c = @cert.parse_certificate(Bytes::from_array(prefix))
    cut = cut + 1
  }
  assert_true(true)
}
