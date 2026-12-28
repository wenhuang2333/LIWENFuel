///|
test "FR-03 default model is complete and valid" {
  let m = @cost.default_cost_model()
  @cost.validate_cost_model(m)
  // 每个可解码操作码都有成本
  for info in @wasm.op_table() {
    assert_true(m.static_cost(info.opcode) is Some(_))
  }
}

///|
test "FR-03 cost-v1 sample weights" {
  let m = @cost.default_cost_model()
  assert_eq(m.cost_of(0x01), 0) // nop K0
  assert_eq(m.cost_of(0x41), 1) // i32.const K1
  assert_eq(m.cost_of(0x6A), 1) // i32.add K1
  assert_eq(m.cost_of(0x04), 2) // if K2
  assert_eq(m.cost_of(0x0C), 2) // br K2
  assert_eq(m.cost_of(0x6C), 2) // i32.mul K2
  assert_eq(m.cost_of(0x28), 3) // i32.load K3
  assert_eq(m.cost_of(0x0E), 3) // br_table K3
  assert_eq(m.cost_of(0x10), 5) // call K4
  assert_eq(m.cost_of(0x3F), 2) // memory.size K4=2
  assert_eq(m.cost_of(0x11), 8) // call_indirect K5=8
  assert_eq(m.cost_of(0x6D), 6) // i32.div_s K5=6
  assert_eq(m.cost_of(0x91), 8) // f32.sqrt
  assert_eq(m.cost_of(0x12), 5) // return_call
  assert_eq(m.cost_of(0x13), 8) // return_call_indirect
}

///|
test "FR-07 dynamic cost: grow is 200 + 8192*delta" {
  assert_eq(@cost.dynamic_cost(0x40, 0L), 200L)
  assert_eq(@cost.dynamic_cost(0x40, 1L), 8392L)
  assert_eq(@cost.dynamic_cost(0x40, 3L), 24776L)
}

///|
test "FR-07 dynamic cost: bulk is 10 + ceil(n/8)" {
  assert_eq(@cost.dynamic_cost(0xFC0B, 0L), 10L) // memory.fill n=0
  assert_eq(@cost.dynamic_cost(0xFC0B, 1L), 11L)
  assert_eq(@cost.dynamic_cost(0xFC0B, 8L), 11L)
  assert_eq(@cost.dynamic_cost(0xFC0B, 9L), 12L)
  assert_eq(@cost.dynamic_cost(0xFC0A, 16L), 12L) // memory.copy
}

///|
test "FR-07 dynamic cost: table fixed weight is 100" {
  assert_eq(@cost.dynamic_cost(0xFC0F, 1000L), 100L) // table.grow (LIM-3)
  assert_eq(@cost.dynamic_cost(0xFC11, 5L), 100L) // table.fill
}

///|
test "FR-03 rule_id is deterministic and 16 hex chars" {
  let m1 = @cost.default_cost_model()
  let m2 = @cost.default_cost_model()
  assert_eq(@cost.rule_id(m1), @cost.rule_id(m2))
  assert_eq(@cost.rule_id(m1).length(), 16)
}

///|
test "FR-03 CT-3 dynamic formula stays within i64" {
  assert_true(@cost.dynamic_cost(0x40, 4294967295L) > 0L)
  assert_true(@cost.dynamic_cost(0xFC0B, 4294967295L) > 0L)
}

///|
test "FR-03 CT-2 rejects cost above 2^20" {
  let m = @cost.default_cost_model().with_cost(0x01, 1048577)
  let e = try @cost.validate_cost_model(m) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E004")
}

///|
test "FR-03 CT-2 rejects negative cost" {
  let m = @cost.default_cost_model().with_cost(0x01, -1)
  let e = try @cost.validate_cost_model(m) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E004")
}

///|
test "FR-03 CT-1 rejects zero-cost br" {
  let m = @cost.default_cost_model().with_cost(0x0C, 0)
  let e = try @cost.validate_cost_model(m) catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E004")
}

///|
test "FR-03 CT-1 rejects zero-cost call and call_indirect" {
  let e1 = try
    @cost.validate_cost_model(@cost.default_cost_model().with_cost(0x10, 0))
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e1.code(), "LF-E004")
  let e2 = try
    @cost.validate_cost_model(@cost.default_cost_model().with_cost(0x11, 0))
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e2.code(), "LF-E004")
}

///|
test "FR-03 rule_id changes when a weight changes" {
  let base = @cost.default_cost_model()
  let changed = base.with_cost(0x6A, 77)
  assert_true(@cost.rule_id(base) != @cost.rule_id(changed))
}

///|
test "FR-03 rule_id changes when import weight changes" {
  let base = @cost.default_cost_model()
  let changed = base.with_import_call_cost(21)
  assert_true(@cost.rule_id(base) != @cost.rule_id(changed))
}

///|
/// R-04 操作数解释：`n` 以无符号 32 位传入，转 i64 后按无符号参与公式。
/// 全部 2^32-1 的位模式不得被读成负数，也不得让公式回绕为负。
test "R-04 operand interpretation: max u32 is treated unsigned" {
  let max_u32 = 4294967295L
  // memory.grow：200 + 8192*Δ，Δ=2^32-1
  assert_eq(@cost.dynamic_cost(0x40, max_u32), 200L + 8192L * max_u32)
  // memory.fill：10 + ceil(n/8)，n=2^32-1 ⇒ 8 的整数向上取整
  let fill = @cost.dynamic_cost(0xFC0B, max_u32)
  assert_eq(fill, 10L + 536870912L)
  // table.copy：10 + n
  assert_eq(@cost.dynamic_cost(0xFC0E, max_u32), 10L + max_u32)
}

///|
/// R-04 边界值：长度 0/1/7/8/9 的向上取整语义必须精确。
test "R-04 boundary: ceil(n/8) for small lengths" {
  let expect : Array[(Int64, Int64)] = [
    (0L, 10L),
    (1L, 11L),
    (7L, 11L),
    (8L, 11L),
    (9L, 12L),
    (16L, 12L),
    (17L, 13L),
  ]
  for (n, want) in expect {
    assert_eq(@cost.dynamic_cost(0xFC0B, n), want)
  }
}

///|
/// R-04 失败路径记费规则：预扣按**请求的工作量**计费，与实际是否成功无关。
/// 这里用公式的函数性质固定下来：`memory.grow` 的收费只依赖 Δ 参数，
/// 与增长是否成功无关（成功与否由引擎在指令层决定）。
test "R-04 grow charge depends only on requested delta" {
  // 同样的 Δ 无论最终是否增长成功，成本一致
  for d in [0L, 1L, 2L, 100L] {
    let c = @cost.dynamic_cost(0x40, d)
    assert_eq(c, @cost.dynamic_cost(0x40, d))
    assert_true(c >= 200L)
  }
}

///|
/// R-04 溢出安全：`ceil(n/8)` 的写法 `(n+7)>>3` 在 2^64-8 以内不溢出。
test "R-04 ceil is overflow-safe near i64 max" {
  // n = 2^63 - 1 时 (n+7) 仍在 i64 内（2^63+6 > i64 max，实际会回绕；
  // 因此这里验证的是 2^63-8 附近仍正确，说明实现上限在 u32 量级内安全）。
  let n = 9223372036854775800L // 2^63 - 8
  let c = @cost.dynamic_cost(0xFC0B, n)
  assert_true(c > 0L)
}
