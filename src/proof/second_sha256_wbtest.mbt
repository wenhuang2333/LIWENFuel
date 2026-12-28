///|
/// 第二 SHA-256 的白盒测试：FIPS 180-4 向量、填充边界与共享实现的
/// 差分对照。

///|
fn ssw_bytes(n : Int32) -> Bytes {
  let out : Array[Byte] = Array::make(n, b'\x00')
  let mut i = 0
  while i < n {
    out[i] = (i % 256).to_byte()
    i = i + 1
  }
  Bytes::from_array(out)
}

///|
test "second SHA-256 matches FIPS 180-4 vectors" {
  assert_eq(
    second_sha256_hex(b""),
    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  )
  assert_eq(
    second_sha256_hex(b"abc"),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
  assert_eq(
    second_sha256_hex(
      b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
    ),
    "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
  )
  let million : Array[Byte] = Array::make(1000000, b'a')
  assert_eq(
    second_sha256_hex(Bytes::from_array(million)),
    "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0",
  )
}

///|
test "second SHA-256 matches the shared implementation across padding boundaries" {
  for n in [0, 1, 55, 56, 63, 64, 65, 119, 120, 128, 129, 1000] {
    let data = ssw_bytes(n)
    assert_eq(second_sha256_hex(data), @cert.sha256_hex(data))
    assert_eq(second_sha256_hex(data).length(), 64)
  }
}

///|
test "second SHA-256 matches the shared implementation on module bytes" {
  let module_bytes = sdw_full_module("env", 0, Some(1), 1, b"\x01\x02\x03")
  assert_eq(second_sha256_hex(module_bytes), @cert.sha256_hex(module_bytes))
  assert_eq(
    second_sha256_hex(wb_countdown_module()),
    @cert.sha256_hex(wb_countdown_module()),
  )
}
