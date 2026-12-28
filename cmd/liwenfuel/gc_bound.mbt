///|
/// `gc-bound <module.wasm> [--export NAME]`：`gc-restricted-2` 的保守静态上界。
///
/// 只在导出函数体无循环、无调用、无运行期长度站点且全部指令可静态定价时
/// 给出 `straight-line-static` 或 `acyclic-static` 上界；其余情况返回
/// `unbounded` 与原因。
///
/// 退出码：0 有上界，3 无上界，2 输入错误，1 用法错误。
async fn cmd_gc_bound(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-bound <module.wasm> [--export NAME] [--json] [-o FILE]",
    )
    return 1
  }
  let input = match read_input(opts.positional[0]) {
    Some(bytes) => bytes
    None => return 2
  }
  let report = try {
    match opts.export_name {
      Some(name) => @gcprofile.gc_bound_v2(input, export_name=name)
      None => @gcprofile.gc_bound_v2(input)
    }
  } catch {
    error => {
      eprintln("gc-bound: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  if opts.json {
    let text = report.to_json()
    match opts.output {
      Some(path) if path != "-" =>
        if !write_text_atomic(path, text) {
          eprintln("cannot write the gc-bound output")
          return 2
        }
      _ => @asyncstdio.stdout.write(@utf8.encode(text))
    }
  } else {
    let bound = match report.bound {
      Some(value) => value.to_string()
      None => "-"
    }
    println(
      "gc-bound: " +
      report.kind +
      " export=" +
      report.export_name +
      " reason=" +
      report.reason +
      " bound=" +
      bound +
      " gc=" +
      report.gc_cost.to_string() +
      "/" +
      report.gc_sites.to_string() +
      " core=" +
      report.core_cost.to_string() +
      "/" +
      report.core_sites.to_string(),
    )
  }
  if report.kind == "straight-line-static" || report.kind == "acyclic-static" {
    0
  } else {
    3
  }
}
