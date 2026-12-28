///|
/// R-05 回归：`verify --original` 必须比较全部原模块语义节（2026-11-26 评审）。
///
/// 旧实现只比较导入、函数体指令和 locals 数组长度，因此以下变异都能在
/// `--cert off` 下通过 `original-bound`：memory 的 min/max、locals 的值类型、
/// start 函数；探针还表明 global 初值与函数类型索引同样不在比较范围内。
///
/// 这些用例都用 `cert: false` 插桩：证书绑定（V4）不参与，只有 V3 能拦截。

///|
/// 关闭证书的插桩配置：让 V3 独立承担原模块等价性。
fn nocert_cfg() -> @instrument.Config {
  @instrument.Config::{
    policy: @instrument.Policy::Strict,
    emit: @instrument.Emit::Inline,
    start_fuel: 100000000L,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: false,
  }
}

///|
/// 断言验证失败并包含指定违规码。
fn assert_violation(
  instrumented : Bytes,
  original : Bytes,
  want : String,
) -> Unit raise {
  let r = @verify.verify(
    instrumented,
    Some(original),
    @verify.VerifyConfig::default(),
  )
  for v in r.violations {
    println("  " + v.code + " " + v.message)
  }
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
/// 用新的透传节替换模块里的同 id 节。
fn with_passthrough(m : @wasm.Module, id : Int32, payload : Bytes) -> Bytes {
  let ps : Array[(Int32, Bytes)] = []
  for (pid, ppayload) in m.passthrough {
    if pid == id {
      ps.push((id, payload))
    } else {
      ps.push((pid, ppayload))
    }
  }
  @wasm.encode_module({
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
}

///|
test "R-05: memory min change is rejected without a certificate (VF-303)" {
  let input = build_module(b"\x41\x01\x0b", true, false, "run")
  let out = @instrument.instrument(input, nocert_cfg())
  assert_true(
    @verify.verify(out.bytes, Some(input), @verify.VerifyConfig::default()).ok,
  )
  let m = @wasm.decode_module(out.bytes)
  // memory 节载荷：count=1, flags=0, min=1 → 改成 min=2
  let mutated = with_passthrough(m, 5, b"\x01\x00\x02")
  assert_violation(mutated, input, "VF-303")
}

///|
test "R-05: locals valtype change is rejected (VF-301)" {
  // 原模块带一个 i32 局部变量。
  let base = @wasm.decode_module(
    build_module(b"\x41\x01\x1a\x0b", false, false, "run"),
  )
  let with_local = @wasm.encode_module({
    types: base.types,
    imports: base.imports,
    funcs: base.funcs,
    globals: base.globals,
    exports: base.exports,
    start: base.start,
    codes: [
      {
        locals: [{ count: 1, valtype: b"\x7f", }],
        instrs: base.codes[0].instrs,
      },
    ],
    passthrough: base.passthrough,
    customs: base.customs,
  })
  let out = @instrument.instrument(with_local, nocert_cfg())
  assert_true(
    @verify.verify(out.bytes, Some(with_local), @verify.VerifyConfig::default()).ok,
  )
  let m = @wasm.decode_module(out.bytes)
  let codes : Array[@wasm.FuncBody] = []
  for c in m.codes {
    codes.push(c)
  }
  let body = codes[0]
  codes[0] = { locals: [{ count: 1, valtype: b"\x7e", }], instrs: body.instrs, }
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
  assert_violation(mutated, with_local, "VF-301")
}

///|
test "R-05: start function change is rejected (VF-303)" {
  let input = build_module(b"\x41\x01\x0b", false, true, "run")
  let out = @instrument.instrument(input, nocert_cfg())
  let m = @wasm.decode_module(out.bytes)
  let mutated = @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports: m.exports,
    start: Some(1),
    codes: m.codes,
    passthrough: m.passthrough,
    customs: m.customs,
  })
  assert_violation(mutated, input, "VF-303")
}
