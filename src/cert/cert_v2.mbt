///|
/// `liwenfuel.cert.v2` 凭证与 `OptWitness`（LFS-2，Doc 06 §1、Doc 04 §3）。
///
/// `cert-v1` 在 `cert.mbt` 中永久冻结；本文件只新增 v2 结构，不触碰 v1 的
/// 常量、字段或解析路径。所有摘要是**规范 JSON 的 SHA-256**：验证器
/// `src/verify_v2` 只需依赖 `wasm`、`cost`、`cert`、`verify`，即可独立重算
/// 并逐字段比对。

///|
/// `cert-v2` 自定义节名。
pub const CERT_V2_SECTION_NAME : String = "liwenfuel.cert.v2"

///|
/// `cert-v2` 载荷的最大字节数。
pub const CERT_V2_MAX_BYTES : Int32 = 32768

///|
/// `cert-v2` 的 schema 版本。
pub const CERT_V2_SCHEMA_VERSION : String = "cert-v2"

///|
/// `OptWitness` 的 schema 版本。
pub const OPT_WITNESS_SCHEMA_VERSION : String = "opt-witness-v1"

///|
/// LFS-2 凭证。字段与 Doc 06 §1.2 一一对应。
pub(all) struct CertificateV2 {
  /// `"cert-v2"`
  schema_version : String
  /// `"LFS-2"`
  spec : String
  /// `"2.0.0"`
  spec_version : String
  /// `"cost-v1"` | `"cost-v2"`
  cost_model_id : String
  /// 成本表规范编码摘要
  rule_sha256 : String
  /// `"core-mvp.1"` | `"core-lfs2.1"` | `"gc-restricted-2"`
  support_profile : String
  /// 支持特性矩阵摘要
  support_profile_sha256 : String
  /// `"lfs-abi-v2"`
  abi_version : String
  /// ABI 语义摘要
  abi_sha256 : String
  /// PolicySpec 规范编码摘要
  policy_sha256 : String
  /// OptPolicy 规范摘要（未优化时为空串哈希）
  opt_profile_sha256 : String
  /// OptWitness 规范 JSON 摘要
  opt_witness_sha256 : String
  /// TracePolicy 规范摘要
  trace_profile_sha256 : String
  /// 汇总规则集根摘要
  ruleset_v2_sha256 : String
  /// 按规范序排列的已启用 Pass
  enabled_passes : Array[String]
  /// 初始燃料
  start_fuel : Int64
  /// 最大分段成本
  max_segment_cost : Int64
  /// 最大超额燃料
  max_overrun_fuel : Int64
  /// 最大合并松弛
  max_coalesce_slack : Int64
  /// 最大栈深限额
  max_stack_limit : Int32
  /// 最大内存页数
  max_mem_pages : Int32
  /// 最大表元素数
  max_tbl_elems : Int32
  /// 计费点数量
  charge_points : Int64
  /// 原始业务模块规范字节摘要
  orig_sha256 : String
  /// 逆序剥离全部 Pass 后的业务摘要
  erased_sha256 : String
  /// 工具版本
  tool : String
}

///|
/// 一个被合并计费的无环区域。
pub(all) struct CoalesceRegion {
  /// 起始指令下标（含）
  start_idx : Int32
  /// 结束指令下标（不含）
  end_idx : Int32
  /// 提升到区域入口的预扣成本
  hoisted_cost : Int64
  /// 独立重算的最短路径成本
  min_cost : Int64
  /// 独立重算的最长无环路径成本
  max_cost : Int64
}

///|
/// 一个被省略 NaN 规范化的站点。
pub(all) struct ElidedNanSite {
  /// 指令下标
  instr_idx : Int32
  /// 省略理由（如 `consumed_by_float_cmp`）
  reason : String
}

///|
/// 单函数的优化见证。
pub(all) struct FuncOptWitness {
  /// 函数索引
  func_index : Int32
  /// 合并区域
  coalesced_regions : Array[CoalesceRegion]
  /// 是否消除了叶函数栈守卫
  elided_leaf_stack : Bool
  /// 调用方需要预留的叶被调余量
  leaf_callee_margin : Int32
  /// 省略的 NaN 规范化站点
  elided_nan_sites : Array[ElidedNanSite]
}

///|
/// 整个模块的优化见证。
pub(all) struct OptWitness {
  /// `"opt-witness-v1"`
  schema_version : String
  /// 允许的最大合并松弛
  max_coalesce_slack : Int64
  /// 每个函数的见证
  functions : Array[FuncOptWitness]
}

///|
/// `cert-v2` 的全部字段键（字典序）。
fn cert_v2_keys() -> Array[String] {
  [
    "abi_sha256", "abi_version", "charge_points", "cost_model_id", "enabled_passes",
    "erased_sha256", "max_coalesce_slack", "max_mem_pages", "max_overrun_fuel", "max_segment_cost",
    "max_stack_limit", "max_tbl_elems", "opt_profile_sha256", "opt_witness_sha256",
    "orig_sha256", "policy_sha256", "rule_sha256", "ruleset_v2_sha256", "schema_version",
    "spec", "spec_version", "start_fuel", "support_profile", "support_profile_sha256",
    "tool", "trace_profile_sha256",
  ]
}

///|
/// 取必填非空字符串字段。
fn jobj_nonempty_str(
  obj : Array[(String, JVal)],
  key : String,
) -> String raise CertError {
  let v = jobj_str(obj, key)
  if v == "" {
    raise CertError::CertMissingField(key)
  }
  v
}

///|
/// 把字符串数组转成 JSON 数组值。
fn str_arr_jval(items : Array[String]) -> JVal {
  let out : Array[JVal] = []
  for s in items {
    out.push(JVal::JStr(s))
  }
  JVal::JArr(out)
}

///|
/// 规范序列化 `cert-v2`（键按字典序、紧凑 JSON）。
pub fn encode_certificate_v2(c : CertificateV2) -> String {
  let fields : Array[(String, JVal)] = [
    ("abi_sha256", JVal::JStr(c.abi_sha256)),
    ("abi_version", JVal::JStr(c.abi_version)),
    ("charge_points", JVal::JNum(c.charge_points)),
    ("cost_model_id", JVal::JStr(c.cost_model_id)),
    ("enabled_passes", str_arr_jval(c.enabled_passes)),
    ("erased_sha256", JVal::JStr(c.erased_sha256)),
    ("max_coalesce_slack", JVal::JNum(c.max_coalesce_slack)),
    ("max_mem_pages", JVal::JNum(c.max_mem_pages.to_int64())),
    ("max_overrun_fuel", JVal::JNum(c.max_overrun_fuel)),
    ("max_segment_cost", JVal::JNum(c.max_segment_cost)),
    ("max_stack_limit", JVal::JNum(c.max_stack_limit.to_int64())),
    ("max_tbl_elems", JVal::JNum(c.max_tbl_elems.to_int64())),
    ("opt_profile_sha256", JVal::JStr(c.opt_profile_sha256)),
    ("opt_witness_sha256", JVal::JStr(c.opt_witness_sha256)),
    ("orig_sha256", JVal::JStr(c.orig_sha256)),
    ("policy_sha256", JVal::JStr(c.policy_sha256)),
    ("rule_sha256", JVal::JStr(c.rule_sha256)),
    ("ruleset_v2_sha256", JVal::JStr(c.ruleset_v2_sha256)),
    ("schema_version", JVal::JStr(c.schema_version)),
    ("spec", JVal::JStr(c.spec)),
    ("spec_version", JVal::JStr(c.spec_version)),
    ("start_fuel", JVal::JNum(c.start_fuel)),
    ("support_profile", JVal::JStr(c.support_profile)),
    ("support_profile_sha256", JVal::JStr(c.support_profile_sha256)),
    ("tool", JVal::JStr(c.tool)),
    ("trace_profile_sha256", JVal::JStr(c.trace_profile_sha256)),
  ]
  encode_jval(JVal::JObj(fields))
}

///|
/// 严格解析 `cert-v2`：
/// 1. 最大尺寸；
/// 2. 严格 JSON（重复键、尾随字节、畸形整数/字符串一律拒绝）；
/// 3. 键集（未知键拒绝）与必填性；
/// 4. 取值（枚举、摘要长度、非负范围）；
/// 5. 规范性（重新序列化后与输入逐字节相同）。
pub fn parse_certificate_v2_strict(
  text : String,
) -> CertificateV2 raise CertError {
  if @utf8.encode(text).length() > CERT_V2_MAX_BYTES {
    raise CertError::CertTooLarge
  }
  let v = parse_json_strict(text)
  let obj = match v {
    JVal::JObj(fields) => fields
    _ => raise CertError::CertBadField("cert-v2", "expected an object")
  }
  jobj_check_keys(obj, cert_v2_keys(), "cert-v2")
  let cert = CertificateV2::{
    schema_version: jobj_nonempty_str(obj, "schema_version"),
    spec: jobj_nonempty_str(obj, "spec"),
    spec_version: jobj_nonempty_str(obj, "spec_version"),
    cost_model_id: jobj_nonempty_str(obj, "cost_model_id"),
    rule_sha256: jobj_hex64(obj, "rule_sha256"),
    support_profile: jobj_nonempty_str(obj, "support_profile"),
    support_profile_sha256: jobj_hex64(obj, "support_profile_sha256"),
    abi_version: jobj_nonempty_str(obj, "abi_version"),
    abi_sha256: jobj_hex64(obj, "abi_sha256"),
    policy_sha256: jobj_hex64(obj, "policy_sha256"),
    opt_profile_sha256: jobj_hex64(obj, "opt_profile_sha256"),
    opt_witness_sha256: jobj_hex64(obj, "opt_witness_sha256"),
    trace_profile_sha256: jobj_hex64(obj, "trace_profile_sha256"),
    ruleset_v2_sha256: jobj_hex64(obj, "ruleset_v2_sha256"),
    enabled_passes: jobj_str_arr(obj, "enabled_passes"),
    start_fuel: jobj_nonneg_i64(obj, "start_fuel"),
    max_segment_cost: jobj_nonneg_i64(obj, "max_segment_cost"),
    max_overrun_fuel: jobj_nonneg_i64(obj, "max_overrun_fuel"),
    max_coalesce_slack: jobj_nonneg_i64(obj, "max_coalesce_slack"),
    max_stack_limit: jobj_nonneg_int(obj, "max_stack_limit"),
    max_mem_pages: jobj_nonneg_int(obj, "max_mem_pages"),
    max_tbl_elems: jobj_nonneg_int(obj, "max_tbl_elems"),
    charge_points: jobj_nonneg_i64(obj, "charge_points"),
    orig_sha256: jobj_hex64(obj, "orig_sha256"),
    erased_sha256: jobj_hex64(obj, "erased_sha256"),
    tool: jobj_nonempty_str(obj, "tool"),
  }
  if cert.schema_version != CERT_V2_SCHEMA_VERSION {
    raise CertError::CertBadField("schema_version", cert.schema_version)
  }
  if cert.spec != "LFS-2" {
    raise CertError::CertBadField("spec", cert.spec)
  }
  if encode_certificate_v2(cert) != text {
    raise CertError::CertNotCanonical(
      "payload is not the canonical form of its own fields",
    )
  }
  cert
}

///|
/// 规范序列化一个合并区域。
fn encode_coalesce_region(r : CoalesceRegion) -> JVal {
  JVal::JObj([
    ("end_idx", JVal::JNum(r.end_idx.to_int64())),
    ("hoisted_cost", JVal::JNum(r.hoisted_cost)),
    ("max_cost", JVal::JNum(r.max_cost)),
    ("min_cost", JVal::JNum(r.min_cost)),
    ("start_idx", JVal::JNum(r.start_idx.to_int64())),
  ])
}

///|
/// 规范序列化一个 NaN 消除站点。
fn encode_elided_nan_site(s : ElidedNanSite) -> JVal {
  JVal::JObj([
    ("instr_idx", JVal::JNum(s.instr_idx.to_int64())),
    ("reason", JVal::JStr(s.reason)),
  ])
}

///|
/// 规范序列化单函数见证。
fn encode_func_opt_witness(f : FuncOptWitness) -> JVal {
  let regions : Array[JVal] = []
  for r in f.coalesced_regions {
    regions.push(encode_coalesce_region(r))
  }
  let sites : Array[JVal] = []
  for s in f.elided_nan_sites {
    sites.push(encode_elided_nan_site(s))
  }
  JVal::JObj([
    ("coalesced_regions", JVal::JArr(regions)),
    ("elided_leaf_stack", JVal::JBool(f.elided_leaf_stack)),
    ("elided_nan_sites", JVal::JArr(sites)),
    ("func_index", JVal::JNum(f.func_index.to_int64())),
    ("leaf_callee_margin", JVal::JNum(f.leaf_callee_margin.to_int64())),
  ])
}

///|
/// 规范序列化 `OptWitness`。
pub fn encode_opt_witness(w : OptWitness) -> String {
  let funcs : Array[JVal] = []
  for f in w.functions {
    funcs.push(encode_func_opt_witness(f))
  }
  let fields : Array[(String, JVal)] = [
    ("functions", JVal::JArr(funcs)),
    ("max_coalesce_slack", JVal::JNum(w.max_coalesce_slack)),
    ("schema_version", JVal::JStr(w.schema_version)),
  ]
  encode_jval(JVal::JObj(fields))
}

///|
/// 解析一个合并区域。
fn parse_coalesce_region(
  obj : Array[(String, JVal)],
) -> CoalesceRegion raise CertError {
  let keys = ["start_idx", "end_idx", "hoisted_cost", "min_cost", "max_cost"]
  jobj_check_keys(obj, keys, "coalesce region")
  let region = CoalesceRegion::{
    start_idx: jobj_nonneg_int(obj, "start_idx"),
    end_idx: jobj_nonneg_int(obj, "end_idx"),
    hoisted_cost: jobj_nonneg_i64(obj, "hoisted_cost"),
    min_cost: jobj_nonneg_i64(obj, "min_cost"),
    max_cost: jobj_nonneg_i64(obj, "max_cost"),
  }
  if region.end_idx < region.start_idx {
    raise CertError::CertBadField("end_idx", "before start_idx")
  }
  region
}

///|
/// 解析一个 NaN 消除站点。
fn parse_elided_nan_site(
  obj : Array[(String, JVal)],
) -> ElidedNanSite raise CertError {
  jobj_check_keys(obj, ["instr_idx", "reason"], "elided nan site")
  ElidedNanSite::{
    instr_idx: jobj_nonneg_int(obj, "instr_idx"),
    reason: jobj_nonempty_str(obj, "reason"),
  }
}

///|
/// 解析单函数见证。
fn parse_func_opt_witness(
  obj : Array[(String, JVal)],
) -> FuncOptWitness raise CertError {
  let keys = [
    "func_index", "coalesced_regions", "elided_leaf_stack", "leaf_callee_margin",
    "elided_nan_sites",
  ]
  jobj_check_keys(obj, keys, "function witness")
  let regions : Array[CoalesceRegion] = []
  for r in jobj_obj_arr(obj, "coalesced_regions") {
    regions.push(parse_coalesce_region(r))
  }
  let sites : Array[ElidedNanSite] = []
  for s in jobj_obj_arr(obj, "elided_nan_sites") {
    sites.push(parse_elided_nan_site(s))
  }
  FuncOptWitness::{
    func_index: jobj_nonneg_int(obj, "func_index"),
    coalesced_regions: regions,
    elided_leaf_stack: jobj_bool(obj, "elided_leaf_stack"),
    leaf_callee_margin: jobj_nonneg_int(obj, "leaf_callee_margin"),
    elided_nan_sites: sites,
  }
}

///|
/// 严格解析 `OptWitness`。
pub fn parse_opt_witness_strict(text : String) -> OptWitness raise CertError {
  let v = parse_json_strict(text)
  let obj = match v {
    JVal::JObj(fields) => fields
    _ => raise CertError::CertBadField("opt-witness", "expected an object")
  }
  jobj_check_keys(
    obj,
    ["schema_version", "max_coalesce_slack", "functions"],
    "opt-witness",
  )
  let funcs : Array[FuncOptWitness] = []
  for f in jobj_obj_arr(obj, "functions") {
    funcs.push(parse_func_opt_witness(f))
  }
  let w = OptWitness::{
    schema_version: jobj_nonempty_str(obj, "schema_version"),
    max_coalesce_slack: jobj_nonneg_i64(obj, "max_coalesce_slack"),
    functions: funcs,
  }
  if w.schema_version != OPT_WITNESS_SCHEMA_VERSION {
    raise CertError::CertBadField("schema_version", w.schema_version)
  }
  if encode_opt_witness(w) != text {
    raise CertError::CertNotCanonical(
      "witness is not the canonical form of its own fields",
    )
  }
  w
}

///|
/// `OptWitness` 规范 JSON 的 SHA-256。
pub fn opt_witness_sha256(w : OptWitness) -> String {
  sha256_hex(@utf8.encode(encode_opt_witness(w)))
}

///|
/// 汇总规则集根摘要：`SHA256(rule || support || abi || policy || opt_profile || trace)`。
///
/// 域分隔使用固定前缀与换行，顺序是协议的一部分，不得重排。
pub fn compute_ruleset_v2_sha256(
  rule_sha256 : String,
  support_profile_sha256 : String,
  abi_sha256 : String,
  policy_sha256 : String,
  opt_profile_sha256 : String,
  trace_profile_sha256 : String,
) -> String {
  let b = StringBuilder()
  b.write_string("ruleset:v2\n")
  b.write_string("rule:" + rule_sha256 + "\n")
  b.write_string("support:" + support_profile_sha256 + "\n")
  b.write_string("abi:" + abi_sha256 + "\n")
  b.write_string("policy:" + policy_sha256 + "\n")
  b.write_string("opt_profile:" + opt_profile_sha256 + "\n")
  b.write_string("trace:" + trace_profile_sha256 + "\n")
  sha256_hex(@utf8.encode(b.to_string()))
}
