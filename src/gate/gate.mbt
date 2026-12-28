///|
/// CI 版本与证明门禁（远期规划 §6.2）。
///
/// 门禁消费一份显式的 `proof-gate-policy-v1` 与一份 Coverage/Bound Proof。
/// 它先调用证明包里的独立检查器（不是证明生成器），再核对证明声明的成本
/// 规则、规则集、Profile、ABI 与插桩策略是否等于策略文件要求的值。
///
/// 只有检查结果为 `verified` 且全部身份一致时才输出 `admitted`。未知格式、
/// 反例、资源不足和畸形输入都不构成准入；策略文件本身也不参与证明。
///
/// 该包不解析 Wasm、不重算证明，也不扩大证明包的信任边界。

///|
pub const GATE_POLICY_SCHEMA_VERSION : String = "proof-gate-policy-v1"

///|
pub const GATE_REPORT_SCHEMA_VERSION : String = "proof-gate-report-v1"

///|
pub const GATE_MAX_POLICY_BYTES : Int32 = 65536

///|
pub const GATE_MAX_FIELD_BYTES : Int32 = 8192

///|
pub const GATE_MAX_FORMATS : Int32 = 16

///|
/// 策略解析错误。
pub(all) suberror GateError {
  /// 策略不是合法 JSON、字段缺失或语义非法
  GateMalformed(String)
  /// 策略 schema、命题或证明格式不被支持
  GateUnsupported(String)
  /// 策略超过输入上限
  GateResourceLimit(String)
}

///|
/// `proof-gate-policy-v1`：CI 要求证明必须满足的身份。
pub(all) struct GatePolicy {
  /// 证明命题：`coverage` 或 `bound`
  proposition : String
  /// 可接受的证明格式列表
  accepted_formats : Array[String]
  /// 成本模型 ID
  cost_model_id : String
  /// 成本表短指纹
  rule_id : String
  /// 成本表完整摘要
  rule_sha256 : String
  /// 规则集摘要
  ruleset_sha256 : String
  /// 支持特性 Profile 版本
  support_profile : String
  /// 支持特性 Profile 摘要
  support_profile_sha256 : String
  /// ABI 版本
  abi_version : String
  /// ABI 摘要
  abi_sha256 : String
  /// 强制策略；仅 Coverage 证明声明
  enforcement : String?
  /// 检查策略；仅 Coverage 证明声明
  metering_policy : String?
  /// 发射模式；仅 Coverage 证明声明
  emit : String?
  /// 策略文件自身的字节摘要
  policy_sha256 : String
}

///|
/// 一条门禁检查项。
pub(all) struct GateCheck {
  /// 稳定检查码
  id : String
  /// `pass` 或 `fail`
  status : String
  /// 说明
  detail : String
}

///|
/// 一项身份不一致。
pub(all) struct GateMismatch {
  /// 字段名
  field : String
  /// 策略要求值
  expected : String
  /// 证明声明值
  actual : String
}

///|
/// 报告里回显的证明制品身份。
pub(all) struct GateArtifact {
  /// 成本模型 ID
  cost_model_id : String
  /// 成本表短指纹
  rule_id : String
  /// 成本表完整摘要
  rule_sha256 : String
  /// 规则集摘要
  ruleset_sha256 : String
  /// 支持特性 Profile 版本
  support_profile : String
  /// 支持特性 Profile 摘要
  support_profile_sha256 : String
  /// ABI 版本
  abi_version : String
  /// ABI 摘要
  abi_sha256 : String
  /// 强制策略；Bound 证明为 `None`
  enforcement : String?
  /// 检查策略；Bound 证明为 `None`
  metering_policy : String?
  /// 发射模式；Bound 证明为 `None`
  emit : String?
}

///|
/// `proof-gate-report-v1`：一次准入决定及其证据。
pub(all) struct GateReport {
  /// 证明命题
  proposition : String
  /// `admitted` 或 `rejected`
  decision : String
  /// 证明对象声明摘要；解析失败时为 `None`
  proof_sha256 : String?
  /// 证明格式；解析失败时为 `None`
  format : String?
  /// 独立检查结果或解析失败类别
  check_result : String
  /// 策略文件字节摘要
  policy_sha256 : String
  /// 证明声明的制品身份；解析失败时为 `None`
  artifact : GateArtifact?
  /// 检查项
  checks : Array[GateCheck]
  /// 独立检查器已通过的检查项；解析失败时为空
  proof_checks : Array[String]
  /// 独立检查器的解析器、整数运算与宿主假设
  assumptions : @proof.ProofAssumptions
  /// 身份不一致
  mismatches : Array[GateMismatch]
}

///|
/// 内部解析结果。
priv enum ParsedCoverage {
  CoverageOk(@proof.CoverageProof)
  CoverageErr(String, String)
}

///|
priv enum ParsedBound {
  BoundOk(@proof.BoundProof)
  BoundErr(String, String)
}

///|
/// 解析并严格校验策略文件。`policy_sha256` 由原始文本字节计算。
pub fn parse_gate_policy(text : String) -> GatePolicy raise GateError {
  let raw = @utf8.encode(text)
  if raw.length() > GATE_MAX_POLICY_BYTES {
    raise GateError::GateResourceLimit(
      "policy exceeds " + GATE_MAX_POLICY_BYTES.to_string() + " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise GateError::GateMalformed("policy is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise GateError::GateMalformed("policy must be a JSON object")
  }
  require_keys(
    top,
    ["schema_version", "proposition", "accepted_formats", "required_identities"],
    "policy",
  )
  let schema_version = require_string(top, "schema_version", "policy")
  if schema_version != GATE_POLICY_SCHEMA_VERSION {
    raise GateError::GateUnsupported(
      "unsupported policy schema '" + schema_version + "'",
    )
  }
  let proposition = require_string(top, "proposition", "policy")
  if proposition != "coverage" && proposition != "bound" {
    raise GateError::GateUnsupported(
      "unsupported proof proposition '" + proposition + "'",
    )
  }
  let formats = parse_formats(require_array(top, "accepted_formats", "policy"))
  let identities = match top.get("required_identities") {
    Some(Object(fields)) => fields
    _ =>
      raise GateError::GateMalformed(
        "policy.required_identities must be an object",
      )
  }
  let common = [
    "cost_model_id", "rule_id", "rule_sha256", "ruleset_sha256", "support_profile",
    "support_profile_sha256", "abi_version", "abi_sha256",
  ]
  let expected = common
  if proposition == "coverage" {
    expected.push("enforcement")
    expected.push("policy")
    expected.push("emit")
  }
  require_keys(identities, expected, "policy.required_identities")
  let cost_model_id = require_string(
    identities, "cost_model_id", "required_identities",
  )
  let rule_id = require_hex(identities, "rule_id", "required_identities", 16)
  let rule_sha256 = require_hex(
    identities, "rule_sha256", "required_identities", 64,
  )
  let ruleset_sha256 = require_hex(
    identities, "ruleset_sha256", "required_identities", 64,
  )
  let support_profile = require_string(
    identities, "support_profile", "required_identities",
  )
  let support_profile_sha256 = require_hex(
    identities, "support_profile_sha256", "required_identities", 64,
  )
  let abi_version = require_string(
    identities, "abi_version", "required_identities",
  )
  let abi_sha256 = require_hex(
    identities, "abi_sha256", "required_identities", 64,
  )
  let enforcement = if proposition == "coverage" {
    let value = require_string(identities, "enforcement", "required_identities")
    if value != "strict" && value != "bounded_lazy" {
      raise GateError::GateUnsupported(
        "unsupported enforcement '" + value + "'",
      )
    }
    Some(value)
  } else {
    None
  }
  let metering_policy = if proposition == "coverage" {
    let value = require_string(identities, "policy", "required_identities")
    if value != "eager" && value != "lazy" {
      raise GateError::GateUnsupported("unsupported policy '" + value + "'")
    }
    Some(value)
  } else {
    None
  }
  let emit = if proposition == "coverage" {
    let value = require_string(identities, "emit", "required_identities")
    if value != "inline" && value != "call" {
      raise GateError::GateUnsupported("unsupported emit '" + value + "'")
    }
    Some(value)
  } else {
    None
  }
  match (enforcement, metering_policy) {
    (Some("strict"), Some("eager"))
    | (Some("bounded_lazy"), Some("lazy"))
    | (None, None) => ()
    (Some(e), Some(p)) =>
      raise GateError::GateMalformed(
        "incompatible (enforcement, policy) pair: (" + e + ", " + p + ")",
      )
    _ => raise GateError::GateMalformed("incomplete enforcement/policy pair")
  }
  {
    proposition,
    accepted_formats: formats,
    cost_model_id,
    rule_id,
    rule_sha256,
    ruleset_sha256,
    support_profile,
    support_profile_sha256,
    abi_version,
    abi_sha256,
    enforcement,
    metering_policy,
    emit,
    policy_sha256: @cert.sha256_hex(raw),
  }
}

///|
/// 对一份证明执行策略准入。Coverage 需要插桩模块；Bound 不需要。
pub fn evaluate(
  policy_text : String,
  proof_text : String,
  original : Bytes,
  metered : Bytes?,
) -> GateReport raise GateError {
  let policy = parse_gate_policy(policy_text)
  if policy.proposition == "coverage" {
    match metered {
      Some(m) => coverage_report(policy, proof_text, original, m)
      None =>
        raise GateError::GateMalformed(
          "a coverage gate requires the metered module",
        )
    }
  } else {
    bound_report(policy, proof_text, original)
  }
}

///|
fn coverage_report(
  policy : GatePolicy,
  proof_text : String,
  original : Bytes,
  metered : Bytes,
) -> GateReport {
  let parsed = try CoverageOk(@proof.parse_coverage_proof(proof_text)) catch {
    @proof.ProofError::ProofUnsupported(msg) =>
      CoverageErr("unknown-format", msg)
    @proof.ProofError::ProofResourceLimit(msg) =>
      CoverageErr("resource-limit", msg)
    @proof.ProofError::ProofMalformed(msg) => CoverageErr("malformed", msg)
  } noraise {
    p => p
  }
  match parsed {
    CoverageErr(result, message) =>
      parse_failure_report(policy, result, message)
    CoverageOk(proof) => {
      let format = @proof.COVERAGE_PROOF_FORMAT
      let checks : Array[GateCheck] = []
      let format_ok = formats_contain(policy.accepted_formats, format)
      checks.push({
        id: "PG-401",
        status: if format_ok {
          "pass"
        } else {
          "fail"
        },
        detail: if format_ok {
          "proof format " + format + " is accepted by the policy"
        } else {
          "proof format " + format + " is not accepted by the policy"
        },
      })
      let check = @proof.check_coverage(proof, original, metered)
      checks.push({
        id: "PG-402",
        status: if check.result == "verified" {
          "pass"
        } else {
          "fail"
        },
        detail: if check.result == "verified" {
          "independent checker verified the coverage proposition"
        } else {
          "independent checker returned " +
          check.result +
          ": " +
          check.code +
          " " +
          check.message
        },
      })
      let mismatches = coverage_mismatches(policy, proof)
      checks.push({
        id: "PG-403",
        status: if mismatches.length() == 0 {
          "pass"
        } else {
          "fail"
        },
        detail: if mismatches.length() == 0 {
          "proof identities match the policy"
        } else {
          mismatches.length().to_string() + " identity field(s) differ"
        },
      })
      {
        proposition: "coverage",
        decision: decision_of(checks),
        proof_sha256: Some(check.proof_sha256),
        format: Some(format),
        check_result: check.result,
        policy_sha256: policy.policy_sha256,
        artifact: Some({
          cost_model_id: proof.artifact.cost_model_id,
          rule_id: proof.artifact.rule_id,
          rule_sha256: proof.artifact.rule_sha256,
          ruleset_sha256: proof.artifact.ruleset_sha256,
          support_profile: proof.artifact.support_profile,
          support_profile_sha256: proof.artifact.support_profile_sha256,
          abi_version: proof.artifact.abi_version,
          abi_sha256: proof.artifact.abi_sha256,
          enforcement: Some(proof.artifact.enforcement),
          metering_policy: Some(proof.artifact.policy),
          emit: Some(proof.artifact.emit),
        }),
        checks,
        proof_checks: check.checks,
        assumptions: @proof.coverage_assumptions(),
        mismatches,
      }
    }
  }
}

///|
fn bound_report(
  policy : GatePolicy,
  proof_text : String,
  original : Bytes,
) -> GateReport {
  let parsed = try BoundOk(@proof.parse_bound_proof(proof_text)) catch {
    @proof.ProofError::ProofUnsupported(msg) => BoundErr("unknown-format", msg)
    @proof.ProofError::ProofResourceLimit(msg) =>
      BoundErr("resource-limit", msg)
    @proof.ProofError::ProofMalformed(msg) => BoundErr("malformed", msg)
  } noraise {
    p => p
  }
  match parsed {
    BoundErr(result, message) => parse_failure_report(policy, result, message)
    BoundOk(proof) => {
      let format = @proof.BOUND_PROOF_FORMAT
      let checks : Array[GateCheck] = []
      let format_ok = formats_contain(policy.accepted_formats, format)
      checks.push({
        id: "PG-401",
        status: if format_ok {
          "pass"
        } else {
          "fail"
        },
        detail: if format_ok {
          "proof format " + format + " is accepted by the policy"
        } else {
          "proof format " + format + " is not accepted by the policy"
        },
      })
      let check = @proof.check_bound(proof, original)
      checks.push({
        id: "PG-402",
        status: if check.result == "verified" {
          "pass"
        } else {
          "fail"
        },
        detail: if check.result == "verified" {
          "independent checker verified the bound proposition"
        } else {
          "independent checker returned " +
          check.result +
          ": " +
          check.code +
          " " +
          check.message
        },
      })
      let mismatches = bound_mismatches(policy, proof)
      checks.push({
        id: "PG-403",
        status: if mismatches.length() == 0 {
          "pass"
        } else {
          "fail"
        },
        detail: if mismatches.length() == 0 {
          "proof identities match the policy"
        } else {
          mismatches.length().to_string() + " identity field(s) differ"
        },
      })
      {
        proposition: "bound",
        decision: decision_of(checks),
        proof_sha256: Some(check.proof_sha256),
        format: Some(format),
        check_result: check.result,
        policy_sha256: policy.policy_sha256,
        artifact: Some({
          cost_model_id: proof.artifact.cost_model_id,
          rule_id: proof.artifact.rule_id,
          rule_sha256: proof.artifact.rule_sha256,
          ruleset_sha256: proof.artifact.ruleset_sha256,
          support_profile: proof.artifact.support_profile,
          support_profile_sha256: proof.artifact.support_profile_sha256,
          abi_version: proof.artifact.abi_version,
          abi_sha256: proof.artifact.abi_sha256,
          enforcement: None,
          metering_policy: None,
          emit: None,
        }),
        checks,
        proof_checks: check.checks,
        assumptions: @proof.bound_assumptions(),
        mismatches,
      }
    }
  }
}

///|
fn parse_failure_report(
  policy : GatePolicy,
  result : String,
  message : String,
) -> GateReport {
  let checks : Array[GateCheck] = []
  checks.push({ id: "PG-401", status: "fail", detail: message, })
  let assumptions = if policy.proposition == "coverage" {
    @proof.coverage_assumptions()
  } else {
    @proof.bound_assumptions()
  }
  {
    proposition: policy.proposition,
    decision: "rejected",
    proof_sha256: None,
    format: None,
    check_result: result,
    policy_sha256: policy.policy_sha256,
    artifact: None,
    checks,
    proof_checks: [],
    assumptions,
    mismatches: [],
  }
}

///|
fn decision_of(checks : Array[GateCheck]) -> String {
  for check in checks {
    if check.status != "pass" {
      return "rejected"
    }
  }
  "admitted"
}

///|
fn coverage_mismatches(
  policy : GatePolicy,
  proof : @proof.CoverageProof,
) -> Array[GateMismatch] {
  let out : Array[GateMismatch] = []
  push_if_different(
    out,
    "cost_model_id",
    policy.cost_model_id,
    proof.artifact.cost_model_id,
  )
  push_if_different(out, "rule_id", policy.rule_id, proof.artifact.rule_id)
  push_if_different(
    out,
    "rule_sha256",
    policy.rule_sha256,
    proof.artifact.rule_sha256,
  )
  push_if_different(
    out,
    "ruleset_sha256",
    policy.ruleset_sha256,
    proof.artifact.ruleset_sha256,
  )
  push_if_different(
    out,
    "support_profile",
    policy.support_profile,
    proof.artifact.support_profile,
  )
  push_if_different(
    out,
    "support_profile_sha256",
    policy.support_profile_sha256,
    proof.artifact.support_profile_sha256,
  )
  push_if_different(
    out,
    "abi_version",
    policy.abi_version,
    proof.artifact.abi_version,
  )
  push_if_different(
    out,
    "abi_sha256",
    policy.abi_sha256,
    proof.artifact.abi_sha256,
  )
  push_if_different(
    out,
    "enforcement",
    policy.enforcement.unwrap_or(""),
    proof.artifact.enforcement,
  )
  push_if_different(
    out,
    "policy",
    policy.metering_policy.unwrap_or(""),
    proof.artifact.policy,
  )
  push_if_different(out, "emit", policy.emit.unwrap_or(""), proof.artifact.emit)
  out
}

///|
fn bound_mismatches(
  policy : GatePolicy,
  proof : @proof.BoundProof,
) -> Array[GateMismatch] {
  let out : Array[GateMismatch] = []
  push_if_different(
    out,
    "cost_model_id",
    policy.cost_model_id,
    proof.artifact.cost_model_id,
  )
  push_if_different(out, "rule_id", policy.rule_id, proof.artifact.rule_id)
  push_if_different(
    out,
    "rule_sha256",
    policy.rule_sha256,
    proof.artifact.rule_sha256,
  )
  push_if_different(
    out,
    "ruleset_sha256",
    policy.ruleset_sha256,
    proof.artifact.ruleset_sha256,
  )
  push_if_different(
    out,
    "support_profile",
    policy.support_profile,
    proof.artifact.support_profile,
  )
  push_if_different(
    out,
    "support_profile_sha256",
    policy.support_profile_sha256,
    proof.artifact.support_profile_sha256,
  )
  push_if_different(
    out,
    "abi_version",
    policy.abi_version,
    proof.artifact.abi_version,
  )
  push_if_different(
    out,
    "abi_sha256",
    policy.abi_sha256,
    proof.artifact.abi_sha256,
  )
  out
}

///|
fn push_if_different(
  out : Array[GateMismatch],
  field : String,
  expected : String,
  actual : String,
) -> Unit {
  if expected != actual {
    out.push({ field, expected, actual, })
  }
}

///|
fn formats_contain(formats : Array[String], value : String) -> Bool {
  for item in formats {
    if item == value {
      return true
    }
  }
  false
}

///|
fn parse_formats(items : Array[Json]) -> Array[String] raise GateError {
  if items.length() == 0 {
    raise GateError::GateMalformed("policy.accepted_formats must not be empty")
  }
  if items.length() > GATE_MAX_FORMATS {
    raise GateError::GateResourceLimit(
      "policy.accepted_formats exceeds " +
      GATE_MAX_FORMATS.to_string() +
      " items",
    )
  }
  let formats : Array[String] = []
  for item in items {
    let value = match item {
      String(value) =>
        if value.length() == 0 {
          raise GateError::GateMalformed(
            "policy.accepted_formats entries must not be empty",
          )
        } else if @utf8.encode(value).length() > GATE_MAX_FIELD_BYTES {
          raise GateError::GateResourceLimit(
            "policy.accepted_formats entry is too long",
          )
        } else {
          reject_control(value, "policy.accepted_formats")
          value
        }
      _ =>
        raise GateError::GateMalformed(
          "policy.accepted_formats entries must be strings",
        )
    }
    if formats_contain(formats, value) {
      raise GateError::GateMalformed(
        "policy.accepted_formats contains duplicate '" + value + "'",
      )
    }
    formats.push(value)
  }
  formats
}

///|
/// 规范 JSON 编码。
pub fn GateReport::to_json(self : GateReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": " + json_q(GATE_REPORT_SCHEMA_VERSION) + ",\n",
  )
  b.write_string("  \"proposition\": " + json_q(self.proposition) + ",\n")
  b.write_string("  \"decision\": " + json_q(self.decision) + ",\n")
  b.write_string(
    "  \"proof_sha256\": " + string_or_null(self.proof_sha256) + ",\n",
  )
  b.write_string("  \"format\": " + string_or_null(self.format) + ",\n")
  b.write_string("  \"check_result\": " + json_q(self.check_result) + ",\n")
  b.write_string("  \"policy_sha256\": " + json_q(self.policy_sha256) + ",\n")
  b.write_string("  \"artifact\": ")
  match self.artifact {
    Some(artifact) => {
      b.write_string("{\n")
      b.write_string(
        "    \"cost_model_id\": " + json_q(artifact.cost_model_id) + ",\n",
      )
      b.write_string("    \"rule_id\": " + json_q(artifact.rule_id) + ",\n")
      b.write_string(
        "    \"rule_sha256\": " + json_q(artifact.rule_sha256) + ",\n",
      )
      b.write_string(
        "    \"ruleset_sha256\": " + json_q(artifact.ruleset_sha256) + ",\n",
      )
      b.write_string(
        "    \"support_profile\": " + json_q(artifact.support_profile) + ",\n",
      )
      b.write_string(
        "    \"support_profile_sha256\": " +
        json_q(artifact.support_profile_sha256) +
        ",\n",
      )
      b.write_string(
        "    \"abi_version\": " + json_q(artifact.abi_version) + ",\n",
      )
      b.write_string(
        "    \"abi_sha256\": " + json_q(artifact.abi_sha256) + ",\n",
      )
      b.write_string(
        "    \"enforcement\": " + string_or_null(artifact.enforcement) + ",\n",
      )
      b.write_string(
        "    \"policy\": " + string_or_null(artifact.metering_policy) + ",\n",
      )
      b.write_string("    \"emit\": " + string_or_null(artifact.emit) + "\n")
      b.write_string("  },\n")
    }
    None => b.write_string("null,\n")
  }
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
  b.write_string("],\n")
  b.write_string("  \"proof_checks\": [")
  let mut p = 0
  for id in self.proof_checks {
    if p > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(id))
    p = p + 1
  }
  b.write_string("],\n")
  b.write_string("  \"assumptions\": " + self.assumptions.to_json() + ",\n")
  b.write_string("  \"mismatches\": [")
  i = 0
  for mismatch in self.mismatches {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"field\": " + json_q(mismatch.field))
    b.write_string(", \"expected\": " + json_q(mismatch.expected))
    b.write_string(", \"actual\": " + json_q(mismatch.actual) + " }")
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("]\n")
  b.write_string("}")
  b.to_string()
}

///|
fn string_or_null(value : String?) -> String {
  match value {
    Some(value) => json_q(value)
    None => "null"
  }
}

///|
fn json_q(s : String) -> String {
  let b = StringBuilder()
  b.write_char('"')
  for i in 0..<s.length() {
    let c = s[i]
    match c.to_int() {
      0x22 => b.write_string("\\\"")
      0x5C => b.write_string("\\\\")
      0x0A => b.write_string("\\n")
      0x0D => b.write_string("\\r")
      0x09 => b.write_string("\\t")
      _ => b.write_char(c.to_int().unsafe_to_char())
    }
  }
  b.write_char('"')
  b.to_string()
}

///|
fn require_keys(
  fields : Map[String, Json],
  expected : Array[String],
  what : String,
) -> Unit raise GateError {
  if fields.length() != expected.length() {
    raise GateError::GateMalformed(
      what +
      " must have exactly " +
      expected.length().to_string() +
      " fields, got " +
      fields.length().to_string(),
    )
  }
  for key in expected {
    if !fields.contains(key) {
      raise GateError::GateMalformed(what + " is missing field '" + key + "'")
    }
  }
}

///|
fn require_array(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Array[Json] raise GateError {
  match fields.get(key) {
    Some(Array(items)) => items
    _ => raise GateError::GateMalformed(what + "." + key + " must be an array")
  }
}

///|
fn require_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise GateError {
  match fields.get(key) {
    Some(String(value)) =>
      if value.length() == 0 {
        raise GateError::GateMalformed(what + "." + key + " must not be empty")
      } else if @utf8.encode(value).length() > GATE_MAX_FIELD_BYTES {
        raise GateError::GateResourceLimit(
          what +
          "." +
          key +
          " exceeds " +
          GATE_MAX_FIELD_BYTES.to_string() +
          " bytes",
        )
      } else {
        reject_control(value, what + "." + key)
        value
      }
    _ => raise GateError::GateMalformed(what + "." + key + " must be a string")
  }
}

///|
fn require_hex(
  fields : Map[String, Json],
  key : String,
  what : String,
  width : Int32,
) -> String raise GateError {
  let value = require_string(fields, key, what)
  if value.length() != width {
    raise GateError::GateMalformed(
      what +
      "." +
      key +
      " must be " +
      width.to_string() +
      " lowercase hex characters",
    )
  }
  for i in 0..<width {
    let c = value[i].to_int()
    let ok = (c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x66)
    if !ok {
      raise GateError::GateMalformed(
        what +
        "." +
        key +
        " must be " +
        width.to_string() +
        " lowercase hex characters",
      )
    }
  }
  value
}

///|
fn reject_control(value : String, what : String) -> Unit raise GateError {
  for i in 0..<value.length() {
    let c = value[i].to_int()
    if c < 0x20 || c == 0x7F {
      raise GateError::GateMalformed(what + " contains a control character")
    }
  }
}

///|
/// V2 门禁裁决结果（覆盖 `cert-v2`、`bound-v2`、`bound-proof-v2`）。
pub(all) struct GateV2Result {
  admitted : Bool
  proposition : String
  code : String
  detail : String
  checks : Array[String]
}

///|
/// 核验 `cert-v2` 证书身份与原模块摘要是否匹配策略期望。
pub fn evaluate_cert_v2(
  cert_text : String,
  expected_cost_model_id : String,
  expected_rule_sha256 : String,
  expected_abi_sha256 : String,
  expected_policy_sha256 : String,
  expected_orig_sha256 : String,
) -> GateV2Result {
  let checks : Array[String] = []
  let cert = try @cert.parse_certificate_v2_strict(cert_text) catch {
    _ =>
      return {
        admitted: false,
        proposition: "cert-v2",
        code: "PGV2-101",
        detail: "cert-v2 failed strict parsing",
        checks,
      }
  } noraise {
    v => v
  }
  checks.push("PGV2-101")
  if cert.schema_version != @cert.CERT_V2_SCHEMA_VERSION {
    return {
      admitted: false,
      proposition: "cert-v2",
      code: "PGV2-102",
      detail: "unsupported cert-v2 schema_version",
      checks,
    }
  }
  checks.push("PGV2-102")
  if cert.cost_model_id != expected_cost_model_id ||
    cert.rule_sha256 != expected_rule_sha256 {
    return {
      admitted: false,
      proposition: "cert-v2",
      code: "PGV2-103",
      detail: "cost model identity mismatch",
      checks,
    }
  }
  checks.push("PGV2-103")
  if cert.abi_sha256 != expected_abi_sha256 ||
    cert.policy_sha256 != expected_policy_sha256 {
    return {
      admitted: false,
      proposition: "cert-v2",
      code: "PGV2-104",
      detail: "abi or policy digest mismatch",
      checks,
    }
  }
  checks.push("PGV2-104")
  if cert.orig_sha256 != expected_orig_sha256 ||
    cert.erased_sha256 != expected_orig_sha256 {
    return {
      admitted: false,
      proposition: "cert-v2",
      code: "PGV2-105",
      detail: "original or erased sha256 mismatch",
      checks,
    }
  }
  checks.push("PGV2-105")
  {
    admitted: true,
    proposition: "cert-v2",
    code: "PGV2-OK",
    detail: "cert-v2 identities admitted",
    checks,
  }
}

///|
/// 核验 `bound-v2` 报告是否 bounded、显式声明 `host_work: "excluded"`、绑定摘要且不超燃料预算。
pub fn evaluate_bound_v2(
  bound_text : String,
  expected_orig_sha256 : String,
  max_fuel : Int64,
) -> GateV2Result {
  let checks : Array[String] = []
  if @utf8.encode(bound_text).length() > 1048576 {
    return {
      admitted: false,
      proposition: "bound-v2",
      code: "PGV2-201",
      detail: "bound-v2 payload exceeds 1 MiB",
      checks,
    }
  }
  let value = try
    @json.parse(
      bound_text,
      reject_duplicate_keys=true,
      preserve_number_repr=true,
    )
  catch {
    _ =>
      return {
        admitted: false,
        proposition: "bound-v2",
        code: "PGV2-201",
        detail: "bound-v2 is not valid JSON",
        checks,
      }
  } noraise {
    v => v
  }
  let top = match value {
    Object(m) => m
    _ =>
      return {
        admitted: false,
        proposition: "bound-v2",
        code: "PGV2-201",
        detail: "bound-v2 must be a JSON object",
        checks,
      }
  }
  checks.push("PGV2-201")
  let schema = match top.get("schema_version") {
    Some(String(s)) => s
    _ => ""
  }
  if schema != "bound-v2" {
    return {
      admitted: false,
      proposition: "bound-v2",
      code: "PGV2-202",
      detail: "unsupported bound-v2 schema_version",
      checks,
    }
  }
  let host_work = match top.get("host_work") {
    Some(String(s)) => s
    _ => ""
  }
  if host_work != "excluded" {
    return {
      admitted: false,
      proposition: "bound-v2",
      code: "PGV2-203",
      detail: "bound-v2 must declare host_work=excluded",
      checks,
    }
  }
  checks.push("PGV2-203")
  let orig = match top.get("orig_sha256") {
    Some(String(s)) => s
    _ => ""
  }
  if orig != expected_orig_sha256 {
    return {
      admitted: false,
      proposition: "bound-v2",
      code: "PGV2-204",
      detail: "bound-v2 orig_sha256 mismatch",
      checks,
    }
  }
  checks.push("PGV2-204")
  let status = match top.get("status") {
    Some(String(s)) => s
    _ => ""
  }
  if status != "bounded" {
    return {
      admitted: false,
      proposition: "bound-v2",
      code: "PGV2-205",
      detail: "bound-v2 status is not bounded",
      checks,
    }
  }
  let fuel_upper = match top.get("fuel_upper") {
    Some(Number(d, repr~)) =>
      match repr {
        Some(s) => gate_parse_nonneg_i64(s)
        None =>
          if d.is_nan() ||
            d < 0.0 ||
            d > 9007199254740991.0 ||
            d.to_int64().to_double() != d {
            None
          } else {
            Some(d.to_int64())
          }
      }
    _ => None
  }
  match fuel_upper {
    Some(u) =>
      if u > max_fuel {
        return {
          admitted: false,
          proposition: "bound-v2",
          code: "PGV2-206",
          detail: "fuel_upper exceeds max_fuel",
          checks,
        }
      }
    None =>
      return {
        admitted: false,
        proposition: "bound-v2",
        code: "PGV2-206",
        detail: "fuel_upper missing or invalid",
        checks,
      }
  }
  checks.push("PGV2-206")
  {
    admitted: true,
    proposition: "bound-v2",
    code: "PGV2-OK",
    detail: "bound-v2 admitted",
    checks,
  }
}

///|
fn gate_parse_nonneg_i64(text : String) -> Int64? {
  if text.length() == 0 {
    return None
  }
  let mut v : Int64 = 0L
  for i in 0..<text.length() {
    let c = text[i].to_int()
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
/// 独立核验一份 `bound-proof-v2` 证明对象。
pub fn evaluate_bound_proof_v2(
  proof_text : String,
  original : Bytes,
) -> GateV2Result {
  let proof = try @proof.parse_bound_proof_v2(proof_text) catch {
    _ =>
      return {
        admitted: false,
        proposition: "bound-proof-v2",
        code: "PGV2-301",
        detail: "bound-proof-v2 failed parsing",
        checks: [],
      }
  } noraise {
    v => v
  }
  let check = @proof.verify_bound_proof_v2(original, proof)
  if check.ok && check.result == "verified" {
    {
      admitted: true,
      proposition: "bound-proof-v2",
      code: "PGV2-OK",
      detail: "bound-proof-v2 verified",
      checks: check.checks,
    }
  } else {
    {
      admitted: false,
      proposition: "bound-proof-v2",
      code: check.code,
      detail: check.message,
      checks: check.checks,
    }
  }
}
