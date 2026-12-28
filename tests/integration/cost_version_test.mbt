///|
/// I-07：未知成本模型的收据必须被明确拒绝（决策 §四）。
///
/// 这条测试守的是"旧证书不被静默重新解释"的具体实现：把收据里的
/// `cost_model_id` 改成验证器不认识的版本，验证器必须报
/// "unsupported by this verifier"，而不是按当前口径比对数值后通过。

///|
/// 把插桩模块的证书里 `cost_model_id` 替换成给定值，并重新规范编码。
fn forge_cost_model(instrumented : Bytes, fake_id : String) -> Bytes raise {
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
            cost_model_id: fake_id,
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
            max_overrun_fuel: cert.max_overrun_fuel,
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
test "I-07 unknown cost model is rejected explicitly, not reinterpreted" {
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let honest = @verify.verify(
    out.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(honest.ok)
  // 篡改成验证器不认识的版本
  let forged = forge_cost_model(out.bytes, "cost-v99")
  let r = @verify.verify(forged, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
  let mut mentions_unsupported = false
  for v in r.violations {
    if v.code == "VF-401" && v.message.contains("unsupported") {
      mentions_unsupported = true
    }
  }
  assert_true(mentions_unsupported)
}

///|
test "I-07 cost-v2 receipt is refused while it is still evaluating" {
  // cost-v2 尚未签发收据；带 cost-v2 的收据当前必须被拒，而不是"差不多能过"。
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let forged = forge_cost_model(out.bytes, "cost-v2")
  let r = @verify.verify(forged, Some(input), @verify.VerifyConfig::default())
  assert_false(r.ok)
}

///|
test "LIM-3 cost-v1 receipts still verify after cost-v2 is registered" {
  // 冻结的意义：新版本登记不应影响旧收据的验证。
  let input = build_module(b"\x41\x01\x41\x02\x6a\x0b", false, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  let r = @verify.verify(
    out.bytes,
    Some(input),
    @verify.VerifyConfig::default(),
  )
  assert_true(r.ok)
  // 确认当前模型仍是 cost-v1
  let cm = @cost.default_cost_model()
  assert_eq(cm.name, "cost-v1")
  assert_true(@cost.verifier_supports(cm.name))
}
