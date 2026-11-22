///|
test "FR-12 error codes" {
  assert_eq(@wasm.LfError::Malformed("x", 0).code(), "LF-E001")
  assert_eq(@wasm.LfError::Unsupported("simd", 0).code(), "LF-E002")
  assert_eq(@wasm.LfError::ExportCollision("main").code(), "LF-E003")
  assert_eq(@wasm.LfError::CostModel("ct-1").code(), "LF-E004")
  assert_eq(@wasm.LfError::LimitExceeded("module").code(), "LF-E005")
  assert_eq(@wasm.LfError::Internal(3, "x").code(), "LF-E900")
}

///|
test "NFR-12 offset carried in diagnostics" {
  let e = @wasm.LfError::Malformed("bad leb", 412)
  assert_eq(e.offset(), 412)
  assert_eq(e.describe(), "LF-E001 bad leb (at byte 0x19c)")
  assert_eq(@wasm.LfError::ExportCollision("main").offset(), -1)
}

///|
test "hex_of" {
  assert_eq(@wasm.hex_of(0), "0")
  assert_eq(@wasm.hex_of(10), "a")
  assert_eq(@wasm.hex_of(255), "ff")
  assert_eq(@wasm.hex_of(412), "19c")
}
