///|
/// 独立检查一份 Coverage Proof。
///
/// 检查器只读取公开输入：证明对象、原始模块字节和插桩模块字节。所有身份、
/// 擦除结果和覆盖见证都从字节重算；证明里的数值只作为**待核对声明**。
/// 覆盖见证由本包的第二扫描器重算，不调用 `@verify.coverage_evidence`；
/// 独立验证仍由 `@verify.verify` 执行。结果只有 `verified` 或
/// `counterexample`；格式不支持与资源不足在解析阶段分别返回
/// `ProofUnsupported` / `ProofResourceLimit`，不会伪装成已验证。
pub fn check_coverage(
  proof : CoverageProof,
  original : Bytes,
  metered : Bytes,
) -> ProofCheck {
  let original_sha = second_sha256_hex(original)
  let metered_sha = second_sha256_hex(metered)
  let passed : Array[String] = []
  if proof.artifact.original_sha256 != original_sha {
    return counterexample(
      "PR-101",
      -1,
      "artifact original_sha256 does not match the supplied original bytes",
      proof,
      original_sha,
      metered_sha,
      proof.artifact.erased_sha256,
      passed,
    )
  }
  if proof.artifact.metered_sha256 != metered_sha {
    return counterexample(
      "PR-101",
      -1,
      "artifact metered_sha256 does not match the supplied metered bytes",
      proof,
      original_sha,
      metered_sha,
      proof.artifact.erased_sha256,
      passed,
    )
  }
  passed.push("PB-101")
  let original_module = @wasm.decode_module(original) catch {
    _ =>
      return coverage_unknown(
        "cannot decode the original module", proof, original_sha, metered_sha, passed,
      )
  }
  let metered_module = @wasm.decode_module(metered) catch {
    _ =>
      return coverage_unknown(
        "cannot decode the metered module", proof, original_sha, metered_sha, passed,
      )
  }
  match second_decode_check(original, original_module) {
    Some(msg) =>
      return coverage_unknown(
        "original module: " + msg,
        proof,
        original_sha,
        metered_sha,
        passed,
      )
    None => ()
  }
  match second_decode_check(metered, metered_module) {
    Some(msg) =>
      return coverage_unknown(
        "metered module: " + msg,
        proof,
        original_sha,
        metered_sha,
        passed,
      )
    None => ()
  }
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
    let detail = match first {
      Some(v) => v.code + " " + v.message
      None => "verification failed"
    }
    return counterexample(
      "PR-102",
      first_func(report),
      "independent verification failed: " + detail,
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  if report.verification_level != "original-bound" {
    return counterexample(
      "PR-102",
      -1,
      "independent verification is " +
      report.verification_level +
      ", not original-bound",
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  passed.push("PB-102")
  let second = match second_coverage_evidence(metered) {
    Some(e) => e
    None =>
      return counterexample(
        "PR-103",
        -1,
        "cannot recompute erased bytes with the second scanner",
        proof,
        original_sha,
        metered_sha,
        report.erased_sha256,
        passed,
      )
  }
  if report.erased_sha256 != second.erased_sha256 {
    return counterexample(
      "PR-103",
      -1,
      "verifier and second scanner disagree on erased_sha256",
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  if proof.artifact.erased_sha256 != second.erased_sha256 {
    return counterexample(
      "PR-103",
      -1,
      "artifact erased_sha256 does not match independent erasure: " +
      second.erased_sha256,
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  match second_coverage_structure_error(original, second) {
    Some((func, message)) =>
      return counterexample(
        "PR-103",
        func,
        "erased business structure differs from the original: " + message,
        proof,
        original_sha,
        metered_sha,
        report.erased_sha256,
        passed,
      )
    None => ()
  }
  passed.push("PB-103")
  let m = metered_module
  let cert = match find_certificate(m) {
    Some(c) => c
    None =>
      return counterexample(
        "PR-104",
        -1,
        "metered module has no liwenfuel.cert receipt",
        proof,
        original_sha,
        metered_sha,
        report.erased_sha256,
        passed,
      )
  }
  let cm = @cost.default_cost_model()
  let rs = @cost.ruleset(cm)
  let identity_error = check_identity(
    proof.artifact,
    cert,
    rs,
    original_sha,
    report.erased_sha256,
  )
  match identity_error {
    Some(msg) =>
      return counterexample(
        "PR-104",
        -1,
        msg,
        proof,
        original_sha,
        metered_sha,
        report.erased_sha256,
        passed,
      )
    None => ()
  }
  passed.push("PB-104")
  let evidence = second.witnesses
  if second.invariant_errors.length() > 0 {
    let (func, message) = second.invariant_errors[0]
    return counterexample(
      "PR-105",
      func,
      "second coverage scan: " + message,
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  if proof.functions.length() != evidence.length() {
    return counterexample(
      "PR-105",
      -1,
      "proof has " +
      proof.functions.length().to_string() +
      " function witnesses, independent scan has " +
      evidence.length().to_string(),
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  if report.functions_checked != evidence.length() {
    return counterexample(
      "PR-105",
      -1,
      "verification checked " +
      report.functions_checked.to_string() +
      " functions, coverage evidence has " +
      evidence.length().to_string(),
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  let mut total_charges = 0
  let mut max_segment_cost = 0
  let mut i = 0
  while i < evidence.length() {
    let want = proof.functions[i]
    let got = evidence[i]
    if want.func != got.func {
      return counterexample(
        "PR-105",
        got.func,
        "witness function index " +
        want.func.to_string() +
        " != " +
        got.func.to_string(),
        proof,
        original_sha,
        metered_sha,
        report.erased_sha256,
        passed,
      )
    }
    let field_error = function_mismatch(want, got)
    match field_error {
      Some((field, want_text, got_text)) =>
        return counterexample(
          "PR-105",
          got.func,
          "function " +
          got.func.to_string() +
          " witness " +
          field +
          " is " +
          want_text +
          ", independent scan gives " +
          got_text,
          proof,
          original_sha,
          metered_sha,
          report.erased_sha256,
          passed,
        )
      None => ()
    }
    total_charges = total_charges + got.charges
    if got.max_segment_cost > max_segment_cost {
      max_segment_cost = got.max_segment_cost
    }
    i = i + 1
  }
  if proof.charge_points != total_charges {
    return counterexample(
      "PR-105",
      -1,
      "proof charge_points " +
      proof.charge_points.to_string() +
      " != independent total " +
      total_charges.to_string(),
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  if proof.max_segment_cost != max_segment_cost {
    return counterexample(
      "PR-105",
      -1,
      "proof max_segment_cost " +
      proof.max_segment_cost.to_string() +
      " != independent maximum " +
      max_segment_cost.to_string(),
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  if report.charge_points != total_charges {
    return counterexample(
      "PR-105",
      -1,
      "verification charge_points " +
      report.charge_points.to_string() +
      " != coverage witness total " +
      total_charges.to_string(),
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  if report.max_segment_cost != max_segment_cost {
    return counterexample(
      "PR-105",
      -1,
      "verification max_segment_cost " +
      report.max_segment_cost.to_string() +
      " != coverage witness maximum " +
      max_segment_cost.to_string(),
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  passed.push("PB-105")
  let recomputed_id = second_sha256_hex(@utf8.encode(proof.canonical_body()))
  if proof.proof_sha256 != recomputed_id {
    return counterexample(
      "PR-106",
      -1,
      "proof_sha256 does not match the canonical proof body",
      proof,
      original_sha,
      metered_sha,
      report.erased_sha256,
      passed,
    )
  }
  passed.push("PB-106")
  {
    result: "verified",
    code: "",
    func: -1,
    message: "",
    proof_sha256: proof.proof_sha256,
    original_sha256: original_sha,
    metered_sha256: metered_sha,
    erased_sha256: report.erased_sha256,
    checks: passed,
  }
}

///|
/// 比对证明声明、收据和本地规则身份。返回第一条不一致的说明。
fn check_identity(
  a : ProofArtifact,
  cert : @cert.Certificate,
  rs : @cost.RuleSet,
  original_sha : String,
  erased_sha : String,
) -> String? {
  if cert.orig_sha256 != original_sha {
    return Some("receipt orig_sha256 does not match the original bytes")
  }
  if cert.erased_sha256 != erased_sha {
    return Some("receipt erased_sha256 does not match independent erasure")
  }
  if a.original_sha256 != cert.orig_sha256 {
    return Some("artifact original_sha256 does not match the receipt")
  }
  if a.erased_sha256 != cert.erased_sha256 {
    return Some("artifact erased_sha256 does not match the receipt")
  }
  if cert.cost_model_id != rs.cost_model_id ||
    a.cost_model_id != rs.cost_model_id {
    return Some("cost_model_id does not match " + rs.cost_model_id)
  }
  if cert.rule_id != rs.rule_id || a.rule_id != rs.rule_id {
    return Some("rule_id does not match " + rs.rule_id)
  }
  if cert.rule_sha256 != rs.rule_sha256 || a.rule_sha256 != rs.rule_sha256 {
    return Some("rule_sha256 does not match the local cost-v1 rule")
  }
  if cert.ruleset_sha256 != rs.ruleset_sha256 ||
    a.ruleset_sha256 != rs.ruleset_sha256 {
    return Some("ruleset_sha256 does not match the local rule set")
  }
  if cert.support_profile != rs.profile_version ||
    a.support_profile != rs.profile_version {
    return Some("support_profile does not match " + rs.profile_version)
  }
  if cert.support_profile_sha256 != rs.support_profile_sha256 ||
    a.support_profile_sha256 != rs.support_profile_sha256 {
    return Some("support_profile_sha256 does not match the local profile")
  }
  if cert.abi_version != rs.abi_version || a.abi_version != rs.abi_version {
    return Some("abi_version does not match " + rs.abi_version)
  }
  if cert.abi_sha256 != rs.abi_sha256 || a.abi_sha256 != rs.abi_sha256 {
    return Some("abi_sha256 does not match the local ABI")
  }
  if a.enforcement != cert.enforcement {
    return Some("artifact enforcement does not match the receipt")
  }
  if cert.enforcement != "strict" && cert.enforcement != "bounded_lazy" {
    return Some("receipt enforcement is not a declared strategy")
  }
  if a.policy != cert.policy {
    return Some("artifact policy does not match the receipt")
  }
  if cert.policy != "eager" && cert.policy != "lazy" {
    return Some("receipt policy is not a declared strategy")
  }
  if a.emit != cert.emit {
    return Some("artifact emit does not match the receipt")
  }
  if cert.emit != "inline" && cert.emit != "call" {
    return Some("receipt emit mode is not a declared mode")
  }
  None
}

///|
/// 比较一个函数的全部见证字段。
fn function_mismatch(
  want : ProofFunction,
  got : SecondCoverage,
) -> (String, String, String)? {
  if want.erased_instructions != got.erased_instructions {
    return Some(
      (
        "erased_instructions",
        want.erased_instructions.to_string(),
        got.erased_instructions.to_string(),
      ),
    )
  }
  if want.segments != got.segments {
    return Some(
      ("segments", want.segments.to_string(), got.segments.to_string()),
    )
  }
  if want.charges != got.charges {
    return Some(("charges", want.charges.to_string(), got.charges.to_string()))
  }
  if want.charge_total != got.charge_total {
    return Some(
      (
        "charge_total",
        want.charge_total.to_string(),
        got.charge_total.to_string(),
      ),
    )
  }
  if want.max_segment_cost != got.max_segment_cost {
    return Some(
      (
        "max_segment_cost",
        want.max_segment_cost.to_string(),
        got.max_segment_cost.to_string(),
      ),
    )
  }
  if want.dynamic_calls != got.dynamic_calls {
    return Some(
      (
        "dynamic_calls",
        want.dynamic_calls.to_string(),
        got.dynamic_calls.to_string(),
      ),
    )
  }
  if want.dynamic_sites != got.dynamic_sites {
    return Some(
      (
        "dynamic_sites",
        want.dynamic_sites.to_string(),
        got.dynamic_sites.to_string(),
      ),
    )
  }
  if want.segments_sha256 != got.segments_sha256 {
    return Some(("segments_sha256", want.segments_sha256, got.segments_sha256))
  }
  if want.charges_sha256 != got.charges_sha256 {
    return Some(("charges_sha256", want.charges_sha256, got.charges_sha256))
  }
  if want.dynamic_sha256 != got.dynamic_sha256 {
    return Some(("dynamic_sha256", want.dynamic_sha256, got.dynamic_sha256))
  }
  None
}

///|
fn coverage_unknown(
  message : String,
  proof : CoverageProof,
  original_sha : String,
  metered_sha : String,
  passed : Array[String],
) -> ProofCheck {
  {
    result: "unknown-format",
    code: "PF-004",
    func: -1,
    message,
    proof_sha256: proof.proof_sha256,
    original_sha256: original_sha,
    metered_sha256: metered_sha,
    erased_sha256: "",
    checks: passed,
  }
}

///|
fn counterexample(
  code : String,
  func : Int32,
  message : String,
  proof : CoverageProof,
  original_sha : String,
  metered_sha : String,
  erased_sha : String,
  passed : Array[String],
) -> ProofCheck {
  {
    result: "counterexample",
    code,
    func,
    message,
    proof_sha256: proof.proof_sha256,
    original_sha256: original_sha,
    metered_sha256: metered_sha,
    erased_sha256: erased_sha,
    checks: passed,
  }
}

///|
fn first_func(report : @verify.VerifyReport) -> Int32 {
  match report.violations.get(0) {
    Some(v) => v.func
    None => -1
  }
}
