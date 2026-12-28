///|
/// 第二轮基线 P0：收据里的 `start_fuel` 必须与模块里 `G_FUEL` 的初始化值
/// 绑定，`G_STATUS` 必须初始化为 0（VF-105）。
///
/// 只校验全局的类型与可变性、或只重算函数体，会留下一个验证盲区：
/// 把 `G_FUEL` 的初值从 1000 改成 1000000，模块仍然“验证通过”，但实例化
/// 阶段（start function）的预算承诺已经不成立。

///|
/// 构造 `G_FUEL` 的初始化字节：i64.const v ; end。
fn gt_fuel_entry(v : Int64) -> Bytes {
  let out : Array[Byte] = [b'\x7e', b'\x01', b'\x42']
  for b in @wasm.encode_sleb64(v).to_array() {
    out.push(b)
  }
  out.push(b'\x0b')
  Bytes::from_array(out)
}

///|
/// 构造 `G_STATUS` 的初始化字节：i32.const v ; end。
fn gt_status_entry(v : Int32) -> Bytes {
  let out : Array[Byte] = [b'\x7f', b'\x01', b'\x41']
  for b in @wasm.encode_sleb32(v).to_array() {
    out.push(b)
  }
  out.push(b'\x0b')
  Bytes::from_array(out)
}

///|
/// 替换模块最后两个全局（`G_FUEL`、`G_STATUS`）的条目并重新编码。
fn gt_with_globals(
  module_bytes : Bytes,
  fuel_entry : Bytes,
  status_entry : Bytes,
) -> Bytes raise {
  let m = @wasm.decode_module(module_bytes)
  let n = m.globals.length()
  if n < 2 {
    raise @wasm.LfError::Malformed("module has fewer than two globals", 0)
  }
  let globals : Array[Bytes] = []
  let mut i = 0
  while i < n {
    if i == n - 2 {
      globals.push(fuel_entry)
    } else if i == n - 1 {
      globals.push(status_entry)
    } else {
      globals.push(m.globals[i])
    }
    i = i + 1
  }
  @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals,
    exports: m.exports,
    start: m.start,
    codes: m.codes,
    passthrough: m.passthrough,
    customs: m.customs,
  })
}

///|
/// 报告里是否有指定码且消息含给定子串的违规。
fn gt_has(
  report : @verify.VerifyReport,
  code : String,
  needle : String,
) -> Bool {
  for v in report.violations {
    if v.code == code && v.message.contains(needle) {
      return true
    }
  }
  false
}

///|
/// 一个可验证的基线：默认 strict 插桩 + 原模块。
fn gt_fixture() -> (@instrument.InstrumentResult, Bytes) raise {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  (out, input)
}

///|
/// 基线本身应通过，且不报 VF-105。
test "R-04 clean instrumented module binds globals and passes" {
  let (out, input) = gt_fixture()
  let r = @verify.verify(
    out.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(r.ok)
  assert_false(gt_has(r, "VF-105", ""))
}

///|
/// 篡改 `G_FUEL` 的初值：模块仍可解码，但收据的 start_fuel 已失真。
test "R-04 changed G_FUEL initializer is rejected as VF-105" {
  let (out, input) = gt_fixture()
  let bad = gt_with_globals(
    out.bytes,
    gt_fuel_entry(999999999L),
    gt_status_entry(0),
  )
  let r = @verify.verify(bad, Some(input), @verify.VerifyConfig::default())
  assert_true(!r.ok)
  assert_true(gt_has(r, "VF-105", "start_fuel"))
}

///|
/// 篡改 `G_STATUS` 的初值：状态全局必须从 0 开始，否则第一次
/// `__lf_status()` 就会报告一个不存在的失败。
test "R-04 nonzero G_STATUS initializer is rejected as VF-105" {
  let (out, input) = gt_fixture()
  let bad = gt_with_globals(
    out.bytes,
    gt_fuel_entry(100000000L),
    gt_status_entry(1),
  )
  let r = @verify.verify(bad, Some(input), @verify.VerifyConfig::default())
  assert_true(!r.ok)
  assert_true(gt_has(r, "VF-105", "G_STATUS"))
}

///|
/// 初始化表达式形态不对（`global.get` 而非常量）也必须拒绝。
test "R-04 non-constant G_FUEL initializer is rejected" {
  let (out, input) = gt_fixture()
  let bad = gt_with_globals(
    out.bytes,
    Bytes::from_array([b'\x7e', b'\x01', b'\x23', b'\x00', b'\x0b']),
    gt_status_entry(0),
  )
  let r = @verify.verify(bad, Some(input), @verify.VerifyConfig::default())
  assert_true(!r.ok)
  assert_true(gt_has(r, "VF-105", "i64.const"))
}

///|
/// 反向篡改：模块初值不变，改收据里的 start_fuel，同样必须拒绝。
fn gt_forge_start_fuel(module_bytes : Bytes, fake : Int64) -> Bytes raise {
  let m = @wasm.decode_module(module_bytes)
  let customs : Array[@wasm.Custom] = []
  for c in m.customs {
    if c.name == "liwenfuel.cert" {
      let cert = match @cert.parse_certificate(c.payload) {
        Some(x) => x
        None =>
          raise @wasm.LfError::Malformed("fixture certificate did not parse", 0)
      }
      let forged = @cert.Certificate::{
        schema_version: cert.schema_version,
        spec: cert.spec,
        spec_version: cert.spec_version,
        cost_model_id: cert.cost_model_id,
        support_profile: cert.support_profile,
        support_profile_sha256: cert.support_profile_sha256,
        abi_version: cert.abi_version,
        abi_sha256: cert.abi_sha256,
        rule_id: cert.rule_id,
        rule_sha256: cert.rule_sha256,
        dynamic_cost_sha256: cert.dynamic_cost_sha256,
        policy_sha256: cert.policy_sha256,
        ruleset_sha256: cert.ruleset_sha256,
        enforcement: cert.enforcement,
        policy: cert.policy,
        emit: cert.emit,
        start_fuel: fake,
        max_segment_cost: cert.max_segment_cost,
        max_overrun_fuel: cert.max_overrun_fuel,
        opcode_coverage: cert.opcode_coverage,
        charge_points: cert.charge_points,
        orig_sha256: cert.orig_sha256,
        erased_sha256: cert.erased_sha256,
        tool: cert.tool,
      }
      customs.push({ name: c.name, payload: forged.to_bytes(), })
    } else {
      customs.push(c)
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
    passthrough: m.passthrough,
    customs,
  })
}

///|
/// 收据改数、模块不变：同样必须拒绝。
test "R-04 changed certificate start_fuel is rejected against the module" {
  let (out, input) = gt_fixture()
  let bad = gt_forge_start_fuel(out.bytes, 1000L)
  let r = @verify.verify(bad, Some(input), @verify.VerifyConfig::default())
  assert_true(!r.ok)
  assert_true(gt_has(r, "VF-105", "start_fuel"))
}
