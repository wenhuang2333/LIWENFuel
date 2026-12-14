///|
/// 第二 GC 扫描器的控制结构验证（远期规划 §3.2 第一条）。

///|
fn gc2w_module(body : Bytes) -> Bytes {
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
test "gc second scan: control structure is validated" {
  let valid = gc2w_module(b"\x00\x02\x40\x02\x40\x0c\x00\x0b\x0b\x0b")
  let scan = gc2_scan(valid)
  assert_eq(scan.uses.length(), 0)
  let bodies : Array[Bytes] = [
    b"\x00\x0c\x01\x0b",
    b"\x00\x02\x40\x0e\x00\x02\x0b\x0b",
    b"\x00\x02\x40\x00\xfb\x18\x03\x02\x6e\x6b\x0b\x0b",
    b"\x00\x02\x40\x00\xd5\x02\x0b\x0b",
    b"\x00\x02\x40\x05\x0b\x0b",
    b"\x00\x0b\x0b",
    b"\x00\x02\x40\x0b",
  ]
  for body in bodies {
    let bad = try gc2_scan(gc2w_module(body)) catch {
      err => err
    } noraise {
      _ => abort("expected " + body.length().to_string())
    }
    assert_eq(bad.code(), "LF-E001")
  }
}

///|
test "gc second scan: index spaces, start and direct operands are recorded" {
  let body = b"\x00\x10\x00\x23\x00\x1A\x41\x00\x24\x00" +
    b"\xFC\x08\x00\x00\xFC\x09\x00\x0B"
  let body_payload = b"\x01" +
    @wasm.encode_uleb32(body.length().reinterpret_as_uint()) +
    body
  let module_bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x05\x03\x01\x00\x01" +
    b"\x06\x06\x01\x7F\x00\x23\x00\x0B" +
    b"\x08\x01\x00" +
    b"\x09\x05\x01\x01\x00\x01\x00" +
    b"\x0C\x01\x01" +
    b"\x0A" +
    @wasm.encode_uleb32(body_payload.length().reinterpret_as_uint()) +
    body_payload +
    b"\x0B\x03\x01\x01\x00"
  let scan = gc2_scan(module_bytes)
  assert_eq(scan.call_uses.length(), 1)
  assert_eq(scan.call_uses[0].value, 0)
  assert_eq(scan.global_uses.length(), 2)
  assert_eq(scan.global_uses[0].value, 0)
  assert_eq(scan.global_uses[0].kind, "global.get")
  assert_eq(scan.global_uses[1].value, 0)
  assert_eq(scan.global_uses[1].kind, "global.set")
  assert_eq(scan.memory_uses.length(), 1)
  assert_eq(scan.local_uses.length(), 0)
  assert_eq(scan.local_counts.length(), 1)
  assert_eq(scan.local_counts[0], 0)
  assert_eq(scan.data_uses.length(), 2)
  assert_eq(scan.data_uses[0].value, 0)
  assert_eq(scan.data_uses[1].value, 0)
  let scope = gc2_scan_ref_func_scope(module_bytes)
  assert_eq(scope.func_count, 1)
  assert_eq(scope.func_types.length(), 1)
  assert_eq(scope.func_types[0], 0)
  assert_eq(scope.global_count, 1)
  assert_eq(scope.start_index, Some(0))
  assert_eq(scope.start_offset, 33)
  assert_eq(scope.elem_func_uses.length(), 1)
  assert_eq(scope.elem_func_uses[0].value, 0)
  assert_eq(scope.global_mutable.length(), 1)
  assert_eq(scope.global_mutable[0], false)
  assert_eq(scope.const_global_uses.length(), 1)
  assert_eq(scope.const_global_uses[0].value, 0)
  assert_eq(scope.const_global_uses[0].available, 0)
  assert_eq(scope.const_type_uses.length(), 1)
  assert_eq(scope.const_type_uses[0].expected, "i32")
  assert_eq(scope.const_type_uses[0].actual, "i32")
  assert_eq(scope.const_type_uses[0].pushed, 1)
  assert_eq(scope.const_type_uses[0].known, true)
}

///|
test "gc second scan: exports and imported tables are recorded" {
  let module_bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x04\x04\x01\x70\x00\x01" +
    b"\x05\x03\x01\x00\x01" +
    b"\x06\x06\x01\x7F\x00\x41\x00\x0B" +
    b"\x07\x11\x04\x01f\x00\x00\x01t\x01\x00\x01m\x02\x00\x01g\x03\x00" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let scope = gc2_scan_ref_func_scope(module_bytes)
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
  let imported = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x09\x01\x01m\x01t\x01\x70\x00\x01" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let imported_scope = gc2_scan_ref_func_scope(imported)
  assert_eq(imported_scope.table_count, 1)
  assert_eq(imported_scope.export_uses.length(), 0)
  let bad_utf8 = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x07\x05\x01\x01\xFF\x00\x00" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let rejected = try gc2_scan_ref_func_scope(bad_utf8) catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(rejected)
}

///|
test "gc second scan: function and code section lengths must agree" {
  let code_without_func = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x0a\x04\x01\x02\x00\x0b"
  let rejected = try gc2_scan_ref_func_scope(code_without_func) catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(rejected)
}

///|
test "gc second scan: section order and duplicate sections are rejected" {
  let valid = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x09\x04\x01\x01\x00\x00" +
    b"\x0c\x01\x01" +
    b"\x0a\x04\x01\x02\x00\x0b" +
    b"\x0b\x03\x01\x01\x00"
  let scope = gc2_scan_ref_func_scope(valid)
  assert_eq(scope.func_count, 1)
  let late_func = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x0a\x04\x01\x02\x00\x0b" +
    b"\x03\x02\x01\x00"
  let late = try gc2_scan_ref_func_scope(late_func) catch {
    err => err
  } noraise {
    _ => abort("expected out-of-order function rejection")
  }
  assert_eq(late.code(), "LF-E001")
  assert_eq(late.reason(), "second GC scan: section out of order: function")
  let dup_type = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x04\x01\x02\x00\x0b"
  let dup = try gc2_scan_ref_func_scope(dup_type) catch {
    err => err
  } noraise {
    _ => abort("expected duplicate type rejection")
  }
  assert_eq(dup.code(), "LF-E001")
  assert_eq(dup.reason(), "second GC scan: section out of order: type")
}

///|
test "gc second scan: data count must match the data section" {
  let mismatch = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0c\x01\x02" +
    b"\x0a\x04\x01\x02\x00\x0b" +
    b"\x0b\x03\x01\x01\x00"
  let bad = try gc2_scan(mismatch) catch {
    err => err
  } noraise {
    _ => abort("expected data count mismatch rejection")
  }
  assert_eq(bad.code(), "LF-E001")
  assert_eq(
    bad.reason(),
    "second GC scan: data count and data section length mismatch",
  )
  let trailing = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0c\x02\x01\x00" +
    b"\x0a\x04\x01\x02\x00\x0b" +
    b"\x0b\x03\x01\x01\x00"
  let bad_trailing = try gc2_scan(trailing) catch {
    err => err
  } noraise {
    _ => abort("expected trailing data count rejection")
  }
  assert_eq(
    bad_trailing.reason(),
    "second GC scan: trailing bytes in data count section",
  )
}

///|
test "gc second scan: import and memory sections must be well-formed" {
  let valid = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x07\x01\x01m\x01f\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x05\x03\x01\x00\x00" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let _ = gc2_scan_ref_func_scope(valid)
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
    let err = try gc2_scan_ref_func_scope(bytes) catch {
      err => err
    } noraise {
      _ => abort("expected import rejection")
    }
    assert_eq(err.code(), "LF-E001")
  }
  let bad_name = try gc2_scan_ref_func_scope(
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
  assert_eq(bad_name.reason(), "second GC scan: invalid UTF-8 name")
  let tag = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x08\x01\x01m\x01t\x04\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let tag_err = try gc2_scan_ref_func_scope(tag) catch {
    err => err
  } noraise {
    _ => abort("expected tag import rejection")
  }
  assert_eq(tag_err.code(), "LF-E002")
  assert_eq(tag_err.reason(), "exception handling (tag import)")
  let bad_memory = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x05\x03\x01\x03\x01" +
    b"\x0A\x04\x01\x02\x00\x0B"
  let mem_err = try gc2_scan_ref_func_scope(bad_memory) catch {
    err => err
  } noraise {
    _ => abort("expected bad memory limits rejection")
  }
  assert_eq(mem_err.code(), "LF-E001")
}

///|
test "gc second scan: memory limits semantics are checked" {
  let prefix = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00"
  let suffix = b"\x0A\x04\x01\x02\x00\x0B"
  let shared_no_max = prefix + b"\x05\x03\x01\x02\x01" + suffix
  let shared_err = try gc2_scan_ref_func_scope(shared_no_max) catch {
    err => err
  } noraise {
    _ => abort("expected shared memory rejection")
  }
  assert_eq(shared_err.code(), "LF-E001")
  assert_eq(
    shared_err.reason(), "second shape scan: shared memory must have maximum size",
  )
  let reserved_flags = prefix + b"\x05\x03\x01\x08\x00" + suffix
  let reserved_err = try gc2_scan_ref_func_scope(reserved_flags) catch {
    err => err
  } noraise {
    _ => abort("expected reserved limits flags rejection")
  }
  assert_eq(reserved_err.code(), "LF-E002")
  let shared_with_max = prefix + b"\x05\x04\x01\x03\x01\x02" + suffix
  let _ = gc2_scan_ref_func_scope(shared_with_max)
}

///|
test "gc second scan: exception handling constructs are unsupported" {
  let prefix = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00"
  let suffix = b"\x0A\x04\x01\x02\x00\x0B"
  let tag_section = prefix + b"\x0D\x01\x00" + suffix
  let tag_err = try gc2_scan_ref_func_scope(tag_section) catch {
    err => err
  } noraise {
    _ => abort("expected tag section rejection")
  }
  assert_eq(tag_err.code(), "LF-E002")
  assert_eq(tag_err.reason(), "exception handling (tag section)")
  let tag_export = prefix + b"\x07\x05\x01\x01f\x04\x00" + suffix
  let export_err = try gc2_scan_ref_func_scope(tag_export) catch {
    err => err
  } noraise {
    _ => abort("expected tag export rejection")
  }
  assert_eq(export_err.code(), "LF-E002")
  assert_eq(export_err.reason(), "exception handling (tag export)")
}

///|
test "gc second scan: block type bytes are checked" {
  let prefix = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00"
  let block_unknown = prefix + b"\x0A\x08\x01\x06\x00\x02\x7A\x01\x0B\x0B"
  let block_err = try gc2_scan(block_unknown) catch {
    err => err
  } noraise {
    _ => abort("expected negative block type rejection")
  }
  assert_eq(block_err.code(), "LF-E001")
  let block_gc = prefix + b"\x0A\x08\x01\x06\x00\x02\x6B\x01\x0B\x0B"
  let _ = gc2_scan(block_gc)
}

