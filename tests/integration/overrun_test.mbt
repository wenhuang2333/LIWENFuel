///|
/// R-04：验证器独立重算 bounded-lazy 的超额上界。
///
/// 这里的测试是**攻击性**的：伪造证书里的 `max_overrun_fuel`，看验证器是否
/// 用自己的重算结果把它挡下来。基线文档要求“Verifier 对伪造的过小
/// `max_overrun_fuel` 必须拒绝”，以及“实际超额不得超过证书上界”。
///
/// 重算路径与插桩路径刻意不同：插桩用树形递归的规划器，验证器用平铺线扫的
/// `ScanResult`，因此这里测的是两条独立实现的交叉验证。

///|
/// 把插桩模块的证书里 `max_overrun_fuel` 改成给定值，其余不动。
///
/// 证书是规范编码，改一个数字会破坏 canonical 性，因此同时重新序列化——
/// 这模拟“攻击者知道格式、也能生成规范编码，但谎报上界”。
fn forge_overrun(instrumented : Bytes, fake : Int64) -> Bytes raise {
  let m = @wasm.decode_module(instrumented)
  let customs : Array[@wasm.Custom] = []
  for c in m.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      match @cert.parse_certificate(c.payload) {
        Some(cert) => {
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
            start_fuel: cert.start_fuel,
            max_segment_cost: cert.max_segment_cost,
            max_overrun_fuel: fake,
            opcode_coverage: cert.opcode_coverage,
            charge_points: cert.charge_points,
            orig_sha256: cert.orig_sha256,
            erased_sha256: cert.erased_sha256,
            tool: cert.tool,
          }
          customs.push({ name: c.name, payload: forged.to_bytes(), })
        }
        None => customs.push(c)
      }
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
/// 在一块模块上返回值里找 VF-401 且提到给定字段的违规。
fn has_401_about(r : @verify.VerifyReport, needle : String) -> Bool {
  for v in r.violations {
    if v.code == "VF-401" && v.message.contains(needle) {
      return true
    }
  }
  false
}

///|
test "R-04 forged smaller overrun is rejected" {
  // buffered_lazy + 多段直线：真实的块上界 > 0，伪造 0 必须被拒。
  let input = build_module(
    b"\x41\x01\x41\x02\x41\x03\x41\x04\x41\x05\x41\x06\x41\x07\x41\x08\x6a\x6a\x6a\x6a\x6a\x6a\x6a\x0b",
    false, false, "run",
  )
  let cfg = @instrument.Config::{
    policy: @instrument.Policy::BoundedLazy,
    emit: @instrument.Emit::Inline,
    start_fuel: 100000000L,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: true,
  }
  let out = @instrument.instrument(input, cfg)
  let honest = @verify.verify(
    out.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(honest.ok)
  // 伪造 0：比真实值小。
  let forged = forge_overrun(out.bytes, 0L)
  let r = @verify.verify(forged, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  assert_true(has_401_about(r, "max_overrun_fuel"))
}

///|
test "R-04 forged larger overrun is also rejected" {
  // 过大同样拒绝：证书声称的值必须是本模块的真实口径，而不是一个松散的占位。
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let cfg = @instrument.Config::{
    policy: @instrument.Policy::BoundedLazy,
    emit: @instrument.Emit::Inline,
    start_fuel: 100000000L,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: true,
  }
  let out = @instrument.instrument(input, cfg)
  let forged = forge_overrun(out.bytes, 999999L)
  let r = @verify.verify(forged, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  assert_true(has_401_about(r, "max_overrun_fuel"))
}

///|
test "R-04 strict module with nonzero overrun claim is rejected" {
  // strict 的语义超额恒为 0；声称非 0 的收据与策略自相矛盾。
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let forged = forge_overrun(out.bytes, 7L)
  let r = @verify.verify(forged, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  assert_true(has_401_about(r, "max_overrun_fuel"))
}

///|
test "R-04 verifier honours the certificate's declared policy" {
  // 同一份 lazy 模块，即使调用方用默认（strict）配置验证，也必须按证书声明的
  // bounded_lazy 检查其检查点与超额上界，而不是按默认值重算后报“不符”。
  let input = build_module(
    b"\x41\x01\x41\x02\x41\x03\x41\x04\x6a\x6a\x6a\x0b", false, false, "run",
  )
  let cfg = @instrument.Config::{
    policy: @instrument.Policy::BoundedLazy,
    emit: @instrument.Emit::Inline,
    start_fuel: 100000000L,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: true,
  }
  let out = @instrument.instrument(input, cfg)
  let r = @verify.verify(
    out.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  for v in r.violations {
    println(v.code + " " + v.message)
  }
  assert_true(r.ok)
}
