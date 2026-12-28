///|
/// 计量规则身份（第二轮基线 R-05、R-06）。
///
/// 一个 `rule_sha256` 只覆盖 opcode 成本表，不足以代表整套计量规则：成本行为
/// 还取决于动态公式常量、ABI 语义、强制策略的检查点定义与支持特性矩阵。
/// 这里把它们拆成各自可版本化的子摘要，再合成一个 `ruleset_sha256`。
///
/// 任何子规则变化都会改变 `ruleset_sha256`，因此证书无法在“成本表没变”
/// 的名义下悄悄换掉检查点规则或 ABI 语义。
///
/// 全部定义在 `cost` 包内：它是 `verify` 允许依赖的两个包之一（红线 4），
/// 因此验证器可以在不依赖插桩器的前提下独立重算这些摘要。

///|
/// 一条支持特性记录的测试状态。
pub(all) enum FeatureStatus {
  /// 有端到端测试覆盖（解码、插桩、验证、执行）
  Verified
  /// 能解码并插桩，但执行侧未覆盖
  Partial
  /// 明确不支持，遇到即 fail-closed
  Unsupported
}

///|
/// 状态的可读名称（写入 profile 摘要，因此必须稳定）。
pub fn FeatureStatus::name(self : FeatureStatus) -> String {
  match self {
    FeatureStatus::Verified => "verified"
    FeatureStatus::Partial => "partial"
    FeatureStatus::Unsupported => "unsupported"
  }
}

///|
/// 一条特性记录。
pub(all) struct FeatureRecord {
  /// 特性 ID（稳定标识，如 `memory.grow`、`reference-types`）
  id : String
  /// 相关提案或版本
  proposal : String
  /// 测试状态
  status : FeatureStatus
}

///|
/// 支持特性矩阵的版本（profile 内容变化时必须递增）。
pub const SUPPORT_PROFILE_VERSION : String = "core-mvp.1"

///|
/// 当前支持特性矩阵。
///
/// 这是**规范资产**，不是实现细节：证书绑定它的摘要，报告引用它的版本。
/// 增删条目或改状态都要同时提升 [`SUPPORT_PROFILE_VERSION`]。
pub fn support_profile() -> Array[FeatureRecord] {
  [
    {
      id: "core-module",
      proposal: "wasm-core-1.0",
      status: FeatureStatus::Verified,
    },
    {
      id: "sign-extension",
      proposal: "sign-extension-ops",
      status: FeatureStatus::Verified,
    },
    {
      id: "nontrapping-float",
      proposal: "nontrapping-float-to-int",
      status: FeatureStatus::Verified,
    },
    {
      id: "mutable-globals",
      proposal: "mutable-globals",
      status: FeatureStatus::Verified,
    },
    {
      id: "multi-value",
      proposal: "multi-value",
      status: FeatureStatus::Verified,
    },
    {
      id: "bulk-memory",
      proposal: "bulk-memory-operations",
      status: FeatureStatus::Verified,
    },
    {
      id: "reference-types",
      proposal: "reference-types",
      status: FeatureStatus::Partial,
    },
    { id: "tail-call", proposal: "tail-call", status: FeatureStatus::Partial, },
    {
      id: "memory.grow",
      proposal: "wasm-core-1.0",
      status: FeatureStatus::Verified,
    },
    {
      id: "table.grow",
      proposal: "reference-types",
      status: FeatureStatus::Partial,
    },
    {
      id: "table.fill",
      proposal: "reference-types",
      status: FeatureStatus::Partial,
    },
    { id: "simd", proposal: "simd", status: FeatureStatus::Unsupported, },
    { id: "atomics", proposal: "threads", status: FeatureStatus::Unsupported, },
    {
      id: "exception-handling",
      proposal: "exception-handling",
      status: FeatureStatus::Unsupported,
    },
    { id: "gc", proposal: "gc", status: FeatureStatus::Unsupported, },
    {
      id: "memory64",
      proposal: "memory64",
      status: FeatureStatus::Unsupported,
    },
    {
      id: "multi-memory",
      proposal: "multi-memory",
      status: FeatureStatus::Unsupported,
    },
    {
      id: "extended-const",
      proposal: "extended-const",
      status: FeatureStatus::Unsupported,
    },
  ]
}

///|
/// 特性矩阵的规范化文本：每条一行 `id|proposal|status`，按 id 升序。
///
/// 排序使摘要与声明顺序无关，避免“重排一下就换身份”的脆弱性。
fn profile_canonical() -> String {
  let records = support_profile()
  let ids : Array[String] = []
  for r in records {
    ids.push(r.id)
  }
  ids.sort()
  let b = StringBuilder()
  b.write_string("profile:" + SUPPORT_PROFILE_VERSION + "\n")
  for id in ids {
    for r in records {
      if r.id == id {
        b.write_string(r.id + "|" + r.proposal + "|" + r.status.name() + "\n")
      }
    }
  }
  b.to_string()
}

///|
/// 支持特性矩阵的摘要。
pub fn support_profile_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(profile_canonical()))
}

///|
/// 动态成本规则的规范化文本。
///
/// 覆盖公式常量、操作数口径（无符号 u32 扩展）、舍入方式与失败计费，
/// 因为这些都会改变同一 opcode 的实际扣费。
fn dynamic_cost_canonical() -> String {
  let b = StringBuilder()
  b.write_string("dynamic-cost:cost-v1\n")
  b.write_string("memory.grow|200|8192|delta|u32|multiply_i64\n")
  b.write_string("memory.fill|10|1/8|n|u32|ceil_shr3\n")
  b.write_string("memory.copy|10|1/8|n|u32|ceil_shr3\n")
  b.write_string("memory.init|10|1|n|u32|linear\n")
  b.write_string("table.init|10|1|n|u32|linear\n")
  b.write_string("table.copy|10|1|n|u32|linear\n")
  b.write_string("table.grow|100|0|n|ignored|fixed\n")
  b.write_string("table.fill|100|0|n|ignored|fixed\n")
  b.write_string("charging|by_requested_work|independent_of_success\n")
  b.to_string()
}

///|
/// 动态成本规则的摘要。
pub fn dynamic_cost_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(dynamic_cost_canonical()))
}

///|
/// 强制策略语义的规范化文本。
///
/// 检查点集合与超额定义是“预算边界”承诺的核心，因此必须有独立摘要：
/// 只改检查点规则而成本表不变时，`rule_sha256` 不会变，但安全语义已经变了。
fn policy_canonical() -> String {
  let b = StringBuilder()
  b.write_string("enforcement:LFS-1\n")
  b.write_string("strict|check=every_segment|pre_charge=yes|max_overrun=0\n")
  b.write_string("bounded_lazy|check=check_points|pre_charge=yes|")
  b.write_string("check_points=loop_head+entry+call_bearing|")
  b.write_string(
    "max_overrun=max_cumulative_between_check_points|refuse_if_unprovable\n",
  )
  b.to_string()
}

///|
/// 强制策略语义的摘要。
pub fn policy_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(policy_canonical()))
}

///|
/// ABI 语义的规范化文本。
///
/// 导出名、签名、全局类型、clamp 区间、状态码与“耗尽判定”口径。
/// 验证器据此重算，不依赖插桩器的实现常量。
fn abi_canonical() -> String {
  let b = StringBuilder()
  b.write_string("abi:LFS-1.abi.1\n")
  b.write_string(
    "export|__lf_fuel_set|(i64)->()|clamp=0..4611686018427387903|status:=0\n",
  )
  b.write_string("export|__lf_fuel_get|()->i64\n")
  b.write_string("export|__lf_status|()->i32\n")
  b.write_string("global|G_FUEL|mut i64|init=start_fuel\n")
  b.write_string("global|G_STATUS|mut i32|init=0\n")
  b.write_string("status|0=guest_trap|1=fuel_exhausted\n")
  b.write_string("exhausted_when|F<0|signed_i64\n")
  b.to_string()
}

///|
/// ABI 语义的摘要。
pub fn abi_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(abi_canonical()))
}

///|
/// 整套规则的身份。
pub(all) struct RuleSet {
  /// 成本模型 ID
  cost_model_id : String
  /// 支持特性矩阵版本
  profile_version : String
  /// ABI 版本
  abi_version : String
  /// 成本表短指纹（展示用）
  rule_id : String
  /// 成本表摘要
  rule_sha256 : String
  /// 动态成本规则摘要
  dynamic_cost_sha256 : String
  /// 强制策略摘要
  policy_sha256 : String
  /// 支持特性矩阵摘要
  support_profile_sha256 : String
  /// ABI 语义摘要
  abi_sha256 : String
  /// 合成摘要
  ruleset_sha256 : String
}

///|
/// 计算整套规则身份。
pub fn ruleset(cm : CostModel) -> RuleSet {
  let rule = rule_sha256(cm)
  let dyn_ = dynamic_cost_sha256()
  let pol = policy_sha256()
  let prof = support_profile_sha256()
  let abi = abi_sha256()
  // 固定顺序拼接子摘要，再整体 hash。顺序是协议的一部分，不得重排。
  let b = StringBuilder()
  b.write_string("ruleset:v1\n")
  b.write_string("rule:" + rule + "\n")
  b.write_string("dynamic:" + dyn_ + "\n")
  b.write_string("policy:" + pol + "\n")
  b.write_string("profile:" + prof + "\n")
  b.write_string("abi:" + abi + "\n")
  let composite = @cert.sha256_hex(@utf8.encode(b.to_string()))
  {
    cost_model_id: cm.name,
    profile_version: SUPPORT_PROFILE_VERSION,
    abi_version: "LFS-1.abi.1",
    rule_id: rule_id(cm),
    rule_sha256: rule,
    dynamic_cost_sha256: dyn_,
    policy_sha256: pol,
    support_profile_sha256: prof,
    abi_sha256: abi,
    ruleset_sha256: composite,
  }
}
