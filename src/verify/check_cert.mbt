///|
/// V4：证书绑定（LFS-1 §4.8、§4.9、FR-14）。
///
/// 验证器**不信任**证书：重算成本表、动态规则、策略、profile、ABI 与模块
/// 摘要，逐项与证书内值比对；任何不一致即 VF-401。
///
/// 第二轮基线 R-01：schema 严格——缺失、空串、类型不符、摘要长度不对
/// 一律拒绝。旧格式必须带自己的 `schema_version`，不再靠字段缺失被隐式接受。
///
/// 第二轮基线 R-05/R-06：`rule_sha256` 只覆盖成本表；动态公式、检查点规则、
/// 特性矩阵与 ABI 语义各有独立摘要，并由 `ruleset_sha256` 合成绑定。只改检查点
/// 规则而成本表不变时，这里仍会拒绝。
pub fn check_v4(
  instrumented : @wasm.Module,
  original : Bytes?,
  cm : @cost.CostModel,
  /// `G_FUEL` 的全局索引（由 V1 识别）
  fuel_global : Int32,
  erased_sha256 : String,
  charge_points : Int32,
  max_segment_cost : Int32,
  max_overrun_fuel : Int32,
  violations : Array[Violation],
) -> Unit {
  // 找到证书自定义节；拒绝重复的 `liwenfuel.cert` 节以防解析分歧。
  let mut cert_payload : Bytes? = None
  let mut cert_count = 0
  for c in instrumented.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      cert_count = cert_count + 1
      cert_payload = Some(c.payload)
    }
  }
  if cert_count > 1 {
    violations.push({
      code: "VF-401",
      func: -1,
      offset: -1,
      message: "duplicate liwenfuel.cert custom sections: " +
      cert_count.to_string(),
    })
    return
  }
  match cert_payload {
    None => () // 无证书：V4 不适用
    Some(payload) => {
      let cert = try @cert.parse_certificate_strict(payload) catch {
        e => {
          violations.push({
            code: "VF-401",
            func: -1,
            offset: -1,
            message: "certificate rejected: " + describe_cert_error(e),
          })
          return
        }
      } noraise {
        c => c
      }
      let want = @cost.ruleset(cm)
      // 1. schema 版本必须是本验证器认识的
      if cert.schema_version != @cert.CERT_SCHEMA_VERSION {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate schema_version unsupported: " +
          cert.schema_version,
        })
      }
      // 2. 规则身份：子摘要逐项比对，再比合成摘要
      bind(violations, "rule_sha256", cert.rule_sha256, want.rule_sha256)
      bind(
        violations,
        "dynamic_cost_sha256",
        cert.dynamic_cost_sha256,
        want.dynamic_cost_sha256,
      )
      bind(violations, "policy_sha256", cert.policy_sha256, want.policy_sha256)
      bind(
        violations,
        "support_profile_sha256",
        cert.support_profile_sha256,
        want.support_profile_sha256,
      )
      bind(violations, "abi_sha256", cert.abi_sha256, want.abi_sha256)
      bind(
        violations,
        "ruleset_sha256",
        cert.ruleset_sha256,
        want.ruleset_sha256,
      )
      // 3. 短 ID 与版本标签
      if cert.rule_id != want.rule_id {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate rule_id mismatch: " +
          cert.rule_id +
          " vs " +
          want.rule_id,
        })
      }
      // I-07：旧证书不得因新规则发布被静默解释为新规则。先判断验证器
      // 是否支持该模型；不支持就明确报"版本不支持"，而不是按当前口径
      // 继续比对数值（那样会把未知版本当成疑似匹配）。
      if !@cost.verifier_supports(cert.cost_model_id) {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate cost_model_id unsupported by this verifier: " +
          cert.cost_model_id +
          " (" +
          @cost.support_status(cert.cost_model_id) +
          ")",
        })
      } else if cert.cost_model_id != want.cost_model_id {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate cost_model_id mismatch: " + cert.cost_model_id,
        })
      }
      if cert.abi_version != want.abi_version {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate abi_version unsupported: " + cert.abi_version,
        })
      }
      if cert.support_profile != want.profile_version {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate support_profile mismatch: " +
          cert.support_profile,
        })
      }
      if cert.spec_version != "LFS-1" {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate spec_version unsupported: " + cert.spec_version,
        })
      }
      // 4. 模块摘要
      if cert.erased_sha256 != erased_sha256 {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate erased_sha256 mismatch",
        })
      }
      match original {
        Some(orig) => {
          let want_orig = @cert.sha256_hex(orig)
          if cert.orig_sha256 != want_orig {
            violations.push({
              code: "VF-401",
              func: -1,
              offset: -1,
              message: "certificate orig_sha256 mismatch",
            })
          }
        }
        None => ()
      }
      // 6. ABI 全局初值必须与收据绑定（VF-105）。
      //
      // 收据里的 `start_fuel` 不是一个孤立的声明：插桩器把它写进 `G_FUEL`
      // 的初始化表达式。若只校验规则摘要与函数体，把模块初值改成别的数
      // 仍然“验证通过”，实例化阶段（start function）的预算承诺就失效了。
      match global_init_const(instrumented, fuel_global) {
        Some((_, v)) =>
          if v != cert.start_fuel {
            violations.push({
              code: "VF-105",
              func: -1,
              offset: -1,
              message: "G_FUEL initializer " +
              v.to_string() +
              " does not match certificate start_fuel " +
              cert.start_fuel.to_string(),
            })
          }
        None => () // 形态问题已由 V1 报 VF-105
      }
      // 5. 计量声明必须与重算一致
      if cert.charge_points != charge_points.to_int64() {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate charge_points mismatch: " +
          cert.charge_points.to_string() +
          " vs " +
          charge_points.to_string(),
        })
      }
      if cert.max_segment_cost != max_segment_cost.to_int64() {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate max_segment_cost mismatch: " +
          cert.max_segment_cost.to_string() +
          " vs " +
          max_segment_cost.to_string(),
        })
      }
      // 超额上界：验证器独立重算（R-04）。证书声称的值必须与之相等——
      // 过小意味着“承诺比实际更紧”，过大则说明不是本模块的真实口径。
      // 重算返回 -1 表示 CFG 上存在无法证明的回路：此时任何数值都不可信。
      if max_overrun_fuel < 0 {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate max_overrun_fuel is not provable: " +
          "the CFG contains a cycle without a check point",
        })
      } else if cert.max_overrun_fuel != max_overrun_fuel.to_int64() {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate max_overrun_fuel mismatch: " +
          cert.max_overrun_fuel.to_string() +
          " vs " +
          max_overrun_fuel.to_string(),
        })
      }
      // 策略标签与 enforcement 必须一致
      let want_policy = match cert.enforcement {
        "strict" => "eager"
        "bounded_lazy" => "lazy"
        _ => ""
      }
      if want_policy != "" && cert.policy != want_policy {
        violations.push({
          code: "VF-401",
          func: -1,
          offset: -1,
          message: "certificate policy '" +
          cert.policy +
          "' contradicts enforcement '" +
          cert.enforcement +
          "'",
        })
      }
    }
  }
}

///|
/// 比对一项摘要，不一致即记 VF-401。
fn bind(
  violations : Array[Violation],
  field : String,
  got : String,
  want : String,
) -> Unit {
  if got != want {
    violations.push({
      code: "VF-401",
      func: -1,
      offset: -1,
      message: "certificate " + field + " mismatch: " + got + " vs " + want,
    })
  }
}

///|
/// 证书错误的可读描述（写入违规消息，便于定位是哪一层拒绝的）。
fn describe_cert_error(e : @cert.CertError) -> String {
  match e {
    @cert.CertError::CertTooLarge => "payload exceeds size limit"
    @cert.CertError::CertNotUtf8 => "payload is not valid UTF-8"
    @cert.CertError::CertNotCanonical(r) => "non-canonical encoding (" + r + ")"
    @cert.CertError::CertMissingField(k) => "missing required field: " + k
    @cert.CertError::CertBadField(k, v) => "invalid value for " + k + ": " + v
  }
}
