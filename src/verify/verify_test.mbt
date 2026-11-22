///|
test "T4 verify: minimal valid module passes" {
  // 构造空模块
  let m = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let r = @verify.verify(m, None, @verify.VerifyConfig::default())
  // 空模块没有 ABI，应报 VF-101
  assert_false(r.ok)
}
