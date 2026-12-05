///|
/// `abi-meter <original.wasm> <metered.wasm> <contract.json> <map.json>`：
/// C1 Canonical ABI 生成物计量归属的 CLI 入口（远期规划 §3.3 C1）。
///
/// 退出码：0 complete，3 incomplete/rejected，6 unknown-format，
/// 7 resource-limit，2 malformed，1 用法错误。
async fn cmd_abi_meter(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 4 {
    eprintln(
      "usage: liwenfuel abi-meter <original.wasm> <metered.wasm> <contract.json> <map.json> [--json] [-o FILE]",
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
  let contract = match read_input(opts.positional[2]) {
    Some(b) => @utf8.decode_lossy(b)
    None => return 2
  }
  let map = match read_input(opts.positional[3]) {
    Some(b) => @utf8.decode_lossy(b)
    None => return 2
  }
  let report = try @abi.analyse(original, metered, contract, map) catch {
    @abi.AbiError::AbiMalformed(msg) => {
      println(abi_error_json("malformed", "AB-E001", msg))
      return 2
    }
    @abi.AbiError::AbiUnsupported(msg) => {
      println(abi_error_json("unknown-format", "AB-E002", msg))
      return 6
    }
    @abi.AbiError::AbiResourceLimit(msg) => {
      println(abi_error_json("resource-limit", "AB-E003", msg))
      return 7
    }
  } noraise {
    r => r
  }
  let text = report.to_json() + "\n"
  let code = if report.result == "complete" { 0 } else { 3 }
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the report file")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_abi_summary(report)
      }
    }
    _ => if opts.json { println(text) } else { print_abi_summary(report) }
  }
  code
}

///|
fn abi_error_json(result : String, code : String, message : String) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"canonical-abi-error-v1\",\n")
  b.write_string("  \"proposition\": \"canonical-abi-metering\",\n")
  b.write_string("  \"result\": " + json_q_abi(result) + ",\n")
  b.write_string("  \"code\": " + json_q_abi(code) + ",\n")
  b.write_string("  \"message\": " + json_q_abi(message) + "\n")
  b.write_string("}")
  b.to_string()
}

///|
fn print_abi_summary(report : @abi.AbiReport) -> Unit {
  println("canonical-abi: " + report.result)
  println("  contract_sha256=" + report.artifact.contract_sha256)
  println(
    "  functions=" +
    report.totals.functions.to_string() +
    " attributed=" +
    report.totals.attributed_functions.to_string() +
    " unattributed=" +
    report.totals.unattributed_functions.to_string(),
  )
  for ledger in report.ledgers {
    println(
      "  role " +
      ledger.role +
      " functions=" +
      int_array_text(ledger.functions) +
      " segments=" +
      ledger.segments.to_string() +
      " charge_points=" +
      ledger.charge_points.to_string() +
      " precharged_fuel=" +
      ledger.precharged_fuel.to_string() +
      " dynamic_sites=" +
      ledger.dynamic_sites.to_string(),
    )
  }
  if report.unattributed.length() > 0 {
    println(
      "  unattributed functions: " +
      int_array_text(report.unattributed.map(fn(item) { item.index })),
    )
  }
  println(
    "  totals segments=" +
    report.totals.segments.to_string() +
    " charge_points=" +
    report.totals.charge_points.to_string() +
    " precharged_fuel=" +
    report.totals.precharged_fuel.to_string() +
    " dynamic_sites=" +
    report.totals.dynamic_sites.to_string() +
    " host_imports=" +
    report.totals.host_imports.to_string(),
  )
  for check in report.checks {
    if check.status != "pass" {
      println("  " + check.id + " " + check.status + ": " + check.detail)
    }
  }
  println("  report_sha256=" + report.report_sha256)
}

///|
fn int_array_text(items : Array[Int32]) -> String {
  let b = StringBuilder()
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
  b.to_string()
}

///|
fn json_q_abi(s : String) -> String {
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
