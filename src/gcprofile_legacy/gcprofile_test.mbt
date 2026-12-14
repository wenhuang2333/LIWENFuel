///|
fn empty_module() -> Bytes {
  b"\x00\x61\x73\x6d\x01\x00\x00\x00"
}

///|
fn function_module(body : Bytes) -> Bytes {
  if body.length() != 4 {
    abort("function_module expects a 4-byte body")
  }
  empty_module() +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a\x06\x01\x04" +
  body
}

///|
test "the GC profile is closed and versioned" {
  let profile = @gcprofile_legacy.gc_profile()
  assert_eq(profile.profile_version, "gc-restricted-0")
  assert_eq(profile.status, "defined-unsupported")
  assert_eq(profile.supported_instructions.length(), 0)
  assert_eq(profile.supported_types.length(), 0)
  assert_eq(profile.instructions.length(), 31)
  assert_eq(profile.instructions[0].name, "struct.new")
  assert_eq(profile.instructions[30].name, "i31.get_u")
  assert_eq(profile.type_forms.length(), 7)
  assert_eq(profile.profile_sha256.length(), 64)
  assert_eq(profile.profile_sha256, @gcprofile_legacy.gc_profile_sha256())
}

///|
test "the profile digest is deterministic" {
  assert_eq(@gcprofile_legacy.gc_profile_sha256(), @gcprofile_legacy.gc_profile_sha256())
  let profile = @gcprofile_legacy.gc_profile()
  let text = profile.to_json()
  assert_true(text.contains("\"profile_version\": \"gc-restricted-0\""))
  assert_true(text.contains("\"supported_instructions\": []"))
}

///|
test "a Core module is not-GC" {
  let admission = @gcprofile_legacy.admit_gc(empty_module())
  assert_eq(admission.status, "not-gc")
  assert_eq(admission.code, None)
  assert_eq(admission.feature, None)
  assert_eq(admission.offset, None)
  assert_eq(admission.module_sha256.length(), 64)
}

///|
test "a GC instruction is rejected with its name" {
  let admission = @gcprofile_legacy.admit_gc(
    function_module(b"\x00\xfb\x00\x0b"),
  )
  assert_eq(admission.status, "rejected")
  assert_eq(admission.code, Some("LF-E002"))
  assert_eq(admission.feature, Some("GC struct.new"))
  match admission.offset {
    Some(value) => assert_true(value > 0)
    None => abort("rejection should carry an offset")
  }
}

///|
test "an unknown GC subopcode is rejected" {
  let admission = @gcprofile_legacy.admit_gc(
    function_module(b"\x00\xfb\x7f\x0b"),
  )
  assert_eq(admission.status, "rejected")
  assert_eq(admission.feature, Some("GC unknown opcode 0xfb 127"))
}

///|
test "GC type forms are unsupported, not malformed" {
  let rec_group = @gcprofile_legacy.admit_gc(
    empty_module() + b"\x01\x05\x01\x4e\x00\x00\x00\x00",
  )
  assert_eq(rec_group.status, "rejected")
  assert_eq(rec_group.feature, Some("GC (rec group)"))
  let struct_type = @gcprofile_legacy.admit_gc(empty_module() + b"\x01\x02\x01\x5f")
  assert_eq(struct_type.status, "rejected")
  assert_eq(struct_type.feature, Some("GC (struct type)"))
  let array_type = @gcprofile_legacy.admit_gc(empty_module() + b"\x01\x02\x01\x5e")
  assert_eq(array_type.status, "rejected")
  assert_eq(array_type.feature, Some("GC (array type)"))
  let sub_type = @gcprofile_legacy.admit_gc(empty_module() + b"\x01\x02\x01\x50")
  assert_eq(sub_type.status, "rejected")
  assert_eq(sub_type.feature, Some("GC (sub type)"))
  let ref_null = @gcprofile_legacy.admit_gc(
    empty_module() + b"\x01\x05\x01\x60\x01\x63\x00",
  )
  assert_eq(ref_null.status, "rejected")
  assert_eq(ref_null.feature, Some("GC (ref null type)"))
}

///|
test "a non-GC unsupported feature is still rejected" {
  let simd = function_module(b"\x00\xfd\x0c\x0b")
  let admission = @gcprofile_legacy.admit_gc(simd)
  assert_eq(admission.status, "rejected")
  assert_eq(admission.feature, Some("SIMD"))
  assert_true(admission.reason.contains("non-GC feature"))
}

///|
test "GC heap types in ref.null are named exactly" {
  let any = @gcprofile_legacy.admit_gc(function_module(b"\x00\xd0\x6e\x0b"))
  assert_eq(any.status, "rejected")
  assert_eq(any.feature, Some("GC (any heap type)"))
  let array = @gcprofile_legacy.admit_gc(function_module(b"\x00\xd0\x6a\x0b"))
  assert_eq(array.feature, Some("GC (array heap type)"))
  let struct_value = @gcprofile_legacy.admit_gc(function_module(b"\x00\xd0\x6b\x0b"))
  assert_eq(struct_value.feature, Some("GC (struct heap type)"))
}

///|
test "Core ref.null func and extern stay not-GC" {
  assert_eq(
    @gcprofile_legacy.admit_gc(function_module(b"\x00\xd0\x70\x0b")).status,
    "not-gc",
  )
  assert_eq(
    @gcprofile_legacy.admit_gc(function_module(b"\x00\xd0\x6f\x0b")).status,
    "not-gc",
  )
}

///|
test "GC heap types outside function bodies are rejected" {
  let global = @gcprofile_legacy.admit_gc(
    empty_module() + b"\x06\x06\x01\x70\x00\xd0\x6e\x0b",
  )
  assert_eq(global.status, "rejected")
  assert_eq(global.feature, Some("GC (any heap type)"))
  let table = @gcprofile_legacy.admit_gc(empty_module() + b"\x04\x04\x01\x6e\x00\x01")
  assert_eq(table.status, "rejected")
  assert_eq(table.feature, Some("GC (any heap type)"))
  let element = @gcprofile_legacy.admit_gc(
    empty_module() +
    b"\x04\x04\x01\x70\x00\x01" +
    b"\x09\x09\x01\x04\x41\x00\x0b\x01\xd0\x6e\x0b",
  )
  assert_eq(element.status, "rejected")
  assert_eq(element.feature, Some("GC (any heap type)"))
}

///|
test "Core table and element expressions stay not-GC" {
  let core = @gcprofile_legacy.admit_gc(
    empty_module() +
    b"\x04\x04\x01\x70\x00\x01" +
    b"\x09\x09\x01\x04\x41\x00\x0b\x01\xd0\x70\x0b",
  )
  assert_eq(core.status, "not-gc")
}

///|
test "the GC type graph reports Core-only and GC modules" {
  let core = @gcprofile_legacy.gc_type_graph_report(
    empty_module() + b"\x01\x04\x01\x60\x00\x00",
  )
  assert_eq(core.status, "no-gc-types")
  assert_eq(core.first_gc_offset, None)
  assert_eq(core.types.length(), 1)
  assert_eq(core.types[0].kind, "func")
  assert_eq(core.graph_sha256.length(), 64)
  let gc = @gcprofile_legacy.gc_type_graph_report(
    empty_module() +
    b"\x01\x0d\x01\x4e\x02\x5f\x01\x7f\x01\x50\x01\x00\x5e\x7f\x01",
  )
  assert_eq(gc.status, "parsed-unsupported")
  assert_eq(gc.first_gc_offset, Some(11))
  assert_eq(gc.types.length(), 2)
  assert_eq(gc.types[0].kind, "struct")
  assert_eq(gc.types[1].supertypes[0], 0)
  assert_eq(gc.graph_sha256, @gcprofile_legacy.gc_type_graph_report(
    empty_module() +
    b"\x01\x0d\x01\x4e\x02\x5f\x01\x7f\x01\x50\x01\x00\x5e\x7f\x01",
  ).graph_sha256)
  let text = gc.to_json()
  assert_true(text.contains("\"schema_version\": \"gc-type-graph-v1\""))
  assert_true(text.contains("\"status\": \"parsed-unsupported\""))
  assert_true(text.contains("\"first_gc_offset\": 11"))
}

///|
test "the GC instruction inventory records uses without admitting them" {
  let gc_module = empty_module() +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x14\x01\x12\x00" +
    b"\xfb\x00\x00" +
    b"\xfb\x08\x00\x02" +
    b"\xfb\x14\x6e" +
    b"\xfb\x18\x00\x00\x6e\x6b" +
    b"\x0b"
  let inventory = @gcprofile_legacy.gc_instruction_inventory_report(gc_module)
  assert_eq(inventory.status, "observed-unsupported")
  assert_eq(inventory.body_count, 1)
  assert_eq(inventory.instruction_count, 4)
  assert_eq(inventory.instructions[0].name, "struct.new")
  assert_eq(inventory.instructions[0].immediates[0].value, "0")
  assert_eq(inventory.inventory_sha256.length(), 64)
  assert_eq(
    inventory.inventory_sha256,
    @gcprofile_legacy.gc_instruction_inventory_report(gc_module).inventory_sha256,
  )
  let text = inventory.to_json()
  assert_true(
    text.contains("\"schema_version\": \"gc-instruction-inventory-v1\""),
  )
  assert_true(text.contains("\"status\": \"observed-unsupported\""))
  let core = @gcprofile_legacy.gc_instruction_inventory_report(
    empty_module() +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0a\x06\x01\x04\x00\x41\x00\x0b",
  )
  assert_eq(core.status, "no-gc-instructions")
  assert_eq(core.instruction_count, 0)
}

///|
test "a malformed module is reported as malformed" {
  let admission = @gcprofile_legacy.admit_gc(b"\x00\x61\x73\x6d\x01\x00\x00\x00\x01")
  assert_eq(admission.status, "malformed")
  assert_eq(admission.code, Some("LF-E001"))
  assert_true(admission.to_json().contains("\"status\": \"malformed\""))
}

///|
fn cast_module(body : Bytes) -> Bytes {
  if body.length() != 6 {
    abort("cast_module expects a 6-byte body")
  }
  empty_module() +
  b"\x01\x04\x01\x60\x00\x00" +
  b"\x03\x02\x01\x00" +
  b"\x0a\x08\x01\x06" +
  body
}

///|
test "gc-restricted-1 is an analysis-only profile with four instructions" {
  let profile = @gcprofile_legacy.gc_profile_v1()
  assert_eq(profile.profile_version, "gc-restricted-1")
  assert_eq(profile.status, "defined-analysis")
  assert_eq(profile.supported_instructions.length(), 4)
  assert_eq(profile.supported_instructions[0], "ref.test")
  assert_eq(profile.supported_instructions[3], "ref.cast null")
  assert_eq(profile.supported_types.length(), 2)
  assert_eq(profile.module_shape.length(), 6)
  assert_eq(profile.profile_sha256.length(), 64)
  assert_eq(profile.profile_sha256, @gcprofile_legacy.gc_profile_v1_sha256())
  assert_true(profile.profile_sha256 != @gcprofile_legacy.gc_profile_sha256())
}

///|
test "gc-restricted-1 inventory reports analysis uses" {
  let wasm_bytes = cast_module(b"\x00\xfb\x14\x70\x1a\x0b")
  let analysis = @gcprofile_legacy.gc_instruction_inventory_report_v1(wasm_bytes)
  assert_eq(analysis.profile_version, "gc-restricted-1")
  assert_eq(analysis.status, "observed-analysis")
  assert_eq(analysis.instruction_count, 1)
  assert_eq(analysis.instructions[0].name, "ref.test")
  assert_eq(analysis.instructions[0].immediates[0].value, "func")
  let closed = @gcprofile_legacy.gc_instruction_inventory_report(wasm_bytes)
  assert_eq(closed.profile_version, "gc-restricted-0")
  assert_eq(closed.status, "observed-unsupported")
  assert_true(closed.inventory_sha256 != analysis.inventory_sha256)
  let core = @gcprofile_legacy.gc_instruction_inventory_report_v1(empty_module())
  assert_eq(core.status, "no-gc-instructions")
}

///|
test "gc-restricted-1 inventory rejects out-of-profile uses" {
  let struct_err = try
    @gcprofile_legacy.gc_instruction_inventory_report_v1(
      cast_module(b"\x00\xfb\x00\x00\x1a\x0b"),
    )
  catch {
    e => e
  } noraise {
    _ => abort("expected the out-of-profile struct.new to be rejected")
  }
  match struct_err {
    @wasm.LfError::Unsupported(message, offset) => {
      assert_true(message.contains("struct.new"))
      assert_eq(offset, 23)
    }
    _ => abort("expected LfError::Unsupported")
  }
  let heap_err = try
    @gcprofile_legacy.gc_instruction_inventory_report_v1(
      cast_module(b"\x00\xfb\x14\x6e\x1a\x0b"),
    )
  catch {
    e => e
  } noraise {
    _ => abort("expected the any heap type to be rejected")
  }
  match heap_err {
    @wasm.LfError::Unsupported(message, offset) => {
      assert_true(message.contains("any"))
      assert_eq(offset, 25)
    }
    _ => abort("expected LfError::Unsupported")
  }
}

///|
test "gc-restricted-1 accepts ref.test with a func heap type" {
  let admission = @gcprofile_legacy.admit_gc_v1(
    cast_module(b"\x00\xfb\x14\x70\x1a\x0b"),
  )
  assert_eq(admission.status, "accepted-analysis")
  assert_eq(admission.profile_version, "gc-restricted-1")
  assert_eq(admission.code, None)
  assert_eq(admission.feature, None)
  assert_eq(admission.offset, None)
  assert_eq(@gcprofile_legacy.gc_admission_exit_code(admission.status), 0)
}

///|
test "gc-restricted-1 accepts ref.cast null with an extern heap type" {
  let admission = @gcprofile_legacy.admit_gc_v1(
    cast_module(b"\x00\xfb\x17\x6f\x1a\x0b"),
  )
  assert_eq(admission.status, "accepted-analysis")
  assert_eq(admission.code, None)
}

///|
test "gc-restricted-1 rejects non-Core heap type operands" {
  let admission = @gcprofile_legacy.admit_gc_v1(
    cast_module(b"\x00\xfb\x14\x6e\x1a\x0b"),
  )
  assert_eq(admission.status, "rejected")
  assert_eq(admission.code, Some("LF-E002"))
  assert_eq(admission.feature, Some("GC (any heap type)"))
}

///|
test "gc-restricted-1 rejects other GC instructions" {
  let admission = @gcprofile_legacy.admit_gc_v1(
    cast_module(b"\x00\xfb\x00\x00\x1a\x0b"),
  )
  assert_eq(admission.status, "rejected")
  assert_eq(admission.feature, Some("GC struct.new"))
}

///|
test "gc-restricted-1 rejects GC type forms" {
  let admission = @gcprofile_legacy.admit_gc_v1(
    empty_module() + b"\x01\x05\x01\x4e\x00\x00\x00\x00",
  )
  assert_eq(admission.status, "rejected")
  assert_eq(admission.code, Some("LF-E002"))
}

///|
test "default admission still rejects a Core-heap ref.test" {
  let admission = @gcprofile_legacy.admit_gc(
    cast_module(b"\x00\xfb\x14\x70\x1a\x0b"),
  )
  assert_eq(admission.status, "rejected")
  assert_eq(admission.feature, Some("GC ref.test"))
  assert_eq(admission.profile_version, "gc-restricted-0")
}
