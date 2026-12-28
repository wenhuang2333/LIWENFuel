///|
/// 动态计费的两条不健全边界（本轮修复回归）。
///
/// 这两条都曾被实现悄悄放过，因此各写一个变异测试钉住：
///
/// 1. **篡改动态辅助函数里的费率常量。** 把 `memory.grow` 的 `8192` 改成 0，
///    指令形态完全一样，但每个元素的扣费已经错了。V1 之前只算出
///    `dyn_grow_body_ok` 却从不判断，这种变异能直接通过验证。
/// 2. **`table.grow` / `table.fill` 的固定 100 必须真的扣。** cost-v1 声明
///    它们收费 100，而插桩器曾把它们映射成“无辅助函数”，结果一分不扣。
///
/// 第 2 条的运行时行为在 `tests/levels` 的 C4 向量里由真实引擎核对；
/// 这里核对规则侧：扣费点金额、以及验证器的重算是否接受。

///|
/// 把第 `fi` 个函数的体替换为新序列，其余不动。
fn with_body(
  m : @wasm.Module,
  fi : Int32,
  instrs : Array[@wasm.Instr],
) -> Bytes {
  let codes : Array[@wasm.FuncBody] = []
  let mut k = 0
  while k < m.codes.length() {
    if k == fi {
      codes.push({ locals: m.codes[k].locals, instrs, })
    } else {
      codes.push(m.codes[k])
    }
    k = k + 1
  }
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
/// 收集验证违规码。
fn vcodes(r : @verify.VerifyReport) -> Array[String] {
  let out : Array[String] = []
  for v in r.violations {
    out.push(v.code)
  }
  out
}

///|
/// 在谓词命中的第一个 `i64.const` 上做替换。
///
/// 用于“只改费率常量、不动指令形态”的变异：操作码序列完全保持原样。
fn rewrite_i64_const(
  instrs : Array[@wasm.Instr],
  nth : Int32,
  new_value : Int64,
) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  let mut seen = 0
  for x in instrs {
    if x.opcode == 0x42 {
      match x.imm {
        @wasm.Imm::I64(_) =>
          if seen == nth {
            out.push({
              opcode: x.opcode,
              name: x.name,
              imm: @wasm.Imm::I64(new_value),
              offset: x.offset,
            })
            seen = seen + 1
          } else {
            out.push(x)
            seen = seen + 1
          }
        _ => out.push(x)
      }
    } else {
      out.push(x)
    }
  }
  out
}

///|
/// 含 `memory.grow` 的模块：`memory.grow(delta)` 后丢弃结果。
fn grow_module() -> Bytes {
  build_module(b"\x41\x08\x40\x00\x1a\x0b", true, false, "run")
}

///|
test "T4 M11: tampering a dynamic helper rate constant is rejected" {
  let input = grow_module()
  let out = @instrument.instrument(input, @instrument.Config::default())
  // 诚实产物先要能过，否则下面证明不了什么。
  let honest = @verify.verify(
    out.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(honest.ok)
  let m = @wasm.decode_module(out.bytes)
  // 辅助函数是模块末尾 7 个；F_DYN_GROW 是其中倒数第 3 个。
  let dyn_grow_idx = m.funcs.length() - 3
  let body = m.codes[dyn_grow_idx]
  // 常量顺序：GROW_BASE(200)、GROW_PER_PAGE(8192)、0。
  // 把第 1 个（8192）改成 0：每页成本凭空消失，但形态一字未变。
  let tampered = rewrite_i64_const(body.instrs, 1, 0L)
  let mutated = with_body(m, dyn_grow_idx, tampered)
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  let mut hit = false
  for v in r.violations {
    if v.code == "VF-102" && v.message.contains("rate constant") {
      hit = true
    }
  }
  assert_true(hit)
}

///|
test "T4 M11b: tampering a dynamic bulk helper base constant is rejected" {
  let input = build_module(
    b"\x41\x00\x41\x01\x41\x10\xfc\x0b\x00\x0b", true, false, "run",
  )
  let out = @instrument.instrument(input, @instrument.Config::default())
  assert_true(
    @verify.verify(out.bytes, Some(input), @verify.VerifyConfig::default()).ok,
  )
  let m = @wasm.decode_module(out.bytes)
  let dyn_bulk8_idx = m.funcs.length() - 2
  let body = m.codes[dyn_bulk8_idx]
  // 第 0 个 i64.const 是 DYN_BASE(10)，改成 0。
  let tampered = rewrite_i64_const(body.instrs, 0, 0L)
  let mutated = with_body(m, dyn_bulk8_idx, tampered)
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  assert_true(vcodes(r).contains("VF-102"))
}

///|
test "table.fill is charged the fixed 100 declared by cost-v1" {
  // const dst=0 ; ref.null func ; const len=0 ; table.fill 0
  let input = build_module(
    b"\x41\x00\xd0\x70\x41\x00\xfc\x11\x00\x0b", false, false, "run",
  )
  // 这个模块需要一张表，build_module 不带表节，因此这里手工补一个。
  let with_table = try append_table(input) catch {
    _ => abort("append_table failed")
  } noraise {
    b => b
  }
  let out = @instrument.instrument(with_table, @instrument.Config::default())
  let r = @verify.verify(
    out.bytes,
    Some(with_table),
    @verify.VerifyConfig::default(),
  )
  assert_true(r.ok)
  // 固定 100 必须计入分段成本：三条 i32/ref 指令各 1，加 100 = 103。
  assert_eq(r.max_segment_cost, 103)
  assert_eq(@cost.fixed_dynamic_cost(0xFC11), @cost.TABLE_FIXED_COST)
  assert_eq(@cost.fixed_dynamic_cost(0xFC0F), @cost.TABLE_FIXED_COST)
}

///|
test "table.copy is charged 10 + n, not a flat weight" {
  // const dst=0 ; const src=0 ; const len=0 ; table.copy 0 0
  let input = build_module(
    b"\x41\x00\x41\x00\x41\x00\xfc\x0e\x00\x00\x0b", false, false, "run",
  )
  let with_table = try append_table(input) catch {
    _ => abort("append_table failed")
  } noraise {
    b => b
  }
  let out = @instrument.instrument(with_table, @instrument.Config::default())
  let r = @verify.verify(
    out.bytes,
    Some(with_table),
    @verify.VerifyConfig::default(),
  )
  assert_true(r.ok)
  // table.copy 是 10 + n（n=0 时 10），不是固定 100。
  assert_eq(@cost.fixed_dynamic_cost(0xFC0E), 0)
  assert_eq(@cost.dynamic_cost(0xFC0E, 1024L), 10L + 1024L)
}

///|
/// 给模块追加一张 `funcref` 表（元素数 8），保持节序。
fn append_table(module_bytes : Bytes) -> Bytes raise {
  let m = @wasm.decode_module(module_bytes)
  // 表节内容：1 张表，funcref(0x70)，无上限(0x00)，min 8
  let table_payload = b"\x01\x70\x00\x08"
  let passthrough : Array[(Int32, Bytes)] = []
  let mut inserted = false
  for (id, payload) in m.passthrough {
    // 表节（id 4）应排在内存（5）、导出（7）、代码（10）之前，
    // 因此只要遇到比它大的 id 就先插入。
    if !inserted && id > 4 {
      passthrough.push((4, table_payload))
      inserted = true
    }
    passthrough.push((id, payload))
  }
  if !inserted {
    passthrough.push((4, table_payload))
  }
  @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports: m.exports,
    start: m.start,
    codes: m.codes,
    passthrough,
    customs: m.customs,
  })
}
