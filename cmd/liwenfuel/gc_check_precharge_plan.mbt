///|
/// `gc-check-precharge-plan`：用第二实现独立重建预扣计划并逐字段比对。
///
/// 第二实现不调用第一实现的计划构造：它从独立重建的成本站点出发，自行
/// 判定检查点、单位、规则口径与总额。两份计划必须在状态、计数、总额、
/// 摘要与每个站点字段上一致，否则退出 3。检查不改变准入，也不签发收据。
///
/// 退出码：0 `verified`、3 `mismatch`、1 用法、2 输入或解析错误。

///|
async fn cmd_gc_check_precharge_plan(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-check-precharge-plan <module.wasm|-> [--profile gc-restricted-2] [--json] [-o FILE]",
    )
    return 1
  }
  match opts.profile {
    None | Some("gc-restricted-2") => ()
    Some(other) => {
      eprintln(
        "gc-check-precharge-plan supports gc-restricted-2 only: " + other,
      )
      return 1
    }
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  let expected = try @gcprofile.gc_precharge_plan_v2(bytes) catch {
    error => {
      eprintln("gc-check-precharge-plan: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let actual = try @gcprofile.gc_precharge_plan_second_v2(bytes) catch {
    error => {
      eprintln("gc-check-precharge-plan: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let check = @gcprofile.gc_precharge_compare(expected, actual)
  let text = check.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC precharge check report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_precharge_check_summary(check)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_precharge_check_summary(check)
      }
  }
  if check.status == "verified" {
    0
  } else {
    3
  }
}

///|
fn print_gc_precharge_check_summary(
  report : @gcprofile.GcPrechargeCheck,
) -> Unit {
  println(
    "gc-check-precharge-plan: " +
    report.status +
    " expected=" +
    report.expected_sites.to_string() +
    " actual=" +
    report.actual_sites.to_string() +
    " mismatches=" +
    report.mismatches.length().to_string(),
  )
  println("  module_sha256=" + report.module_sha256)
  println("  expected_plan_sha256=" + report.expected_plan_sha256)
  println("  actual_plan_sha256=" + report.actual_plan_sha256)
  for item in report.mismatches {
    println(
      "  mismatch " +
      item.field +
      " expected=" +
      item.expected +
      " actual=" +
      item.actual,
    )
  }
}
