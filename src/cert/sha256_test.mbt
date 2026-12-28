///|
test "T1 SHA-256 NIST empty vector" {
  assert_eq(
    @cert.sha256_hex(b""),
    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  )
}

///|
test "T1 SHA-256 NIST abc" {
  assert_eq(
    @cert.sha256_hex(b"abc"),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
}

///|
test "T1 SHA-256 NIST two-block message" {
  assert_eq(
    @cert.sha256_hex(
      b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
    ),
    "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
  )
}

///|
test "T1 SHA-256 incremental update equals one-shot" {
  let data = b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"
  let ctx = @cert.Sha256::new()
  ctx.update(data[0:10].to_owned())
  ctx.update(data[10:data.length()].to_owned())
  assert_eq(@cert.to_hex(ctx.finalize()), @cert.sha256_hex(data))
}

///|
test "FR-03 rule_id style truncation to 16 hex chars" {
  let h = @cert.sha256_hex(b"abc")
  assert_eq(h[0:16].to_owned(), "ba7816bf8f01cfea")
  assert_eq(h.length(), 64)
}

///|
test "T1 to_hex" {
  assert_eq(@cert.to_hex(b"\x00\x0f\xff"), "000fff")
  assert_eq(@cert.to_hex(b""), "")
}
