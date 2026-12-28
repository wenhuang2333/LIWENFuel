///|
/// Pass 3 内存/表配额测试。
///
/// 重点验证两件事：静态初始超限 fail-closed；动态守卫模板使用 i64 扩展
/// 运算，绝不存在可回绕的 32 位加法。

///|
/// 检查操作码序列。
fn t_assert_seq(
  instrs : Array[@wasm.Instr],
  expected : Array[Int32],
) -> Unit raise {
  assert_eq(instrs.length(), expected.length())
  let mut i = 0
  while i < instrs.length() {
    assert_eq(instrs[i].opcode, expected[i])
    i = i + 1
  }
}

///|
/// 统计操作码出现次数。
fn t_count_opcode(instrs : Array[@wasm.Instr], opcode : Int32) -> Int32 {
  let mut n = 0
  for ins in instrs {
    if ins.opcode == opcode {
      n = n + 1
    }
  }
  n
}

///|
/// 只带内存/表节的模块。
fn t_quota_module(
  memory_payload : Bytes?,
  table_payload : Bytes?,
) -> @wasm.Module {
  let passthrough : Array[(Int32, Bytes)] = []
  match memory_payload {
    Some(p) => passthrough.push((@wasm.SEC_MEMORY, p))
    None => ()
  }
  match table_payload {
    Some(p) => passthrough.push((@wasm.SEC_TABLE, p))
    None => ()
  }
  let types : Array[Bytes] = [t_func_type([], [])]
  t_module_full(types, [], [], [], passthrough, [], None)
}

///|
/// 静态配额失败返回错误。
fn t_quota_error(
  mod : @wasm.Module,
  mem : @cost.MemoryQuotaPolicy?,
  tbl : @cost.TableQuotaPolicy?,
) -> @policy.PolicyError? {
  try {
    @policy.check_static_quotas(mod, mem, tbl)
    None
  } catch {
    e => Some(e)
  } noraise {
    v => v
  }
}

///|
test "initial memory above quota is rejected" {
  let mod = t_quota_module(Some(b"\x01\x00\x02"), None) // min = 2 pages
  let mem = @cost.MemoryQuotaPolicy::{
    max_pages: 1,
    on_exceed: @cost.QuotaExceedAction::TrapStatus,
    enforce_static_initial: true,
  }
  let err = t_quota_error(mod, Some(mem), None)
  match err {
    Some(@policy.PolicyError::StaticLimitExceeded(msg)) =>
      assert_true(msg.contains("initial memory"))
    _ => abort("expected static limit failure")
  }
}

///|
test "initial memory within quota passes" {
  let mod = t_quota_module(Some(b"\x01\x00\x01"), None) // min = 1 page
  let mem = @cost.MemoryQuotaPolicy::{
    max_pages: 1,
    on_exceed: @cost.QuotaExceedAction::TrapStatus,
    enforce_static_initial: true,
  }
  let err = t_quota_error(mod, Some(mem), None)
  assert_true(err is None)
}

///|
test "initial memory above quota passes when static enforcement is off" {
  let mod = t_quota_module(Some(b"\x01\x00\x02"), None)
  let mem = @cost.MemoryQuotaPolicy::{
    max_pages: 1,
    on_exceed: @cost.QuotaExceedAction::TrapStatus,
    enforce_static_initial: false,
  }
  let err = t_quota_error(mod, Some(mem), None)
  assert_true(err is None)
}

///|
test "initial table above quota is rejected" {
  let mod = t_quota_module(None, Some(b"\x01\x70\x00\x0a")) // min = 10 elems
  let tbl = @cost.TableQuotaPolicy::{
    max_elems: 5,
    on_exceed: @cost.QuotaExceedAction::TrapStatus,
  }
  let err = t_quota_error(mod, None, Some(tbl))
  match err {
    Some(@policy.PolicyError::StaticLimitExceeded(msg)) =>
      assert_true(msg.contains("initial table"))
    _ => abort("expected static limit failure")
  }
}

///|
test "memory grow guard uses 64-bit wrap-free arithmetic" {
  let body = @policy.build_mem_grow_guard_body(
    10,
    2,
    @cost.QuotaExceedAction::TrapStatus,
  )
  t_assert_seq(body.instrs, [
    0x3F, 0xAD, 0x20, 0xAD, 0x7C, 0x23, 0xAD, 0x56, 0x04, 0x41, 0x24, 0x00, 0x0B,
    0x20, 0x40, 0x0B,
  ])
  assert_eq(t_count_opcode(body.instrs, 0xAD), 3) // i64.extend_i32_u
  assert_eq(t_count_opcode(body.instrs, 0x56), 1) // i64.gt_u
  assert_eq(t_count_opcode(body.instrs, 0x6A), 0) // 绝不能有 i32.add
  match body.instrs[9].imm {
    @wasm.Imm::I32(v) => assert_eq(v, 3) // STATUS_MEMORY_QUOTA
    _ => abort("expected status constant")
  }
}

///|
test "memory grow guard ReturnNegOne avoids trap" {
  let body = @policy.build_mem_grow_guard_body(
    10,
    2,
    @cost.QuotaExceedAction::ReturnNegOne,
  )
  assert_eq(t_count_opcode(body.instrs, 0x00), 0) // no unreachable
  assert_eq(t_count_opcode(body.instrs, 0x0F), 1) // return
  match body.instrs[9].imm {
    @wasm.Imm::I32(v) => assert_eq(v, -1)
    _ => abort("expected -1 constant")
  }
}

///|
test "table grow guard checks table.size and table.grow" {
  let body = @policy.build_tbl_grow_guard_body(
    0,
    10,
    2,
    @cost.QuotaExceedAction::TrapStatus,
  )
  t_assert_seq(body.instrs, [
    0xFC10, 0xAD, 0x20, 0xAD, 0x7C, 0x23, 0xAD, 0x56, 0x04, 0x41, 0x24, 0x00, 0x0B,
    0x20, 0x20, 0xFC0F, 0x0B,
  ])
  assert_eq(t_count_opcode(body.instrs, 0x6A), 0)
  match body.instrs[9].imm {
    @wasm.Imm::I32(v) => assert_eq(v, 4) // STATUS_TABLE_QUOTA
    _ => abort("expected status constant")
  }
}

///|
test "rewrite replaces memory.grow and table.grow with guard calls" {
  let body = t_body([
    t_ins(0x40, @wasm.Imm::U32(0)), // memory.grow 0
    t_ins(0xFC0F, @wasm.Imm::Idx(0)), // table.grow 0
    t_ins(0x40, @wasm.Imm::U32(0)),
  ])
  let tbl : Map[Int32, Int32] = Map([])
  tbl.set(0, 6)
  let (rewritten, mem_n, tbl_n) = @policy.rewrite_body_quota(body, Some(5), tbl)
  assert_eq(mem_n, 2)
  assert_eq(tbl_n, 1)
  t_assert_seq(rewritten.instrs, [0x10, 0x10, 0x10])
  match rewritten.instrs[0].imm {
    @wasm.Imm::Idx(f) => assert_eq(f, 5)
    _ => abort("expected call target")
  }
  match rewritten.instrs[1].imm {
    @wasm.Imm::Idx(f) => assert_eq(f, 6)
    _ => abort("expected call target")
  }
}

///|
test "rewrite leaves grow instructions when no guard is configured" {
  let body = t_body([
    t_ins(0x40, @wasm.Imm::U32(0)),
    t_ins(0xFC0F, @wasm.Imm::Idx(0)),
  ])
  let tbl : Map[Int32, Int32] = Map([])
  let (rewritten, mem_n, tbl_n) = @policy.rewrite_body_quota(body, None, tbl)
  assert_eq(mem_n, 0)
  assert_eq(tbl_n, 0)
  t_assert_seq(rewritten.instrs, [0x40, 0xFC0F])
}

///|
test "module with memory guard re-encodes and decodes" {
  let types : Array[Bytes] = [t_func_type([], []), t_func_type([0x7F], [0x7F])]
  let main = t_body([
    t_i32(1),
    t_ins(0x40, @wasm.Imm::U32(0)), // memory.grow 0
    t_op(0x1A), // drop
    t_op(0x0B),
  ])
  let (rewritten, _, _) = @policy.rewrite_body_quota(main, Some(1), Map([]))
  let codes = [
    rewritten,
    @policy.build_mem_grow_guard_body(
      10,
      2,
      @cost.QuotaExceedAction::TrapStatus,
    ),
  ]
  let passthrough : Array[(Int32, Bytes)] = [
    (@wasm.SEC_MEMORY, b"\x01\x00\x01"),
  ]
  let m = t_module_full(types, [], [0, 1], codes, passthrough, [], None)
  let decoded = try t_roundtrip(m) catch {
    e => abort("roundtrip failed: " + e.describe())
  } noraise {
    v => v
  }
  assert_eq(decoded.codes.length(), 2)
  assert_eq(decoded.codes[1].instrs.length(), 16)
}
