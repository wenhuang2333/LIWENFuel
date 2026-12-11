///|
/// P0-4：真实 MoonBit `wasm-gc` 产物包装的组件由 `parse_component_graph`
/// 读出模块、实例连线、Alias、Canonical lift 与导出。
///
/// 文件不存在时跳过并写出原因；不把跳过写成通过。
test "component graph reads the real moonbit add component" {
  let path = "examples/component/moonbit-add.component.wasm"
  let bytes = try @fs.read_file_to_bytes(path) catch {
    _ => {
      println("skipped: " + path + " missing")
      return
    }
  } noraise {
    value => value
  }
  let graph = @component.parse_component_graph(bytes)
  assert_eq(graph.version, 13)
  assert_eq(graph.layer, 1)
  assert_eq(
    graph.sections.join(","),
    "core-module,core-instance,type,alias,canon,export,custom,custom",
  )
  assert_eq(graph.core_modules.length(), 1)
  let entry = graph.core_modules[0]
  assert_eq(
    entry.sha256,
    @cert.sha256_hex(bytes[entry.offset : entry.offset + entry.bytes].to_owned()),
  )
  assert_eq(graph.core_instances.length(), 1)
  assert_eq(graph.core_instances[0].module_index, 0)
  assert_eq(graph.core_instances[0].arguments, 0)
  assert_eq(graph.aliases.length(), 1)
  assert_eq(graph.aliases[0].scope, "core-export")
  assert_eq(graph.aliases[0].sort, "func")
  assert_eq(graph.aliases[0].name, "add3")
  assert_eq(graph.canons.length(), 1)
  assert_eq(graph.canons[0].kind, "lift")
  assert_eq(graph.canons[0].core_func_index, 0)
  assert_eq(graph.canons[0].type_index, 0)
  assert_eq(graph.canons[0].options.length(), 0)
  assert_eq(graph.exports.length(), 1)
  assert_eq(graph.exports[0].name, "add3")
  assert_eq(graph.exports[0].kind, "func")
  assert_eq(graph.exports[0].item_index, 0)
  assert_eq(graph.nested_components, 0)
}

///|
/// 组件字节摘要与 Core Module 摘要相互独立：替换内层模块会改变模块摘要，
/// 但不改变外层组件的别名与导出结构。
test "component graph pins the inner module digest" {
  let path = "examples/component/moonbit-add.component.wasm"
  let bytes = try @fs.read_file_to_bytes(path) catch {
    _ => return
  } noraise {
    value => value
  }
  let graph = @component.parse_component_graph(bytes)
  let entry = graph.core_modules[0]
  let copied = bytes.to_array()
  // 修改 Core Module 函数体中的一个立即数（组件头之后第 0x45 字节）。
  copied[0x45] = if copied[0x45] == b'\x01' { b'\x02' } else { b'\x01' }
  let tampered = @component.parse_component_graph(Bytes::from_array(copied))
  assert_true(tampered.sha256 != graph.sha256)
  assert_true(tampered.core_modules[0].sha256 != entry.sha256)
  assert_eq(tampered.aliases[0].name, graph.aliases[0].name)
  assert_eq(tampered.exports[0].item_index, graph.exports[0].item_index)
  let diff = @component.diff_component_graph(graph, tampered)
  assert_eq(diff.status, "changed")
  assert_eq(diff.differences.length(), 1)
  assert_true(diff.differences[0].has_prefix("core_modules[0].sha256: "))
  let same = @component.diff_component_graph(graph, graph)
  assert_eq(same.status, "identical")
  assert_eq(same.differences.length(), 0)
}
