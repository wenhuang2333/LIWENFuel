///|
/// LFS-2 策略身份与规范哈希测试（Doc 02 §3、Doc 03 §1）。
///
/// 关键不变式：插桩侧与验证侧对同一份 `PolicyIdentity` 必须得到逐比特相同
/// 的 `policy_sha256` / `opt_profile_sha256` / `trace_profile_sha256` /
/// `ruleset_v2_sha256`，且声明顺序不影响结果。

///|
/// 一份覆盖全部维度的策略身份。
fn sample_policy() -> @cost.PolicyIdentity {
  let fuel = @cost.FuelPolicyIdentity::{
    enforcement: "strict",
    start_fuel: 100000L,
    max_segment_cost: 8L,
  }
  let mem = @cost.MemoryQuotaPolicy::{
    max_pages: 64,
    on_exceed: @cost.QuotaExceedAction::TrapStatus,
    enforce_static_initial: true,
  }
  let table = @cost.TableQuotaPolicy::{
    max_elems: 1024,
    on_exceed: @cost.QuotaExceedAction::ReturnNegOne,
  }
  let stack = @cost.StackDepthPolicy::{
    mode: @cost.StackLimitMode::UnitDepth,
    max_limit: 256,
    elide_leaf: true,
  }
  let det = @cost.DeterminismPolicy::{
    canonicalize_nan: true,
    reject_nondet_imports: true,
    reject_mutable_imported_globals: true,
    forbid_floats: false,
  }
  let cap = @cost.CapabilityPolicy::{
    allow_modules: ["env"],
    deny_modules: ["wasi_snapshot_preview1"],
    deny_patterns: ["clock_*", "random_*"],
    max_imported_functions: 8,
    forbid_start_function: true,
    forbid_mutable_imported_globals: true,
  }
  let opt = @cost.OptPolicyIdentity::{
    coalesce: true,
    max_coalesce_slack: 16L,
    loop_consolidate: true,
    leaf_stack_elision: true,
    nan_lattice_elision: true,
  }
  let trace = @cost.TracePolicyIdentity::{
    enabled: true,
    mode: "digest",
    include_edges: true,
  }
  @cost.PolicyIdentity::{
    schema_version: @cost.POLICY_V1_SCHEMA_VERSION,
    fuel: Some(fuel),
    memory_quota: Some(mem),
    table_quota: Some(table),
    stack_depth: Some(stack),
    determinism: Some(det),
    capability: Some(cap),
    opt: Some(opt),
    trace: Some(trace),
  }
}

///|
test "policy identity: canonical encoding is deterministic" {
  let p = sample_policy()
  let a = @cost.canonical_policy(p)
  let b = @cost.canonical_policy(p)
  assert_eq(a, b)
  assert_eq(@cost.policy_v2_sha256(p), @cost.policy_v2_sha256(p))
  assert_eq(@cost.policy_v2_sha256(p).length(), 64)
}

///|
test "policy identity: string array order does not change the digest" {
  let p = sample_policy()
  let cap = match p.capability {
    Some(c) => c
    None => abort("expected capability")
  }
  let reversed = { ..cap, deny_patterns: ["random_*", "clock_*"], }
  let q = { ..p, capability: Some(reversed), }
  assert_eq(@cost.policy_v2_sha256(p), @cost.policy_v2_sha256(q))
}

///|
test "policy identity: changing a threshold changes the digest" {
  let p = sample_policy()
  let mem = match p.memory_quota {
    Some(m) => m
    None => abort("expected memory quota")
  }
  let q = { ..p, memory_quota: Some({ ..mem, max_pages: 32, }), }
  assert_true(@cost.policy_v2_sha256(p) != @cost.policy_v2_sha256(q))
}

///|
test "opt profile: absent digest is the empty-string SHA-256" {
  assert_eq(@cost.opt_profile_sha256(None), @cost.opt_profile_sha256_absent())
  assert_eq(@cost.opt_profile_sha256_absent().length(), 64)
  let p = sample_policy()
  match p.opt {
    Some(o) => {
      assert_true(
        @cost.opt_profile_sha256(Some(o)) != @cost.opt_profile_sha256(None),
      )
      let altered = { ..o, max_coalesce_slack: 15L, }
      assert_true(
        @cost.opt_profile_sha256(Some(o)) !=
        @cost.opt_profile_sha256(Some(altered)),
      )
    }
    None => abort("expected opt")
  }
}

///|
test "trace profile: absent and present digests differ" {
  assert_eq(
    @cost.trace_profile_sha256(None),
    @cost.trace_profile_sha256_absent(),
  )
  let p = sample_policy()
  match p.trace {
    Some(t) => {
      assert_true(
        @cost.trace_profile_sha256(Some(t)) != @cost.trace_profile_sha256(None),
      )
      assert_eq(@cost.trace_profile_sha256(Some(t)).length(), 64)
    }
    None => abort("expected trace")
  }
}

///|
test "abi v2 and support profile digests are stable and distinct" {
  assert_eq(@cost.abi_v2_sha256(), @cost.abi_v2_sha256())
  assert_eq(
    @cost.support_profile_lfs2_sha256(),
    @cost.support_profile_lfs2_sha256(),
  )
  assert_eq(@cost.abi_v2_sha256().length(), 64)
  assert_eq(@cost.support_profile_lfs2_sha256().length(), 64)
  assert_true(@cost.abi_v2_sha256() != @cost.support_profile_lfs2_sha256())
  assert_eq(@cost.LFS_ABI_V2_VERSION, "lfs-abi-v2")
  assert_eq(@cost.SUPPORT_PROFILE_LFS2, "core-lfs2.1")
}

///|
test "ruleset v2 combines policy dimensions deterministically" {
  let p = sample_policy()
  let rule = "29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055"
  let a = @cost.ruleset_v2_sha256(rule, p)
  let b = @cost.ruleset_v2_sha256(rule, p)
  assert_eq(a, b)
  assert_eq(a.length(), 64)
  let mem = match p.memory_quota {
    Some(m) => m
    None => abort("expected memory quota")
  }
  let q = { ..p, memory_quota: Some({ ..mem, max_pages: 32, }), }
  assert_true(a != @cost.ruleset_v2_sha256(rule, q))
  // 与底层六段拼接入口一致。
  let direct = @cost.ruleset_v2_sha256_from_parts(
    rule,
    @cost.support_profile_lfs2_sha256(),
    @cost.abi_v2_sha256(),
    @cost.policy_v2_sha256(p),
    @cost.opt_profile_sha256(p.opt),
    @cost.trace_profile_sha256(p.trace),
  )
  assert_eq(a, direct)
}

///|
test "LFS-1 cost-v1 identity is untouched by the v2 additions" {
  let cm = @cost.default_cost_model()
  assert_eq(@cost.rule_sha256(cm), @cost.COST_V1_RULE_SHA256)
}
