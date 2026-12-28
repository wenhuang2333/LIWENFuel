///|
/// 零信任验证器的黑盒单元测试。
///
/// 只使用 `verify_v2` 的公开 API，覆盖 ABI 常量、策略映射、结构分类、
/// 片段匹配、NaN 站点审计、GC 规则表与分段。私有实现细节的测试放在
/// 同目录的 `verify_v2_wbtest.mbt`。

///|
fn vt_policy_full() -> @cost.PolicyIdentity {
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
fn vt_has(report : @verify_v2.VerifyV2Report, code : String) -> Bool {
  for v in report.violations {
    if v.code == code {
      return true
    }
  }
  false
}

///|
test "verify_v2 TCB: violation code names are stable" {
  assert_eq(
    @verify_v2.violation_v2_name(@verify_v2.VF_101),
    "ABI v2 布局缺失或错误",
  )
  assert_eq(
    @verify_v2.violation_v2_name(@verify_v2.VF_301),
    "擦除后字节与原模块不一致",
  )
  assert_eq(
    @verify_v2.violation_v2_name(@verify_v2.VF_501),
    "memory.grow 未经配额守卫",
  )
  assert_eq(
    @verify_v2.violation_v2_name(@verify_v2.VF_801),
    "GC 模块存在未计量动态 Core 指令",
  )
  assert_eq(
    @verify_v2.violation_v2_name(@verify_v2.VF_802),
    "GC Core 分段预扣不匹配",
  )
  assert_eq(
    @verify_v2.violation_v2_name(@verify_v2.VF_803),
    "GC 站点预扣缺失或成本/阈值被篡改",
  )
  assert_eq(
    @verify_v2.violation_v2_name(@verify_v2.VF_804),
    "GC 擦除字节或布局被篡改",
  )
  assert_eq(
    @verify_v2.violation_v2_name(@verify_v2.VF_901),
    "追踪片段不一致",
  )
  assert_true(@verify_v2.violation_v2_name("VF-999").length() > 0)
}

///|
test "verify_v2 TCB: policy flags follow policy identity" {
  let f = @verify_v2.policy_flags(vt_policy_full())
  assert_true(f.has_fuel)
  assert_true(f.needs_status)
  assert_true(f.has_stack)
  assert_true(f.has_mem)
  assert_true(f.has_tbl)
  assert_true(f.has_nan)
  assert_true(f.has_trace_digest)
  assert_true(!f.has_trace_bitmap)
  assert_true(!f.is_lazy)
  assert_true(f.elide_leaf)
  let bare : @cost.PolicyIdentity = {
    ..vt_policy_full(),
    fuel: None,
    determinism: None,
    trace: None,
    stack_depth: None,
    opt: None,
  }
  let g = @verify_v2.policy_flags(bare)
  assert_true(!g.has_fuel)
  assert_true(!g.has_nan)
  assert_true(!g.has_trace_digest)
  assert_true(!g.elide_leaf)
}

///|
test "verify_v2 TCB: dynamic cost opcode classes" {
  assert_eq(@verify_v2.dyn_kind_v2_verify(0x40), 0)
  assert_eq(@verify_v2.dyn_kind_v2_verify(0xFC0A), 1)
  assert_eq(@verify_v2.dyn_kind_v2_verify(0xFC0B), 1)
  assert_eq(@verify_v2.dyn_kind_v2_verify(0xFC08), 2)
  assert_eq(@verify_v2.dyn_kind_v2_verify(0xFC0C), 2)
  assert_eq(@verify_v2.dyn_kind_v2_verify(0xFC0E), 2)
  assert_eq(@verify_v2.dyn_kind_v2_verify(0xFC11), 3)
  assert_eq(@verify_v2.dyn_kind_v2_verify(0x41), -1)
}

///|
test "verify_v2 TCB: region classification" {
  let block = [@verify_v2.a_op(0x02), @verify_v2.a_op(0x01), @verify_v2.a_end()]
  let sm = @verify_v2.build_struct_map_v2(block)
  assert_true(
    @verify_v2.classify_region_v2(block, sm, 0, 3) ==
    @verify_v2.RegionClassV2::BlockRegion,
  )
  assert_true(
    @verify_v2.classify_region_v2(block, sm, 0, 2) ==
    @verify_v2.RegionClassV2::Invalid,
  )
  let lp = [@verify_v2.a_op(0x03), @verify_v2.a_op(0x01), @verify_v2.a_end()]
  let lm = @verify_v2.build_struct_map_v2(lp)
  assert_true(
    @verify_v2.classify_region_v2(lp, lm, 1, 2) ==
    @verify_v2.RegionClassV2::LoopBody,
  )
  assert_true(
    @verify_v2.classify_region_v2(lp, lm, 0, 2) ==
    @verify_v2.RegionClassV2::Invalid,
  )
  let ifb = [@verify_v2.a_op(0x04), @verify_v2.a_op(0x01), @verify_v2.a_end()]
  let im = @verify_v2.build_struct_map_v2(ifb)
  assert_true(
    @verify_v2.classify_region_v2(ifb, im, 0, 3) ==
    @verify_v2.RegionClassV2::BlockRegion,
  )
}

///|
test "verify_v2 TCB: NaN elision site audit" {
  let m0 = [
    @verify_v2.a_op(0x43),
    @verify_v2.a_op(0x43),
    @verify_v2.a_op(0x92),
    @verify_v2.a_op(0x5B),
    @verify_v2.a_op(0x1A),
    @verify_v2.a_end(),
  ]
  let ok : Array[@verify_v2.ViolationV2] = []
  @verify_v2.check_nan_elision_v2(
    m0,
    [{ instr_idx: 2, reason: "consumed_by_float_cmp", }],
    ok,
    0,
  )
  assert_eq(ok.length(), 0)
  let v1 : Array[@verify_v2.ViolationV2] = []
  @verify_v2.check_nan_elision_v2(m0, [{ instr_idx: 0, reason: "x", }], v1, 0)
  assert_eq(v1.length(), 1)
  assert_eq(v1[0].code, @verify_v2.VF_606)
  let v2 : Array[@verify_v2.ViolationV2] = []
  @verify_v2.check_nan_elision_v2(m0, [{ instr_idx: 99, reason: "x", }], v2, 0)
  assert_eq(v2[0].code, @verify_v2.VF_606)
  let mixed = [
    @verify_v2.a_op(0x44),
    @verify_v2.a_op(0x44),
    @verify_v2.a_op(0xA0),
    @verify_v2.a_op(0x5B),
    @verify_v2.a_op(0x1A),
    @verify_v2.a_end(),
  ]
  let v3 : Array[@verify_v2.ViolationV2] = []
  @verify_v2.check_nan_elision_v2(
    mixed,
    [{ instr_idx: 2, reason: "x", }],
    v3,
    0,
  )
  assert_eq(v3[0].code, @verify_v2.VF_606)
}

///|
test "verify_v2 TCB: LFS-1 rescan produces positive segments" {
  let cm = @cost.default_cost_model()
  let instrs = [
    @verify_v2.a_i32(1),
    @verify_v2.a_i32(2),
    @verify_v2.a_op(0x6A),
    @verify_v2.a_op(0x1A),
    @verify_v2.a_end(),
  ]
  let segs = @verify_v2.rescan_v2(instrs, cm, 0)
  assert_true(segs.length() > 0)
  let mut total = 0
  for s in segs {
    assert_true(s.length > 0)
    total = total + s.cost
  }
  assert_true(total > 0)
}

///|
test "verify_v2 TCB: malformed module is rejected before ABI" {
  let report = @verify_v2.verify_v2(
    b"\x00\x61",
    None,
    vt_policy_full(),
    None,
    false,
  )
  assert_true(!report.ok)
  assert_eq(report.violations[0].code, @verify_v2.VF_101)
}

///|
test "verify_v2 TCB: uninstrumented module fails ABI v2" {
  let minimal = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let report = @verify_v2.verify_v2(
    minimal,
    None,
    vt_policy_full(),
    None,
    false,
  )
  assert_true(!report.ok)
  assert_true(vt_has(report, @verify_v2.VF_101))
}

///|
test "verify_v2 TCB: GC rule table is independent and complete" {
  match @verify_v2.gc_rule_v2(0x06) {
    Some(r) => {
      assert_eq(r.subopcode, 0x06)
      assert_eq(r.source, 1)
    }
    None => fail("array.new 规则缺失")
  }
  match @verify_v2.gc_rule_v2(0x14) {
    Some(r) => assert_eq(r.source, 0)
    None => fail("ref.test 规则缺失")
  }
  assert_true(@verify_v2.gc_rule_v2(0x1F) is None)
}

///|
test "verify_v2 TCB: GC Core runs are positive" {
  let cm = @cost.default_cost_model()
  let instrs = [@verify_v2.a_i32(1), @verify_v2.a_op(0x1A), @verify_v2.a_end()]
  let runs = @verify_v2.gc_core_runs_v2(instrs, cm, 0)
  assert_true(runs.length() > 0)
  let mut sum = 0L
  for r in runs {
    assert_true(r.amount > 0L)
    sum = sum + r.amount
  }
  assert_true(sum > 0L)
}

///|
/// CV-07 回归：启用 digest 追踪时完全剥离追踪片段必须报 VF-901。
test "cv07: strip_trace_v2 rejects completely stripped trace probes" {
  let abi : @verify_v2.AbiV2 = {
    n_imp_f: 0,
    n_imp_g: 0,
    orig_def_funcs: 1,
    orig_globals: 0,
    orig_exports: 0,
    orig_types: 1,
    f_base: 1,
    need_canon: false,
    f_canon_f32: -1,
    f_canon_f64: -1,
    need_mem_guard: false,
    f_mem_guard: -1,
    tbl_indices: [],
    f_tbl_guards: [],
    f_status_reset: -1,
    f_depth_get: -1,
    f_depth_limit_set: -1,
    f_mem_cap_set: -1,
    f_tbl_cap_set: -1,
    f_dyn_grow: -1,
    f_dyn_bulk8: -1,
    f_dyn_bulk1: -1,
    f_dyn_table: -1,
    f_dyn_table_fill: -1,
    f_exhaust: -1,
    f_fuel_get: -1,
    f_fuel_set: -1,
    f_status: -1,
    f_trace_get: -1,
    f_trace_edges_get: -1,
    f_trace_reset: -1,
    g_status: -1,
    g_depth: -1,
    g_depth_max: -1,
    g_mem_cap: -1,
    g_tbl_cap: -1,
    g_fuel: -1,
    g_trace_hash: 0,
    g_trace_edges: 1,
  }
  let flags = @verify_v2.policy_flags(vt_policy_full())
  let vs : Array[@verify_v2.ViolationV2] = []
  let stripped = [
    @verify_v2.a_i32(1),
    @verify_v2.a_op(0x1A),
    @verify_v2.a_end(),
  ]
  let _ = @verify_v2.strip_trace_v2(stripped, abi, flags, vs, 0)
  let mut saw_901 = false
  for v in vs {
    if v.code == @verify_v2.VF_901 {
      saw_901 = true
    }
  }
  assert_true(saw_901)
}

///|
/// CV-03 回归：stack_depth 提交权重 commit_weight=0 时必须被 VF-605 拒绝。
test "cv03: check_leaf_stack_v2 rejects forged commit_weight zero" {
  let abi : @verify_v2.AbiV2 = {
    n_imp_f: 0,
    n_imp_g: 0,
    orig_def_funcs: 1,
    orig_globals: 0,
    orig_exports: 0,
    orig_types: 1,
    f_base: 1,
    need_canon: false,
    f_canon_f32: -1,
    f_canon_f64: -1,
    need_mem_guard: false,
    f_mem_guard: -1,
    tbl_indices: [],
    f_tbl_guards: [],
    f_status_reset: -1,
    f_depth_get: -1,
    f_depth_limit_set: -1,
    f_mem_cap_set: -1,
    f_tbl_cap_set: -1,
    f_dyn_grow: -1,
    f_dyn_bulk8: -1,
    f_dyn_bulk1: -1,
    f_dyn_table: -1,
    f_dyn_table_fill: -1,
    f_exhaust: -1,
    f_fuel_get: -1,
    f_fuel_set: -1,
    f_status: -1,
    f_trace_get: -1,
    f_trace_edges_get: -1,
    f_trace_reset: -1,
    g_status: 0,
    g_depth: 1,
    g_depth_max: 2,
    g_mem_cap: -1,
    g_tbl_cap: -1,
    g_fuel: -1,
    g_trace_hash: -1,
    g_trace_edges: -1,
  }
  let minimal = b"\x00\x61\x73\x6d\x01\x00\x00\x00\x01\x04\x01\x60\x00\x00\x03\x02\x01\x00\x0a\x04\x01\x02\x00\x0b"
  let body : @wasm.FuncBody = { locals: [], instrs: [@verify_v2.a_end()], }
  let policy : @cost.PolicyIdentity = {
    ..vt_policy_full(),
    opt: None,
    trace: None,
    fuel: None,
    memory_quota: None,
    table_quota: None,
    determinism: None,
    capability: None,
  }
  let flags = @verify_v2.policy_flags(policy)
  let witness : @cert.OptWitness = {
    schema_version: @cert.OPT_WITNESS_SCHEMA_VERSION,
    max_coalesce_slack: 0L,
    functions: [
      {
        func_index: 0,
        elided_leaf_stack: false,
        leaf_callee_margin: 0,
        coalesced_regions: [],
        elided_nan_sites: [],
      },
    ],
  }
  let info : @verify_v2.StackInfoV2 = {
    commit_weight: 0,
    check_weight: 1,
    wrapper_start: 14,
    wrapper_end: 15,
  }
  let vs : Array[@verify_v2.ViolationV2] = []
  @verify_v2.check_leaf_stack_v2(
    [body],
    abi,
    minimal,
    witness,
    flags,
    [Some(info)],
    policy,
    vs,
  )
  let mut saw_605 = false
  for v in vs {
    if v.code == @verify_v2.VF_605 {
      saw_605 = true
    }
  }
  assert_true(saw_605)
}

///|
/// TR-07 回归：region_minmax_v2 对 br_on_null (0xD5) / br_on_non_null (0xD6) 与
/// unreachable (0x00) 的 min/max 口径必须与 @cfg 一致（保留条件出口与 trap 出口）。
test "tr07: region_minmax_v2 tracks 0xD5/0xD6 conditional exits and 0x00 trap exit" {
  let cm = @cost.default_cost_model()
  let br_null : @wasm.Instr = {
    opcode: 0xD5,
    name: "br_on_null",
    imm: @wasm.Imm::Idx(0),
    offset: -1,
  }
  let br_non_null : @wasm.Instr = {
    opcode: 0xD6,
    name: "br_on_non_null",
    imm: @wasm.Imm::Idx(0),
    offset: -1,
  }
  let blk_void : @wasm.Instr = {
    opcode: 0x02,
    name: "block",
    imm: @wasm.Imm::BlockType(b'\x40'),
    offset: -1,
  }
  let blk_ref : @wasm.Instr = {
    opcode: 0x02,
    name: "block",
    imm: @wasm.Imm::BlockType(b'\x70'),
    offset: -1,
  }
  let ref_null : @wasm.Instr = {
    opcode: 0xD0,
    name: "ref.null",
    imm: @wasm.Imm::RefType(b'\x70'),
    offset: -1,
  }
  // block; ref.null funcref; br_on_null 0; drop; end; end
  let m3_null = [
    blk_void,
    ref_null,
    br_null,
    @verify_v2.a_op(0x1A),
    @verify_v2.a_end(),
    @verify_v2.a_end(),
  ]
  let sm_null = @verify_v2.build_struct_map_v2(m3_null)
  let (mn1, mx1, ok1) = @verify_v2.region_minmax_v2(
    m3_null,
    sm_null,
    cm,
    0,
    0,
    5,
    @verify_v2.RegionClassV2::BlockRegion,
  )
  assert_true(ok1)
  assert_true(mn1 < mx1)
  let c_null = @verify_v2.segment_cost_v2(cm, 0, ref_null).to_int64()
  let c_d5 = @verify_v2.segment_cost_v2(cm, 0, br_null).to_int64()
  let c_drop = @verify_v2.segment_cost_v2(cm, 0, @verify_v2.a_op(0x1A)).to_int64()
  let c_end = @verify_v2.segment_cost_v2(cm, 0, @verify_v2.a_end()).to_int64()
  let c_blk = @verify_v2.segment_cost_v2(cm, 0, blk_void).to_int64()
  assert_eq(mn1, c_blk + c_null + c_d5 + c_end)
  assert_eq(mx1, c_blk + c_null + c_d5 + c_drop + c_end)
  // block funcref; ref.null funcref; br_on_non_null 0; ref.null funcref; end; drop; end
  let m3_non_null = [
    blk_ref,
    ref_null,
    br_non_null,
    ref_null,
    @verify_v2.a_end(),
    @verify_v2.a_op(0x1A),
    @verify_v2.a_end(),
  ]
  let sm_non_null = @verify_v2.build_struct_map_v2(m3_non_null)
  let (mn2, mx2, ok2) = @verify_v2.region_minmax_v2(
    m3_non_null,
    sm_non_null,
    cm,
    0,
    0,
    5,
    @verify_v2.RegionClassV2::BlockRegion,
  )
  assert_true(ok2)
  let c_d6 = @verify_v2.segment_cost_v2(cm, 0, br_non_null).to_int64()
  assert_eq(mn2, c_blk + c_null + c_d6 + c_end)
  assert_eq(mx2, c_blk + c_null + c_d6 + c_null + c_end)
  // 嵌套 block 内含 unreachable：不应落入外层块尾的 drop
  let m3_unreach = [
    blk_void,
    blk_void,
    @verify_v2.a_op(0x00),
    @verify_v2.a_end(),
    @verify_v2.a_op(0x1A),
    @verify_v2.a_end(),
    @verify_v2.a_end(),
  ]
  let sm_unreach = @verify_v2.build_struct_map_v2(m3_unreach)
  let (mn3, mx3, ok3) = @verify_v2.region_minmax_v2(
    m3_unreach,
    sm_unreach,
    cm,
    0,
    0,
    6,
    @verify_v2.RegionClassV2::BlockRegion,
  )
  assert_true(ok3)
  let c_trap = @verify_v2.segment_cost_v2(cm, 0, @verify_v2.a_op(0x00)).to_int64()
  assert_eq(mn3, c_blk + c_blk + c_trap + c_end)
  assert_eq(mx3, c_blk + c_blk + c_trap + c_end)
}

///|
/// CM-14.1 回归：mem_guard_v2 与 tbl_guard_v2 必须在配额检查（memory.size / table.size）前调用动态计费辅助。
test "cm14_1: mem_guard_v2 and tbl_guard_v2 charge before quota check" {
  let mg = @verify_v2.mem_guard_v2(
    0,
    1,
    @cost.QuotaExceedAction::ReturnNegOne,
    7,
  )
  assert_eq(mg.instrs[0].opcode, 0x20)
  assert_eq(mg.instrs[1].opcode, 0x10)
  assert_true(
    match mg.instrs[1].imm {
      @wasm.Imm::Idx(i) => i == 7
      _ => false
    },
  )
  assert_eq(mg.instrs[2].opcode, 0x1A)
  assert_eq(mg.instrs[3].opcode, 0x3F)
  // 旧模板位置（memory.grow 之前）不得再有 call dyn_grow
  let mut call_count = 0
  for ins in mg.instrs {
    if ins.opcode == 0x10 {
      call_count = call_count + 1
    }
  }
  assert_eq(call_count, 1)
  let tg = @verify_v2.tbl_guard_v2(
    0,
    0,
    1,
    @cost.QuotaExceedAction::ReturnNegOne,
    8,
  )
  assert_eq(tg.instrs[0].opcode, 0x10)
  assert_true(
    match tg.instrs[0].imm {
      @wasm.Imm::Idx(i) => i == 8
      _ => false
    },
  )
  assert_eq(tg.instrs[1].opcode, 0xFC10)
  let mut tbl_calls = 0
  for ins in tg.instrs {
    if ins.opcode == 0x10 {
      tbl_calls = tbl_calls + 1
    }
  }
  assert_eq(tbl_calls, 1)
}

///|
/// ER-01 / TR-05 回归：dyn_table_fill_v2 模板使用 TABLE_FILL_PER_ELEMENT 并返回 local.get 0。
test "tr05: dyn_table_fill_v2 template uses shared per-element constant" {
  let body = @verify_v2.dyn_table_fill_v2(2, 9)
  assert_eq(body.locals.length(), 0)
  assert_eq(body.instrs.length(), 15)
  assert_eq(body.instrs[0].opcode, 0x23)
  assert_eq(body.instrs[1].opcode, 0x20)
  assert_eq(body.instrs[2].opcode, 0xAD)
  assert_true(
    match body.instrs[3].imm {
      @wasm.Imm::I64(v) => v == @cost.TABLE_FILL_PER_ELEMENT.to_int64()
      _ => false
    },
  )
  assert_eq(body.instrs[4].opcode, 0x7E)
  assert_eq(body.instrs[5].opcode, 0x7D)
  assert_eq(body.instrs[13].opcode, 0x20)
  assert_eq(body.instrs[14].opcode, 0x0B)
}
