///|
/// `cost-v1` 第二实现的差分测试。
///
/// 逐操作码比较静态成本、分段成本与动态成本，确保第二查表与生成器/
/// 验证器使用的 `@cost` 完全一致；另覆盖动态公式的边界值。

///|
test "second cost table matches cost-v1 for every opcode" {
  let cm = @cost.default_cost_model()
  let samples : Array[Int64] = [0L, 1L, 7L, 8L, 9L, 100L, 4294967295L]
  for info in @wasm.op_table() {
    assert_eq(second_static_cost(info.opcode), cm.cost_of(info.opcode))
    assert_eq(second_segment_cost(info.opcode), cm.segment_cost(info.opcode))
    for n in samples {
      assert_eq(
        second_dynamic_cost(info.opcode, n),
        @cost.dynamic_cost(info.opcode, n),
      )
    }
  }
}

///|
test "second cost table keeps the import call weight" {
  let cm = @cost.default_cost_model()
  assert_eq(second_import_call_cost(), cm.import_call_cost)
}

///|
test "second cost table keeps the K4 and K5 specials" {
  assert_eq(second_static_cost(0x11), 8)
  assert_eq(second_static_cost(0x13), 8)
  assert_eq(second_static_cost(0x6D), 6)
  assert_eq(second_static_cost(0x91), 8)
  assert_eq(second_static_cost(0x3F), 2)
  assert_eq(second_static_cost(0xFC09), 2)
  assert_eq(second_static_cost(0xFC10), 2)
}

///|
test "second dynamic formulas keep their boundary values" {
  assert_eq(second_dynamic_cost(0x40, 0L), 200L)
  assert_eq(second_dynamic_cost(0x40, 2L), 16584L)
  assert_eq(second_dynamic_cost(0xFC0B, 1L), 11L)
  assert_eq(second_dynamic_cost(0xFC0B, 8L), 11L)
  assert_eq(second_dynamic_cost(0xFC0B, 9L), 12L)
  assert_eq(second_dynamic_cost(0xFC0E, 5L), 15L)
  assert_eq(second_dynamic_cost(0xFC0F, 100L), 100L)
  assert_eq(second_dynamic_cost(0xFC11, 0L), 100L)
}
