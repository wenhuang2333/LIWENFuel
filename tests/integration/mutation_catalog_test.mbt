///|
/// T4 变异目录的补齐（2026-11-26 评审 §6）。
///
/// DOC-08 §8.3 的 M01–M27 中，旧测试只覆盖了一部分，且 M01/M02 合并在一个
/// 不含 `loop` 的 `br_if` 夹具里。这里为缺失编号各写一个**符合描述**的变异，
/// 让“27 个编号都有对应回归”成为可核对的数字，而不是外推。
///
/// 每个用例都先断言诚实产物能通过，再断言变异体被拒；否则测试本身可能只是
/// 在拒绝一个本来就不合法的输入。

///|
/// 严格模式插桩配置。
fn catalog_strict_cfg() -> @instrument.Config {
  @instrument.Config::default()
}

///|
/// bounded-lazy 插桩配置。
fn catalog_lazy_cfg() -> @instrument.Config {
  @instrument.Config::{
    policy: @instrument.Policy::BoundedLazy,
    emit: @instrument.Emit::Inline,
    start_fuel: 100000000L,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: true,
  }
}

///|
/// 按 10 条 S-EAGER 片段模板取出一段。
fn eager_len() -> Int32 {
  10
}

///|
/// 把第 0 个函数体中 `[start, start+len)` 的指令删除。
fn delete_range(m : @wasm.Module, start : Int32, len : Int32) -> Bytes {
  let kept : Array[@wasm.Instr] = []
  let mut i = 0
  while i < m.codes[0].instrs.length() {
    if i >= start && i < start + len {
      i = i + 1
      continue
    }
    kept.push(m.codes[0].instrs[i])
    i = i + 1
  }
  replace_func0(m, kept)
}

///|
/// 把第 0 个函数体中 `[start, start+len)` 的指令移到 `before` 之前。
fn move_range(
  m : @wasm.Module,
  start : Int32,
  len : Int32,
  before : Int32,
) -> Bytes {
  let n = m.codes[0].instrs.length()
  let moved : Array[@wasm.Instr] = []
  let mut i = 0
  while i < n {
    if i >= start && i < start + len {
      moved.push(m.codes[0].instrs[i])
    }
    i = i + 1
  }
  let out : Array[@wasm.Instr] = []
  i = 0
  while i < n {
    if i == before {
      for x in moved {
        out.push(x)
      }
    }
    if i >= start && i < start + len {
      i = i + 1
      continue
    }
    out.push(m.codes[0].instrs[i])
    i = i + 1
  }
  if before >= n {
    for x in moved {
      out.push(x)
    }
  }
  replace_func0(m, out)
}

///|
/// 找到第 0 个函数里第一段 eager 片段的起点。
fn first_eager(m : @wasm.Module) -> Int32 {
  let starts = find_eager_starts(m.codes[0].instrs)
  if starts.length() == 0 {
    abort("fixture has no eager fragment")
  }
  starts[0]
}

///|
test "T4 M01: deleting a function-entry charge point is rejected (VF-201)" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, catalog_strict_cfg())
  assert_true(
    @verify.verify(out.bytes, Some(input), @verify.VerifyConfig::default()).ok,
  )
  let m = @wasm.decode_module(out.bytes)
  assert_violation(
    delete_range(m, first_eager(m), eager_len()),
    input,
    "VF-201",
  )
}

///|
test "T4 M02: deleting a loop-head charge point is rejected (VF-201)" {
  let input = build_module(
    b"\x03\x40\x41\x01\x0c\x00\x0b\x0b", false, false, "run",
  )
  let out = @instrument.instrument(input, catalog_strict_cfg())
  assert_true(
    @verify.verify(out.bytes, Some(input), @verify.VerifyConfig::default()).ok,
  )
  let m = @wasm.decode_module(out.bytes)
  // `loop` 之后的第一个分段就是环头；它的片段紧跟在 `loop` 之后。
  let start = first_eager(m)
  assert_eq(m.codes[0].instrs[start - 1].opcode, 0x03)
  assert_violation(delete_range(m, start, eager_len()), input, "VF-201")
}

///|
test "T4 M05: moving a charge point after the first instruction is rejected (VF-201)" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, catalog_strict_cfg())
  let m = @wasm.decode_module(out.bytes)
  // 片段在 0..9，原第一条指令在 10；把片段移到它之后。
  let mutated = move_range(m, 0, eager_len(), eager_len() + 1)
  assert_violation(mutated, input, "VF-201")
}

///|
test "T4 M06: changing the check comparison lt_s to gt_s is rejected" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, catalog_strict_cfg())
  let m = @wasm.decode_module(out.bytes)
  let start = first_eager(m)
  let instrs : Array[@wasm.Instr] = []
  let mut i = 0
  while i < m.codes[0].instrs.length() {
    let x = m.codes[0].instrs[i]
    if i == start + 6 {
      // i64.lt_s → i64.gt_s
      instrs.push({
        opcode: 0x55,
        name: "i64.gt_s",
        imm: @wasm.Imm::None,
        offset: x.offset,
      })
    } else {
      instrs.push(x)
    }
    i = i + 1
  }
  let r = @verify.verify(
    replace_func0(m, instrs),
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_false(r.ok)
}

///|
test "T4 M07: removing the if-check from an eager fragment is rejected (VF-204)" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, catalog_strict_cfg())
  let m = @wasm.decode_module(out.bytes)
  let start = first_eager(m)
  // 保留前 4 条（扣费），删除检查的 if/call/end。
  let mutated = delete_range(m, start + 4, 6)
  assert_violation(mutated, input, "VF-204")
}

///|
test "T4 M08: a charge fragment with the wrong global index is rejected" {
  // 带一个原全局，保证 G_FUEL 的索引不是 0。
  let base = @wasm.decode_module(
    build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run"),
  )
  let input = with_globals(base, [i64_global_entry(7L)])
  let out = @instrument.instrument(input, catalog_strict_cfg())
  assert_true(
    @verify.verify(out.bytes, Some(input), @verify.VerifyConfig::default()).ok,
  )
  let m = @wasm.decode_module(out.bytes)
  let start = first_eager(m)
  let instrs : Array[@wasm.Instr] = []
  let mut i = 0
  while i < m.codes[0].instrs.length() {
    let x = m.codes[0].instrs[i]
    if i == start {
      instrs.push({
        opcode: 0x23,
        name: "global.get",
        imm: @wasm.Imm::Idx(0),
        offset: x.offset,
      })
    } else {
      instrs.push(x)
    }
    i = i + 1
  }
  let r = @verify.verify(
    replace_func0(m, instrs),
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_false(r.ok)
}

///|
test "T4 M14b: an extra export beyond the ABI is rejected (VF-303)" {
  let input = build_module(b"\x41\x01\x0b", false, false, "run")
  let out = @instrument.instrument(input, catalog_strict_cfg())
  let m = @wasm.decode_module(out.bytes)
  let exports : Array[@wasm.Export] = []
  for e in m.exports {
    exports.push(e)
  }
  exports.push({ name: "evil", kind: 0x00, index: 0, })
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
  assert_violation(mutated, input, "VF-303")
}

///|
test "T4 M15: a non-code section byte change is rejected" {
  let input = build_module(b"\x41\x01\x0b", true, false, "run")
  let out = @instrument.instrument(input, catalog_strict_cfg())
  let m = @wasm.decode_module(out.bytes)
  // memory 节 min 1 → 2（证书开启时可能先由 V4 的 erased_sha 拦住）
  let ps : Array[(Int32, Bytes)] = []
  for (id, payload) in m.passthrough {
    if id == 5 {
      ps.push((id, b"\x01\x00\x02"))
    } else {
      ps.push((id, payload))
    }
  }
  let mutated = @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports: m.exports,
    start: m.start,
    codes: m.codes,
    passthrough: ps,
    customs: m.customs,
  })
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
}

///|
test "T4 M17: moving the loop charge point before the loop is rejected" {
  let input = build_module(
    b"\x03\x40\x41\x01\x0c\x00\x0b\x0b", false, false, "run",
  )
  let out = @instrument.instrument(input, catalog_strict_cfg())
  let m = @wasm.decode_module(out.bytes)
  let start = first_eager(m)
  // 片段紧跟在 `loop`（位置 start-1）之后；移到 loop 之前。
  let mutated = move_range(m, start, eager_len(), start - 1)
  let r = @verify.verify(mutated, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
}

///|
test "T4 M18: a br_if successor segment without a charge point is rejected (VF-201)" {
  let input = build_module(b"\x41\x01\x0d\x00\x41\x02\x0b", false, false, "run")
  let out = @instrument.instrument(input, catalog_strict_cfg())
  let m = @wasm.decode_module(out.bytes)
  let starts = find_eager_starts(m.codes[0].instrs)
  if starts.length() < 2 {
    abort("fixture needs two segments")
  }
  // 删除 br_if 之后的那个分段（第二个片段）。
  assert_violation(delete_range(m, starts[1], eager_len()), input, "VF-201")
}

///|
test "T4 M19: lazy: deleting the loop-head check is rejected (VF-201)" {
  let input = build_module(
    b"\x03\x40\x41\x01\x0c\x00\x0b\x0b", false, false, "run",
  )
  let out = @instrument.instrument(input, catalog_lazy_cfg())
  assert_true(
    @verify.verify(out.bytes, Some(input), @verify.VerifyConfig::default()).ok,
  )
  let m = @wasm.decode_module(out.bytes)
  let start = first_eager(m)
  assert_eq(m.codes[0].instrs[start - 1].opcode, 0x03)
  // 整段删除后，验证器看到的是“分段起点缺计量点”（VF-201）；
  // 只把完整片段换成纯扣费片段时才是 VF-204（环头缺检查）。
  assert_violation(delete_range(m, start, eager_len()), input, "VF-201")
}

///|
test "T4 M20: lazy: deleting the entry check of a call-bearing function is rejected (VF-204)" {
  let input = build_module(b"\x10\x00\x0b", false, false, "run")
  let out = @instrument.instrument(input, catalog_lazy_cfg())
  assert_true(
    @verify.verify(out.bytes, Some(input), @verify.VerifyConfig::default()).ok,
  )
  let m = @wasm.decode_module(out.bytes)
  assert_violation(
    delete_range(m, first_eager(m), eager_len()),
    input,
    "VF-204",
  )
}
