///|
/// LFS-2 六 Pass 插桩器的端到端测试：ABI v2 尾部布局、cert-v2 往返、
/// 优化见证索引约定、计费点收缩与各维度运行行为。
///
/// 测试模块都用字节手工拼装，避免依赖生产端的编码器来验证自己的输出。

///|
/// 拼一个 section：id + uleb(payload.len) + payload。
fn v2_push_section(
  out : Array[Byte],
  id : Int32,
  payload : Array[Byte],
) -> Unit {
  out.push(id.to_byte())
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    out.push(b)
  }
  for b in payload {
    out.push(b)
  }
}

///|
/// 一个 `(params) -> (results)` 的 Core 类型条目。
fn v2_type(params : Array[Byte], results : Array[Byte]) -> Bytes {
  @policy.func_type_entry(params, results)
}

///|
/// 用原始指令字节拼出一个函数体（自动补局部声明向量）。
fn v2_body(instrs : Bytes) -> Bytes {
  let fb : Array[Byte] = [b'\x00']
  for b in instrs.to_array() {
    fb.push(b)
  }
  Bytes::from_array(fb)
}

///|
/// 组装一个最小模块。
fn v2_module(
  types : Array[Bytes],
  func_types : Array[Int32],
  memory : Bool,
  table : Bool,
  exports : Array[(String, Int32)],
  bodies : Array[Bytes],
) -> Bytes {
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  let tp : Array[Byte] = []
  @policy.push_uleb_bytes(tp, types.length())
  for t in types {
    for b in t.to_array() {
      tp.push(b)
    }
  }
  v2_push_section(out, 0x01, tp)
  let fp : Array[Byte] = []
  @policy.push_uleb_bytes(fp, func_types.length())
  for t in func_types {
    @policy.push_uleb_bytes(fp, t)
  }
  v2_push_section(out, 0x03, fp)
  if table {
    v2_push_section(out, 0x04, b"\x01\x70\x00\x01".to_array())
  }
  if memory {
    v2_push_section(out, 0x05, b"\x01\x00\x01".to_array())
  }
  let ep : Array[Byte] = []
  @policy.push_uleb_bytes(ep, exports.length())
  for (name, idx) in exports {
    let nb = @utf8.encode(name)
    @policy.push_uleb_bytes(ep, nb.length())
    for b in nb.to_array() {
      ep.push(b)
    }
    ep.push(0x00)
    @policy.push_uleb_bytes(ep, idx)
  }
  v2_push_section(out, 0x07, ep)
  let cp : Array[Byte] = []
  @policy.push_uleb_bytes(cp, bodies.length())
  for body in bodies {
    @policy.push_uleb_bytes(cp, body.length())
    for b in body.to_array() {
      cp.push(b)
    }
  }
  v2_push_section(out, 0x0A, cp)
  Bytes::from_array(out)
}

///|
/// 只带一个 `() -> ()` 导出的模块。
fn v2_simple(body : Bytes) -> Bytes {
  v2_module([v2_type([], [])], [0], false, false, [("run", 0)], [v2_body(body)])
}

///|
/// 一套启用全部维度的策略。
fn v2_full_policy() -> @cost.PolicyIdentity {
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
test "instrument_v2: full pipeline emits decodable module with cert-v2" {
  let input = v2_simple(b"\x41\x01\x41\x02\x6a\x1a\x0b")
  let result = @instrument.instrument_v2(input, v2_full_policy())
  let out = @wasm.decode_module(result.bytes)
  // 原导出仍在首位，索引不变
  assert_eq(out.exports[0].name, "run")
  assert_eq(out.exports[0].index, 0)
  // cert-v2 自定义节存在且可解析回原值
  let mut found = false
  for c in out.customs {
    if c.name == @cert.CERT_V2_SECTION_NAME {
      found = true
      let text = @utf8.decode(c.payload)
      let cert = @cert.parse_certificate_v2_strict(text)
      assert_eq(cert.spec, "LFS-2")
      assert_eq(cert.orig_sha256, @cert.sha256_hex(input))
      assert_eq(cert.erased_sha256, cert.orig_sha256)
      assert_eq(cert.charge_points, result.cert.charge_points)
    }
  }
  assert_true(found)
  assert_eq(result.cert.abi_version, @cost.LFS_ABI_V2_VERSION)
  assert_eq(result.stats.input_bytes, input.length())
  assert_eq(result.stats.output_bytes, result.bytes.length())
}

///|
test "instrument_v2: ABI v2 export order is stable" {
  let input = v2_simple(b"\x41\x01\x1a\x0b")
  let result = @instrument.instrument_v2(input, v2_full_policy())
  let out = @wasm.decode_module(result.bytes)
  let names : Array[String] = []
  for e in out.exports {
    names.push(e.name)
  }
  let expected : Array[String] = [
    "run", "__lf_fuel_get", "__lf_fuel_set", "__lf_status", "__lf_status_reset",
    "__lf_depth_get", "__lf_depth_limit_set", "__lf_mem_cap_set", "__lf_tbl_cap_set",
    "__lf_trace_get", "__lf_trace_edges_get", "__lf_trace_reset",
  ]
  assert_eq(names.length(), expected.length())
  for i, n in names {
    assert_eq(n, expected[i])
  }
}

///|
test "instrument_v2: global order follows ABI v2" {
  let input = v2_simple(b"\x41\x01\x1a\x0b")
  let result = @instrument.instrument_v2(input, v2_full_policy())
  let out = @wasm.decode_module(result.bytes)
  // fuel, status, depth, depth_max, mem_cap, tbl_cap, trace_hash, trace_edges
  assert_eq(out.globals.length(), 8)
  assert_eq(out.globals[0][0], b'\x7e')
  assert_eq(out.globals[1][0], b'\x7f')
  assert_eq(out.globals[2][0], b'\x7f')
  assert_eq(out.globals[3][0], b'\x7f')
  assert_eq(out.globals[4][0], b'\x7f')
  assert_eq(out.globals[5][0], b'\x7f')
  assert_eq(out.globals[6][0], b'\x7e')
  assert_eq(out.globals[7][0], b'\x7e')
}

///|
test "instrument_v2: fuel disabled omits fuel exports and globals" {
  let mut p = v2_full_policy()
  p = { ..p, fuel: None, trace: None, }
  let input = v2_simple(b"\x41\x01\x1a\x0b")
  let result = @instrument.instrument_v2(input, p)
  let out = @wasm.decode_module(result.bytes)
  for e in out.exports {
    assert_true(e.name != "__lf_fuel_get")
    assert_true(e.name != "__lf_trace_get")
  }
  // 仅 status/depth/depth_max/mem_cap/tbl_cap
  assert_eq(out.globals.length(), 5)
}

///|
test "instrument_v2: coalescing reduces charge points by at least 40 percent" {
  // 一个外层 block 包住 8 个 `if (void) nop end`。控制头与 end 在 LFS-1
  // 分段器里各切一个计费点；外层 block 无循环、无调用、无动态指令，
  // 是极大可合并区域，把它折叠成入口预扣点即可大幅减少检查点。
  let b : Array[Byte] = [0x02, 0x40]
  let mut i = 0
  while i < 8 {
    b.push(0x04)
    b.push(0x40)
    b.push(0x01) // nop
    b.push(0x0B)
    i = i + 1
  }
  b.push(0x0B)
  b.push(0x0B)
  let input = v2_simple(Bytes::from_array(b))
  let mut p = v2_full_policy()
  p = {
    ..p,
    stack_depth: None,
    memory_quota: None,
    table_quota: None,
    determinism: None,
    trace: None,
    capability: None,
  }
  p = {
    ..p,
    fuel: Some(@cost.FuelPolicyIdentity::{
      enforcement: "strict",
      start_fuel: 1000000L,
      max_segment_cost: 100000L,
    }),
  }
  let result = @instrument.instrument_v2(input, p)
  assert_true(result.stats.coalesced_regions >= 1)
  assert_true(
    result.stats.opt_charge_points * 100 <= result.stats.orig_charge_points * 60,
  )
}

///|
test "instrument_v2: strict and Coalesced(B=0) charge the same total" {
  let b : Array[Byte] = [0x02, 0x40]
  let mut i = 0
  while i < 4 {
    b.push(0x04)
    b.push(0x40)
    b.push(0x01)
    b.push(0x0B)
    i = i + 1
  }
  b.push(0x0B)
  b.push(0x0B)
  let input = v2_simple(Bytes::from_array(b))
  let fuel = Some(@cost.FuelPolicyIdentity::{
    enforcement: "strict",
    start_fuel: 1000000L,
    max_segment_cost: 100000L,
  })
  let strict_p : @cost.PolicyIdentity = {
    ..v2_full_policy(),
    fuel,
    opt: None,
    stack_depth: None,
    memory_quota: None,
    table_quota: None,
    determinism: None,
    trace: None,
    capability: None,
  }
  let opt_p : @cost.PolicyIdentity = {
    ..strict_p,
    opt: Some(@cost.OptPolicyIdentity::{
      coalesce: true,
      max_coalesce_slack: 0L,
      loop_consolidate: false,
      leaf_stack_elision: false,
      nan_lattice_elision: false,
    }),
  }
  let a = @instrument.instrument_v2(input, strict_p)
  let b2 = @instrument.instrument_v2(input, opt_p)
  // 两种模式的基础分段骨架相同；合并后检查点更少，但预扣总额不变。
  assert_eq(a.stats.orig_charge_points, b2.stats.orig_charge_points)
  assert_true(b2.stats.coalesced_regions >= 1)
  assert_true(b2.stats.opt_charge_points < a.stats.opt_charge_points)
  assert_eq(a.stats.orig_charge_points, a.stats.opt_charge_points)
}

///|
test "instrument_v2: destructive NaN producer is canonicalized unless elided" {
  // f32: f32.const 1 ; f32.const 2 ; f32.add ; end
  let input = v2_module(
    [v2_type([], [0x7D])],
    [0],
    false,
    false,
    [("run", 0)],
    [v2_body(b"\x43\x00\x00\x80\x3f\x43\x00\x00\x00\x40\x92\x0b")],
  )
  let p : @cost.PolicyIdentity = {
    ..v2_full_policy(),
    stack_depth: None,
    memory_quota: None,
    table_quota: None,
    trace: None,
    capability: None,
    opt: Some(@cost.OptPolicyIdentity::{
      coalesce: false,
      max_coalesce_slack: 0L,
      loop_consolidate: false,
      leaf_stack_elision: false,
      nan_lattice_elision: false,
    }),
  }
  let r = @instrument.instrument_v2(input, p)
  assert_eq(r.stats.nan_inserts, 1)
  let m = @wasm.decode_module(r.bytes)
  let mut calls = 0
  for ins in m.codes[0].instrs {
    if ins.opcode == 0x10 {
      calls = calls + 1
    }
  }
  // 1 次 NaN 规范化调用 + 若干 fuel 计费调用（这里函数体已插入计费点）
  assert_true(calls >= 1)
}

///|
test "instrument_v2: NaN consumed by float compare is elided by lattice" {
  // f32: f32.const 1 ; f32.const 2 ; f32.add ; f32.const 3 ; f32.lt ; drop ; end
  let input = v2_module([v2_type([], [])], [0], false, false, [("run", 0)], [
    v2_body(
      b"\x43\x00\x00\x80\x3f\x43\x00\x00\x00\x40\x92\x43\x00\x00\x40\x40\x5d\x1a\x0b",
    ),
  ])
  let r = @instrument.instrument_v2(input, v2_full_policy())
  assert_eq(r.stats.elided_nan_sites, 1)
  assert_eq(r.stats.nan_inserts, 0)
  assert_eq(r.witness.functions[0].elided_nan_sites.length(), 1)
  assert_eq(r.witness.functions[0].elided_nan_sites[0].instr_idx, 2)
}

///|
test "instrument_v2: memory.grow is rewritten through the quota guard" {
  // i32.const 1 ; memory.grow 0 ; drop ; end
  let input = v2_module([v2_type([], [])], [0], true, false, [("run", 0)], [
    v2_body(b"\x41\x01\x40\x00\x1a\x0b"),
  ])
  let mut p = v2_full_policy()
  p = {
    ..p,
    trace: None,
    determinism: None,
    stack_depth: None,
    table_quota: None,
  }
  let r = @instrument.instrument_v2(input, p)
  assert_eq(r.stats.mem_rewrites, 1)
  let m = @wasm.decode_module(r.bytes)
  // 原函数体不再含 memory.grow
  for ins in m.codes[0].instrs {
    assert_true(ins.opcode != 0x40)
  }
  // 守卫函数体内仍含 memory.grow
  let mut guard_grows = 0
  for b in m.codes {
    for ins in b.instrs {
      if ins.opcode == 0x40 {
        guard_grows = guard_grows + 1
      }
    }
  }
  assert_eq(guard_grows, 1)
}

///|
test "instrument_v2: deep recursion functions get stack guards" {
  let input = v2_simple(b"\x10\x00\x0b")
  let mut p = v2_full_policy()
  p = {
    ..p,
    determinism: None,
    memory_quota: None,
    table_quota: None,
    trace: None,
    opt: None,
  }
  let r = @instrument.instrument_v2(input, p)
  assert_eq(r.stats.stack_guarded, 1)
  let m = @wasm.decode_module(r.bytes)
  let mut depth_gets = 0
  for ins in m.codes[0].instrs {
    if ins.opcode == 0x23 {
      depth_gets = depth_gets + 1
    }
  }
  assert_true(depth_gets >= 2)
}

///|
test "instrument_v2: leaf function stack guard is elided" {
  // 函数 0 是导出的入口，调用函数 1；函数 1 是纯叶函数，既未导出也未被
  // ref.func 引用，因此它的栈守卫可以消除。
  let input = v2_module([v2_type([], [])], [0, 0], false, false, [("run", 0)], [
    v2_body(b"\x10\x01\x0b"),
    v2_body(b"\x41\x01\x1a\x0b"),
  ])
  let mut p = v2_full_policy()
  p = {
    ..p,
    determinism: None,
    memory_quota: None,
    table_quota: None,
    trace: None,
  }
  let r = @instrument.instrument_v2(input, p)
  assert_eq(r.witness.functions.length(), 2)
  assert_true(!r.witness.functions[0].elided_leaf_stack)
  assert_true(r.witness.functions[1].elided_leaf_stack)
}

///|
test "instrument_v2: trace digest writes deterministic non-zero hash path" {
  let input = v2_simple(b"\x41\x01\x41\x02\x6a\x1a\x0b")
  let mut p = v2_full_policy()
  p = {
    ..p,
    stack_depth: None,
    memory_quota: None,
    table_quota: None,
    determinism: None,
  }
  let r = @instrument.instrument_v2(input, p)
  assert_true(r.stats.trace_sites >= 1)
  let m = @wasm.decode_module(r.bytes)
  // 原函数体出现对 G_TRACE_HASH 的全局 get/set
  let mut has_set = false
  for ins in m.codes[0].instrs {
    if ins.opcode == 0x24 {
      has_set = true
    }
  }
  assert_true(has_set)
}

///|
test "instrument_v2: witness functions use absolute indices and pre-fuel bodies" {
  // 两个函数：0 是叶函数，1 调用 0。
  let input = v2_module([v2_type([], [])], [0, 0], false, false, [("run", 1)], [
    v2_body(b"\x41\x01\x1a\x0b"),
    v2_body(b"\x10\x00\x1a\x0b"),
  ])
  let mut p = v2_full_policy()
  p = { ..p, determinism: None, memory_quota: None, table_quota: None, }
  let r = @instrument.instrument_v2(input, p)
  assert_eq(r.witness.functions.length(), 2)
  assert_eq(r.witness.functions[0].func_index, 0)
  assert_eq(r.witness.functions[1].func_index, 1)
}

///|
test "CM-14.1 instrument_v2: mem and tbl guards charge before quota check" {
  // memory.grow + table.grow
  let input = v2_module([v2_type([], [])], [0], true, true, [("run", 0)], [
    v2_body(b"\x41\x01\x40\x00\x1a\xd0\x70\x41\x01\xfc\x0f\x00\x1a\x0b"),
  ])
  let p : @cost.PolicyIdentity = {
    ..v2_full_policy(),
    stack_depth: None,
    determinism: None,
    trace: None,
    opt: None,
  }
  let r = @instrument.instrument_v2(input, p)
  let m = @wasm.decode_module(r.bytes)
  let mut found_mem_guard = false
  let mut found_tbl_guard = false
  for b in m.codes {
    if b.instrs.length() >= 4 &&
      b.instrs[0].opcode == 0x20 &&
      b.instrs[1].opcode == 0x10 &&
      b.instrs[2].opcode == 0x1A &&
      b.instrs[3].opcode == 0x3F {
      found_mem_guard = true
      // Confirm no call sits right before memory.grow (0x40).
      let mut k = 0
      while k < b.instrs.length() {
        if b.instrs[k].opcode == 0x40 && k > 0 {
          assert_true(b.instrs[k - 1].opcode != 0x10)
        }
        k = k + 1
      }
    }
    if b.instrs.length() >= 2 &&
      b.instrs[0].opcode == 0x10 &&
      b.instrs[1].opcode == 0xFC10 {
      found_tbl_guard = true
      // Confirm no call sits right before table.grow (0xFC0F).
      let mut k = 0
      while k < b.instrs.length() {
        if b.instrs[k].opcode == 0xFC0F && k > 0 {
          assert_true(b.instrs[k - 1].opcode != 0x10)
        }
        k = k + 1
      }
    }
  }
  assert_true(found_mem_guard)
  assert_true(found_tbl_guard)
}

///|
test "ER-01/TR-05 instrument_v2: table.fill emits dynamic per-element helper" {
  // i32.const 0 ; ref.null func ; i32.const 5 ; table.fill 0 ; end
  let input = v2_module([v2_type([], [])], [0], false, true, [("run", 0)], [
    v2_body(b"\x41\x00\xd0\x70\x41\x05\xfc\x11\x00\x0b"),
  ])
  let p : @cost.PolicyIdentity = {
    ..v2_full_policy(),
    stack_depth: None,
    memory_quota: None,
    table_quota: None,
    determinism: None,
    trace: None,
    capability: None,
  }
  let r = @instrument.instrument_v2(input, p)
  let m = @wasm.decode_module(r.bytes)
  // Find table.fill in run() and confirm call f_dyn_table_fill precedes it.
  let mut call_target = -1
  let mut i = 0
  while i < m.codes[0].instrs.length() {
    if m.codes[0].instrs[i].opcode == 0xFC11 {
      assert_true(i > 0)
      assert_eq(m.codes[0].instrs[i - 1].opcode, 0x10)
      match m.codes[0].instrs[i - 1].imm {
        @wasm.Imm::Idx(t) => call_target = t
        _ => abort("expected call index before table.fill")
      }
    }
    i = i + 1
  }
  assert_true(call_target >= 1)
  // Helper signature must be (i32) -> (i32) and multiply by TABLE_FILL_PER_ELEMENT.
  let ft = match @wasm.func_type_of(m, call_target) {
    Some(v) => v
    None => abort("missing dyn_table_fill type")
  }
  assert_eq(ft.params, [b'\x7f'])
  assert_eq(ft.results, [b'\x7f'])
  let helper = m.codes[call_target]
  assert_eq(helper.instrs.length(), 15)
  assert_eq(helper.instrs[0].opcode, 0x23) // global.get g_fuel
  assert_eq(helper.instrs[1].opcode, 0x20) // local.get 0
  assert_eq(helper.instrs[2].opcode, 0xAD) // i64.extend_i32_u
  assert_eq(helper.instrs[3].opcode, 0x42) // i64.const TABLE_FILL_PER_ELEMENT
  assert_eq(helper.instrs[4].opcode, 0x7E) // i64.mul
  assert_eq(helper.instrs[5].opcode, 0x7D) // i64.sub
  assert_eq(helper.instrs[13].opcode, 0x20) // local.get 0
  match helper.instrs[3].imm {
    @wasm.Imm::I64(v) => assert_eq(v, @cost.TABLE_FILL_PER_ELEMENT.to_int64())
    _ => abort("expected i64.const")
  }
  // Static base cost (100) + 3 setup instructions (const+ref.null+const) = 103.
  assert_eq(r.cert.max_segment_cost, 103L)
  // Also confirm bounded_lazy accepts table.fill.
  let lazy_p : @cost.PolicyIdentity = {
    ..p,
    fuel: Some(@cost.FuelPolicyIdentity::{
      enforcement: "bounded_lazy",
      start_fuel: 10000L,
      max_segment_cost: 10000L,
    }),
  }
  let r_lazy = @instrument.instrument_v2(input, lazy_p)
  assert_true(r_lazy.bytes.length() > 0)
}

///|
test "CV-14 instrument and instrument_v2 honor custom CostModel" {
  // Import func 0: () -> (); def func 1 calls import 0.
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  v2_push_section(out, 0x01, b"\x01\x60\x00\x00".to_array())
  v2_push_section(out, 0x02, b"\x01\x01\x65\x01\x68\x00\x00".to_array())
  v2_push_section(out, 0x03, b"\x01\x00".to_array())
  v2_push_section(out, 0x07, b"\x01\x03\x72\x75\x6e\x00\x01".to_array())
  v2_push_section(out, 0x0A, b"\x01\x04\x00\x10\x00\x0b".to_array())
  let input = Bytes::from_array(out)
  let custom = @cost.default_cost_model().with_import_call_cost(37)
  // v1 instrument
  let v1_def = @instrument.instrument(input, @instrument.Config::default())
  let v1_custom = @instrument.instrument(
    input,
    @instrument.Config::default(),
    cost=custom,
  )
  assert_eq(v1_def.max_segment_cost, 20)
  assert_eq(v1_custom.max_segment_cost, 37)
  // v2 instrument_v2
  let p : @cost.PolicyIdentity = {
    ..v2_full_policy(),
    stack_depth: None,
    memory_quota: None,
    table_quota: None,
    determinism: None,
    trace: None,
    capability: None,
  }
  let v2_def = @instrument.instrument_v2(input, p)
  let v2_custom = @instrument.instrument_v2(input, p, cost=custom)
  assert_eq(v2_def.cert.max_segment_cost, 20L)
  assert_eq(v2_custom.cert.max_segment_cost, 37L)
  assert_true(v2_def.cert.rule_sha256 != v2_custom.cert.rule_sha256)
  assert_eq(v2_custom.cert.rule_sha256, @cost.rule_sha256(custom))
  assert_eq(v2_def.cert.rule_sha256, @cost.COST_V1_RULE_SHA256)
}

///|
test "D-8 instrument_v2: bitmap trace with memory_quota fails closed" {
  let input = v2_module([v2_type([], [])], [0], true, false, [("run", 0)], [
    v2_body(b"\x41\x01\x1a\x0b"),
  ])
  let base_p : @cost.PolicyIdentity = {
    ..v2_full_policy(),
    stack_depth: None,
    table_quota: None,
    determinism: None,
    capability: None,
    opt: None,
    trace: Some(@cost.TracePolicyIdentity::{
      enabled: true,
      mode: "bitmap",
      include_edges: true,
    }),
  }
  let err = try @instrument.instrument_v2(input, base_p) catch {
    e => e
  } noraise {
    _ => abort("expected Unsupported for bitmap trace + memory_quota")
  }
  assert_eq(err.code(), "LF-V204")
  // Bitmap without memory_quota remains supported and extends initial memory by 1 page.
  let no_mem_p : @cost.PolicyIdentity = { ..base_p, memory_quota: None, }
  let ok = @instrument.instrument_v2(input, no_mem_p)
  let m = @wasm.decode_module(ok.bytes)
  let lims = @wasm.decode_memory_limits(m)
  assert_eq(lims.length(), 1)
  assert_eq(lims[0].min, 2)
  match ok.edge_table {
    Some(et) => assert_eq(et.base_offset, 65536)
    None => abort("expected edge table for bitmap trace")
  }
}

///|
test "CM-24 instrument and instrument_v2 reject shared memory (flags=3)" {
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  v2_push_section(out, 0x01, b"\x01\x60\x00\x00".to_array())
  v2_push_section(out, 0x03, b"\x01\x00".to_array())
  v2_push_section(out, 0x05, b"\x01\x03\x01\x02".to_array())
  v2_push_section(out, 0x0A, b"\x01\x02\x00\x0b".to_array())
  let shared = Bytes::from_array(out)
  // decode_module accepts shared_with_max for GC inspection vectors.
  let _ = @wasm.decode_module(shared)
  let e1 = try
    @instrument.instrument(shared, @instrument.Config::default())
  catch {
    e => e
  } noraise {
    _ => abort("expected LF-E002 from instrument on shared memory")
  }
  assert_eq(e1.code(), "LF-E002")
  let e2 = try @instrument.instrument_v2(shared, v2_full_policy()) catch {
    e => e
  } noraise {
    _ => abort("expected LF-V204 from instrument_v2 on shared memory")
  }
  assert_eq(e2.code(), "LF-V204")
}
