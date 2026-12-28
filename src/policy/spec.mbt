///|
/// LFS-2 声明式策略模型（Doc 03 §1、Doc 02 §3）。
///
/// `src/cost` 里的 `PolicyIdentity` 是**规范表示**：插桩侧（本包）与验证侧
/// （`src/verify_v2`）都从那里读取同一份结构并重算 `policy_sha256`。本文件
/// 只做三件事：
/// 1. 提供 `PolicySpec` 包装与常用构造器；
/// 2. 提供规范 JSON 编码（直接复用 `@cost.canonical_policy`）；
/// 3. 提供严格 JSON 解析与 `PolicyError`。
///
/// 不复制任何 `@cost` 结构定义，避免两侧出现字段漂移。

///|
/// 策略错误。每个分支对应一类 fail-closed 拒绝。
pub(all) suberror PolicyError {
  /// 策略配置本身非法（JSON、字段类型、未知键）
  InvalidPolicy(String)
  /// 能力门禁拒绝（导入模块、模式、start、可变全局、导入函数数）
  CapabilityDenied(String)
  /// 静态初始配额超限（内存页数、表元素数）
  StaticLimitExceeded(String)
  /// `forbid_floats` 命中浮点指令
  FloatForbidden(String)
  /// 模块含本包无法处理的特性（如畸形 limits、GC 类型结果）
  UnsupportedFeature(String)
}

///|
/// 错误的稳定短码，供 CLI 退出码与 JSON 报告使用。
pub fn PolicyError::code(self : PolicyError) -> String {
  match self {
    PolicyError::InvalidPolicy(_) => "LF-P001"
    PolicyError::CapabilityDenied(_) => "LF-P002"
    PolicyError::StaticLimitExceeded(_) => "LF-P003"
    PolicyError::FloatForbidden(_) => "LF-P004"
    PolicyError::UnsupportedFeature(_) => "LF-P005"
  }
}

///|
/// 人类可读的原因。
pub fn PolicyError::reason(self : PolicyError) -> String {
  match self {
    PolicyError::InvalidPolicy(m) => m
    PolicyError::CapabilityDenied(m) => m
    PolicyError::StaticLimitExceeded(m) => m
    PolicyError::FloatForbidden(m) => m
    PolicyError::UnsupportedFeature(m) => m
  }
}

///|
/// `LF-Pxxx message` 诊断行。
pub fn PolicyError::describe(self : PolicyError) -> String {
  self.code() + " " + self.reason()
}

///|
/// LFS-2 策略包装。`identity` 是 `@cost.PolicyIdentity` 的逐字段镜像。
pub(all) struct PolicySpec {
  /// 规范策略身份
  identity : @cost.PolicyIdentity
}

///|
/// 全部维度关闭：仅保留 `policy-v1` schema 版本。
pub fn PolicySpec::disabled() -> PolicySpec {
  {
    identity: @cost.PolicyIdentity::{
      schema_version: @cost.POLICY_V1_SCHEMA_VERSION,
      fuel: None,
      memory_quota: None,
      table_quota: None,
      stack_depth: None,
      determinism: None,
      capability: None,
      opt: None,
      trace: None,
    },
  }
}

///|
/// LFS-2 默认策略：Fuel + 内存/表配额 + 栈深 + NaN 规范化 + 导入能力 +
/// 证明守恒优化。Trace 默认关闭以避免默认运行期开销，需要时显式打开。
pub fn PolicySpec::default_lfs2() -> PolicySpec {
  {
    identity: @cost.PolicyIdentity::{
      schema_version: @cost.POLICY_V1_SCHEMA_VERSION,
      fuel: Some(@cost.FuelPolicyIdentity::{
        enforcement: "strict",
        start_fuel: 100000000L,
        max_segment_cost: 1000L,
      }),
      memory_quota: Some(@cost.MemoryQuotaPolicy::{
        max_pages: 64,
        on_exceed: @cost.QuotaExceedAction::TrapStatus,
        enforce_static_initial: true,
      }),
      table_quota: Some(@cost.TableQuotaPolicy::{
        max_elems: 1024,
        on_exceed: @cost.QuotaExceedAction::TrapStatus,
      }),
      stack_depth: Some(@cost.StackDepthPolicy::{
        mode: @cost.StackLimitMode::UnitDepth,
        max_limit: 256,
        elide_leaf: true,
      }),
      determinism: Some(@cost.DeterminismPolicy::{
        canonicalize_nan: true,
        reject_nondet_imports: true,
        reject_mutable_imported_globals: true,
        forbid_floats: false,
      }),
      capability: Some(@cost.CapabilityPolicy::{
        allow_modules: [],
        deny_modules: [],
        deny_patterns: [],
        max_imported_functions: 1024,
        forbid_start_function: false,
        forbid_mutable_imported_globals: true,
      }),
      opt: Some(@cost.OptPolicyIdentity::{
        coalesce: true,
        max_coalesce_slack: 16L,
        loop_consolidate: true,
        leaf_stack_elision: true,
        nan_lattice_elision: true,
      }),
      trace: Some(@cost.TracePolicyIdentity::{
        enabled: false,
        mode: "digest",
        include_edges: true,
      }),
    },
  }
}

///|
/// 严格沙箱：只允许 `env` 导入、禁止 start、禁止浮点、极小配额。
pub fn PolicySpec::strict_sandbox() -> PolicySpec {
  {
    identity: @cost.PolicyIdentity::{
      schema_version: @cost.POLICY_V1_SCHEMA_VERSION,
      fuel: Some(@cost.FuelPolicyIdentity::{
        enforcement: "strict",
        start_fuel: 10000000L,
        max_segment_cost: 256L,
      }),
      memory_quota: Some(@cost.MemoryQuotaPolicy::{
        max_pages: 16,
        on_exceed: @cost.QuotaExceedAction::TrapStatus,
        enforce_static_initial: true,
      }),
      table_quota: Some(@cost.TableQuotaPolicy::{
        max_elems: 256,
        on_exceed: @cost.QuotaExceedAction::TrapStatus,
      }),
      stack_depth: Some(@cost.StackDepthPolicy::{
        mode: @cost.StackLimitMode::UnitDepth,
        max_limit: 128,
        elide_leaf: true,
      }),
      determinism: Some(@cost.DeterminismPolicy::{
        canonicalize_nan: true,
        reject_nondet_imports: true,
        reject_mutable_imported_globals: true,
        forbid_floats: true,
      }),
      capability: Some(@cost.CapabilityPolicy::{
        allow_modules: ["env"],
        deny_modules: ["wasi_snapshot_preview1"],
        deny_patterns: [],
        max_imported_functions: 8,
        forbid_start_function: true,
        forbid_mutable_imported_globals: true,
      }),
      opt: Some(@cost.OptPolicyIdentity::{
        coalesce: true,
        max_coalesce_slack: 0L,
        loop_consolidate: true,
        leaf_stack_elision: true,
        nan_lattice_elision: true,
      }),
      trace: Some(@cost.TracePolicyIdentity::{
        enabled: false,
        mode: "digest",
        include_edges: true,
      }),
    },
  }
}

///|
/// 全部维度显式打开，供测试与 Studio 演示使用。
pub fn PolicySpec::all_dimensions() -> PolicySpec {
  let s = PolicySpec::default_lfs2()
  let id = s.identity
  let trace = match id.trace {
    Some(t) =>
      Some(@cost.TracePolicyIdentity::{
        enabled: true,
        mode: t.mode,
        include_edges: t.include_edges,
      })
    None => None
  }
  {
    identity: @cost.PolicyIdentity::{
      schema_version: id.schema_version,
      fuel: id.fuel,
      memory_quota: id.memory_quota,
      table_quota: id.table_quota,
      stack_depth: id.stack_depth,
      determinism: id.determinism,
      capability: id.capability,
      opt: id.opt,
      trace,
    },
  }
}

///|
/// 取出规范策略身份。
pub fn PolicySpec::to_identity(self : PolicySpec) -> @cost.PolicyIdentity {
  self.identity
}

///|
/// `policy_sha256`：规范 JSON 的 SHA-256。
pub fn PolicySpec::policy_sha256(self : PolicySpec) -> String {
  @cost.policy_v2_sha256(self.identity)
}

///|
/// 按规范组合序返回已启用的 Pass。
///
/// 顺序固定为 `capability`、`nan`、`mem_quota`、`table_quota`、
/// `stack_depth`、`fuel`、`opt_coalesce`、`trace`；未启用的维度不出现。
/// 这个顺序是 Doc 03 定理 3.3 逆序擦除的前提，调用方不得重排。
pub fn enabled_passes_canonical(policy : @cost.PolicyIdentity) -> Array[String] {
  let out : Array[String] = []
  let has_capability = match policy.capability {
    Some(_) => true
    None => false
  }
  let has_determinism = match policy.determinism {
    Some(_) => true
    None => false
  }
  if has_capability || has_determinism {
    out.push("capability")
  }
  match policy.determinism {
    Some(d) => if d.canonicalize_nan { out.push("nan") }
    None => ()
  }
  match policy.memory_quota {
    Some(_) => out.push("mem_quota")
    None => ()
  }
  match policy.table_quota {
    Some(_) => out.push("table_quota")
    None => ()
  }
  match policy.stack_depth {
    Some(_) => out.push("stack_depth")
    None => ()
  }
  match policy.fuel {
    Some(_) => out.push("fuel")
    None => ()
  }
  match policy.opt {
    Some(o) => if o.coalesce { out.push("opt_coalesce") }
    None => ()
  }
  match policy.trace {
    Some(t) => if t.enabled { out.push("trace") }
    None => ()
  }
  out
}

///|
/// `PolicySpec` 的已启用 Pass 列表。
pub fn PolicySpec::enabled_passes(self : PolicySpec) -> Array[String] {
  enabled_passes_canonical(self.identity)
}

///|
/// 规范 JSON 编码。直接复用 `@cost.canonical_policy`，保证与验证侧逐比特一致。
pub fn encode_policy_json(policy : @cost.PolicyIdentity) -> String {
  @cost.canonical_policy(policy)
}

///|
/// `PolicySpec` 的规范 JSON。
pub fn PolicySpec::to_json(self : PolicySpec) -> String {
  encode_policy_json(self.identity)
}

///|
/// 解析失败。
fn policy_invalid(what : String, detail : String) -> PolicyError {
  PolicyError::InvalidPolicy(what + ": " + detail)
}

///|
/// 取对象。
fn json_object(
  value : Json,
  what : String,
) -> Map[String, Json] raise PolicyError {
  match value {
    Object(fields) => fields
    _ => raise policy_invalid(what, "must be a JSON object")
  }
}

///|
/// 取字符串。
fn json_string(value : Json, what : String) -> String raise PolicyError {
  match value {
    String(v) => v
    _ => raise policy_invalid(what, "must be a string")
  }
}

///|
/// 取布尔。
fn json_bool(value : Json, what : String) -> Bool raise PolicyError {
  match value {
    True => true
    False => false
    _ => raise policy_invalid(what, "must be a boolean")
  }
}

///|
/// 取 32 位整数。
fn json_int(value : Json, what : String) -> Int32 raise PolicyError {
  match value {
    Number(d, ..) =>
      if d.is_nan() ||
        d < -2147483648.0 ||
        d > 2147483647.0 ||
        d.to_int().to_double() != d {
        raise policy_invalid(what, "must be an exact 32-bit integer")
      } else {
        d.to_int()
      }
    _ => raise policy_invalid(what, "must be a number")
  }
}

///|
/// 精确解析带可选负号的十进制整数为 `Int64`，避免 JSON Double 在 2^53 以上丢精度。
fn parse_exact_i64_repr(
  text : String,
  what : String,
) -> Int64 raise PolicyError {
  if text.length() == 0 {
    raise policy_invalid(what, "must be an exact 64-bit integer")
  }
  let mut i = 0
  let mut neg = false
  if text[0].to_int() == 0x2D {
    neg = true
    i = 1
    if i >= text.length() {
      raise policy_invalid(what, "must be an exact 64-bit integer")
    }
  }
  let mut acc = 0L
  while i < text.length() {
    let c = text[i].to_int()
    if c < 0x30 || c > 0x39 {
      raise policy_invalid(what, "must be an exact 64-bit integer")
    }
    let d = (c - 0x30).to_int64()
    if neg {
      if acc < (-9223372036854775807L - 1L + d) / 10L {
        raise policy_invalid(what, "must be an exact 64-bit integer")
      }
      acc = acc * 10L - d
    } else {
      if acc > (9223372036854775807L - d) / 10L {
        raise policy_invalid(what, "must be an exact 64-bit integer")
      }
      acc = acc * 10L + d
    }
    i = i + 1
  }
  acc
}

///|
/// 取 64 位整数；优先从 JSON 原始字面量 `repr` 精确解析，支持完整 `Int64` 范围。
fn json_int64(value : Json, what : String) -> Int64 raise PolicyError {
  match value {
    Number(_, repr~) =>
      match repr {
        Some(text) => parse_exact_i64_repr(text, what)
        None =>
          raise policy_invalid(
            what, "must carry an exact integer representation",
          )
      }
    _ => raise policy_invalid(what, "must be a number")
  }
}

///|
/// 取字符串数组。
fn json_string_array(
  value : Json,
  what : String,
) -> Array[String] raise PolicyError {
  match value {
    Array(items) => {
      let out : Array[String] = []
      let mut i = 0
      for item in items {
        out.push(json_string(item, what + "[" + i.to_string() + "]"))
        i = i + 1
      }
      out
    }
    _ => raise policy_invalid(what, "must be an array of strings")
  }
}

///|
/// 拒绝未知键，避免拼写错误被静默忽略。
fn reject_unknown(
  fields : Map[String, Json],
  allowed : Array[String],
  what : String,
) -> Unit raise PolicyError {
  for key in fields.keys() {
    if !allowed.contains(key) {
      raise policy_invalid(what, "unknown field '" + key + "'")
    }
  }
}

///|
/// 必填字符串。
fn req_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise PolicyError {
  match fields.get(key) {
    Some(v) => json_string(v, what + "." + key)
    None => raise policy_invalid(what, "missing field '" + key + "'")
  }
}

///|
/// 必填布尔。
fn req_bool(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Bool raise PolicyError {
  match fields.get(key) {
    Some(v) => json_bool(v, what + "." + key)
    None => raise policy_invalid(what, "missing field '" + key + "'")
  }
}

///|
/// 必填 32 位整数。
fn req_int(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int32 raise PolicyError {
  match fields.get(key) {
    Some(v) => json_int(v, what + "." + key)
    None => raise policy_invalid(what, "missing field '" + key + "'")
  }
}

///|
/// 必填 64 位整数。
fn req_int64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise PolicyError {
  match fields.get(key) {
    Some(v) => json_int64(v, what + "." + key)
    None => raise policy_invalid(what, "missing field '" + key + "'")
  }
}

///|
/// 必填字符串数组。
fn req_string_array(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Array[String] raise PolicyError {
  match fields.get(key) {
    Some(v) => json_string_array(v, what + "." + key)
    None => raise policy_invalid(what, "missing field '" + key + "'")
  }
}

///|
/// 解析可选对象：缺失与 `null` 都映射为 `None`。
fn optional_object(
  fields : Map[String, Json],
  key : String,
) -> Map[String, Json]? raise PolicyError {
  match fields.get(key) {
    None => None
    Some(Null) => None
    Some(Object(v)) => Some(v)
    Some(_) => raise policy_invalid(key, "must be an object or null")
  }
}

///|
/// 解析 `StackLimitMode`。
fn parse_stack_mode(
  value : String,
  what : String,
) -> @cost.StackLimitMode raise PolicyError {
  match value {
    "unit_depth" => @cost.StackLimitMode::UnitDepth
    "weighted_frame" => @cost.StackLimitMode::WeightedFrame
    _ => raise policy_invalid(what, "unknown stack limit mode '" + value + "'")
  }
}

///|
/// 解析 `QuotaExceedAction`。
fn parse_quota_action(
  value : String,
  what : String,
) -> @cost.QuotaExceedAction raise PolicyError {
  match value {
    "trap_status" => @cost.QuotaExceedAction::TrapStatus
    "return_neg_one" => @cost.QuotaExceedAction::ReturnNegOne
    _ => raise policy_invalid(what, "unknown quota action '" + value + "'")
  }
}

///|
/// 解析 Fuel 维度。
fn parse_fuel(
  fields : Map[String, Json],
) -> @cost.FuelPolicyIdentity raise PolicyError {
  let what = "fuel"
  reject_unknown(
    fields,
    ["enforcement", "start_fuel", "max_segment_cost"],
    what,
  )
  let enforcement = req_string(fields, "enforcement", what)
  if enforcement != "strict" && enforcement != "bounded_lazy" {
    raise policy_invalid(
      what + ".enforcement",
      "unknown enforcement '" + enforcement + "'",
    )
  }
  let start_fuel = req_int64(fields, "start_fuel", what)
  if start_fuel < 0L || start_fuel > 4611686018427387903L {
    raise policy_invalid(what + ".start_fuel", "must be in [0, 2^62 - 1]")
  }
  let max_segment_cost = req_int64(fields, "max_segment_cost", what)
  if max_segment_cost <= 0L {
    raise policy_invalid(what + ".max_segment_cost", "must be positive")
  }
  { enforcement, start_fuel, max_segment_cost, }
}

///|
/// 解析内存配额维度。
fn parse_memory_quota(
  fields : Map[String, Json],
) -> @cost.MemoryQuotaPolicy raise PolicyError {
  let what = "memory_quota"
  reject_unknown(
    fields,
    ["max_pages", "on_exceed", "enforce_static_initial"],
    what,
  )
  let max_pages = req_int(fields, "max_pages", what)
  if max_pages < 0 || max_pages > 65536 {
    raise policy_invalid(what + ".max_pages", "must be in [0, 65536]")
  }
  {
    max_pages,
    on_exceed: parse_quota_action(
      req_string(fields, "on_exceed", what),
      what + ".on_exceed",
    ),
    enforce_static_initial: req_bool(fields, "enforce_static_initial", what),
  }
}

///|
/// 解析表配额维度。
fn parse_table_quota(
  fields : Map[String, Json],
) -> @cost.TableQuotaPolicy raise PolicyError {
  let what = "table_quota"
  reject_unknown(fields, ["max_elems", "on_exceed"], what)
  let max_elems = req_int(fields, "max_elems", what)
  if max_elems < 0 {
    raise policy_invalid(what + ".max_elems", "must be non-negative")
  }
  {
    max_elems,
    on_exceed: parse_quota_action(
      req_string(fields, "on_exceed", what),
      what + ".on_exceed",
    ),
  }
}

///|
/// 解析栈深维度。
fn parse_stack_depth(
  fields : Map[String, Json],
) -> @cost.StackDepthPolicy raise PolicyError {
  let what = "stack_depth"
  reject_unknown(fields, ["mode", "max_limit", "elide_leaf"], what)
  let max_limit = req_int(fields, "max_limit", what)
  if max_limit < 0 || max_limit > 0x7FFF_0000 {
    raise policy_invalid(what + ".max_limit", "must be in [0, 0x7FFF0000]")
  }
  {
    mode: parse_stack_mode(req_string(fields, "mode", what), what + ".mode"),
    max_limit,
    elide_leaf: req_bool(fields, "elide_leaf", what),
  }
}

///|
/// 解析确定性维度。
fn parse_determinism(
  fields : Map[String, Json],
) -> @cost.DeterminismPolicy raise PolicyError {
  let what = "determinism"
  reject_unknown(
    fields,
    [
      "canonicalize_nan", "reject_nondet_imports", "reject_mutable_imported_globals",
      "forbid_floats",
    ],
    what,
  )
  {
    canonicalize_nan: req_bool(fields, "canonicalize_nan", what),
    reject_nondet_imports: req_bool(fields, "reject_nondet_imports", what),
    reject_mutable_imported_globals: req_bool(
      fields, "reject_mutable_imported_globals", what,
    ),
    forbid_floats: req_bool(fields, "forbid_floats", what),
  }
}

///|
/// 解析导入能力维度。
fn parse_capability(
  fields : Map[String, Json],
) -> @cost.CapabilityPolicy raise PolicyError {
  let what = "capability"
  reject_unknown(
    fields,
    [
      "allow_modules", "deny_modules", "deny_patterns", "max_imported_functions",
      "forbid_start_function", "forbid_mutable_imported_globals",
    ],
    what,
  )
  let max_imported_functions = req_int(fields, "max_imported_functions", what)
  if max_imported_functions < -1 {
    raise policy_invalid(what + ".max_imported_functions", "must be >= -1")
  }
  {
    allow_modules: req_string_array(fields, "allow_modules", what),
    deny_modules: req_string_array(fields, "deny_modules", what),
    deny_patterns: req_string_array(fields, "deny_patterns", what),
    max_imported_functions,
    forbid_start_function: req_bool(fields, "forbid_start_function", what),
    forbid_mutable_imported_globals: req_bool(
      fields, "forbid_mutable_imported_globals", what,
    ),
  }
}

///|
/// `max_coalesce_slack` 上限：与 CLI `--opt-slack` 保持一致。
pub const MAX_COALESCE_SLACK : Int64 = 1000000L

///|
/// 解析优化维度。
fn parse_opt(
  fields : Map[String, Json],
) -> @cost.OptPolicyIdentity raise PolicyError {
  let what = "opt"
  reject_unknown(
    fields,
    [
      "coalesce", "max_coalesce_slack", "loop_consolidate", "leaf_stack_elision",
      "nan_lattice_elision",
    ],
    what,
  )
  let max_coalesce_slack = req_int64(fields, "max_coalesce_slack", what)
  if max_coalesce_slack < 0L || max_coalesce_slack > MAX_COALESCE_SLACK {
    raise policy_invalid(
      what + ".max_coalesce_slack",
      "must be in [0, " + MAX_COALESCE_SLACK.to_string() + "]",
    )
  }
  {
    coalesce: req_bool(fields, "coalesce", what),
    max_coalesce_slack,
    loop_consolidate: req_bool(fields, "loop_consolidate", what),
    leaf_stack_elision: req_bool(fields, "leaf_stack_elision", what),
    nan_lattice_elision: req_bool(fields, "nan_lattice_elision", what),
  }
}

///|
/// 解析追踪维度。
fn parse_trace(
  fields : Map[String, Json],
) -> @cost.TracePolicyIdentity raise PolicyError {
  let what = "trace"
  reject_unknown(fields, ["enabled", "mode", "include_edges"], what)
  let mode = req_string(fields, "mode", what)
  if mode != "digest" && mode != "bitmap" && mode != "none" {
    raise policy_invalid(what + ".mode", "unknown trace mode '" + mode + "'")
  }
  {
    enabled: req_bool(fields, "enabled", what),
    mode,
    include_edges: req_bool(fields, "include_edges", what),
  }
}

///|
/// 严格解析 `policy-v1` JSON。未知键、字段类型错误与未知枚举值全部拒绝。
pub fn parse_policy_json(
  text : String,
) -> @cost.PolicyIdentity raise PolicyError {
  if @utf8.encode(text).length() > 65536 {
    raise PolicyError::InvalidPolicy("policy: input exceeds 65536 bytes")
  }
  let value = try
    @json.parse(text, reject_duplicate_keys=true, preserve_number_repr=true)
  catch {
    _ => raise PolicyError::InvalidPolicy("policy: not valid JSON")
  } noraise {
    v => v
  }
  let top = json_object(value, "policy")
  reject_unknown(
    top,
    [
      "schema_version", "fuel", "memory_quota", "table_quota", "stack_depth", "determinism",
      "capability", "opt", "trace",
    ],
    "policy",
  )
  let schema_version = req_string(top, "schema_version", "policy")
  if schema_version != @cost.POLICY_V1_SCHEMA_VERSION {
    raise policy_invalid(
      "policy.schema_version",
      "unsupported schema '" + schema_version + "'",
    )
  }
  let fuel = match optional_object(top, "fuel") {
    Some(f) => Some(parse_fuel(f))
    None => None
  }
  let memory_quota = match optional_object(top, "memory_quota") {
    Some(f) => Some(parse_memory_quota(f))
    None => None
  }
  let table_quota = match optional_object(top, "table_quota") {
    Some(f) => Some(parse_table_quota(f))
    None => None
  }
  let stack_depth = match optional_object(top, "stack_depth") {
    Some(f) => Some(parse_stack_depth(f))
    None => None
  }
  let determinism = match optional_object(top, "determinism") {
    Some(f) => Some(parse_determinism(f))
    None => None
  }
  let capability = match optional_object(top, "capability") {
    Some(f) => Some(parse_capability(f))
    None => None
  }
  let opt = match optional_object(top, "opt") {
    Some(f) => Some(parse_opt(f))
    None => None
  }
  let trace = match optional_object(top, "trace") {
    Some(f) => Some(parse_trace(f))
    None => None
  }
  {
    schema_version,
    fuel,
    memory_quota,
    table_quota,
    stack_depth,
    determinism,
    capability,
    opt,
    trace,
  }
}

///|
/// 解析为 `PolicySpec`。
pub fn PolicySpec::parse_json(text : String) -> PolicySpec raise PolicyError {
  { identity: parse_policy_json(text), }
}
