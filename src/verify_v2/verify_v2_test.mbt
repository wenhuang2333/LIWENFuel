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
  assert_eq(@verify_v2.violation_v2_name(@verify_v2.VF_101), "ABI v2 布局缺失或错误")
  assert_eq(@verify_v2.violation_v2_name(@verify_v2.VF_301), "擦除后字节与原模块不一致")
  assert_eq(@verify_v2.violation_v2_name(@verify_v2.VF_501), "memory.grow 未经配额守卫")
  assert_eq(
    @verify_v2.violation_v2_name(@verify_v2.VF_801),
    "GC 模块存在未计量动态 Core 指令",
  )
  assert_eq(@verify_v2.violation_v2_name(@verify_v2.VF_802), "GC Core 分段预扣不匹配")
  assert_eq(
    @verify_v2.violation_v2_name(@verify_v2.VF_803),
    "GC 站点预扣缺失或成本/阈值被篡改",
  )
  assert_eq(@verify_v2.violation_v2_name(@verify_v2.VF_804), "GC 擦除字节或布局被篡改")
  assert_eq(@verify_v2.violation_v2_name(@verify_v2.VF_901), "追踪片段不一致")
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
  assert_eq(@verify_v2.dyn_kind_v2_verify(0x41), -1)
}

///|
test "verify_v2 TCB: region classification" {
  let block = [@verify_v2.a_op(0x02), @verify_v2.a_op(0x01), @verify_v2.a_end()]
  let sm = @verify_v2.build_struct_map_v2(block)
  assert_true(
    @verify_v2.classify_region_v2(block, sm, 0, 3) == @verify_v2.RegionClassV2::BlockRegion,
  )
  assert_true(
    @verify_v2.classify_region_v2(block, sm, 0, 2) == @verify_v2.RegionClassV2::Invalid,
  )
  let lp = [@verify_v2.a_op(0x03), @verify_v2.a_op(0x01), @verify_v2.a_end()]
  let lm = @verify_v2.build_struct_map_v2(lp)
  assert_true(
    @verify_v2.classify_region_v2(lp, lm, 1, 2) == @verify_v2.RegionClassV2::LoopBody,
  )
  assert_true(
    @verify_v2.classify_region_v2(lp, lm, 0, 2) == @verify_v2.RegionClassV2::Invalid,
  )
  let ifb = [@verify_v2.a_op(0x04), @verify_v2.a_op(0x01), @verify_v2.a_end()]
  let im = @verify_v2.build_struct_map_v2(ifb)
  assert_true(
    @verify_v2.classify_region_v2(ifb, im, 0, 3) == @verify_v2.RegionClassV2::BlockRegion,
  )
}

///|
test "verify_v2 TCB: NaN elision site audit" {
  let m0 = [
    @verify_v2.a_op(0x43), @verify_v2.a_op(0x43), @verify_v2.a_op(0x92),
    @verify_v2.a_op(0x5B), @verify_v2.a_op(0x1A), @verify_v2.a_end(),
  ]
  let ok : Array[@verify_v2.ViolationV2] = []
  @verify_v2.check_nan_elision_v2(
    m0, [{ instr_idx: 2, reason: "consumed_by_float_cmp" }], ok, 0,
  )
  assert_eq(ok.length(), 0)
  let v1 : Array[@verify_v2.ViolationV2] = []
  @verify_v2.check_nan_elision_v2(m0, [{ instr_idx: 0, reason: "x" }], v1, 0)
  assert_eq(v1.length(), 1)
  assert_eq(v1[0].code, @verify_v2.VF_606)
  let v2 : Array[@verify_v2.ViolationV2] = []
  @verify_v2.check_nan_elision_v2(m0, [{ instr_idx: 99, reason: "x" }], v2, 0)
  assert_eq(v2[0].code, @verify_v2.VF_606)
  let mixed = [
    @verify_v2.a_op(0x44), @verify_v2.a_op(0x44), @verify_v2.a_op(0xA0),
    @verify_v2.a_op(0x5B), @verify_v2.a_op(0x1A), @verify_v2.a_end(),
  ]
  let v3 : Array[@verify_v2.ViolationV2] = []
  @verify_v2.check_nan_elision_v2(mixed, [{ instr_idx: 2, reason: "x" }], v3, 0)
  assert_eq(v3[0].code, @verify_v2.VF_606)
}

///|
test "verify_v2 TCB: LFS-1 rescan produces positive segments" {
  let cm = @cost.default_cost_model()
  let instrs = [
    @verify_v2.a_i32(1), @verify_v2.a_i32(2), @verify_v2.a_op(0x6A),
    @verify_v2.a_op(0x1A), @verify_v2.a_end(),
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
  let report = @verify_v2.verify_v2(b"\x00\x61", None, vt_policy_full(), None, false)
  assert_true(!report.ok)
  assert_eq(report.violations[0].code, @verify_v2.VF_101)
}

///|
test "verify_v2 TCB: uninstrumented module fails ABI v2" {
  let minimal = b"\x00\x61\x73\x6d\x01\x00\x00\x00"
  let report = @verify_v2.verify_v2(minimal, None, vt_policy_full(), None, false)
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
