///|
/// Pass 4 栈深守卫测试：提前 return、尾调用、多返回值与 `br` 深度不变。

///|
/// 检查操作码序列。
fn t_seq(instrs : Array[@wasm.Instr], expected : Array[Int32]) -> Unit raise {
  assert_eq(instrs.length(), expected.length())
  let mut i = 0
  while i < instrs.length() {
    assert_eq(instrs[i].opcode, expected[i])
    i = i + 1
  }
}

///|
/// 统计操作码。
fn t_count(instrs : Array[@wasm.Instr], opcode : Int32) -> Int32 {
  let mut n = 0
  for ins in instrs {
    if ins.opcode == opcode {
      n = n + 1
    }
  }
  n
}

///|
/// 查找第一条指定操作码的下标，找不到返回 -1。
fn t_find(instrs : Array[@wasm.Instr], opcode : Int32) -> Int32 {
  let mut i = 0
  while i < instrs.length() {
    if instrs[i].opcode == opcode {
      return i
    }
    i = i + 1
  }
  -1
}

///|
test "UnitDepth weight is one" {
  let body = t_body([t_op(0x0B)])
  assert_eq(
    @policy.compute_frame_weight(body, @cost.StackLimitMode::UnitDepth),
    1,
  )
}

///|
test "WeightedFrame weight includes locals and operand depth" {
  let body : @wasm.FuncBody = {
    locals: [{ count: 2, valtype: b"\x7f", }],
    instrs: [t_i32(1), t_op(0x0B)],
  }
  // 1 + 2 locals + ceil(1 operand / 4) = 4
  assert_eq(
    @policy.compute_frame_weight(body, @cost.StackLimitMode::WeightedFrame),
    4,
  )
}

///|
test "result_blocktype covers void, single and multi-value" {
  let r0 : Array[Byte] = []
  let r1 : Array[Byte] = [0x7F]
  let r2 : Array[Byte] = [0x7F, 0x7E]
  match @policy.result_blocktype(r0, 9) {
    @wasm.Imm::BlockType(b) => assert_eq(b, 0x40)
    _ => abort("expected void blocktype")
  }
  match @policy.result_blocktype(r1, 9) {
    @wasm.Imm::BlockType(b) => assert_eq(b, 0x7F)
    _ => abort("expected single blocktype")
  }
  match @policy.result_blocktype(r2, 9) {
    @wasm.Imm::BlockTypeIdx(i) => assert_eq(i, 9)
    _ => abort("expected index blocktype")
  }
}

///|
test "early return keeps its opcode and gets a depth decrement" {
  let body = t_body([
    t_ins(0x02, @wasm.Imm::BlockType(0x40)), // block
    t_op(0x0F), // return
    t_op(0x0B), // end inner
    t_ins(0x12, @wasm.Imm::Idx(0)), // return_call 0
    t_op(0x0B), // end function
  ])
  let out = @policy.rewrite_body_stack_depth(
    body,
    @wasm.Imm::BlockType(0x40),
    3,
    3,
    0,
    1,
    2,
  )
  // `return` 原样保留，逆序擦除可逐字节还原。
  assert_eq(t_count(out.instrs, 0x0F), 1)
  let ret = t_find(out.instrs, 0x0F)
  assert_true(ret >= 4)
  t_seq(
    [
      out.instrs[ret - 4],
      out.instrs[ret - 3],
      out.instrs[ret - 2],
      out.instrs[ret - 1],
    ],
    [0x23, 0x41, 0x6B, 0x24],
  )
  match out.instrs[ret - 3].imm {
    @wasm.Imm::I32(v) => assert_eq(v, 3)
    _ => abort("expected i32.const")
  }
  // 提前返回、尾调用、Unified Epilogue 各一次
  assert_eq(t_count(out.instrs, 0x6B), 3) // i32.sub
  let tail = t_find(out.instrs, 0x12)
  assert_true(tail >= 4)
  t_seq(
    [
      out.instrs[tail - 4],
      out.instrs[tail - 3],
      out.instrs[tail - 2],
      out.instrs[tail - 1],
    ],
    [0x23, 0x41, 0x6B, 0x24],
  )
}

///|
test "check_weight is used before commit weight" {
  let body = t_body([t_op(0x0B)])
  let out = @policy.rewrite_body_stack_depth(
    body,
    @wasm.Imm::BlockType(0x40),
    7,
    5,
    0,
    1,
    2,
  )
  let mut n5 = 0
  let mut n7 = 0
  for ins in out.instrs {
    if ins.opcode == 0x41 {
      match ins.imm {
        @wasm.Imm::I32(v) =>
          if v == 5 {
            n5 = n5 + 1
          } else if v == 7 {
            n7 = n7 + 1
          }
        _ => ()
      }
    }
  }
  assert_eq(n5, 1) // 检查阶段
  assert_eq(n7, 2) // 提交阶段 + Epilogue
}

///|
test "top-level br 0 keeps its depth" {
  let body = t_body([t_ins(0x0C, @wasm.Imm::Idx(0)), t_op(0x0B)])
  let out = @policy.rewrite_body_stack_depth(
    body,
    @wasm.Imm::BlockType(0x40),
    1,
    1,
    0,
    1,
    2,
  )
  let br = t_find(out.instrs, 0x0C)
  match out.instrs[br].imm {
    @wasm.Imm::Idx(d) => assert_eq(d, 0)
    _ => abort("expected br")
  }
}

///|
test "br inside a nested block keeps targeting the inner block" {
  let body = t_body([
    t_ins(0x02, @wasm.Imm::BlockType(0x40)),
    t_ins(0x0C, @wasm.Imm::Idx(0)),
    t_op(0x0B),
    t_op(0x0B),
  ])
  let out = @policy.rewrite_body_stack_depth(
    body,
    @wasm.Imm::BlockType(0x40),
    1,
    1,
    0,
    1,
    2,
  )
  let br = t_find(out.instrs, 0x0C)
  match out.instrs[br].imm {
    @wasm.Imm::Idx(d) => assert_eq(d, 0)
    _ => abort("expected br")
  }
}

///|
test "multi-value function gets an appended block helper type" {
  let types : Array[Bytes] = [t_func_type([], [0x7F, 0x7F])]
  let body = t_body([t_i32(1), t_i32(2), t_op(0x0B)])
  let mod = t_module(types, [0], [body])
  let policy = @policy.parse_policy_json(
    "{\"schema_version\":\"policy-v1\",\"stack_depth\":{\"mode\":\"unit_depth\"," +
    "\"max_limit\":16,\"elide_leaf\":true}}",
  )
  let spec = @policy.PolicySpec::{ identity: policy, }
  let result = @policy.apply_policy_passes(
    mod,
    spec,
    @policy.PolicyBases::from_module(mod),
  )
  // 原类型 1 + 3 个 ABI 类型 + 1 个多值 block 类型
  assert_eq(result.appended_types, 4)
  // 包裹 block 使用类型索引 4
  let wrapped = result.rewritten.codes[0]
  let mut found = false
  for ins in wrapped.instrs {
    if ins.opcode == 0x02 {
      match ins.imm {
        @wasm.Imm::BlockTypeIdx(i) => if i == 4 { found = true }
        _ => ()
      }
    }
  }
  assert_true(found)
  let decoded = try t_roundtrip(result.rewritten) catch {
    e => abort("roundtrip failed: " + e.describe())
  } noraise {
    v => v
  }
  assert_eq(decoded.types.length(), 5)
}
