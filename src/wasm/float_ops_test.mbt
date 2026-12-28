///|
/// LFS-2 浮点操作码分类表测试（Doc 03 §2.3）。
test "float ops: A class f32 arithmetic and rounding need canonicalization" {
  for
    op in [
      0x8D, 0x8E, 0x8F, 0x90, 0x91, 0x92, 0x93, 0x94, 0x95, 0x96, 0x97, 0xB6,
    ] {
    assert_eq(@wasm.classify_float_op(op).name(), "arith_f32")
    assert_true(@wasm.needs_nan_canon_f32(op))
    assert_false(@wasm.needs_nan_canon_f64(op))
  }
}

///|
test "float ops: B class f64 arithmetic and promotion need canonicalization" {
  for
    op in [
      0x9B, 0x9C, 0x9D, 0x9E, 0x9F, 0xA0, 0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0xBB,
    ] {
    assert_eq(@wasm.classify_float_op(op).name(), "arith_f64")
    assert_true(@wasm.needs_nan_canon_f64(op))
    assert_false(@wasm.needs_nan_canon_f32(op))
  }
}

///|
test "float ops: bit-exact abs/neg/copysign never canonicalized" {
  for op in [0x8B, 0x8C, 0x98, 0x99, 0x9A, 0xA6] {
    assert_eq(@wasm.classify_float_op(op).name(), "bit_exact")
    assert_false(@wasm.needs_nan_canon_f32(op))
    assert_false(@wasm.needs_nan_canon_f64(op))
  }
}

///|
test "float ops: integer converts, constants, loads and reinterpret are not canonicalized" {
  for op in [0xB2, 0xB3, 0xB4, 0xB5, 0xB7, 0xB8, 0xB9, 0xBA] {
    assert_eq(@wasm.classify_float_op(op).name(), "int_convert")
    assert_false(@wasm.needs_nan_canon_f32(op))
    assert_false(@wasm.needs_nan_canon_f64(op))
  }
  for op in [0x43, 0x44, 0x2A, 0x2B, 0xBE, 0xBF] {
    assert_eq(@wasm.classify_float_op(op).name(), "passthrough")
    assert_false(@wasm.needs_nan_canon_f32(op))
    assert_false(@wasm.needs_nan_canon_f64(op))
  }
}

///|
test "float ops: comparisons and stores are classified, not canonicalized" {
  for
    op in [
      0x5B, 0x5C, 0x5D, 0x5E, 0x5F, 0x60, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66,
    ] {
    assert_true(@wasm.is_float_cmp(op))
    assert_eq(@wasm.classify_float_op(op).name(), "float_cmp")
  }
  for
    op in [
      0x38, 0x39, 0xBC, 0xBD, 0xA8, 0xA9, 0xAA, 0xAB, 0xAE, 0xAF, 0xB0, 0xB1, 0xFC00,
      0xFC07,
    ] {
    assert_eq(@wasm.classify_float_op(op).name(), "float_store_or_reinterpret")
    assert_true(@wasm.is_float_opcode(op))
  }
}

///|
test "float ops: non-float opcodes stay NonFloat" {
  for op in [0x00, 0x01, 0x10, 0x41, 0x6A, 0xFC08, 0x10000] {
    assert_eq(@wasm.classify_float_op(op).name(), "non_float")
    assert_false(@wasm.is_float_opcode(op))
  }
  assert_eq(@wasm.CANON_NAN_F32_BITS, 0x7FC00000)
  assert_eq(@wasm.CANON_NAN_F64_BITS, 0x7FF8000000000000L)
}
