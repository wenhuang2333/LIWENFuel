///|
/// 已发布 GC 类型检查报告的严格读取与绑定测试（远期规划 §3.2 / §4.2）。

///|
test "gc type check report: a generated report round-trips" {
  let bytes = tcc_module(b"\x02\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let parsed = @gcprofile_legacy.parse_gc_type_check_report(report.to_json())
  assert_eq(parsed.schema_version, report.schema_version)
  assert_eq(parsed.status, "invalid")
  assert_eq(parsed.module_sha256, report.module_sha256)
  assert_eq(parsed.type_count, 2)
  assert_eq(parsed.supertype_edges, 1)
  assert_eq(parsed.concrete_refs, 0)
  assert_eq(parsed.runtime_type_uses, report.runtime_type_uses)
  assert_eq(parsed.issues.length(), 1)
  assert_eq(parsed.issues[0].code, "final-supertype")
  assert_eq(parsed.issues[0].detail, report.issues[0].detail)
  assert_eq(parsed.check_sha256, report.check_sha256)
  assert_eq(parsed.canonical(), report.canonical())
}

///|
test "gc type check report: a limits issue round-trips" {
  let bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x04\x05\x01\x70\x01\x02\x01"
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "table-limit-min-greater-than-max")
  let parsed = @gcprofile_legacy.parse_gc_type_check_report(report.to_json())
  assert_eq(parsed.issues.length(), 1)
  assert_eq(parsed.issues[0].code, "table-limit-min-greater-than-max")
  assert_eq(parsed.canonical(), report.canonical())
  let check = @gcprofile_legacy.gc_type_report_check(bytes, report.to_json())
  assert_eq(check.status, "verified")
  assert_eq(check.actual_issues.length(), 1)
}

///|
test "gc type check report: a page ceiling issue round-trips" {
  let bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x05\x05\x01\x00\x81\x80\x04"
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  assert_eq(report.status, "invalid")
  assert_eq(report.issues.length(), 1)
  assert_eq(report.issues[0].code, "memory-limit-too-large")
  let parsed = @gcprofile_legacy.parse_gc_type_check_report(report.to_json())
  assert_eq(parsed.issues.length(), 1)
  assert_eq(parsed.issues[0].code, "memory-limit-too-large")
  assert_eq(parsed.canonical(), report.canonical())
  let check = @gcprofile_legacy.gc_type_report_check(bytes, report.to_json())
  assert_eq(check.status, "verified")
  assert_eq(check.actual_issues.length(), 1)
}

///|
test "gc type check report: a published report verifies" {
  let bytes = tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let check = @gcprofile_legacy.gc_type_report_check(bytes, report.to_json())
  assert_eq(check.status, "verified")
  assert_eq(check.expected_status, "valid")
  assert_eq(check.actual_status, "valid")
  assert_eq(
    check.check_sha256,
    @cert.sha256_hex(@utf8.encode(report.canonical())),
  )
  assert_eq(
    check.second_sha256,
    @cert.sha256_hex(@utf8.encode(check.second_canonical())),
  )
}

///|
test "gc type check report: a tampered digest is a mismatch" {
  let bytes = tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let zeros = "0000000000000000000000000000000000000000000000000000000000000000"
  let tampered : @gcprofile_legacy.GcTypeCheckReport = {
    ..report,
    check_sha256: zeros,
  }
  let check = @gcprofile_legacy.gc_type_report_check(bytes, tampered.to_json())
  assert_eq(check.status, "mismatch")
  assert_true(check.mismatches.any(item => item.field == "check_sha256"))
  assert_eq(
    check.check_sha256,
    @cert.sha256_hex(@utf8.encode(tampered.canonical())),
  )
}

///|
test "gc type check report: a tampered count with a recomputed digest is a mismatch" {
  let bytes = tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let changed : @gcprofile_legacy.GcTypeCheckReport = {
    ..report,
    type_count: report.type_count + 1,
  }
  let digest = @cert.sha256_hex(@utf8.encode(changed.canonical()))
  let signed : @gcprofile_legacy.GcTypeCheckReport = { ..changed, check_sha256: digest }
  let check = @gcprofile_legacy.gc_type_report_check(bytes, signed.to_json())
  assert_eq(check.status, "mismatch")
  assert_true(check.mismatches.any(item => item.field == "type_count"))
  assert_false(check.mismatches.any(item => item.field == "check_sha256"))
}

///|
test "gc type check report: reworded details still verify" {
  let bytes = tcc_module(b"\x02\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let changed : @gcprofile_legacy.GcTypeCheckReport = {
    ..report,
    issues: [{ ..report.issues[0], detail: "reworded" }],
  }
  let digest = @cert.sha256_hex(@utf8.encode(changed.canonical()))
  let signed : @gcprofile_legacy.GcTypeCheckReport = { ..changed, check_sha256: digest }
  let check = @gcprofile_legacy.gc_type_report_check(bytes, signed.to_json())
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc type check report: an unknown schema is rejected" {
  let bytes = tcc_module(b"\x02\x50\x00\x5f\x01\x7f\x00\x50\x01\x00\x5f\x01\x7f\x00")
  let report = @gcprofile_legacy.gc_type_check_report(bytes)
  let changed : @gcprofile_legacy.GcTypeCheckReport = {
    ..report,
    schema_version: "gc-type-check-v0",
  }
  let ok = try @gcprofile_legacy.parse_gc_type_check_report(changed.to_json()) catch {
    _ => false
  } noraise {
    _ => true
  }
  assert_false(ok)
}

///|
test "gc type check report: malformed JSON is rejected" {
  let ok = try @gcprofile_legacy.parse_gc_type_check_report("{\"schema_version\":") catch {
    _ => false
  } noraise {
    _ => true
  }
  assert_false(ok)
}
