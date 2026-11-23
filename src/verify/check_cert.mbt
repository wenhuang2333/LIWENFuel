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
  charge_points : Int,
  max_segment_cost : Int,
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
          // 收据必须是规范编码：重新序列化后与原始载荷逐字节相同。
          // 这能捕捉任何键名、键序、取值或格式层面的篡改（I-01）。
          if cert.to_bytes() != payload {
            violations.push({
              code: "VF-401",
              func: -1,
              offset: -1,
              message: "certificate is not canonical (tampered or non-canonical encoding)",
            })
          }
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
          // 收据的计量声明必须与重算结果一致：计量点数与最大分段成本。
          // 否则收据可以在“看起来合规”的外壳里谎报覆盖情况。
          if cert.charge_points > 0 && cert.charge_points != Int64::from_int(charge_points) {
            violations.push({
              code: "VF-401",
              func: -1,
              offset: -1,
              message: "certificate charge_points mismatch: " +
                cert.charge_points.to_string() + " vs " + charge_points.to_string(),
            })
          }
          if cert.max_segment_cost > 0 &&
            cert.max_segment_cost != Int64::from_int(max_segment_cost) {
            violations.push({
              code: "VF-401",
              func: -1,
              offset: -1,
              message: "certificate max_segment_cost mismatch: " +
                cert.max_segment_cost.to_string() + " vs " + max_segment_cost.to_string(),
            })
          }
          // ABI 版本必须与本验证器支持的版本一致（防止旧 ABI 收据被当作新 ABI）。
          if cert.abi_version != "" && cert.abi_version != "LFS-1.abi.1" {
            violations.push({
              code: "VF-401",
              func: -1,
              offset: -1,
              message: "certificate abi_version unsupported: " + cert.abi_version,
            })
          }
          // 收据声明的规格/成本模型/特性 profile 必须与验证器自身一致，
          // 否则收据是在用别的口径描述本模块（路线图 §3.3）。
          if cert.spec_version != "" && cert.spec_version != "LFS-1" {
            violations.push({
              code: "VF-401",
              func: -1,
              offset: -1,
              message: "certificate spec_version unsupported: " + cert.spec_version,
            })
          }
          if cert.cost_model_id != "" && cert.cost_model_id != "cost-v1" {
            violations.push({
              code: "VF-401",
              func: -1,
              offset: -1,
              message: "certificate cost_model_id mismatch: " + cert.cost_model_id,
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
