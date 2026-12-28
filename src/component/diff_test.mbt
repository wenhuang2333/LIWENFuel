///|
fn diff_component(
  module_section : Bytes,
  alias_section : Bytes,
  canon_section : Bytes,
  export_section : Bytes,
  nested : Bytes?,
) -> Bytes {
  let parts : Array[Bytes] = [
    graph_header(),
    module_section,
    graph_core_instance_section(),
    alias_section,
    canon_section,
    export_section,
  ]
  match nested {
    Some(section) => parts.push(section)
    None => ()
  }
  graph_concat(parts)
}

///|
fn diff_component_default() -> Bytes {
  diff_component(
    graph_core_module_section(),
    graph_alias_section(),
    graph_canon_lift_section(b"\x00"),
    graph_export_section("add3", false),
    None,
  )
}

///|
test "component graph diff reports identical graphs" {
  let a = @component.parse_component_graph(diff_component_default())
  let b = @component.parse_component_graph(diff_component_default())
  let diff = @component.diff_component_graph(a, b)
  assert_eq(diff.status, "identical")
  assert_eq(diff.differences.length(), 0)
  assert_eq(diff.expected_sha256, a.sha256)
  assert_eq(diff.actual_sha256, b.sha256)
}

///|
test "component graph diff locates a replaced core module" {
  let a = @component.parse_component_graph(diff_component_default())
  let replaced = b"\x01\x09\x00\x61\x73\x6d\x01\x00\x00\x00\x00"
  let b = @component.parse_component_graph(
    diff_component(
      replaced,
      graph_alias_section(),
      graph_canon_lift_section(b"\x00"),
      graph_export_section("add3", false),
      None,
    ),
  )
  let diff = @component.diff_component_graph(a, b)
  assert_eq(diff.status, "changed")
  assert_eq(diff.differences.length(), 2)
  assert_true(diff.differences[0].has_prefix("core_modules[0].bytes: "))
  assert_true(diff.differences[1].has_prefix("core_modules[0].sha256: "))
}

///|
test "component graph diff locates renamed wiring and export" {
  let a = @component.parse_component_graph(diff_component_default())
  let alias_bytes = b"\x06\x0a\x01\x00\x00\x01\x00\x04\x6d\x75\x6c\x33"
  let b = @component.parse_component_graph(
    diff_component(
      graph_core_module_section(),
      alias_bytes,
      graph_canon_lift_section(b"\x00"),
      graph_export_section("mul3", false),
      None,
    ),
  )
  let diff = @component.diff_component_graph(a, b)
  assert_eq(diff.status, "changed")
  let paths = diff.differences.join(",")
  assert_true(paths.contains("aliases[0].name: add3 -> mul3"))
  assert_true(paths.contains("exports[0].name: add3 -> mul3"))
}

///|
test "component graph diff locates canonical string encoding and post-return" {
  let a = @component.parse_component_graph(
    diff_component(
      graph_core_module_section(),
      graph_alias_section(),
      graph_canon_lift_section(b"\x01\x00"),
      graph_export_section("add3", false),
      None,
    ),
  )
  let b = @component.parse_component_graph(
    diff_component(
      graph_core_module_section(),
      graph_alias_section(),
      graph_canon_lift_section(b"\x02\x00\x05\x01"),
      graph_export_section("add3", false),
      None,
    ),
  )
  let diff = @component.diff_component_graph(a, b)
  assert_eq(diff.status, "changed")
  assert_eq(diff.differences.length(), 1)
  assert_true(
    diff.differences[0].contains(
      "canons[0].options: utf8 -> utf8 post-return=1",
    ),
  )
}

///|
test "component graph diff locates a changed nested component" {
  let a = @component.parse_component_graph(diff_component_default())
  let nested = b"\x04\x03\x00\x61\x73"
  let b = @component.parse_component_graph(
    diff_component(
      graph_core_module_section(),
      graph_alias_section(),
      graph_canon_lift_section(b"\x00"),
      graph_export_section("add3", false),
      Some(nested),
    ),
  )
  let diff = @component.diff_component_graph(a, b)
  assert_eq(diff.status, "changed")
  let paths = diff.differences.join(",")
  assert_true(paths.contains("nested_components: 0 -> 1"))
  assert_true(paths.contains("nested_component_digests.length: 0 -> 1"))
}

///|
test "component graph diff JSON keeps the schema and escaped paths" {
  let a = @component.parse_component_graph(diff_component_default())
  let b = @component.parse_component_graph(
    diff_component(
      graph_core_module_section(),
      graph_alias_section(),
      graph_canon_lift_section(b"\x00"),
      graph_export_section("mul3", false),
      None,
    ),
  )
  let json = @component.diff_component_graph(a, b).to_json()
  assert_true(json.contains("\"schema_version\": \"component-graph-diff-v1\""))
  assert_true(json.contains("\"status\": \"changed\""))
  assert_true(json.contains("exports[0].name: add3 -> mul3"))
}

///|
test "component graph diff reports raw bytes changed when fields match" {
  let a = @component.parse_component_graph(diff_component_default())
  let b : @component.ComponentGraph = { ..a, sha256: "0".repeat(64), }
  let diff = @component.diff_component_graph(a, b)
  assert_eq(diff.status, "changed")
  assert_eq(diff.differences.length(), 1)
  assert_true(diff.differences[0].has_prefix("raw-bytes-changed: "))
}

///|
test "component graph diff locates instantiate argument rewiring" {
  let base = graph_concat([
    graph_header(),
    graph_core_module_section(),
    b"\x02\x0a\x01\x00\x00\x01\x03\x65\x6e\x76\x12\x00",
  ])
  let tampered = graph_concat([
    graph_header(),
    graph_core_module_section(),
    b"\x02\x0b\x01\x00\x00\x01\x04\x65\x76\x69\x6c\x12\x00",
  ])
  let a = @component.parse_component_graph(base)
  let b = @component.parse_component_graph(tampered)
  let diff = @component.diff_component_graph(a, b)
  assert_eq(diff.status, "changed")
  assert_true(
    diff.differences.contains(
      "core_instances[0].argument_items[0].name: env -> evil",
    ),
  )
}
