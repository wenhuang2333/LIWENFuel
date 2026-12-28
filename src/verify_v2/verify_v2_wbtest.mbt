///|
/// 零信任验证器的白盒单元测试：只覆盖不对外暴露的纯函数。

///|
fn vw_policy() -> @cost.PolicyIdentity {
  @cost.PolicyIdentity::{
    schema_version: @cost.POLICY_V1_SCHEMA_VERSION,
    fuel: Some(@cost.FuelPolicyIdentity::{
      enforcement: "strict",
      start_fuel: 1000000L,
      max_segment_cost: 8L,
    }),
    memory_quota: Some(@cost.MemoryQuotaPolicy::{
      max_pages: 64,
      on_exceed: @cost.QuotaExceedAction::TrapStatus,
      enforce_static_initial: true,
    }),
    table_quota: Some(@cost.TableQuotaPolicy::{
      max_elems: 1024,
      on_exceed: @cost.QuotaExceedAction::ReturnNegOne,
    }),
    stack_depth: Some(@cost.StackDepthPolicy::{
      mode: @cost.StackLimitMode::UnitDepth,
      max_limit: 256,
      elide_leaf: true,
    }),
    determinism: Some(@cost.DeterminismPolicy::{
      canonicalize_nan: true,
      reject_nondet_imports: true,
      reject_mutable_imported_globals: true,
      forbid_floats: false,
    }),
    capability: Some(@cost.CapabilityPolicy::{
      allow_modules: ["env"],
      deny_modules: ["wasi_snapshot_preview1"],
      deny_patterns: [],
      max_imported_functions: 8,
      forbid_start_function: false,
      forbid_mutable_imported_globals: true,
    }),
    opt: Some(@cost.OptPolicyIdentity::{
      coalesce: true,
      max_coalesce_slack: 16L,
      loop_consolidate: true,
      leaf_stack_elision: true,
      nan_lattice_elision: true,
    }),
    trace: Some(@cost.TracePolicyIdentity::{
      enabled: true,
      mode: "digest",
      include_edges: true,
    }),
  }
}

///|
test "verify_v2 TCB: canonical enabled pass order" {
  let got = enabled_passes_v2(vw_policy())
  let want : Array[String] = [
    "capability", "nan", "mem_quota", "table_quota", "stack_depth", "fuel", "opt_coalesce",
    "trace",
  ]
  assert_true(str_arrays_eq(got, want))
}

///|
test "verify_v2 TCB: import pattern matching" {
  assert_true(pattern_matches_v2("sock_*", "env", "sock_open"))
  assert_true(pattern_matches_v2("env", "env", "anything"))
  assert_true(pattern_matches_v2("fd_write", "env", "fd_write"))
  assert_true(!pattern_matches_v2("clock_time_get", "env", "fd_write"))
  assert_true(!pattern_matches_v2("", "env", "fd_write"))
  assert_true(hits_patterns_v2(["env", "clock_*"], "env", "x"))
  assert_true(!hits_patterns_v2(["wasi"], "env", "x"))
  // CV-28: 无 `*` 时必须精确匹配，含 `*` 时支持前缀/中缀/后缀通配。
  assert_true(!pattern_matches_v2("fd_write", "env", "fd_write_safe"))
  assert_true(!pattern_matches_v2("env", "env_extra", "foo"))
  assert_true(
    pattern_matches_v2(
      "wasi:random/*", "wasi:random/random@0.2.0", "get-random-bytes",
    ),
  )
  assert_true(pattern_matches_v2("env::*_log", "env", "debug_log"))
  assert_true(
    hits_patterns_v2(
      nondet_patterns_v2(),
      "wasi:clocks/wall-clock@0.2.0",
      "now",
    ),
  )
  assert_true(
    hits_patterns_v2(nondet_patterns_v2(), "wasi_snapshot_preview1", "fd_read"),
  )
}

///|
test "verify_v2 TCB: mutable imported global detection" {
  let a : @wasm.Import = {
    module_name: "env",
    field_name: "g",
    kind: 0x03,
    desc: b"\x7f\x01",
  }
  let b2 : @wasm.Import = {
    module_name: "env",
    field_name: "g",
    kind: 0x03,
    desc: b"\x7f\x00",
  }
  let c : @wasm.Import = {
    module_name: "env",
    field_name: "f",
    kind: 0x00,
    desc: b"\x00",
  }
  assert_true(is_mutable_global_import_v2(a))
  assert_true(!is_mutable_global_import_v2(b2))
  assert_true(!is_mutable_global_import_v2(c))
}

///|
test "verify_v2 TCB: trace template matching" {
  let xs = [
    a_idx(0x23, 0),
    a_i64(7L),
    a_op(0x85),
    a_i64(-4658895280553007687L),
    a_op(0x7E),
    a_i64(1L),
    a_op(0x7C),
    a_idx(0x24, 0),
    a_idx(0x23, 1),
    a_i64(1L),
    a_op(0x7C),
    a_idx(0x24, 1),
  ]
  assert_true(match_trace_v2(xs, 0, 0, 1))
  let bad : Array[@wasm.Instr] = []
  for i, x in xs {
    bad.push(if i == 3 { a_i64(0L) } else { x })
  }
  assert_true(!match_trace_v2(bad, 0, 0, 1))
  let short : Array[@wasm.Instr] = []
  for i, x in xs {
    if i < 11 {
      short.push(x)
    }
  }
  assert_true(!match_trace_v2(short, 0, 0, 1))
}

///|
test "verify_v2 TCB: fuel fragment shapes" {
  let eager = [
    a_idx(0x23, 0),
    a_i64(9L),
    a_op(0x7D),
    a_idx(0x24, 0),
    a_idx(0x23, 0),
    a_i64(0L),
    a_op(0x53),
    a_if_void(),
    a_idx(0x10, 5),
    a_end(),
  ]
  match match_fuel_fragment(eager, 0, 0, 5, []) {
    Some((kind, amount, len)) => {
      assert_eq(kind, "eager")
      assert_eq(amount, 9L)
      assert_eq(len, 10)
    }
    None => fail("eager 片段未被识别")
  }
  let bad : Array[@wasm.Instr] = []
  for i, x in eager {
    bad.push(if i == 5 { a_i64(1L) } else { x })
  }
  assert_true(match_fuel_fragment(bad, 0, 0, 5, []) is None)
  let charge = [a_idx(0x23, 0), a_i64(3L), a_op(0x7D), a_idx(0x24, 0)]
  match match_fuel_fragment(charge, 0, 0, 5, []) {
    Some((kind, amount, len)) => {
      assert_eq(kind, "charge")
      assert_eq(amount, 3L)
      assert_eq(len, 4)
    }
    None => fail("charge 片段未被识别")
  }
  let check = [
    a_idx(0x23, 0),
    a_i64(0L),
    a_op(0x53),
    a_if_void(),
    a_idx(0x10, 5),
    a_end(),
  ]
  match match_fuel_fragment(check, 0, 0, 5, []) {
    Some((kind, _, len)) => {
      assert_eq(kind, "check")
      assert_eq(len, 6)
    }
    None => fail("check 片段未被识别")
  }
  assert_true(match_fuel_fragment([a_idx(0x10, 9)], 0, 0, 5, [9]) is Some(_))
  assert_true(match_fuel_fragment([a_idx(0x10, 9)], 0, 0, 5, []) is None)
}

///|
test "verify_v2 TCB: GC expected site map" {
  let gc = [
    a_op(0xD0),
    {
      opcode: 0xFB14,
      name: @wasm.opcode_name(0xFB14),
      imm: @wasm.Imm::Idx(0x70),
      offset: -1,
    },
    a_op(0x1A),
    a_end(),
  ]
  let exp = gc_expected_map_v2(gc)
  assert_eq(exp.length(), 1)
}
