///|
/// `gc-type-check`：检查 GC 类型节的引用完整性与 supertype 形状。
///
/// 只执行报告 `checks` 列出的规则；`not_checked` 列出的规则不在本命令内。
/// 不改变 `gc-restricted-0` 的准入结论。
///
/// 退出码：0 全部规则通过、1 用法、2 输入错误、3 规则违反、2 写文件失败。

///|
async fn cmd_gc_type_check(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln("usage: liwenfuel gc-type-check <module.wasm> [--json] [-o FILE]")
    return 1
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  let report = try @gcprofile.gc_type_check_report(bytes) catch {
    @wasm.LfError::Malformed(reason, offset) => {
      eprintln(
        "gc-type-check: LF-E001 " + reason + " at byte " + offset.to_string(),
      )
      return 2
    }
    @wasm.LfError::Unsupported(reason, offset) => {
      eprintln(
        "gc-type-check: LF-E002 " + reason + " at byte " + offset.to_string(),
      )
      return 2
    }
    @wasm.LfError::LimitExceeded(reason) => {
      eprintln("gc-type-check: LF-E005 " + reason)
      return 2
    }
    error => {
      eprintln("gc-type-check: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let text = report.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC type check report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_type_check_summary(report)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_type_check_summary(report)
      }
  }
  if report.status == "valid" {
    0
  } else {
    3
  }
}

///|
fn print_gc_type_check_summary(report : @gcprofile.GcTypeCheckReport) -> Unit {
  println(
    "gc-type-check: " + report.status + " (" + report.profile_version + ")",
  )
  println("  module_sha256=" + report.module_sha256)
  println(
    "  types=" +
    report.type_count.to_string() +
    " supertype_edges=" +
    report.supertype_edges.to_string() +
    " concrete_refs=" +
    report.concrete_refs.to_string() +
    " runtime_type_uses=" +
    report.runtime_type_uses.to_string() +
    " module_type_uses=" +
    report.module_type_uses.to_string(),
  )
  println("  admission_unchanged=true receipt_ready=false")
  for issue in report.issues {
    println(
      "  issue: " +
      issue.code +
      " type=" +
      issue.type_index.to_string() +
      " offset=" +
      issue.offset.to_string() +
      " " +
      issue.detail,
    )
  }
  println("  check_sha256=" + report.check_sha256)
}
