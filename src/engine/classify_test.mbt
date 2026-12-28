///|
/// 路线图 R-02：调用结果四态分类（纯函数部分，不依赖引擎）。
test "R-02 classify: completed / fuel / guest / unclassified" {
  // 未 trap ⇒ Completed
  assert_eq(@engine.classify(false, None).name(), "completed")
  // trap + status 1 ⇒ FuelExhausted
  assert_eq(@engine.classify(true, Some(1)).name(), "fuel_exhausted")
  // trap + status 0 ⇒ GuestTrap
  assert_eq(@engine.classify(true, Some(0)).name(), "guest_trap")
  // trap + 读不到状态 ⇒ UnclassifiedTrap（绝不猜测为耗尽）
  assert_eq(@engine.classify(true, None).name(), "unclassified_trap")
  // trap + 非 0/1 状态 ⇒ 不可分类
  assert_eq(@engine.classify(true, Some(7)).name(), "unclassified_trap")
}

///|
/// 路线图 R-05：只有正常结束的实例可复用；任何 trap 后必须丢弃。
test "R-05 must_discard: only Completed is reusable" {
  assert_false(@engine.CallClass::Completed.must_discard())
  assert_true(@engine.CallClass::FuelExhausted.must_discard())
  assert_true(@engine.CallClass::GuestTrap.must_discard())
  assert_true(@engine.CallClass::UnclassifiedTrap.must_discard())
}

///|
/// 路线图 Phase 4：适配器能力契约。
///
/// 关键点：进程级适配器不能可靠分类 trap（同实例语义才可），
/// 契约把这一点变成显式声明与可测函数。
test "Phase4 adapter capability governs trap classification" {
  // 同实例语义：读到 status 即可区分耗尽与业务 trap
  assert_true(@engine.AdapterCapability::SameInstance.can_classify_traps())
  assert_eq(
    @engine.classify_for(@engine.AdapterCapability::SameInstance, true, Some(1)).name(),
    "fuel_exhausted",
  )
  assert_eq(
    @engine.classify_for(@engine.AdapterCapability::SameInstance, true, Some(0)).name(),
    "guest_trap",
  )
  // 进程级语义：即使传入了 status 也不得使用（可能是新实例的状态）
  assert_false(@engine.AdapterCapability::ProcessPerCall.can_classify_traps())
  assert_eq(
    @engine.classify_for(
      @engine.AdapterCapability::ProcessPerCall,
      true,
      Some(0),
    ).name(),
    "unclassified_trap",
  )
  assert_eq(
    @engine.classify_for(
      @engine.AdapterCapability::ProcessPerCall,
      true,
      Some(1),
    ).name(),
    "unclassified_trap",
  )
  // 未 trap 一律 completed
  assert_eq(
    @engine.classify_for(@engine.AdapterCapability::ProcessPerCall, false, None).name(),
    "completed",
  )
}

///|
test "wasmoon adapter declares no budget, ledger or trap classification" {
  let c = @engine.wasmoon_capabilities()
  assert_false(c.same_instance_execution)
  assert_false(c.pre_execution_budget)
  assert_false(c.post_execution_ledger)
  assert_false(c.trap_classification)
  assert_false(c.memory_limit)
  assert_false(c.wall_clock_limit)
  assert_false(@engine.AdapterCapability::NoBudget.can_classify_traps())
}

///|
test "CM-22 parse_decimal_i64 rejects overflow and accepts Int64 bounds" {
  assert_eq(@engine.parse_decimal_i64("0"), Some(0L))
  assert_eq(
    @engine.parse_decimal_i64("9223372036854775807"),
    Some(9223372036854775807L),
  )
  assert_eq(
    @engine.parse_decimal_i64("-9223372036854775808"),
    Some(-9223372036854775808L),
  )
  assert_eq(@engine.parse_decimal_i64("9223372036854775808"), None)
  assert_eq(@engine.parse_decimal_i64("-9223372036854775809"), None)
  assert_eq(@engine.parse_decimal_i64("99999999999999999999"), None)
  assert_eq(@engine.parse_decimal_i64("000000000000000000000001"), None)
}
