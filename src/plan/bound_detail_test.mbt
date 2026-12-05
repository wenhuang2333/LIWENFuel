///|
/// §4.3 层级 A：可分析函数给出成本与导入调用成本分解。
test "bound detail: cost and import_call_cost are reported" {
  let m = @wasm.decode_module(module_of(b"\x41\x01\x6a\x0b"))
  let r = @plan.bound_module(m, @cost.default_cost_model(), None)
  let fb = r.funcs[0]
  match fb.bound {
    @plan.Bound::Bounded(v) => {
      assert_eq(v, fb.cost)
      assert_eq(fb.cost, 2L)
      assert_eq(fb.import_call_cost, 0L)
      assert_eq(fb.reason_pos, -1)
      assert_eq(fb.chain.length(), 0)
    }
    _ => abort("expected bounded")
  }
}

///|
/// §4.3 层级 A：循环的拒绝点带模块绝对偏移，依赖链为自身。
test "bound detail: loop reports offset and self chain" {
  let m = @wasm.decode_module(module_of(b"\x03\x40\x41\x01\x0c\x00\x0b\x0b"))
  let r = @plan.bound_module(m, @cost.default_cost_model(), None)
  let fb = r.funcs[0]
  match fb.bound {
    @plan.Bound::Unbounded(@plan.UnboundReason::Loop) => {
      assert_true(fb.reason_pos >= 0)
      assert_eq(fb.chain.length(), 1)
      assert_eq(fb.chain[0], 0)
    }
    _ => abort("expected Unbounded(Loop)")
  }
}

///|
test "bound detail: import costs propagate through two calls" {
  let input = b"\x00\x61\x73\x6d\x01\x00\x00\x00" +
    b"\x01\x04\x01\x60\x00\x00" +
    b"\x02\x07\x01\x01\x6d\x01\x66\x00\x00" +
    b"\x03\x03\x02\x00\x00" +
    b"\x0a\x0b\x02\x04\x00\x10\x00\x0b\x04\x00\x10\x01\x0b"
  let m = @wasm.decode_module(input)
  let cm = @cost.default_cost_model()
  let report = @plan.bound_module(m, cm, None)
  assert_eq(report.funcs[0].import_call_cost, cm.import_call_cost.to_int64())
  assert_eq(report.funcs[1].import_call_cost, report.funcs[0].import_call_cost)
}
