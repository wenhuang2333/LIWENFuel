///|
/// `component-inspect <component.wasm>`：读取 Component Model 外层图。
///
/// 输出 Core Module 摘要、Core Instance 连线、Alias、Canonical Function
/// 选项与 Export。只读，不执行组件，也不把 Core Module 当作已准入模块。
///
/// 退出码：0 成功，2 输入畸形，1 用法错误。
async fn cmd_component_inspect(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel component-inspect <component.wasm> [--json] [-o FILE]",
    )
    return 1
  }
  let input = match read_input(opts.positional[0]) {
    Some(bytes) => bytes
    None => return 2
  }
  let graph = @component.parse_component_graph(input) catch {
    @component.ComponentError::ComponentMalformed(message) => {
      eprintln("component-inspect: " + message)
      return 2
    }
    @component.ComponentError::ComponentUnsupported(message) => {
      eprintln("component-inspect: " + message)
      return 6
    }
    @component.ComponentError::ComponentResourceLimit(message) => {
      eprintln("component-inspect: " + message)
      return 7
    }
  }
  let text = graph.to_json()
  if opts.json {
    match opts.output {
      Some(path) if path != "-" =>
        if !write_text_atomic(path, text) {
          eprintln("cannot write the component graph output")
          return 2
        }
      _ => @asyncstdio.stdout.write(@utf8.encode(text))
    }
  } else {
    println(
      "component " +
      graph.sha256 +
      " version=" +
      graph.version.to_string() +
      " layer=" +
      graph.layer.to_string() +
      " modules=" +
      graph.core_modules.length().to_string() +
      " instances=" +
      graph.core_instances.length().to_string() +
      " aliases=" +
      graph.aliases.length().to_string() +
      " canons=" +
      graph.canons.length().to_string() +
      " exports=" +
      graph.exports.length().to_string() +
      " nested_components=" +
      graph.nested_components.to_string(),
    )
  }
  0
}
