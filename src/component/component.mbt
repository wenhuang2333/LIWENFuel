///|
/// C4：组件级收据（远期规划 §3.3 C4、§3.4 组合验证；DOC-16 阶段 4）。
///
/// 一份组件收据把以下身份绑定到同一次声明：
///
/// - C0 契约身份（从契约描述重新计算）；
/// - 外部 Canonical ABI 版本；
/// - 组件制品摘要（对交付的组件字节求 SHA-256，不解析组件二进制）；
/// - 外层与内层 Core 模块的原件、插桩件、擦除摘要，验证等级，以及
///   `liwenfuel.cert` 收据摘要；
/// - 外层导入点与内层导出名；
/// - 本机 cost-v1 / Profile / LFS-1 ABI 规则身份。
///
/// 收据的 `receipt_sha256` 是规范编码的 SHA-256。检查器不信任收据：
/// 它从作业和制品重新生成一份收据，逐字段比对，再重算摘要。任何一项
/// 被替换、改写或拼接都会拒绝。
///
/// 本包只处理作业/收据文本与模块字节；文件读取、验证命令行参数留在
/// `cmd`。组件二进制只做摘要，不解析 Component Model、实例连线或
/// Canonical ABI 选项。

///|
/// 收据 schema。
pub const COMPONENT_RECEIPT_SCHEMA_VERSION : String = "component-receipt-v1"

///|
/// 作业 schema。
pub const COMPONENT_JOB_SCHEMA_VERSION : String = "component-receipt-job-v1"

///|
/// 检查报告 schema。
pub const COMPONENT_CHECK_SCHEMA_VERSION : String = "component-receipt-check-v1"

///|
/// 错误对象 schema。
pub const COMPONENT_ERROR_SCHEMA_VERSION : String = "component-receipt-error-v1"

///|
/// 作业文件大小上限。
pub const COMPONENT_MAX_JOB_BYTES : Int32 = 65536

///|
/// 收据大小上限。
pub const COMPONENT_MAX_RECEIPT_BYTES : Int32 = 262144

///|
/// 字段长度上限。
pub const COMPONENT_MAX_FIELD_BYTES : Int32 = 4096

///|
/// 组件制品大小上限（64 MiB）。只做摘要，不保留结构。
pub const COMPONENT_MAX_COMPONENT_BYTES : Int32 = 67108864

///|
/// 可精确表示的 JSON 整数上限（2^53 − 1）。
const COMPONENT_MAX_JSON_INTEGER : Double = 9007199254740991.0

///|
/// 作业、收据与检查输入错误。
pub(all) suberror ComponentError {
  /// 不是合法 JSON、字段缺失或语义非法
  ComponentMalformed(String)
  /// schema 或 Canonical ABI 版本不被支持
  ComponentUnsupported(String)
  /// 超过输入或字段上限
  ComponentResourceLimit(String)
}

///|
/// 作业中的一个 Core 实例。
pub(all) struct ComponentJobInstance {
  /// 实例名，仅用于收据标识
  name : String
  /// 插桩模块路径
  module_path : String
  /// 原模块路径；C4 要求 original-bound
  original_path : String
  /// 导出函数名
  export_name : String
}

///|
/// `component-receipt-job-v1` 作业。
pub(all) struct ComponentJob {
  /// 组件制品路径（只求摘要）
  component_path : String
  /// 契约描述路径
  contract_path : String
  /// 外部 Canonical ABI 版本
  canonical_abi_version : String
  /// 外层实例
  outer : ComponentJobInstance
  /// 内层实例
  inner : ComponentJobInstance
  /// 外层导入的模块名
  import_module : String
  /// 外层导入的字段名
  import_field : String
}

///|
/// 组件制品身份。
pub(all) struct ComponentArtifact {
  /// 交付字节的 SHA-256
  sha256 : String
  /// 交付字节数
  size_bytes : Int64
}

///|
/// 一个 Core 实例的收据。
pub(all) struct ComponentCoreReceipt {
  /// 实例名
  name : String
  /// 导出函数名
  export_name : String
  /// 原模块摘要
  original_sha256 : String
  /// 插桩模块摘要
  metered_sha256 : String
  /// 擦除后摘要
  erased_sha256 : String
  /// 验证等级：`original-bound` / `structural`
  verification_level : String
  /// `liwenfuel.cert` 规范字节的 SHA-256
  certificate_sha256 : String
  /// 证书声明的成本模型 ID
  cost_model_id : String
  /// 证书声明的成本表短指纹
  rule_id : String
  /// 证书声明的成本表摘要
  rule_sha256 : String
  /// 证书声明的规则集摘要
  ruleset_sha256 : String
  /// 证书声明的 Profile 版本
  support_profile : String
  /// 证书声明的 Profile 摘要
  support_profile_sha256 : String
  /// 证书声明的 LFS-1 ABI 版本
  lfs_abi_version : String
  /// 证书声明的 LFS-1 ABI 摘要
  lfs_abi_sha256 : String
  /// 证书声明的初始燃料
  start_fuel : Int64
  /// 证书声明的最大分段成本
  max_segment_cost : Int64
  /// 证书声明的最大超额燃料
  max_overrun_fuel : Int64
}

///|
/// 外层导入点。
pub(all) struct ComponentWiringReceipt {
  /// 导入模块名
  import_module : String
  /// 导入字段名
  import_field : String
}

///|
/// 一项收据检查。
pub(all) struct ComponentCheck {
  /// 检查编号
  id : String
  /// `pass` / `fail`
  status : String
  /// 说明
  detail : String
}

///|
/// `component-receipt-v1`。
pub(all) struct ComponentReceipt {
  /// `complete` / `rejected`
  result : String
  /// C0 契约身份
  contract_sha256 : String
  /// 外部 Canonical ABI 版本
  canonical_abi_version : String
  /// 组件制品身份
  component : ComponentArtifact
  /// 外层 Core 收据
  outer : ComponentCoreReceipt
  /// 内层 Core 收据
  inner : ComponentCoreReceipt
  /// 导入点
  wiring : ComponentWiringReceipt
  /// CR-401–CR-406
  checks : Array[ComponentCheck]
  /// 不含本字段的规范编码摘要
  receipt_sha256 : String
}

///|
/// 一项逐字段差异。
pub(all) struct ComponentMismatch {
  /// 字段路径
  field : String
  /// 收据声明
  declared : String
  /// 从作业与制品重算
  recomputed : String
}

///|
/// `component-receipt-check-v1`。
pub(all) struct ComponentCheckReport {
  /// `verified` / `rejected`
  result : String
  /// 收据自身摘要是否与规范编码一致
  digest_status : String
  /// 声明的字段是否与重算逐项一致
  binding_status : String
  /// 声明中的摘要
  receipt_sha256 : String
  /// 从声明字段重算的摘要
  recomputed_sha256 : String
  /// 逐字段差异
  mismatches : Array[ComponentMismatch]
  /// 重算得到的 CR-401–CR-406
  checks : Array[ComponentCheck]
}

///|
/// 解析并严格校验 `component-receipt-job-v1` 作业。
pub fn parse_component_job(text : String) -> ComponentJob raise ComponentError {
  let raw = @utf8.encode(text)
  if raw.length() > COMPONENT_MAX_JOB_BYTES {
    raise ComponentError::ComponentResourceLimit(
      "job exceeds " + COMPONENT_MAX_JOB_BYTES.to_string() + " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise ComponentError::ComponentMalformed("job is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise ComponentError::ComponentMalformed("job must be a JSON object")
  }
  require_keys(
    top,
    [
      "schema_version", "component", "contract", "canonical_abi_version", "outer",
      "inner", "wiring",
    ],
    [],
    "job",
  )
  let schema_version = require_string(top, "schema_version", "job")
  if schema_version != COMPONENT_JOB_SCHEMA_VERSION {
    raise ComponentError::ComponentUnsupported(
      "unsupported job schema '" + schema_version + "'",
    )
  }
  let canonical_abi_version = require_string(
    top, "canonical_abi_version", "job",
  )
  if canonical_abi_version != @abi.ABI_VERSION {
    raise ComponentError::ComponentUnsupported(
      "unsupported Canonical ABI version '" + canonical_abi_version + "'",
    )
  }
  let outer = parse_instance(require_object(top, "outer", "job"), "job.outer")
  let inner = parse_instance(require_object(top, "inner", "job"), "job.inner")
  if outer.name == inner.name {
    raise ComponentError::ComponentMalformed(
      "job.outer.name and job.inner.name must differ",
    )
  }
  let wiring = require_object(top, "wiring", "job")
  require_keys(wiring, ["import_module", "import_field"], [], "job.wiring")
  let import_module = require_name(wiring, "import_module", "job.wiring")
  let import_field = require_name(wiring, "import_field", "job.wiring")
  {
    component_path: require_path(top, "component", "job"),
    contract_path: require_path(top, "contract", "job"),
    canonical_abi_version,
    outer,
    inner,
    import_module,
    import_field,
  }
}

///|
fn parse_instance(
  fields : Map[String, Json],
  what : String,
) -> ComponentJobInstance raise ComponentError {
  require_keys(fields, ["name", "module", "original", "export"], [], what)
  let export_name = require_name(fields, "export", what)
  {
    name: require_name(fields, "name", what),
    module_path: require_path(fields, "module", what),
    original_path: require_path(fields, "original", what),
    export_name,
  }
}

///|
/// 校验组件二进制头：magic、版本与 layer。返回空字符串表示头部合法；
/// 其余返回 CR-401 的失败说明。只读 8 字节头，不解析组件图、实例连线
/// 或 Canonical ABI 选项。
pub fn component_header_error(component : Bytes) -> String {
  if component.length() == 0 {
    "component artifact is empty"
  } else if component.length() < 8 {
    "component artifact is shorter than the component header"
  } else if component[0] != b'\x00' ||
    component[1] != b'\x61' ||
    component[2] != b'\x73' ||
    component[3] != b'\x6d' {
    "component artifact does not start with the wasm magic"
  } else if component[4] != b'\x0d' || component[5] != b'\x00' {
    "component artifact is a core module or an unsupported component version"
  } else if component[6] != b'\x01' || component[7] != b'\x00' {
    "component artifact has an unsupported component layer"
  } else {
    ""
  }
}

///|
/// 校验组件二进制结构及 Core 模块包含关系（CR-401，MS-05）：
/// 除 8 字节头外，解析组件图并确认 `outer_metered` 与 `inner_metered`
/// 均出现在 `core_modules` 摘要中。
fn component_artifact_error(
  component : Bytes,
  outer_metered : Bytes,
  inner_metered : Bytes,
) -> String {
  let header = component_header_error(component)
  if header != "" {
    return header
  }
  let graph = try parse_component_graph(component) catch {
    ComponentError::ComponentMalformed(msg) => return msg
    ComponentError::ComponentUnsupported(msg) => return msg
    ComponentError::ComponentResourceLimit(msg) => return msg
  } noraise {
    g => g
  }
  let outer_sha = @cert.sha256_hex(outer_metered)
  let inner_sha = @cert.sha256_hex(inner_metered)
  let mut has_outer = false
  let mut has_inner = false
  for m in graph.core_modules {
    if m.sha256 == outer_sha {
      has_outer = true
    }
    if m.sha256 == inner_sha {
      has_inner = true
    }
  }
  if !has_outer {
    return "component graph does not contain outer core module " + outer_sha
  }
  if !has_inner {
    return "component graph does not contain inner core module " + inner_sha
  }
  ""
}

///|
/// 从作业、组件字节、契约描述和两对 Core 模块生成收据。
///
/// 契约描述畸形时抛出 `ComponentMalformed`；模块问题不抛出，而是
/// 记入 CR-403 / CR-404，收据以 `rejected` 交付，便于定位。
pub fn make_component_receipt(
  job : ComponentJob,
  component : Bytes,
  contract_text : String,
  outer_metered : Bytes,
  outer_original : Bytes,
  inner_metered : Bytes,
  inner_original : Bytes,
) -> ComponentReceipt raise ComponentError {
  if component.length() > COMPONENT_MAX_COMPONENT_BYTES {
    raise ComponentError::ComponentResourceLimit(
      "component exceeds " +
      COMPONENT_MAX_COMPONENT_BYTES.to_string() +
      " bytes",
    )
  }
  let contract = try @contract.parse_contract(contract_text) catch {
    @contract.ContractError::ContractMalformed(msg) =>
      raise ComponentError::ComponentMalformed("contract: " + msg)
    @contract.ContractError::ContractUnsupported(msg) =>
      raise ComponentError::ComponentUnsupported("contract: " + msg)
    @contract.ContractError::ContractResourceLimit(msg) =>
      raise ComponentError::ComponentResourceLimit("contract: " + msg)
  } noraise {
    c => c
  }
  let contract_sha256 = contract.identity()
  let rs = @cost.ruleset(@cost.default_cost_model())
  let checks : Array[ComponentCheck] = []
  let component_artifact = {
    sha256: @cert.sha256_hex(component),
    size_bytes: component.length().to_int64(),
  }
  let artifact_detail = component_artifact_error(
    component, outer_metered, inner_metered,
  )
  push_check(checks, "CR-401", artifact_detail)
  push_check(checks, "CR-402", "")
  let (outer, outer_detail) = core_receipt(
    job.outer,
    outer_metered,
    outer_original,
    rs,
    "outer",
  )
  push_check(checks, "CR-403", outer_detail)
  let (inner, inner_detail) = core_receipt(
    job.inner,
    inner_metered,
    inner_original,
    rs,
    "inner",
  )
  push_check(checks, "CR-404", inner_detail)
  let wiring_detail = wiring_check(job, outer_metered, inner_metered)
  push_check(checks, "CR-405", wiring_detail)
  let ruleset_detail = ruleset_binding(outer, inner, rs)
  push_check(checks, "CR-406", ruleset_detail)
  let mut complete = true
  for check in checks {
    if check.status != "pass" {
      complete = false
    }
  }
  let receipt : ComponentReceipt = {
    result: if complete {
      "complete"
    } else {
      "rejected"
    },
    contract_sha256,
    canonical_abi_version: job.canonical_abi_version,
    component: component_artifact,
    outer,
    inner,
    wiring: {
      import_module: job.import_module,
      import_field: job.import_field,
    },
    checks,
    receipt_sha256: "",
  }
  receipt.seal()
}

///|
/// 生成一个 Core 实例的收据，并返回 (收据, 失败说明)。
fn core_receipt(
  instance : ComponentJobInstance,
  metered : Bytes,
  original : Bytes,
  rs : @cost.RuleSet,
  what : String,
) -> (ComponentCoreReceipt, String) {
  let original_sha = @cert.sha256_hex(original)
  let metered_sha = @cert.sha256_hex(metered)
  let verification = @verify.verify(metered, Some(original), @verify.VerifyConfig::{
    exact: false,
    cost: @cost.default_cost_model(),
    prefix: "__lf_",
    check_lazy: false,
    check_points: true,
  })
  let decoded = try @wasm.decode_module(metered) catch {
    _ => None
  } noraise {
    m => Some(m)
  }
  let certificate = match decoded {
    Some(m) => find_certificate(m)
    None => None
  }
  let failures : Array[String] = []
  if !verification.ok {
    let first = if verification.violations.length() > 0 {
      verification.violations[0].code + " " + verification.violations[0].message
    } else {
      "no violation recorded"
    }
    failures.push("verification failed: " + first)
  }
  if verification.verification_level != "original-bound" {
    failures.push(
      "verification level is " +
      verification.verification_level +
      ", not original-bound",
    )
  }
  let cert_canonical : Bytes? = match certificate {
    Some(cert) => Some(cert.to_bytes())
    None => None
  }
  let mut start_fuel = 0L
  let mut max_segment_cost = 0L
  let mut max_overrun_fuel = 0L
  let mut cert_cost_model = ""
  let mut cert_rule_id = ""
  let mut cert_rule_sha = ""
  let mut cert_ruleset_sha = ""
  let mut cert_profile = ""
  let mut cert_profile_sha = ""
  let mut cert_abi_version = ""
  let mut cert_abi_sha = ""
  match certificate {
    None => failures.push("certificate is missing or non-canonical")
    Some(cert) => {
      start_fuel = cert.start_fuel
      max_segment_cost = cert.max_segment_cost
      max_overrun_fuel = cert.max_overrun_fuel
      cert_cost_model = cert.cost_model_id
      cert_rule_id = cert.rule_id
      cert_rule_sha = cert.rule_sha256
      cert_ruleset_sha = cert.ruleset_sha256
      cert_profile = cert.support_profile
      cert_profile_sha = cert.support_profile_sha256
      cert_abi_version = cert.abi_version
      cert_abi_sha = cert.abi_sha256
      if cert.orig_sha256 != original_sha {
        failures.push("certificate orig_sha256 mismatch")
      }
      if cert.erased_sha256 != verification.erased_sha256 {
        failures.push("certificate erased_sha256 mismatch")
      }
    }
  }
  let receipt : ComponentCoreReceipt = {
    name: instance.name,
    export_name: instance.export_name,
    original_sha256: original_sha,
    metered_sha256: metered_sha,
    erased_sha256: verification.erased_sha256,
    verification_level: verification.verification_level,
    certificate_sha256: match cert_canonical {
      Some(value) => @cert.sha256_hex(value)
      None => ""
    },
    cost_model_id: cert_cost_model,
    rule_id: cert_rule_id,
    rule_sha256: cert_rule_sha,
    ruleset_sha256: cert_ruleset_sha,
    support_profile: cert_profile,
    support_profile_sha256: cert_profile_sha,
    lfs_abi_version: cert_abi_version,
    lfs_abi_sha256: cert_abi_sha,
    start_fuel,
    max_segment_cost,
    max_overrun_fuel,
  }
  // 证书身份与本地规则集的逐项比对（CR-406 的 per-instance 部分也记录在此）。
  if cert_cost_model != rs.cost_model_id {
    failures.push(what + " certificate cost_model_id mismatch")
  }
  if cert_rule_id != rs.rule_id {
    failures.push(what + " certificate rule_id mismatch")
  }
  if cert_rule_sha != rs.rule_sha256 {
    failures.push(what + " certificate rule_sha256 mismatch")
  }
  if cert_ruleset_sha != rs.ruleset_sha256 {
    failures.push(what + " certificate ruleset_sha256 mismatch")
  }
  if cert_profile != rs.profile_version {
    failures.push(what + " certificate support_profile mismatch")
  }
  if cert_profile_sha != rs.support_profile_sha256 {
    failures.push(what + " certificate support_profile_sha256 mismatch")
  }
  if cert_abi_version != rs.abi_version {
    failures.push(what + " certificate lfs_abi_version mismatch")
  }
  if cert_abi_sha != rs.abi_sha256 {
    failures.push(what + " certificate lfs_abi_sha256 mismatch")
  }
  let detail_joined = failures.join("; ")
  let detail_capped = if detail_joined.length() > 4096 {
    detail_joined[0:4096].to_owned()
  } else {
    detail_joined
  }
  (receipt, detail_capped)
}

///|
/// 检查外层导入点、两个导出名与实例名。
fn wiring_check(
  job : ComponentJob,
  outer_metered : Bytes,
  inner_metered : Bytes,
) -> String {
  let outer_module = try @wasm.decode_module(outer_metered) catch {
    _ => None
  } noraise {
    m => Some(m)
  }
  let inner_module = try @wasm.decode_module(inner_metered) catch {
    _ => None
  } noraise {
    m => Some(m)
  }
  let failures : Array[String] = []
  match outer_module {
    None => failures.push("outer module cannot be decoded")
    Some(m) => {
      if !has_import(m, job.import_module, job.import_field) {
        failures.push(
          "outer does not import " + job.import_module + "." + job.import_field,
        )
      }
      if !has_export(m, job.outer.export_name) {
        failures.push("outer does not export " + job.outer.export_name)
      }
    }
  }
  match inner_module {
    None => failures.push("inner module cannot be decoded")
    Some(m) =>
      if !has_export(m, job.inner.export_name) {
        failures.push("inner does not export " + job.inner.export_name)
      }
  }
  failures.join("; ")
}

///|
/// 两个 Core 收据对本地 cost-v1 / Profile / LFS-1 ABI 规则的绑定。
fn ruleset_binding(
  outer : ComponentCoreReceipt,
  inner : ComponentCoreReceipt,
  rs : @cost.RuleSet,
) -> String {
  let failures : Array[String] = []
  let pairs = [("outer", outer), ("inner", inner)]
  for pair in pairs {
    let label = pair.0
    let item = pair.1
    if item.cost_model_id != rs.cost_model_id {
      failures.push(label + " cost_model_id is not " + rs.cost_model_id)
    }
    if item.rule_id != rs.rule_id {
      failures.push(label + " rule_id is not " + rs.rule_id)
    }
    if item.rule_sha256 != rs.rule_sha256 {
      failures.push(label + " rule_sha256 does not bind cost-v1")
    }
    if item.ruleset_sha256 != rs.ruleset_sha256 {
      failures.push(label + " ruleset_sha256 does not bind the local ruleset")
    }
    if item.support_profile != rs.profile_version {
      failures.push(label + " support_profile is not " + rs.profile_version)
    }
    if item.support_profile_sha256 != rs.support_profile_sha256 {
      failures.push(label + " support_profile_sha256 does not bind core-mvp.1")
    }
    if item.lfs_abi_version != rs.abi_version {
      failures.push(label + " lfs_abi_version is not " + rs.abi_version)
    }
    if item.lfs_abi_sha256 != rs.abi_sha256 {
      failures.push(label + " lfs_abi_sha256 does not bind LFS-1 ABI")
    }
  }
  failures.join("; ")
}

///|
/// 追加一项检查；空说明即通过。
fn push_check(
  checks : Array[ComponentCheck],
  id : String,
  detail : String,
) -> Unit {
  checks.push({
    id,
    status: if detail == "" {
      "pass"
    } else {
      "fail"
    },
    detail,
  })
}

///|
fn has_import(m : @wasm.Module, module_name : String, field : String) -> Bool {
  for item in m.imports {
    if item.kind == 0x00 &&
      item.module_name == module_name &&
      item.field_name == field {
      return true
    }
  }
  false
}

///|
fn has_export(m : @wasm.Module, name : String) -> Bool {
  for item in m.exports {
    if item.kind == 0x00 && item.name == name {
      return true
    }
  }
  false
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
/// 给收据封上内容摘要。
pub fn ComponentReceipt::seal(self : ComponentReceipt) -> ComponentReceipt {
  let digest = @cert.sha256_hex(@utf8.encode(self.canonical_body()))
  { ..self, receipt_sha256: digest, }
}

///|
/// 规范编码（不含 `receipt_sha256`）。字段顺序是协议的一部分。
pub fn ComponentReceipt::canonical_body(self : ComponentReceipt) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": " + json_q(COMPONENT_RECEIPT_SCHEMA_VERSION) + ",\n",
  )
  b.write_string("  \"result\": " + json_q(self.result) + ",\n")
  b.write_string(
    "  \"contract_sha256\": " + json_q(self.contract_sha256) + ",\n",
  )
  b.write_string(
    "  \"canonical_abi_version\": " + json_q(self.canonical_abi_version) + ",\n",
  )
  b.write_string("  \"component\": {\n")
  b.write_string("    \"sha256\": " + json_q(self.component.sha256) + ",\n")
  b.write_string(
    "    \"size_bytes\": " + self.component.size_bytes.to_string() + "\n",
  )
  b.write_string("  },\n")
  b.write_string("  \"outer\": {\n")
  write_core(b, self.outer)
  b.write_string("  },\n")
  b.write_string("  \"inner\": {\n")
  write_core(b, self.inner)
  b.write_string("  },\n")
  b.write_string("  \"wiring\": {\n")
  b.write_string(
    "    \"import_module\": " + json_q(self.wiring.import_module) + ",\n",
  )
  b.write_string(
    "    \"import_field\": " + json_q(self.wiring.import_field) + "\n",
  )
  b.write_string("  },\n")
  b.write_string("  \"checks\": [")
  let mut i = 0
  for check in self.checks {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"id\": " + json_q(check.id))
    b.write_string(", \"status\": " + json_q(check.status))
    b.write_string(", \"detail\": " + json_q(check.detail) + " }")
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("]\n}")
  b.to_string()
}

///|
fn write_core(b : StringBuilder, c : ComponentCoreReceipt) -> Unit {
  b.write_string("    \"name\": " + json_q(c.name) + ",\n")
  b.write_string("    \"export\": " + json_q(c.export_name) + ",\n")
  b.write_string(
    "    \"original_sha256\": " + json_q(c.original_sha256) + ",\n",
  )
  b.write_string("    \"metered_sha256\": " + json_q(c.metered_sha256) + ",\n")
  b.write_string("    \"erased_sha256\": " + json_q(c.erased_sha256) + ",\n")
  b.write_string(
    "    \"verification_level\": " + json_q(c.verification_level) + ",\n",
  )
  b.write_string(
    "    \"certificate_sha256\": " + json_q(c.certificate_sha256) + ",\n",
  )
  b.write_string("    \"cost_model_id\": " + json_q(c.cost_model_id) + ",\n")
  b.write_string("    \"rule_id\": " + json_q(c.rule_id) + ",\n")
  b.write_string("    \"rule_sha256\": " + json_q(c.rule_sha256) + ",\n")
  b.write_string("    \"ruleset_sha256\": " + json_q(c.ruleset_sha256) + ",\n")
  b.write_string(
    "    \"support_profile\": " + json_q(c.support_profile) + ",\n",
  )
  b.write_string(
    "    \"support_profile_sha256\": " +
    json_q(c.support_profile_sha256) +
    ",\n",
  )
  b.write_string(
    "    \"lfs_abi_version\": " + json_q(c.lfs_abi_version) + ",\n",
  )
  b.write_string("    \"lfs_abi_sha256\": " + json_q(c.lfs_abi_sha256) + ",\n")
  b.write_string("    \"start_fuel\": " + c.start_fuel.to_string() + ",\n")
  b.write_string(
    "    \"max_segment_cost\": " + c.max_segment_cost.to_string() + ",\n",
  )
  b.write_string(
    "    \"max_overrun_fuel\": " + c.max_overrun_fuel.to_string() + "\n",
  )
}

///|
/// 序列化收据。`receipt_sha256` 固定在最后。
pub fn ComponentReceipt::to_json(self : ComponentReceipt) -> String {
  let body = self.canonical_body()
  body[0:body.length() - 2].to_owned() +
  ",\n  \"receipt_sha256\": " +
  json_q(self.receipt_sha256) +
  "\n}"
}

///|
/// 严格解析 `component-receipt-v1`。
pub fn parse_component_receipt(
  text : String,
) -> ComponentReceipt raise ComponentError {
  let raw = @utf8.encode(text)
  if raw.length() > COMPONENT_MAX_RECEIPT_BYTES {
    raise ComponentError::ComponentResourceLimit(
      "receipt exceeds " + COMPONENT_MAX_RECEIPT_BYTES.to_string() + " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise ComponentError::ComponentMalformed("receipt is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ =>
      raise ComponentError::ComponentMalformed("receipt must be a JSON object")
  }
  require_keys(
    top,
    [
      "schema_version", "result", "contract_sha256", "canonical_abi_version", "component",
      "outer", "inner", "wiring", "checks", "receipt_sha256",
    ],
    [],
    "receipt",
  )
  let schema_version = require_string(top, "schema_version", "receipt")
  if schema_version != COMPONENT_RECEIPT_SCHEMA_VERSION {
    raise ComponentError::ComponentUnsupported(
      "unsupported receipt schema '" + schema_version + "'",
    )
  }
  let result = require_enum_string(top, "result", "receipt", [
    "complete", "rejected",
  ])
  let contract_sha256 = require_hex64(top, "contract_sha256", "receipt")
  let canonical_abi_version = require_string(
    top, "canonical_abi_version", "receipt",
  )
  if canonical_abi_version != @abi.ABI_VERSION {
    raise ComponentError::ComponentUnsupported(
      "unsupported Canonical ABI version '" + canonical_abi_version + "'",
    )
  }
  let component_fields = require_object(top, "component", "receipt")
  require_keys(
    component_fields,
    ["sha256", "size_bytes"],
    [],
    "receipt.component",
  )
  let component_sha = require_hex64(
    component_fields, "sha256", "receipt.component",
  )
  let component_size = require_uint64(
    component_fields, "size_bytes", "receipt.component",
  )
  let outer = parse_core(
    require_object(top, "outer", "receipt"),
    "receipt.outer",
  )
  let inner = parse_core(
    require_object(top, "inner", "receipt"),
    "receipt.inner",
  )
  let wiring_fields = require_object(top, "wiring", "receipt")
  require_keys(
    wiring_fields,
    ["import_module", "import_field"],
    [],
    "receipt.wiring",
  )
  let wiring : ComponentWiringReceipt = {
    import_module: require_name(
      wiring_fields, "import_module", "receipt.wiring",
    ),
    import_field: require_name(wiring_fields, "import_field", "receipt.wiring"),
  }
  let checks = parse_checks(top)
  let receipt_sha256 = require_hex64(top, "receipt_sha256", "receipt")
  {
    result,
    contract_sha256,
    canonical_abi_version,
    component: { sha256: component_sha, size_bytes: component_size, },
    outer,
    inner,
    wiring,
    checks,
    receipt_sha256,
  }
}

///|
fn parse_core(
  fields : Map[String, Json],
  what : String,
) -> ComponentCoreReceipt raise ComponentError {
  require_keys(
    fields,
    [
      "name", "export", "original_sha256", "metered_sha256", "erased_sha256", "verification_level",
      "certificate_sha256", "cost_model_id", "rule_id", "rule_sha256", "ruleset_sha256",
      "support_profile", "support_profile_sha256", "lfs_abi_version", "lfs_abi_sha256",
      "start_fuel", "max_segment_cost", "max_overrun_fuel",
    ],
    [],
    what,
  )
  let verification_level = require_enum_string(
    fields,
    "verification_level",
    what,
    ["original-bound", "structural"],
  )
  {
    name: require_name(fields, "name", what),
    export_name: require_name(fields, "export", what),
    original_sha256: require_hex64(fields, "original_sha256", what),
    metered_sha256: require_hex64(fields, "metered_sha256", what),
    erased_sha256: require_hex64_or_empty(fields, "erased_sha256", what),
    verification_level,
    certificate_sha256: require_hex64_or_empty(
      fields, "certificate_sha256", what,
    ),
    cost_model_id: require_receipt_string(fields, "cost_model_id", what),
    rule_id: require_receipt_string(fields, "rule_id", what),
    rule_sha256: require_hex64_or_empty(fields, "rule_sha256", what),
    ruleset_sha256: require_hex64_or_empty(fields, "ruleset_sha256", what),
    support_profile: require_receipt_string(fields, "support_profile", what),
    support_profile_sha256: require_hex64_or_empty(
      fields, "support_profile_sha256", what,
    ),
    lfs_abi_version: require_receipt_string(fields, "lfs_abi_version", what),
    lfs_abi_sha256: require_hex64_or_empty(fields, "lfs_abi_sha256", what),
    start_fuel: require_uint64(fields, "start_fuel", what),
    max_segment_cost: require_uint64(fields, "max_segment_cost", what),
    max_overrun_fuel: require_uint64(fields, "max_overrun_fuel", what),
  }
}

///|
fn parse_checks(
  top : Map[String, Json],
) -> Array[ComponentCheck] raise ComponentError {
  let items = match top.get("checks") {
    Some(Array(values)) => values
    _ =>
      raise ComponentError::ComponentMalformed(
        "receipt.checks must be an array",
      )
  }
  if items.length() != 6 {
    raise ComponentError::ComponentMalformed(
      "receipt.checks must contain CR-401 through CR-406",
    )
  }
  let checks : Array[ComponentCheck] = []
  let ids = ["CR-401", "CR-402", "CR-403", "CR-404", "CR-405", "CR-406"]
  let mut i = 0
  for item in items {
    let fields = match item {
      Object(value) => value
      _ =>
        raise ComponentError::ComponentMalformed(
          "receipt.checks entries must be objects",
        )
    }
    require_keys(
      fields,
      ["id", "status", "detail"],
      [],
      "receipt.checks[" + i.to_string() + "]",
    )
    let id = require_string(
      fields,
      "id",
      "receipt.checks[" + i.to_string() + "]",
    )
    if id != ids[i] {
      raise ComponentError::ComponentMalformed(
        "receipt.checks[" + i.to_string() + "] must be " + ids[i],
      )
    }
    let status = require_enum_string(
      fields,
      "status",
      "receipt.checks[" + i.to_string() + "]",
      ["pass", "fail"],
    )
    checks.push({
      id,
      status,
      detail: require_receipt_string(
        fields,
        "detail",
        "receipt.checks[" + i.to_string() + "]",
      ),
    })
    i = i + 1
  }
  checks
}

///|
/// 检查声明收据：重算摘要，并与从作业/制品重新生成的收据逐字段比对。
pub fn check_component_receipt(
  declared : ComponentReceipt,
  recomputed : ComponentReceipt,
) -> ComponentCheckReport {
  let digest = @cert.sha256_hex(@utf8.encode(declared.canonical_body()))
  let digest_ok = digest == declared.receipt_sha256
  let mismatches : Array[ComponentMismatch] = []
  compare(mismatches, "result", declared.result, recomputed.result)
  compare(
    mismatches,
    "contract_sha256",
    declared.contract_sha256,
    recomputed.contract_sha256,
  )
  compare(
    mismatches,
    "canonical_abi_version",
    declared.canonical_abi_version,
    recomputed.canonical_abi_version,
  )
  compare(
    mismatches,
    "component.sha256",
    declared.component.sha256,
    recomputed.component.sha256,
  )
  compare(
    mismatches,
    "component.size_bytes",
    declared.component.size_bytes.to_string(),
    recomputed.component.size_bytes.to_string(),
  )
  compare_core(mismatches, "outer", declared.outer, recomputed.outer)
  compare_core(mismatches, "inner", declared.inner, recomputed.inner)
  compare(
    mismatches,
    "wiring.import_module",
    declared.wiring.import_module,
    recomputed.wiring.import_module,
  )
  compare(
    mismatches,
    "wiring.import_field",
    declared.wiring.import_field,
    recomputed.wiring.import_field,
  )
  let check_ids = ["CR-401", "CR-402", "CR-403", "CR-404", "CR-405", "CR-406"]
  let mut i = 0
  for id in check_ids {
    let declared_check = declared.checks[i]
    let recomputed_check = recomputed.checks[i]
    compare(
      mismatches,
      "checks." + id + ".status",
      declared_check.status,
      recomputed_check.status,
    )
    compare(
      mismatches,
      "checks." + id + ".detail",
      declared_check.detail,
      recomputed_check.detail,
    )
    i = i + 1
  }
  let binding_ok = mismatches.length() == 0
  let verified = digest_ok &&
    binding_ok &&
    recomputed.result == "complete" &&
    declared.result == "complete"
  {
    result: if verified {
      "verified"
    } else {
      "rejected"
    },
    digest_status: if digest_ok {
      "pass"
    } else {
      "fail"
    },
    binding_status: if binding_ok {
      "pass"
    } else {
      "fail"
    },
    receipt_sha256: declared.receipt_sha256,
    recomputed_sha256: digest,
    mismatches,
    checks: recomputed.checks,
  }
}

///|
fn compare(
  out : Array[ComponentMismatch],
  field : String,
  declared : String,
  recomputed : String,
) -> Unit {
  if declared != recomputed && out.length() < 64 {
    out.push({ field, declared, recomputed, })
  }
}

///|
fn compare_core(
  out : Array[ComponentMismatch],
  prefix : String,
  declared : ComponentCoreReceipt,
  recomputed : ComponentCoreReceipt,
) -> Unit {
  compare(out, prefix + ".name", declared.name, recomputed.name)
  compare(out, prefix + ".export", declared.export_name, recomputed.export_name)
  compare(
    out,
    prefix + ".original_sha256",
    declared.original_sha256,
    recomputed.original_sha256,
  )
  compare(
    out,
    prefix + ".metered_sha256",
    declared.metered_sha256,
    recomputed.metered_sha256,
  )
  compare(
    out,
    prefix + ".erased_sha256",
    declared.erased_sha256,
    recomputed.erased_sha256,
  )
  compare(
    out,
    prefix + ".verification_level",
    declared.verification_level,
    recomputed.verification_level,
  )
  compare(
    out,
    prefix + ".certificate_sha256",
    declared.certificate_sha256,
    recomputed.certificate_sha256,
  )
  compare(
    out,
    prefix + ".cost_model_id",
    declared.cost_model_id,
    recomputed.cost_model_id,
  )
  compare(out, prefix + ".rule_id", declared.rule_id, recomputed.rule_id)
  compare(
    out,
    prefix + ".rule_sha256",
    declared.rule_sha256,
    recomputed.rule_sha256,
  )
  compare(
    out,
    prefix + ".ruleset_sha256",
    declared.ruleset_sha256,
    recomputed.ruleset_sha256,
  )
  compare(
    out,
    prefix + ".support_profile",
    declared.support_profile,
    recomputed.support_profile,
  )
  compare(
    out,
    prefix + ".support_profile_sha256",
    declared.support_profile_sha256,
    recomputed.support_profile_sha256,
  )
  compare(
    out,
    prefix + ".lfs_abi_version",
    declared.lfs_abi_version,
    recomputed.lfs_abi_version,
  )
  compare(
    out,
    prefix + ".lfs_abi_sha256",
    declared.lfs_abi_sha256,
    recomputed.lfs_abi_sha256,
  )
  compare(
    out,
    prefix + ".start_fuel",
    declared.start_fuel.to_string(),
    recomputed.start_fuel.to_string(),
  )
  compare(
    out,
    prefix + ".max_segment_cost",
    declared.max_segment_cost.to_string(),
    recomputed.max_segment_cost.to_string(),
  )
  compare(
    out,
    prefix + ".max_overrun_fuel",
    declared.max_overrun_fuel.to_string(),
    recomputed.max_overrun_fuel.to_string(),
  )
}

///|
/// 检查报告的 JSON 编码。
pub fn ComponentCheckReport::to_json(self : ComponentCheckReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": " + json_q(COMPONENT_CHECK_SCHEMA_VERSION) + ",\n",
  )
  b.write_string("  \"result\": " + json_q(self.result) + ",\n")
  b.write_string("  \"digest_status\": " + json_q(self.digest_status) + ",\n")
  b.write_string("  \"binding_status\": " + json_q(self.binding_status) + ",\n")
  b.write_string("  \"receipt_sha256\": " + json_q(self.receipt_sha256) + ",\n")
  b.write_string(
    "  \"recomputed_sha256\": " + json_q(self.recomputed_sha256) + ",\n",
  )
  b.write_string("  \"mismatches\": [")
  let mut i = 0
  for item in self.mismatches {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"field\": " + json_q(item.field))
    b.write_string(", \"declared\": " + json_q(item.declared))
    b.write_string(", \"recomputed\": " + json_q(item.recomputed) + " }")
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"checks\": [")
  let mut c = 0
  for check in self.checks {
    if c > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"id\": " + json_q(check.id))
    b.write_string(", \"status\": " + json_q(check.status))
    b.write_string(", \"detail\": " + json_q(check.detail) + " }")
    c = c + 1
  }
  if c > 0 {
    b.write_string("\n  ")
  }
  b.write_string("]\n}")
  b.to_string()
}

///|
/// 错误对象。
pub fn component_error_json(
  result : String,
  code : String,
  message : String,
) -> String {
  "{\n  \"schema_version\": " +
  json_q(COMPONENT_ERROR_SCHEMA_VERSION) +
  ",\n  \"result\": " +
  json_q(result) +
  ",\n  \"code\": " +
  json_q(code) +
  ",\n  \"message\": " +
  json_q(message) +
  "\n}"
}

// ---- JSON helpers ----

///|
fn require_object(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Map[String, Json] raise ComponentError {
  match fields.get(key) {
    Some(Object(value)) => value
    _ =>
      raise ComponentError::ComponentMalformed(
        what + "." + key + " must be an object",
      )
  }
}

///|
fn require_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise ComponentError {
  match fields.get(key) {
    Some(String(value)) =>
      if value.length() == 0 {
        raise ComponentError::ComponentMalformed(
          what + "." + key + " must not be empty",
        )
      } else if @utf8.encode(value).length() > COMPONENT_MAX_FIELD_BYTES {
        raise ComponentError::ComponentResourceLimit(
          what +
          "." +
          key +
          " exceeds " +
          COMPONENT_MAX_FIELD_BYTES.to_string() +
          " bytes",
        )
      } else {
        reject_control(value, what + "." + key)
        value
      }
    _ =>
      raise ComponentError::ComponentMalformed(
        what + "." + key + " must be a string",
      )
  }
}

///|
fn require_receipt_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise ComponentError {
  match fields.get(key) {
    Some(String(value)) =>
      if @utf8.encode(value).length() > COMPONENT_MAX_FIELD_BYTES {
        raise ComponentError::ComponentResourceLimit(
          what +
          "." +
          key +
          " exceeds " +
          COMPONENT_MAX_FIELD_BYTES.to_string() +
          " bytes",
        )
      } else {
        reject_control(value, what + "." + key)
        value
      }
    _ =>
      raise ComponentError::ComponentMalformed(
        what + "." + key + " must be a string",
      )
  }
}

///|
fn require_enum_string(
  fields : Map[String, Json],
  key : String,
  what : String,
  allowed : Array[String],
) -> String raise ComponentError {
  let value = require_string(fields, key, what)
  if !allowed.contains(value) {
    raise ComponentError::ComponentMalformed(
      what + "." + key + " has unsupported value '" + value + "'",
    )
  }
  value
}

///|
fn require_name(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise ComponentError {
  let value = require_string(fields, key, what)
  if value.length() > 256 {
    raise ComponentError::ComponentResourceLimit(
      what + "." + key + " is too long",
    )
  }
  value
}

///|
fn require_path(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise ComponentError {
  require_path_value(require_string(fields, key, what), what + "." + key)
}

///|
fn require_path_value(
  value : String,
  what : String,
) -> String raise ComponentError {
  if @utf8.encode(value).length() > COMPONENT_MAX_FIELD_BYTES {
    raise ComponentError::ComponentResourceLimit(
      what + " exceeds " + COMPONENT_MAX_FIELD_BYTES.to_string() + " bytes",
    )
  }
  reject_control(value, what)
  value
}

///|
fn require_hex64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise ComponentError {
  let value = require_string(fields, key, what)
  if !is_hex64(value) {
    raise ComponentError::ComponentMalformed(
      what + "." + key + " must be 64 lowercase hex digits",
    )
  }
  value
}

///|
fn require_hex64_or_empty(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise ComponentError {
  let value = require_receipt_string(fields, key, what)
  if value != "" && !is_hex64(value) {
    raise ComponentError::ComponentMalformed(
      what + "." + key + " must be empty or 64 lowercase hex digits",
    )
  }
  value
}

///|
fn is_hex64(value : String) -> Bool {
  if value.length() != 64 {
    return false
  }
  for i in 0..<64 {
    let c = value[i].to_int()
    if !((c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x66)) {
      return false
    }
  }
  true
}

///|
fn parse_uint64_decimal_str(s : String) -> Int64? {
  if s.length() == 0 {
    return None
  }
  let mut v : Int64 = 0L
  for i in 0..<s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      return None
    }
    let d = (c - 0x30).to_int64()
    if v > (9223372036854775807L - d) / 10L {
      return None
    }
    v = v * 10L + d
  }
  Some(v)
}

///|
fn require_uint64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise ComponentError {
  match fields.get(key) {
    Some(Number(d, ..)) =>
      if d < 0.0 ||
        d > COMPONENT_MAX_JSON_INTEGER ||
        d.to_int64().to_double() != d {
        raise ComponentError::ComponentMalformed(
          what + "." + key + " must be a non-negative exact integer",
        )
      } else {
        d.to_int64()
      }
    Some(String(s)) =>
      match parse_uint64_decimal_str(s) {
        Some(v) => v
        None =>
          raise ComponentError::ComponentMalformed(
            what + "." + key + " must be a non-negative decimal integer",
          )
      }
    _ =>
      raise ComponentError::ComponentMalformed(
        what + "." + key + " must be an integer",
      )
  }
}

///|
fn require_keys(
  fields : Map[String, Json],
  required : Array[String],
  optional : Array[String],
  what : String,
) -> Unit raise ComponentError {
  for key in required {
    if !fields.contains(key) {
      raise ComponentError::ComponentMalformed(
        what + " is missing field '" + key + "'",
      )
    }
  }
  for key in fields.keys() {
    if !required.contains(key) && !optional.contains(key) {
      raise ComponentError::ComponentMalformed(
        what + " has unknown field '" + key + "'",
      )
    }
  }
}

///|
fn reject_control(value : String, what : String) -> Unit raise ComponentError {
  for i in 0..<value.length() {
    let c = value[i].to_int()
    if c < 0x20 || c == 0x7F {
      raise ComponentError::ComponentMalformed(
        what + " contains a control character",
      )
    }
  }
}

///|
/// JSON 字符串转义（UTF-8 字节安全，避免截断代理对）。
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
