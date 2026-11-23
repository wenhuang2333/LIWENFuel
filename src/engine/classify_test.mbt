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
