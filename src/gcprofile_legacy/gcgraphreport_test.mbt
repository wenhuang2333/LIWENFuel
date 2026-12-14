///|
/// 已发布 GC 类型图的读取与制品绑定测试（远期规划 §3.2 / §4.2）。

///|
fn graphr_module() -> Bytes {
  empty_module() + b"\x01\x0d\x01\x4e\x02\x5f\x01\x7f\x01\x50\x01\x00\x5e\x7f\x01"
}

///|
fn graphr_reseal(
  graph : @gcprofile_legacy.GcTypeGraphReport,
) -> @gcprofile_legacy.GcTypeGraphReport {
  {
    ..graph,
    graph_sha256: @cert.sha256_hex(@utf8.encode(graph.canonical())),
  }
}

///|
test "gc graph report: a published graph round-trips and verifies" {
  let bytes = graphr_module()
  let graph = @gcprofile_legacy.gc_type_graph_report(bytes)
  let text = graph.to_json()
  let parsed = @gcprofile_legacy.parse_gc_type_graph_report(text)
  assert_eq(parsed.graph_sha256, graph.graph_sha256)
  assert_eq(parsed.types.length(), 2)
  assert_eq(parsed.first_gc_offset, Some(11))
  assert_eq(parsed.types[0].rec_group, Some(0))
  assert_eq(parsed.types[0].fields[0].storage, "i32")
  let check = @gcprofile_legacy.gc_graph_report_check(bytes, text)
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
  assert_eq(check.graph_sha256, graph.graph_sha256)
  assert_eq(check.actual_types, 2)
  assert_eq(check.actual_fields, 2)
}

///|
test "gc graph report: a stale digest is reported" {
  let bytes = graphr_module()
  let graph = @gcprofile_legacy.gc_type_graph_report(bytes)
  let stale = { ..graph, graph_sha256: planr_zero() }
  let check = @gcprofile_legacy.gc_graph_report_check(bytes, stale.to_json())
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches[0].field, "graph_sha256")
  assert_eq(check.graph_sha256, graph.graph_sha256)
}

///|
test "gc graph report: module and profile drift are reported" {
  let bytes = graphr_module()
  let graph = @gcprofile_legacy.gc_type_graph_report(bytes)
  let moved = graphr_reseal({ ..graph, module_sha256: planr_zero() })
  let moved_check = @gcprofile_legacy.gc_graph_report_check(bytes, moved.to_json())
  assert_eq(moved_check.status, "mismatch")
  let mut saw_module = false
  for item in moved_check.mismatches {
    if item.field == "module_sha256" {
      saw_module = true
    }
  }
  assert_true(saw_module)
  let profile = { ..graph, profile_version: "gc-restricted-1" }
  let profile_check = @gcprofile_legacy.gc_graph_report_check(bytes, profile.to_json())
  assert_eq(profile_check.status, "mismatch")
  let mut saw_profile = false
  for item in profile_check.mismatches {
    if item.field == "profile_version" {
      saw_profile = true
    }
  }
  assert_true(saw_profile)
}

///|
test "gc graph report: a resealed offset drift is reported" {
  let bytes = graphr_module()
  let graph = @gcprofile_legacy.gc_type_graph_report(bytes)
  let moved = graphr_reseal({ ..graph, first_gc_offset: Some(12) })
  let check = @gcprofile_legacy.gc_graph_report_check(bytes, moved.to_json())
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches[0].field, "first_gc_offset")
  assert_eq(check.mismatches[0].expected, "12")
  assert_eq(check.mismatches[0].actual, "11")
}

///|
test "gc graph report: malformed input is refused" {
  let err = try @gcprofile_legacy.parse_gc_type_graph_report("{}") catch {
    e => e
  } noraise {
    _ => abort("expected a malformed-graph error")
  }
  match err {
    @wasm.LfError::Malformed(_, _) => ()
    _ => abort("expected LfError::Malformed")
  }
  let bytes = graphr_module()
  let graph = @gcprofile_legacy.gc_type_graph_report(bytes)
  let unsupported = graph.to_json().replace(
    old="gc-type-graph-v1",
    new="gc-type-graph-v2",
  )
  let err2 = try @gcprofile_legacy.parse_gc_type_graph_report(unsupported) catch {
    e => e
  } noraise {
    _ => abort("expected an unsupported-schema error")
  }
  match err2 {
    @wasm.LfError::Unsupported(_, _) => ()
    _ => abort("expected LfError::Unsupported")
  }
}
