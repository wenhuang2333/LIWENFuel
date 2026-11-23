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
