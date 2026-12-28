///|
/// LFS-2 独立验证器的安全变异杀伤矩阵。
///
/// 每个用例先用 `instrument_v2` 生成合规模块，再对字节或见证做一处定向
/// 篡改，断言独立验证器报出对应的 VF 码。用例按维度分组：内存/表配额、
/// 栈深、NaN、优化见证、追踪。

// ---------------------------------------------------------------------------
// 变异工具
// ---------------------------------------------------------------------------

///|
fn mv_op(op : Int32) -> @wasm.Instr {
  { opcode: op, name: @wasm.opcode_name(op), imm: @wasm.Imm::None, offset: -1, }
}

///|
fn mv_idx(op : Int32, i : Int32) -> @wasm.Instr {
  {
    opcode: op,
    name: @wasm.opcode_name(op),
    imm: @wasm.Imm::Idx(i),
    offset: -1,
  }
}

///|
fn mv_i32(v : Int32) -> @wasm.Instr {
  {
    opcode: 0x41,
    name: @wasm.opcode_name(0x41),
    imm: @wasm.Imm::I32(v),
    offset: -1,
  }
}

///|
fn mv_block(op : Int32) -> @wasm.Instr {
  {
    opcode: op,
    name: @wasm.opcode_name(op),
    imm: @wasm.Imm::BlockType(b'\x40'),
    offset: -1,
  }
}

///|
fn mv_i64(v : Int64) -> @wasm.Instr {
  {
    opcode: 0x42,
    name: @wasm.opcode_name(0x42),
    imm: @wasm.Imm::I64(v),
    offset: -1,
  }
}

///|
fn mv_has_code(report : @verify_v2.VerifyV2Report, code : String) -> Bool {
  for v in report.violations {
    if v.code == code {
      return true
    }
  }
  false
}

///|
/// 断言验证失败且报出指定码；失败消息带上全部码与说明便于定位。
fn mv_expect(
  label : String,
  report : @verify_v2.VerifyV2Report,
  code : String,
) -> Unit raise {
  if report.ok {
    fail(label + ": 变异未被杀死")
  }
  if !mv_has_code(report, code) {
    let b = StringBuilder()
    b.write_string(label + ": 期望 " + code + "，实际 ")
    for v in report.violations {
      b.write_string(v.code + "(" + v.detail + ") ")
    }
    fail(b.to_string())
  }
}

///|
/// 插桩并把模块解码后的 `codes` 交给 `edit` 修改，然后重新编码验证。
fn mv_mutate(
  input : Bytes,
  policy : @cost.PolicyIdentity,
  edit : (Array[@wasm.FuncBody]) -> Unit,
) -> @verify_v2.VerifyV2Report raise {
  let r = @instrument.instrument_v2(input, policy)
  let m = @wasm.decode_module(r.bytes)
  edit(m.codes)
  let out = @wasm.encode_module(m)
  @verify_v2.verify_v2(out, Some(input), policy, Some(r.witness), false)
}

///|
/// 插桩后替换见证再验证（字节与证书保持一致）。
fn mv_mutate_witness(
  input : Bytes,
  policy : @cost.PolicyIdentity,
  edit : (Array[@cert.FuncOptWitness]) -> Unit,
) -> @verify_v2.VerifyV2Report raise {
  let r = @instrument.instrument_v2(input, policy)
  let funcs : Array[@cert.FuncOptWitness] = []
  for f in r.witness.functions {
    funcs.push(f)
  }
  edit(funcs)
  let w : @cert.OptWitness = {
    schema_version: r.witness.schema_version,
    max_coalesce_slack: r.witness.max_coalesce_slack,
    functions: funcs,
  }
  @verify_v2.verify_v2(r.bytes, Some(input), policy, Some(w), false)
}

///|
fn mv_replace_fn(
  codes : Array[@wasm.FuncBody],
  fi : Int32,
  instrs : Array[@wasm.Instr],
) -> Unit {
  let body = codes[fi]
  codes[fi] = { locals: body.locals, instrs, }
}

///|
fn mv_insert(
  instrs : Array[@wasm.Instr],
  pos : Int32,
  ins : @wasm.Instr,
) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i == pos {
      out.push(ins)
    }
    out.push(instrs[i])
    i = i + 1
  }
  if pos >= instrs.length() {
    out.push(ins)
  }
  out
}

///|
fn mv_insert_many(
  instrs : Array[@wasm.Instr],
  pos : Int32,
  extra : Array[@wasm.Instr],
) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i == pos {
      for e in extra {
        out.push(e)
      }
    }
    out.push(instrs[i])
    i = i + 1
  }
  if pos >= instrs.length() {
    for e in extra {
      out.push(e)
    }
  }
  out
}

///|
fn mv_remove(
  instrs : Array[@wasm.Instr],
  pos : Int32,
  count : Int32,
) -> Array[@wasm.Instr] {
  let out : Array[@wasm.Instr] = []
  let mut i = 0
  while i < instrs.length() {
    if i < pos || i >= pos + count {
      out.push(instrs[i])
    }
    i = i + 1
  }
  out
}

///|
fn mv_set(instrs : Array[@wasm.Instr], pos : Int32, ins : @wasm.Instr) -> Unit {
  instrs[pos] = ins
}

// ---------------------------------------------------------------------------
// 策略裁剪
// ---------------------------------------------------------------------------

///|
fn mv_policy_memtbl() -> @cost.PolicyIdentity {
  let p = v2_full_policy()
  {
    ..p,
    fuel: None,
    stack_depth: None,
    determinism: None,
    trace: None,
    opt: None,
    capability: None,
  }
}

///|
fn mv_policy_stack() -> @cost.PolicyIdentity {
  let p = v2_full_policy()
  {
    ..p,
    fuel: None,
    memory_quota: None,
    table_quota: None,
    determinism: None,
    trace: None,
    opt: None,
    capability: None,
  }
}

///|
fn mv_policy_nan(elide : Bool) -> @cost.PolicyIdentity {
  let p = v2_full_policy()
  {
    ..p,
    fuel: None,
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
      nan_lattice_elision: elide,
    }),
  }
}

///|
fn mv_policy_trace() -> @cost.PolicyIdentity {
  let p = v2_full_policy()
  {
    ..p,
    stack_depth: None,
    memory_quota: None,
    table_quota: None,
    determinism: None,
    opt: None,
    capability: None,
  }
}

///|
fn mv_policy_opt() -> @cost.PolicyIdentity {
  let p = v2_full_policy()
  {
    ..p,
    fuel: Some(@cost.FuelPolicyIdentity::{
      enforcement: "strict",
      start_fuel: 1000000L,
      max_segment_cost: 100000L,
    }),
    stack_depth: None,
    memory_quota: None,
    table_quota: None,
    determinism: None,
    trace: None,
    capability: None,
    opt: Some(@cost.OptPolicyIdentity::{
      coalesce: true,
      max_coalesce_slack: 0L,
      loop_consolidate: false,
      leaf_stack_elision: false,
      nan_lattice_elision: false,
    }),
  }
}

// ---------------------------------------------------------------------------
// 测试输入
// ---------------------------------------------------------------------------

///|
fn mv_memtbl_input() -> Bytes {
  v2_module([v2_type([], [])], [0], true, true, [("run", 0)], [
    v2_body(b"\x41\x01\x40\x00\x1a\x41\x01\xfc\x0f\x00\x1a\x0b"),
  ])
}

///|
fn mv_nan_input() -> Bytes {
  v2_module([v2_type([], [0x7D])], [0], false, false, [("run", 0)], [
    v2_body(b"\x43\x00\x00\x80\x3f\x43\x00\x00\x00\x40\x92\x0b"),
  ])
}

///|
fn mv_nan_elide_input() -> Bytes {
  v2_module([v2_type([], [])], [0], false, false, [("run", 0)], [
    v2_body(
      b"\x43\x00\x00\x80\x3f\x43\x00\x00\x00\x40\x92\x43\x00\x00\x40\x40\x5d\x1a\x0b",
    ),
  ])
}

///|
fn mv_opt_input() -> Bytes {
  let b : Array[Byte] = [0x02, 0x40]
  let mut i = 0
  while i < 8 {
    b.push(0x04)
    b.push(0x40)
    b.push(0x01)
    b.push(0x0B)
    i = i + 1
  }
  b.push(0x0B)
  b.push(0x0B)
  v2_simple(Bytes::from_array(b))
}

///|
fn mv_trace_input() -> Bytes {
  v2_simple(b"\x41\x01\x41\x02\x6a\x1a\x0b")
}

///|
fn mv_loop_region_input() -> Bytes {
  v2_simple(b"\x02\x40\x03\x40\x01\x0b\x0b\x0b")
}

///|
fn mv_mutate_module(
  input : Bytes,
  policy : @cost.PolicyIdentity,
  edit : (@wasm.Module) -> Unit,
) -> @verify_v2.VerifyV2Report raise {
  let r = @instrument.instrument_v2(input, policy)
  let m = @wasm.decode_module(r.bytes)
  edit(m)
  let out = @wasm.encode_module(m)
  @verify_v2.verify_v2(out, Some(input), policy, Some(r.witness), false)
}

///|
fn mv_find_export(m : @wasm.Module, name : String) -> Int32 {
  let mut i = 0
  while i < m.exports.length() {
    if m.exports[i].name == name {
      return i
    }
    i = i + 1
  }
  -1
}

///|
fn mv_find_passthrough(m : @wasm.Module, id : Int32) -> Int32 {
  let mut i = 0
  while i < m.passthrough.length() {
    if m.passthrough[i].0 == id {
      return i
    }
    i = i + 1
  }
  -1
}

// ---------------------------------------------------------------------------
// M-MEM：内存 / 表配额
// ---------------------------------------------------------------------------

///|
test "M-MEM-1 未守卫的 memory.grow" {
  let policy = mv_policy_memtbl()
  let report = mv_mutate(mv_memtbl_input(), policy, codes => {
    let xs = codes[0].instrs
    mv_set(xs, 1, {
      opcode: 0x40,
      name: "memory.grow",
      imm: @wasm.Imm::U32(0),
      offset: -1,
    })
  })
  mv_expect("M-MEM-1", report, @verify_v2.VF_501)
}

///|
test "M-MEM-2 未守卫的 table.grow" {
  let policy = mv_policy_memtbl()
  let report = mv_mutate(mv_memtbl_input(), policy, codes => {
    let xs = codes[0].instrs
    mv_set(xs, 4, {
      opcode: 0xFC0F,
      name: "table.grow",
      imm: @wasm.Imm::Idx(0),
      offset: -1,
    })
  })
  mv_expect("M-MEM-2", report, @verify_v2.VF_503)
}

///|
test "M-MEM-3 篡改 G_MEM_CAP 初始值" {
  let policy = mv_policy_memtbl()
  let report = mv_mutate_module(mv_memtbl_input(), policy, m => {
    let g = m.globals[1]
    let out : Array[Byte] = []
    for i, b in g {
      out.push(if i == 3 { 0x01 } else { b })
    }
    m.globals[1] = Bytes::from_array(out)
  })
  mv_expect("M-MEM-3", report, @verify_v2.VF_101)
}

///|
test "M-MEM-4 重命名 __lf_mem_cap_set" {
  let policy = mv_policy_memtbl()
  let report = mv_mutate_module(mv_memtbl_input(), policy, m => {
    let i = mv_find_export(m, "__lf_mem_cap_set")
    let e = m.exports[i]
    m.exports[i] = { name: "__lf_mem_cap_set_x", kind: e.kind, index: e.index, }
  })
  mv_expect("M-MEM-4", report, @verify_v2.VF_101)
}

///|
test "M-MEM-5 交换尾部导出顺序" {
  let policy = mv_policy_memtbl()
  let report = mv_mutate_module(mv_memtbl_input(), policy, m => {
    let i = mv_find_export(m, "__lf_mem_cap_set")
    let j = mv_find_export(m, "__lf_tbl_cap_set")
    let a = m.exports[i]
    let b = m.exports[j]
    m.exports[i] = { name: b.name, kind: b.kind, index: b.index, }
    m.exports[j] = { name: a.name, kind: a.kind, index: a.index, }
  })
  mv_expect("M-MEM-5", report, @verify_v2.VF_101)
}

///|
test "M-MEM-6 内存 limits 缺少 max" {
  let policy = mv_policy_memtbl()
  let report = mv_mutate_module(mv_memtbl_input(), policy, m => {
    let i = mv_find_passthrough(m, @wasm.SEC_MEMORY)
    m.passthrough[i] = (@wasm.SEC_MEMORY, Bytes::from_array([0x01, 0x00, 0x01]))
  })
  mv_expect("M-MEM-6", report, @verify_v2.VF_106)
}

///|
test "M-MEM-7 内存初始页数超过 max_pages" {
  let policy = mv_policy_memtbl()
  let report = mv_mutate_module(mv_memtbl_input(), policy, m => {
    let i = mv_find_passthrough(m, @wasm.SEC_MEMORY)
    m.passthrough[i] = (
      @wasm.SEC_MEMORY,
      Bytes::from_array([0x01, 0x01, 0x41, 0x41]),
    )
  })
  mv_expect("M-MEM-7", report, @verify_v2.VF_106)
}

///|
test "M-MEM-8 表 max 超过 max_elems" {
  let policy = mv_policy_memtbl()
  let report = mv_mutate_module(mv_memtbl_input(), policy, m => {
    let i = mv_find_passthrough(m, @wasm.SEC_TABLE)
    m.passthrough[i] = (
      @wasm.SEC_TABLE,
      Bytes::from_array([0x01, 0x70, 0x01, 0x01, 0x80, 0x10]),
    )
  })
  mv_expect("M-MEM-8", report, @verify_v2.VF_106)
}

///|
test "M-MEM-9 表 limits 缺少 max" {
  let policy = mv_policy_memtbl()
  let report = mv_mutate_module(mv_memtbl_input(), policy, m => {
    let i = mv_find_passthrough(m, @wasm.SEC_TABLE)
    m.passthrough[i] = (
      @wasm.SEC_TABLE,
      Bytes::from_array([0x01, 0x70, 0x00, 0x01]),
    )
  })
  mv_expect("M-MEM-9", report, @verify_v2.VF_106)
}

///|
test "M-MEM-10 篡改内存守卫函数体" {
  let policy = mv_policy_memtbl()
  let report = mv_mutate(mv_memtbl_input(), policy, codes => {
    let xs = codes[1].instrs
    mv_set(xs, 0, mv_i32(0))
  })
  mv_expect("M-MEM-10", report, @verify_v2.VF_101)
}

// ---------------------------------------------------------------------------
// M-STK：栈深
// ---------------------------------------------------------------------------

///|
fn mv_stack_mutate(
  edit : (Array[@wasm.FuncBody]) -> Unit,
) -> @verify_v2.VerifyV2Report raise {
  mv_mutate(v2_simple(b"\x41\x01\x1a\x0b"), mv_policy_stack(), edit)
}

///|
test "M-STK-1 守卫前缀首指令被替换" {
  let report = mv_stack_mutate(codes => {
    mv_set(codes[0].instrs, 0, mv_idx(0x24, 1))
  })
  mv_expect("M-STK-1", report, @verify_v2.VF_504)
}

///|
test "M-STK-2 有符号比较替换无符号比较" {
  let report = mv_stack_mutate(codes => mv_set(codes[0].instrs, 4, mv_op(0x4A)))
  mv_expect("M-STK-2", report, @verify_v2.VF_504)
}

///|
test "M-STK-3 栈溢出状态码被篡改" {
  let report = mv_stack_mutate(codes => mv_set(codes[0].instrs, 6, mv_i32(1)))
  mv_expect("M-STK-3", report, @verify_v2.VF_504)
}

///|
test "M-STK-4 unreachable 被替换为 nop" {
  let report = mv_stack_mutate(codes => mv_set(codes[0].instrs, 8, mv_op(0x01)))
  mv_expect("M-STK-4", report, @verify_v2.VF_504)
}

///|
test "M-STK-5 包裹 block 被替换为 loop" {
  let report = mv_stack_mutate(codes => {
    mv_set(codes[0].instrs, 14, mv_block(0x03))
  })
  mv_expect("M-STK-5", report, @verify_v2.VF_504)
}

///|
test "M-STK-6 统一收尾被删除" {
  let report = mv_stack_mutate(codes => {
    let xs = codes[0].instrs
    mv_replace_fn(codes, 0, mv_remove(xs, 18, 4))
  })
  mv_expect("M-STK-6", report, @verify_v2.VF_504)
}

///|
test "M-STK-7 收尾提交权重被篡改" {
  let report = mv_stack_mutate(codes => mv_set(codes[0].instrs, 19, mv_i32(2)))
  mv_expect("M-STK-7", report, @verify_v2.VF_504)
}

///|
test "M-STK-8 提前 return 前缺少深度回退" {
  let input = v2_simple(b"\x41\x01\x04\x40\x0f\x0b\x41\x02\x1a\x0b")
  let report = mv_mutate(input, mv_policy_stack(), codes => {
    let xs = codes[0].instrs
    mv_replace_fn(codes, 0, mv_remove(xs, 17, 4))
  })
  mv_expect("M-STK-8", report, @verify_v2.VF_505)
}

///|
test "M-STK-9 包裹 block 头被替换" {
  let report = mv_stack_mutate(codes => {
    mv_set(codes[0].instrs, 14, mv_block(0x04))
  })
  mv_expect("M-STK-9", report, @verify_v2.VF_504)
}

///|
test "M-STK-10 守卫前缀被截断" {
  let report = mv_stack_mutate(codes => {
    let xs = codes[0].instrs
    mv_replace_fn(codes, 0, mv_remove(xs, 0, 4))
  })
  mv_expect("M-STK-10", report, @verify_v2.VF_504)
}

// ---------------------------------------------------------------------------
// M-NAN：NaN 规范化与格消除
// ---------------------------------------------------------------------------

///|
fn mv_nan_mutate(
  edit : (Array[@wasm.FuncBody]) -> Unit,
) -> @verify_v2.VerifyV2Report raise {
  mv_mutate(mv_nan_input(), mv_policy_nan(false), edit)
}

///|
fn mv_site(idx : Int32) -> @cert.ElidedNanSite {
  { instr_idx: idx, reason: "consumed_by_float_cmp", }
}

///|
fn mv_set_sites(
  funcs : Array[@cert.FuncOptWitness],
  fi : Int32,
  sites : Array[@cert.ElidedNanSite],
) -> Unit {
  let f = funcs[fi]
  funcs[fi] = { ..f, elided_nan_sites: sites, }
}

///|
test "M-NAN-1 删除 f32 规范化调用" {
  let report = mv_nan_mutate(codes => {
    let xs = codes[0].instrs
    mv_replace_fn(codes, 0, mv_remove(xs, 3, 1))
  })
  mv_expect("M-NAN-1", report, @verify_v2.VF_701)
}

///|
test "M-NAN-2 f32 规范化调用改为 f64" {
  let report = mv_nan_mutate(codes => {
    mv_set(codes[0].instrs, 3, mv_idx(0x10, 2))
  })
  mv_expect("M-NAN-2", report, @verify_v2.VF_701)
}

///|
test "M-NAN-3 forbid_floats 下仍含浮点指令" {
  let input = mv_nan_input()
  let inst_p = mv_policy_nan(false)
  let r = @instrument.instrument_v2(input, inst_p)
  let verify_p : @cost.PolicyIdentity = {
    ..inst_p,
    determinism: Some(@cost.DeterminismPolicy::{
      canonicalize_nan: true,
      reject_nondet_imports: true,
      reject_mutable_imported_globals: true,
      forbid_floats: true,
    }),
  }
  let report = @verify_v2.verify_v2(
    r.bytes,
    Some(input),
    verify_p,
    Some(r.witness),
    false,
  )
  mv_expect("M-NAN-3", report, @verify_v2.VF_703)
}

///|
test "M-NAN-4 省略站点指向常量而非 A/B 产生指令" {
  let report = mv_mutate_witness(mv_nan_elide_input(), mv_policy_nan(true), funcs => {
    mv_set_sites(funcs, 0, [mv_site(0)])
  })
  mv_expect("M-NAN-4", report, @verify_v2.VF_606)
}

///|
test "M-NAN-5 省略站点下标越界" {
  let report = mv_mutate_witness(mv_nan_elide_input(), mv_policy_nan(true), funcs => {
    mv_set_sites(funcs, 0, [mv_site(999)])
  })
  mv_expect("M-NAN-5", report, @verify_v2.VF_606)
}

///|
test "M-NAN-6 省略站点被异宽比较消费" {
  let input = v2_module([v2_type([], [])], [0], false, false, [("run", 0)], [
    v2_body(
      b"\x44\x00\x00\x00\x00\x00\x00\xf0\x3f\x44\x00\x00\x00\x00\x00\x00\x00\x40\xa0\x43\x00\x00\x00\x00\x5b\x1a\x0b",
    ),
  ])
  let report = mv_mutate_witness(input, mv_policy_nan(true), funcs => {
    mv_set_sites(funcs, 0, [mv_site(2)])
  })
  mv_expect("M-NAN-6", report, @verify_v2.VF_606)
}

///|
test "M-NAN-7 省略站点结果未流入比较" {
  let report = mv_mutate_witness(mv_nan_input(), mv_policy_nan(true), funcs => {
    mv_set_sites(funcs, 0, [mv_site(2)])
  })
  mv_expect("M-NAN-7", report, @verify_v2.VF_606)
}

///|
test "M-NAN-8 新增未规范的浮点产生指令" {
  let report = mv_mutate(mv_nan_elide_input(), mv_policy_nan(true), codes => {
    let xs = codes[0].instrs
    mv_replace_fn(codes, 0, mv_insert(xs, xs.length() - 1, mv_op(0x92)))
  })
  mv_expect("M-NAN-8", report, @verify_v2.VF_701)
}

// ---------------------------------------------------------------------------
// M-OPT：优化见证
// ---------------------------------------------------------------------------

///|
fn mv_region(
  start : Int32,
  end : Int32,
  hoisted : Int64,
  min_cost : Int64,
  max_cost : Int64,
) -> @cert.CoalesceRegion {
  { start_idx: start, end_idx: end, hoisted_cost: hoisted, min_cost, max_cost, }
}

///|
test "M-OPT-1 合并区域起点被移动" {
  let report = mv_mutate_witness(mv_opt_input(), mv_policy_opt(), funcs => {
    let f = funcs[0]
    funcs[0] = { ..f, coalesced_regions: [mv_region(1, 26, 16L, 16L, 16L)], }
  })
  mv_expect("M-OPT-1", report, @verify_v2.VF_604)
}

///|
test "M-OPT-2 合并区域终点被移动" {
  let report = mv_mutate_witness(mv_opt_input(), mv_policy_opt(), funcs => {
    let f = funcs[0]
    funcs[0] = { ..f, coalesced_regions: [mv_region(0, 27, 16L, 16L, 16L)], }
  })
  mv_expect("M-OPT-2", report, @verify_v2.VF_604)
}

///|
test "M-OPT-3 合并区域相互重叠" {
  let report = mv_mutate_witness(mv_opt_input(), mv_policy_opt(), funcs => {
    let f = funcs[0]
    funcs[0] = {
      ..f,
      coalesced_regions: [
        mv_region(0, 26, 16L, 16L, 16L),
        mv_region(0, 10, 6L, 6L, 6L),
      ],
    }
  })
  mv_expect("M-OPT-3", report, @verify_v2.VF_604)
}

///|
test "M-OPT-4 区域 min_cost 被篡改" {
  let report = mv_mutate_witness(mv_opt_input(), mv_policy_opt(), funcs => {
    let f = funcs[0]
    funcs[0] = { ..f, coalesced_regions: [mv_region(0, 26, 16L, 17L, 16L)], }
  })
  mv_expect("M-OPT-4", report, @verify_v2.VF_604)
}

///|
test "M-OPT-5 区域 max_cost 被篡改" {
  let report = mv_mutate_witness(mv_opt_input(), mv_policy_opt(), funcs => {
    let f = funcs[0]
    funcs[0] = { ..f, coalesced_regions: [mv_region(0, 26, 16L, 16L, 17L)], }
  })
  mv_expect("M-OPT-5", report, @verify_v2.VF_604)
}

///|
test "M-OPT-6 入口预扣低于最长路径成本" {
  let report = mv_mutate_witness(mv_opt_input(), mv_policy_opt(), funcs => {
    let f = funcs[0]
    funcs[0] = { ..f, coalesced_regions: [mv_region(0, 26, 15L, 16L, 16L)], }
  })
  mv_expect("M-OPT-6", report, @verify_v2.VF_603)
}

///|
test "M-OPT-7 删除区域入口预扣与检查" {
  let report = mv_mutate(mv_opt_input(), mv_policy_opt(), codes => {
    let xs = codes[0].instrs
    mv_replace_fn(codes, 0, mv_remove(xs, 0, 10))
  })
  mv_expect("M-OPT-7", report, @verify_v2.VF_201)
}

///|
test "M-OPT-8 区域入口预扣金额被调低" {
  let report = mv_mutate(mv_opt_input(), mv_policy_opt(), codes => {
    mv_set(codes[0].instrs, 1, mv_i64(8L))
  })
  mv_expect("M-OPT-8", report, @verify_v2.VF_202)
}

///|
test "M-OPT-9 同一位置重复预扣" {
  let report = mv_mutate(mv_opt_input(), mv_policy_opt(), codes => {
    let xs = codes[0].instrs
    let extra : Array[@wasm.Instr] = []
    let mut i = 0
    while i < 10 {
      extra.push(xs[i])
      i = i + 1
    }
    mv_replace_fn(codes, 0, mv_insert_many(xs, 0, extra))
  })
  mv_expect("M-OPT-9", report, @verify_v2.VF_203)
}

///|
test "M-OPT-10 区域内部含 loop" {
  let input = mv_loop_region_input()
  let report = mv_mutate_witness(input, mv_policy_opt(), funcs => {
    let f = funcs[0]
    funcs[0] = { ..f, coalesced_regions: [mv_region(0, 5, 0L, 0L, 0L)], }
  })
  mv_expect("M-OPT-10", report, @verify_v2.VF_601)
}

///|
test "M-OPT-11 区域内部含调用" {
  let input = v2_module([v2_type([], [])], [0], false, false, [("run", 0)], [
    v2_body(b"\x02\x40\x10\x00\x0b\x0b"),
  ])
  let report = mv_mutate_witness(input, mv_policy_opt(), funcs => {
    let f = funcs[0]
    funcs[0] = { ..f, coalesced_regions: [mv_region(0, 3, 0L, 0L, 0L)], }
  })
  mv_expect("M-OPT-11", report, @verify_v2.VF_602)
}

///|
test "M-OPT-12 区域内部的分支越出区域" {
  let report = mv_mutate(mv_opt_input(), mv_policy_opt(), codes => {
    mv_set(codes[0].instrs, 18, {
      opcode: 0x0C,
      name: "br",
      imm: @wasm.Imm::Idx(2),
      offset: -1,
    })
  })
  mv_expect("M-OPT-12", report, @verify_v2.VF_601)
}

// ---------------------------------------------------------------------------
// M-TRC：追踪摘要
// ---------------------------------------------------------------------------

///|
fn mv_trace_mutate(
  edit : (Array[@wasm.FuncBody]) -> Unit,
) -> @verify_v2.VerifyV2Report raise {
  mv_mutate(mv_trace_input(), mv_policy_trace(), edit)
}

///|
test "M-TRC-1 SplitMix64 乘数被篡改" {
  let report = mv_trace_mutate(codes => mv_set(codes[0].instrs, 3, mv_i64(0L)))
  mv_expect("M-TRC-1", report, @verify_v2.VF_901)
}

///|
test "M-TRC-2 加一常量被篡改" {
  let report = mv_trace_mutate(codes => mv_set(codes[0].instrs, 5, mv_i64(2L)))
  mv_expect("M-TRC-2", report, @verify_v2.VF_901)
}

///|
test "M-TRC-3 追踪片段尾部被截断" {
  let report = mv_trace_mutate(codes => {
    let xs = codes[0].instrs
    mv_replace_fn(codes, 0, mv_remove(xs, 11, 1))
  })
  mv_expect("M-TRC-3", report, @verify_v2.VF_901)
}

///|
test "M-TRC-4 追踪片段内部指令被重排" {
  let report = mv_trace_mutate(codes => {
    let xs = codes[0].instrs
    let a = xs[2]
    let b = xs[4]
    mv_set(xs, 2, b)
    mv_set(xs, 4, a)
  })
  mv_expect("M-TRC-4", report, @verify_v2.VF_901)
}

///|
test "M-TRC-5 追踪片段整体被抹除" {
  let report = mv_trace_mutate(codes => {
    let xs = codes[0].instrs
    let mut i = 0
    while i < 12 {
      mv_set(xs, i, mv_op(0x01))
      i = i + 1
    }
  })
  mv_expect("M-TRC-5", report, @verify_v2.VF_902)
}

///|
fn mv_policy_fuel() -> @cost.PolicyIdentity {
  let p = v2_full_policy()
  {
    ..p,
    stack_depth: None,
    memory_quota: None,
    table_quota: None,
    determinism: None,
    trace: None,
    capability: None,
    opt: None,
  }
}

///|
test "M-OPT-13 动态成本指令前缺少辅助调用" {
  let input = v2_module([v2_type([], [])], [0], true, false, [("run", 0)], [
    v2_body(b"\x41\x01\x40\x00\x1a\x0b"),
  ])
  let report = mv_mutate(input, mv_policy_fuel(), codes => {
    let xs = codes[0].instrs
    let mut at = -1
    let mut i = 0
    while i < xs.length() {
      if xs[i].opcode == 0x40 {
        at = i
      }
      i = i + 1
    }
    if at > 0 {
      mv_replace_fn(codes, 0, mv_remove(xs, at - 1, 1))
    }
  })
  mv_expect("M-OPT-13", report, @verify_v2.VF_205)
}

///|
test "M-STK-11 策略未允许却声明叶函数栈消除" {
  let input = v2_module([v2_type([], [])], [0, 0], false, false, [("run", 0)], [
    v2_body(b"\x10\x01\x0b"),
    v2_body(b"\x41\x01\x1a\x0b"),
  ])
  let p : @cost.PolicyIdentity = {
    ..mv_policy_stack(),
    stack_depth: Some(@cost.StackDepthPolicy::{
      mode: @cost.StackLimitMode::UnitDepth,
      max_limit: 256,
      elide_leaf: false,
    }),
  }
  let report = mv_mutate_witness(input, p, funcs => {
    let f = funcs[1]
    funcs[1] = { ..f, elided_leaf_stack: true, }
  })
  mv_expect("M-STK-11", report, @verify_v2.VF_605)
}

///|
test "M-NAN-9 策略未启用 NaN 格消除却登记省略站点" {
  let report = mv_mutate_witness(mv_nan_elide_input(), mv_policy_nan(false), funcs => {
    mv_set_sites(funcs, 0, [mv_site(2)])
  })
  mv_expect("M-NAN-9", report, @verify_v2.VF_606)
}

///|
test "M-OPT-14 策略未启用区域合并却登记合并区域" {
  let report = mv_mutate_witness(mv_opt_input(), mv_policy_fuel(), funcs => {
    let f = funcs[0]
    funcs[0] = { ..f, coalesced_regions: [mv_region(0, 26, 16L, 16L, 16L)], }
  })
  mv_expect("M-OPT-14", report, @verify_v2.VF_604)
}

///|
test "M-OPT-15 策略未启用循环体精简却登记循环体区域" {
  let report = mv_mutate_witness(mv_loop_region_input(), mv_policy_opt(), funcs => {
    let f = funcs[0]
    funcs[0] = { ..f, coalesced_regions: [mv_region(2, 3, 0L, 0L, 0L)], }
  })
  mv_expect("M-OPT-15", report, @verify_v2.VF_604)
}

///|
test "M-OPT-16 bounded_lazy 证书超额上界被篡改" {
  let input = v2_simple(b"\x41\x01\x04\x40\x41\x02\x1a\x05\x41\x03\x1a\x0b\x0b")
  let policy : @cost.PolicyIdentity = {
    ..mv_policy_fuel(),
    fuel: Some(@cost.FuelPolicyIdentity::{
      enforcement: "bounded_lazy",
      start_fuel: 1000000L,
      max_segment_cost: 100000L,
    }),
  }
  let r = @instrument.instrument_v2(input, policy)
  let m = @wasm.decode_module(r.bytes)
  let mut i = 0
  while i < m.customs.length() {
    let c = m.customs[i]
    if c.name == @cert.CERT_V2_SECTION_NAME {
      let cert = @cert.parse_certificate_v2_strict(@utf8.decode(c.payload))
      let bad : @cert.CertificateV2 = {
        ..cert,
        max_overrun_fuel: cert.max_overrun_fuel + 1L,
      }
      m.customs[i] = {
        name: c.name,
        payload: @utf8.encode(@cert.encode_certificate_v2(bad)),
      }
    }
    i = i + 1
  }
  let report = @verify_v2.verify_v2(
    @wasm.encode_module(m),
    Some(input),
    policy,
    Some(r.witness),
    false,
  )
  mv_expect("M-OPT-16", report, @verify_v2.VF_403)
}
