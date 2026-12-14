///|
/// GC 类型完整性检查独立复查的单元测试（远期规划 §3.2）。

///|
test "gc type recheck: a valid subtype verifies" {
  let bytes = tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_status, "valid")
  assert_eq(check.expected_types, 2)
  assert_eq(check.actual_types, 2)
  assert_eq(check.expected_supertype_edges, 1)
  assert_eq(check.actual_supertype_edges, 1)
  assert_eq(check.expected_concrete_refs, 0)
  assert_eq(check.actual_concrete_refs, 0)
  assert_eq(check.expected_issues, 0)
  assert_eq(check.actual_issues.length(), 0)
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc type recheck: the second digest is reproducible" {
  let bytes = tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let first = @gcprofile_legacy.gc_type_recheck(bytes, report)
  let second = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(first.second_sha256, second.second_sha256)
  assert_eq(
    first.second_sha256,
    @cert.sha256_hex(@utf8.encode(first.second_canonical())),
  )
}

///|
test "gc type recheck: a final supertype verifies as invalid" {
  let bytes = tcc_module(b"\x02\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_status, "invalid")
  assert_eq(check.expected_issues, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "final-supertype")
  assert_eq(check.actual_issues[0].type_index, 1)
  assert_eq(check.actual_issues[0].offset, 15)
}

///|
test "gc type recheck: multiple supertypes verify" {
  let bytes = tcc_module(
    b"\x03\x50\x00\x5f\x01\x7f\x00\x50\x00\x5f\x01\x7f\x00\x50\x02\x00\x01\x5f\x01\x7f\x00",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "multiple-supertypes")
  assert_eq(check.actual_issues[0].type_index, 2)
}

///|
test "gc type recheck: a concrete reference outside the type table verifies" {
  let bytes = tcc_module(b"\x01\x5f\x01\x63\x05\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_concrete_refs, 1)
  assert_eq(check.actual_concrete_refs, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "type-index-out-of-bounds")
  assert_eq(check.actual_issues[0].offset, 11)
}

///|
test "gc type recheck: rec group issues verify" {
  // struct (final) followed by an array subtype: kind mismatch and final.
  let bytes = tcc_module(b"\x01\x4e\x02\x5f\x01\x7f\x01\x50\x01\x00\x5e\x7f\x01")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 2)
  assert_eq(check.actual_issues[0].code, "supertype-kind-mismatch")
  assert_eq(check.actual_issues[1].code, "final-supertype")
}

///|
test "gc type recheck: field and function mismatches verify" {
  let field_bytes = tcc_module(
    b"\x02\x50\x00\x5f\x01\x7f\x01\x50\x01\x00\x5f\x01\x7e\x01",
  )
  let field_report = @gcprofile_legacy.gc_type_check_report(field_bytes)
  let field_check = @gcprofile_legacy.gc_type_recheck(field_bytes, field_report)
  assert_eq(field_check.status, "verified")
  assert_eq(field_check.actual_issues.length(), 1)
  assert_eq(field_check.actual_issues[0].code, "field-subtyping-mismatch")
  let func_bytes = tcc_module(
    b"\x02\x50\x00\x60\x01\x7f\x00\x50\x01\x00\x60\x01\x7e\x00",
  )
  let func_report = @gcprofile_legacy.gc_type_check_report(func_bytes)
  let func_check = @gcprofile_legacy.gc_type_recheck(func_bytes, func_report)
  assert_eq(func_check.status, "verified")
  assert_eq(func_check.actual_issues.length(), 1)
  assert_eq(func_check.actual_issues[0].code, "function-signature-mismatch")
}

///|
test "gc type recheck: struct prefix extension verifies" {
  let valid_bytes = tcc_module(
    b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x02\x7f\x00\x7e\x00",
  )
  let valid_report = @gcprofile_legacy.gc_type_check_report(valid_bytes)
  let valid_check = @gcprofile_legacy.gc_type_recheck(valid_bytes, valid_report)
  assert_eq(valid_check.status, "verified")
  assert_eq(valid_check.expected_status, "valid")
  assert_eq(valid_check.actual_issues.length(), 0)
  let short_bytes = tcc_module(
    b"\x02\x50\x00\x5f\x02\x7f\x00\x7e\x00\x50\x01\x00\x5f\x01\x7f\x00",
  )
  let short_report = @gcprofile_legacy.gc_type_check_report(short_bytes)
  let short_check = @gcprofile_legacy.gc_type_recheck(short_bytes, short_report)
  assert_eq(short_check.status, "verified")
  assert_eq(short_check.actual_issues.length(), 1)
  assert_eq(short_check.actual_issues[0].code, "field-subtyping-mismatch")
}

///|
test "gc type recheck: a tampered count is reported as a mismatch" {
  let bytes = tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let tampered : @gcprofile_legacy.GcTypeCheckReport = {
    ..report,
    type_count: report.type_count + 1,
  }
  let check = @gcprofile_legacy.gc_type_recheck(bytes, tampered)
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches.length(), 1)
  assert_eq(check.mismatches[0].field, "type_count")
  assert_eq(check.mismatches[0].expected, "3")
  assert_eq(check.mismatches[0].actual, "2")
}

///|
test "gc type recheck: a tampered issue code is reported as a mismatch" {
  let bytes = tcc_module(b"\x02\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let tampered : @gcprofile_legacy.GcTypeCheckReport = {
    ..report,
    issues: [{ ..report.issues[0], code: "multiple-supertypes" }],
  }
  let check = @gcprofile_legacy.gc_type_recheck(bytes, tampered)
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches.length(), 1)
  assert_eq(check.mismatches[0].field, "issue")
  assert_eq(check.mismatches[0].expected, "multiple-supertypes:1:15")
  assert_eq(check.mismatches[0].actual, "final-supertype:1:15")
}

///|
test "gc type recheck: detail wording is not part of the comparison" {
  let bytes = tcc_module(b"\x02\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let reworded : @gcprofile_legacy.GcTypeCheckReport = {
    ..report,
    issues: [{ ..report.issues[0], detail: "reworded" }],
  }
  let check = @gcprofile_legacy.gc_type_recheck(bytes, reworded)
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc type recheck: a report from another module is rejected" {
  let report = @gcprofile_legacy.gc_type_check_report(
    tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00"),
  )
  let other = tcc_module(b"\x01\x4e\x02\x5f\x01\x63\x01\x00\x5f\x01\x63\x00\x00")
  let check = @gcprofile_legacy.gc_type_recheck(other, report)
  assert_eq(check.status, "mismatch")
  assert_true(check.mismatches.any(item => item.field == "module_sha256"))
  assert_true(check.mismatches.any(item => item.field == "concrete_refs"))
}

///|
test "gc type recheck: instruction type-use issues verify" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x01\x01\xFB\x02\x01\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 2)
  assert_eq(check.actual_runtime_type_uses, 2)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "field-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: a valid instruction type use verifies" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x7F\x00",
    b"\x00\x41\x07\x41\x00\xFB\x06\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 1)
  assert_eq(check.actual_runtime_type_uses, 1)
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc type recheck: a tampered runtime use count is a mismatch" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x7F\x00",
    b"\x00\x41\x07\x41\x00\xFB\x06\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let tampered : @gcprofile_legacy.GcTypeCheckReport = {
    ..report,
    runtime_type_uses: report.runtime_type_uses + 1,
  }
  let check = @gcprofile_legacy.gc_type_recheck(bytes, tampered)
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches.length(), 1)
  assert_eq(check.mismatches[0].field, "runtime_type_uses")
}

///|
test "gc type recheck: a core block type issue verifies" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x5F\x01\x7F\x00\x5E\x7F\x00",
    b"\x00\x02\x01\x0B\x41\x07\x41\x00\xFB\x06\x02\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 2)
  assert_eq(check.actual_runtime_type_uses, 2)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "runtime-type-kind-mismatch")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: a valid call_indirect type use verifies" {
  let bytes = tcc_code_table_module(
    b"\x01\x60\x00\x00",
    b"\x01\x70\x00\x00",
    b"\x00\x41\x00\x11\x00\x00\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 1)
  assert_eq(check.actual_runtime_type_uses, 1)
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc type recheck: a module-shape type issue verifies" {
  let bytes = tcc_code_table_module(
    b"\x01\x60\x00\x00",
    b"\x01\x63\x05\x00\x00",
    b"\x00\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_module_type_uses, 2)
  assert_eq(check.actual_module_type_uses, 2)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "runtime-type-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 5)
}

///|
test "gc type recheck: a valid call_ref type use verifies" {
  let bytes = tcc_code_export_module(
    b"\x01\x60\x00\x00",
    b"\x00\xD2\x00\x14\x00\x0B",
    b"\x01\x01f\x00\x00",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 1)
  assert_eq(check.actual_runtime_type_uses, 1)
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc type recheck: a call_ref kind mismatch verifies" {
  let bytes = tcc_code_export_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x00\xD2\x00\x14\x01\x0B",
    b"\x01\x01f\x00\x00",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 1)
  assert_eq(check.actual_runtime_type_uses, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "runtime-type-kind-mismatch")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: a non-defaultable struct field verifies" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x64\x70\x00",
    b"\x00\xFB\x01\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 1)
  assert_eq(check.actual_runtime_type_uses, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "non-defaultable-field")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: a non-defaultable array element verifies" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x64\x70\x00",
    b"\x00\x41\x00\xFB\x07\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 1)
  assert_eq(check.actual_runtime_type_uses, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "non-defaultable-field")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: a packed struct read verifies" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x78\x00",
    b"\x00\xFB\x02\x01\x00\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 1)
  assert_eq(check.actual_runtime_type_uses, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "field-kind-mismatch")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: an immutable struct write verifies" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x05\x01\x00\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 1)
  assert_eq(check.actual_runtime_type_uses, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "immutable-field")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: an immutable array fill verifies" {
  let bytes = tcc_code_module(
    b"\x02\x60\x00\x00\x5E\x7F\x00",
    b"\x00\xFB\x10\x01\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 1)
  assert_eq(check.actual_runtime_type_uses, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "immutable-field")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: an immutable array.copy destination verifies" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x5E\x7F\x00\x5E\x7F\x01",
    b"\x00\x00\xFB\x11\x01\x02\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_runtime_type_uses, 2)
  assert_eq(check.actual_runtime_type_uses, 2)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "immutable-field")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: segment index issues verify" {
  let bytes = tcc_code_segments_module(
    b"\x02\x60\x00\x00\x5E\x7F\x01",
    b"\x00\x41\x00\x41\x00\xFB\x09\x01\x00\x1A\x0B",
    None,
    Some(b"\x00"),
    None,
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_issues, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "data-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: array.copy element compatibility verifies" {
  let bytes = tcc_code_module(
    b"\x05\x60\x00\x00\x5F\x01\x7F\x00\x5F\x01\x7E\x00\x5E\x63\x01\x01\x5E\x63\x02\x01",
    b"\x00\x00\xFB\x11\x03\x04\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_issues, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "element-type-mismatch")
}

///|
test "gc type recheck: element segment type compatibility verifies" {
  let bytes = tcc_code_segments_module(
    b"\x02\x60\x00\x00\x5E\x63\x6E\x01",
    b"\x00\x41\x00\x41\x00\xFB\x0A\x01\x00\x1A\x0B",
    Some(b"\x01\x01\x00\x00"),
    None,
    None,
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_issues, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "element-type-mismatch")
}

///|
test "gc type recheck: cast type compatibility verifies" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x50\x00\x5F\x01\x7F\x00\x50\x01\x01\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x02\x01\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_issues, 1)
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "cast-type-mismatch")
}

///|
test "gc type recheck: rec-group cast mismatch verifies" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x00\x5F\x01\x7F\x00",
    b"\x00\xFB\x18\x03\x00\x01\x03\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "cast-type-mismatch")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: aligned rec-group cast accepts" {
  let bytes = tcc_code_module(
    b"\x03\x60\x00\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x00\x4E\x02\x5F\x01\x7F\x00\x5F\x00",
    b"\x00\xFB\x18\x03\x00\x01\x03\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc type recheck: forward type references verify" {
  let bytes = tcc_module(b"\x02\x5F\x01\x63\x01\x00\x5F\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "forward-type-reference")
  assert_eq(check.actual_issues[0].type_index, 0)
}

///|
test "gc type recheck: rec-group-scoped references verify" {
  let bytes = tcc_module(b"\x01\x4E\x02\x5F\x01\x63\x01\x00\x5F\x01\x63\x00\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_concrete_refs, 2)
  assert_eq(check.actual_issues.length(), 0)
}

///|
test "gc type recheck: indirect call table operands verify" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x41\x00\x11\x00\x00\x0B"
  let valid = tcc_code_table_module(
    type_payload, b"\x01\x70\x00\x00", body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(valid)
  let check = @gcprofile_legacy.gc_type_recheck(valid, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
  assert_eq(check.mismatches.length(), 0)
  let externref = tcc_code_table_module(
    type_payload, b"\x01\x6F\x00\x00", body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(externref)
  let check = @gcprofile_legacy.gc_type_recheck(externref, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "table-type-mismatch")
  assert_eq(check.actual_issues[0].type_index, 0)
  let missing = tcc_code_module(type_payload, body)
  let report = @gcprofile_legacy.gc_type_check_report(missing)
  let check = @gcprofile_legacy.gc_type_recheck(missing, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "table-index-out-of-bounds")
}

///|
test "gc type recheck: non-defaultable table declarations verify" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x0B"
  let nondefault = tcc_code_table_module(
    type_payload, b"\x01\x64\x70\x00\x00", body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(nondefault)
  let check = @gcprofile_legacy.gc_type_recheck(nondefault, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "non-defaultable-table")
  assert_eq(check.actual_issues[0].type_index, 0)
  let initialized = tcc_code_table_module(
    type_payload,
    b"\x01\x40\x00\x64\x70\x00\x00\xD2\x00\x0B",
    body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(initialized)
  let check = @gcprofile_legacy.gc_type_recheck(initialized, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
}

///|
test "gc type recheck: element segment table targets verify" {
  let type_payload = b"\x02\x60\x00\x00\x60\x00\x00"
  let body = b"\x00\x0B"
  let valid = tcc_code_table_elem_module(
    type_payload, b"\x01\x70\x00\x01", b"\x01\x00\x41\x00\x0B\x01\x00", body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(valid)
  let check = @gcprofile_legacy.gc_type_recheck(valid, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
  let mismatch = tcc_code_table_elem_module(
    type_payload, b"\x01\x6F\x00\x01", b"\x01\x00\x41\x00\x0B\x01\x00", body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(mismatch)
  let check = @gcprofile_legacy.gc_type_recheck(mismatch, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "table-type-mismatch")
  assert_eq(check.actual_issues[0].type_index, 0)
  let out_of_range = tcc_code_table_elem_module(
    type_payload,
    b"\x01\x70\x00\x01",
    b"\x01\x02\x05\x41\x00\x0B\x00\x01\x00",
    body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(out_of_range)
  let check = @gcprofile_legacy.gc_type_recheck(out_of_range, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "table-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 5)
}

///|
test "gc type recheck: ref.func bounds and declarations verify" {
  let type_payload = b"\x01\x60\x00\x00"
  let ref_body = b"\x00\xD2\x00\x1A\x0B"
  let undeclared = tcc_code_module(type_payload, ref_body)
  let report = @gcprofile_legacy.gc_type_check_report(undeclared)
  let check = @gcprofile_legacy.gc_type_recheck(undeclared, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "function-reference-undeclared")
  let exported = tcc_code_export_module(
    type_payload, ref_body, b"\x01\x01f\x00\x00",
  )
  let report = @gcprofile_legacy.gc_type_check_report(exported)
  let check = @gcprofile_legacy.gc_type_recheck(exported, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
  let global_declared = tcc_code_global_module(
    type_payload, b"\x01\x70\x00\xD2\x00\x0B", ref_body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(global_declared)
  let check = @gcprofile_legacy.gc_type_recheck(global_declared, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
  let table_declared = tcc_code_table_module(
    type_payload, b"\x01\x40\x00\x64\x70\x00\x01\xD2\x00\x0B", ref_body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(table_declared)
  let check = @gcprofile_legacy.gc_type_recheck(table_declared, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
  let out_of_range = tcc_code_global_module(
    type_payload, b"\x01\x70\x00\xD2\x05\x0B", b"\x00\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(out_of_range)
  let check = @gcprofile_legacy.gc_type_recheck(out_of_range, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "function-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 5)
}

///|
test "gc type recheck: table instruction checks verify" {
  let type_payload = b"\x01\x60\x00\x00"
  let one_funcref = b"\x01\x70\x00\x01"
  let mismatch = tcc_code_table_elem_module(
    type_payload,
    one_funcref,
    b"\x01\x05\x6F\x01\xD0\x6F\x0B",
    b"\x00\x41\x00\x41\x00\x41\x00\xFC\x0C\x00\x00\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(mismatch)
  let check = @gcprofile_legacy.gc_type_recheck(mismatch, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "table-type-mismatch")
  let valid = tcc_code_table_elem_module(
    type_payload,
    one_funcref,
    b"\x01\x04\x41\x00\x0B\x01\xD0\x70\x0B",
    b"\x00\x41\x00\x41\x00\x41\x00\xFC\x0C\x00\x00\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(valid)
  let check = @gcprofile_legacy.gc_type_recheck(valid, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
}

///|
test "gc type recheck: limits order checks verify" {
  for bytes in [
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x04\x05\x01\x70\x01\x02\x01",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x04\x01\x01\x02\x01",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x02\x08\x01\x00\x00\x01\x70\x01\x02\x01",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x02\x07\x01\x00\x00\x02\x01\x02\x01",
  ] {
    let report = @gcprofile_legacy.gc_type_check_report(bytes)
    let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
    assert_eq(check.status, "verified")
    assert_eq(check.expected_status, "invalid")
    assert_eq(check.actual_issues.length(), 1)
  }
  let valid = b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x04\x05\x01\x70\x01\x01\x01"
  let report = @gcprofile_legacy.gc_type_check_report(valid)
  let check = @gcprofile_legacy.gc_type_recheck(valid, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
}

///|
test "gc type recheck: memory page ceiling checks verify" {
  for bytes in [
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x05\x01\x00\x81\x80\x04",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x06\x01\x01\x01\x81\x80\x04",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x08\x01\x01\x81\x80\x04\x81\x80\x04",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x02\x08\x01\x00\x00\x02\x00\x81\x80\x04",
  ] {
    let report = @gcprofile_legacy.gc_type_check_report(bytes)
    let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
    assert_eq(check.status, "verified")
    assert_eq(check.expected_status, "invalid")
    assert_eq(check.actual_issues.length(), 1)
    assert_eq(check.actual_issues[0].code, "memory-limit-too-large")
  }
  let valid = b"\x00\x61\x73\x6d\x01\x00\x00\x00" + b"\x05\x05\x01\x00\x80\x80\x04"
  let report = @gcprofile_legacy.gc_type_check_report(valid)
  let check = @gcprofile_legacy.gc_type_recheck(valid, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
}

///|
test "gc type recheck: full-range limits compare as unsigned" {
  for bytes in [
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x08\x01\x70\x00\xFF\xFF\xFF\xFF\x0F",
    b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x09\x01\x70\x01\x01\xFF\xFF\xFF\xFF\x0F",
  ] {
    let report = @gcprofile_legacy.gc_type_check_report(bytes)
    let check = @gcprofile_legacy.gc_type_recheck(bytes, report)
    assert_eq(check.status, "verified")
    assert_eq(check.expected_status, "valid")
    assert_eq(check.actual_issues.length(), 0)
  }
  let bad = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x09\x01\x70\x01\xFF\xFF\xFF\xFF\x0F\x01"
  let report = @gcprofile_legacy.gc_type_check_report(bad)
  let check = @gcprofile_legacy.gc_type_recheck(bad, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "table-limit-min-greater-than-max")
}

///|
test "gc type recheck: function, global and start index checks verify" {
  let type_payload = b"\x01\x60\x00\x00"
  for body in [b"\x00\x10\x05\x0B", b"\x00\x12\x05\x0B"] {
    let module_bytes = tcc_code_module(type_payload, body)
    let report = @gcprofile_legacy.gc_type_check_report(module_bytes)
    let check = @gcprofile_legacy.gc_type_recheck(module_bytes, report)
    assert_eq(check.status, "verified")
    assert_eq(check.expected_status, "invalid")
    assert_eq(check.actual_issues.length(), 1)
    assert_eq(check.actual_issues[0].code, "function-index-out-of-bounds")
    assert_eq(check.actual_issues[0].type_index, 5)
  }
  let mutable_i32 = b"\x01\x7F\x01\x41\x00\x0B"
  for body in [b"\x00\x23\x01\x1A\x0B", b"\x00\x41\x00\x24\x01\x0B"] {
    let module_bytes = tcc_code_global_module(
      type_payload, mutable_i32, body,
    )
    let report = @gcprofile_legacy.gc_type_check_report(module_bytes)
    let check = @gcprofile_legacy.gc_type_recheck(module_bytes, report)
    assert_eq(check.status, "verified")
    assert_eq(check.expected_status, "invalid")
    assert_eq(check.actual_issues.length(), 1)
    assert_eq(check.actual_issues[0].code, "global-index-out-of-bounds")
    assert_eq(check.actual_issues[0].type_index, 1)
  }
  let start_oob = tcc_code_start_module(type_payload, b"\x00\x0B", b"\x05")
  let report = @gcprofile_legacy.gc_type_check_report(start_oob)
  let check = @gcprofile_legacy.gc_type_recheck(start_oob, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "function-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 5)
  let one_param = b"\x01\x60\x01\x7F\x00"
  let signature = tcc_code_start_module(one_param, b"\x00\x0B", b"\x00")
  let report = @gcprofile_legacy.gc_type_check_report(signature)
  let check = @gcprofile_legacy.gc_type_recheck(signature, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "function-signature-mismatch")
}

///|
test "gc type recheck: data segment operand checks verify" {
  let type_payload = b"\x01\x60\x00\x00"
  let datacount = b"\x01"
  let one_data = b"\x01\x00\x41\x00\x0B\x00"
  let init_oob = tcc_code_bulk_module(
    type_payload,
    b"\x00\x41\x00\x41\x00\x41\x00\xFC\x08\x01\x00\x0B",
    datacount,
    one_data,
  )
  let report = @gcprofile_legacy.gc_type_check_report(init_oob)
  let check = @gcprofile_legacy.gc_type_recheck(init_oob, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "data-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 1)
  let drop_oob = tcc_code_bulk_module(
    type_payload, b"\x00\xFC\x09\x01\x0B", datacount, one_data,
  )
  let report = @gcprofile_legacy.gc_type_check_report(drop_oob)
  let check = @gcprofile_legacy.gc_type_recheck(drop_oob, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "data-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 1)
}

///|
test "gc type recheck: indexed element segment function bounds verify" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x0B"
  let passive_oob = tcc_code_segments_module(
    type_payload, body, Some(b"\x01\x01\x00\x01\x05"), None, None,
  )
  let report = @gcprofile_legacy.gc_type_check_report(passive_oob)
  let check = @gcprofile_legacy.gc_type_recheck(passive_oob, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "function-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 5)
  let one_funcref = b"\x01\x70\x00\x01"
  let active_oob = tcc_code_table_elem_module(
    type_payload, one_funcref, b"\x01\x00\x41\x00\x0B\x01\x05", body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(active_oob)
  let check = @gcprofile_legacy.gc_type_recheck(active_oob, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "function-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 5)
}

///|
test "gc type recheck: constant global.get checks verify" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x0B"
  let self_reference = tcc_code_global_module(
    type_payload, b"\x01\x7F\x00\x23\x00\x0B", body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(self_reference)
  let check = @gcprofile_legacy.gc_type_recheck(self_reference, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "global-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 0)
  let mutable = tcc_code_global_module(
    type_payload,
    b"\x02\x7F\x01\x41\x00\x0B\x7F\x00\x23\x00\x0B",
    body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(mutable)
  let check = @gcprofile_legacy.gc_type_recheck(mutable, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "mutable-global-reference")
  assert_eq(check.actual_issues[0].type_index, 0)
}

///|
test "gc type recheck: constant expression result types verify" {
  let type_payload = b"\x01\x60\x00\x00"
  let body = b"\x00\x0B"
  let mismatch = tcc_code_global_module(
    type_payload, b"\x01\x70\x00\x41\x00\x0B", body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(mismatch)
  let check = @gcprofile_legacy.gc_type_recheck(mismatch, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "constant-expression-type-mismatch")
  let valid = tcc_code_global_module(
    type_payload, b"\x01\x70\x00\xD0\x70\x0B", body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(valid)
  let check = @gcprofile_legacy.gc_type_recheck(valid, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
}

///|
test "gc type recheck: global.set mutability and memory checks verify" {
  let type_payload = b"\x01\x60\x00\x00"
  let set_body = b"\x00\x41\x00\x24\x00\x0B"
  let immutable = tcc_code_global_module(
    type_payload, b"\x01\x7F\x00\x41\x00\x0B", set_body,
  )
  let report = @gcprofile_legacy.gc_type_check_report(immutable)
  let check = @gcprofile_legacy.gc_type_recheck(immutable, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "immutable-global")
  let no_memory = tcc_code_module(
    type_payload, b"\x00\x41\x00\x28\x02\x00\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(no_memory)
  let check = @gcprofile_legacy.gc_type_recheck(no_memory, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "memory-index-out-of-bounds")
  let active_no_memory = tcc_code_segments_module(
    type_payload, b"\x00\x0B", None, Some(b"\x01"),
    Some(b"\x01\x00\x41\x00\x0B\x00"),
  )
  let report = @gcprofile_legacy.gc_type_check_report(active_no_memory)
  let check = @gcprofile_legacy.gc_type_recheck(active_no_memory, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "memory-index-out-of-bounds")
}

///|
test "gc type recheck: local index bounds verify" {
  let type_payload = b"\x01\x60\x00\x00"
  let oob = tcc_code_module(type_payload, b"\x00\x20\x00\x1A\x0B")
  let report = @gcprofile_legacy.gc_type_check_report(oob)
  let check = @gcprofile_legacy.gc_type_recheck(oob, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "invalid")
  assert_eq(check.actual_issues.length(), 1)
  assert_eq(check.actual_issues[0].code, "local-index-out-of-bounds")
  assert_eq(check.actual_issues[0].type_index, 0)
  let valid = tcc_code_module(
    type_payload, b"\x02\x02\x7F\x01\x7E\x20\x02\x1A\x0B",
  )
  let report = @gcprofile_legacy.gc_type_check_report(valid)
  let check = @gcprofile_legacy.gc_type_recheck(valid, report)
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_issues.length(), 0)
}

///|
test "gc type recheck: export index spaces verify" {
  let type_payload = b"\x01\x60\x00\x00"
  let table_section = b"\x04\x04\x01\x70\x00\x01"
  let memory_section = b"\x05\x03\x01\x00\x01"
  let global_section = b"\x06\x06\x01\x7F\x00\x41\x00\x0B"
  let spaces = table_section + memory_section + global_section
  let oob = tcc_code_export_sections_module(
    type_payload,
    b"",
    spaces,
    b"\x04\x01f\x00\x01\x01t\x01\x01\x01m\x02\x01\x01g\x03\x01",
  )
  let oob_report = @gcprofile_legacy.gc_type_check_report(oob)
  let oob_check = @gcprofile_legacy.gc_type_recheck(oob, oob_report)
  assert_eq(oob_check.status, "verified")
  assert_eq(oob_check.expected_status, "invalid")
  assert_eq(oob_check.actual_issues.length(), 4)
  assert_eq(oob_check.actual_issues[0].code, "function-index-out-of-bounds")
  assert_eq(oob_check.actual_issues[1].code, "table-index-out-of-bounds")
  assert_eq(oob_check.actual_issues[2].code, "memory-index-out-of-bounds")
  assert_eq(oob_check.actual_issues[3].code, "global-index-out-of-bounds")
  let valid = tcc_code_export_sections_module(
    type_payload,
    b"",
    spaces,
    b"\x04\x01f\x00\x00\x01t\x01\x00\x01m\x02\x00\x01g\x03\x00",
  )
  let valid_report = @gcprofile_legacy.gc_type_check_report(valid)
  let valid_check = @gcprofile_legacy.gc_type_recheck(valid, valid_report)
  assert_eq(valid_check.status, "verified")
  assert_eq(valid_check.expected_status, "valid")
  assert_eq(valid_check.actual_issues.length(), 0)
  let duplicate = tcc_code_export_sections_module(
    type_payload, b"", b"", b"\x02\x01f\x00\x00\x01f\x00\x00",
  )
  let duplicate_report = @gcprofile_legacy.gc_type_check_report(duplicate)
  let duplicate_check = @gcprofile_legacy.gc_type_recheck(duplicate, duplicate_report)
  assert_eq(duplicate_check.status, "verified")
  assert_eq(duplicate_check.expected_status, "invalid")
  assert_eq(duplicate_check.actual_issues.length(), 1)
  assert_eq(duplicate_check.actual_issues[0].code, "duplicate-export-name")
  assert_eq(duplicate_check.actual_issues[0].type_index, 1)
  assert_eq(duplicate_check.actual_issues[0].offset, 25)
  let bad_utf8 = try @gcprofile_legacy.gc_type_check_report(
    tcc_code_export_sections_module(
      type_payload, b"", b"", b"\x01\x01\xFF\x00\x00",
    ),
  ) catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(bad_utf8)
}

///|
test "gc type recheck: section order rejection is fail-closed" {
  let valid = tcc_module(b"\x01\x60\x00\x00")
  let report = @gcprofile_legacy.gc_type_check_report(valid)
  let late_func = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x0A\x04\x01\x02\x00\x0B" +
    b"\x03\x02\x01\x00"
  let raised = try @gcprofile_legacy.gc_type_recheck(late_func, report) catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(raised)
}

///|
test "gc type recheck: data count mismatch is fail-closed" {
  let valid = tcc_module(b"\x01\x60\x00\x00")
  let report = @gcprofile_legacy.gc_type_check_report(valid)
  let mismatch = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x03\x02\x01\x00" +
    b"\x0C\x01\x02" +
    b"\x0A\x04\x01\x02\x00\x0B" +
    b"\x0B\x03\x01\x01\x00"
  let raised = try @gcprofile_legacy.gc_type_recheck(mismatch, report) catch {
    _ => true
  } noraise {
    _ => false
  }
  assert_true(raised)
}

