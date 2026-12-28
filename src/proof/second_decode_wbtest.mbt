///|
/// 第二 Wasm 解码器的白盒测试。
///
/// 覆盖简单模块、多种立即数形态、与共享解码器不一致的定位，以及
/// 不支持指令前缀的拒绝。

///|
test "second decoder matches the shared decoder on a simple module" {
  let input = wb_module_with_body(b"\x00\x41\x01\x0b")
  let m = @wasm.decode_module(input)
  let d = try second_decode_module(input) catch {
    _ => abort("second decoder must accept the simple module")
  } noraise {
    d => d
  }
  match second_decode_mismatch(m, d) {
    Some((_, message)) => abort("decoders disagree: " + message)
    None => ()
  }
}

///|
fn sdw_rich_body() -> Bytes {
  // block; br_table; i32.load; select_t; f32.const; f64.const;
  // memory.fill; memory.copy; memory.init; call_indirect; ref.null.
  b"\x00" +
  b"\x02\x7f" +
  b"\x41\x01\x0e\x02\x00\x00\x00" +
  b"\x41\x00\x28\x02\x10" +
  b"\x41\x00\x28\x02\xff\xff\xff\xff\x0f" +
  b"\x41\x7f\x1a" +
  b"\x42\x7f\x1a" +
  b"\x41\x00\x41\x00\x41\x00\x1c\x01\x7f" +
  b"\x43\x00\x00\x80\x3f\x1a" +
  b"\x44\x00\x00\x00\x00\x00\x00\xf0\x3f\x1a" +
  b"\xfc\x0b\x00" +
  b"\xfc\x0a\x00\x00" +
  b"\xfc\x08\x00\x00" +
  b"\x11\x00\x00" +
  b"\xd0\x70\x1a" +
  b"\x0b\x0b"
}

///|
test "second decoder matches immediates across supported instruction forms" {
  let input = wb_module_with_body(sdw_rich_body())
  let m = @wasm.decode_module(input)
  let d = try second_decode_module(input) catch {
    _ => abort("second decoder must accept the instruction forms")
  } noraise {
    d => d
  }
  match second_decode_mismatch(m, d) {
    Some((_, message)) => abort("decoders disagree: " + message)
    None => ()
  }
}

///|
test "second-built module mirrors decoded instructions" {
  let input = wb_module_with_body(sdw_rich_body())
  let shared = @wasm.decode_module(input)
  let decoded = try second_decode_module(input) catch {
    _ => abort("second decoder must accept the instruction forms")
  } noraise {
    d => d
  }
  let built = try second_module_from_bytes(input) catch {
    _ => abort("second module construction must accept the instruction forms")
  } noraise {
    m => m
  }
  assert_eq(built.funcs.length(), shared.funcs.length())
  assert_eq(built.exports.length(), shared.exports.length())
  assert_eq(built.exports[0].name, shared.exports[0].name)
  assert_eq(built.exports[0].index, shared.exports[0].index)
  assert_eq(built.codes.length(), shared.codes.length())
  let bi = built.codes[0].instrs
  let si = shared.codes[0].instrs
  let di = decoded.codes[0].instrs
  assert_eq(bi.length(), si.length())
  let mut i = 0
  while i < bi.length() {
    assert_eq(bi[i].offset, si[i].offset)
    assert_eq(bi[i].opcode, si[i].opcode)
    assert_true(second_imm_matches(di[i].imm, bi[i].imm))
    i = i + 1
  }
}

///|
test "second decoder locates an immediate mismatch" {
  let first = wb_module_with_body(b"\x00\x41\x01\x0b")
  let second = wb_module_with_body(b"\x00\x41\x02\x0b")
  let m = @wasm.decode_module(first)
  let d = try second_decode_module(second) catch {
    _ => abort("second decoder must accept the changed module")
  } noraise {
    d => d
  }
  match second_decode_mismatch(m, d) {
    Some((_, message)) => assert_true(message.contains("immediate"))
    None => abort("different constants must not compare equal")
  }
}

///|
fn sdw_kind_matches(
  opcode : Int32,
  shared : @wasm.ImmKind,
  second : SecondImmKind,
) -> Bool {
  match (shared, second) {
    (@wasm.ImmKind::None, NoImm) => true
    (@wasm.ImmKind::BlockType, BlockTypeKind) => true
    (@wasm.ImmKind::Idx, IndexKind) => true
    (@wasm.ImmKind::Idx2, TwoIndexKind) => true
    (@wasm.ImmKind::BrTable, BrTableKind) => true
    (@wasm.ImmKind::I32, I32Kind) => true
    (@wasm.ImmKind::I64, I64Kind) => true
    (@wasm.ImmKind::F32, F32Kind) => true
    (@wasm.ImmKind::F64, F64Kind) => true
    (@wasm.ImmKind::MemArg, MemArgKind) => true
    (@wasm.ImmKind::MemIdx, IndexKind) => true
    (@wasm.ImmKind::MemFill, IndexKind) => true
    (@wasm.ImmKind::Mem2, TwoIndexKind) => true
    (@wasm.ImmKind::DataIdx, TwoIndexKind) => true
    (@wasm.ImmKind::Table2, TwoIndexKind) => true
    (@wasm.ImmKind::ElemIdx, TwoIndexKind) => true
    (@wasm.ImmKind::SelectT, SelectTKind) => true
    (@wasm.ImmKind::Special, TwoIndexKind) => opcode == 0x11 || opcode == 0x13
    (@wasm.ImmKind::Special, RefTypeKind) => opcode == 0xD0
    (@wasm.ImmKind::Special, NoImm) =>
      opcode != 0x11 && opcode != 0x13 && opcode != 0xD0
    _ => false
  }
}

///|
test "second decoder classifies every opcode in the shared table" {
  for info in @wasm.op_table() {
    let second = try second_imm_kind(info.opcode) catch {
      _ =>
        abort("second decoder is missing opcode 0x" + info.opcode.to_string())
    } noraise {
      k => k
    }
    assert_true(sdw_kind_matches(info.opcode, info.imm, second))
  }
}

///|
/// 覆盖导入、表/内存透传、全局、起始、数据计数/数据和自定义节的模块。
/// 参数让负例只改一个字段，其余节保持逐字节相同。
fn sdw_full_module(
  module_name : String,
  global_init : Int32,
  start : Int32?,
  mem_min : Int32,
  custom_payload : Bytes,
) -> Bytes {
  let types : Array[Bytes] = [b"\x60\x00\x00"]
  // 单表/单内存 Profile：表与内存在这里取定义节形态，不再同时导入，
  // 避免导入项与定义项相加超过一张表/一张内存。
  let imports : Array[@wasm.Import] = [
    { module_name, field_name: "log", kind: b'\x00', desc: b"\x00", },
    { module_name, field_name: "base", kind: b'\x03', desc: b"\x7f\x00", },
  ]
  let funcs : Array[Int32] = [0]
  let global_one = if global_init == 0 {
    b"\x7f\x01\x41\x00\x0b"
  } else {
    b"\x7f\x01\x41\x01\x0b"
  }
  let globals : Array[Bytes] = [global_one, b"\x7e\x00\x42\x00\x0b"]
  let exports : Array[@wasm.Export] = [
    { name: "run", kind: b'\x00', index: 1, },
    { name: "mem", kind: b'\x02', index: 0, },
    { name: "tbl", kind: b'\x01', index: 0, },
    { name: "g", kind: b'\x03', index: 1, },
  ]
  let codes : Array[@wasm.FuncBody] = [
    {
      locals: [{ count: 1, valtype: b"\x7f", }],
      instrs: [
        { opcode: 0x41, name: "", imm: @wasm.Imm::I32(0), offset: 0, },
        { opcode: 0x1A, name: "", imm: @wasm.Imm::None, offset: 0, },
        { opcode: 0x0B, name: "", imm: @wasm.Imm::None, offset: 0, },
      ],
    },
  ]
  let memory_payload = if mem_min == 1 {
    b"\x01\x00\x01"
  } else {
    b"\x01\x00\x02"
  }
  let passthrough : Array[(Int32, Bytes)] = [
    (4, b"\x01\x70\x00\x01"),
    (5, memory_payload),
    (9, b"\x01\x00\x41\x00\x0b\x00"),
    (12, b"\x01"),
    (11, b"\x01\x00\x41\x00\x0b\x01\x61"),
  ]
  let customs : Array[@wasm.Custom] = [
    { name: "liwenfuel.cert", payload: custom_payload, },
    { name: "empty", payload: b"", },
  ]
  @wasm.encode_module({
    types,
    imports,
    funcs,
    globals,
    exports,
    start,
    codes,
    passthrough,
    customs,
  })
}

///|
test "second decoder mirrors every section of a full module" {
  let bytes = sdw_full_module("env", 0, Some(1), 1, b"\x01\x02\x03")
  let shared = @wasm.decode_module(bytes)
  match second_decode_check(bytes, shared) {
    Some(message) => abort(message)
    None => ()
  }
  let built = try second_module_from_bytes(bytes) catch {
    _ => abort("second module construction must accept the full module")
  } noraise {
    m => m
  }
  assert_eq(built.imports.length(), shared.imports.length())
  let mut i = 0
  while i < built.imports.length() {
    assert_eq(built.imports[i].module_name, shared.imports[i].module_name)
    assert_eq(built.imports[i].field_name, shared.imports[i].field_name)
    assert_eq(built.imports[i].kind, shared.imports[i].kind)
    assert_true(
      second_bytes_equal(built.imports[i].desc, shared.imports[i].desc),
    )
    i = i + 1
  }
  assert_eq(built.imported_func_count(), 1)
  assert_eq(built.globals.length(), shared.globals.length())
  assert_eq(built.start, shared.start)
  assert_eq(built.passthrough.length(), shared.passthrough.length())
  i = 0
  while i < built.passthrough.length() {
    assert_eq(built.passthrough[i].0, shared.passthrough[i].0)
    assert_true(
      second_bytes_equal(built.passthrough[i].1, shared.passthrough[i].1),
    )
    i = i + 1
  }
  assert_eq(built.customs.length(), shared.customs.length())
  i = 0
  while i < built.customs.length() {
    assert_eq(built.customs[i].name, shared.customs[i].name)
    assert_true(
      second_bytes_equal(built.customs[i].payload, shared.customs[i].payload),
    )
    i = i + 1
  }
}

///|
test "second decoder locates mismatches in every preserved section" {
  let base = sdw_full_module("env", 0, Some(1), 1, b"\x01\x02\x03")
  let shared = @wasm.decode_module(base)
  let cases : Array[(Bytes, String)] = [
    (sdw_full_module("enx", 0, Some(1), 1, b"\x01\x02\x03"), "import"),
    (sdw_full_module("env", 1, Some(1), 1, b"\x01\x02\x03"), "global"),
    (sdw_full_module("env", 0, Some(0), 1, b"\x01\x02\x03"), "start"),
    (sdw_full_module("env", 0, Some(1), 2, b"\x01\x02\x03"), "passthrough"),
    (sdw_full_module("env", 0, Some(1), 1, b"\x01\x02\x04"), "custom"),
  ]
  for entry in cases {
    let (bytes, what) = entry
    let d = try second_decode_module(bytes) catch {
      _ => abort("second decoder must accept the changed module")
    } noraise {
      d => d
    }
    match second_decode_mismatch(shared, d) {
      Some((_, message)) => assert_true(message.contains(what))
      None => abort("a changed " + what + " must not compare equal")
    }
  }
}

///|
test "second decoder rejects an unsupported prefix" {
  let input = wb_module_with_body(b"\x00\xfd\x00\x0b")
  let rejected = try second_decode_module(input) catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(rejected)
}

///|
test "second decoder rejects multi-table and multi-memory totals" {
  let cases : Array[Bytes] = [
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x11\x02" +
    b"\x01\x6D\x01\x61\x01\x70\x00\x01" +
    b"\x01\x6D\x01\x62\x01\x70\x00\x01",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x09\x01\x01\x6D\x01\x74\x01\x70\x00\x01" +
    b"\x04\x04\x01\x70\x00\x01",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x0F\x02" +
    b"\x01\x6D\x01\x61\x02\x00\x01" +
    b"\x01\x6D\x01\x62\x02\x00\x01",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x08\x01\x01\x6D\x01\x6D\x02\x00\x01" +
    b"\x05\x03\x01\x00\x01",
  ]
  for bytes in cases {
    let rejected = try second_decode_module(bytes) catch {
      _ => true
    } noraise {
      _ => false
    }
    assert_true(rejected)
  }
  let legal = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x10\x02" +
    b"\x01\x6D\x01\x61\x01\x70\x00\x01" +
    b"\x01\x6D\x01\x62\x02\x00\x01"
  let _ = second_decode_module(legal)
}

///|
test "second decoder rejects unpaired control flow" {
  let prefix = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A"
  let bodies : Array[Bytes] = [
    b"\x01\x03\x00\x02\x40", b"\x01\x03\x00\x0B\x0B", b"\x01\x06\x00\x02\x40\x05\x0B\x0B",
  ]
  for body in bodies {
    let bytes = prefix +
      @wasm.encode_uleb32((2 + body.length()).reinterpret_as_uint()) +
      body
    let rejected = try second_decode_module(bytes) catch {
      _ => true
    } noraise {
      _ => false
    }
    assert_true(rejected)
  }
  let paired = prefix +
    @wasm.encode_uleb32(8U) +
    b"\x01\x06\x00\x04\x40\x05\x0B\x0B"
  let _ = second_decode_module(paired)
}

///|
test "second decoder rejects branch labels beyond depth" {
  let prefix = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00"
  let cases : Array[Bytes] = [
    prefix + b"\x0A\x09\x01\x07\x00\x02\x40\x0C\x05\x0B\x0B",
    prefix + b"\x0A\x0D\x01\x0B\x00\x02\x40\x41\x00\x0E\x01\x05\x05\x0B\x0B",
    prefix + b"\x0A\x06\x01\x04\x00\x0C\x05\x0B",
    prefix + b"\x0A\x08\x01\x06\x00\x20\x00\xD5\x05\x0B",
  ]
  for bytes in cases {
    let rejected = try second_decode_module(bytes) catch {
      _ => true
    } noraise {
      _ => false
    }
    assert_true(rejected)
  }
  let valid = prefix + b"\x0A\x09\x01\x07\x00\x02\x40\x0C\x00\x0B\x0B"
  let _ = second_decode_module(valid)
}
