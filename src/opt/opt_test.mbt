///|
/// `src/opt` 四个证明携带优化 Pass 的单元测试。
///
/// 所有指令数组直接构造，不经过编码器，这样测试验证的是规划器本身，
/// 而不是它与字节编码器的一致性问题。

///|
/// 构造一条无立即数指令。
fn o_op(opcode : Int32) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm: @wasm.Imm::None, offset: -1, }
}

///|
/// 构造一条带索引立即数的指令。
fn o_idx(opcode : Int32, v : Int32) -> @wasm.Instr {
  {
    opcode,
    name: @wasm.opcode_name(opcode),
    imm: @wasm.Imm::Idx(v),
    offset: -1,
  }
}

///|
/// 构造一条 `i32.const`。
fn o_i32(v : Int32) -> @wasm.Instr {
  { opcode: 0x41, name: "i32.const", imm: @wasm.Imm::I32(v), offset: -1, }
}

///|
/// 构造一条 `block` / `loop` / `if` 的头。
fn o_head(opcode : Int32) -> @wasm.Instr {
  {
    opcode,
    name: @wasm.opcode_name(opcode),
    imm: @wasm.Imm::BlockType(b'\x40'),
    offset: -1,
  }
}

///|
/// 默认成本函数。
fn o_cost() -> (@wasm.Instr) -> Int64 {
  @opt.make_cost_fn(@cost.default_cost_model(), 0)
}

///|
/// 构造一个区域树并填好成本。
fn o_tree(instrs : Array[@wasm.Instr]) -> @cfg.RegionTree {
  let tree = @cfg.build_region_tree(instrs)
  @cfg.compute_region_costs(tree, instrs, o_cost())
  tree
}

///|
test "coalesce: symmetric if region is merged with the header included" {
  // 0 if void
  // 1   i32.const 1
  // 2   drop
  // 3 else
  // 4   i32.const 2
  // 5   drop
  // 6 end
  // 7 end (function)
  let instrs : Array[@wasm.Instr] = [
    o_head(0x04),
    o_i32(1),
    o_op(0x1A),
    o_op(0x05),
    o_i32(2),
    o_op(0x1A),
    o_op(0x0B),
    o_op(0x0B),
  ]
  let tree = o_tree(instrs)
  let regions = @opt.plan_coalesce(tree, instrs, o_cost(), 0L, 100L, false)
  assert_eq(regions.length(), 1)
  let r = regions[0]
  // 区域覆盖 if 头到匹配 end（左闭右开）。
  assert_eq(r.start_idx, 0)
  assert_eq(r.end_idx, 7)
  // if 头成本 2 + 单分支 2 = 4；两条分支等长，松弛为 0。
  assert_eq(r.min_cost, 4L)
  assert_eq(r.max_cost, 4L)
  assert_eq(r.hoisted_cost, 4L)
}

///|
test "coalesce: asymmetric if is rejected at slack 0 and accepted at slack 2" {
  // then 分支 2，else 分支 4，if 头 2 => min 4 / max 6，松弛 2。
  let instrs : Array[@wasm.Instr] = [
    o_head(0x04),
    o_i32(1),
    o_op(0x1A),
    o_op(0x05),
    o_i32(2),
    o_op(0x1A),
    o_i32(3),
    o_op(0x1A),
    o_op(0x0B),
    o_op(0x0B),
  ]
  let tree = o_tree(instrs)
  assert_eq(
    @opt.plan_coalesce(tree, instrs, o_cost(), 0L, 100L, false).length(),
    0,
  )
  assert_eq(
    @opt.plan_coalesce(tree, instrs, o_cost(), 1L, 100L, false).length(),
    0,
  )
  let ok = @opt.plan_coalesce(tree, instrs, o_cost(), 2L, 100L, false)
  assert_eq(ok.length(), 1)
  assert_eq(ok[0].min_cost, 4L)
  assert_eq(ok[0].max_cost, 6L)
}

///|
test "coalesce: function containing a loop is rejected" {
  // 0 loop void
  // 1   i32.const 1
  // 2   drop
  // 3   br 0
  // 4 end
  // 5 end (function)
  let instrs : Array[@wasm.Instr] = [
    o_head(0x03),
    o_i32(1),
    o_op(0x1A),
    o_idx(0x0C, 0),
    o_op(0x0B),
    o_op(0x0B),
  ]
  let tree = o_tree(instrs)
  assert_eq(
    @opt.plan_coalesce(tree, instrs, o_cost(), 100L, 100L, false).length(),
    0,
  )
}

///|
test "coalesce: region with a call or dynamic op is rejected" {
  let with_call : Array[@wasm.Instr] = [
    o_head(0x02),
    o_i32(1),
    o_op(0x1A),
    o_idx(0x10, 0),
    o_op(0x0B),
    o_op(0x0B),
  ]
  let tree = o_tree(with_call)
  assert_eq(
    @opt.plan_coalesce(tree, with_call, o_cost(), 100L, 100L, false).length(),
    0,
  )
  let with_grow : Array[@wasm.Instr] = [
    o_head(0x02),
    o_i32(1),
    { opcode: 0x40, name: "memory.grow", imm: @wasm.Imm::U32(0), offset: -1, },
    o_op(0x1A),
    o_op(0x0B),
    o_op(0x0B),
  ]
  let tree2 = o_tree(with_grow)
  assert_eq(
    @opt.plan_coalesce(tree2, with_grow, o_cost(), 100L, 100L, false).length(),
    0,
  )
}

///|
test "coalesce: straight-line block saves no checkpoint and is not merged" {
  // 没有控制分裂点的 block：LFS-1 本来就只有 1 个计费点。
  let instrs : Array[@wasm.Instr] = [
    o_head(0x02),
    o_i32(1),
    o_op(0x1A),
    o_op(0x0B),
    o_op(0x0B),
  ]
  let tree = o_tree(instrs)
  assert_eq(
    @opt.plan_coalesce(tree, instrs, o_cost(), 100L, 100L, false).length(),
    0,
  )
}

///|
test "coalesce: maximal non-overlapping selection prefers the outer block" {
  // 外层 block 包两个 if；外层被选中后，两个 if 不再单独登记。
  let instrs : Array[@wasm.Instr] = [
    o_head(0x02),
    o_head(0x04),
    o_i32(1),
    o_op(0x1A),
    o_op(0x0B),
    o_head(0x04),
    o_i32(2),
    o_op(0x1A),
    o_op(0x0B),
    o_op(0x0B),
    o_op(0x0B),
  ]
  let tree = o_tree(instrs)
  let regions = @opt.plan_coalesce(tree, instrs, o_cost(), 4L, 1000L, false)
  assert_eq(regions.length(), 1)
  assert_eq(regions[0].start_idx, 0)
  assert_eq(regions[0].end_idx, 10)
}

///|
test "fuel plan: coalesced points replace base segments and keep indexing" {
  let instrs : Array[@wasm.Instr] = [
    o_head(0x04),
    o_i32(1),
    o_op(0x1A),
    o_op(0x05),
    o_i32(2),
    o_op(0x1A),
    o_op(0x0B),
    o_op(0x0B),
  ]
  let plan = @opt.plan_fuel(
    instrs,
    @cost.default_cost_model(),
    0,
    0L,
    100L,
    false,
    true,
    false,
    false,
  )
  assert_eq(plan.regions.length(), 1)
  assert_true(plan.base_charge_points > 0)
  // 合并区域的入口预扣点必须在区域起点之前。
  assert_true(plan.points.length() >= 1)
  assert_eq(plan.points[0].instr_idx, 0)
  assert_eq(plan.points[0].cost, 4L)
  assert_true(plan.points.length() < plan.base_charge_points)
}

///|
test "loop consolidate: innermost loop body is consolidated" {
  // 0 loop
  // 1   loop
  // 2     i32.const 1
  // 3     drop
  // 4     br 0
  // 5   end
  // 6   br 0
  // 7 end
  // 8 end (function)
  let instrs : Array[@wasm.Instr] = [
    o_head(0x03),
    o_head(0x03),
    o_i32(1),
    o_op(0x1A),
    o_idx(0x0C, 0),
    o_op(0x0B),
    o_idx(0x0C, 0),
    o_op(0x0B),
    o_op(0x0B),
  ]
  let tree = o_tree(instrs)
  let regions = @opt.plan_loop_regions(tree, instrs, o_cost(), 0L, 100L, false)
  assert_eq(regions.length(), 1)
  // 内层循环体 [2, 5)，不含 loop 头也不含匹配 end。
  assert_eq(regions[0].start_idx, 2)
  assert_eq(regions[0].end_idx, 5)
  assert_eq(regions[0].max_cost, 4L)
}

///|
test "loop consolidate: loop with a call or dynamic op is rejected" {
  let with_call : Array[@wasm.Instr] = [
    o_head(0x03),
    o_idx(0x10, 0),
    o_op(0x0B),
    o_op(0x0B),
  ]
  let tree = o_tree(with_call)
  assert_eq(
    @opt.plan_loop_regions(tree, with_call, o_cost(), 0L, 100L, false).length(),
    0,
  )
  let with_grow : Array[@wasm.Instr] = [
    o_head(0x03),
    { opcode: 0x40, name: "memory.grow", imm: @wasm.Imm::U32(0), offset: -1, },
    o_op(0x0B),
    o_op(0x0B),
  ]
  let tree2 = o_tree(with_grow)
  assert_eq(
    @opt.plan_loop_regions(tree2, with_grow, o_cost(), 0L, 100L, false).length(),
    0,
  )
}

///|
test "nan lattice: destructive producer consumed by same-type compare is elided" {
  // f32.add -> f32.lt：规范化结果必然被比较消耗，省略是安全的。
  let instrs : Array[@wasm.Instr] = [
    { opcode: 0x43, name: "f32.const", imm: @wasm.Imm::F32Bits(0), offset: -1, },
    { opcode: 0x43, name: "f32.const", imm: @wasm.Imm::F32Bits(0), offset: -1, },
    o_op(0x92), // f32.add
    { opcode: 0x43, name: "f32.const", imm: @wasm.Imm::F32Bits(0), offset: -1, },
    o_op(0x5D), // f32.lt
    o_op(0x1A), // drop
    o_op(0x0B),
  ]
  let sites = @opt.plan_nan_elision(instrs)
  assert_eq(sites.length(), 1)
  assert_eq(sites[0].instr_idx, 2)
  assert_eq(sites[0].reason, "consumed_by_float_cmp")
}

///|
test "nan lattice: producer flowing into an arithmetic consumer is not elided" {
  let instrs : Array[@wasm.Instr] = [
    { opcode: 0x43, name: "f32.const", imm: @wasm.Imm::F32Bits(0), offset: -1, },
    { opcode: 0x43, name: "f32.const", imm: @wasm.Imm::F32Bits(0), offset: -1, },
    o_op(0x92), // f32.add (destructive)
    o_op(0x93), // f32.sub (arithmetic consumer)
    o_op(0x1A),
    o_op(0x0B),
  ]
  assert_eq(@opt.plan_nan_elision(instrs).length(), 0)
}

///|
test "nan lattice: f32 compare does not elide an f64 producer" {
  let instrs : Array[@wasm.Instr] = [
    {
      opcode: 0x44,
      name: "f64.const",
      imm: @wasm.Imm::F64Bits(0L),
      offset: -1,
    },
    {
      opcode: 0x44,
      name: "f64.const",
      imm: @wasm.Imm::F64Bits(0L),
      offset: -1,
    },
    o_op(0xA0), // f64.add
    o_op(0x5D), // f32.lt — 类型不匹配，不能作为消耗者
    o_op(0x1A),
    o_op(0x0B),
  ]
  assert_eq(@opt.plan_nan_elision(instrs).length(), 0)
}

///|
/// 拼一个最小的两函数模块：两个 `() -> ()`，可选导出函数 0 为 `run`。
fn o_two_func_module(export_fn : Int32) -> Bytes {
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  // type: 1 个 () -> ()
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    out.push(b)
  }
  // func: 2 个 type 0
  for b in b"\x03\x03\x02\x00\x00".to_array() {
    out.push(b)
  }
  if export_fn >= 0 {
    // export "run" func export_fn
    for b in b"\x07\x07\x01\x03\x72\x75\x6e\x00".to_array() {
      out.push(b)
    }
    out.push(export_fn.to_byte())
  }
  // code: func0 = call 1 ; end ; func1 = i32.const 1 ; drop ; end
  for
    b in b"\x0a\x0c\x02\x04\x00\x10\x01\x0b\x05\x00\x41\x01\x1a\x0b".to_array() {
    out.push(b)
  }
  Bytes::from_array(out)
}

///|
test "leaf stack: unreferenced pure leaf is elided and caller gets a margin" {
  let bytes = o_two_func_module(0)
  let mod = @wasm.decode_module(bytes)
  let weights : Array[Int32] = [10, 3]
  let plan = @opt.plan_leaf_stack(mod, weights, bytes)
  // 函数 0 被导出，受保护；函数 1 是纯叶函数，可消除。
  assert_true(!plan.elided[0])
  assert_true(plan.elided[1])
  // 调用方 0 必须预留 W(1) = 3 的检查余量。
  assert_eq(plan.leaf_margins[0], 3)
  assert_eq(plan.check_weights[0], 13)
  assert_eq(plan.check_weights[1], 3)
}

///|
test "leaf stack: exported leaf is never elided" {
  let bytes = o_two_func_module(1)
  let mod = @wasm.decode_module(bytes)
  let plan = @opt.plan_leaf_stack(mod, [0, 0], bytes)
  // 函数 1 被导出，必须保留栈守卫；函数 0 含调用，本来就不是叶函数。
  assert_true(!plan.elided[1])
  assert_true(!plan.elided[0])
}

///|
test "leaf stack: identity plan keeps all guards" {
  let plan = @opt.LeafStackPlan::identity(2, [10, 3])
  assert_true(!plan.elided[0])
  assert_true(!plan.elided[1])
  assert_eq(plan.check_weights[0], 10)
  assert_eq(plan.leaf_margins[1], 0)
}

///|
/// 一份用于 witness 测试的策略：Fuel + opt + determinism。
fn o_witness_policy() -> @cost.PolicyIdentity {
  @cost.PolicyIdentity::{
    schema_version: @cost.POLICY_V1_SCHEMA_VERSION,
    fuel: Some(@cost.FuelPolicyIdentity::{
      enforcement: "strict",
      start_fuel: 1000L,
      max_segment_cost: 100L,
    }),
    memory_quota: None,
    table_quota: None,
    stack_depth: None,
    determinism: Some(@cost.DeterminismPolicy::{
      canonicalize_nan: true,
      reject_nondet_imports: false,
      reject_mutable_imported_globals: false,
      forbid_floats: false,
    }),
    capability: None,
    opt: Some(@cost.OptPolicyIdentity::{
      coalesce: true,
      max_coalesce_slack: 4L,
      loop_consolidate: true,
      leaf_stack_elision: false,
      nan_lattice_elision: true,
    }),
    trace: None,
  }
}

///|
test "witness: nan sites are indexed against the original body" {
  let orig_instrs : Array[@wasm.Instr] = [
    { opcode: 0x43, name: "f32.const", imm: @wasm.Imm::F32Bits(0), offset: -1, },
    { opcode: 0x43, name: "f32.const", imm: @wasm.Imm::F32Bits(0), offset: -1, },
    o_op(0x92), // f32.add -> 原始下标 2
    { opcode: 0x43, name: "f32.const", imm: @wasm.Imm::F32Bits(0), offset: -1, },
    o_op(0x5D),
    o_op(0x1A),
    o_op(0x0B),
  ]
  // pre-Fuel 体经过 Pass 2–4，前面多了两条指令；若 witness 误用 pre-Fuel
  // 下标，站点会落在 4 而不是 2。
  let pre_instrs : Array[@wasm.Instr] = [
    o_i32(0),
    o_op(0x1A),
    { opcode: 0x43, name: "f32.const", imm: @wasm.Imm::F32Bits(0), offset: -1, },
    { opcode: 0x43, name: "f32.const", imm: @wasm.Imm::F32Bits(0), offset: -1, },
    o_op(0x92),
    { opcode: 0x43, name: "f32.const", imm: @wasm.Imm::F32Bits(0), offset: -1, },
    o_op(0x5D),
    o_op(0x1A),
    o_op(0x0B),
  ]
  let orig : Array[@wasm.FuncBody] = [{ locals: [], instrs: orig_instrs, }]
  let pre : Array[@wasm.FuncBody] = [{ locals: [], instrs: pre_instrs, }]
  let mod : @wasm.Module = {
    types: [b"\x60\x00\x00"],
    imports: [],
    funcs: [0],
    globals: [],
    exports: [],
    start: None,
    codes: pre,
    passthrough: [],
    customs: [],
  }
  let leaf = @opt.LeafStackPlan::identity(1, [0])
  let r = @opt.plan_optimizations(
    mod,
    o_witness_policy(),
    orig,
    pre,
    [0],
    leaf,
    @cost.default_cost_model(),
  )
  assert_eq(r.per_func.length(), 1)
  assert_eq(r.per_func[0].nan_sites.length(), 1)
  assert_eq(r.per_func[0].nan_sites[0].instr_idx, 2)
  assert_eq(r.witness.functions[0].func_index, 0)
}

///|
test "witness: regulation is deterministic across runs" {
  let body : @wasm.FuncBody = {
    locals: [],
    instrs: [
      o_head(0x04),
      o_i32(1),
      o_op(0x1A),
      o_op(0x05),
      o_i32(2),
      o_op(0x1A),
      o_op(0x0B),
      o_op(0x0B),
    ],
  }
  let mod : @wasm.Module = {
    types: [b"\x60\x00\x00"],
    imports: [],
    funcs: [0],
    globals: [],
    exports: [],
    start: None,
    codes: [body],
    passthrough: [],
    customs: [],
  }
  let leaf = @opt.LeafStackPlan::identity(1, [0])
  let a = @opt.plan_optimizations(
    mod,
    o_witness_policy(),
    [body],
    [body],
    [0],
    leaf,
    @cost.default_cost_model(),
  )
  let b = @opt.plan_optimizations(
    mod,
    o_witness_policy(),
    [body],
    [body],
    [0],
    leaf,
    @cost.default_cost_model(),
  )
  assert_eq(
    @cert.encode_opt_witness(a.witness),
    @cert.encode_opt_witness(b.witness),
  )
  assert_eq(
    @cert.opt_witness_sha256(a.witness),
    @cert.opt_witness_sha256(b.witness),
  )
  assert_eq(a.witness.max_coalesce_slack, 4L)
  assert_true(a.witness.functions[0].coalesced_regions.length() >= 1)
}
