///|
/// `receipt-status <metered.wasm> [--original in.wasm] [--json] [-o FILE]`：
/// 把模块内 `liwenfuel.cert` 的**历史记录**与**当前准入**分开报告。
///
/// 远期规划 §6.3 要求旧收据选择其声明版本的检查器，并对不再接受的规则
/// 分别显示历史验证结果和当前准入决定。当前没有为旧规则保留可执行的检查器，
/// 因此这里把历史一侧如实标为“记录未重验”（`recorded-not-reverified`）：
/// 证书字段是签发时的记录，不由本命令重放；当前一侧始终用本构建的
/// `cost-v1` 规则与验证器重新计算。
///
/// 退出码：
/// - 0：当前准入为 `admitted`（规则身份是当前规则，且提供原模块后完整验证通过）
/// - 2：输入被拒绝（不是模块、无证书、证书不严格、多个证书节）
/// - 3：当前不准入（`historical-only` / `structural-only` / `rejected`）

///|
async fn cmd_receipt_status(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel receipt-status <metered.wasm|-> [--original in.wasm] [--json] [-o FILE]",
    )
    return 1
  }
  let path = opts.positional[0]
  let bytes = match read_input_or_stdin(path) {
    Some(value) => value
    None => return 2
  }
  let artifact_sha = @cert.sha256_hex(bytes)
  let wasm_module = try @wasm.decode_module(bytes) catch {
    err => {
      eprintln("receipt-status: cannot decode module: " + err.describe())
      return 2
    }
  } noraise {
    m => m
  }
  let mut cert_payload : Bytes? = None
  let mut cert_sections = 0
  for section in wasm_module.customs {
    if section.name == @cert.CERT_SECTION_NAME {
      cert_payload = Some(section.payload)
      cert_sections = cert_sections + 1
    }
  }
  if cert_sections == 0 {
    eprintln("receipt-status: no liwenfuel.cert custom section in " + path)
    return 2
  }
  if cert_sections > 1 {
    eprintln(
      "receipt-status: " +
      cert_sections.to_string() +
      " liwenfuel.cert sections found; require exactly one",
    )
    return 2
  }
  let cert = match cert_payload {
    None => {
      eprintln("receipt-status: no liwenfuel.cert custom section in " + path)
      return 2
    }
    Some(payload) => {
      let parsed = try @cert.parse_certificate_strict(payload) catch {
        e => {
          eprintln(
            "receipt-status: certificate rejected: " + cert_error_text(e),
          )
          return 2
        }
      } noraise {
        c => c
      }
      parsed
    }
  }
  let current = @cost.ruleset(@cost.default_cost_model())
  let supported = @cost.verifier_supports(cert.cost_model_id)
  let mismatches = cert_mismatches(cert, current)
  let rule_current = supported && mismatches.length() == 0
  let original = match opts.original {
    Some(original_path) => {
      if path == "-" && original_path == "-" {
        eprintln("module and --original cannot both read standard input")
        return 1
      }
      match read_input_or_stdin(original_path) {
        Some(value) => Some(value)
        None => return 2
      }
    }
    None => None
  }
  let cfg = @verify.VerifyConfig::{
    exact: false,
    cost: @cost.default_cost_model(),
    prefix: "__lf_",
    check_lazy: false,
    check_points: true,
  }
  let check = @verify.verify(bytes, original, cfg)
  let decision = if !rule_current {
    "historical-only"
  } else if check.ok {
    if original is Some(_) {
      "admitted"
    } else {
      "structural-only"
    }
  } else {
    "rejected"
  }
  let reasons : Array[String] = []
  if !supported {
    reasons.push(
      "declared cost_model_id " +
      cert.cost_model_id +
      " is not supported by this verifier (" +
      @cost.support_status(cert.cost_model_id) +
      ")",
    )
  }
  for (field, declared, wanted) in mismatches {
    reasons.push(
      field + " differs: declared=" + declared + " current=" + wanted,
    )
  }
  if decision == "structural-only" {
    reasons.push(
      "no --original supplied: erase equivalence and original binding were not checked",
    )
  }
  if decision == "rejected" {
    reasons.push(
      "the current verifier reported " +
      check.violations.length().to_string() +
      " violation(s)",
    )
  }
  let text = receipt_status_json(
      cert,
      current,
      artifact_sha,
      supported,
      mismatches,
      check.ok,
      check.verification_level,
      check.violations,
      original is Some(_),
      decision,
      reasons,
    ) +
    "\n"
  if emit_receipt_status(opts, text, fn() {
      print_receipt_status_summary(
        cert,
        current,
        artifact_sha,
        decision,
        mismatches,
        check.violations.length(),
      )
    }) {
    return 2
  }
  if decision == "admitted" {
    0
  } else {
    3
  }
}

///|
/// 输出 JSON 或人类摘要；返回 `true` 表示写文件失败。
async fn emit_receipt_status(
  opts : Opts,
  text : String,
  summary : () -> Unit,
) -> Bool {
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the receipt status report")
        return true
      }
      if opts.json {
        @asyncstdio.stdout.write(@utf8.encode(text))
      } else {
        summary()
      }
    }
    _ =>
      if opts.json {
        @asyncstdio.stdout.write(@utf8.encode(text))
      } else {
        summary()
      }
  }
  false
}

///|
/// 声明身份与当前规则集的逐字段差异（字段名、声明值、当前值）。
fn cert_mismatches(
  cert : @cert.Certificate,
  current : @cost.RuleSet,
) -> Array[(String, String, String)] {
  let out : Array[(String, String, String)] = []
  if cert.cost_model_id != current.cost_model_id {
    out.push(("cost_model_id", cert.cost_model_id, current.cost_model_id))
  }
  if cert.rule_id != current.rule_id {
    out.push(("rule_id", cert.rule_id, current.rule_id))
  }
  if cert.rule_sha256 != current.rule_sha256 {
    out.push(("rule_sha256", cert.rule_sha256, current.rule_sha256))
  }
  if cert.dynamic_cost_sha256 != current.dynamic_cost_sha256 {
    out.push(
      (
        "dynamic_cost_sha256",
        cert.dynamic_cost_sha256,
        current.dynamic_cost_sha256,
      ),
    )
  }
  if cert.policy_sha256 != current.policy_sha256 {
    out.push(("policy_sha256", cert.policy_sha256, current.policy_sha256))
  }
  if cert.support_profile_sha256 != current.support_profile_sha256 {
    out.push(
      (
        "support_profile_sha256",
        cert.support_profile_sha256,
        current.support_profile_sha256,
      ),
    )
  }
  if cert.abi_sha256 != current.abi_sha256 {
    out.push(("abi_sha256", cert.abi_sha256, current.abi_sha256))
  }
  if cert.ruleset_sha256 != current.ruleset_sha256 {
    out.push(("ruleset_sha256", cert.ruleset_sha256, current.ruleset_sha256))
  }
  if cert.support_profile != current.profile_version {
    out.push(("support_profile", cert.support_profile, current.profile_version))
  }
  if cert.abi_version != current.abi_version {
    out.push(("abi_version", cert.abi_version, current.abi_version))
  }
  out
}

///|
fn receipt_status_json(
  cert : @cert.Certificate,
  current : @cost.RuleSet,
  artifact_sha : String,
  supported : Bool,
  mismatches : Array[(String, String, String)],
  check_ok : Bool,
  verification_level : String,
  violations : Array[@verify.Violation],
  original_checked : Bool,
  decision : String,
  reasons : Array[String],
) -> String {
  let w = StringBuilder()
  w.write_string("{\n")
  w.write_string("  \"schema_version\": \"receipt-status-v1\",\n")
  w.write_string("  \"spec\": \"LFS-1\",\n")
  w.write_string("  \"artifact_sha256\": " + json_q(artifact_sha) + ",\n")
  w.write_string("  \"declared\": {\n")
  w.write_string(
    "    \"schema_version\": " + json_q(cert.schema_version) + ",\n",
  )
  w.write_string("    \"spec_version\": " + json_q(cert.spec_version) + ",\n")
  w.write_string("    \"tool\": " + json_q(cert.tool) + ",\n")
  w.write_string("    \"cost_model_id\": " + json_q(cert.cost_model_id) + ",\n")
  w.write_string(
    "    \"support_profile\": " + json_q(cert.support_profile) + ",\n",
  )
  w.write_string(
    "    \"support_profile_sha256\": " +
    json_q(cert.support_profile_sha256) +
    ",\n",
  )
  w.write_string("    \"abi_version\": " + json_q(cert.abi_version) + ",\n")
  w.write_string("    \"abi_sha256\": " + json_q(cert.abi_sha256) + ",\n")
  w.write_string("    \"rule_id\": " + json_q(cert.rule_id) + ",\n")
  w.write_string("    \"rule_sha256\": " + json_q(cert.rule_sha256) + ",\n")
  w.write_string(
    "    \"dynamic_cost_sha256\": " + json_q(cert.dynamic_cost_sha256) + ",\n",
  )
  w.write_string("    \"policy_sha256\": " + json_q(cert.policy_sha256) + ",\n")
  w.write_string(
    "    \"ruleset_sha256\": " + json_q(cert.ruleset_sha256) + ",\n",
  )
  w.write_string("    \"enforcement\": " + json_q(cert.enforcement) + ",\n")
  w.write_string("    \"policy\": " + json_q(cert.policy) + ",\n")
  w.write_string("    \"emit\": " + json_q(cert.emit) + ",\n")
  w.write_string("    \"start_fuel\": " + cert.start_fuel.to_string() + ",\n")
  w.write_string(
    "    \"max_segment_cost\": " + cert.max_segment_cost.to_string() + ",\n",
  )
  w.write_string(
    "    \"max_overrun_fuel\": " + cert.max_overrun_fuel.to_string() + ",\n",
  )
  w.write_string(
    "    \"opcode_coverage\": " + cert.opcode_coverage.to_string() + ",\n",
  )
  w.write_string(
    "    \"charge_points\": " + cert.charge_points.to_string() + ",\n",
  )
  w.write_string("    \"orig_sha256\": " + json_q(cert.orig_sha256) + ",\n")
  w.write_string("    \"erased_sha256\": " + json_q(cert.erased_sha256) + "\n")
  w.write_string("  },\n")
  w.write_string("  \"current\": {\n")
  w.write_string(
    "    \"cost_model_id\": " + json_q(current.cost_model_id) + ",\n",
  )
  w.write_string(
    "    \"support_profile\": " + json_q(current.profile_version) + ",\n",
  )
  w.write_string(
    "    \"support_profile_sha256\": " +
    json_q(current.support_profile_sha256) +
    ",\n",
  )
  w.write_string("    \"abi_version\": " + json_q(current.abi_version) + ",\n")
  w.write_string("    \"abi_sha256\": " + json_q(current.abi_sha256) + ",\n")
  w.write_string("    \"rule_id\": " + json_q(current.rule_id) + ",\n")
  w.write_string("    \"rule_sha256\": " + json_q(current.rule_sha256) + ",\n")
  w.write_string(
    "    \"ruleset_sha256\": " + json_q(current.ruleset_sha256) + "\n",
  )
  w.write_string("  },\n")
  w.write_string(
    "  \"declared_cost_model_supported\": " + bool_json(supported) + ",\n",
  )
  w.write_string(
    "  \"declared_rule_is_current\": " +
    bool_json(supported && mismatches.length() == 0) +
    ",\n",
  )
  w.write_string("  \"mismatches\": [")
  let mut first = true
  for (field, declared, wanted) in mismatches {
    if first {
      w.write_string("\n")
      first = false
    } else {
      w.write_string(",\n")
    }
    w.write_string(
      "    { \"field\": " +
      json_q(field) +
      ", \"declared\": " +
      json_q(declared) +
      ", \"current\": " +
      json_q(wanted) +
      " }",
    )
  }
  if !first {
    w.write_string("\n  ")
  }
  w.write_string("],\n")
  w.write_string("  \"historical\": {\n")
  w.write_string("    \"checker\": \"cert-v1\",\n")
  w.write_string("    \"result\": \"recorded-not-reverified\"\n")
  w.write_string("  },\n")
  w.write_string("  \"current_admission\": {\n")
  w.write_string("    \"decision\": " + json_q(decision) + ",\n")
  w.write_string(
    "    \"original_checked\": " + bool_json(original_checked) + ",\n",
  )
  w.write_string(
    "    \"verification_level\": " + json_q(verification_level) + ",\n",
  )
  w.write_string("    \"check_ok\": " + bool_json(check_ok) + ",\n")
  w.write_string("    \"reasons\": [")
  let mut first_reason = true
  for reason in reasons {
    if first_reason {
      w.write_string("\n")
      first_reason = false
    } else {
      w.write_string(",\n")
    }
    w.write_string("      " + json_q(reason))
  }
  if !first_reason {
    w.write_string("\n    ")
  }
  w.write_string("],\n")
  w.write_string("    \"violations\": [")
  let mut first_violation = true
  for v in violations {
    if first_violation {
      w.write_string("\n")
      first_violation = false
    } else {
      w.write_string(",\n")
    }
    w.write_string(@facade.violation_json(v.code, v.func, v.offset, v.message))
  }
  if !first_violation {
    w.write_string("\n    ")
  }
  w.write_string("]\n")
  w.write_string("  }\n")
  w.write_string("}")
  w.to_string()
}

///|
fn print_receipt_status_summary(
  cert : @cert.Certificate,
  current : @cost.RuleSet,
  artifact_sha : String,
  decision : String,
  mismatches : Array[(String, String, String)],
  violation_count : Int32,
) -> Unit {
  println("receipt-status: " + decision)
  println("  artifact_sha256=" + artifact_sha)
  println(
    "  declared: " +
    cert.cost_model_id +
    " rule_id=" +
    cert.rule_id +
    " ruleset_sha256=" +
    cert.ruleset_sha256 +
    " tool=" +
    cert.tool,
  )
  println("  historical: recorded-not-reverified (cert-v1)")
  println(
    "  current: " +
    current.cost_model_id +
    " rule_id=" +
    current.rule_id +
    " ruleset_sha256=" +
    current.ruleset_sha256,
  )
  if mismatches.length() > 0 {
    let names : Array[String] = []
    for (field, _, _) in mismatches {
      names.push(field)
    }
    println("  mismatched_fields=" + names.join(","))
  }
  if violation_count > 0 {
    println("  current_violations=" + violation_count.to_string())
  }
}

///|
fn cert_error_text(err : @cert.CertError) -> String {
  match err {
    @cert.CertError::CertTooLarge =>
      "payload exceeds the certificate size limit"
    @cert.CertError::CertNotUtf8 => "payload is not valid UTF-8"
    @cert.CertError::CertNotCanonical(reason) => "not canonical: " + reason
    @cert.CertError::CertMissingField(field) => "missing field " + field
    @cert.CertError::CertBadField(field, reason) =>
      "bad field " + field + ": " + reason
  }
}
