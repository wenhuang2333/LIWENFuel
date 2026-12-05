///|
/// `prove` 与 `check-proof`：Proof-Carrying Metering 的 Coverage Proof 原型。
///
/// - `prove <original.wasm> <metered.wasm> [-o proof.json]` 生成证明对象；
/// - `check-proof <proof.json> <original.wasm> <metered.wasm>` 独立检查。
///
/// 检查退出码：0 已验证，3 反例，6 未知格式，7 检查资源不足，2 输入拒绝。

///|
async fn cmd_prove(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 2 {
    eprintln(
      "usage: liwenfuel prove <original.wasm> <metered.wasm> [-o proof.json]",
    )
    return 1
  }
  let original = match read_input(opts.positional[0]) {
    Some(b) => b
    None => return 2
  }
  let metered = match read_input(opts.positional[1]) {
    Some(b) => b
    None => return 2
  }
  let proof = try @proof.prove_coverage(original, metered) catch {
    @proof.ProveError::ProveError(msg) => {
      eprintln("cannot prove coverage: " + msg)
      return 3
    }
  } noraise {
    p => p
  }
  let text = proof.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the proof file")
        return 2
      }
      println("proof_sha256=" + proof.proof_sha256)
    }
    _ =>
      if !write_text_atomic("-", text) {
        eprintln("cannot write the proof to stdout")
        return 2
      }
  }
  0
}

///|
fn cmd_check_proof(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 3 {
    eprintln(
      "usage: liwenfuel check-proof <proof.json> <original.wasm> <metered.wasm>",
    )
    return 1
  }
  let text = match read_input(opts.positional[0]) {
    Some(b) => @utf8.decode_lossy(b)
    None => return 2
  }
  let original = match read_input(opts.positional[1]) {
    Some(b) => b
    None => return 2
  }
  let metered = match read_input(opts.positional[2]) {
    Some(b) => b
    None => return 2
  }
  let proof = try @proof.parse_coverage_proof(text) catch {
    @proof.ProofError::ProofUnsupported(msg) => {
      println(proof_error_json("unknown-format", "PF-001", msg, "coverage"))
      return 6
    }
    @proof.ProofError::ProofResourceLimit(msg) => {
      println(proof_error_json("resource-limit", "PF-002", msg, "coverage"))
      return 7
    }
    @proof.ProofError::ProofMalformed(msg) => {
      println(proof_error_json("malformed", "PF-003", msg, "coverage"))
      return 2
    }
  } noraise {
    p => p
  }
  let check = @proof.check_coverage(proof, original, metered)
  println(proof_check_json(check, "coverage"))
  if check.result == "verified" {
    0
  } else {
    3
  }
}

///|
/// 检查器本次使用的假设集合；结果报告与证明对象使用同一组常量。
fn checker_assumptions(proposition : String) -> @proof.ProofAssumptions {
  if proposition == "bound" {
    @proof.bound_assumptions()
  } else {
    @proof.coverage_assumptions()
  }
}

///|
fn proof_check_json(check : @proof.ProofCheck, proposition : String) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"proof-check-v1\",\n")
  b.write_string("  \"proposition\": " + json_q(proposition) + ",\n")
  b.write_string("  \"result\": " + json_q(check.result) + ",\n")
  b.write_string("  \"proof_sha256\": " + json_q(check.proof_sha256) + ",\n")
  b.write_string("  \"artifact\": {\n")
  b.write_string(
    "    \"original_sha256\": " + json_q(check.original_sha256) + ",\n",
  )
  b.write_string(
    "    \"metered_sha256\": " + sha_or_null(check.metered_sha256) + ",\n",
  )
  b.write_string(
    "    \"erased_sha256\": " + sha_or_null(check.erased_sha256) + "\n",
  )
  b.write_string("  },\n")
  b.write_string("  \"checks\": [")
  let mut i = 0
  for c in check.checks {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(c))
    i = i + 1
  }
  b.write_string("],\n")
  b.write_string(
    "  \"assumptions\": " + checker_assumptions(proposition).to_json() + ",\n",
  )
  if check.result == "verified" {
    b.write_string("  \"counterexample\": null\n")
  } else {
    b.write_string("  \"counterexample\": {\n")
    b.write_string("    \"code\": " + json_q(check.code) + ",\n")
    b.write_string("    \"func\": " + check.func.to_string() + ",\n")
    b.write_string("    \"message\": " + json_q(check.message) + "\n")
    b.write_string("  }\n")
  }
  b.write_string("}")
  b.to_string()
}

///|
fn proof_error_json(
  result : String,
  code : String,
  message : String,
  proposition : String,
) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"proof-check-v1\",\n")
  b.write_string("  \"proposition\": " + json_q(proposition) + ",\n")
  b.write_string("  \"result\": " + json_q(result) + ",\n")
  b.write_string("  \"proof_sha256\": null,\n")
  b.write_string("  \"artifact\": null,\n")
  b.write_string("  \"checks\": [],\n")
  b.write_string(
    "  \"assumptions\": " + checker_assumptions(proposition).to_json() + ",\n",
  )
  b.write_string("  \"counterexample\": {\n")
  b.write_string("    \"code\": " + json_q(code) + ",\n")
  b.write_string("    \"func\": -1,\n")
  b.write_string("    \"message\": " + json_q(message) + "\n")
  b.write_string("  }\n")
  b.write_string("}")
  b.to_string()
}

///|
fn sha_or_null(s : String) -> String {
  if s.length() == 64 {
    json_q(s)
  } else {
    "null"
  }
}

///|
/// `prove-bound <original.wasm> --export NAME --param N:lo:hi [-o proof.json]`
/// 生成 Bound Proof v1。分析器不发明参数域：表达式用到的参数必须有约束。
async fn cmd_prove_bound(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel prove-bound <original.wasm> --export NAME --param N:lo:hi [-o proof.json]",
    )
    return 1
  }
  let export_name = match opts.export_name {
    Some(name) => name
    None => {
      eprintln("prove-bound requires --export NAME")
      return 1
    }
  }
  let constraints : Array[@symbolic.ParamConstraint] = []
  for spec in opts.params {
    match parse_param_spec(spec) {
      Some(c) => constraints.push(c)
      None => {
        eprintln("bad --param '" + spec + "'; expected idx:lo:hi")
        return 1
      }
    }
  }
  let original = match read_input(opts.positional[0]) {
    Some(b) => b
    None => return 2
  }
  let proof = try @proof.prove_bound(original, export_name, constraints) catch {
    @proof.ProveError::ProveError(msg) => {
      eprintln("cannot prove a bound: " + msg)
      return 3
    }
  } noraise {
    p => p
  }
  let text = proof.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the proof file")
        return 2
      }
      println("proof_sha256=" + proof.proof_sha256)
    }
    _ =>
      if !write_text_atomic("-", text) {
        eprintln("cannot write the proof to stdout")
        return 2
      }
  }
  0
}

///|
/// `check-bound-proof <proof.json> <original.wasm>` 独立检查 Bound Proof。
fn cmd_check_bound_proof(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 2 {
    eprintln("usage: liwenfuel check-bound-proof <proof.json> <original.wasm>")
    return 1
  }
  let text = match read_input(opts.positional[0]) {
    Some(b) => @utf8.decode_lossy(b)
    None => return 2
  }
  let original = match read_input(opts.positional[1]) {
    Some(b) => b
    None => return 2
  }
  let proof = try @proof.parse_bound_proof(text) catch {
    @proof.ProofError::ProofUnsupported(msg) => {
      println(proof_error_json("unknown-format", "PF-001", msg, "bound"))
      return 6
    }
    @proof.ProofError::ProofResourceLimit(msg) => {
      println(proof_error_json("resource-limit", "PF-002", msg, "bound"))
      return 7
    }
    @proof.ProofError::ProofMalformed(msg) => {
      println(proof_error_json("malformed", "PF-003", msg, "bound"))
      return 2
    }
  } noraise {
    p => p
  }
  let check = @proof.check_bound(proof, original)
  println(proof_check_json(check, "bound"))
  match check.result {
    "verified" => 0
    "counterexample" => 3
    "unknown-format" => 6
    "resource-limit" => 7
    _ => 3
  }
}
