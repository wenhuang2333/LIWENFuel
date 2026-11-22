///|
/// 变异测试（T4，DOC-08 §8.3）。
///
/// 对插桩输出的可变量位置生成变异体，验证器必须拒绝所有“不健全”变异体。
/// 这里覆盖 M01/M02/M03/M09/M12/M13/M14/M16，均要求被拒。
///
/// 每个变异体都从同一插桩产物派生，避免夹具漂移。

///|
/// 用给定指令序列替换第 0 个函数的体，其余不动，返回新模块字节。
fn replace_func0(m : @wasm.Module, instrs : Array[@wasm.Instr]) -> Bytes {
  let codes : Array[@wasm.FuncBody] = []
  codes.push({ locals: m.codes[0].locals, instrs })
  let mut k = 1
  while k < m.codes.length() {
    codes.push(m.codes[k])
    k = k + 1
  }
  @wasm.encode_module({
    types: m.types, imports: m.imports, funcs: m.funcs, globals: m.globals,
    exports: m.exports, start: m.start, codes,
    passthrough: m.passthrough, customs: m.customs,
  })
}

///|
/// 验证并断言被拒。
fn assert_rejected(instrumented : Bytes, original : Bytes, want : String) -> Unit raise {
  let r = @verify.verify(instrumented, Some(original), @verify.VerifyConfig::default())
  assert_false(r.ok)
  let mut hit = false
  for v in r.violations {
    if v.code == want {
      hit = true
    }
  }
  assert_true(hit)
}

///|
/// 找出第 0 个函数里匹配 eager 片段起点的指令下标列表。
fn find_eager_starts(instrs : Array[@wasm.Instr]) -> Array[Int] {
  let out : Array[Int] = []
  let mut i = 0
  while i + 9 < instrs.length() {
    if instrs[i].opcode == 0x23 && instrs[i + 2].opcode == 0x7D &&
      instrs[i + 6].opcode == 0x53 && instrs[i + 7].opcode == 0x04 &&
      instrs[i + 8].opcode == 0x10 && instrs[i + 9].opcode == 0x0B {
      out.push(i)
    }
    i = i + 1
  }
  out
}

///|
test "T4 M01/M02: deleting any charge point is rejected (VF-201 or VF-203)" {
  // 一个含两个分段的模块：入口段 + br_if 之后的新分段
  let input = build_module(b"\x41\x01\x0d\x00\x41\x02\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let starts = find_eager_starts(m.codes[0].instrs)
  assert_true(starts.length() >= 2)
  for start in starts {
    // 删除从 start 起的 10 条片段
    let kept : Array[@wasm.Instr] = []
    let mut i = 0
    while i < m.codes[0].instrs.length() {
      if i >= start && i < start + 10 {
        i = i + 1
        continue
      }
      kept.push(m.codes[0].instrs[i])
      i = i + 1
    }
    let mutated = replace_func0(m, kept)
    let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
    assert_false(r.ok)
  }
}

///|
test "T4 M03: reducing a charge by 1 is rejected (VF-202)" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let instrs = m.codes[0].instrs
  let new_instrs : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i == 1 {
      // i64.const COST（原为 3）→ 2
      new_instrs.push({ opcode: instrs[i].opcode, name: instrs[i].name, imm: @wasm.Imm::I64(2L), offset: instrs[i].offset })
    } else {
      new_instrs.push(instrs[i])
    }
    i = i + 1
  }
  assert_rejected(replace_func0(m, new_instrs), input, "VF-202")
}

///|
test "T4 M04: in default mode, +1 charge is accepted (equivalent mutant)" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let instrs = m.codes[0].instrs
  let new_instrs : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i == 1 {
      new_instrs.push({ opcode: instrs[i].opcode, name: instrs[i].name, imm: @wasm.Imm::I64(4L), offset: instrs[i].offset })
    } else {
      new_instrs.push(instrs[i])
    }
    i = i + 1
  }
  let mutated = replace_func0(m, new_instrs)
  // 默认模式：多扣 1 可接受
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_true(r.ok)
  // exact 模式：多扣 1 不健全
  let cfg = @verify.VerifyConfig::{
    exact: true,
    cost: @cost.default_cost_model(),
    prefix: "__lf_",
    check_lazy: false,
  }
  let r2 = @verify.verify(mutated, Some(input), cfg)
  assert_false(r2.ok)
}

///|
test "T4 M09: F_EXHAUST without unreachable is rejected (VF-102)" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let base = m.funcs.length() - 7
  let body = m.codes[base]
  let new_instrs : Array[@wasm.Instr] = []
  for x in body.instrs {
    if x.opcode != 0x00 {
      new_instrs.push(x)
    }
  }
  let codes = m.codes.copy()
  codes[base] = { locals: body.locals, instrs: new_instrs }
  let mutated = @wasm.encode_module({
    types: m.types, imports: m.imports, funcs: m.funcs, globals: m.globals,
    exports: m.exports, start: m.start, codes,
    passthrough: m.passthrough, customs: m.customs,
  })
  assert_rejected(mutated, input, "VF-102")
}

///|
test "T4 M12: modifying an original instruction is rejected (VF-301)" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let new_instrs : Array[@wasm.Instr] = []
  for x in m.codes[0].instrs {
    if x.opcode == 0x6A {
      new_instrs.push({ opcode: 0x6B, name: "i32.sub", imm: @wasm.Imm::None, offset: x.offset })
    } else {
      new_instrs.push(x)
    }
  }
  assert_rejected(replace_func0(m, new_instrs), input, "VF-301")
}

///|
test "T4 M13: original code reading G_FUEL is rejected (VF-302)" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  // 在擦除后本应有的原指令前插一条 global.get G_FUEL（索引 = 全局数 - 2）
  let fuel_global = m.globals.length() - 2 + m.imported_global_count()
  let new_instrs : Array[@wasm.Instr] = []
  // 先放一个伪片段以保持“擦除后”长度一致，再插越界 global.get
  new_instrs.push({ opcode: 0x23, name: "global.get", imm: @wasm.Imm::Idx(fuel_global), offset: 0 })
  for x in m.codes[0].instrs {
    new_instrs.push(x)
  }
  let mutated = replace_func0(m, new_instrs)
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
}

///|
test "T4 M14: removing an ABI export is rejected (VF-101)" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  let exports : Array[@wasm.Export] = []
  for e in m.exports {
    if e.name != "__lf_status" {
      exports.push(e)
    }
  }
  let mutated = @wasm.encode_module({
    types: m.types, imports: m.imports, funcs: m.funcs, globals: m.globals,
    exports, start: m.start, codes: m.codes,
    passthrough: m.passthrough, customs: m.customs,
  })
  assert_rejected(mutated, input, "VF-101")
}

///|
test "T4 M16: stray fragment in a dead zone is rejected (VF-203)" {
  let input = build_module(b"\x41\x01\x0c\x00\x41\x02\x0b", false, false, "run")
  // 死区：br 0 之后到 end 之间。插桩器不会在那里放片段。
  let out = @instrument.instrument(input, @instrument.Config::default())
  let m = @wasm.decode_module(out.bytes)
  // 在死区的 i32.const 2 之前插入一个伪扣费片段
  let new_instrs : Array[@wasm.Instr] = []
  for x in m.codes[0].instrs {
    if x.opcode == 0x41 {
      // 插一个 global.get G_FUEL / i64.const 1 / i64.sub / global.set 片段
      let fg = m.globals.length() - 2 + m.imported_global_count()
      new_instrs.push({ opcode: 0x23, name: "global.get", imm: @wasm.Imm::Idx(fg), offset: 0 })
      new_instrs.push({ opcode: 0x42, name: "i64.const", imm: @wasm.Imm::I64(1L), offset: 0 })
      new_instrs.push({ opcode: 0x7D, name: "i64.sub", imm: @wasm.Imm::None, offset: 0 })
      new_instrs.push({ opcode: 0x24, name: "global.set", imm: @wasm.Imm::Idx(fg), offset: 0 })
    }
    new_instrs.push(x)
  }
  let mutated = replace_func0(m, new_instrs)
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  let mut stray = false
  for v in r.violations {
    if v.code == "VF-203" {
      stray = true
    }
  }
  assert_true(stray)
}
