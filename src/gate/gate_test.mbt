///|
fn sha(seed : String) -> String {
  let b = StringBuilder()
  for _ in 0..<64 {
    b.write_string(seed)
  }
  b.to_string()
}

///|
fn replace_all(text : String, old : String, new : String) -> String {
  text.replace(old~, new~)
}

///|
fn coverage_policy_text() -> String {
  "{" +
  "\"schema_version\":\"proof-gate-policy-v1\"," +
  "\"proposition\":\"coverage\"," +
  "\"accepted_formats\":[\"coverage-v1\"]," +
  "\"required_identities\":{" +
  "\"cost_model_id\":\"cost-v1\"," +
  "\"rule_id\":\"29c4f2e4f979920a\"," +
  "\"rule_sha256\":\"" +
  sha("a") +
  "\"," +
  "\"ruleset_sha256\":\"" +
  sha("b") +
  "\"," +
  "\"support_profile\":\"core-mvp.1\"," +
  "\"support_profile_sha256\":\"" +
  sha("c") +
  "\"," +
  "\"abi_version\":\"lfs-1\"," +
  "\"abi_sha256\":\"" +
  sha("d") +
  "\"," +
  "\"enforcement\":\"strict\"," +
  "\"policy\":\"eager\"," +
  "\"emit\":\"inline\"" +
  "}}"
}

///|
fn bound_policy_text() -> String {
  "{" +
  "\"schema_version\":\"proof-gate-policy-v1\"," +
  "\"proposition\":\"bound\"," +
  "\"accepted_formats\":[\"bound-v1\"]," +
  "\"required_identities\":{" +
  "\"cost_model_id\":\"cost-v1\"," +
  "\"rule_id\":\"29c4f2e4f979920a\"," +
  "\"rule_sha256\":\"" +
  sha("a") +
  "\"," +
  "\"ruleset_sha256\":\"" +
  sha("b") +
  "\"," +
  "\"support_profile\":\"core-mvp.1\"," +
  "\"support_profile_sha256\":\"" +
  sha("c") +
  "\"," +
  "\"abi_version\":\"lfs-1\"," +
  "\"abi_sha256\":\"" +
  sha("d") +
  "\"" +
  "}}"
}

///|
fn parse_kind(text : String) -> String {
  try {
    let _ = @gate.parse_gate_policy(text)
    "ok"
  } catch {
    @gate.GateError::GateMalformed(_) => "malformed"
    @gate.GateError::GateUnsupported(_) => "unsupported"
    @gate.GateError::GateResourceLimit(_) => "limit"
  }
}

///|
test "parses a coverage policy and binds its bytes" {
  let policy = @gate.parse_gate_policy(coverage_policy_text())
  assert_eq(policy.proposition, "coverage")
  assert_eq(policy.accepted_formats.length(), 1)
  assert_eq(policy.enforcement, Some("strict"))
  assert_eq(policy.metering_policy, Some("eager"))
  assert_eq(policy.emit, Some("inline"))
  assert_eq(policy.policy_sha256.length(), 64)
  let other = @gate.parse_gate_policy(coverage_policy_text() + " ")
  assert_true(other.policy_sha256 != policy.policy_sha256)
}

///|
test "parses a bound policy without coverage-only fields" {
  let policy = @gate.parse_gate_policy(bound_policy_text())
  assert_eq(policy.proposition, "bound")
  assert_eq(policy.enforcement, None)
  assert_eq(policy.metering_policy, None)
  assert_eq(policy.emit, None)
}

///|
test "rejects an unknown policy schema and proposition" {
  let wrong_schema = replace_all(
    coverage_policy_text(),
    "proof-gate-policy-v1",
    "proof-gate-policy-v2",
  )
  assert_eq(parse_kind(wrong_schema), "unsupported")
  let wrong_proposition = replace_all(
    coverage_policy_text(),
    "\"proposition\":\"coverage\"",
    "\"proposition\":\"receipt\"",
  )
  assert_eq(parse_kind(wrong_proposition), "unsupported")
}

///|
test "rejects missing and extra identity fields" {
  let missing_emit = replace_all(
    coverage_policy_text(),
    ",\"emit\":\"inline\"",
    "",
  )
  assert_eq(parse_kind(missing_emit), "malformed")
  let bound_with_coverage_fields = replace_all(
    bound_policy_text(),
    "\"abi_sha256\":\"" + sha("d") + "\"",
    "\"abi_sha256\":\"" + sha("d") + "\",\"enforcement\":\"strict\"",
  )
  assert_eq(parse_kind(bound_with_coverage_fields), "malformed")
}

///|
test "rejects malformed digests and duplicate formats" {
  let short_rule = replace_all(
    coverage_policy_text(),
    "\"rule_id\":\"29c4f2e4f979920a\"",
    "\"rule_id\":\"29c4f2e4f979920\"",
  )
  assert_eq(parse_kind(short_rule), "malformed")
  let duplicate_formats = replace_all(
    coverage_policy_text(),
    "[\"coverage-v1\"]",
    "[\"coverage-v1\",\"coverage-v1\"]",
  )
  assert_eq(parse_kind(duplicate_formats), "malformed")
  let empty_formats = replace_all(
    coverage_policy_text(),
    "[\"coverage-v1\"]",
    "[]",
  )
  assert_eq(parse_kind(empty_formats), "malformed")
}

///|
test "rejects unsupported strategy values" {
  let bad_enforcement = replace_all(
    coverage_policy_text(),
    "\"enforcement\":\"strict\"",
    "\"enforcement\":\"opportunistic\"",
  )
  assert_eq(parse_kind(bad_enforcement), "unsupported")
  let bad_policy = replace_all(
    coverage_policy_text(),
    "\"policy\":\"eager\"",
    "\"policy\":\"always\"",
  )
  assert_eq(parse_kind(bad_policy), "unsupported")
  let bad_emit = replace_all(
    coverage_policy_text(),
    "\"emit\":\"inline\"",
    "\"emit\":\"outline\"",
  )
  assert_eq(parse_kind(bad_emit), "unsupported")
}

///|
test "rejects malformed policy JSON and duplicate keys" {
  assert_eq(parse_kind("{not json"), "malformed")
  let duplicate_key = replace_all(
    coverage_policy_text(),
    "\"proposition\":\"coverage\",",
    "\"proposition\":\"coverage\",\"proposition\":\"coverage\",",
  )
  assert_eq(parse_kind(duplicate_key), "malformed")
}

///|
test "cv27: rejects incompatible enforcement/policy pairs and gates v2 artifacts" {
  let strict_lazy = replace_all(
    coverage_policy_text(),
    "\"policy\":\"eager\"",
    "\"policy\":\"lazy\"",
  )
  assert_eq(parse_kind(strict_lazy), "malformed")
  let lazy_eager = replace_all(
    coverage_policy_text(),
    "\"enforcement\":\"strict\"",
    "\"enforcement\":\"bounded_lazy\"",
  )
  assert_eq(parse_kind(lazy_eager), "malformed")
  let lazy_ok = replace_all(
    replace_all(
      coverage_policy_text(),
      "\"enforcement\":\"strict\"",
      "\"enforcement\":\"bounded_lazy\"",
    ),
    "\"policy\":\"eager\"",
    "\"policy\":\"lazy\"",
  )
  assert_eq(parse_kind(lazy_ok), "ok")
  let h = sha("a")
  let b_ok = "{\"schema_version\":\"bound-v2\",\"host_work\":\"excluded\",\"orig_sha256\":\"" +
    h +
    "\",\"status\":\"bounded\",\"fuel_upper\":42}"
  assert_true(@gate.evaluate_bound_v2(b_ok, h, 100L).admitted)
  assert_true(!@gate.evaluate_bound_v2(b_ok, h, 41L).admitted)
  let b_no_hw = replace_all(b_ok, "\"host_work\":\"excluded\",", "")
  assert_true(!@gate.evaluate_bound_v2(b_no_hw, h, 100L).admitted)
  assert_true(
    !@gate.evaluate_cert_v2("not json", "cost-v1", h, h, h, h).admitted,
  )
  assert_true(!@gate.evaluate_bound_proof_v2("not json", b"").admitted)
}
