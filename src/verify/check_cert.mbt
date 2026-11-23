///|
/// V4：证书绑定（LFS-1 §4.8、§4.9、FR-14）。
///
/// 验证器**不信任**证书：重算 `rule_id` 与原模块摘要、擦除摘要，
/// 与证书内值比对；不一致即 VF-401。
///
/// 证书缺失时视为不适用（返回 `None`），由调用方决定是否算失败。
pub fn check_v4(
  instrumented : @wasm.Module,
  original : Bytes?,
  rule_id : String,
  rule_sha256 : String,
  erased_sha256 : String,
  violations : Array[Violation],
) -> Unit {
  // 找到证书自定义节
  let mut cert_payload : Bytes? = None
  for c in instrumented.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      cert_payload = Some(c.payload)
    }
  }
  match cert_payload {
    None => () // 无证书：V4 不适用
    Some(payload) => {
      match @cert.parse_certificate(payload) {
        None => {
          violations.push({
            code: "VF-401",
            func: -1,
            offset: -1,
            message: "certificate is malformed",
          })
        }
        Some(cert) => {
          // 绑定完整规则摘要；旧证书只有短 rule_id 时退化为短 ID 比对。
          if cert.rule_sha256 != "" && cert.rule_sha256 != rule_sha256 {
            violations.push({
              code: "VF-401",
              func: -1,
              offset: -1,
              message: "certificate rule_sha256 mismatch",
            })
          }
          if cert.rule_id != rule_id {
            violations.push({
              code: "VF-401",
              func: -1,
              offset: -1,
              message: "certificate rule_id mismatch: " + cert.rule_id + " vs " + rule_id,
            })
          }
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
              let want = @cert.sha256_hex(orig)
              if cert.orig_sha256 != want {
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
        }
      }
    }
  }
}
