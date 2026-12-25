///|
test "gc segments: element, data count and data sections are counted" {
  let counts = @wasm.scan_segment_counts(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x09\x04\x01\x01\x00\x00" +
    b"\x0c\x01\x01" +
    b"\x0b\x03\x01\x01\x00",
  )
  assert_eq(counts.element_count, 1)
  assert_eq(counts.data_count, 1)
}

///|
test "gc segments: absent sections count as zero" {
  let counts = @wasm.scan_segment_counts(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00",
  )
  assert_eq(counts.element_count, 0)
  assert_eq(counts.data_count, 0)
}

///|
test "gc segments: a malformed count section is rejected" {
  let bad = @wasm.scan_segment_counts(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x0c\x01\x80",
  ) catch { err => err } noraise { _ => abort("expected") }
  assert_eq(bad.code(), "LF-E001")
}

///|
test "gc segments: element segment declared types are recorded" {
  let counts = @wasm.scan_segment_counts(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x09\x0c\x02" +
    b"\x01\x00\x01\x00" +
    b"\x05\x63\x6b\x01\xd0\x6b\x0b",
  )
  assert_eq(counts.element_count, 2)
  assert_eq(counts.element_types.length(), 2)
  assert_eq(counts.element_types[0], "(ref func)")
  assert_eq(counts.element_types[1], "(ref null struct)")
}

///|
test "gc shape: active element segments record target tables and types" {
  let elements = @wasm.scan_element_decls(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x07\x02\x70\x00\x01\x6F\x00\x01" +
    b"\x09\x0F\x02" +
    b"\x02\x01\x41\x00\x0B\x00\x01\x00" +
    b"\x05\x6F\x01\xD0\x6F\x0B",
  )
  assert_eq(elements.length(), 1)
  assert_eq(elements[0].table_index, 1)
  assert_eq(elements[0].element_type, "(ref func)")
  assert_eq(elements[0].offset, 21)
}

///|
test "gc shape: expression segments carry their declared reftype" {
  let elements = @wasm.scan_element_decls(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x04\x01\x70\x00\x01" +
    b"\x09\x14\x02" +
    b"\x06\x00\x41\x00\x0B\x63\x00\x01\xD0\x00\x0B" +
    b"\x04\x41\x00\x0B\x01\xD0\x70\x0B",
  )
  assert_eq(elements.length(), 2)
  assert_eq(elements[0].table_index, 0)
  assert_eq(elements[0].element_type, "(ref null type#0)")
  assert_eq(elements[0].offset, 18)
  assert_eq(elements[1].table_index, 0)
  assert_eq(elements[1].element_type, "(ref null func)")
  assert_eq(elements[1].offset, 28)
}

///|
test "gc shape: ref.func scope records declarations and constant uses" {
  let scope = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x07\x01\x01\x6D\x01\x66\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x06\x06\x01\x70\x00\xD2\x01\x0B" +
    b"\x07\x05\x01\x01\x67\x00\x01" +
    b"\x09\x0B\x02" +
    b"\x01\x00\x01\x01" +
    b"\x05\x70\x01\xD2\x01\x0B" +
    b"\x0A\x07\x01\x05\x00\xD2\x01\x1A\x0B",
  )
  assert_eq(scope.func_count, 2)
  // 全局初始化、导出、索引式元素段与元素表达式各声明函数 1。
  assert_eq(scope.declared.length(), 4)
  assert_eq(scope.declared[0], 1)
  assert_eq(scope.declared[1], 1)
  assert_eq(scope.declared[2], 1)
  assert_eq(scope.declared[3], 1)
  assert_eq(scope.const_uses.length(), 2)
  assert_eq(scope.const_uses[0].value, 1)
  assert_eq(scope.const_uses[0].offset, 32)
  assert_eq(scope.const_uses[1].value, 1)
  assert_eq(scope.const_uses[1].offset, 52)
}

///|
test "gc shape: global and table initializers declare ref.func targets" {
  let global_only = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x06\x06\x01\x70\x00\xD2\x00\x0B" +
    b"\x0A\x06\x01\x04\x00\xD2\x00\x0B",
  )
  assert_eq(global_only.declared.length(), 1)
  assert_eq(global_only.declared[0], 0)
  assert_eq(global_only.const_uses.length(), 1)
  let table_only = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x04\x0A\x01\x40\x00\x64\x70\x00\x01\xD2\x00\x0B" +
    b"\x0A\x06\x01\x04\x00\xD2\x00\x0B",
  )
  assert_eq(table_only.declared.length(), 1)
  assert_eq(table_only.declared[0], 0)
  assert_eq(table_only.const_uses.length(), 1)
}

///|
test "gc shape: ref.func scope records table and memory limits" {
  let imported = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x0E\x02\x00\x00\x01\x70\x01\x02\x03\x00\x00\x02\x01\x02\x03",
  )
  assert_eq(imported.limits.length(), 2)
  assert_eq(imported.limits[0].kind, "table")
  assert_eq(imported.limits[0].min, 2)
  assert_eq(imported.limits[0].max, Some(3))
  assert_eq(imported.limits[0].offset, 15)
  assert_eq(imported.limits[1].kind, "memory")
  assert_eq(imported.limits[1].min, 2)
  assert_eq(imported.limits[1].max, Some(3))
  assert_eq(imported.limits[1].offset, 21)
  let defined = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x05\x01\x70\x01\x02\x03" +
    b"\x05\x04\x01\x01\x02\x03",
  )
  assert_eq(defined.limits.length(), 2)
  assert_eq(defined.limits[0].kind, "table")
  assert_eq(defined.limits[0].min, 2)
  assert_eq(defined.limits[0].max, Some(3))
  assert_eq(defined.limits[0].offset, 12)
  assert_eq(defined.limits[1].kind, "memory")
  assert_eq(defined.limits[1].min, 2)
  assert_eq(defined.limits[1].max, Some(3))
  assert_eq(defined.limits[1].offset, 18)
  let unbounded = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x04\x01\x70\x00\x02" +
    b"\x05\x03\x01\x00\x02",
  )
  assert_eq(unbounded.limits.length(), 2)
  assert_eq(unbounded.limits[0].max, None)
  assert_eq(unbounded.limits[1].max, None)
}

///|
test "gc shape: limits keep values above 2^31-1 as raw u32 bits" {
  let table = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x09\x01\x70\x01\x01\xFF\xFF\xFF\xFF\x0F",
  )
  assert_eq(table.limits.length(), 1)
  assert_eq(table.limits[0].kind, "table")
  assert_eq(table.limits[0].min, 1)
  assert_eq(table.limits[0].max, Some(-1))
  let memory = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x05\x08\x01\x01\x01\xFF\xFF\xFF\xFF\x0F",
  )
  assert_eq(memory.limits.length(), 1)
  assert_eq(memory.limits[0].kind, "memory")
  assert_eq(memory.limits[0].min, 1)
  assert_eq(memory.limits[0].max, Some(-1))
}

///|
test "gc shape: exports record every index space and imported tables count" {
  let scope = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x04\x04\x01\x70\x00\x01" +
    b"\x05\x03\x01\x00\x01" +
    b"\x06\x06\x01\x7F\x00\x41\x00\x0B" +
    b"\x07\x11\x04\x01f\x00\x00\x01t\x01\x00\x01m\x02\x00\x01g\x03\x00" +
    b"\x0A\x04\x01\x02\x00\x0B",
  )
  assert_eq(scope.func_count, 1)
  assert_eq(scope.table_count, 1)
  assert_eq(scope.memory_count, 1)
  assert_eq(scope.global_count, 1)
  assert_eq(scope.export_uses.length(), 4)
  assert_eq(scope.export_uses[0].kind, "function")
  assert_eq(scope.export_uses[1].kind, "table")
  assert_eq(scope.export_uses[2].kind, "memory")
  assert_eq(scope.export_uses[3].kind, "global")
  assert_eq(scope.export_uses[0].name, "f")
  assert_eq(scope.export_uses[1].name, "t")
  assert_eq(scope.export_uses[2].name, "m")
  assert_eq(scope.export_uses[3].name, "g")
  assert_eq(scope.export_uses[0].offset, 43)
  assert_eq(scope.export_uses[1].offset, 47)
  assert_eq(scope.export_uses[2].offset, 51)
  assert_eq(scope.export_uses[3].offset, 55)
  assert_eq(scope.export_uses[0].name_offset, 40)
  assert_eq(scope.export_uses[1].name_offset, 44)
  assert_eq(scope.export_uses[2].name_offset, 48)
  assert_eq(scope.export_uses[3].name_offset, 52)
  let imported = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x09\x01\x01m\x01t\x01\x70\x00\x01" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B",
  )
  assert_eq(imported.table_count, 1)
  assert_eq(imported.memory_count, 0)
  assert_eq(imported.export_uses.length(), 0)
}

///|
test "gc shape: export names must be valid UTF-8" {
  let rejected = try @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x07\x05\x01\x01\xFF\x00\x00" +
    b"\x0A\x04\x01\x02\x00\x0B",
  ) catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(rejected)
  let valid = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x07\x0A\x01\x06\xE4\xBD\xA0\xE5\xA5\xBD\x00\x00" +
    b"\x0A\x04\x01\x02\x00\x0B",
  )
  assert_eq(valid.export_uses[0].name, "你好")
}

///|
test "gc shape: section order and duplicate sections are rejected" {
  let valid = @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x09\x04\x01\x01\x00\x00" +
    b"\x0C\x01\x01" +
    b"\x0A\x04\x01\x02\x00\x0B" +
    b"\x0B\x03\x01\x01\x00",
  )
  assert_eq(valid.func_count, 1)
  let dup_type = try @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B",
  ) catch {
    err => err
  } noraise {
    _ => abort("expected duplicate type rejection")
  }
  assert_eq(dup_type.code(), "LF-E001")
  let late_func = try @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x0A\x04\x01\x02\x00\x0B" +
    b"\x03\x02\x01\x00",
  ) catch {
    err => err
  } noraise {
    _ => abort("expected out-of-order function rejection")
  }
  assert_eq(late_func.reason(), "section out of order: function")
  let dup_code = try @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B" +
    b"\x0A\x04\x01\x02\x00\x0B",
  ) catch {
    err => err
  } noraise {
    _ => abort("expected duplicate code rejection")
  }
  assert_eq(dup_code.reason(), "section out of order: code")
  let late_datacount = try @wasm.scan_ref_func_scope(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B" +
    b"\x0C\x01\x01",
  ) catch {
    err => err
  } noraise {
    _ => abort("expected out-of-order datacount rejection")
  }
  assert_eq(late_datacount.reason(), "section out of order: datacount")
}

///|
test "gc segments: data count must match the data section" {
  let mismatch = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0C\x01\x02" +
    b"\x0A\x04\x01\x02\x00\x0B" +
    b"\x0B\x03\x01\x01\x00"
  let bad_counts = try @wasm.scan_segment_counts(mismatch) catch {
    err => err
  } noraise {
    _ => abort("expected data count mismatch rejection")
  }
  assert_eq(bad_counts.code(), "LF-E001")
  assert_eq(bad_counts.reason(), "data count and data section length mismatch")
  let bad_scope = try @wasm.scan_ref_func_scope(mismatch) catch {
    err => err
  } noraise {
    _ => abort("expected data count mismatch rejection")
  }
  assert_eq(bad_scope.code(), "LF-E001")
  let bad_graph = try @wasm.parse_gc_type_graph(mismatch) catch {
    err => err
  } noraise {
    _ => abort("expected data count mismatch rejection")
  }
  assert_eq(bad_graph.code(), "LF-E001")
  let bad_inventory = try @wasm.scan_gc_instructions(mismatch) catch {
    err => err
  } noraise {
    _ => abort("expected data count mismatch rejection")
  }
  assert_eq(bad_inventory.code(), "LF-E001")
  let bad_decode = try @wasm.decode_module(mismatch) catch {
    err => err
  } noraise {
    _ => abort("expected data count mismatch rejection")
  }
  assert_eq(bad_decode.code(), "LF-E001")
  let absent = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0C\x01\x01" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let bad_absent = try @wasm.scan_segment_counts(absent) catch {
    err => err
  } noraise {
    _ => abort("expected absent data section rejection")
  }
  assert_eq(
    bad_absent.reason(),
    "data count is non-zero but data section is absent",
  )
  let empty = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0C\x00" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let bad_empty = try @wasm.scan_segment_counts(empty) catch {
    err => err
  } noraise {
    _ => abort("expected empty data count rejection")
  }
  assert_eq(bad_empty.code(), "LF-E001")
  let trailing = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0C\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B" +
    b"\x0B\x03\x01\x01\x00"
  let bad_trailing = try @wasm.scan_segment_counts(trailing) catch {
    err => err
  } noraise {
    _ => abort("expected trailing data count rejection")
  }
  assert_eq(bad_trailing.reason(), "trailing bytes in data count section")
  let bad_flags = try @wasm.scan_data_section_layout(
    b"\x01\x03\x00", 0,
  ) catch {
    err => err
  } noraise {
    _ => abort("expected bad data flags rejection")
  }
  assert_eq(bad_flags.reason(), "bad data segment flags 3")
}

///|
test "gc segments: import and memory sections must be well-formed" {
  let valid = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x07\x01\x01m\x01f\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x05\x03\x01\x00\x00" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let _ = @wasm.scan_ref_func_scope(valid)
  let graph = @wasm.parse_gc_type_graph(valid)
  assert_eq(graph.types.length(), 1)
  let _ = @wasm.scan_gc_instructions(valid)
  let _ = @wasm.decode_module(valid)
  assert_eq(@wasm.scan_memory_section(b"\x01\x00\x00", 0), 1)
  assert_eq(@wasm.scan_memory_section(b"\x02\x00\x00\x00\x00", 0), 2)
  let bad_imports : Array[Bytes] = [
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x07\x01\x01\xFF\x01f\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x07\x01\x01m\x01\xFF\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x07\x01\x01m\x01f\x05\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B",
  ]
  for bytes in bad_imports {
    let scope = try @wasm.scan_ref_func_scope(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected import rejection")
    }
    assert_eq(scope.code(), "LF-E001")
    let graph_err = try @wasm.parse_gc_type_graph(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected import rejection")
    }
    assert_eq(graph_err.code(), "LF-E001")
    let inventory_err = try @wasm.scan_gc_instructions(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected import rejection")
    }
    assert_eq(inventory_err.code(), "LF-E001")
    let decode_err = try @wasm.decode_module(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected import rejection")
    }
    assert_eq(decode_err.code(), "LF-E001")
  }
  let bad_name = try @wasm.decode_module(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x07\x01\x01\xFF\x01f\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B",
  ) catch {
    err => err
  } noraise {
    _ => abort("expected invalid UTF-8 import name rejection")
  }
  assert_eq(bad_name.reason(), "invalid UTF-8 name")
  let bad_kind = try @wasm.parse_gc_type_graph(
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x07\x01\x01m\x01f\x05\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B",
  ) catch {
    err => err
  } noraise {
    _ => abort("expected bad import kind rejection")
  }
  assert_eq(bad_kind.reason(), "bad import kind 0x5")
  let tag = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x08\x01\x01m\x01t\x04\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let tag_scope = try @wasm.scan_ref_func_scope(tag) catch {
    err => err
  } noraise {
    _ => abort("expected tag import rejection")
  }
  assert_eq(tag_scope.code(), "LF-E002")
  assert_eq(tag_scope.reason(), "exception handling (tag import)")
  let tag_graph = try @wasm.parse_gc_type_graph(tag) catch {
    err => err
  } noraise {
    _ => abort("expected tag import rejection")
  }
  assert_eq(tag_graph.code(), "LF-E002")
  let tag_inventory = try @wasm.scan_gc_instructions(tag) catch {
    err => err
  } noraise {
    _ => abort("expected tag import rejection")
  }
  assert_eq(tag_inventory.code(), "LF-E002")
  let tag_decode = try @wasm.decode_module(tag) catch {
    err => err
  } noraise {
    _ => abort("expected tag import rejection")
  }
  assert_eq(tag_decode.code(), "LF-E002")
  let bad_memory = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x05\x03\x01\x03\x01" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let mem_scope = try @wasm.scan_ref_func_scope(bad_memory) catch {
    err => err
  } noraise {
    _ => abort("expected bad memory limits rejection")
  }
  assert_eq(mem_scope.code(), "LF-E001")
  let mem_graph = try @wasm.parse_gc_type_graph(bad_memory) catch {
    err => err
  } noraise {
    _ => abort("expected bad memory limits rejection")
  }
  assert_eq(mem_graph.code(), "LF-E001")
  let mem_inventory = try @wasm.scan_gc_instructions(bad_memory) catch {
    err => err
  } noraise {
    _ => abort("expected bad memory limits rejection")
  }
  assert_eq(mem_inventory.code(), "LF-E001")
  let mem_decode = try @wasm.decode_module(bad_memory) catch {
    err => err
  } noraise {
    _ => abort("expected bad memory limits rejection")
  }
  assert_eq(mem_decode.code(), "LF-E001")
  let trailing = try @wasm.scan_memory_section(b"\x01\x00\x00\x00", 0) catch {
    err => err
  } noraise {
    _ => abort("expected trailing memory rejection")
  }
  assert_eq(trailing.reason(), "trailing bytes in memory section")
}

///|
test "gc segments: memory limits semantics are checked" {
  let prefix = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00"
  let suffix = b"\x0A\x04\x01\x02\x00\x0B"
  let shared_no_max = prefix + b"\x05\x03\x01\x02\x01" + suffix
  let reserved_flags = prefix + b"\x05\x03\x01\x08\x00" + suffix
  let shared_with_max = prefix + b"\x05\x04\x01\x03\x01\x02" + suffix
  let shared_scope = try @wasm.scan_ref_func_scope(shared_no_max) catch {
    err => err
  } noraise {
    _ => abort("expected shared memory rejection")
  }
  assert_eq(shared_scope.code(), "LF-E001")
  assert_eq(shared_scope.reason(), "shared memory must have maximum size")
  let shared_graph = try @wasm.parse_gc_type_graph(shared_no_max) catch {
    err => err
  } noraise {
    _ => abort("expected shared memory rejection")
  }
  assert_eq(shared_graph.code(), "LF-E001")
  let shared_inventory = try @wasm.scan_gc_instructions(shared_no_max) catch {
    err => err
  } noraise {
    _ => abort("expected shared memory rejection")
  }
  assert_eq(shared_inventory.code(), "LF-E001")
  let shared_decode = try @wasm.decode_module(shared_no_max) catch {
    err => err
  } noraise {
    _ => abort("expected shared memory rejection")
  }
  assert_eq(shared_decode.code(), "LF-E001")
  let reserved_scope = try @wasm.scan_ref_func_scope(reserved_flags) catch {
    err => err
  } noraise {
    _ => abort("expected reserved limits flags rejection")
  }
  assert_eq(reserved_scope.code(), "LF-E002")
  let reserved_graph = try @wasm.parse_gc_type_graph(reserved_flags) catch {
    err => err
  } noraise {
    _ => abort("expected reserved limits flags rejection")
  }
  assert_eq(reserved_graph.code(), "LF-E002")
  let reserved_inventory = try @wasm.scan_gc_instructions(reserved_flags) catch {
    err => err
  } noraise {
    _ => abort("expected reserved limits flags rejection")
  }
  assert_eq(reserved_inventory.code(), "LF-E002")
  let reserved_decode = try @wasm.decode_module(reserved_flags) catch {
    err => err
  } noraise {
    _ => abort("expected reserved limits flags rejection")
  }
  assert_eq(reserved_decode.code(), "LF-E002")
  let shared_decode_max = try @wasm.decode_module(shared_with_max) catch {
    err => err
  } noraise {
    _ => abort("expected shared memory with max rejection at admission")
  }
  assert_eq(shared_decode_max.code(), "LF-E002")
  let shared_graph_max = try @wasm.parse_gc_type_graph(shared_with_max) catch {
    err => err
  } noraise {
    _ => abort("expected shared memory with max rejection in gc graph")
  }
  assert_eq(shared_graph_max.code(), "LF-E002")
  let shared_inv_max = try @wasm.scan_gc_instructions(shared_with_max) catch {
    err => err
  } noraise {
    _ => abort("expected shared memory with max rejection in gc inventory")
  }
  assert_eq(shared_inv_max.code(), "LF-E002")
  let _ = @wasm.scan_ref_func_scope(shared_with_max)
  // limits flags 是单字节字面量；填充 LEB 编码（80 00）不是合法的 flags 0。
  let padded_memory = prefix + b"\x05\x04\x01\x80\x00\x01" + suffix
  let padded_table = prefix + b"\x04\x05\x01\x70\x80\x00\x01" + suffix
  for bytes in [padded_memory, padded_table] {
    let scope = try @wasm.scan_ref_func_scope(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected padded limits flags rejection")
    }
    assert_eq(scope.code(), "LF-E002")
    let graph = try @wasm.parse_gc_type_graph(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected padded limits flags rejection")
    }
    assert_eq(graph.code(), "LF-E002")
    let inventory = try @wasm.scan_gc_instructions(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected padded limits flags rejection")
    }
    assert_eq(inventory.code(), "LF-E002")
    let decoded = try @wasm.decode_module(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected padded limits flags rejection")
    }
    assert_eq(decoded.code(), "LF-E002")
  }
}

///|
test "gc segments: shared table limits are rejected as unsupported" {
  let prefix = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00"
  let suffix = b"\x0A\x04\x01\x02\x00\x0B"
  // 定义表：flags 3（shared + max）与 flags 2（shared 无 max）。
  let shared_with_max = prefix + b"\x04\x05\x01\x70\x03\x01\x02" + suffix
  let shared_no_max = prefix + b"\x04\x04\x01\x70\x02\x01" + suffix
  // 导入表同样只接受 flags 0/1。
  let imported_shared = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x0A\x01\x01m\x01t\x01\x70\x03\x01\x02" +
    b"\x03\x02\x01\x00" +
    suffix
  for bytes in [shared_with_max, shared_no_max, imported_shared] {
    let scope = try @wasm.scan_ref_func_scope(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected shared table rejection")
    }
    assert_eq(scope.code(), "LF-E002")
    let graph = try @wasm.parse_gc_type_graph(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected shared table rejection")
    }
    assert_eq(graph.code(), "LF-E002")
    let inventory = try @wasm.scan_gc_instructions(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected shared table rejection")
    }
    assert_eq(inventory.code(), "LF-E002")
    let decoded = try @wasm.decode_module(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected shared table rejection")
    }
    assert_eq(decoded.code(), "LF-E002")
  }
}

///|
test "gc segments: custom section names are structurally validated" {
  let suffix = b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let header = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let truncated = header + b"\x00\x03\x80\x70\x01" + suffix
  let invalid_utf8 = header + b"\x00\x02\x01\xFF" + suffix
  for bytes in [truncated, invalid_utf8] {
    let scope = try @wasm.scan_ref_func_scope(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected custom name rejection")
    }
    assert_eq(scope.code(), "LF-E001")
    let graph = try @wasm.parse_gc_type_graph(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected custom name rejection")
    }
    assert_eq(graph.code(), "LF-E001")
    let inventory = try @wasm.scan_gc_instructions(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected custom name rejection")
    }
    assert_eq(inventory.code(), "LF-E001")
    let decoded = try @wasm.decode_module(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected custom name rejection")
    }
    assert_eq(decoded.code(), "LF-E001")
  }
  let valid = header + b"\x00\x03\x01\x61\x00" + suffix
  let _ = @wasm.scan_ref_func_scope(valid)
  let _ = @wasm.parse_gc_type_graph(valid)
  let _ = @wasm.scan_gc_instructions(valid)
  let _ = @wasm.decode_module(valid)
}

///|
test "gc segments: shared-everything-threads import groups are unsupported" {
  let header = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  // 一个两组的 import section：kind 位置出现值类型字节 0x7f/0x7e。
  let payload = b"\x02\x00\x00\x7F\x02\x01\x33\x03\x7F\x01\x01\x27\x03\x7B\x00\x00\x01\x36\x02\x01\xC4\x68\xFE\xCC\x01"
  let module_bytes = header +
    b"\x02" + @wasm.encode_uleb32(payload.length().reinterpret_as_uint()) +
    payload
  let scope = try @wasm.scan_ref_func_scope(module_bytes) catch {
    err => err
  } noraise {
    _ => abort("expected import group rejection")
  }
  assert_eq(scope.code(), "LF-E002")
  assert_eq(scope.reason(), "import groups (shared-everything-threads)")
  let graph = try @wasm.parse_gc_type_graph(module_bytes) catch {
    err => err
  } noraise {
    _ => abort("expected import group rejection")
  }
  assert_eq(graph.code(), "LF-E002")
  let inventory = try @wasm.scan_gc_instructions(module_bytes) catch {
    err => err
  } noraise {
    _ => abort("expected import group rejection")
  }
  assert_eq(inventory.code(), "LF-E002")
  let decoded = try @wasm.decode_module(module_bytes) catch {
    err => err
  } noraise {
    _ => abort("expected import group rejection")
  }
  assert_eq(decoded.code(), "LF-E002")
  assert_eq(decoded.reason(), "import groups (shared-everything-threads)")
}

///|
test "gc graph and inventory: section payloads are structurally validated" {
  let header = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let ts = b"\x01\x04\x01\x60\x00\x00"
  let fs = b"\x03\x02\x01\x00"
  let cs = b"\x0A\x04\x01\x02\x00\x0B"
  let bad_sections : Array[Bytes] = [
    header + ts + fs + b"\x04\x04\x01\x70\x03\x01" + cs,
    header + ts + fs + b"\x06\x04\x01\x7A\x00\x0B" + cs,
    header + ts + fs + b"\x06\x07\x01\x7F\x00\x41\x00\x0B\x00" + cs,
    header + ts + fs + b"\x07\x05\x01\x01\xFF\x00\x00" + cs,
    header + ts + fs + b"\x07\x05\x01\x01f\x05\x00" + cs,
    header + ts + fs + b"\x08\x02\x00\x00" + cs,
    header + ts + fs + b"\x09\x02\x01\x08" + cs,
    header + ts + b"\x03\x02\x01\x80" + cs,
  ]
  for bytes in bad_sections {
    let graph = try @wasm.parse_gc_type_graph(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected graph rejection")
    }
    assert_true(graph.code() == "LF-E001" || graph.code() == "LF-E002")
    let inventory = try @wasm.scan_gc_instructions(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected inventory rejection")
    }
    assert_true(inventory.code() == "LF-E001" || inventory.code() == "LF-E002")
  }
  let bad_code : Array[Bytes] = [
    header + ts + fs + b"\x0A\x04\x01\x02\x00\xFF",
    header + ts + fs + b"\x0A\x04\x01\x02\x00\x41",
  ]
  for bytes in bad_code {
    let inventory = try @wasm.scan_gc_instructions(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected inventory rejection")
    }
    assert_true(inventory.code() == "LF-E001" || inventory.code() == "LF-E002")
  }
  let export_bad_kind = header + ts + fs +
    b"\x07\x05\x01\x01f\x05\x00" + cs
  let export_err = try @wasm.decode_module(export_bad_kind) catch {
    err => err
  } noraise {
    _ => abort("expected bad export kind rejection")
  }
  assert_eq(export_err.code(), "LF-E001")
  assert_eq(export_err.reason(), "bad export kind 5")
  let s8_module = header + ts + fs + b"\x08\x02\x00\x00" + cs
  let s8_err = try @wasm.decode_module(s8_module) catch {
    err => err
  } noraise {
    _ => abort("expected trailing start rejection")
  }
  assert_eq(s8_err.code(), "LF-E001")
  assert_eq(s8_err.reason(), "trailing bytes in start section")
}

///|
test "gc sections: exception handling constructs are unsupported" {
  let header = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let ts = b"\x01\x04\x01\x60\x00\x00"
  let fs = b"\x03\x02\x01\x00"
  let cs = b"\x0A\x04\x01\x02\x00\x0B"
  let tag_section = header + ts + fs + b"\x0D\x01\x00" + cs
  let tag_export = header + ts + fs + b"\x07\x05\x01\x01f\x04\x00" + cs
  let scope_tag = try @wasm.scan_ref_func_scope(tag_section) catch {
    err => err
  } noraise {
    _ => abort("expected tag section rejection")
  }
  assert_eq(scope_tag.code(), "LF-E002")
  assert_eq(scope_tag.reason(), "exception handling (tag section)")
  let graph_tag = try @wasm.parse_gc_type_graph(tag_section) catch {
    err => err
  } noraise {
    _ => abort("expected tag section rejection")
  }
  assert_eq(graph_tag.code(), "LF-E002")
  let inventory_tag = try @wasm.scan_gc_instructions(tag_section) catch {
    err => err
  } noraise {
    _ => abort("expected tag section rejection")
  }
  assert_eq(inventory_tag.code(), "LF-E002")
  let decode_tag = try @wasm.decode_module(tag_section) catch {
    err => err
  } noraise {
    _ => abort("expected tag section rejection")
  }
  assert_eq(decode_tag.code(), "LF-E002")
  assert_eq(decode_tag.reason(), "exception handling (tag section)")
  let scope_export = try @wasm.scan_ref_func_scope(tag_export) catch {
    err => err
  } noraise {
    _ => abort("expected tag export rejection")
  }
  assert_eq(scope_export.code(), "LF-E002")
  assert_eq(scope_export.reason(), "exception handling (tag export)")
  let graph_export = try @wasm.parse_gc_type_graph(tag_export) catch {
    err => err
  } noraise {
    _ => abort("expected tag export rejection")
  }
  assert_eq(graph_export.code(), "LF-E002")
  let inventory_export = try @wasm.scan_gc_instructions(tag_export) catch {
    err => err
  } noraise {
    _ => abort("expected tag export rejection")
  }
  assert_eq(inventory_export.code(), "LF-E002")
  let decode_export = try @wasm.decode_module(tag_export) catch {
    err => err
  } noraise {
    _ => abort("expected tag export rejection")
  }
  assert_eq(decode_export.code(), "LF-E002")
  assert_eq(decode_export.reason(), "exception handling (tag export)")
}
