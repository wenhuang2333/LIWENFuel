///|
/// 一个只含 Core 函数类型的模块。
fn graph_core_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x01\x07\x01\x60\x02\x7f\x7f\x01\x7f"
}

///|
/// rec group：struct(mut i32) 与 array(sub struct, mut i32)。
fn graph_rec_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x0d\x01\x4e\x02\x5f\x01\x7f\x01\x50\x01\x00\x5e\x7f\x01"
}

///|
test "gc graph: a Core function type carries no GC construct" {
  let graph = @wasm.parse_gc_type_graph(graph_core_module())
  assert_eq(graph.first_gc_offset, None)
  assert_eq(graph.types.length(), 1)
  assert_eq(graph.types[0].kind, "func")
  assert_eq(graph.types[0].is_final, true)
  assert_eq(graph.types[0].rec_group, None)
  assert_eq(graph.types[0].params.length(), 2)
  assert_eq(graph.types[0].params[0], "i32")
  assert_eq(graph.types[0].results[0], "i32")
}

///|
test "gc graph: rec group keeps structure, subtyping and offsets" {
  let graph = @wasm.parse_gc_type_graph(graph_rec_module())
  assert_eq(graph.first_gc_offset, Some(11))
  assert_eq(graph.types.length(), 2)
  let struct_def = graph.types[0]
  assert_eq(struct_def.index, 0)
  assert_eq(struct_def.rec_group, Some(0))
  assert_eq(struct_def.kind, "struct")
  assert_eq(struct_def.is_final, true)
  assert_eq(struct_def.fields.length(), 1)
  assert_eq(struct_def.fields[0].storage, "i32")
  assert_eq(struct_def.fields[0].mutable, true)
  assert_eq(struct_def.fields[0].offset, 15)
  assert_eq(struct_def.offset, 13)
  let array_def = graph.types[1]
  assert_eq(array_def.index, 1)
  assert_eq(array_def.rec_group, Some(0))
  assert_eq(array_def.kind, "array")
  assert_eq(array_def.is_final, false)
  assert_eq(array_def.supertypes.length(), 1)
  assert_eq(array_def.supertypes[0], 0)
  assert_eq(array_def.fields[0].storage, "i32")
  assert_eq(array_def.offset, 17)
}

///|
test "gc graph: reference types report heap types by name or index" {
  // (struct (field (mut (ref null 0))))
  let graph = @wasm.parse_gc_type_graph(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x01\x06\x01\x5f\x01\x63\x00\x01",
  )
  assert_eq(graph.types.length(), 1)
  assert_eq(graph.types[0].fields[0].storage, "(ref null type#0)")
  assert_eq(graph.first_gc_offset, Some(11))
  // (func (param (ref null func)))
  let core_ref = @wasm.parse_gc_type_graph(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x01\x06\x01\x60\x01\x63\x70\x00",
  )
  assert_eq(core_ref.types[0].params[0], "(ref null func)")
  assert_eq(core_ref.first_gc_offset, Some(13))
}

///|
test "gc graph: packed fields are reported by storage kind" {
  // (struct (field i8) (field (mut i16)))
  let graph = @wasm.parse_gc_type_graph(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x07\x01\x5f\x02\x78\x00\x77\x01",
  )
  assert_eq(graph.types[0].fields.length(), 2)
  assert_eq(graph.types[0].fields[0].storage, "i8")
  assert_eq(graph.types[0].fields[0].mutable, false)
  assert_eq(graph.types[0].fields[1].storage, "i16")
  assert_eq(graph.types[0].fields[1].mutable, true)
}

///|
test "gc graph: malformed type sections keep absolute offsets" {
  let truncated = try
    @wasm.parse_gc_type_graph(
      b"\x00\x61\x73\x6d\x01\x00\x00\x00\x01\x02\x01\x4e",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(truncated.code(), "LF-E001")
  let supertype = try
    @wasm.parse_gc_type_graph(
      b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
      b"\x01\x07\x01\x50\x01\x00\x5e\x7f\x00",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(supertype.code(), "LF-E001")
}

///|
test "gc graph: duplicate type section is rejected" {
  let duplicate = try
    @wasm.parse_gc_type_graph(
      b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
      b"\x01\x04\x01\x60\x00\x00" +
      b"\x01\x04\x01\x60\x00\x00",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(duplicate.code(), "LF-E001")
}

///|
test "gc graph: data count must match the data section" {
  let mismatch = try
    @wasm.parse_gc_type_graph(
      b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
      b"\x01\x04\x01\x60\x00\x00" +
      b"\x03\x02\x01\x00" +
      b"\x0C\x01\x02" +
      b"\x0A\x04\x01\x02\x00\x0B" +
      b"\x0B\x03\x01\x01\x00",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(mismatch.code(), "LF-E001")
  assert_eq(mismatch.reason(), "data count and data section length mismatch")
}

///|
test "gc graph: rejects 5-byte s33 heaptype overflow and empty rec group" {
  // (struct (field (ref null <s33 overflow: 0x80 0x80 0x80 0x80 0x10>)))
  let overflow = try
    @wasm.parse_gc_type_graph(
      b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
      b"\x01\x0a\x01\x5f\x01\x63\x80\x80\x80\x80\x10\x00",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected LF-E001 for s33 overflow")
  }
  assert_eq(overflow.code(), "LF-E001")
  // empty rec group: 0x4E 0x00
  let empty_rec = try
    @wasm.parse_gc_type_graph(
      b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x01\x03\x01\x4e\x00",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected LF-E001 for empty rec group")
  }
  assert_eq(empty_rec.code(), "LF-E001")
}
