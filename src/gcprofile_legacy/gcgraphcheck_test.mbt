///|
test "gc graph check: Core and rec-group modules verify independently" {
  let core = @gcprofile_legacy.gc_type_graph_report(
    empty_module() + b"\x01\x04\x01\x60\x00\x00",
  )
  let check = @gcprofile_legacy.gc_graph_check(
    empty_module() + b"\x01\x04\x01\x60\x00\x00",
    core,
  )
  assert_eq(check.status, "verified")
  assert_eq(check.actual_types, 1)
  assert_eq(check.actual_fields, 0)
  assert_eq(check.actual_first_gc_offset, None)
  let gc_bytes = empty_module() +
    b"\x01\x0d\x01\x4e\x02\x5f\x01\x7f\x01\x50\x01\x00\x5e\x7f\x01"
  let graph = @gcprofile_legacy.gc_type_graph_report(gc_bytes)
  let gc_check = @gcprofile_legacy.gc_graph_check(gc_bytes, graph)
  assert_eq(gc_check.status, "verified")
  assert_eq(gc_check.actual_types, 2)
  assert_eq(gc_check.actual_fields, 2)
  assert_eq(gc_check.actual_first_gc_offset, Some(11))
  assert_eq(gc_check.graph_sha256, graph.graph_sha256)
  assert_eq(gc_check.second_sha256.length(), 64)
}

///|
test "gc graph check: a tampered first GC offset is reported" {
  let bytes = empty_module() +
    b"\x01\x0d\x01\x4e\x02\x5f\x01\x7f\x01\x50\x01\x00\x5e\x7f\x01"
  let graph = @gcprofile_legacy.gc_type_graph_report(bytes)
  let tampered = { ..graph, first_gc_offset: Some(12) }
  let check = @gcprofile_legacy.gc_graph_check(bytes, tampered)
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches[0].field, "first_gc_offset")
}

///|
test "gc graph check: a tampered field storage is reported" {
  let bytes = empty_module() +
    b"\x01\x0d\x01\x4e\x02\x5f\x01\x7f\x01\x50\x01\x00\x5e\x7f\x01"
  let graph = @gcprofile_legacy.gc_type_graph_report(bytes)
  let types : Array[@wasm.GcTypeDef] = []
  for i in 0..<graph.types.length() {
    let item = graph.types[i]
    if i == 0 {
      let fields : Array[@wasm.GcFieldDef] = []
      for j in 0..<item.fields.length() {
        let field = item.fields[j]
        fields.push({ ..field, storage: "i64" })
      }
      types.push({ ..item, fields })
    } else {
      types.push(item)
    }
  }
  let tampered = { ..graph, types }
  let check = @gcprofile_legacy.gc_graph_check(bytes, tampered)
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches[0].field, "graph-line")
}

///|
test "gc graph check: deterministic second digest" {
  let bytes = empty_module() +
    b"\x01\x0d\x01\x4e\x02\x5f\x01\x7f\x01\x50\x01\x00\x5e\x7f\x01"
  let graph = @gcprofile_legacy.gc_type_graph_report(bytes)
  let first = @gcprofile_legacy.gc_graph_check(bytes, graph)
  let second = @gcprofile_legacy.gc_graph_check(bytes, graph)
  assert_eq(first.second_sha256, second.second_sha256)
  assert_eq(first.status, "verified")
}
