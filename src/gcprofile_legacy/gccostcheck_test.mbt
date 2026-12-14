///|
/// GC 成本规则独立复查测试（远期规划 §3.2 第二、三条）。

///|
test "gc cost check: the second table verifies the first model" {
  let model = @gcprofile_legacy.gc_cost_model_report()
  let check = @gcprofile_legacy.gc_cost_check(model)
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
  assert_eq(check.expected_rules, 31)
  assert_eq(check.actual_rules, 31)
  assert_eq(check.expected_receipt_ready_rules, 0)
  assert_eq(check.actual_receipt_ready_rules, 0)
  assert_eq(check.expected_model_sha256, model.model_sha256)
  assert_eq(check.actual_model_sha256, model.model_sha256)
  assert_eq(
    check.recheck_sha256,
    @cert.sha256_hex(@utf8.encode(check.canonical())),
  )
}

///|
test "gc cost check: the second digest matches the published model" {
  let model = @gcprofile_legacy.gc_cost_model_report()
  assert_eq(@gcprofile_legacy.gc2_cost_model_sha256(), model.model_sha256)
  assert_eq(model.model_sha256, @gcprofile_legacy.gc2_cost_model_sha256())
}

///|
test "gc cost check: the second table verifies the analysis model" {
  let model = @gcprofile_legacy.gc_cost_model_report_v1()
  let check = @gcprofile_legacy.gc_cost_check_for(model, "gc-restricted-1")
  assert_eq(check.status, "verified")
  assert_eq(check.profile_version, "gc-restricted-1")
  assert_eq(check.cost_model, "gc-cost-v1")
  assert_eq(check.mismatches.length(), 0)
  assert_eq(check.expected_rules, 4)
  assert_eq(check.actual_rules, 4)
  assert_eq(
    @gcprofile_legacy.gc2_cost_model_sha256_for("gc-restricted-1").unwrap(),
    model.model_sha256,
  )
  let parsed = @gcprofile_legacy.parse_gc_cost_model(model.to_json())
  assert_eq(parsed.profile_version, "gc-restricted-1")
  assert_eq(parsed.rules.length(), 4)
  let published = @gcprofile_legacy.gc_cost_report_check_for(
    model.to_json(), "gc-restricted-1",
  )
  assert_eq(published.status, "verified")
}

///|
test "gc cost check: a published model round-trips" {
  let model = @gcprofile_legacy.gc_cost_model_report()
  let parsed = @gcprofile_legacy.parse_gc_cost_model(model.to_json())
  assert_eq(parsed.model_sha256, model.model_sha256)
  assert_eq(parsed.rules.length(), 31)
  assert_eq(parsed.rules[8].source.kind(), "immediate-count")
  assert_eq(parsed.rules[8].source.operand(), "-")
  let check = @gcprofile_legacy.gc_cost_report_check(model.to_json())
  assert_eq(check.status, "verified")
  assert_eq(check.mismatches.length(), 0)
}

///|
test "gc cost check: a tampered rule is reported" {
  let model = @gcprofile_legacy.gc_cost_model_report()
  let rules = model.rules.copy()
  rules[0] = { ..rules[0], base: rules[0].base + 1 }
  let tampered = { ..model, rules: rules }
  let check = @gcprofile_legacy.gc_cost_check(tampered)
  assert_eq(check.status, "mismatch")
  let mut seen = false
  for item in check.mismatches {
    if item.field == "rules[0].base" {
      seen = true
    }
  }
  assert_true(seen)
}

///|
test "gc cost check: a tampered model digest is reported" {
  let model = @gcprofile_legacy.gc_cost_model_report()
  let zero = "0000000000000000000000000000000000000000000000000000000000000000"
  let tampered = { ..model, model_sha256: zero }
  let check = @gcprofile_legacy.gc_cost_check(tampered)
  assert_eq(check.status, "mismatch")
  assert_eq(check.mismatches[0].field, "model_sha256")
  assert_eq(check.mismatches[0].expected, zero)
  assert_eq(check.mismatches[0].actual, model.model_sha256)
}

///|
test "gc cost check: an unknown schema is rejected" {
  let text = @gcprofile_legacy.gc_cost_model_report().to_json().replace(
    old="gc-cost-model-v1",
    new="gc-cost-model-v2",
  )
  let _ = try @gcprofile_legacy.parse_gc_cost_model(text) catch {
    @wasm.LfError::Unsupported(_, _) => ()
    _ => abort("expected LfError::Unsupported")
  } noraise {
    _ => abort("expected the parse to fail")
  }
}

///|
test "gc cost check: a malformed model is rejected" {
  let _ = try @gcprofile_legacy.parse_gc_cost_model("{}") catch {
    @wasm.LfError::Malformed(_, _) => ()
    _ => abort("expected LfError::Malformed")
  } noraise {
    _ => abort("expected the parse to fail")
  }
}
