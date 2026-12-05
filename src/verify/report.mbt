///|
/// 验证违规。字段与 LFS-1 §4.8 的违规码一一对应。
pub(all) struct Violation {
  /// 违规码，如 `VF-201`
  code : String
  /// 函数索引（非函数内违规为 -1）
  func : Int
  /// V2 为擦除后指令下标；V3 为原指令字节偏移；未知为 -1
  offset : Int
  /// 说明
  message : String
}

///|
/// 验证报告。
pub(all) struct VerifyReport {
  /// 是否全部通过
  ok : Bool
  /// 验证等级：`structural`（无原模块，仅 V1/V2/V4）或 `original-bound`（含 V3）
  verification_level : String
  /// 违规清单
  violations : Array[Violation]
  /// 检查过的函数数
  functions_checked : Int
  /// 计量点总数
  charge_points : Int
  /// 最大分段成本
  max_segment_cost : Int
  /// 是否提供了原模块
  has_original : Bool
  /// 擦除后的模块摘要（供外部比对，LFS-1 §4.8）
  erased_sha256 : String
}

///|
/// 违规码与含义（LFS-1 §4.8）。
pub fn violation_name(code : String) -> String {
  match code {
    "VF-101" => "ABI 缺失或错误"
    "VF-102" => "辅助函数体不一致"
    "VF-105" => "ABI 全局初值与收据不一致"
    "VF-201" => "缺少计量点"
    "VF-202" => "少扣费"
    "VF-203" => "游离片段"
    "VF-204" => "缺少环头或入口检查"
    "VF-205" => "动态辅助调用缺失、重复或错误"
    "VF-301" => "擦除后不等"
    "VF-302" => "越界访问"
    "VF-303" => "非追加式改动"
    "VF-401" => "证书绑定不一致"
    _ => "未知违规"
  }
}
