///|
test "manifest identities are distinct by kind and id, bound to authoritative digests" {
  let m = @identity.identity_manifest()
  assert_eq(m.schema_version, "identity-manifest-v1")
  assert_eq(m.identities.length(), 15)
  let rs = @cost.ruleset(@cost.default_cost_model())
  let gc_cost = @gcprofile.gc_cost_model_report()
  let gc_cost_v2 = @gcprofile.gc_cost_model_report_v2()
  let seen = []
  for item in m.identities {
    assert_eq(item.sha256.length(), 64)
    let key = item.kind + ":" + item.id
    assert_false(seen.contains(key))
    seen.push(key)
  }
  assert_eq(seen.length(), 15)
  let by_id = fn(kind : String, id : String) -> String {
    let mut out = ""
    for item in m.identities {
      if item.kind == kind && item.id == id {
        out = item.sha256
      }
    }
    out
  }
  assert_eq(by_id("cost_model", "cost-v1"), rs.rule_sha256)
  assert_eq(by_id("dynamic_cost", "cost-v1"), rs.dynamic_cost_sha256)
  assert_eq(by_id("enforcement_policy", "LFS-1"), rs.policy_sha256)
  assert_eq(by_id("core_abi", rs.abi_version), rs.abi_sha256)
  assert_eq(by_id("feature_profile", rs.profile_version), rs.support_profile_sha256)
  assert_eq(by_id("ruleset", "ruleset-v1"), rs.ruleset_sha256)
  assert_eq(
    by_id("metering_layout", "metering-layout-v1"),
    @identity.metering_layout_sha256(),
  )
  assert_eq(
    by_id("gc_profile", @gcprofile.GC_PROFILE_VERSION),
    @gcprofile.gc_profile_sha256(),
  )
  assert_eq(
    by_id("gc_profile_v2", @gcprofile.GC_PROFILE_V2_VERSION),
    @gcprofile.gc_profile_v2_sha256(),
  )
  assert_eq(
    by_id("gc_cost_model_v2", @gcprofile.GC_COST_V2_MODEL_ID),
    gc_cost_v2.model_sha256,
  )
  assert_eq(
    by_id("gc_metering_layout_v2", @gcprofile.GC_METERING_LAYOUT_V2_ID),
    @gcprofile.gc_metering_layout_v2_sha256(),
  )
  assert_eq(by_id("gc_cost_model", gc_cost.cost_model), gc_cost.model_sha256)
}

///|
test "metering layout descriptor is stable" {
  let layout = @identity.metering_layout_canonical()
  assert_true(layout.has_prefix("metering-layout-v1\n"))
  assert_true(layout.contains("global|G_FUEL|mut|i64"))
  assert_true(layout.contains("export|fuel_set|function|2"))
  assert_eq(@identity.metering_layout_sha256().length(), 64)
  assert_eq(
    @identity.metering_layout_sha256(),
    @cert.sha256_hex(@utf8.encode(layout)),
  )
}

///|
test "manifest digest is recomputable from its canonical text" {
  let m = @identity.identity_manifest()
  let canonical = @identity.identity_manifest_canonical()
  assert_eq(m.manifest_sha256, @cert.sha256_hex(@utf8.encode(canonical)))
  assert_eq(@identity.identity_manifest().manifest_sha256, m.manifest_sha256)
  assert_eq(@identity.identity_manifest_canonical(), canonical)
}

///|
test "manifest lists public formats and verification levels" {
  let m = @identity.identity_manifest()
  assert_eq(m.formats.length(), 33)
  assert_eq(m.verification_levels.length(), 4)
  let ids = []
  for item in m.formats {
    assert_false(ids.contains(item.id))
    ids.push(item.id)
  }
  for want in [
    "contract-description-v1",
    "canonical-abi-map-v1",
    "proof-gate-policy-v1",
    "component-receipt-v1",
    "component-graph-v1",
    "component-graph-diff-v1",
    "gc-reference-receipt-check-v1",
    "provenance-statement-v1",
    "invocation-context-report-v1",
    "future-context-report-v1",
    "stream-context-report-v1",
    "liwenfuel-proof-v1",
    "gc-profile-v1",
    "gc-metering-plan-v1",
    "gc-plan-check-v1",
  ] {
    assert_true(ids.contains(want))
  }
  assert_eq(m.verification_levels[3].id, "V4")
}

///|
test "manifest expresses adapter capabilities and observation phases" {
  let m = @identity.identity_manifest()
  assert_eq(m.adapters.length(), 3)
  let v8 = m.adapters[0]
  assert_eq(v8.id, "v8-same-instance")
  assert_true(v8.same_instance_execution)
  assert_true(v8.pre_execution_budget)
  assert_true(v8.post_execution_ledger)
  assert_true(v8.trap_classification)
  let w5 = m.adapters[1]
  assert_eq(w5.id, "wasm5-process-per-call")
  assert_false(w5.same_instance_execution)
  assert_false(w5.pre_execution_budget)
  assert_false(w5.post_execution_ledger)
  assert_false(w5.trap_classification)
  let wm = m.adapters[2]
  assert_eq(wm.id, "wasmoon-process-per-call")
  assert_false(wm.same_instance_execution)
  assert_false(wm.pre_execution_budget)
  assert_false(wm.post_execution_ledger)
  assert_false(wm.trap_classification)
  assert_eq(m.observation_phases.length(), 3)
  assert_eq(m.incomparability.length(), 6)
  assert_true(m.incomparability.contains("not-comparable"))
  assert_eq(m.evidence_capabilities.length(), 2)
}

///|
test "manifest JSON binds the same digest" {
  let m = @identity.identity_manifest()
  let json = m.to_json()
  assert_true(json.contains("\"schema_version\": \"identity-manifest-v1\""))
  assert_true(json.contains("\"manifest_sha256\": \"" + m.manifest_sha256 + "\""))
  assert_true(json.has_suffix("}\n"))
  assert_eq(m.to_json(), json)
}
