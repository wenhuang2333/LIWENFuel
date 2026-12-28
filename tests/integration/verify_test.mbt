///|
test "T4 zero false positive: straight-line module" {
  let r = instrument_and_verify(b"\x41\x01\x41\x02\x6a\x0b", false)
  assert_true(r.ok)
  assert_eq(r.violations.length(), 0)
  assert_eq(r.charge_points, 1)
}

///|
test "T4 zero false positive: loop module" {
  // loop ; i32.const 1 ; br 0 ; end ; end
  let r = instrument_and_verify(b"\x03\x40\x41\x01\x0c\x00\x0b\x0b", false)
  assert_true(r.ok)
}

///|
test "T4 zero false positive: if/else module" {
  let r = instrument_and_verify(
    b"\x41\x01\x04\x40\x41\x02\x05\x41\x03\x0b\x0b", false,
  )
  assert_true(r.ok)
}

///|
test "T4 zero false positive: call module" {
  let r = instrument_and_verify(b"\x10\x00\x0b", false)
  assert_true(r.ok)
}

///|
test "T4 zero false positive: memory.grow module" {
  let r = instrument_and_verify(b"\x41\x01\x40\x00\x1a\x0b", true)
  assert_true(r.ok)
}

///|
test "T4 zero false positive: block and br_if" {
  let r = instrument_and_verify(
    b"\x02\x40\x41\x01\x0d\x00\x41\x02\x0b\x0b", false,
  )
  assert_true(r.ok)
}

///|
test "T4 mutant M01: delete entry charge point → VF-201" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  // 删除原函数体的前 10 条（即入口片段）
  let new_instrs : Array[@wasm.Instr] = []
  let mut i = 10
  while i < m.codes[0].instrs.length() {
    new_instrs.push(m.codes[0].instrs[i])
    i = i + 1
  }
  let codes : Array[@wasm.FuncBody] = []
  codes.push({ locals: m.codes[0].locals, instrs: new_instrs, })
  let mut k = 1
  while k < m.codes.length() {
    codes.push(m.codes[k])
    k = k + 1
  }
  let mutated = @wasm.encode_module({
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
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  // 删除计量点后分段起点不再有扣费记录 → VF-201「缺少计量点」
  assert_true(has_violation(r, "VF-201"))
  // 擦除后与原模块一致（片段确实被完整删除），因此不报 VF-301
  assert_true(!has_violation(r, "VF-301"))
}

///|
test "T4 mutant M03: reduce charge by 1 → VF-202" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  // 入口片段的第 2 条是 i64.const COST（下标 1），改成 COST-1
  let instrs = m.codes[0].instrs
  let new_instrs : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i == 1 {
      new_instrs.push({
        opcode: instrs[i].opcode,
        name: instrs[i].name,
        imm: @wasm.Imm::I64(2L),
        offset: instrs[i].offset,
      })
    } else {
      new_instrs.push(instrs[i])
    }
    i = i + 1
  }
  let codes : Array[@wasm.FuncBody] = []
  codes.push({ locals: m.codes[0].locals, instrs: new_instrs, })
  let mut k = 1
  while k < m.codes.length() {
    codes.push(m.codes[k])
    k = k + 1
  }
  let mutated = @wasm.encode_module({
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
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  assert_true(has_violation(r, "VF-202"))
}

///|
test "T4 mutant M09: F_EXHAUST loses unreachable → VF-102" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let base = m.funcs.length() - 7
  let body = m.codes[base]
  // F_EXHAUST = i32.const 1 / global.set / unreachable / end，删除 unreachable
  let new_instrs : Array[@wasm.Instr] = []
  for x in body.instrs {
    if x.opcode != 0x00 {
      new_instrs.push(x)
    }
  }
  let codes = m.codes.copy()
  codes[base] = { locals: body.locals, instrs: new_instrs, }
  let mutated = @wasm.encode_module({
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
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  assert_true(has_violation(r, "VF-102"))
}

///|
test "T4 mutant M12: modify original instruction → VF-301" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  // 找到擦除序列中的 i32.add（0x6A），改成 i32.sub（0x6B）
  let new_instrs : Array[@wasm.Instr] = []
  for x in m.codes[0].instrs {
    if x.opcode == 0x6A {
      new_instrs.push({
        opcode: 0x6B,
        name: "i32.sub",
        imm: @wasm.Imm::None,
        offset: x.offset,
      })
    } else {
      new_instrs.push(x)
    }
  }
  let codes : Array[@wasm.FuncBody] = []
  codes.push({ locals: m.codes[0].locals, instrs: new_instrs, })
  let mut k = 1
  while k < m.codes.length() {
    codes.push(m.codes[k])
    k = k + 1
  }
  let mutated = @wasm.encode_module({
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
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  assert_true(has_violation(r, "VF-301"))
}

///|
test "T4 mutant M14: remove ABI export → VF-101" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  // 去掉 __lf_status 导出
  let exports : Array[@wasm.Export] = []
  for e in m.exports {
    if e.name != "__lf_status" {
      exports.push(e)
    }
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
  let r = @verify.verify(mutated, None, @verify.VerifyConfig::default())
  assert_false(r.ok)
  assert_true(has_violation(r, "VF-101"))
}

///|
test "malformed metered module keeps the verification error contract" {
  let r = @verify.verify(b"not wasm", None, @verify.VerifyConfig::default())
  assert_false(r.ok)
  assert_eq(r.functions_checked, 0)
  assert_eq(r.erased_sha256, "")
  assert_eq(r.violations.length(), 1)
  assert_eq(r.violations[0].code, "VF-101")
  assert_eq(r.violations[0].func, -1)
  assert_eq(r.violations[0].offset, 0)
  assert_true(r.violations[0].message.contains("LF-E001"))
}

///|
test "unmetered module rejection keeps report counters non-negative" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let r = @verify.verify(input, None, @verify.VerifyConfig::default())
  assert_false(r.ok)
  assert_eq(r.functions_checked, 0)
  assert_true(has_violation(r, "VF-101"))
  assert_eq(r.violations[0].func, -1)
}

///|
/// 报告中是否含指定违规码。
fn has_violation(r : @verify.VerifyReport, code : String) -> Bool {
  for v in r.violations {
    if v.code == code {
      return true
    }
  }
  false
}

///|
test "T4 regression: br_if inside block/loop aligns plan and verify" {
  // block ; loop ; local.get 0 ; i32.const 1 ; i32.add ; local.set 0 ;
  // local.get 0 ; i32.const 5 ; i32.lt_s ; br_if 1 ; end ; end ; local.get 0 ; end
  // 需要 1 个 i32 局部变量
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
  let nm = @utf8.encode("run")
  let ep : Array[Byte] = [b'\x01']
  for b in @wasm.encode_uleb32(nm.length().reinterpret_as_uint()).to_array() {
    ep.push(b)
  }
  for b in nm.to_array() {
    ep.push(b)
  }
  ep.push(b'\x00')
  ep.push(b'\x00')
  push_section(res, 7, ep)
  let fb : Array[Byte] = [b'\x01', b'\x01', b'\x7f']
  for
    b in b"\x02\x40\x03\x40\x20\x00\x41\x01\x6a\x21\x00\x20\x00\x41\x05\x48\x0d\x01\x0b\x0b\x20\x00\x1a\x0b".to_array() {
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
  let out = @instrument.instrument(input, @instrument.Config::default())
  let r = @verify.verify(
    out.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(r.ok)
}
