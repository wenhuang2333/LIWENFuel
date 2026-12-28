///|
/// V1 辅助函数契约：操作码、立即数值、类型、局部变量与导出索引都必须精确绑定。
fn encode_with_codes(m : @wasm.Module, codes : Array[@wasm.FuncBody]) -> Bytes {
  @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports: m.exports,
    start: m.start,
    codes,
    passthrough: m.passthrough,
    customs: m.customs,
  })
}

///|
fn assert_vf102(mutated : Bytes, original : Bytes) -> Unit raise {
  let r = @verify.verify(
    mutated,
    Some(original),
    @verify.VerifyConfig::default(),
  )
  assert_false(r.ok)
  let mut hit = false
  for v in r.violations {
    if v.code == "VF-102" {
      hit = true
    }
  }
  assert_true(hit)
}

///|
fn helper_fixture() -> (Bytes, Bytes, @wasm.Module) raise {
  let original = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(original, @instrument.Config::default())
  assert_true(
    @verify.verify(out.bytes, Some(original), @verify.VerifyConfig::default()).ok,
  )
  (original, out.bytes, @wasm.decode_module(out.bytes))
}

///|
test "V1 rejects changed helper immediate values" {
  let (original, _, m) = helper_fixture()
  let base = m.funcs.length() - 7
  let fuel_global = m.globals.length() - 2
  let status_global = m.globals.length() - 1
  let cases : Array[(Int32, Int32, @wasm.Imm)] = [
    (base, 0, @wasm.Imm::I32(0)),
    (base + 1, 0, @wasm.Imm::Idx(status_global)),
    (base + 2, 1, @wasm.Imm::I64(1L)),
    (base + 3, 0, @wasm.Imm::Idx(fuel_global)),
    (base + 4, 2, @wasm.Imm::Idx(1)),
    (base + 5, 2, @wasm.Imm::Idx(0)),
    (base + 6, 2, @wasm.Imm::Idx(0)),
  ]
  for (helper, index, imm) in cases {
    let codes = m.codes.copy()
    let instrs = codes[helper].instrs.copy()
    let old = instrs[index]
    instrs[index] = {
      opcode: old.opcode,
      name: old.name,
      imm,
      offset: old.offset,
    }
    codes[helper] = { locals: codes[helper].locals, instrs, }
    assert_vf102(encode_with_codes(m, codes), original)
  }
}

///|
test "V1 rejects changed helper locals and function types" {
  let (original, _, m) = helper_fixture()
  let grow = m.funcs.length() - 3
  let codes = m.codes.copy()
  codes[grow] = { locals: [], instrs: codes[grow].instrs, }
  assert_vf102(encode_with_codes(m, codes), original)

  let types = m.types.copy()
  let altered_type = types.length()
  types.push(b"\x60\x02\x7f\x7f\x01\x7f")
  let funcs = m.funcs.copy()
  funcs[grow] = altered_type
  let changed = @wasm.encode_module({
    types,
    imports: m.imports,
    funcs,
    globals: m.globals,
    exports: m.exports,
    start: m.start,
    codes: m.codes,
    passthrough: m.passthrough,
    customs: m.customs,
  })
  assert_vf102(changed, original)
}

///|
test "V1 binds ABI exports to the canonical helper indices" {
  let base = build_module(b"\x41\x01\x0b", false, false, "run")
  let m0 = @wasm.decode_module(base)
  let types = m0.types.copy()
  types.push(b"\x60\x00\x01\x7e")
  let funcs = m0.funcs.copy()
  funcs.push(1)
  let codes = m0.codes.copy()
  codes.push({
    locals: [],
    instrs: [
      { opcode: 0x42, name: "i64.const", imm: @wasm.Imm::I64(0L), offset: -1, },
      { opcode: 0x0B, name: "end", imm: @wasm.Imm::None, offset: -1, },
    ],
  })
  let original = @wasm.encode_module({
    types,
    imports: m0.imports,
    funcs,
    globals: m0.globals,
    exports: m0.exports,
    start: m0.start,
    codes,
    passthrough: m0.passthrough,
    customs: m0.customs,
  })
  let out = @instrument.instrument(original, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let exports = m.exports.copy()
  let mut i = 0
  while i < exports.length() {
    if exports[i].name == "__lf_fuel_get" {
      exports[i] = { name: exports[i].name, kind: exports[i].kind, index: 1, }
    }
    i = i + 1
  }
  let mutated = @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports,
    start: m.start,
    codes: m.codes,
    passthrough: m.passthrough,
    customs: m.customs,
  })
  assert_vf102(mutated, original)
}

///|
test "V2 requires the canonical void block type in charge fragments" {
  let original = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(original, @instrument.Config::default())
  assert_true(
    @verify.verify(out.bytes, Some(original), @verify.VerifyConfig::default()).ok,
  )
  let m = @wasm.decode_module(out.bytes)
  let instrs = m.codes[0].instrs.copy()
  let mut changed = false
  let mut i = 0
  while i < instrs.length() {
    if instrs[i].opcode == 0x04 {
      instrs[i] = {
        opcode: 0x04,
        name: instrs[i].name,
        imm: @wasm.Imm::BlockType(b'\x7f'),
        offset: instrs[i].offset,
      }
      changed = true
      break
    }
    i = i + 1
  }
  assert_true(changed)
  let codes = m.codes.copy()
  codes[0] = { locals: m.codes[0].locals, instrs, }
  let r = @verify.verify(
    encode_with_codes(m, codes),
    Some(original),
    @verify.VerifyConfig::default(),
  )
  assert_false(r.ok)
}
