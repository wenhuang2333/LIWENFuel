///|
/// `abi-boundary <original.wasm> <metered.wasm> <contract.json> <map.json>
/// --export NAME --fuel N`：C2 组件边界检查点的静态原型。
///
/// 退出码：0 准入，3 拒绝，6 unknown-format，7 resource-limit，2 malformed，
/// 1 用法错误。

///|
async fn cmd_abi_boundary(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 4 {
    eprintln(
      "usage: liwenfuel abi-boundary <original.wasm> <metered.wasm> <contract.json> <map.json> --export NAME --fuel N [--json] [-o FILE]",
    )
    return 1
  }
  let export_name = match opts.export_name {
    Some(name) => name
    None => {
      eprintln("abi-boundary requires --export NAME")
      return 1
    }
  }
  let budget = match opts.fuel {
    Some(value) => value
    None => {
      eprintln("abi-boundary requires --fuel N")
      return 1
    }
  }
  if budget < 0L {
    eprintln("--fuel must be non-negative")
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
  let report = try
    @abi.analyse_boundary(original, metered, contract, map, export_name, budget)
  catch {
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
  let code = if report.result == "admitted" { 0 } else { 3 }
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the boundary report file")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_boundary_summary(report)
      }
    }
    _ => if opts.json { println(text) } else { print_boundary_summary(report) }
  }
  code
}

///|
fn print_boundary_summary(report : @abi.AbiBoundaryReport) -> Unit {
  println(
    "canonical-abi-boundary: " +
    report.result +
    " (export=" +
    report.export_name +
    ")",
  )
  println("  invocation_id=" + report.invocation_id)
  println(
    "  budget=" +
    report.budget.to_string() +
    " precharged_reachable=" +
    report.totals.precharged_fuel.to_string(),
  )
  println(
    "  reachable=" +
    report.totals.reachable_functions.to_string() +
    " attributed=" +
    report.totals.attributed_functions.to_string() +
    " conversions=" +
    report.totals.conversion_functions.to_string(),
  )
  for check in report.checks {
    if check.status != "pass" {
      println("  " + check.id + " " + check.status + ": " + check.detail)
    }
  }
  println("  abi_report_sha256=" + report.abi_report_sha256)
}
