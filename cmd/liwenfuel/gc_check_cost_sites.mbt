///|
/// `gc-check-cost-sites`：用第二实现独立重建成本站点并逐字段比对。
///
/// 第二实现不调用第一实现的站点推导函数；它自行判定长度来源、求值与
/// 计算规范摘要。两份报告必须在状态、计数、总成本、逐站点字段与摘要上
/// 一致，否则退出 3。检查不改变准入，也不签发收据。
///
/// 退出码：0 `verified`、3 `mismatch`、1 用法、2 输入或解析错误。

///|
async fn cmd_gc_check_cost_sites(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-check-cost-sites <module.wasm|-> [--profile gc-restricted-2] [--json] [-o FILE]",
    )
    return 1
  }
  match opts.profile {
    None | Some("gc-restricted-2") => ()
    Some(other) => {
      eprintln("gc-check-cost-sites supports gc-restricted-2 only: " + other)
      return 1
    }
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  let expected = try @gcprofile.gc_cost_sites_v2(bytes) catch {
    error => {
      eprintln("gc-check-cost-sites: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let actual = try @gcprofile.gc_cost_sites_second_v2(bytes) catch {
    error => {
      eprintln("gc-check-cost-sites: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let check = @gcprofile.gc_cost_sites_compare(expected, actual)
  let text = check.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC cost-site check report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_cost_sites_check_summary(check)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_cost_sites_check_summary(check)
      }
  }
  if check.status == "verified" {
    0
  } else {
    3
  }
}

///|
fn print_gc_cost_sites_check_summary(report : @gcprofile.GcCostSitesCheck) -> Unit {
  println(
    "gc-check-cost-sites: " +
    report.status +
    " expected=" +
    report.expected_sites.to_string() +
    " actual=" +
    report.actual_sites.to_string() +
    " mismatches=" +
    report.mismatches.length().to_string(),
  )
  println("  module_sha256=" + report.module_sha256)
  println("  expected_report_sha256=" + report.expected_report_sha256)
  println("  actual_report_sha256=" + report.actual_report_sha256)
  for item in report.mismatches {
    println(
      "  mismatch " + item.field + " expected=" + item.expected + " actual=" + item.actual,
    )
  }
}
