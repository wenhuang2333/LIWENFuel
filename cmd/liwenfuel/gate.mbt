///|
/// `proof-gate <policy.json> <proof.json> <original.wasm> [<metered.wasm>]`：
/// CI 版本与证明门禁（远期规划 §6.2）。
///
/// Coverage 证明需要第 4 个位置参数（插桩模块）；Bound 证明只需要原件。
/// 退出码：0 准入，3 拒绝，6 未知格式，7 资源上限，2 畸形输入，1 用法错误。

///|
async fn cmd_proof_gate(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  let positional = opts.positional
  if positional.length() != 3 && positional.length() != 4 {
    eprintln(
      "usage: liwenfuel proof-gate <policy.json> <proof.json> <original.wasm> [<metered.wasm>] [--json] [-o FILE]",
    )
    return 1
  }
  let policy = match read_input(positional[0]) {
    Some(b) => @utf8.decode_lossy(b)
    None => return 2
  }
  let proof = match read_input(positional[1]) {
    Some(b) => @utf8.decode_lossy(b)
    None => return 2
  }
  let original = match read_input(positional[2]) {
    Some(b) => b
    None => return 2
  }
  let metered = if positional.length() == 4 {
    match read_input(positional[3]) {
      Some(b) => Some(b)
      None => return 2
    }
  } else {
    None
  }
  let report = try @gate.evaluate(policy, proof, original, metered) catch {
    @gate.GateError::GateMalformed(msg) => {
      println(gate_error_json("malformed", "PG-E001", msg))
      return 2
    }
    @gate.GateError::GateUnsupported(msg) => {
      println(gate_error_json("unknown-format", "PG-E002", msg))
      return 6
    }
    @gate.GateError::GateResourceLimit(msg) => {
      println(gate_error_json("resource-limit", "PG-E003", msg))
      return 7
    }
  } noraise {
    r => r
  }
  let text = report.to_json() + "\n"
  let code = gate_exit(report)
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the gate report file")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gate_summary(report)
      }
    }
    _ => if opts.json { println(text) } else { print_gate_summary(report) }
  }
  code
}

///|
fn gate_exit(report : @gate.GateReport) -> Int32 {
  if report.decision == "admitted" {
    0
  } else {
    match report.check_result {
      "unknown-format" => 6
      "resource-limit" => 7
      "malformed" => 2
      _ => 3
    }
  }
}

///|
fn gate_error_json(result : String, code : String, message : String) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"proof-gate-error-v1\",\n")
  b.write_string("  \"result\": " + json_q_gate(result) + ",\n")
  b.write_string("  \"code\": " + json_q_gate(code) + ",\n")
  b.write_string("  \"message\": " + json_q_gate(message) + "\n")
  b.write_string("}")
  b.to_string()
}

///|
fn print_gate_summary(report : @gate.GateReport) -> Unit {
  println("proof-gate: " + report.decision + " (" + report.check_result + ")")
  println("  proposition=" + report.proposition)
  println("  policy_sha256=" + report.policy_sha256)
  match report.proof_sha256 {
    Some(value) => println("  proof_sha256=" + value)
    None => println("  proof_sha256=null")
  }
  match report.format {
    Some(value) => println("  format=" + value)
    None => println("  format=null")
  }
  match report.artifact {
    Some(artifact) =>
      println(
        "  rule " +
        artifact.cost_model_id +
        " rule_id=" +
        artifact.rule_id +
        " profile=" +
        artifact.support_profile +
        " abi=" +
        artifact.abi_version,
      )
    None => ()
  }
  for check in report.checks {
    if check.status != "pass" {
      println("  " + check.id + " " + check.status + ": " + check.detail)
    }
  }
  for mismatch in report.mismatches {
    println(
      "  " +
      mismatch.field +
      ": expected " +
      mismatch.expected +
      ", got " +
      mismatch.actual,
    )
  }
}

///|
fn json_q_gate(s : String) -> String {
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
