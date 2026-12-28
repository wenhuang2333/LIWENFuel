///|
/// `gc-type-graph`：重建类型节结构图（Phase A 静态分析层）。
///
/// 该命令读取模块类型节并报告 rec group、subtype、struct/array/func
/// 定义与引用类型；它不改变 `gc-restricted-0` 的准入结论，含 GC 构造的
/// 模块仍由 `gc-admit` 返回 `LF-E002`。
///
/// 退出码：0 解析成功、1 用法、2 输入错误、2 写文件失败。

///|
async fn cmd_gc_type_graph(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln("usage: liwenfuel gc-type-graph <module.wasm> [--json] [-o FILE]")
    return 1
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  let report = try @gcprofile.gc_type_graph_report(bytes) catch {
    @wasm.LfError::Malformed(reason, offset) => {
      eprintln(
        "gc-type-graph: LF-E001 " + reason + " at byte " + offset.to_string(),
      )
      return 2
    }
    @wasm.LfError::Unsupported(reason, offset) => {
      eprintln(
        "gc-type-graph: LF-E002 " + reason + " at byte " + offset.to_string(),
      )
      return 2
    }
    @wasm.LfError::LimitExceeded(reason) => {
      eprintln("gc-type-graph: LF-E005 " + reason)
      return 2
    }
    error => {
      eprintln("gc-type-graph: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let text = report.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC type graph report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_type_graph_summary(report)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_type_graph_summary(report)
      }
  }
  0
}

///|
fn print_gc_type_graph_summary(report : @gcprofile.GcTypeGraphReport) -> Unit {
  println(
    "gc-type-graph: " + report.status + " (" + report.profile_version + ")",
  )
  println("  module_sha256=" + report.module_sha256)
  println(
    "  types=" +
    report.types.length().to_string() +
    " first_gc_offset=" +
    gc_int_text(report.first_gc_offset),
  )
  for type_def in report.types {
    println(
      "  type[" +
      type_def.index.to_string() +
      "] " +
      type_def.kind +
      " rec=" +
      gc_int_text(type_def.rec_group) +
      " final=" +
      gc_bool_text(type_def.is_final) +
      " supers=" +
      type_def.supertypes.length().to_string() +
      " params=" +
      type_def.params.length().to_string() +
      " results=" +
      type_def.results.length().to_string() +
      " fields=" +
      type_def.fields.length().to_string(),
    )
  }
  println("  graph_sha256=" + report.graph_sha256)
}

///|
fn gc_bool_text(value : Bool) -> String {
  if value {
    "true"
  } else {
    "false"
  }
}

///|
fn gc_int_text(value : Int32?) -> String {
  match value {
    Some(value) => value.to_string()
    None => "-"
  }
}
