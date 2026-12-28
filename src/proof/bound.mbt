///|
/// Bound Proof v1：对 `bound --symbolic` 产出的条件上界做可携带证明。
///
/// 证明绑定原始模块、cost-v1、Feature Profile 和 ABI，提交导出、参数域、
/// 表达式、约束与循环证明。检查器从原始模块重算形态，要求声明表达式与
/// 独立推导一致，并逐项核对参数域、循环识别和算术求值。
///
/// 与 Coverage Proof 一样，这是研究原型。生成器使用 `src/symbolic` 的形态
/// 分析，检查器使用 `second_shape.mbt` 的第二实现；两边只共享解码器、
/// `cost-v1` 成本表和表达式规范编码，已写入 `shared_tcb`。

///|
pub const BOUND_PROOF_FORMAT : String = "bound-v1"

///|
/// 证明对象的资源上限。超过时属于 `resource-limit`，不是反例也不是通过。
pub const BOUND_MAX_PARAMETERS : Int32 = 1000

///|
pub const BOUND_MAX_LOOPS : Int32 = 1000

///|
pub const BOUND_MAX_CALLS : Int32 = 10000

///|
/// 表达式与约束文本的上限，避免递归解析超出检查器资源。
pub const BOUND_MAX_EXPRESSION_BYTES : Int32 = 16384

///|
pub const BOUND_MAX_CONSTRAINTS_BYTES : Int32 = 131072

///|
/// Bound Proof 绑定的制品与规则身份。
pub(all) struct BoundArtifact {
  cost_model_id : String
  rule_id : String
  rule_sha256 : String
  ruleset_sha256 : String
  support_profile : String
  support_profile_sha256 : String
  abi_version : String
  abi_sha256 : String
  original_sha256 : String
}

///|
/// 证明声明的参数域。
pub(all) struct BoundParameter {
  index : Int32
  wasm_type : String
  bit_width : Int32
  interpretation : String
  minimum : Int64
  maximum : Int64
}

///|
/// 一个可证明循环的声明。
pub(all) struct BoundLoopProof {
  rule : String
  func : Int32
  offset : Int32
  counter_param : Int32
  step : Int32
  max_iterations : String
  max_over_domain : Int64
  zero_check_cost : Int64
  iteration_cost : Int64
}

///|
/// 一次直接调用的声明（调用方、模块内字节偏移、目标函数索引）。
pub(all) struct BoundCall {
  func : Int32
  offset : Int32
  target : Int32
}

///|
/// 条件上界声明。
pub(all) struct BoundClaim {
  export_name : String
  bound_type : String
  expression : String
  expression_hash : String
  constraints : String
  constraint_hash : String
  verification_level : String
  precondition_enforced : Bool
  parameters : Array[BoundParameter]
  loop_proofs : Array[BoundLoopProof]
  calls : Array[BoundCall]
}

///|
/// Bound Proof v1 对象。
pub(all) struct BoundProof {
  artifact : BoundArtifact
  claim : BoundClaim
  analysis_rule : String
  shared_tcb : Array[String]
  assumptions : ProofAssumptions
  proof_sha256 : String
}

///|
/// 解析并严格校验一份 Bound Proof。
pub fn parse_bound_proof(text : String) -> BoundProof raise ProofError {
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
      "schema_version", "proposition", "format", "artifact", "claim", "checker",
      "proof_sha256",
    ],
    "proof",
  )
  let schema = require_string(top, "schema_version", "proof")
  if schema != PROOF_SCHEMA_VERSION {
    raise ProofError::ProofUnsupported("unsupported proof schema: " + schema)
  }
  let proposition = require_string(top, "proposition", "proof")
  if proposition != "bound" {
    raise ProofError::ProofUnsupported(
      "unsupported proof proposition: " + proposition,
    )
  }
  let format = require_string(top, "format", "proof")
  if format != BOUND_PROOF_FORMAT {
    raise ProofError::ProofUnsupported("unsupported proof format: " + format)
  }
  let artifact = parse_bound_artifact(require_object(top, "artifact", "proof"))
  let claim = parse_bound_claim(require_object(top, "claim", "proof"))
  let checker = require_object(top, "checker", "proof")
  require_keys(
    checker,
    ["analysis_rule", "shared_tcb", "assumptions"],
    "checker",
  )
  let analysis_rule = require_string(checker, "analysis_rule", "checker")
  if analysis_rule != BOUND_PROOF_FORMAT {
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
    "cost-v1", "second-decode-v1", "second-cost-v1", "second-shape-v1", "second-expr-v1",
    "second-sha256-v1",
  ]
  if shared_tcb.length() != expected_tcb.length() {
    raise ProofError::ProofMalformed(
      "checker.shared_tcb does not match expected bound TCB set",
    )
  }
  for i in 0..<expected_tcb.length() {
    if shared_tcb[i] != expected_tcb[i] {
      raise ProofError::ProofMalformed(
        "checker.shared_tcb entry mismatch at index " + i.to_string(),
      )
    }
  }
  let assumptions = parse_proof_assumptions(checker, bound_assumptions())
  let proof_sha = require_hex64(top, "proof_sha256", "proof")
  {
    artifact,
    claim,
    analysis_rule,
    shared_tcb,
    assumptions,
    proof_sha256: proof_sha,
  }
}

///|
fn parse_bound_artifact(
  fields : Map[String, Json],
) -> BoundArtifact raise ProofError {
  require_keys(
    fields,
    [
      "cost_model_id", "rule_id", "rule_sha256", "ruleset_sha256", "support_profile",
      "support_profile_sha256", "abi_version", "abi_sha256", "original_sha256",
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
    original_sha256: require_hex64(fields, "original_sha256", "artifact"),
  }
}

///|
fn parse_bound_claim(fields : Map[String, Json]) -> BoundClaim raise ProofError {
  require_keys(
    fields,
    [
      "export", "bound_type", "expression", "expression_hash", "constraints", "constraint_hash",
      "verification_level", "precondition_enforced", "parameters", "loop_proofs",
      "calls",
    ],
    "claim",
  )
  let export_name = require_string(fields, "export", "claim")
  if export_name == "" {
    raise ProofError::ProofMalformed("claim.export_name must not be empty")
  }
  let bound_type = require_string(fields, "bound_type", "claim")
  if bound_type != "conditional" && bound_type != "unconditional" {
    raise ProofError::ProofMalformed(
      "claim.bound_type must be conditional or unconditional",
    )
  }
  match fields.get("precondition_enforced") {
    Some(False) => ()
    _ =>
      raise ProofError::ProofMalformed(
        "claim.precondition_enforced must be false; the host must enforce the domain",
      )
  }
  let expression = require_string(fields, "expression", "claim")
  if @utf8.encode(expression).length() > BOUND_MAX_EXPRESSION_BYTES {
    raise ProofError::ProofResourceLimit(
      "claim.expression exceeds " +
      BOUND_MAX_EXPRESSION_BYTES.to_string() +
      " bytes",
    )
  }
  let constraint_text = require_string(fields, "constraints", "claim")
  if @utf8.encode(constraint_text).length() > BOUND_MAX_CONSTRAINTS_BYTES {
    raise ProofError::ProofResourceLimit(
      "claim.constraints exceeds " +
      BOUND_MAX_CONSTRAINTS_BYTES.to_string() +
      " bytes",
    )
  }
  let parameters = require_array(fields, "parameters", "claim")
  if parameters.length() > BOUND_MAX_PARAMETERS {
    raise ProofError::ProofResourceLimit(
      "claim has more than " + BOUND_MAX_PARAMETERS.to_string() + " parameters",
    )
  }
  let parameter_list : Array[BoundParameter] = []
  for item in parameters {
    let f = match item {
      Object(inner) => inner
      _ =>
        raise ProofError::ProofMalformed(
          "claim.parameters entry is not an object",
        )
    }
    require_keys(
      f,
      [
        "index", "wasm_type", "bit_width", "interpretation", "minimum", "maximum",
      ],
      "claim.parameters entry",
    )
    let wasm_type = require_string(f, "wasm_type", "claim.parameters entry")
    if wasm_type != "i32" {
      raise ProofError::ProofMalformed("claim.parameters.wasm_type must be i32")
    }
    let bit_width = require_int(f, "bit_width", "claim.parameters entry")
    if bit_width != 32 {
      raise ProofError::ProofMalformed("claim.parameters.bit_width must be 32")
    }
    let interpretation = require_string(
      f, "interpretation", "claim.parameters entry",
    )
    if interpretation != "unsigned" {
      raise ProofError::ProofMalformed(
        "claim.parameters.interpretation must be unsigned",
      )
    }
    parameter_list.push({
      index: require_int(f, "index", "claim.parameters entry"),
      wasm_type,
      bit_width,
      interpretation,
      minimum: require_i64(f, "minimum", "claim.parameters entry"),
      maximum: require_i64(f, "maximum", "claim.parameters entry"),
    })
  }
  let loops = require_array(fields, "loop_proofs", "claim")
  if loops.length() > BOUND_MAX_LOOPS {
    raise ProofError::ProofResourceLimit(
      "claim has more than " + BOUND_MAX_LOOPS.to_string() + " loop proofs",
    )
  }
  let loop_list : Array[BoundLoopProof] = []
  for item in loops {
    let f = match item {
      Object(inner) => inner
      _ =>
        raise ProofError::ProofMalformed(
          "claim.loop_proofs entry is not an object",
        )
    }
    require_keys(
      f,
      [
        "rule", "func", "offset", "counter_param", "step", "max_iterations", "max_over_domain",
        "zero_check_cost", "iteration_cost",
      ],
      "claim.loop_proofs entry",
    )
    loop_list.push({
      rule: require_string(f, "rule", "claim.loop_proofs entry"),
      func: require_int(f, "func", "claim.loop_proofs entry"),
      offset: require_int(f, "offset", "claim.loop_proofs entry"),
      counter_param: require_int(f, "counter_param", "claim.loop_proofs entry"),
      step: require_signed_int(f, "step", "claim.loop_proofs entry"),
      max_iterations: require_string(
        f, "max_iterations", "claim.loop_proofs entry",
      ),
      max_over_domain: require_i64(
        f, "max_over_domain", "claim.loop_proofs entry",
      ),
      zero_check_cost: require_i64(
        f, "zero_check_cost", "claim.loop_proofs entry",
      ),
      iteration_cost: require_i64(
        f, "iteration_cost", "claim.loop_proofs entry",
      ),
    })
  }
  let calls = require_array(fields, "calls", "claim")
  if calls.length() > BOUND_MAX_CALLS {
    raise ProofError::ProofResourceLimit(
      "claim has more than " + BOUND_MAX_CALLS.to_string() + " call witnesses",
    )
  }
  let call_list : Array[BoundCall] = []
  for item in calls {
    let f = match item {
      Object(inner) => inner
      _ =>
        raise ProofError::ProofMalformed("claim.calls entry is not an object")
    }
    require_keys(f, ["func", "offset", "target"], "claim.calls entry")
    call_list.push({
      func: require_int(f, "func", "claim.calls entry"),
      offset: require_int(f, "offset", "claim.calls entry"),
      target: require_int(f, "target", "claim.calls entry"),
    })
  }
  {
    export_name,
    bound_type,
    expression,
    expression_hash: require_hex64(fields, "expression_hash", "claim"),
    constraints: constraint_text,
    constraint_hash: require_hex64(fields, "constraint_hash", "claim"),
    verification_level: require_string(fields, "verification_level", "claim"),
    precondition_enforced: false,
    parameters: parameter_list,
    loop_proofs: loop_list,
    calls: call_list,
  }
}

///|
/// 规范编码（不含 `proof_sha256`）。
pub fn BoundProof::canonical_body(self : BoundProof) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": " + json_q(PROOF_SCHEMA_VERSION) + ",\n",
  )
  b.write_string("  \"proposition\": \"bound\",\n")
  b.write_string("  \"format\": " + json_q(BOUND_PROOF_FORMAT) + ",\n")
  b.write_string("  \"artifact\": {\n")
  b.write_string(
    "    \"cost_model_id\": " + json_q(self.artifact.cost_model_id) + ",\n",
  )
  b.write_string("    \"rule_id\": " + json_q(self.artifact.rule_id) + ",\n")
  b.write_string(
    "    \"rule_sha256\": " + json_q(self.artifact.rule_sha256) + ",\n",
  )
  b.write_string(
    "    \"ruleset_sha256\": " + json_q(self.artifact.ruleset_sha256) + ",\n",
  )
  b.write_string(
    "    \"support_profile\": " + json_q(self.artifact.support_profile) + ",\n",
  )
  b.write_string(
    "    \"support_profile_sha256\": " +
    json_q(self.artifact.support_profile_sha256) +
    ",\n",
  )
  b.write_string(
    "    \"abi_version\": " + json_q(self.artifact.abi_version) + ",\n",
  )
  b.write_string(
    "    \"abi_sha256\": " + json_q(self.artifact.abi_sha256) + ",\n",
  )
  b.write_string(
    "    \"original_sha256\": " + json_q(self.artifact.original_sha256) + "\n",
  )
  b.write_string("  },\n")
  b.write_string("  \"claim\": {\n")
  b.write_string("    \"export\": " + json_q(self.claim.export_name) + ",\n")
  b.write_string("    \"bound_type\": " + json_q(self.claim.bound_type) + ",\n")
  b.write_string("    \"expression\": " + json_q(self.claim.expression) + ",\n")
  b.write_string(
    "    \"expression_hash\": " + json_q(self.claim.expression_hash) + ",\n",
  )
  b.write_string(
    "    \"constraints\": " + json_q(self.claim.constraints) + ",\n",
  )
  b.write_string(
    "    \"constraint_hash\": " + json_q(self.claim.constraint_hash) + ",\n",
  )
  b.write_string(
    "    \"verification_level\": " +
    json_q(self.claim.verification_level) +
    ",\n",
  )
  b.write_string("    \"precondition_enforced\": false,\n")
  b.write_string("    \"parameters\": [")
  let mut pi = 0
  for p in self.claim.parameters {
    if pi > 0 {
      b.write_string(",")
    }
    b.write_string("\n      { \"index\": " + p.index.to_string())
    b.write_string(", \"wasm_type\": " + json_q(p.wasm_type))
    b.write_string(", \"bit_width\": " + p.bit_width.to_string())
    b.write_string(", \"interpretation\": " + json_q(p.interpretation))
    b.write_string(", \"minimum\": " + p.minimum.to_string())
    b.write_string(", \"maximum\": " + p.maximum.to_string() + " }")
    pi = pi + 1
  }
  if pi > 0 {
    b.write_string("\n    ")
  }
  b.write_string("],\n")
  b.write_string("    \"loop_proofs\": [")
  let mut li = 0
  for p in self.claim.loop_proofs {
    if li > 0 {
      b.write_string(",")
    }
    b.write_string("\n      { \"rule\": " + json_q(p.rule))
    b.write_string(", \"func\": " + p.func.to_string())
    b.write_string(", \"offset\": " + p.offset.to_string())
    b.write_string(", \"counter_param\": " + p.counter_param.to_string())
    b.write_string(", \"step\": " + p.step.to_string())
    b.write_string(", \"max_iterations\": " + json_q(p.max_iterations))
    b.write_string(", \"max_over_domain\": " + p.max_over_domain.to_string())
    b.write_string(", \"zero_check_cost\": " + p.zero_check_cost.to_string())
    b.write_string(
      ", \"iteration_cost\": " + p.iteration_cost.to_string() + " }",
    )
    li = li + 1
  }
  if li > 0 {
    b.write_string("\n    ")
  }
  b.write_string("],\n")
  b.write_string("    \"calls\": [")
  let mut ci = 0
  for c in self.claim.calls {
    if ci > 0 {
      b.write_string(",")
    }
    b.write_string("\n      { \"func\": " + c.func.to_string())
    b.write_string(", \"offset\": " + c.offset.to_string())
    b.write_string(", \"target\": " + c.target.to_string() + " }")
    ci = ci + 1
  }
  if ci > 0 {
    b.write_string("\n    ")
  }
  b.write_string("]\n")
  b.write_string("  },\n")
  b.write_string("  \"checker\": {\n")
  b.write_string("    \"analysis_rule\": " + json_q(self.analysis_rule) + ",\n")
  b.write_string("    \"shared_tcb\": [")
  let mut ti = 0
  for s in self.shared_tcb {
    if ti > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(s))
    ti = ti + 1
  }
  b.write_string("]")
  write_assumptions_block(b, self.assumptions)
  b.write_string("\n  }\n")
  b.write_string("}")
  b.to_string()
}

///|
/// 完整规范编码（含 `proof_sha256`）。
pub fn BoundProof::to_json(self : BoundProof) -> String {
  let body = self.canonical_body()
  body[0:body.length() - 2].to_owned() +
  ",\n  \"proof_sha256\": " +
  json_q(self.proof_sha256) +
  "\n}"
}

///|
/// 给证明对象封上内容摘要。
pub fn BoundProof::seal(self : BoundProof) -> BoundProof {
  let id = @cert.sha256_hex(@utf8.encode(self.canonical_body()))
  { ..self, proof_sha256: id, }
}

///|
/// 生成 Bound Proof。
pub fn prove_bound(
  original : Bytes,
  export_name : String,
  constraints : Array[@symbolic.ParamConstraint],
) -> BoundProof raise ProveError {
  let m = @wasm.decode_module(original) catch {
    _ => raise ProveError::ProveError("cannot decode the original module")
  }
  let fi = match bound_export_index(m, export_name) {
    Some(x) => x
    None => raise ProveError::ProveError("export not found: " + export_name)
  }
  let param_types = second_param_types(m, fi)
  try validate_bound_constraints(param_types, constraints) catch {
    ProveError::ProveError(msg) => raise ProveError::ProveError(msg)
  } noraise {
    _ => ()
  }
  let cm = @cost.default_cost_model()
  let memo : Array[@symbolic.SymShape?] = Array::make(m.codes.length(), None)
  let visiting : Array[Bool] = Array::make(m.codes.length(), false)
  let shape = try @symbolic.analyse_sym_shape(m, cm, fi, memo, visiting) catch {
    e =>
      raise ProveError::ProveError(
        "cannot derive a bound: " + @symbolic.describe_sym(e),
      )
  } noraise {
    s => s
  }
  let expr = shape.expression()
  // 参数域取表达式实际用到的参数与调用方约束的交集。
  let domain = try
    prepare_bound_domain(param_types, constraints, @symbolic.expr_params(expr))
  catch {
    ProveError::ProveError(msg) => raise ProveError::ProveError(msg)
  } noraise {
    d => d
  }
  let max_value = try expr.eval(domain.max_args) catch {
    _ =>
      raise ProveError::ProveError(
        "expression overflows within the parameter domain",
      )
  } noraise {
    v => v
  }
  // 无参数依赖且无前置约束时，声明的就是无条件常数上界。
  let claim = if constraints.length() == 0 &&
    @symbolic.expr_params(expr).length() == 0 {
    @symbolic.unconditional_claim(max_value)
  } else {
    let bound : @symbolic.ConditionalBound = { expr, constraints, }
    bound.claim()
  }
  let parameters : Array[BoundParameter] = []
  for i in 0..<domain.params.length() {
    parameters.push({
      index: domain.params[i].to_int(),
      wasm_type: "i32",
      bit_width: 32,
      interpretation: "unsigned",
      minimum: domain.lo[i],
      maximum: domain.hi[i],
    })
  }
  let loops : Array[BoundLoopProof] = []
  for lp in shape.loops {
    let max = try lp.iterations.eval(domain.max_args) catch {
      _ =>
        raise ProveError::ProveError(
          "loop iteration limit overflows within the parameter domain",
        )
    } noraise {
      v => v
    }
    loops.push({
      rule: "i32-u32-countdown-v1",
      func: lp.func.to_int(),
      offset: lp.offset.to_int(),
      counter_param: lp.counter.to_int(),
      step: -1,
      max_iterations: lp.iterations.to_canonical(),
      max_over_domain: max,
      zero_check_cost: lp.zero_check_cost,
      iteration_cost: lp.iteration_cost,
    })
  }
  let rs = @cost.ruleset(cm)
  let proof : BoundProof = {
    artifact: {
      cost_model_id: rs.cost_model_id,
      rule_id: rs.rule_id,
      rule_sha256: rs.rule_sha256,
      ruleset_sha256: rs.ruleset_sha256,
      support_profile: rs.profile_version,
      support_profile_sha256: rs.support_profile_sha256,
      abi_version: rs.abi_version,
      abi_sha256: rs.abi_sha256,
      original_sha256: @cert.sha256_hex(original),
    },
    claim: {
      export_name,
      bound_type: claim.bound_type,
      expression: claim.expression,
      expression_hash: claim.expression_hash,
      constraints: claim.constraints,
      constraint_hash: claim.constraint_hash,
      verification_level: claim.verification_level,
      precondition_enforced: false,
      parameters,
      loop_proofs: loops,
      calls: reachable_calls(m, fi),
    },
    analysis_rule: BOUND_PROOF_FORMAT,
    shared_tcb: [
      "cost-v1", "second-decode-v1", "second-cost-v1", "second-shape-v1", "second-expr-v1",
      "second-sha256-v1",
    ],
    assumptions: bound_assumptions(),
    proof_sha256: "",
  }
  proof.seal()
}

///|
/// 校验约束下标存在、类型为 i32，且区间落在 u32 内。
fn validate_bound_constraints(
  param_types : Array[Byte],
  constraints : Array[@symbolic.ParamConstraint],
) -> Unit raise ProveError {
  for c in constraints {
    if c.param_index < 0 || c.param_index >= param_types.length() {
      raise ProveError::ProveError(
        "constraint n" + c.param_index.to_string() + " is not a parameter",
      )
    }
    if param_types[c.param_index].to_int() != 0x7F {
      raise ProveError::ProveError(
        "constraint n" + c.param_index.to_string() + " is not an i32 parameter",
      )
    }
    if c.lo < 0L || c.hi > 4294967295L || c.lo > c.hi {
      raise ProveError::ProveError(
        "constraint n" +
        c.param_index.to_string() +
        " is outside the u32 domain",
      )
    }
  }
  ()
}

///|
/// 生成器/检查器共用的参数域准备。`required` 是表达式实际用到的参数；
/// 每个这样的参数都必须在调用方约束里有区间，否则“条件”是缺的。
fn prepare_bound_domain(
  param_types : Array[Byte],
  constraints : Array[@symbolic.ParamConstraint],
  required : Array[Int32],
) -> BoundDomain raise ProveError {
  validate_bound_constraints(param_types, constraints)
  let params : Array[Int32] = []
  for p in required {
    if !params.contains(p) {
      params.push(p)
    }
  }
  for c in constraints {
    let p = c.param_index.to_int()
    if !params.contains(p) {
      params.push(p)
    }
  }
  params.sort()
  for p in params {
    if p < 0 || p >= param_types.length() || param_types[p].to_int() != 0x7F {
      raise ProveError::ProveError(
        "n" + p.to_string() + " is not an i32 parameter",
      )
    }
    if !constraints.any(c => c.param_index == p) {
      raise ProveError::ProveError(
        "n" + p.to_string() + " drives the cost but has no constraint",
      )
    }
  }
  let lo : Array[Int64] = []
  let hi : Array[Int64] = []
  let max_args : Array[Int64] = Array::make(param_types.length(), 0L)
  for p in params {
    let mut plo : Int64 = 0L
    let mut phi : Int64 = 4294967295L
    let mut first = true
    for c in constraints {
      if c.param_index == p {
        if first {
          plo = c.lo
          phi = c.hi
          first = false
        } else {
          if c.lo > plo {
            plo = c.lo
          }
          if c.hi < phi {
            phi = c.hi
          }
        }
      }
    }
    if first || plo > phi {
      raise ProveError::ProveError("n" + p.to_string() + " has an empty domain")
    }
    lo.push(plo)
    hi.push(phi)
    max_args[p] = phi
  }
  { params, lo, hi, max_args, }
}

///|
priv struct BoundDomain {
  params : Array[Int32]
  lo : Array[Int64]
  hi : Array[Int64]
  max_args : Array[Int64]
}

///|
/// 从导出出发收集可达的直接调用点，按 (调用方, 偏移) 排序。
///
/// 这份列表独立于符号化形态分析：删去一个调用点、改目标或改偏移都会
/// 与模块字节不一致。`call_indirect` 不在列表里，因为形态分析遇到它
/// 直接拒绝，不会生成证明。
fn reachable_calls(m : @wasm.Module, root : Int32) -> Array[BoundCall] {
  let imported = m.imported_func_count()
  let seen : Array[Bool] = Array::make(m.codes.length(), false)
  let stack : Array[Int32] = [root]
  let calls : Array[BoundCall] = []
  while stack.length() > 0 {
    let fi = stack[stack.length() - 1]
    let _ = stack.pop()
    if fi < 0 || fi >= m.codes.length() || seen[fi] {
      continue
    }
    seen[fi] = true
    for instr in m.codes[fi].instrs {
      if instr.opcode == 0x10 || instr.opcode == 0x12 {
        match instr.imm {
          @wasm.Imm::Idx(t) => {
            calls.push({
              func: fi.to_int(),
              offset: instr.offset.to_int(),
              target: t.to_int(),
            })
            let lf = t - imported
            if lf >= 0 && lf < m.codes.length() && !seen[lf] {
              stack.push(lf)
            }
          }
          _ => ()
        }
      }
    }
  }
  calls.sort_by(fn(a, b) {
    if a.func != b.func {
      a.func - b.func
    } else {
      a.offset - b.offset
    }
  })
  calls
}

///|
fn bound_export_index(m : @wasm.Module, name : String) -> Int32? {
  let n_imp = m.imported_func_count()
  for e in m.exports {
    if e.kind == 0x00 && e.name == name {
      let li = e.index - n_imp
      if li >= 0 && li < m.codes.length() {
        return Some(li)
      }
    }
  }
  None
}

///|
fn bound_unknown(
  message : String,
  proof_sha : String,
  original_sha : String,
  passed : Array[String],
) -> ProofCheck {
  {
    result: "unknown-format",
    code: "PF-004",
    func: -1,
    message,
    proof_sha256: proof_sha,
    original_sha256: original_sha,
    metered_sha256: "",
    erased_sha256: "",
    checks: passed,
  }
}

///|
fn bound_counterexample(
  code : String,
  func : Int32,
  message : String,
  proof_sha : String,
  original_sha : String,
  passed : Array[String],
) -> ProofCheck {
  {
    result: "counterexample",
    code,
    func,
    message,
    proof_sha256: proof_sha,
    original_sha256: original_sha,
    metered_sha256: "",
    erased_sha256: "",
    checks: passed,
  }
}

///|
/// 独立检查一份 Bound Proof。
pub fn check_bound(proof : BoundProof, original : Bytes) -> ProofCheck {
  let original_sha = second_sha256_hex(original)
  let passed : Array[String] = []
  if proof.artifact.original_sha256 != original_sha {
    return bound_counterexample(
      "PR-201",
      -1,
      "artifact original_sha256 does not match the supplied original bytes",
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  passed.push("PB-201")
  let m = second_module_from_bytes(original) catch {
    SecondDecodeError::SecondDecode(msg) =>
      return bound_unknown(
        "independent decoder cannot parse the original module: " + msg,
        proof.proof_sha256,
        original_sha,
        passed,
      )
  }
  let fi = match bound_export_index(m, proof.claim.export_name) {
    Some(x) => x
    None =>
      return bound_counterexample(
        "PR-207",
        -1,
        "export not found: " + proof.claim.export_name,
        proof.proof_sha256,
        original_sha,
        passed,
      )
  }
  let param_types = second_param_types(m, fi)
  let cm = @cost.default_cost_model()
  let rs = @cost.ruleset(cm)
  if proof.artifact.cost_model_id != rs.cost_model_id ||
    proof.artifact.rule_id != rs.rule_id ||
    proof.artifact.rule_sha256 != rs.rule_sha256 ||
    proof.artifact.ruleset_sha256 != rs.ruleset_sha256 ||
    proof.artifact.support_profile != rs.profile_version ||
    proof.artifact.support_profile_sha256 != rs.support_profile_sha256 ||
    proof.artifact.abi_version != rs.abi_version ||
    proof.artifact.abi_sha256 != rs.abi_sha256 {
    return bound_counterexample(
      "PR-207",
      -1,
      "artifact rule identity does not match the local cost model",
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  let expr = try second_parse_expr(proof.claim.expression) catch {
    _ =>
      return bound_counterexample(
        "PR-202",
        -1,
        "claim expression is not parseable",
        proof.proof_sha256,
        original_sha,
        passed,
      )
  } noraise {
    e => e
  }
  if second_canonical(expr) != proof.claim.expression {
    return bound_counterexample(
      "PR-202",
      -1,
      "claim expression is not in canonical form",
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  if second_expr_sha256(expr) != proof.claim.expression_hash {
    return bound_counterexample(
      "PR-202",
      -1,
      "claim expression_hash does not match the expression",
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  let constraints = match second_parse_constraints(proof.claim.constraints) {
    Some(cs) => cs
    None =>
      return bound_counterexample(
        "PR-203",
        -1,
        "claim constraints are not in canonical form",
        proof.proof_sha256,
        original_sha,
        passed,
      )
  }
  if second_constraints_canonical(constraints) != proof.claim.constraints {
    return bound_counterexample(
      "PR-203",
      -1,
      "claim constraints are not canonical",
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  if second_constraints_sha256(constraints) != proof.claim.constraint_hash {
    return bound_counterexample(
      "PR-203",
      -1,
      "claim constraint_hash does not match the constraints",
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  let domain = try
    second_prepare_domain(param_types, constraints, second_expr_params(expr))
  catch {
    SecondShapeError::SecondUnsupported(msg) =>
      return bound_counterexample(
        "PR-203",
        -1,
        msg,
        proof.proof_sha256,
        original_sha,
        passed,
      )
  } noraise {
    d => d
  }
  if proof.claim.parameters.length() != domain.params.length() {
    return bound_counterexample(
      "PR-203",
      -1,
      "claim has " +
      proof.claim.parameters.length().to_string() +
      " parameters, derived domain has " +
      domain.params.length().to_string(),
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  for i in 0..<domain.params.length() {
    let p = proof.claim.parameters[i]
    if p.index != domain.params[i] ||
      p.wasm_type != "i32" ||
      p.bit_width != 32 ||
      p.interpretation != "unsigned" ||
      p.minimum != domain.lo[i] ||
      p.maximum != domain.hi[i] {
      return bound_counterexample(
        "PR-203",
        -1,
        "parameter entry " + i.to_string() + " does not match the claim domain",
        proof.proof_sha256,
        original_sha,
        passed,
      )
    }
  }
  let memo : Array[SecondShape?] = Array::make(m.codes.length(), None)
  let visiting : Array[Bool] = Array::make(m.codes.length(), false)
  let shape = try second_shape(m, fi, memo, visiting) catch {
    SecondShapeError::SecondUnsupported(msg) =>
      return bound_unknown(
        "independent analyzer cannot derive a bound: " + msg,
        proof.proof_sha256,
        original_sha,
        passed,
      )
  } noraise {
    s => s
  }
  let derived = second_expression(shape)
  let derived_text = second_canonical(derived)
  if second_canonical(expr) != derived_text {
    return bound_counterexample(
      "PR-202",
      -1,
      "claimed expression " +
      second_canonical(expr) +
      " differs from independent derivation " +
      derived_text,
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  passed.push("PB-202")
  passed.push("PB-203")
  let max_value = try second_eval(derived, domain.max_args) catch {
    SecondShapeError::SecondUnsupported(_) =>
      return bound_counterexample(
        "PR-205",
        -1,
        "expression cannot be evaluated at the domain maximum",
        proof.proof_sha256,
        original_sha,
        passed,
      )
  } noraise {
    v => v
  }
  if proof.claim.bound_type == "unconditional" {
    if proof.claim.constraints != "" || proof.claim.parameters.length() != 0 {
      return bound_counterexample(
        "PR-203",
        -1,
        "unconditional claim carries constraints or parameters",
        proof.proof_sha256,
        original_sha,
        passed,
      )
    }
    if proof.claim.verification_level != "unconditional-bound" ||
      derived_text != second_canonical(SecondExpr::Const(max_value)) {
      return bound_counterexample(
        "PR-202",
        -1,
        "unconditional claim is not the derived constant",
        proof.proof_sha256,
        original_sha,
        passed,
      )
    }
  } else if proof.claim.verification_level != "conditional-bound" {
    return bound_counterexample(
      "PR-207",
      -1,
      "conditional claim must declare conditional-bound",
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  if proof.claim.loop_proofs.length() != shape.loops.length() {
    return bound_counterexample(
      "PR-204",
      -1,
      "claim has " +
      proof.claim.loop_proofs.length().to_string() +
      " loop proofs, derivation has " +
      shape.loops.length().to_string(),
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  for i in 0..<shape.loops.length() {
    let lp = shape.loops[i]
    let claimed = proof.claim.loop_proofs[i]
    if claimed.rule != "i32-u32-countdown-v1" ||
      claimed.step != -1 ||
      claimed.func != lp.func.to_int() ||
      claimed.offset != lp.offset.to_int() ||
      claimed.counter_param != lp.counter ||
      claimed.max_iterations != second_canonical(lp.iterations) ||
      claimed.zero_check_cost != lp.zero_check_cost ||
      claimed.iteration_cost != lp.iteration_cost {
      return bound_counterexample(
        "PR-204",
        lp.func.to_int(),
        "loop proof " +
        i.to_string() +
        " does not match the derived countdown rule",
        proof.proof_sha256,
        original_sha,
        passed,
      )
    }
    let max_iterations = try second_eval(lp.iterations, domain.max_args) catch {
      SecondShapeError::SecondUnsupported(_) =>
        return bound_counterexample(
          "PR-205",
          lp.func.to_int(),
          "loop iteration limit cannot be evaluated at the domain maximum",
          proof.proof_sha256,
          original_sha,
          passed,
        )
    } noraise {
      v => v
    }
    if claimed.max_over_domain != max_iterations {
      return bound_counterexample(
        "PR-204",
        lp.func.to_int(),
        "loop max_over_domain " +
        claimed.max_over_domain.to_string() +
        " != derived " +
        max_iterations.to_string(),
        proof.proof_sha256,
        original_sha,
        passed,
      )
    }
    // 独立识别一次：声明偏移必须仍是一个可证明的倒计时循环。
    let instrs = m.codes[lp.func].instrs
    let mut idx = -1
    for j in 0..<instrs.length() {
      if instrs[j].offset == lp.offset && instrs[j].opcode == 0x03 {
        idx = j
        break
      }
    }
    if idx < 0 {
      return bound_counterexample(
        "PR-204",
        lp.func.to_int(),
        "loop proof offset does not point at a loop instruction",
        proof.proof_sha256,
        original_sha,
        passed,
      )
    }
    let types = second_param_types(m, lp.func)
    let writes = second_writes(instrs, types.length())
    let counted = match second_countdown(instrs, idx, types, writes) {
      Some(p) => p
      None =>
        return bound_counterexample(
          "PR-204",
          lp.func.to_int(),
          "loop proof offset is not a recognized countdown loop",
          proof.proof_sha256,
          original_sha,
          passed,
        )
    }
    if counted.counter_param != lp.counter ||
      counted.zero_check_cost != lp.zero_check_cost ||
      counted.iteration_cost != lp.iteration_cost {
      return bound_counterexample(
        "PR-204",
        lp.func.to_int(),
        "independent countdown recognition differs from the derivation",
        proof.proof_sha256,
        original_sha,
        passed,
      )
    }
  }
  let call_list = second_reachable_calls(m, fi)
  if proof.claim.calls.length() != call_list.length() {
    return bound_counterexample(
      "PR-204",
      -1,
      "claim has " +
      proof.claim.calls.length().to_string() +
      " call witnesses, derivation has " +
      call_list.length().to_string(),
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  for i in 0..<call_list.length() {
    let a = proof.claim.calls[i]
    let b = call_list[i]
    if a.func != b.func || a.offset != b.offset || a.target != b.target {
      return bound_counterexample(
        "PR-204",
        b.func,
        "call witness " + i.to_string() + " does not match the module",
        proof.proof_sha256,
        original_sha,
        passed,
      )
    }
  }
  passed.push("PB-204")
  passed.push("PB-205")
  let recomputed_id = second_sha256_hex(@utf8.encode(proof.canonical_body()))
  if proof.proof_sha256 != recomputed_id {
    return bound_counterexample(
      "PR-206",
      -1,
      "proof_sha256 does not match the canonical proof body",
      proof.proof_sha256,
      original_sha,
      passed,
    )
  }
  passed.push("PB-206")
  {
    result: "verified",
    code: "",
    func: -1,
    message: "",
    proof_sha256: proof.proof_sha256,
    original_sha256: original_sha,
    metered_sha256: "",
    erased_sha256: "",
    checks: passed,
  }
}
