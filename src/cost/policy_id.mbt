///|
/// LFS-2 策略身份与规范哈希（Doc 02 §3、Doc 03 §1）。
///
/// `cost-v1` 及其 `policy_sha256()` / `COST_V1_RULE_SHA256` 在 `ruleset.mbt`
/// 与 `versions.mbt` 中永久冻结；本文件只新增 v2 身份，不修改任何 v1 定义。
///
/// 这些值类型与规范编码放在 `src/cost` 而不是 `src/policy`，因为
/// `src/verify_v2` 只允许依赖 `wasm` / `cost` / `cert` / `verify`（红线 4）。
/// 插桩侧（`src/policy`）与验证侧（`src/verify_v2`）都从这一个包读取同一份
/// 规范表示，才能独立重算出逐比特相同的摘要。

///|
/// LFS-2 ABI 版本。
pub const LFS_ABI_V2_VERSION : String = "lfs-abi-v2"

///|
/// LFS-2 支持特性 profile 版本。
pub const SUPPORT_PROFILE_LFS2 : String = "core-lfs2.1"

///|
/// `policy-v1` schema 版本。
pub const POLICY_V1_SCHEMA_VERSION : String = "policy-v1"

///|
/// 栈深限额模式。
pub(all) enum StackLimitMode {
  /// 每次非尾调用 +1
  UnitDepth
  /// 按静态帧权重扣减
  WeightedFrame
}

///|
/// 模式的稳定名称。
pub fn StackLimitMode::name(self : StackLimitMode) -> String {
  match self {
    StackLimitMode::UnitDepth => "unit_depth"
    StackLimitMode::WeightedFrame => "weighted_frame"
  }
}

///|
/// 配额超限动作。
pub(all) enum QuotaExceedAction {
  /// 写 `G_STATUS` 后 trap
  TrapStatus
  /// 模拟 Wasm 原生扩容失败返回 -1
  ReturnNegOne
}

///|
/// 动作的稳定名称。
pub fn QuotaExceedAction::name(self : QuotaExceedAction) -> String {
  match self {
    QuotaExceedAction::TrapStatus => "trap_status"
    QuotaExceedAction::ReturnNegOne => "return_neg_one"
  }
}

///|
/// Fuel 维度的策略身份。
pub(all) struct FuelPolicyIdentity {
  /// 强制级别（`strict` / `bounded_lazy`）
  enforcement : String
  /// 初始燃料
  start_fuel : Int64
  /// 最大分段成本
  max_segment_cost : Int64
}

///|
/// 线性内存配额。
pub(all) struct MemoryQuotaPolicy {
  /// 最大页数（1 页 = 65536 字节）
  max_pages : Int32
  /// 超限动作
  on_exceed : QuotaExceedAction
  /// 初始页数超限时静态拒绝
  enforce_static_initial : Bool
}

///|
/// 表配额。
pub(all) struct TableQuotaPolicy {
  /// 最大元素数
  max_elems : Int32
  /// 超限动作
  on_exceed : QuotaExceedAction
}

///|
/// 栈深策略。
pub(all) struct StackDepthPolicy {
  /// 限额模式
  mode : StackLimitMode
  /// 最大限额
  max_limit : Int32
  /// 是否允许叶函数栈消除
  elide_leaf : Bool
}

///|
/// 确定性策略。
pub(all) struct DeterminismPolicy {
  /// 规范化可能产生非规范 NaN 的 f32/f64 操作
  canonicalize_nan : Bool
  /// 拒绝非确定性导入
  reject_nondet_imports : Bool
  /// 拒绝可变导入全局
  reject_mutable_imported_globals : Bool
  /// 极端场景直接拒绝全部浮点
  forbid_floats : Bool
}

///|
/// 导入能力策略。
pub(all) struct CapabilityPolicy {
  /// 允许的导入模块
  allow_modules : Array[String]
  /// 拒绝的导入模块
  deny_modules : Array[String]
  /// 拒绝的字段模式
  deny_patterns : Array[String]
  /// 导入函数数量上限
  max_imported_functions : Int32
  /// 禁止 start 函数
  forbid_start_function : Bool
  /// 禁止可变导入全局
  forbid_mutable_imported_globals : Bool
}

///|
/// 优化策略身份。
pub(all) struct OptPolicyIdentity {
  /// 是否启用无环区域计费合并
  coalesce : Bool
  /// 最大合并松弛
  max_coalesce_slack : Int64
  /// 是否启用循环体检查点精简
  loop_consolidate : Bool
  /// 是否启用叶函数栈消除
  leaf_stack_elision : Bool
  /// 是否启用 NaN 格消除
  nan_lattice_elision : Bool
}

///|
/// 追踪策略身份。
pub(all) struct TracePolicyIdentity {
  /// 是否启用追踪
  enabled : Bool
  /// `digest` | `bitmap`
  mode : String
  /// 是否记录边计数
  include_edges : Bool
}

///|
/// LFS-2 策略身份（`policy-v1`）。`None` 表示该维度未启用。
pub(all) struct PolicyIdentity {
  /// `"policy-v1"`
  schema_version : String
  /// Fuel
  fuel : FuelPolicyIdentity?
  /// 内存配额
  memory_quota : MemoryQuotaPolicy?
  /// 表配额
  table_quota : TableQuotaPolicy?
  /// 栈深
  stack_depth : StackDepthPolicy?
  /// 确定性
  determinism : DeterminismPolicy?
  /// 导入能力
  capability : CapabilityPolicy?
  /// 优化
  opt : OptPolicyIdentity?
  /// 追踪
  trace : TracePolicyIdentity?
}

///|
/// JSON 字符串字面量。
fn q(s : String) -> String {
  "\"" + @cert.json_escape(s) + "\""
}

///|
/// JSON 布尔字面量。
fn bjson(v : Bool) -> String {
  if v {
    "true"
  } else {
    "false"
  }
}

///|
/// 排序后的字符串数组副本，保证规范编码与声明顺序无关。
fn sorted_strings(items : Array[String]) -> Array[String] {
  let out = items.copy()
  out.sort()
  out
}

///|
/// JSON 字符串数组。
fn qarr(items : Array[String]) -> String {
  let b = StringBuilder()
  b.write_char('[')
  let mut i = 0
  for s in sorted_strings(items) {
    if i > 0 {
      b.write_char(',')
    }
    b.write_string(q(s))
    i = i + 1
  }
  b.write_char(']')
  b.to_string()
}

///|
/// 规范编码 Fuel 维度。
fn canonical_fuel(f : FuelPolicyIdentity) -> String {
  "{\"enforcement\":" +
  q(f.enforcement) +
  ",\"max_segment_cost\":" +
  f.max_segment_cost.to_string() +
  ",\"start_fuel\":" +
  f.start_fuel.to_string() +
  "}"
}

///|
/// 规范编码内存配额维度。
fn canonical_memory_quota(m : MemoryQuotaPolicy) -> String {
  "{\"enforce_static_initial\":" +
  bjson(m.enforce_static_initial) +
  ",\"max_pages\":" +
  m.max_pages.to_string() +
  ",\"on_exceed\":" +
  q(m.on_exceed.name()) +
  "}"
}

///|
/// 规范编码表配额维度。
fn canonical_table_quota(t : TableQuotaPolicy) -> String {
  "{\"max_elems\":" +
  t.max_elems.to_string() +
  ",\"on_exceed\":" +
  q(t.on_exceed.name()) +
  "}"
}

///|
/// 规范编码栈深维度。
fn canonical_stack_depth(s : StackDepthPolicy) -> String {
  "{\"elide_leaf\":" +
  bjson(s.elide_leaf) +
  ",\"max_limit\":" +
  s.max_limit.to_string() +
  ",\"mode\":" +
  q(s.mode.name()) +
  "}"
}

///|
/// 规范编码确定性维度。
fn canonical_determinism(d : DeterminismPolicy) -> String {
  "{\"canonicalize_nan\":" +
  bjson(d.canonicalize_nan) +
  ",\"forbid_floats\":" +
  bjson(d.forbid_floats) +
  ",\"reject_mutable_imported_globals\":" +
  bjson(d.reject_mutable_imported_globals) +
  ",\"reject_nondet_imports\":" +
  bjson(d.reject_nondet_imports) +
  "}"
}

///|
/// 规范编码导入能力维度。
fn canonical_capability(c : CapabilityPolicy) -> String {
  "{\"allow_modules\":" +
  qarr(c.allow_modules) +
  ",\"deny_modules\":" +
  qarr(c.deny_modules) +
  ",\"deny_patterns\":" +
  qarr(c.deny_patterns) +
  ",\"forbid_mutable_imported_globals\":" +
  bjson(c.forbid_mutable_imported_globals) +
  ",\"forbid_start_function\":" +
  bjson(c.forbid_start_function) +
  ",\"max_imported_functions\":" +
  c.max_imported_functions.to_string() +
  "}"
}

///|
/// 规范化 `Option` 维度。
fn canonical_opt(s : String?) -> String {
  match s {
    Some(v) => v
    None => "null"
  }
}

///|
/// 规范编码 `PolicySpec`。键按字典序，数组元素排序，保证跨实现逐比特一致。
pub fn canonical_policy(p : PolicyIdentity) -> String {
  "{\"capability\":" +
  canonical_opt(p.capability.map(canonical_capability)) +
  ",\"determinism\":" +
  canonical_opt(p.determinism.map(canonical_determinism)) +
  ",\"fuel\":" +
  canonical_opt(p.fuel.map(canonical_fuel)) +
  ",\"memory_quota\":" +
  canonical_opt(p.memory_quota.map(canonical_memory_quota)) +
  ",\"opt\":" +
  canonical_opt(p.opt.map(canonical_opt_profile)) +
  ",\"schema_version\":" +
  q(p.schema_version) +
  ",\"stack_depth\":" +
  canonical_opt(p.stack_depth.map(canonical_stack_depth)) +
  ",\"table_quota\":" +
  canonical_opt(p.table_quota.map(canonical_table_quota)) +
  ",\"trace\":" +
  canonical_opt(p.trace.map(canonical_trace_profile)) +
  "}"
}

///|
/// 规范编码优化策略身份。
pub fn canonical_opt_profile(o : OptPolicyIdentity) -> String {
  "{\"coalesce\":" +
  bjson(o.coalesce) +
  ",\"leaf_stack_elision\":" +
  bjson(o.leaf_stack_elision) +
  ",\"loop_consolidate\":" +
  bjson(o.loop_consolidate) +
  ",\"max_coalesce_slack\":" +
  o.max_coalesce_slack.to_string() +
  ",\"nan_lattice_elision\":" +
  bjson(o.nan_lattice_elision) +
  "}"
}

///|
/// 规范编码追踪策略身份。
pub fn canonical_trace_profile(t : TracePolicyIdentity) -> String {
  "{\"enabled\":" +
  bjson(t.enabled) +
  ",\"include_edges\":" +
  bjson(t.include_edges) +
  ",\"mode\":" +
  q(t.mode) +
  "}"
}

///|
/// `policy_sha256`：`PolicySpec` 规范编码的 SHA-256。
pub fn policy_v2_sha256(p : PolicyIdentity) -> String {
  @cert.sha256_hex(@utf8.encode(canonical_policy(p)))
}

///|
/// 未启用优化时的 `opt_profile_sha256`：空串的 SHA-256。
pub fn opt_profile_sha256_absent() -> String {
  @cert.sha256_hex(@utf8.encode(""))
}

///|
/// `opt_profile_sha256`：启用时是规范编码摘要，未启用时是空串哈希。
pub fn opt_profile_sha256(o : OptPolicyIdentity?) -> String {
  match o {
    Some(v) => @cert.sha256_hex(@utf8.encode(canonical_opt_profile(v)))
    None => opt_profile_sha256_absent()
  }
}

///|
/// 未启用追踪时的 `trace_profile_sha256`：空串的 SHA-256。
pub fn trace_profile_sha256_absent() -> String {
  @cert.sha256_hex(@utf8.encode(""))
}

///|
/// `trace_profile_sha256`。
pub fn trace_profile_sha256(t : TracePolicyIdentity?) -> String {
  match t {
    Some(v) => @cert.sha256_hex(@utf8.encode(canonical_trace_profile(v)))
    None => trace_profile_sha256_absent()
  }
}

///|
/// LFS-2 ABI 的规范文本。
fn abi_v2_canonical() -> String {
  let b = StringBuilder()
  b.write_string("abi:" + LFS_ABI_V2_VERSION + "\n")
  b.write_string("export|__lf_fuel_get|()->i64\n")
  b.write_string(
    "export|__lf_fuel_set|(i64)->()|clamp=0..4611686018427387903\n",
  )
  b.write_string("export|__lf_status|()->i32\n")
  b.write_string("export|__lf_status_reset|()->()\n")
  b.write_string("export|__lf_depth_get|()->i32\n")
  b.write_string("export|__lf_depth_limit_set|(i32)->()\n")
  b.write_string("export|__lf_mem_cap_set|(i32)->()\n")
  b.write_string("export|__lf_tbl_cap_set|(i32)->()\n")
  b.write_string("export|__lf_trace_get|()->i64\n")
  b.write_string("export|__lf_trace_edges_get|()->i64\n")
  b.write_string("export|__lf_trace_reset|()->()\n")
  b.write_string("global|G_FUEL|mut i64|init=start_fuel\n")
  b.write_string("global|G_STATUS|mut i32|init=0\n")
  b.write_string("global|G_DEPTH|mut i32|init=0\n")
  b.write_string("global|G_DEPTH_MAX|mut i32|init=max_depth\n")
  b.write_string("global|G_MEM_CAP|mut i32|init=max_mem_pages\n")
  b.write_string("global|G_TBL_CAP|mut i32|init=max_tbl_elems\n")
  b.write_string("global|G_TRACE_HASH|mut i64|init=0x9E3779B185EBCA87\n")
  b.write_string("global|G_TRACE_EDGES|mut i64|init=0\n")
  b.write_string(
    "status|0=ok_or_guest_trap|1=fuel|2=stack|3=memory|4=table|5=policy\n",
  )
  b.write_string("exhausted_when|F<0|signed_i64\n")
  b.to_string()
}

///|
/// LFS-2 ABI 语义摘要。
pub fn abi_v2_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(abi_v2_canonical()))
}

///|
/// LFS-2 支持特性矩阵的规范文本。
fn support_profile_lfs2_canonical() -> String {
  let b = StringBuilder()
  b.write_string("profile:" + SUPPORT_PROFILE_LFS2 + "\n")
  b.write_string("abi:" + LFS_ABI_V2_VERSION + "\n")
  b.write_string("feature|core-module|wasm-core-2.0|verified\n")
  b.write_string("feature|sign-extension|sign-extension-ops|verified\n")
  b.write_string(
    "feature|nontrapping-float|nontrapping-float-to-int|verified\n",
  )
  b.write_string("feature|multi-value|multi-value|verified\n")
  b.write_string("feature|bulk-memory|bulk-memory-operations|verified\n")
  b.write_string("feature|tail-call|tail-call|verified\n")
  b.write_string("feature|reference-types|reference-types|verified\n")
  b.write_string("feature|determinism|ieee-754-nan-canonicalization|verified\n")
  b.write_string("feature|memory-quota|policy-v1-memory-quota|verified\n")
  b.write_string("feature|table-quota|policy-v1-table-quota|verified\n")
  b.write_string("feature|stack-depth|policy-v1-stack-depth|verified\n")
  b.write_string("feature|capability|policy-v1-capability-gate|verified\n")
  b.write_string("feature|opt-witness|opt-witness-v1|verified\n")
  b.write_string("feature|trace|trace-v1|verified\n")
  b.to_string()
}

///|
/// LFS-2 支持特性矩阵摘要。
pub fn support_profile_lfs2_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(support_profile_lfs2_canonical()))
}

///|
/// 由六个子摘要计算 `ruleset_v2_sha256`（与 `src/cert` 的定义相同）。
pub fn ruleset_v2_sha256_from_parts(
  rule_sha256 : String,
  support_profile_sha256 : String,
  abi_sha256 : String,
  policy_sha256 : String,
  opt_profile_sha256 : String,
  trace_profile_sha256 : String,
) -> String {
  @cert.compute_ruleset_v2_sha256(
    rule_sha256, support_profile_sha256, abi_sha256, policy_sha256, opt_profile_sha256,
    trace_profile_sha256,
  )
}

///|
/// 由成本表摘要与一份 `PolicyIdentity` 计算完整规则集根摘要。
///
/// 这是插桩器签发 `cert-v2` 与验证器独立重算的共同入口；两侧都只调用
/// `src/cost` / `src/cert`，不共享任何构建侧代码。
pub fn ruleset_v2_sha256(
  rule_sha256 : String,
  policy : PolicyIdentity,
) -> String {
  ruleset_v2_sha256_from_parts(
    rule_sha256,
    support_profile_lfs2_sha256(),
    abi_v2_sha256(),
    policy_v2_sha256(policy),
    opt_profile_sha256(policy.opt),
    trace_profile_sha256(policy.trace),
  )
}
