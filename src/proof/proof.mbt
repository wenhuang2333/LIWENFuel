///|
/// Proof-Carrying Metering 原型：Coverage Proof v1。
///
/// 证明对象只回答一个问题：给定原始模块、插桩模块、Cost Model 与
/// Feature Profile，检查器能否从实际字节重建覆盖见证，并确认插桩模块里
/// 每条应收费的指令都在执行前被计费。
///
/// 本包不依赖 `plan` 或 `instrument`：生成通过 `verify` 的扫描路径重算，
/// 检查使用本包的第二扫描器（`second_coverage.mbt`）。解码器、成本表、
/// 验证器、两套扫描器、第二解码器、第二成本表和第二编码器都登记在
/// `checker.shared_tcb` 中。

///|
/// 证明对象的 schema 版本。
pub const PROOF_SCHEMA_VERSION : String = "liwenfuel-proof-v1"

///|
/// 覆盖证明的格式版本，同时也是分析规则标识。
pub const COVERAGE_PROOF_FORMAT : String = "coverage-v1"

///|
/// 证明文件上限（字节）。
pub const PROOF_MAX_BYTES : Int32 = 1048576

///|
/// 单份证明允许的函数见证上限。
pub const PROOF_MAX_FUNCTIONS : Int32 = 10000

///|
/// 证明对象绑定的制品与规则身份。
pub(all) struct ProofArtifact {
  /// 成本模型 ID
  cost_model_id : String
  /// 成本表短指纹
  rule_id : String
  /// 成本表完整摘要
  rule_sha256 : String
  /// 整套规则集摘要
  ruleset_sha256 : String
  /// 支持特性 Profile 版本
  support_profile : String
  /// 支持特性 Profile 摘要
  support_profile_sha256 : String
  /// ABI 版本
  abi_version : String
  /// ABI 语义摘要
  abi_sha256 : String
  /// 强制策略
  enforcement : String
  /// 检查策略
  policy : String
  /// 发射模式
  emit : String
  /// 原模块字节摘要
  original_sha256 : String
  /// 插桩模块字节摘要
  metered_sha256 : String
  /// 擦除后模块摘要
  erased_sha256 : String
}

///|
/// 一个函数的覆盖见证。
pub(all) struct ProofFunction {
  /// 原函数索引
  func : Int32
  /// 擦除后指令条数
  erased_instructions : Int32
  /// 分段数
  segments : Int32
  /// 扣费记录数
  charges : Int32
  /// 扣费总额
  charge_total : Int64
  /// 最大分段成本
  max_segment_cost : Int32
  /// 动态辅助调用数
  dynamic_calls : Int32
  /// 动态成本指令数
  dynamic_sites : Int32
  /// 分段见证摘要
  segments_sha256 : String
  /// 扣费见证摘要
  charges_sha256 : String
  /// 动态调用与动态指令的见证摘要
  dynamic_sha256 : String
}

///|
/// Coverage Proof v1。
pub(all) struct CoverageProof {
  /// 制品与规则身份
  artifact : ProofArtifact
  /// 逐函数覆盖见证
  functions : Array[ProofFunction]
  /// 总计量点数
  charge_points : Int32
  /// 最大分段成本
  max_segment_cost : Int32
  /// 分析规则标识
  analysis_rule : String
  /// 共享可信计算基声明
  shared_tcb : Array[String]
  /// 检查器的解析器、整数运算与宿主假设
  assumptions : ProofAssumptions
  /// 证明对象自身摘要（不含本字段的规范编码）
  proof_sha256 : String
}

///|
/// 证明解析与格式错误。
pub(all) suberror ProofError {
  /// 证明格式或命题不被本检查器支持（未证明，不是反例）
  ProofUnsupported(String)
  /// 证明对象畸形（缺字段、类型错误、未知字段、非法十六进制）
  ProofMalformed(String)
  /// 超出检查器资源上限（未证明，不是反例）
  ProofResourceLimit(String)
}

///|
/// 生成证明时无法形成有效命题。
pub(all) suberror ProveError {
  ProveError(String)
}

///|
/// 检查结果类别与定位。
pub(all) struct ProofCheck {
  /// `verified` / `counterexample`
  result : String
  /// 反例码；`verified` 时为空
  code : String
  /// 反例所在函数；无关时为 -1
  func : Int32
  /// 说明；`verified` 时为空
  message : String
  /// 证明对象声明摘要
  proof_sha256 : String
  /// 原模块字节摘要
  original_sha256 : String
  /// 插桩模块字节摘要
  metered_sha256 : String
  /// 擦除模块摘要
  erased_sha256 : String
  /// 已通过的检查项
  checks : Array[String]
}

///|
/// 解析并严格校验一份 Coverage Proof。
pub fn parse_coverage_proof(text : String) -> CoverageProof raise ProofError {
  if @utf8.encode(text).length() > PROOF_MAX_BYTES {
    raise ProofError::ProofResourceLimit(
      "proof exceeds " + PROOF_MAX_BYTES.to_string() + " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise ProofError::ProofMalformed("proof is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise ProofError::ProofMalformed("proof must be a JSON object")
  }
  require_keys(
    top,
    [
      "schema_version", "proposition", "format", "artifact", "witness", "checker",
      "proof_sha256",
    ],
    "proof",
  )
  let schema = require_string(top, "schema_version", "proof")
  if schema != PROOF_SCHEMA_VERSION {
    raise ProofError::ProofUnsupported("unsupported proof schema: " + schema)
  }
  let proposition = require_string(top, "proposition", "proof")
  if proposition != "coverage" {
    raise ProofError::ProofUnsupported(
      "unsupported proof proposition: " + proposition,
    )
  }
  let format = require_string(top, "format", "proof")
  if format != COVERAGE_PROOF_FORMAT {
    raise ProofError::ProofUnsupported("unsupported proof format: " + format)
  }
  let artifact = parse_artifact(require_object(top, "artifact", "proof"))
  let witness = require_object(top, "witness", "proof")
  require_keys(
    witness,
    ["functions", "charge_points", "max_segment_cost"],
    "witness",
  )
  let function_items = require_array(witness, "functions", "witness")
  if function_items.length() > PROOF_MAX_FUNCTIONS {
    raise ProofError::ProofResourceLimit(
      "proof has " +
      function_items.length().to_string() +
      " function witnesses; limit is " +
      PROOF_MAX_FUNCTIONS.to_string(),
    )
  }
  let functions : Array[ProofFunction] = []
  let mut i = 0
  while i < function_items.length() {
    let item = match function_items[i] {
      Object(fields) => fields
      _ =>
        raise ProofError::ProofMalformed(
          "witness.functions entry is not an object",
        )
    }
    require_keys(
      item,
      [
        "func", "erased_instructions", "segments", "charges", "charge_total", "max_segment_cost",
        "dynamic_calls", "dynamic_sites", "segments_sha256", "charges_sha256", "dynamic_sha256",
      ],
      "witness.functions entry",
    )
    let func = require_int(item, "func", "witness.functions entry")
    if func != i {
      raise ProofError::ProofMalformed(
        "witness.functions must be ordered by function index; expected " +
        i.to_string() +
        ", got " +
        func.to_string(),
      )
    }
    let erased = require_int(
      item, "erased_instructions", "witness.functions entry",
    )
    let segments = require_int(item, "segments", "witness.functions entry")
    let charges = require_int(item, "charges", "witness.functions entry")
    let total = require_i64(item, "charge_total", "witness.functions entry")
    let max_seg = require_int(
      item, "max_segment_cost", "witness.functions entry",
    )
    let dyn_calls = require_int(
      item, "dynamic_calls", "witness.functions entry",
    )
    let dyn_sites = require_int(
      item, "dynamic_sites", "witness.functions entry",
    )
    let seg_sha = require_hex64(
      item, "segments_sha256", "witness.functions entry",
    )
    let chg_sha = require_hex64(
      item, "charges_sha256", "witness.functions entry",
    )
    let dyn_sha = require_hex64(
      item, "dynamic_sha256", "witness.functions entry",
    )
    functions.push({
      func,
      erased_instructions: erased,
      segments,
      charges,
      charge_total: total,
      max_segment_cost: max_seg,
      dynamic_calls: dyn_calls,
      dynamic_sites: dyn_sites,
      segments_sha256: seg_sha,
      charges_sha256: chg_sha,
      dynamic_sha256: dyn_sha,
    })
    i = i + 1
  }
  let checker = require_object(top, "checker", "proof")
  require_keys(
    checker,
    ["analysis_rule", "shared_tcb", "assumptions"],
    "checker",
  )
  let analysis_rule = require_string(checker, "analysis_rule", "checker")
  if analysis_rule != COVERAGE_PROOF_FORMAT {
    raise ProofError::ProofUnsupported(
      "unsupported analysis rule: " + analysis_rule,
    )
  }
  let tcb_items = require_array(checker, "shared_tcb", "checker")
  if tcb_items.length() == 0 {
    raise ProofError::ProofMalformed("checker.shared_tcb must not be empty")
  }
  let shared_tcb : Array[String] = []
  for item in tcb_items {
    match item {
      String(s) =>
        if s == "" {
          raise ProofError::ProofMalformed(
            "checker.shared_tcb contains an empty entry",
          )
        } else {
          shared_tcb.push(s)
        }
      _ =>
        raise ProofError::ProofMalformed(
          "checker.shared_tcb must contain strings",
        )
    }
  }
  let expected_tcb = [
    "wasm-decoder", "cost-v1", "verify", "verify-scan", "second-decode-v1", "second-cost-v1",
    "second-encode-v1", "second-sha256-v1", "second-coverage-v1",
  ]
  if shared_tcb.length() != expected_tcb.length() {
    raise ProofError::ProofMalformed(
      "checker.shared_tcb does not match expected coverage TCB set",
    )
  }
  for i in 0..<expected_tcb.length() {
    if shared_tcb[i] != expected_tcb[i] {
      raise ProofError::ProofMalformed(
        "checker.shared_tcb entry mismatch at index " + i.to_string(),
      )
    }
  }
  let assumptions = parse_proof_assumptions(checker, coverage_assumptions())
  let proof_sha = require_hex64(top, "proof_sha256", "proof")
  {
    artifact,
    functions,
    charge_points: require_int(witness, "charge_points", "witness"),
    max_segment_cost: require_int(witness, "max_segment_cost", "witness"),
    analysis_rule,
    shared_tcb,
    assumptions,
    proof_sha256: proof_sha,
  }
}

///|
/// 解析证明对象里的制品身份。
fn parse_artifact(fields : Map[String, Json]) -> ProofArtifact raise ProofError {
  require_keys(
    fields,
    [
      "cost_model_id", "rule_id", "rule_sha256", "ruleset_sha256", "support_profile",
      "support_profile_sha256", "abi_version", "abi_sha256", "enforcement", "policy",
      "emit", "original_sha256", "metered_sha256", "erased_sha256",
    ],
    "artifact",
  )
  {
    cost_model_id: require_string(fields, "cost_model_id", "artifact"),
    rule_id: require_string(fields, "rule_id", "artifact"),
    rule_sha256: require_hex64(fields, "rule_sha256", "artifact"),
    ruleset_sha256: require_hex64(fields, "ruleset_sha256", "artifact"),
    support_profile: require_string(fields, "support_profile", "artifact"),
    support_profile_sha256: require_hex64(
      fields, "support_profile_sha256", "artifact",
    ),
    abi_version: require_string(fields, "abi_version", "artifact"),
    abi_sha256: require_hex64(fields, "abi_sha256", "artifact"),
    enforcement: require_string(fields, "enforcement", "artifact"),
    policy: require_string(fields, "policy", "artifact"),
    emit: require_string(fields, "emit", "artifact"),
    original_sha256: require_hex64(fields, "original_sha256", "artifact"),
    metered_sha256: require_hex64(fields, "metered_sha256", "artifact"),
    erased_sha256: require_hex64(fields, "erased_sha256", "artifact"),
  }
}

///|
/// 给证明对象封上内容摘要。摘要输入是不含 `proof_sha256` 的规范编码。
pub fn CoverageProof::seal(self : CoverageProof) -> CoverageProof {
  let id = @cert.sha256_hex(@utf8.encode(self.canonical_body()))
  { ..self, proof_sha256: id, }
}

///|
/// 规范编码（不含 `proof_sha256`）。
pub fn CoverageProof::canonical_body(self : CoverageProof) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": " + json_q(PROOF_SCHEMA_VERSION) + ",\n",
  )
  b.write_string("  \"proposition\": \"coverage\",\n")
  b.write_string("  \"format\": " + json_q(COVERAGE_PROOF_FORMAT) + ",\n")
  b.write_string("  \"artifact\": {\n")
  write_artifact(b, self.artifact)
  b.write_string("  },\n")
  b.write_string("  \"witness\": {\n")
  b.write_string("    \"functions\": [")
  let mut i = 0
  for f in self.functions {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n      { \"func\": " + f.func.to_string())
    b.write_string(
      ", \"erased_instructions\": " + f.erased_instructions.to_string(),
    )
    b.write_string(", \"segments\": " + f.segments.to_string())
    b.write_string(", \"charges\": " + f.charges.to_string())
    b.write_string(", \"charge_total\": " + f.charge_total.to_string())
    b.write_string(", \"max_segment_cost\": " + f.max_segment_cost.to_string())
    b.write_string(", \"dynamic_calls\": " + f.dynamic_calls.to_string())
    b.write_string(", \"dynamic_sites\": " + f.dynamic_sites.to_string())
    b.write_string(", \"segments_sha256\": " + json_q(f.segments_sha256))
    b.write_string(", \"charges_sha256\": " + json_q(f.charges_sha256))
    b.write_string(", \"dynamic_sha256\": " + json_q(f.dynamic_sha256) + " }")
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n    ")
  }
  b.write_string("],\n")
  b.write_string(
    "    \"charge_points\": " + self.charge_points.to_string() + ",\n",
  )
  b.write_string(
    "    \"max_segment_cost\": " + self.max_segment_cost.to_string() + "\n",
  )
  b.write_string("  },\n")
  b.write_string("  \"checker\": {\n")
  b.write_string("    \"analysis_rule\": " + json_q(self.analysis_rule) + ",\n")
  b.write_string("    \"shared_tcb\": [")
  let mut t = 0
  for s in self.shared_tcb {
    if t > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(s))
    t = t + 1
  }
  b.write_string("]")
  write_assumptions_block(b, self.assumptions)
  b.write_string("\n  }\n")
  b.write_string("}")
  b.to_string()
}

///|
/// 完整规范编码（含 `proof_sha256`）。
pub fn CoverageProof::to_json(self : CoverageProof) -> String {
  let body = self.canonical_body()
  body[0:body.length() - 2].to_owned() +
  ",\n  \"proof_sha256\": " +
  json_q(self.proof_sha256) +
  "\n}"
}

///|
fn write_artifact(b : StringBuilder, a : ProofArtifact) -> Unit {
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
  b.write_string("    \"abi_version\": " + json_q(a.abi_version) + ",\n")
  b.write_string("    \"abi_sha256\": " + json_q(a.abi_sha256) + ",\n")
  b.write_string("    \"enforcement\": " + json_q(a.enforcement) + ",\n")
  b.write_string("    \"policy\": " + json_q(a.policy) + ",\n")
  b.write_string("    \"emit\": " + json_q(a.emit) + ",\n")
  b.write_string(
    "    \"original_sha256\": " + json_q(a.original_sha256) + ",\n",
  )
  b.write_string("    \"metered_sha256\": " + json_q(a.metered_sha256) + ",\n")
  b.write_string("    \"erased_sha256\": " + json_q(a.erased_sha256) + "\n")
}

///|
/// 从一对原始与插桩模块生成 Coverage Proof。
///
/// 先跑完整验证；验证失败、没有原件绑定或缺少收据时拒绝生成证明。证明里的
/// 覆盖见证由 `verify` 的平铺扫描重算，这与检查器同源，因此共享扫描器已列入
/// 可信计算基。它与插桩器的树形规划仍是两条实现。
pub fn prove_coverage(
  original : Bytes,
  metered : Bytes,
) -> CoverageProof raise ProveError {
  let cfg = @verify.VerifyConfig::{
    exact: false,
    cost: @cost.default_cost_model(),
    prefix: "__lf_",
    check_lazy: false,
    check_points: true,
  }
  let report = @verify.verify(metered, Some(original), cfg)
  if !report.ok {
    let first = report.violations.get(0)
    raise ProveError::ProveError(
      match first {
        Some(v) => "metered module does not verify: " + v.code + " " + v.message
        None => "metered module does not verify"
      },
    )
  }
  if report.verification_level != "original-bound" {
    raise ProveError::ProveError(
      "coverage proof requires an original-bound verification",
    )
  }
  let evidence = match @verify.coverage_evidence(metered, cfg) {
    Some(items) => items
    None => raise ProveError::ProveError("cannot recompute coverage evidence")
  }
  let m = @wasm.decode_module(metered) catch {
    _ => raise ProveError::ProveError("cannot decode the metered module")
  }
  let cert = match find_certificate(m) {
    Some(c) => c
    None => raise ProveError::ProveError("metered module has no liwenfuel.cert")
  }
  let cm = @cost.default_cost_model()
  let rs = @cost.ruleset(cm)
  let original_sha = @cert.sha256_hex(original)
  let metered_sha = @cert.sha256_hex(metered)
  if cert.orig_sha256 != original_sha {
    raise ProveError::ProveError(
      "receipt original digest does not match the original bytes",
    )
  }
  if cert.erased_sha256 != report.erased_sha256 {
    raise ProveError::ProveError(
      "receipt erased digest does not match independent erasure",
    )
  }
  if cert.cost_model_id != @cost.COST_V1_ID ||
    cert.rule_id != rs.rule_id ||
    cert.rule_sha256 != rs.rule_sha256 ||
    cert.ruleset_sha256 != rs.ruleset_sha256 ||
    cert.support_profile != rs.profile_version ||
    cert.support_profile_sha256 != rs.support_profile_sha256 ||
    cert.abi_version != rs.abi_version ||
    cert.abi_sha256 != rs.abi_sha256 {
    raise ProveError::ProveError(
      "receipt rule identity does not match the local cost model",
    )
  }
  let functions : Array[ProofFunction] = []
  let mut charge_points = 0
  let mut max_segment_cost = 0
  for e in evidence {
    functions.push({
      func: e.func,
      erased_instructions: e.erased_instructions,
      segments: e.segments,
      charges: e.charges,
      charge_total: e.charge_total,
      max_segment_cost: e.max_segment_cost,
      dynamic_calls: e.dynamic_calls,
      dynamic_sites: e.dynamic_sites,
      segments_sha256: e.segments_sha256,
      charges_sha256: e.charges_sha256,
      dynamic_sha256: e.dynamic_sha256,
    })
    charge_points = charge_points + e.charges
    if e.max_segment_cost > max_segment_cost {
      max_segment_cost = e.max_segment_cost
    }
  }
  let proof : CoverageProof = {
    artifact: {
      cost_model_id: cert.cost_model_id,
      rule_id: cert.rule_id,
      rule_sha256: cert.rule_sha256,
      ruleset_sha256: cert.ruleset_sha256,
      support_profile: cert.support_profile,
      support_profile_sha256: cert.support_profile_sha256,
      abi_version: cert.abi_version,
      abi_sha256: cert.abi_sha256,
      enforcement: cert.enforcement,
      policy: cert.policy,
      emit: cert.emit,
      original_sha256: original_sha,
      metered_sha256: metered_sha,
      erased_sha256: report.erased_sha256,
    },
    functions,
    charge_points,
    max_segment_cost,
    analysis_rule: COVERAGE_PROOF_FORMAT,
    shared_tcb: [
      "wasm-decoder", "cost-v1", "verify", "verify-scan", "second-decode-v1", "second-cost-v1",
      "second-encode-v1", "second-sha256-v1", "second-coverage-v1",
    ],
    assumptions: coverage_assumptions(),
    proof_sha256: "",
  }
  proof.seal()
}

///|
/// 在模块中查找 `liwenfuel.cert`。
pub fn find_certificate(m : @wasm.Module) -> @cert.Certificate? {
  let mut found : Bytes? = None
  for c in m.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      if found is Some(_) {
        return None
      }
      found = Some(c.payload)
    }
  }
  match found {
    Some(payload) => @cert.parse_certificate(payload)
    None => None
  }
}

///|
/// 严格比较字段集合：数量一致且每个键都存在，因此未知键也会被拒绝。
fn require_keys(
  fields : Map[String, Json],
  expected : Array[String],
  what : String,
) -> Unit raise ProofError {
  if fields.length().to_int() != expected.length() {
    raise ProofError::ProofMalformed(
      what +
      " must have exactly " +
      expected.length().to_string() +
      " fields, got " +
      fields.length().to_string(),
    )
  }
  for key in expected {
    if !fields.contains(key) {
      raise ProofError::ProofMalformed(what + " is missing field '" + key + "'")
    }
  }
}

///|
fn require_object(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Map[String, Json] raise ProofError {
  match fields.get(key) {
    Some(Object(inner)) => inner
    _ =>
      raise ProofError::ProofMalformed(what + "." + key + " must be an object")
  }
}

///|
fn require_array(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Array[Json] raise ProofError {
  match fields.get(key) {
    Some(Array(items)) => items
    _ =>
      raise ProofError::ProofMalformed(what + "." + key + " must be an array")
  }
}

///|
fn require_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise ProofError {
  match fields.get(key) {
    Some(String(s)) => s
    _ =>
      raise ProofError::ProofMalformed(what + "." + key + " must be a string")
  }
}

///|
fn require_int(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int32 raise ProofError {
  match fields.get(key) {
    Some(Number(d, ..)) =>
      if d < 0.0 || d > 2147483647.0 || d.to_int().to_double() != d {
        raise ProofError::ProofMalformed(
          what + "." + key + " must be a non-negative integer",
        )
      } else {
        d.to_int().to_int()
      }
    _ =>
      raise ProofError::ProofMalformed(what + "." + key + " must be an integer")
  }
}

///|
fn require_signed_int(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int32 raise ProofError {
  match fields.get(key) {
    Some(Number(d, ..)) =>
      if d < -2147483648.0 || d > 2147483647.0 || d.to_int().to_double() != d {
        raise ProofError::ProofMalformed(
          what + "." + key + " must be an integer",
        )
      } else {
        d.to_int().to_int()
      }
    _ =>
      raise ProofError::ProofMalformed(what + "." + key + " must be an integer")
  }
}

///|
fn require_i64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Int64 raise ProofError {
  match fields.get(key) {
    Some(Number(d, ..)) =>
      if d < 0.0 || d > 9007199254740992.0 || d.to_int64().to_double() != d {
        raise ProofError::ProofMalformed(
          what + "." + key + " must be a non-negative integer",
        )
      } else {
        d.to_int64()
      }
    _ =>
      raise ProofError::ProofMalformed(what + "." + key + " must be an integer")
  }
}

///|
fn require_hex64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise ProofError {
  let s = require_string(fields, key, what)
  if !is_hex64(s) {
    raise ProofError::ProofMalformed(
      what + "." + key + " must be 64 lowercase hex characters",
    )
  }
  s
}

///|
fn is_hex64(s : String) -> Bool {
  if s.length() != 64 {
    return false
  }
  for i in 0..<s.length() {
    let c = s[i].to_int()
    let digit = (c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x66)
    if !digit {
      return false
    }
  }
  true
}

///|
/// JSON 字符串转义（证明字段只含十六进制、枚举与短 ASCII）。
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
