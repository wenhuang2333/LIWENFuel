///|
/// Pass 2 NaN 规范化测试：A/B 类必须插入调用，C/D/E 类绝不插入。

///|
/// 检查一段指令序列的操作码。
fn t_assert_opcodes(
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
test "canonical f32 helper body has the branchless select shape" {
  let body = @policy.build_canon_f32_body()
  t_assert_opcodes(body.instrs, [0x20, 0x41, 0xBE, 0x20, 0x20, 0x5B, 0x1B, 0x0B])
  match body.instrs[1].imm {
    @wasm.Imm::I32(v) => assert_eq(v, 0x7FC00000)
    _ => abort("expected i32 const")
  }
}

///|
test "canonical f64 helper body has the branchless select shape" {
  let body = @policy.build_canon_f64_body()
  t_assert_opcodes(body.instrs, [0x20, 0x42, 0xBF, 0x20, 0x20, 0x61, 0x1B, 0x0B])
  match body.instrs[1].imm {
    @wasm.Imm::I64(v) => assert_eq(v, 0x7FF8000000000000L)
    _ => abort("expected i64 const")
  }
}

///|
test "rewrite inserts only after class A and B opcodes" {
  let body = t_body([
    t_ins(0x43, @wasm.Imm::F32Bits(0x3F800000)), // f32.const   (E)
    t_op(0x92), // f32.add      (A)
    t_op(0x8B), // f32.abs      (C)
    t_op(0xB2), // convert      (D)
    t_op(0xBC), // reinterpret  (E)
    t_op(0xB6), // demote_f64   (A)
    t_op(0x61), // f64.eq       (cmp)
    t_op(0xA2), // f64.mul      (B)
    t_op(0xBB), // promote_f32  (B)
    t_op(0x0B),
  ])
  let elided : Map[Int32, Bool] = Map([])
  let (rewritten, inserted) = @policy.rewrite_body_nan_canon(
    body, 10, 20, elided,
  )
  assert_eq(inserted, 4)
  assert_eq(rewritten.instrs.length(), 14)
  let mut c32 = 0
  let mut c64 = 0
  let mut prev = -1
  for ins in rewritten.instrs {
    if ins.opcode == 0x10 {
      match ins.imm {
        @wasm.Imm::Idx(10) => c32 = c32 + 1
        @wasm.Imm::Idx(20) => c64 = c64 + 1
        _ => abort("unexpected call target")
      }
      // 前一条必须是 A/B 类浮点指令
      assert_true(prev == 0x92 || prev == 0xB6 || prev == 0xA2 || prev == 0xBB)
    }
    prev = ins.opcode
  }
  assert_eq(c32, 2)
  assert_eq(c64, 2)
}

///|
test "elided indices suppress canonicalization" {
  let body = t_body([t_op(0x92), t_op(0x0B)])
  let elided : Map[Int32, Bool] = Map([])
  elided.set(0, true)
  let (rewritten, inserted) = @policy.rewrite_body_nan_canon(
    body, 10, 20, elided,
  )
  assert_eq(inserted, 0)
  assert_eq(rewritten.instrs.length(), 2)
}

///|
test "rewritten module with canonical helpers re-encodes and decodes" {
  let types : Array[Bytes] = [
    t_func_type([], []),
    t_func_type([0x7D], [0x7D]),
    t_func_type([0x7C], [0x7C]),
  ]
  let main = t_body([
    t_ins(0x43, @wasm.Imm::F32Bits(0x3F800000)),
    t_ins(0x43, @wasm.Imm::F32Bits(0x40000000)),
    t_op(0x92), // f32.add
    t_op(0x0B),
  ])
  let elided : Map[Int32, Bool] = Map([])
  let (rewritten, inserted) = @policy.rewrite_body_nan_canon(main, 1, 2, elided)
  assert_eq(inserted, 1)
  // 插入的 call 在 f32.add 之后、函数 end 之前；补一个 drop 保持栈平衡。
  let body_instrs : Array[@wasm.Instr] = []
  let mut i = 0
  while i < rewritten.instrs.length() {
    if i == rewritten.instrs.length() - 1 {
      body_instrs.push(t_op(0x1A)) // drop
    }
    body_instrs.push(rewritten.instrs[i])
    i = i + 1
  }
  let funcs = [0, 1, 2]
  let codes = [
    t_body(body_instrs),
    @policy.build_canon_f32_body(),
    @policy.build_canon_f64_body(),
  ]
  let m = t_module(types, funcs, codes)
  let decoded = try t_roundtrip(m) catch {
    e => abort("roundtrip failed: " + e.describe())
  } noraise {
    v => v
  }
  assert_eq(decoded.funcs.length(), 3)
  assert_eq(decoded.codes[0].instrs.length(), 6)
}
