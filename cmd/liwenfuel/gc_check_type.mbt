///|
/// `gc-check-type`：独立复查 GC 类型完整性检查（远期规划 §3.2）。
///
/// 第二实现从模块字节重建类型定义、supertype 与具体引用，重新执行
/// `gc-type-check` 的九条规则，并与第一份报告比对状态、计数、规则清单与
/// issue 三元组。给 `--type-check FILE` 时先严格读取已发布报告并重算
/// 摘要，再进入同一比对。检查不改变准入。
///
/// 退出码：0 `verified`、3 `mismatch`、1 用法、2 输入错误。

///|
async fn cmd_gc_check_type(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-check-type <module.wasm|-> [--type-check FILE] [--json] [-o FILE]",
    )
    return 1
  }
  if opts.positional[0] == "-" {
    match opts.type_check_file {
      Some(path) =>
        if path == "-" {
          eprintln("module and --type-check cannot both read standard input")
          return 1
        }
      None => ()
    }
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  let check = match opts.type_check_file {
    Some(path) => {
      let text = match read_input_or_stdin(path) {
        Some(value) => @utf8.decode_lossy(value)
        None => return 2
      }
      try @gcprofile.gc_type_report_check(bytes, text) catch {
        e => {
          eprintln("cannot check the published GC type check: " + e.describe())
          return 2
        }
      } noraise {
        value => value
      }
    }
    None => {
      let report = try @gcprofile.gc_type_check_report(bytes) catch {
        e => {
          eprintln("cannot run the GC type check: " + e.describe())
          return 2
        }
      } noraise {
        value => value
      }
      try @gcprofile.gc_type_recheck(bytes, report) catch {
        e => {
          eprintln("cannot recheck the GC type check: " + e.describe())
          return 2
        }
      } noraise {
        value => value
      }
    }
  }
  let text = check.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC type recheck report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_check_type_summary(check)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_check_type_summary(check)
      }
  }
  if check.status == "verified" {
    0
  } else {
    3
  }
}

///|
fn print_gc_check_type_summary(report : @gcprofile.GcTypeRecheck) -> Unit {
  println(
    "gc-check-type: " +
    report.status +
    " check_status=" +
    report.expected_status +
    " types expected=" +
    report.expected_types.to_string() +
    " actual=" +
    report.actual_types.to_string() +
    " supertype_edges expected=" +
    report.expected_supertype_edges.to_string() +
    " actual=" +
    report.actual_supertype_edges.to_string() +
    " concrete_refs expected=" +
    report.expected_concrete_refs.to_string() +
    " actual=" +
    report.actual_concrete_refs.to_string() +
    " runtime_type_uses expected=" +
    report.expected_runtime_type_uses.to_string() +
    " actual=" +
    report.actual_runtime_type_uses.to_string() +
    " module_type_uses expected=" +
    report.expected_module_type_uses.to_string() +
    " actual=" +
    report.actual_module_type_uses.to_string() +
    " issues expected=" +
    report.expected_issues.to_string() +
    " actual=" +
    report.actual_issues.length().to_string() +
    " mismatches=" +
    report.mismatches.length().to_string(),
  )
  println("  module_sha256=" + report.module_sha256)
  println("  check_sha256=" + report.check_sha256)
  println("  second_sha256=" + report.second_sha256)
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
