///|
test "T1 uleb32 roundtrip and boundaries" {
  let cases : Array[UInt32] = [0U, 1U, 63U, 64U, 127U, 128U, 255U, 256U, 8191U, 8192U, 65535U, 65536U, 2097151U, 2097152U, 16777215U, 16777216U, 4294967295U]
  for v in cases {
    let enc = @wasm.encode_uleb32(v)
    let r = @wasm.Reader::new(enc)
    assert_eq(@wasm.read_uleb32(r), v)
  }
}

///|
test "T1 uleb32 known encodings" {
  assert_eq(@wasm.encode_uleb32(0U), b"\x00")
  assert_eq(@wasm.encode_uleb32(127U), b"\x7f")
  assert_eq(@wasm.encode_uleb32(128U), b"\x80\x01")
  assert_eq(@wasm.encode_uleb32(624485U), b"\xe5\x8e\x26")
}

///|
test "T1 sleb32 roundtrip and boundaries" {
  let cases : Array[Int] = [0, 1, -1, 63, 64, -64, -65, 127, -128, 8191, -8192, 65535, -65536, 2147483647, -2147483648]
  for v in cases {
    let enc = @wasm.encode_sleb32(v)
    let r = @wasm.Reader::new(enc)
    assert_eq(@wasm.read_sleb32(r), v)
  }
}

///|
test "T1 sleb32 known encodings" {
  assert_eq(@wasm.encode_sleb32(0), b"\x00")
  assert_eq(@wasm.encode_sleb32(-1), b"\x7f")
  assert_eq(@wasm.encode_sleb32(64), b"\xc0\x00")
  assert_eq(@wasm.encode_sleb32(-64), b"\x40")
  assert_eq(@wasm.encode_sleb32(-65), b"\xbf\x7f")
}

///|
test "T1 uleb64 and sleb64 roundtrip" {
  let uvals : Array[UInt64] = [0UL, 1UL, 127UL, 128UL, 65535UL, 4294967295UL, 18446744073709551615UL]
  for v in uvals {
    let enc = @wasm.encode_uleb64(v)
    let r = @wasm.Reader::new(enc)
    assert_eq(@wasm.read_uleb64(r), v)
  }
  let svals : Array[Int64] = [0L, -1L, 63L, -64L, 2147483647L, -2147483648L, 9223372036854775807L, -9223372036854775808L]
  for v in svals {
    let enc = @wasm.encode_sleb64(v)
    let r = @wasm.Reader::new(enc)
    assert_eq(@wasm.read_sleb64(r), v)
  }
}

///|
test "NFR-07 LEB128 length limits rejected" {
  // 6 字节 u32 超过上限
  let r = @wasm.Reader::new(b"\x80\x80\x80\x80\x80\x00")
  let e = try @wasm.read_uleb32(r) catch { err => err } noraise { _ => abort("expected error") }
  assert_eq(e.code(), "LF-E001")
}

///|
test "NFR-07 non-canonical encodings rejected" {
  let r1 = @wasm.Reader::new(b"\x80\x00")
  let e1 = try @wasm.read_uleb32(r1) catch { err => err } noraise { _ => abort("expected error") }
  assert_eq(e1.code(), "LF-E001")
  let r2 = @wasm.Reader::new(b"\xff\x7f")
  let e2 = try @wasm.read_sleb32(r2) catch { err => err } noraise { _ => abort("expected error") }
  assert_eq(e2.code(), "LF-E001")
}

///|
test "NFR-07 u32 overflow rejected" {
  // 5 字节但第 5 字节超出 4 位
  let r = @wasm.Reader::new(b"\xff\xff\xff\xff\x7f")
  let e = try @wasm.read_uleb32(r) catch { err => err } noraise { _ => abort("expected error") }
  assert_eq(e.code(), "LF-E001")
}

///|
test "T1 reader bounds checking" {
  let r = @wasm.Reader::new(b"\x01")
  let e = try r.read_bytes(4) catch { err => err } noraise { _ => abort("expected error") }
  assert_eq(e.code(), "LF-E001")
  assert_eq(e.offset(), 0)
}
