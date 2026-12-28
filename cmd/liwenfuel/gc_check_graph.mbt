///|
/// `gc-check-graph`：独立检查 GC 类型节结构图（远期规划 §3.2）。
///
/// 第二实现从模块字节重建 rec group、subtype、func/struct/array、字段与
/// 引用类型，并与第一份结构图逐行比对。给 `--graph FILE` 时先严格读取已
/// 发布结构图并重算摘要，再进入同一比对。检查不改变准入。
///
/// 退出码：0 `verified`、3 `mismatch`、1 用法、2 输入错误。

///|
async fn cmd_gc_check_graph(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-check-graph <module.wasm|-> [--graph FILE] [--json] [-o FILE]",
    )
    return 1
  }
  match opts.graph {
    Some(path) if path == "-" && opts.positional[0] == "-" => {
      eprintln("module and --graph cannot both read standard input")
      return 1
    }
    _ => ()
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(b) => b
    None => return 2
  }
  let check = match opts.graph {
    Some(path) => {
      let graph_text = match read_input_or_stdin(path) {
        Some(value) => @utf8.decode_lossy(value)
        None => return 2
      }
      try @gcprofile.gc_graph_report_check(bytes, graph_text) catch {
        e => {
          eprintln("cannot check the published GC type graph: " + e.describe())
          return 2
        }
      } noraise {
        c => c
      }
    }
    None => {
      let report = try @gcprofile.gc_type_graph_report(bytes) catch {
        e => {
          eprintln("cannot parse the GC type graph: " + e.describe())
          return 2
        }
      } noraise {
        r => r
      }
      try @gcprofile.gc_graph_check(bytes, report) catch {
        e => {
          eprintln("cannot check the GC type graph: " + e.describe())
          return 2
        }
      } noraise {
        c => c
      }
    }
  }
  let text = check.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC graph check report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_graph_check_summary(check)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_graph_check_summary(check)
      }
  }
  if check.status == "verified" {
    0
  } else {
    3
  }
}

///|
fn print_gc_graph_check_summary(report : @gcprofile.GcGraphCheck) -> Unit {
  let expected_first = match report.expected_first_gc_offset {
    Some(value) => value.to_string()
    None => "none"
  }
  let actual_first = match report.actual_first_gc_offset {
    Some(value) => value.to_string()
    None => "none"
  }
  println(
    "gc-check-graph: " +
    report.status +
    " types expected=" +
    report.expected_types.to_string() +
    " actual=" +
    report.actual_types.to_string() +
    " fields expected=" +
    report.expected_fields.to_string() +
    " actual=" +
    report.actual_fields.to_string() +
    " first_gc expected=" +
    expected_first +
    " actual=" +
    actual_first +
    " mismatches=" +
    report.mismatches.length().to_string(),
  )
  println("  module_sha256=" + report.module_sha256)
  println("  graph_sha256=" + report.graph_sha256)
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
