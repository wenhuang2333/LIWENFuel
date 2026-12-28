///|
/// 零信任独立验证器 V2 的违规记录（LFS-2，Doc 06 §2）。
///
/// 本包只依赖 `wasm`、`cost`、`cert`、`verify`，不导入任何生产端
/// （`cfg` / `plan` / `policy` / `opt` / `wcet` / `instrument` / `trace` /
/// `gcprofile`）。所有判断都从受检字节与独立重算得到。

///|
/// 一条 V2 违规。
pub(all) struct ViolationV2 {
  /// 违规码，如 `VF-501`
  code : String
  /// 函数索引（非函数内违规为 -1）
  func_index : Int32
  /// 函数体内指令下标或模块字节偏移；未知为 -1
  instr_offset : Int32
  /// 说明
  detail : String
}

///|
/// 独立验证报告。
pub(all) struct VerifyV2Report {
  /// 是否全部通过
  ok : Bool
  /// `structural` 或 `original-bound`
  level : String
  /// 违规清单
  violations : Array[ViolationV2]
  /// 检查过的函数数
  functions_checked : Int32
  /// 独立重算的计费点数量
  charge_points : Int64
  /// 独立重算的最大分段成本
  max_segment_cost : Int64
  /// 擦除后模块摘要（structural 模式下也给出）
  erased_sha256 : String
  /// 已解析的 `cert-v2`（缺失为 `None`）
  cert : @cert.CertificateV2?
  /// 是否执行了 GC restricted-2 独立扫描
  gc_checked : Bool
}

///|
/// ABI 布局缺失或错误。
pub const VF_101 : String = "VF-101"

///|
/// 辅助函数模板不一致。
pub const VF_102 : String = "VF-102"

///|
/// 全局类型或初始化值不一致。
pub const VF_103 : String = "VF-103"

///|
/// 尾部导出不一致。
pub const VF_104 : String = "VF-104"

///|
/// 导入或能力策略不一致。
pub const VF_105 : String = "VF-105"

///|
/// 静态配额或导入上限不一致。
pub const VF_106 : String = "VF-106"

///|
/// 可变导入全局未拒绝。
pub const VF_107 : String = "VF-107"

///|
/// 尾部类型条目不一致。
pub const VF_108 : String = "VF-108"

///|
/// 缺少计费点。
pub const VF_201 : String = "VF-201"

///|
/// 计费金额不足。
pub const VF_202 : String = "VF-202"

///|
/// 游离计费点。
pub const VF_203 : String = "VF-203"

///|
/// 检查点缺少检查。
pub const VF_204 : String = "VF-204"

///|
/// 动态成本辅助调用不一致。
pub const VF_205 : String = "VF-205"

///|
/// 擦除后字节与原模块不一致。
pub const VF_301 : String = "VF-301"

///|
/// 函数数量与擦除边界不一致。
pub const VF_302 : String = "VF-302"

///|
/// 非代码节与逆序擦除预期不一致。
pub const VF_303 : String = "VF-303"

///|
/// 证书缺失、无法解析或字段绑定失败。
pub const VF_401 : String = "VF-401"

///|
/// `OptWitness` 与证书缺少或摘要不一致。
pub const VF_402 : String = "VF-402"

///|
/// 证书指标与独立重算不一致。
pub const VF_403 : String = "VF-403"

///|
/// `memory.grow` 未经配额守卫。
pub const VF_501 : String = "VF-501"

///|
/// 内存配额守卫模板或超限动作不一致。
pub const VF_502 : String = "VF-502"

///|
/// `table.grow` 未经配额守卫。
pub const VF_503 : String = "VF-503"

///|
/// 栈深守卫缺失或模板不一致。
pub const VF_504 : String = "VF-504"

///|
/// `return` / 尾调用前缺少深度回退。
pub const VF_505 : String = "VF-505"

///|
/// 表配额守卫模板或超限动作不一致。
pub const VF_506 : String = "VF-506"

///|
/// 合并区域不是无环结构区域，或覆盖了分支指令。
pub const VF_601 : String = "VF-601"

///|
/// 合并区域含调用、动态成本或循环。
pub const VF_602 : String = "VF-602"

///|
/// 合并区域预扣低于独立重算的最长路径。
pub const VF_603 : String = "VF-603"

///|
/// 合并区域松弛或最大段成本越界，或区域未对齐。
pub const VF_604 : String = "VF-604"

///|
/// 叶函数栈消除不合法。
pub const VF_605 : String = "VF-605"

///|
/// NaN 格消除不合法。
pub const VF_606 : String = "VF-606"

///|
/// 浮点产生指令后缺少规范化调用。
pub const VF_701 : String = "VF-701"

///|
/// 规范化结果不是规范 Quiet NaN。
pub const VF_702 : String = "VF-702"

///|
/// 策略禁止浮点。
pub const VF_703 : String = "VF-703"

///|
/// 非产生指令后出现多余规范化调用。
pub const VF_704 : String = "VF-704"

///|
/// GC 模块存在未计量动态 Core 指令，或未登记的 `0xFBxx` 指令。
pub const VF_801 : String = "VF-801"

///|
/// GC 独立重切分的 Core 分段或预扣不匹配。
pub const VF_802 : String = "VF-802"

///|
/// GC 站点预扣缺失，或成本/阈值被篡改。
pub const VF_803 : String = "VF-803"

///|
/// GC 擦除字节不等于原模块，或布局/导入/导出被篡改。
pub const VF_804 : String = "VF-804"

///|
/// 追踪摘要片段或全局更新不一致。
pub const VF_901 : String = "VF-901"

///|
/// 客体函数体中残留追踪片段，逆序擦除失败。
pub const VF_902 : String = "VF-902"

///|
/// GC restricted-2 Core-run 计费覆盖不一致。
pub const VF_903 : String = "VF-903"

///|
/// GC restricted-2 计费片段金额或位置不一致。
pub const VF_904 : String = "VF-904"

///|
/// GC restricted-2 布局、导入或导出不一致。
pub const VF_905 : String = "VF-905"

///|
/// 向报告追加一条违规。
pub fn push_violation(
  out : Array[ViolationV2],
  code : String,
  func_index : Int32,
  instr_offset : Int32,
  detail : String,
) -> Unit {
  out.push({ code, func_index, instr_offset, detail, })
}

///|
/// 违规码的人类可读名称。
pub fn violation_v2_name(code : String) -> String {
  match code {
    "VF-101" => "ABI v2 布局缺失或错误"
    "VF-102" => "辅助函数模板不一致"
    "VF-103" => "全局类型或初始化值不一致"
    "VF-104" => "尾部导出不一致"
    "VF-105" => "导入或能力策略不一致"
    "VF-106" => "静态配额不一致"
    "VF-107" => "可变导入全局未拒绝"
    "VF-108" => "尾部类型条目不一致"
    "VF-201" => "缺少计费点"
    "VF-202" => "计费金额不足"
    "VF-203" => "游离计费点"
    "VF-204" => "检查点缺少检查"
    "VF-205" => "动态成本辅助调用不一致"
    "VF-301" => "擦除后字节与原模块不一致"
    "VF-302" => "函数数量与擦除边界不一致"
    "VF-303" => "非代码节与逆序擦除预期不一致"
    "VF-401" => "证书缺失或绑定失败"
    "VF-402" => "OptWitness 缺失或摘要不一致"
    "VF-403" => "证书指标与独立重算不一致"
    "VF-501" => "memory.grow 未经配额守卫"
    "VF-502" => "内存配额守卫不一致"
    "VF-503" => "table.grow 未经配额守卫"
    "VF-504" => "栈深守卫缺失或模板不一致"
    "VF-505" => "返回路径缺少深度回退"
    "VF-506" => "表配额守卫不一致"
    "VF-601" => "合并区域含分支"
    "VF-602" => "合并区域含调用/动态/循环"
    "VF-603" => "合并区域预扣不足"
    "VF-604" => "合并区域松弛或段成本越界"
    "VF-605" => "叶函数栈消除不合法"
    "VF-606" => "NaN 格消除不合法"
    "VF-701" => "缺少 NaN 规范化"
    "VF-702" => "NaN 规范化常量错误"
    "VF-703" => "策略禁止浮点"
    "VF-704" => "多余 NaN 规范化"
    "VF-801" => "GC 模块存在未计量动态 Core 指令"
    "VF-802" => "GC Core 分段预扣不匹配"
    "VF-803" => "GC 站点预扣缺失或成本/阈值被篡改"
    "VF-804" => "GC 擦除字节或布局被篡改"
    "VF-901" => "追踪片段不一致"
    "VF-902" => "客体函数体残留追踪片段"
    "VF-903" => "GC Core-run 计费覆盖不一致"
    "VF-904" => "GC 计费片段不一致"
    "VF-905" => "GC 布局不一致"
    _ => "未知 V2 违规码"
  }
}
