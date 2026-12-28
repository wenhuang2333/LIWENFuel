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

///|
fn vw_abi() -> AbiV2 {
  {
    n_imp_f: 0,
    n_imp_g: 0,
    orig_def_funcs: 1,
    orig_globals: 0,
    orig_exports: 0,
    orig_types: 0,
    f_base: 1,
    need_canon: false,
    f_canon_f32: -1,
    f_canon_f64: -1,
    need_mem_guard: false,
    f_mem_guard: -1,
    tbl_indices: [],
    f_tbl_guards: [],
    f_status_reset: 1,
    f_depth_get: 2,
    f_depth_limit_set: 3,
    f_mem_cap_set: 4,
    f_tbl_cap_set: 5,
    f_dyn_grow: 6,
    f_dyn_bulk8: 7,
    f_dyn_bulk1: 8,
    f_dyn_table: -1,
    f_dyn_table_fill: -1,
    f_exhaust: 9,
    f_fuel_get: 10,
    f_fuel_set: 11,
    f_status: 12,
    f_trace_get: -1,
    f_trace_edges_get: -1,
    f_trace_reset: -1,
    g_fuel: 0,
    g_status: 1,
    g_depth: 2,
    g_depth_max: 3,
    g_mem_cap: 4,
    g_tbl_cap: 5,
    g_trace_hash: -1,
    g_trace_edges: -1,
  }
}

///|
fn wb_instr(opcode : Int32, imm : @wasm.Imm) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm, offset: -1, }
}

///|
fn wb_has_code(vs : Array[ViolationV2], code : String) -> Bool {
  for v in vs {
    if v.code == code {
      return true
    }
  }
  false
}

///|
/// P0-1 回归：canonicalize_nan 为真但缺少规范化辅助函数时，含 f32.add 必须报 VF_701。
test "p0-1: strip_nan_v2 rejects float producers when need_canon is false" {
  let abi = vw_abi()
  let flags = policy_flags(vw_policy())
  let vs : Array[ViolationV2] = []
  let body = [wb_instr(0x92, @wasm.Imm::None), a_end()]
  let _ = strip_nan_v2(body, abi, flags, [], vs, 0)
  assert_true(wb_has_code(vs, VF_701))
}

///|
/// P0-2 回归：逆序擦除后的客体函数体不得访问 ABI 全局或调用/引用 ABI 辅助函数。
test "p0-2: check_abi_isolation_v2 rejects ABI global and helper references" {
  let abi = vw_abi()
  let bad_body : @wasm.FuncBody = {
    locals: [],
    instrs: [
      a_idx(0x24, abi.g_fuel),
      a_idx(0x10, abi.f_fuel_set),
      a_idx(0xD2, abi.f_exhaust),
      a_end(),
    ],
  }
  let vs : Array[ViolationV2] = []
  check_abi_isolation_v2([bad_body], abi, vs)
  let mut count = 0
  for v in vs {
    if v.code == VF_302 {
      count = count + 1
    }
  }
  assert_eq(count, 3)
}

///|
/// P0-3 回归：rescan_v2 与 check_coverage_v2 对超出 i32::MAX 的分段成本必须 fail-closed。
test "p0-3: rescan_v2 segment cost overflow fails closed" {
  let cm = @cost.default_cost_model().with_cost(0x01, 2000000000)
  let body = [a_op(0x01), a_op(0x01), a_end()]
  let segs = rescan_v2(body, cm, 0)
  assert_eq(segs.length(), 1)
  assert_eq(segs[0].cost, -1)
  let abi = vw_abi()
  let policy = vw_policy()
  let flags = policy_flags(policy)
  let scan = strip_fuel_v2(body, abi, cm, flags)
  assert_eq(scan.max_segment_cost, -1L)
  let vs : Array[ViolationV2] = []
  let _ = check_coverage_v2(body, scan, None, policy, flags, abi, cm, vs, 0)
  assert_true(wb_has_code(vs, VF_202))
}

///|
/// P1-1 & P2-1 回归：无符号 limits 比较拦截 0x80000000，shared 内存无条件拒绝。
test "p1-1/p2-1: check_static_quotas_v2 handles unsigned limits and shared memory" {
  let policy = vw_policy()
  let flags = policy_flags(policy)
  let big_mem : @wasm.Module = {
    types: [],
    imports: [],
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [
      (@wasm.SEC_MEMORY, b"\x01\x01\x80\x80\x80\x80\x08\x80\x80\x80\x80\x08"),
      (@wasm.SEC_TABLE, b"\x01\x70\x01\x80\x80\x80\x80\x08\x80\x80\x80\x80\x08"),
    ],
    customs: [],
  }
  let vs1 : Array[ViolationV2] = []
  check_static_quotas_v2(big_mem, policy, flags, vs1)
  let mut vf106 = 0
  for v in vs1 {
    if v.code == VF_106 {
      vf106 = vf106 + 1
    }
  }
  assert_true(vf106 >= 4)

  // 即使未配置 memory_quota，shared 线性内存也必须被拒绝。
  let shared_mem : @wasm.Module = {
    types: [],
    imports: [],
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [(@wasm.SEC_MEMORY, b"\x01\x03\x01\x02")],
    customs: [],
  }
  let no_quota = @cost.PolicyIdentity::{
    ..policy,
    memory_quota: None,
    table_quota: None,
  }
  let vs2 : Array[ViolationV2] = []
  check_static_quotas_v2(shared_mem, no_quota, policy_flags(no_quota), vs2)
  assert_true(wb_has_code(vs2, VF_106))
}

///|
/// P1-2 & P1-3 回归：build_struct_map_v2 不复制栈快照，流式分支检查拦截逃逸，深嵌套迭代分析不爆栈。
test "p1-2/p1-3: streaming branch check and iterative analyze_range_v2" {
  let cm = @cost.default_cost_model().with_cost(0x02, 0).with_cost(0x01, 1)
  let escape_body = [
    wb_instr(0x02, @wasm.Imm::BlockType(b'\x40')),
    wb_instr(0x02, @wasm.Imm::BlockType(b'\x40')),
    a_idx(0x0C, 1),
    a_end(),
    a_end(),
  ]
  let sm = build_struct_map_v2(escape_body)
  assert_eq(sm.frame_starts[2].length(), 0)
  let fw : @cert.FuncOptWitness = {
    func_index: 0,
    coalesced_regions: [
      {
        start_idx: 1,
        end_idx: 4,
        hoisted_cost: 1L,
        min_cost: 1L,
        max_cost: 1L,
      },
    ],
    elided_leaf_stack: false,
    leaf_callee_margin: 0,
    elided_nan_sites: [],
  }
  let policy = vw_policy()
  let flags = policy_flags(policy)
  let abi = vw_abi()
  let scan : FuelScanV2 = {
    m3: escape_body,
    charges: [],
    segments: [],
    max_segment_cost: 0L,
    dyn_calls: [],
    dyn_sites: [],
  }
  let vs : Array[ViolationV2] = []
  let _ = check_coverage_v2(
    escape_body,
    scan,
    Some(fw),
    policy,
    flags,
    abi,
    cm,
    vs,
    0,
  )
  assert_true(wb_has_code(vs, VF_601))

  // 1200 层嵌套 block 走迭代 analyze_range_v2 不得爆栈。
  let deep : Array[@wasm.Instr] = []
  let mut k = 0
  while k < 1200 {
    deep.push(wb_instr(0x02, @wasm.Imm::BlockType(b'\x40')))
    k = k + 1
  }
  deep.push(a_op(0x01))
  k = 0
  while k < 1200 {
    deep.push(a_end())
    k = k + 1
  }
  let dsm = build_struct_map_v2(deep)
  let mm = analyze_range_v2(deep, 0, deep.length(), dsm, cm, 0, false)
  assert_true(mm.end_reach && !mm.malformed)
  assert_eq(mm.end_max, 1L)
}

///|
/// P1-5 & P2-7 回归：重复 dyn_calls 报 VF_205；bounded_lazy 零额入口检查不误报 VF_203。
test "p1-5/p2-7: duplicate dyn_calls rejected and lazy entry check accepted" {
  let cm = @cost.default_cost_model()
  let abi = vw_abi()
  let base_p = vw_policy()
  let lazy_p = @cost.PolicyIdentity::{
    ..base_p,
    fuel: Some(@cost.FuelPolicyIdentity::{
      enforcement: "bounded_lazy",
      start_fuel: 1000000L,
      max_segment_cost: 8L,
    }),
  }
  let flags = policy_flags(lazy_p)
  let m3 = [wb_instr(0x40, @wasm.Imm::Idx(0)), a_end()]
  let scan : FuelScanV2 = {
    m3,
    charges: [(0, 0L, true)],
    segments: [],
    max_segment_cost: 0L,
    dyn_calls: [(0, abi.f_dyn_grow), (0, abi.f_dyn_grow)],
    dyn_sites: [(0, 0x40)],
  }
  let vs : Array[ViolationV2] = []
  let _ = check_coverage_v2(m3, scan, None, lazy_p, flags, abi, cm, vs, 0)
  assert_true(wb_has_code(vs, VF_205))
  assert_true(!wb_has_code(vs, VF_203))
}

///|
/// P2-3 & P2-7 回归：rescan_v2 在零成本 nop/block 后保留环头；table_reftype_v2 畸形表节返回 None。
test "p2-3/p2-7: rescan_v2 loop head and table_reftype_v2 fail closed" {
  let cm = @cost.default_cost_model()
    .with_cost(0x01, 0)
    .with_cost(0x02, 0)
    .with_cost(0x03, 0)
    .with_cost(0x41, 1)
  let body = [
    wb_instr(0x03, @wasm.Imm::BlockType(b'\x40')),
    a_op(0x01),
    wb_instr(0x02, @wasm.Imm::BlockType(b'\x40')),
    wb_instr(0x41, @wasm.Imm::I32(1)),
    a_idx(0x0C, 1),
    a_end(),
    a_end(),
  ]
  let segs = rescan_v2(body, cm, 0)
  assert_true(segs.length() >= 1)
  assert_eq(segs[0].start, 3)
  assert_true(segs[0].is_loop_head)

  let bad_table_mod : @wasm.Module = {
    types: [],
    imports: [],
    funcs: [],
    globals: [],
    exports: [],
    start: None,
    codes: [],
    passthrough: [(@wasm.SEC_TABLE, b"\x01\x63")],
    customs: [],
  }
  assert_true(table_reftype_v2(bad_table_mod, 0) is None)
}
