///|
fn graph_concat(parts : Array[Bytes]) -> Bytes {
  let out : Array[Byte] = []
  for part in parts {
    for i in 0..<part.length() {
      out.push(part[i])
    }
  }
  Bytes::from_array(out)
}

///|
fn graph_header() -> Bytes {
  b"\x00\x61\x73\x6d\x0d\x00\x01\x00"
}

///|
fn graph_core_module_section() -> Bytes {
  b"\x01\x08\x00\x61\x73\x6d\x01\x00\x00\x00"
}

///|
fn graph_core_instance_section() -> Bytes {
  b"\x02\x04\x01\x00\x00\x00"
}

///|
fn graph_alias_section() -> Bytes {
  b"\x06\x0a\x01\x00\x00\x01\x00\x04\x61\x64\x64\x33"
}

///|
fn graph_canon_lift_section(options : Bytes) -> Bytes {
  let size = 5 + options.length()
  let out : Array[Byte] = [b'\x08', size.to_byte(), b'\x01']
  out.push(b'\x00')
  out.push(b'\x00')
  out.push(b'\x00')
  for i in 0..<options.length() {
    out.push(options[i])
  }
  out.push(b'\x00')
  Bytes::from_array(out)
}

///|
fn graph_export_section(name : String, twice : Bool) -> Bytes {
  let count = if twice { 2 } else { 1 }
  let out : Array[Byte] = [b'\x0b']
  let body : Array[Byte] = []
  for _ in 0..<count {
    body.push(b'\x00')
    body.push(name.length().to_byte())
    for i in 0..<name.length() {
      body.push(name[i].to_int().to_byte())
    }
    body.push(b'\x01')
    body.push(b'\x00')
    body.push(b'\x00')
  }
  out.push((body.length() + 1).to_byte())
  out.push(count.to_byte())
  for b in body {
    out.push(b)
  }
  Bytes::from_array(out)
}

///|
fn graph_error_of(bytes : Bytes) -> @component.ComponentError? {
  try @component.parse_component_graph(bytes) catch {
    e => Some(e)
  } noraise {
    _ => None
  }
}

///|
test "component graph reads modules, instances, alias, canon and export" {
  let bytes = graph_concat([
    graph_header(),
    graph_core_module_section(),
    graph_core_instance_section(),
    graph_alias_section(),
    graph_canon_lift_section(b"\x00"),
    graph_export_section("add3", false),
  ])
  let graph = @component.parse_component_graph(bytes)
  assert_eq(graph.version, 13)
  assert_eq(graph.layer, 1)
  assert_eq(
    graph.sections.join(","),
    "core-module,core-instance,alias,canon,export",
  )
  assert_eq(graph.core_modules.length(), 1)
  assert_eq(graph.core_modules[0].bytes, 8)
  assert_eq(
    graph.core_modules[0].sha256,
    @cert.sha256_hex(b"\x00\x61\x73\x6d\x01\x00\x00\x00"),
  )
  assert_eq(graph.core_instances.length(), 1)
  assert_eq(graph.core_instances[0].kind, "instantiate")
  assert_eq(graph.core_instances[0].module_index, 0)
  assert_eq(graph.aliases.length(), 1)
  assert_eq(graph.aliases[0].scope, "core-export")
  assert_eq(graph.aliases[0].sort, "func")
  assert_eq(graph.aliases[0].name, "add3")
  assert_eq(graph.canons.length(), 1)
  assert_eq(graph.canons[0].kind, "lift")
  assert_eq(graph.canons[0].type_index, 0)
  assert_eq(graph.exports.length(), 1)
  assert_eq(graph.exports[0].name, "add3")
  assert_eq(graph.exports[0].kind, "func")
  assert_eq(graph.nested_components, 0)
}

///|
test "component graph reads canonical ABI options" {
  let bytes = graph_concat([
    graph_header(),
    graph_core_module_section(),
    graph_core_instance_section(),
    graph_alias_section(),
    graph_canon_lift_section(b"\x03\x00\x03\x00\x05\x01"),
    graph_export_section("add3", false),
  ])
  let graph = @component.parse_component_graph(bytes)
  assert_eq(graph.canons[0].options.join(","), "utf8,memory=0,post-return=1")
}

///|
test "component graph rejects duplicate string encodings" {
  let bytes = graph_concat([
    graph_header(),
    graph_core_module_section(),
    graph_core_instance_section(),
    graph_alias_section(),
    graph_canon_lift_section(b"\x02\x00\x00"),
  ])
  assert_true(graph_error_of(bytes) is Some(_))
}

///|
test "component graph rejects an alias to a missing instance" {
  let bytes = graph_concat([graph_header(), graph_alias_section()])
  let err = graph_error_of(bytes)
  match err {
    Some(_) => ()
    None => abort("expected a graph error")
  }
}

///|
test "component graph rejects duplicate exports" {
  let bytes = graph_concat([
    graph_header(),
    graph_core_module_section(),
    graph_core_instance_section(),
    graph_alias_section(),
    graph_canon_lift_section(b"\x00"),
    graph_export_section("add3", true),
  ])
  assert_true(graph_error_of(bytes) is Some(_))
}

///|
test "component graph rejects trailing bytes in a section" {
  let bytes = graph_concat([
    graph_header(),
    graph_core_module_section(),
    b"\x02\x05\x01\x00\x00\x00\x00",
  ])
  assert_true(graph_error_of(bytes) is Some(_))
}

///|
test "component graph rejects a truncated component" {
  assert_true(graph_error_of(b"\x00\x61\x73\x6d\x0d\x00\x01") is Some(_))
  assert_true(
    graph_error_of(b"\x00\x61\x73\x6d\x0d\x00\x01\x00\x07") is Some(_),
  )
}

///|
test "component graph reads from_exports without an extra kind byte" {
  // header + core-instance section: count=1, kind=0x01, vec(exports)=0.
  let bytes = graph_concat([graph_header(), b"\x02\x03\x01\x01\x00"])
  let graph = @component.parse_component_graph(bytes)
  assert_eq(graph.core_instances.length(), 1)
  assert_eq(graph.core_instances[0].kind, "export-items")
  assert_eq(graph.core_instances[0].exports, 0)
  assert_eq(graph.core_instances[0].export_items.length(), 0)
}

///|
test "component graph keeps instantiate argument wiring" {
  // count=1, kind=0x00, module=0, args=1, name="env", sort=0x12, instance=0.
  let bytes = graph_concat([
    graph_header(),
    graph_core_module_section(),
    b"\x02\x0a\x01\x00\x00\x01\x03\x65\x6e\x76\x12\x00",
  ])
  let graph = @component.parse_component_graph(bytes)
  assert_eq(graph.core_instances[0].arguments, 1)
  assert_eq(graph.core_instances[0].argument_items.length(), 1)
  let (name, target) = graph.core_instances[0].argument_items[0]
  assert_eq(name, "env")
  assert_eq(target, 0)
}

///|
test "component graph records opaque section digests" {
  let bytes = graph_concat([
    graph_header(),
    graph_core_module_section(),
    graph_core_instance_section(),
    b"\x00\x01\x00",
  ])
  let graph = @component.parse_component_graph(bytes)
  assert_eq(graph.opaque_sections.length(), 1)
  assert_eq(graph.opaque_sections[0].name, "custom")
  assert_eq(graph.opaque_sections[0].bytes, 1)
  assert_eq(graph.opaque_sections[0].sha256, @cert.sha256_hex(b"\x00"))
}

///|
test "component graph accepts an interface extern name" {
  // export section: count=1, name tag=0x01 (interface), name, kind func, idx 0.
  let name = "wasi:cli/run@0.2.0"
  let body : Array[Byte] = [b'\x01', b'\x01', name.length().to_byte()]
  for i in 0..<name.length() {
    body.push(name[i].to_int().to_byte())
  }
  body.push(b'\x01')
  body.push(b'\x00')
  body.push(b'\x00')
  let section : Array[Byte] = [b'\x0b', body.length().to_byte()]
  for b in body {
    section.push(b)
  }
  let bytes = graph_concat([
    graph_header(),
    graph_core_module_section(),
    graph_core_instance_section(),
    Bytes::from_array(section),
  ])
  let graph = @component.parse_component_graph(bytes)
  assert_eq(graph.exports.length(), 1)
  assert_eq(graph.exports[0].name, name)
}
