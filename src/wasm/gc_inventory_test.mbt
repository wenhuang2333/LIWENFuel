///|
fn inventory_core_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a\x06\x01\x04\x00\x41\x00\x0b"
}

///|
fn inventory_gc_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a\x14\x01\x12\x00" +
  b"\xfb\x00\x00" +
  b"\xfb\x08\x00\x02" +
  b"\xfb\x14\x6e" +
  b"\xfb\x18\x00\x00\x6e\x6b" +
  b"\x0b"
}

///|
test "gc inventory: a Core body has no GC instruction" {
  let inventory = @wasm.scan_gc_instructions(inventory_core_module())
  assert_eq(inventory.body_count, 1)
  assert_eq(inventory.instructions.length(), 0)
}

///|
test "gc inventory: subopcodes, immediates and offsets are recorded" {
  let inventory = @wasm.scan_gc_instructions(inventory_gc_module())
  assert_eq(inventory.body_count, 1)
  assert_eq(inventory.instructions.length(), 4)
  let struct_new = inventory.instructions[0]
  assert_eq(struct_new.name, "struct.new")
  assert_eq(struct_new.subopcode, 0x00)
  assert_eq(struct_new.offset, 23)
  assert_eq(struct_new.body_index, 0)
  assert_eq(struct_new.immediates.length(), 1)
  assert_eq(struct_new.immediates[0].kind, "typeidx")
  assert_eq(struct_new.immediates[0].value, "0")
  assert_eq(struct_new.immediates[0].offset, 25)
  let array_new = inventory.instructions[1]
  assert_eq(array_new.name, "array.new_fixed")
  assert_eq(array_new.offset, 26)
  assert_eq(array_new.immediates.length(), 2)
  assert_eq(array_new.immediates[0].kind, "typeidx")
  assert_eq(array_new.immediates[1].kind, "u32")
  assert_eq(array_new.immediates[1].value, "2")
  let ref_test = inventory.instructions[2]
  assert_eq(ref_test.name, "ref.test")
  assert_eq(ref_test.immediates[0].kind, "heaptype")
  assert_eq(ref_test.immediates[0].value, "any")
  assert_eq(ref_test.immediates[0].offset, 32)
  let br_on_cast = inventory.instructions[3]
  assert_eq(br_on_cast.name, "br_on_cast")
  assert_eq(br_on_cast.offset, 33)
  assert_eq(br_on_cast.immediates.length(), 4)
  assert_eq(br_on_cast.immediates[0].kind, "castflags")
  assert_eq(br_on_cast.immediates[0].value, "0")
  assert_eq(br_on_cast.immediates[0].offset, 35)
  assert_eq(br_on_cast.immediates[1].kind, "labelidx")
  assert_eq(br_on_cast.immediates[1].value, "0")
  assert_eq(br_on_cast.immediates[1].offset, 36)
  assert_eq(br_on_cast.immediates[2].value, "any")
  assert_eq(br_on_cast.immediates[2].offset, 37)
  assert_eq(br_on_cast.immediates[3].value, "struct")
  assert_eq(br_on_cast.immediates[3].offset, 38)
}

///|
test "gc inventory: struct field access records typeidx and fieldidx" {
  let inventory = @wasm.scan_gc_instructions(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x08\x01\x06\x00\xfb\x02\x00\x01\x0b",
  )
  assert_eq(inventory.instructions.length(), 1)
  let get = inventory.instructions[0]
  assert_eq(get.name, "struct.get")
  assert_eq(get.immediates.length(), 2)
  assert_eq(get.immediates[0].kind, "typeidx")
  assert_eq(get.immediates[0].value, "0")
  assert_eq(get.immediates[1].kind, "fieldidx")
  assert_eq(get.immediates[1].value, "1")
}

///|
test "gc inventory: GC block types and ref.null are skipped correctly" {
  // if (result (ref null any)) { ref.null any } else { ref.null func } end
  let inventory = @wasm.scan_gc_instructions(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x0d\x01\x0b\x00" +
    b"\x04\x63\x6e" +
    b"\xd0\x6e" +
    b"\x05" +
    b"\xd0\x70" +
    b"\x0b\x0b",
  )
  assert_eq(inventory.instructions.length(), 0)
}

///|
test "gc inventory: an unknown subopcode is rejected" {
  let unknown = try
    @wasm.scan_gc_instructions(
      b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
      b"\x01\x04\x01\x60\x00\x00" +
      b"\x03\x02\x01\x00" +
      b"\x0a\x06\x01\x04\x00\xfb\x7f\x0b",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(unknown.code(), "LF-E002")
}

///|
test "gc inventory: a truncated body is malformed" {
  let bad = try
    @wasm.scan_gc_instructions(
      b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x0a\x02\x01\x00",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(bad.code(), "LF-E001")
}

///|
test "gc inventory: invalid cast flags are rejected" {
  let bad = try
    @wasm.scan_gc_instructions(
      b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
      b"\x01\x04\x01\x60\x00\x00" +
      b"\x03\x02\x01\x00" +
      b"\x0a\x0a\x01\x08\x00\xfb\x18\x04\x00\x70\x70\x0b",
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(bad.code(), "LF-E001")
}

///|
fn inventory_body_module(body : Bytes) -> Bytes {
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a" +
  @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
  body_payload
}

///|
test "gc inventory: nested control labels are accepted" {
  let inventory = @wasm.scan_gc_instructions(
    inventory_body_module(b"\x00\x02\x40\x02\x40\x0c\x00\x0b\x0b\x0b"),
  )
  assert_eq(inventory.body_count, 1)
  assert_eq(inventory.instructions.length(), 0)
}

///|
test "gc inventory: a branch label outside the control stack is rejected" {
  let bad = try
    @wasm.scan_gc_instructions(inventory_body_module(b"\x00\x0c\x01\x0b"))
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(bad.code(), "LF-E001")
}

///|
test "gc inventory: a br_table label outside the control stack is rejected" {
  let bad = try
    @wasm.scan_gc_instructions(
      inventory_body_module(b"\x00\x02\x40\x0e\x00\x02\x0b\x0b"),
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(bad.code(), "LF-E001")
}

///|
test "gc inventory: a br_on_cast label outside the control stack is rejected" {
  let bad = try
    @wasm.scan_gc_instructions(
      inventory_body_module(b"\x00\x02\x40\x00\xfb\x18\x03\x02\x6e\x6b\x0b\x0b"),
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(bad.code(), "LF-E001")
}

///|
test "gc inventory: a br_on_null label outside the control stack is rejected" {
  let bad = try
    @wasm.scan_gc_instructions(
      inventory_body_module(b"\x00\x02\x40\x00\xd5\x02\x0b\x0b"),
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(bad.code(), "LF-E001")
}

///|
test "gc inventory: else outside if is rejected" {
  let bad = try
    @wasm.scan_gc_instructions(
      inventory_body_module(b"\x00\x02\x40\x05\x0b\x0b"),
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(bad.code(), "LF-E001")
}

///|
test "gc inventory: a repeated else is rejected" {
  let bad = try
    @wasm.scan_gc_instructions(
      inventory_body_module(b"\x00\x04\x40\x05\x05\x0b\x0b"),
    )
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(bad.code(), "LF-E001")
}

///|
test "gc inventory: a second function end is rejected" {
  let bad = try
    @wasm.scan_gc_instructions(inventory_body_module(b"\x00\x0b\x0b"))
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(bad.code(), "LF-E001")
}

///|
test "gc inventory: a body without a final end is rejected" {
  let bad = try
    @wasm.scan_gc_instructions(inventory_body_module(b"\x00\x02\x40\x0b"))
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(bad.code(), "LF-E001")
}

///|
test "gc inventory: ref.func uses record their function indices and offsets" {
  let inventory = @wasm.scan_gc_instructions(
    inventory_body_module(b"\x00\xD2\x00\x1A\x0B"),
  )
  assert_eq(inventory.ref_func_uses.length(), 1)
  assert_eq(inventory.ref_func_uses[0].value, 0)
  assert_eq(inventory.ref_func_uses[0].offset, 23)
}

///|
test "gc inventory: call, global and data operands are recorded" {
  let inventory = @wasm.scan_gc_instructions(
    inventory_body_module(
      b"\x00\x10\x00\x23\x00\x1A\x41\x00\x24\x00" +
      b"\xFC\x08\x00\x00\xFC\x09\x00\x0B",
    ),
  )
  assert_eq(inventory.call_uses.length(), 1)
  assert_eq(inventory.call_uses[0].kind, "call")
  assert_eq(inventory.call_uses[0].value, 0)
  assert_eq(inventory.call_uses[0].offset, 24)
  assert_eq(inventory.global_uses.length(), 2)
  assert_eq(inventory.global_uses[0].kind, "global.get")
  assert_eq(inventory.global_uses[0].value, 0)
  assert_eq(inventory.global_uses[0].offset, 26)
  assert_eq(inventory.global_uses[1].kind, "global.set")
  assert_eq(inventory.global_uses[1].value, 0)
  assert_eq(inventory.global_uses[1].offset, 31)
  assert_eq(inventory.data_uses.length(), 2)
  assert_eq(inventory.data_uses[0].kind, "memory.init")
  assert_eq(inventory.data_uses[0].value, 0)
  assert_eq(inventory.data_uses[0].offset, 34)
  assert_eq(inventory.data_uses[1].kind, "data.drop")
  assert_eq(inventory.data_uses[1].value, 0)
  assert_eq(inventory.data_uses[1].offset, 38)
}

///|
test "gc inventory: table and element instruction operands are recorded" {
  let inventory = @wasm.scan_gc_instructions(
    inventory_body_module(
      b"\x00\x25\x01\x1A\x26\x02\xFC\x0C\x03\x04" +
      b"\xFC\x0D\x05\xFC\x0E\x06\x07" +
      b"\xFC\x0F\x08\xFC\x10\x09\xFC\x11\x0A\x0B",
    ),
  )
  assert_eq(inventory.table_index_uses.length(), 5)
  assert_eq(inventory.table_index_uses[0].kind, "table.get")
  assert_eq(inventory.table_index_uses[0].value, 1)
  assert_eq(inventory.table_index_uses[0].offset, 23)
  assert_eq(inventory.table_index_uses[1].kind, "table.set")
  assert_eq(inventory.table_index_uses[1].value, 2)
  assert_eq(inventory.table_index_uses[2].kind, "table.grow")
  assert_eq(inventory.table_index_uses[2].value, 8)
  assert_eq(inventory.table_index_uses[3].kind, "table.size")
  assert_eq(inventory.table_index_uses[3].value, 9)
  assert_eq(inventory.table_index_uses[4].kind, "table.fill")
  assert_eq(inventory.table_index_uses[4].value, 10)
  assert_eq(inventory.table_init_uses.length(), 1)
  assert_eq(inventory.table_init_uses[0].elem_index, 3)
  assert_eq(inventory.table_init_uses[0].table_index, 4)
  assert_eq(inventory.table_init_uses[0].offset, 28)
  assert_eq(inventory.elem_index_uses.length(), 1)
  assert_eq(inventory.elem_index_uses[0].value, 5)
  assert_eq(inventory.elem_index_uses[0].offset, 32)
  assert_eq(inventory.table_copy_uses.length(), 1)
  assert_eq(inventory.table_copy_uses[0].dest, 6)
  assert_eq(inventory.table_copy_uses[0].source, 7)
  assert_eq(inventory.table_copy_uses[0].offset, 35)
}

///|
test "gc inventory: data count must match the data section" {
  let mismatch = try
    @wasm.scan_gc_instructions(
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
