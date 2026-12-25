///|
/// `policy-v1` 策略模型与 JSON 往返测试。

///|
/// 断言两个字符串数组逐项相等。
fn t_assert_passes(actual : Array[String], expected : Array[String]) -> Unit raise {
  assert_eq(actual.length(), expected.length())
  let mut i = 0
  while i < actual.length() {
    assert_eq(actual[i], expected[i])
    i = i + 1
  }
}

///|
test "default_lfs2 enables the canonical pass order" {
  let p = @policy.PolicySpec::default_lfs2()
  t_assert_passes(
    p.enabled_passes(),
    [
      "capability", "nan", "mem_quota", "table_quota", "stack_depth", "fuel",
      "opt_coalesce",
    ],
  )
}

///|
test "all_dimensions adds trace and keeps canonical order" {
  let p = @policy.PolicySpec::all_dimensions()
  let passes = @policy.enabled_passes_canonical(p.to_identity())
  assert_eq(passes.length(), 8)
  assert_eq(passes[0], "capability")
  assert_eq(passes[1], "nan")
  assert_eq(passes[2], "mem_quota")
  assert_eq(passes[3], "table_quota")
  assert_eq(passes[4], "stack_depth")
  assert_eq(passes[5], "fuel")
  assert_eq(passes[6], "opt_coalesce")
  assert_eq(passes[7], "trace")
}

///|
test "disabled policy enables no pass" {
  let p = @policy.PolicySpec::disabled()
  assert_eq(p.enabled_passes().length(), 0)
}

///|
test "policy JSON round-trips to the same canonical digest" {
  let p = @policy.PolicySpec::all_dimensions()
  let text = p.to_json()
  let parsed = @policy.parse_policy_json(text)
  assert_eq(
    @cost.canonical_policy(parsed),
    @cost.canonical_policy(p.to_identity()),
  )
  assert_eq(@cost.policy_v2_sha256(parsed), p.policy_sha256())
  assert_eq(p.policy_sha256().length(), 64)
}

///|
test "strict sandbox JSON round-trips and forbids start" {
  let p = @policy.PolicySpec::strict_sandbox()
  let parsed = @policy.PolicySpec::parse_json(p.to_json())
  assert_eq(
    @cost.canonical_policy(parsed.to_identity()),
    @cost.canonical_policy(p.to_identity()),
  )
  match parsed.to_identity().capability {
    Some(c) => assert_true(c.forbid_start_function)
    None => abort("capability missing")
  }
}

///|
test "invalid JSON is rejected" {
  let err = try @policy.parse_policy_json("{") catch {
    e => e
  } noraise {
    _ => abort("expected parse failure")
  }
  match err {
    @policy.PolicyError::InvalidPolicy(msg) => assert_true(msg.contains("JSON"))
    _ => abort("wrong error variant")
  }
}

///|
test "unknown keys are rejected" {
  let text =
    "{\"schema_version\":\"policy-v1\",\"mystery\":true}"
  let err = try @policy.parse_policy_json(text) catch {
    e => e
  } noraise {
    _ => abort("expected parse failure")
  }
  match err {
    @policy.PolicyError::InvalidPolicy(msg) => assert_true(msg.contains("mystery"))
    _ => abort("wrong error variant")
  }
}

///|
test "unsupported schema version is rejected" {
  let text = "{\"schema_version\":\"policy-v2\"}"
  let err = try @policy.parse_policy_json(text) catch {
    e => e
  } noraise {
    _ => abort("expected parse failure")
  }
  match err {
    @policy.PolicyError::InvalidPolicy(msg) => assert_true(msg.contains("policy-v2"))
    _ => abort("wrong error variant")
  }
}

///|
test "optional dimensions may be null or absent" {
  let text =
    "{\"schema_version\":\"policy-v1\",\"fuel\":null,\"memory_quota\":null}"
  let p = @policy.parse_policy_json(text)
  match p.fuel {
    Some(_) => abort("fuel should be none")
    None => ()
  }
  match p.memory_quota {
    Some(_) => abort("memory should be none")
    None => ()
  }
  assert_eq(p.schema_version, "policy-v1")
}

///|
test "single-dimension policies list only their passes" {
  let text =
    "{\"schema_version\":\"policy-v1\",\"stack_depth\":{\"mode\":\"weighted_frame\"," +
    "\"max_limit\":16384,\"elide_leaf\":true}}"
  let p = @policy.parse_policy_json(text)
  let passes = @policy.enabled_passes_canonical(p)
  assert_eq(passes.length(), 1)
  assert_eq(passes[0], "stack_depth")
  match p.stack_depth {
    Some(s) =>
      match s.mode {
        @cost.StackLimitMode::WeightedFrame => ()
        _ => abort("expected weighted_frame mode")
      }
    None => abort("stack depth missing")
  }
}

///|
/// TR-06 / CV-17 回归：拒绝负/零 max_segment_cost、负 start_fuel 与未知 enforcement。
test "tr06/cv17: policy parser rejects out-of-range fuel values and bad enforcement" {
  let bad_seg =
    "{\"schema_version\":\"policy-v1\",\"fuel\":{\"enforcement\":\"strict\",\"start_fuel\":100,\"max_segment_cost\":-1}}"
  let e1 = try {
    let _ = @policy.parse_policy_json(bad_seg)
    false
  } catch {
    @policy.PolicyError::InvalidPolicy(_) => true
    _ => false
  } noraise {
    x => x
  }
  assert_true(e1)
  let bad_enf =
    "{\"schema_version\":\"policy-v1\",\"fuel\":{\"enforcement\":\"yolo\",\"start_fuel\":100,\"max_segment_cost\":8}}"
  let e2 = try {
    let _ = @policy.parse_policy_json(bad_enf)
    false
  } catch {
    @policy.PolicyError::InvalidPolicy(_) => true
    _ => false
  } noraise {
    x => x
  }
  assert_true(e2)
}

///|
/// D-7 回归：max_coalesce_slack 超过 MAX_COALESCE_SLACK 必须被拒绝。
test "d7: policy parser enforces MAX_COALESCE_SLACK upper bound" {
  let ok_json =
    "{\"schema_version\":\"policy-v1\",\"opt\":{\"coalesce\":true,\"max_coalesce_slack\":" +
    @policy.MAX_COALESCE_SLACK.to_string() +
    ",\"loop_consolidate\":true,\"leaf_stack_elision\":false,\"nan_lattice_elision\":false}}"
  let _ = @policy.parse_policy_json(ok_json)
  let bad_json =
    "{\"schema_version\":\"policy-v1\",\"opt\":{\"coalesce\":true,\"max_coalesce_slack\":" +
    (@policy.MAX_COALESCE_SLACK + 1L).to_string() +
    ",\"loop_consolidate\":true,\"leaf_stack_elision\":false,\"nan_lattice_elision\":false}}"
  let rejected = try {
    let _ = @policy.parse_policy_json(bad_json)
    false
  } catch {
    @policy.PolicyError::InvalidPolicy(_) => true
    _ => false
  } noraise {
    x => x
  }
  assert_true(rejected)
}
