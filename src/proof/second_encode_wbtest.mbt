///|
/// 第二 Wasm 编码器的白盒测试：与共享编码器逐操作码、逐边界值、整模块
/// 字节级对照。

///|
fn sew_sample_imm(opcode : Int32, kind : @wasm.ImmKind) -> @wasm.Imm {
  match kind {
    @wasm.ImmKind::None => @wasm.Imm::None
    @wasm.ImmKind::BlockType => @wasm.Imm::BlockType(b'\x40')
    @wasm.ImmKind::Idx => @wasm.Imm::Idx(7)
    @wasm.ImmKind::Idx2 => @wasm.Imm::Idx2(2, 3)
    @wasm.ImmKind::BrTable => @wasm.Imm::BrTable([1, 2], 3)
    @wasm.ImmKind::I32 => @wasm.Imm::I32(-65)
    @wasm.ImmKind::I64 => @wasm.Imm::I64(-1234567890123L)
    @wasm.ImmKind::F32 => @wasm.Imm::F32Bits(0xBF800000)
    @wasm.ImmKind::F64 => @wasm.Imm::F64Bits(0x3FF0000000000000L)
    @wasm.ImmKind::MemArg => @wasm.Imm::MemArg(2, -1)
    @wasm.ImmKind::MemIdx => @wasm.Imm::U32(0)
    @wasm.ImmKind::MemFill => @wasm.Imm::U32(0)
    @wasm.ImmKind::Mem2 => @wasm.Imm::Idx2(0, 0)
    @wasm.ImmKind::DataIdx => @wasm.Imm::Idx2(1, 0)
    @wasm.ImmKind::Table2 => @wasm.Imm::Idx2(0, 0)
    @wasm.ImmKind::ElemIdx => @wasm.Imm::Idx2(0, 0)
    @wasm.ImmKind::SelectT => @wasm.Imm::ValTypes([b'\x7f', b'\x7e'])
    @wasm.ImmKind::Special =>
      if opcode == 0x11 || opcode == 0x13 {
        @wasm.Imm::CallIndirect(1, 0)
      } else if opcode == 0xD0 {
        @wasm.Imm::RefType(b'\x70')
      } else {
        @wasm.Imm::None
      }
  }
}

///|
fn sew_assert_same(instr : @wasm.Instr, what : String) -> Unit {
  let shared = @wasm.encode_instr(instr)
  let second = second_encode_instr(instr)
  if !second_bytes_equal(shared, second) {
    abort("second encoder differs for " + what)
  }
}

///|
test "second encoder matches the shared encoder for every opcode" {
  for info in @wasm.op_table() {
    let opcode = info.opcode.to_int()
    let instr : @wasm.Instr = {
      opcode,
      name: "",
      imm: sew_sample_imm(opcode, info.imm),
      offset: 0,
    }
    sew_assert_same(instr, "opcode 0x" + opcode.to_string())
  }
}

///|
test "second encoder matches shared LEB128 boundary values" {
  for v in [0, 1, 63, 64, 127, 128, 16383, 16384, 2147483647] {
    sew_assert_same(
      { opcode: 0x41, name: "", imm: @wasm.Imm::I32(v), offset: 0, },
      "sleb32 " + v.to_string(),
    )
    sew_assert_same(
      { opcode: 0x41, name: "", imm: @wasm.Imm::I32(-v), offset: 0, },
      "sleb32 -" + v.to_string(),
    )
    sew_assert_same(
      { opcode: 0x20, name: "", imm: @wasm.Imm::Idx(v), offset: 0, },
      "uleb " + v.to_string(),
    )
  }
  for v in [0L, 1L, -1L, 63L, -64L, 8192L, -8193L, 2147483648L, -2147483649L] {
    sew_assert_same(
      { opcode: 0x42, name: "", imm: @wasm.Imm::I64(v), offset: 0, },
      "sleb64 " + v.to_string(),
    )
  }
}

///|
test "second encoder reproduces a full module byte for byte" {
  let bytes = sdw_full_module("env", 0, Some(1), 1, b"\x01\x02\x03")
  let m = @wasm.decode_module(bytes)
  let shared = @wasm.encode_module(m)
  let second = second_encode_module(m)
  if !second_bytes_equal(shared, second) {
    abort("second encoder does not reproduce the full module")
  }
}
