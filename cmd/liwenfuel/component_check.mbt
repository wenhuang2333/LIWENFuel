///|
/// `component-check <expected.wasm> <actual.wasm>`：逐字段比较两份组件外层图。
///
/// 差异路径定位到 Core Module 摘要、Core Instance 连线、Alias、Canonical
/// `lift`/`lower` 选项、Export 与嵌套组件字节摘要。只读，不执行组件。
///
/// 退出码：0 图相同，3 图已改变，2 输入畸形，1 用法错误，6 不支持的组件，
/// 7 超过资源上限。
async fn cmd_component_check(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 2 {
    eprintln(
      "usage: liwenfuel component-check <expected.wasm> <actual.wasm> [--json] [-o FILE]",
    )
    return 1
  }
  let expected_input = match read_input(opts.positional[0]) {
    Some(bytes) => bytes
    None => return 2
  }
  let actual_input = match read_input(opts.positional[1]) {
    Some(bytes) => bytes
    None => return 2
  }
  let expected = @component.parse_component_graph(expected_input) catch {
    @component.ComponentError::ComponentMalformed(message) => {
      eprintln("component-check: expected: " + message)
      return 2
    }
    @component.ComponentError::ComponentUnsupported(message) => {
      eprintln("component-check: expected: " + message)
      return 6
    }
    @component.ComponentError::ComponentResourceLimit(message) => {
      eprintln("component-check: expected: " + message)
      return 7
    }
  }
  let actual = @component.parse_component_graph(actual_input) catch {
    @component.ComponentError::ComponentMalformed(message) => {
      eprintln("component-check: actual: " + message)
      return 2
    }
    @component.ComponentError::ComponentUnsupported(message) => {
      eprintln("component-check: actual: " + message)
      return 6
    }
    @component.ComponentError::ComponentResourceLimit(message) => {
      eprintln("component-check: actual: " + message)
      return 7
    }
  }
  let diff = @component.diff_component_graph(expected, actual)
  if opts.json {
    let text = diff.to_json()
    match opts.output {
      Some(path) if path != "-" =>
        if !write_text_atomic(path, text) {
          eprintln("cannot write the component diff output")
          return 2
        }
      _ => @asyncstdio.stdout.write(@utf8.encode(text))
    }
  } else {
    println(
      "component-check: " +
      diff.status +
      " expected=" +
      diff.expected_sha256 +
      " actual=" +
      diff.actual_sha256,
    )
    for item in diff.differences {
      println("  " + item)
    }
  }
  if diff.status == "identical" {
    0
  } else {
    3
  }
}
