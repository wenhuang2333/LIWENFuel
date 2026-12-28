///|
/// C1：Canonical ABI 生成物的计量归属（远期规划 §3.3 C1）。
///
/// LIWENFuel 不解析 WIT 或 Component 二进制，也不重建绑定生成器。外部工具链
/// 已经把生成物里哪些函数是业务代码、哪些是 lift/lower/分配/post-return
/// 转换标注成 `canonical-abi-map-v1`；本包按这份标注对已经插桩、验证的
/// Core 模块做逐函数计提，输出分成多个账本的静态计量报告。
///
/// 报告只覆盖**预扣费**（分段成本与计量点）。运行期动态成本依赖实际参数，
/// 这里列出动态站点但不折算成运行期读数；宿主内部分配、调度与等待仍然
/// 不属于确定性燃料。
///
/// 这是实验原型，不是稳定版能力声明。

///|
pub const ABI_MAP_SCHEMA_VERSION : String = "canonical-abi-map-v1"

///|
pub const ABI_REPORT_SCHEMA_VERSION : String = "canonical-abi-report-v1"

///|
pub const ABI_VERSION : String = "canonical-abi-v1"

///|
pub const ABI_MAX_MAP_BYTES : Int32 = 1048576

///|
pub const ABI_MAX_FIELD_BYTES : Int32 = 8192

///|
pub const ABI_MAX_FUNCTIONS : Int32 = 100000

///|
/// 外部工具声明的函数角色。
pub(all) enum AbiRole {
  /// 业务代码
  GuestBusiness
  /// guest 侧 lift 转换
  GuestLift
  /// guest 侧 lower 转换
  GuestLower
  /// guest 侧分配器（例如 `cabi_realloc`）
  GuestAlloc
  /// guest 侧 post-return 清理
  GuestPostReturn
  /// 宿主内转换；不能标注 guest 模块里的定义函数
  HostWork
}

///|
/// 角色的稳定名称。
pub fn AbiRole::name(self : AbiRole) -> String {
  match self {
    AbiRole::GuestBusiness => "guest-business"
    AbiRole::GuestLift => "guest-lift"
    AbiRole::GuestLower => "guest-lower"
    AbiRole::GuestAlloc => "guest-alloc"
    AbiRole::GuestPostReturn => "guest-post-return"
    AbiRole::HostWork => "host-work"
  }
}

///|
/// 外部工具输出的一条函数标注。
pub(all) struct AbiFunctionMap {
  /// 函数索引（含导入的函数索引空间）
  index : Int32
  /// 角色
  role : AbiRole
  /// 供诊断使用的稳定名称，例如 `cabi_realloc`
  label : String
}

///|
/// `canonical-abi-map-v1` 文档。
pub(all) struct CanonicalAbiMap {
  /// schema 版本
  schema_version : String
  /// 契约摘要（C0）
  contract_sha256 : String
  /// 外部 Canonical ABI 版本标识
  abi_version : String
  /// 原模块摘要
  module_sha256 : String
  /// 函数标注，按索引升序
  functions : Array[AbiFunctionMap]
}

///|
/// 解析或分析错误。
pub(all) suberror AbiError {
  /// 输入不是合法 JSON、字段缺失或语义非法
  AbiMalformed(String)
  /// schema、角色或 ABI 版本不被支持
  AbiUnsupported(String)
  /// 超过输入上限
  AbiResourceLimit(String)
}

///|
/// 一个角色的账本。
pub(all) struct AbiRoleLedger {
  /// 角色名
  role : String
  /// 该角色下的函数索引
  functions : Array[Int32]
  /// 分段数
  segments : Int32
  /// 计量点数
  charge_points : Int32
  /// 预扣燃料
  precharged_fuel : Int64
  /// 动态站点数
  dynamic_sites : Int32
}

///|
/// 一个被标注函数的计量。
pub(all) struct AbiFunctionReport {
  /// 函数索引
  index : Int32
  /// 角色名
  role : String
  /// 外部标注
  label : String
  /// 分段数
  segments : Int32
  /// 计量点数
  charge_points : Int32
  /// 预扣燃料
  precharged_fuel : Int64
  /// 动态站点数
  dynamic_sites : Int32
}

///|
/// 未被标注的已定义函数。
pub(all) struct AbiUnattributed {
  /// 函数索引
  index : Int32
  /// 分段数
  segments : Int32
  /// 计量点数
  charge_points : Int32
  /// 预扣燃料
  precharged_fuel : Int64
  /// 动态站点数
  dynamic_sites : Int32
}

///|
/// 宿主导入；其调用成本已经计入调用方分段，不另立燃料账本。
pub(all) struct AbiHostImport {
  /// 模块名
  module_name : String
  /// 字段名
  field_name : String
}

///|
/// 制品与规则身份。
pub(all) struct AbiArtifact {
  /// 原模块摘要
  original_sha256 : String
  /// 插桩模块摘要
  metered_sha256 : String
  /// 擦除后摘要
  erased_sha256 : String
  /// 契约摘要（C0）
  contract_sha256 : String
  /// 外部 Canonical ABI 版本
  canonical_abi_version : String
  /// 成本模型 ID
  cost_model_id : String
  /// 成本表短指纹
  rule_id : String
  /// 成本表摘要
  rule_sha256 : String
  /// 规则集摘要
  ruleset_sha256 : String
  /// 支持特性矩阵版本
  support_profile : String
  /// 支持特性矩阵摘要
  support_profile_sha256 : String
  /// LFS-1 ABI 版本
  lfs_abi_version : String
  /// LFS-1 ABI 摘要
  lfs_abi_sha256 : String
  /// 验证等级
  verification_level : String
}

///|
/// 汇总计数。
pub(all) struct AbiTotals {
  /// 已定义函数数
  functions : Int32
  /// 已标注函数数
  attributed_functions : Int32
  /// 未标注函数数
  unattributed_functions : Int32
  /// 分段数
  segments : Int32
  /// 计量点数
  charge_points : Int32
  /// 预扣燃料
  precharged_fuel : Int64
  /// 动态站点数
  dynamic_sites : Int32
  /// 宿主导入数
  host_imports : Int32
}

///|
/// 一项检查。
pub(all) struct AbiCheck {
  /// 检查编号
  id : String
  /// `pass` / `fail`
  status : String
  /// 说明
  detail : String
}

///|
/// Canonical ABI 计量报告。
pub(all) struct AbiReport {
  /// `complete` / `incomplete` / `rejected`
  result : String
  /// 制品与规则身份
  artifact : AbiArtifact
  /// 按角色分账
  ledgers : Array[AbiRoleLedger]
  /// 已标注函数
  functions : Array[AbiFunctionReport]
  /// 未标注函数
  unattributed : Array[AbiUnattributed]
  /// 宿主导入
  host_imports : Array[AbiHostImport]
  /// 汇总
  totals : AbiTotals
  /// 检查结果
  checks : Array[AbiCheck]
  /// 不含本字段的规范编码摘要
  report_sha256 : String
}

///|
/// 一个函数的规划统计。
priv struct FunctionStats {
  segments : Int32
  charge_points : Int32
  precharged_fuel : Int64
  dynamic_sites : Int32
}

///|
/// 解析外部工具输出的 Canonical ABI 标注。
pub fn parse_abi_map(text : String) -> CanonicalAbiMap raise AbiError {
  if @utf8.encode(text).length() > ABI_MAX_MAP_BYTES {
    raise AbiError::AbiResourceLimit(
      "map exceeds " + ABI_MAX_MAP_BYTES.to_string() + " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise AbiError::AbiMalformed("map is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise AbiError::AbiMalformed("map must be a JSON object")
  }
  require_keys(
    top,
    [
      "schema_version", "canonicalization", "contract_sha256", "abi_version", "module_sha256",
      "functions",
    ],
    "map",
  )
  let schema = require_string(top, "schema_version", "map")
  if schema != ABI_MAP_SCHEMA_VERSION {
    raise AbiError::AbiUnsupported("unsupported schema: " + schema)
  }
  let canonicalization = require_string(top, "canonicalization", "map")
  if canonicalization != ABI_MAP_SCHEMA_VERSION {
    raise AbiError::AbiUnsupported(
      "unsupported canonicalization: " + canonicalization,
    )
  }
  let contract_sha = require_hex64(top, "contract_sha256", "map")
  let abi_version = require_string(top, "abi_version", "map")
  if abi_version != ABI_VERSION {
    raise AbiError::AbiUnsupported("unsupported ABI version: " + abi_version)
  }
  let module_sha = require_hex64(top, "module_sha256", "map")
  let items = require_array(top, "functions", "map")
  if items.length() > ABI_MAX_FUNCTIONS {
    raise AbiError::AbiResourceLimit(
      "map lists more than " + ABI_MAX_FUNCTIONS.to_string() + " functions",
    )
  }
  let functions : Array[AbiFunctionMap] = []
  let seen : Map[Int32, Bool] = Map([])
  for item in items {
    let fields = match item {
      Object(fields) => fields
      _ => raise AbiError::AbiMalformed("map.functions must contain objects")
    }
    require_keys(fields, ["index", "role", "label"], "map.functions[]")
    let index = require_int(fields, "index", "map.functions[]")
    let role = parse_role(require_string(fields, "role", "map.functions[]"))
    let label = require_string(fields, "label", "map.functions[]")
    if seen.contains(index) {
      raise AbiError::AbiMalformed(
        "map labels function " + index.to_string() + " more than once",
      )
    }
    seen[index] = true
    functions.push({ index, role, label, })
  }
  functions.sort_by(fn(a, b) { a.index - b.index })
  {
    schema_version: schema,
    contract_sha256: contract_sha,
    abi_version,
    module_sha256: module_sha,
    functions,
  }
}

///|
fn parse_role(name : String) -> AbiRole raise AbiError {
  match name {
    "guest-business" => AbiRole::GuestBusiness
    "guest-lift" => AbiRole::GuestLift
    "guest-lower" => AbiRole::GuestLower
    "guest-alloc" => AbiRole::GuestAlloc
    "guest-post-return" => AbiRole::GuestPostReturn
    "host-work" => AbiRole::HostWork
    _ => raise AbiError::AbiUnsupported("unsupported role: " + name)
  }
}

///|
/// 对一对原始/插桩模块按标注计提，并核对制品、契约、规则与验证结果。
pub fn analyse(
  original : Bytes,
  metered : Bytes,
  contract_text : String,
  map_text : String,
) -> AbiReport raise AbiError {
  let original_sha = @cert.sha256_hex(original)
  let metered_sha = @cert.sha256_hex(metered)
  let contract = try @contract.parse_contract(contract_text) catch {
    @contract.ContractError::ContractMalformed(msg) =>
      raise AbiError::AbiMalformed("contract: " + msg)
    @contract.ContractError::ContractUnsupported(msg) =>
      raise AbiError::AbiUnsupported("contract: " + msg)
    @contract.ContractError::ContractResourceLimit(msg) =>
      raise AbiError::AbiResourceLimit("contract: " + msg)
  } noraise {
    c => c
  }
  let contract_sha = contract.identity()
  let map = parse_abi_map(map_text)
  let m = try @wasm.decode_module(original) catch {
    e => raise AbiError::AbiMalformed("original module: " + e.describe())
  } noraise {
    m => m
  }
  let imported = m.imported_func_count()
  let defined = m.func_count()
  let total_functions = imported + defined
  // 标注只能落在有函数体的已定义函数上。导入函数的调用成本已经由调用方
  // 分段预扣，不能在宿主侧再记一次。
  for entry in map.functions {
    if entry.index < imported {
      raise AbiError::AbiMalformed(
        "function " +
        entry.index.to_string() +
        " is an import; host call cost is charged at the call site",
      )
    }
    if entry.index >= total_functions {
      raise AbiError::AbiMalformed(
        "function " + entry.index.to_string() + " is out of range",
      )
    }
    if entry.role.name() == "host-work" {
      raise AbiError::AbiMalformed(
        "host-work cannot label the defined guest function " +
        entry.index.to_string(),
      )
    }
  }
  let verification = @verify.verify(metered, Some(original), @verify.VerifyConfig::{
    ..@verify.VerifyConfig::default(),
    check_points: true,
  })
  let rs = @cost.ruleset(@cost.default_cost_model())
  let certificate = try @wasm.decode_module(metered) catch {
    _ => None
  } noraise {
    mm => find_certificate(mm)
  }
  let checks : Array[AbiCheck] = []
  let mut hard_fail = false
  if !check(
      checks,
      "AB-101",
      original_sha == map.module_sha256,
      "original module digest does not match the map",
    ) {
    hard_fail = true
  }
  if !check(
      checks,
      "AB-102",
      contract_sha == map.contract_sha256,
      "recomputed contract identity does not match the map",
    ) {
    hard_fail = true
  }
  let _ = check(
    checks,
    "AB-103",
    map.abi_version == ABI_VERSION,
    "the map ABI version is not supported",
  )
  if !check(
      checks,
      "AB-104",
      verification.ok && verification.verification_level == "original-bound",
      "the metered module is not original-bound verified",
    ) {
    hard_fail = true
  }
  let certificate_detail = match certificate {
    Some(cert) =>
      certificate_mismatches(cert, rs, original_sha, verification.erased_sha256)
    None => "certificate is missing"
  }
  if !check(checks, "AB-105", certificate_detail == "", certificate_detail) {
    hard_fail = true
  }
  let planner = @plan.Planner::new(@cost.default_cost_model(), imported)
  let functions : Array[AbiFunctionReport] = []
  let unattributed : Array[AbiUnattributed] = []
  let mut total_segments = 0
  let mut total_charge_points = 0
  let mut total_fuel = 0L
  let mut total_dynamic = 0
  let mut i = 0
  while i < defined {
    let index = imported + i
    let stats = function_stats(planner.plan_func(index, m.codes[i]))
    total_segments = total_segments + stats.segments
    total_charge_points = total_charge_points + stats.charge_points
    total_fuel = total_fuel + stats.precharged_fuel
    total_dynamic = total_dynamic + stats.dynamic_sites
    match find_annotation(map.functions, index) {
      Some(entry) =>
        functions.push({
          index,
          role: entry.role.name(),
          label: entry.label,
          segments: stats.segments,
          charge_points: stats.charge_points,
          precharged_fuel: stats.precharged_fuel,
          dynamic_sites: stats.dynamic_sites,
        })
      None =>
        unattributed.push({
          index,
          segments: stats.segments,
          charge_points: stats.charge_points,
          precharged_fuel: stats.precharged_fuel,
          dynamic_sites: stats.dynamic_sites,
        })
    }
    i = i + 1
  }
  let _ = check(
    checks,
    "AB-106",
    unattributed.length() == 0,
    "some defined functions are not labeled and stay outside the attributed ledgers",
  )
  let _ = check(
    checks, "AB-107", true, "all function labels resolve to defined guest functions",
  )
  let partition_ok = total_segments ==
    segments_of(functions) + segments_of_unattributed(unattributed) &&
    total_charge_points == verification.charge_points
  if !check(
      checks, "AB-108", partition_ok, "ledger totals do not match the verified charge points",
    ) {
    hard_fail = true
  }
  let ledgers = build_ledgers(functions)
  let host_imports : Array[AbiHostImport] = []
  for imp in m.imports {
    if imp.kind == 0x00 {
      host_imports.push({
        module_name: imp.module_name,
        field_name: imp.field_name,
      })
    }
  }
  let totals = {
    functions: defined,
    attributed_functions: functions.length(),
    unattributed_functions: unattributed.length(),
    segments: total_segments,
    charge_points: total_charge_points,
    precharged_fuel: total_fuel,
    dynamic_sites: total_dynamic,
    host_imports: host_imports.length(),
  }
  let result = if hard_fail {
    "rejected"
  } else if unattributed.length() > 0 {
    "incomplete"
  } else {
    "complete"
  }
  let report = {
    result,
    artifact: {
      original_sha256: original_sha,
      metered_sha256: metered_sha,
      erased_sha256: verification.erased_sha256,
      contract_sha256: contract_sha,
      canonical_abi_version: map.abi_version,
      cost_model_id: rs.cost_model_id,
      rule_id: rs.rule_id,
      rule_sha256: rs.rule_sha256,
      ruleset_sha256: rs.ruleset_sha256,
      support_profile: rs.profile_version,
      support_profile_sha256: rs.support_profile_sha256,
      lfs_abi_version: rs.abi_version,
      lfs_abi_sha256: rs.abi_sha256,
      verification_level: verification.verification_level,
    },
    ledgers,
    functions,
    unattributed,
    host_imports,
    totals,
    checks,
    report_sha256: "",
  }
  report.seal()
}

///|
fn function_stats(fp : @plan.FuncPlan) -> FunctionStats {
  let mut charge_points = 0
  let mut fuel = 0L
  for segment in fp.segments {
    charge_points = charge_points + 1
    fuel = fuel + segment.cost.to_int64()
  }
  {
    segments: fp.segments.length(),
    charge_points,
    precharged_fuel: fuel,
    dynamic_sites: fp.dynamic_sites.length(),
  }
}

///|
fn find_annotation(
  entries : Array[AbiFunctionMap],
  index : Int32,
) -> AbiFunctionMap? {
  for entry in entries {
    if entry.index == index {
      return Some(entry)
    }
  }
  None
}

///|
fn segments_of(functions : Array[AbiFunctionReport]) -> Int32 {
  let mut total = 0
  for f in functions {
    total = total + f.segments
  }
  total
}

///|
fn segments_of_unattributed(items : Array[AbiUnattributed]) -> Int32 {
  let mut total = 0
  for f in items {
    total = total + f.segments
  }
  total
}

///|
fn build_ledgers(functions : Array[AbiFunctionReport]) -> Array[AbiRoleLedger] {
  let roles : Array[AbiRole] = [
    AbiRole::GuestBusiness,
    AbiRole::GuestLift,
    AbiRole::GuestLower,
    AbiRole::GuestAlloc,
    AbiRole::GuestPostReturn,
  ]
  let ledgers : Array[AbiRoleLedger] = []
  for role in roles {
    let name = role.name()
    let indices : Array[Int32] = []
    let mut segments = 0
    let mut charge_points = 0
    let mut fuel = 0L
    let mut dynamic_sites = 0
    for f in functions {
      if f.role == name {
        indices.push(f.index)
        segments = segments + f.segments
        charge_points = charge_points + f.charge_points
        fuel = fuel + f.precharged_fuel
        dynamic_sites = dynamic_sites + f.dynamic_sites
      }
    }
    if indices.length() > 0 {
      ledgers.push({
        role: name,
        functions: indices,
        segments,
        charge_points,
        precharged_fuel: fuel,
        dynamic_sites,
      })
    }
  }
  ledgers
}

///|
/// 返回证书与本机规则集不一致的字段；全部一致时返回空串。
fn certificate_mismatches(
  cert : @cert.Certificate,
  rs : @cost.RuleSet,
  original_sha : String,
  erased_sha : String,
) -> String {
  let out : Array[String] = []
  if cert.orig_sha256 != original_sha {
    out.push("orig_sha256")
  }
  if cert.rule_id != rs.rule_id {
    out.push("rule_id")
  }
  if cert.rule_sha256 != rs.rule_sha256 {
    out.push("rule_sha256")
  }
  if cert.ruleset_sha256 != rs.ruleset_sha256 {
    out.push("ruleset_sha256")
  }
  if cert.support_profile != rs.profile_version {
    out.push("support_profile")
  }
  if cert.support_profile_sha256 != rs.support_profile_sha256 {
    out.push("support_profile_sha256")
  }
  if cert.cost_model_id != rs.cost_model_id {
    out.push("cost_model_id")
  }
  if cert.abi_version != rs.abi_version {
    out.push("abi_version")
  }
  if cert.abi_sha256 != rs.abi_sha256 {
    out.push("abi_sha256")
  }
  if cert.erased_sha256 != erased_sha {
    out.push("erased_sha256")
  }
  if out.length() == 0 {
    ""
  } else {
    "certificate identity differs in: " + out.join(", ")
  }
}

///|
fn find_certificate(m : @wasm.Module) -> @cert.Certificate? {
  let mut count = 0
  let mut payload : Bytes? = None
  for c in m.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      count = count + 1
      payload = Some(c.payload)
    }
  }
  if count != 1 {
    return None
  }
  match payload {
    Some(p) => @cert.parse_certificate(p)
    None => None
  }
}

///|
fn check(
  checks : Array[AbiCheck],
  id : String,
  ok : Bool,
  detail : String,
) -> Bool {
  checks.push({ id, status: if ok { "pass" } else { "fail" }, detail, })
  ok
}

///|
/// 给报告封上内容摘要。摘要输入是不含 `report_sha256` 的规范编码。
pub fn AbiReport::seal(self : AbiReport) -> AbiReport {
  let digest = @cert.sha256_hex(@utf8.encode(self.canonical_body()))
  { ..self, report_sha256: digest, }
}

///|
/// 规范编码（不含 `report_sha256`）。
pub fn AbiReport::canonical_body(self : AbiReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": " + json_q(ABI_REPORT_SCHEMA_VERSION) + ",\n",
  )
  b.write_string("  \"proposition\": \"canonical-abi-metering\",\n")
  b.write_string("  \"format\": " + json_q(ABI_MAP_SCHEMA_VERSION) + ",\n")
  b.write_string("  \"result\": " + json_q(self.result) + ",\n")
  b.write_string("  \"artifact\": {\n")
  write_artifact(b, self.artifact)
  b.write_string("  },\n")
  b.write_string("  \"ledgers\": [")
  let mut l = 0
  for ledger in self.ledgers {
    if l > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"role\": " + json_q(ledger.role))
    b.write_string(", \"functions\": ")
    write_int_array(b, ledger.functions)
    b.write_string(", \"segments\": " + ledger.segments.to_string())
    b.write_string(", \"charge_points\": " + ledger.charge_points.to_string())
    b.write_string(
      ", \"precharged_fuel\": " + ledger.precharged_fuel.to_string(),
    )
    b.write_string(", \"dynamic_sites\": " + ledger.dynamic_sites.to_string())
    b.write_string(" }")
    l = l + 1
  }
  if l > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"functions\": [")
  let mut f = 0
  for item in self.functions {
    if f > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"index\": " + item.index.to_string())
    b.write_string(", \"role\": " + json_q(item.role))
    b.write_string(", \"label\": " + json_q(item.label))
    b.write_string(", \"segments\": " + item.segments.to_string())
    b.write_string(", \"charge_points\": " + item.charge_points.to_string())
    b.write_string(", \"precharged_fuel\": " + item.precharged_fuel.to_string())
    b.write_string(", \"dynamic_sites\": " + item.dynamic_sites.to_string())
    b.write_string(" }")
    f = f + 1
  }
  if f > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"unattributed_functions\": [")
  let mut u = 0
  for item in self.unattributed {
    if u > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"index\": " + item.index.to_string())
    b.write_string(", \"segments\": " + item.segments.to_string())
    b.write_string(", \"charge_points\": " + item.charge_points.to_string())
    b.write_string(", \"precharged_fuel\": " + item.precharged_fuel.to_string())
    b.write_string(", \"dynamic_sites\": " + item.dynamic_sites.to_string())
    b.write_string(" }")
    u = u + 1
  }
  if u > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"host_imports\": [")
  let mut h = 0
  for item in self.host_imports {
    if h > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"module\": " + json_q(item.module_name))
    b.write_string(", \"field\": " + json_q(item.field_name) + " }")
    h = h + 1
  }
  if h > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"totals\": {\n")
  b.write_string(
    "    \"functions\": " + self.totals.functions.to_string() + ",\n",
  )
  b.write_string(
    "    \"attributed_functions\": " +
    self.totals.attributed_functions.to_string() +
    ",\n",
  )
  b.write_string(
    "    \"unattributed_functions\": " +
    self.totals.unattributed_functions.to_string() +
    ",\n",
  )
  b.write_string(
    "    \"segments\": " + self.totals.segments.to_string() + ",\n",
  )
  b.write_string(
    "    \"charge_points\": " + self.totals.charge_points.to_string() + ",\n",
  )
  b.write_string(
    "    \"precharged_fuel\": " +
    self.totals.precharged_fuel.to_string() +
    ",\n",
  )
  b.write_string(
    "    \"dynamic_sites\": " + self.totals.dynamic_sites.to_string() + ",\n",
  )
  b.write_string(
    "    \"host_imports\": " + self.totals.host_imports.to_string() + "\n",
  )
  b.write_string("  },\n")
  b.write_string("  \"checks\": [")
  let mut c = 0
  for item in self.checks {
    if c > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"id\": " + json_q(item.id))
    b.write_string(", \"status\": " + json_q(item.status))
    b.write_string(", \"detail\": " + json_q(item.detail) + " }")
    c = c + 1
  }
  if c > 0 {
    b.write_string("\n  ")
  }
  b.write_string("]\n")
  b.write_string("}")
  b.to_string()
}

///|
/// 完整规范编码（含 `report_sha256`）。
pub fn AbiReport::to_json(self : AbiReport) -> String {
  let body = self.canonical_body()
  body[0:body.length() - 2].to_owned() +
  ",\n  \"report_sha256\": " +
  json_q(self.report_sha256) +
  "\n}"
}

///|
fn write_artifact(b : StringBuilder, a : AbiArtifact) -> Unit {
  b.write_string(
    "    \"original_sha256\": " + json_q(a.original_sha256) + ",\n",
  )
  b.write_string("    \"metered_sha256\": " + json_q(a.metered_sha256) + ",\n")
  b.write_string("    \"erased_sha256\": " + json_q(a.erased_sha256) + ",\n")
  b.write_string(
    "    \"contract_sha256\": " + json_q(a.contract_sha256) + ",\n",
  )
  b.write_string(
    "    \"canonical_abi_version\": " + json_q(a.canonical_abi_version) + ",\n",
  )
  b.write_string("    \"cost_model_id\": " + json_q(a.cost_model_id) + ",\n")
  b.write_string("    \"rule_id\": " + json_q(a.rule_id) + ",\n")
  b.write_string("    \"rule_sha256\": " + json_q(a.rule_sha256) + ",\n")
  b.write_string("    \"ruleset_sha256\": " + json_q(a.ruleset_sha256) + ",\n")
  b.write_string(
    "    \"support_profile\": " + json_q(a.support_profile) + ",\n",
  )
  b.write_string(
    "    \"support_profile_sha256\": " +
    json_q(a.support_profile_sha256) +
    ",\n",
  )
  b.write_string(
    "    \"lfs_abi_version\": " + json_q(a.lfs_abi_version) + ",\n",
  )
  b.write_string("    \"lfs_abi_sha256\": " + json_q(a.lfs_abi_sha256) + ",\n")
  b.write_string(
    "    \"verification_level\": " + json_q(a.verification_level) + "\n",
  )
}

///|
fn write_int_array(b : StringBuilder, items : Array[Int32]) -> Unit {
  b.write_string("[")
  let mut i = 0
  for item in items {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(item.to_string())
    i = i + 1
  }
  b.write_string("]")
}

///|
fn json_q(s : String) -> String {
  let raw = @utf8.encode(s).to_array()
  let out : Array[Byte] = [b'"']
  let hex = "0123456789abcdef"
  let mut i = 0
  while i < raw.length() {
    let code = raw[i].to_int()
    match code {
      0x22 => {
        out.push(b'\\')
        out.push(b'"')
      }
      0x5C => {
        out.push(b'\\')
        out.push(b'\\')
      }
      0x08 => {
        out.push(b'\\')
        out.push(b'b')
      }
      0x0C => {
        out.push(b'\\')
        out.push(b'f')
      }
      0x0A => {
        out.push(b'\\')
        out.push(b'n')
      }
      0x0D => {
        out.push(b'\\')
        out.push(b'r')
      }
      0x09 => {
        out.push(b'\\')
        out.push(b't')
      }
      _ =>
        if code < 0x20 {
          out.push(b'\\')
          out.push(b'u')
          out.push(b'0')
          out.push(b'0')
          out.push(hex[code >> 4].to_int().to_byte())
          out.push(hex[code & 0x0F].to_int().to_byte())
        } else {
          out.push(raw[i])
        }
    }
    i = i + 1
  }
  out.push(b'"')
  @utf8.decode_lossy(Bytes::from_array(out))
}

///|
fn require_keys(
  fields : Map[String, Json],
  expected : Array[String],
  what : String,
) -> Unit raise AbiError {
  if fields.length() != expected.length() {
    raise AbiError::AbiMalformed(
      what +
      " must have exactly " +
      expected.length().to_string() +
      " fields, got " +
      fields.length().to_string(),
    )
  }
  for key in expected {
    if !fields.contains(key) {
      raise AbiError::AbiMalformed(what + " is missing field '" + key + "'")
    }
  }
}

///|
fn require_array(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Array[Json] raise AbiError {
  match fields.get(key) {
    Some(Array(items)) => items
    _ => raise AbiError::AbiMalformed(what + "." + key + " must be an array")
  }
}

///|
fn require_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise AbiError {
  match fields.get(key) {
    Some(String(value)) =>
      if value.length() == 0 {
        raise AbiError::AbiMalformed(what + "." + key + " must not be empty")
      } else if @utf8.encode(value).length() > ABI_MAX_FIELD_BYTES {
        raise AbiError::AbiResourceLimit(
          what +
          "." +
          key +
          " exceeds " +
          ABI_MAX_FIELD_BYTES.to_string() +
          " bytes",
        )
      } else {
        reject_control(value, what + "." + key)
        value
      }
    _ => raise AbiError::AbiMalformed(what + "." + key + " must be a string")
  }
}

///|
fn reject_control(value : String, what : String) -> Unit raise AbiError {
  for i in 0..<value.length() {
    let c = value[i].to_int()
    if c < 0x20 || c == 0x7F {
      raise AbiError::AbiMalformed(what + " contains a control character")
    }
  }
}

///|
fn require_int(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int32 raise AbiError {
  match fields.get(key) {
    Some(Number(d, ..)) =>
      if d < 0.0 || d > 2147483647.0 || d.to_int().to_double() != d {
        raise AbiError::AbiMalformed(
          what + "." + key + " must be a non-negative integer",
        )
      } else {
        d.to_int().to_int()
      }
    _ => raise AbiError::AbiMalformed(what + "." + key + " must be an integer")
  }
}

///|
fn require_hex64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise AbiError {
  let value = require_string(fields, key, what)
  if value.length() != 64 {
    raise AbiError::AbiMalformed(
      what + "." + key + " must be 64 lowercase hex characters",
    )
  }
  for i in 0..<64 {
    let c = value[i].to_int()
    let ok = (c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x66)
    if !ok {
      raise AbiError::AbiMalformed(
        what + "." + key + " must be 64 lowercase hex characters",
      )
    }
  }
  value
}
