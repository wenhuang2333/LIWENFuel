///|
/// R-02 / R-03：可比较性模型的反例测试。
///
/// 这些用例守住的是一条容易被“看起来通过”的写法破坏的规则：
/// **观测不到 ≠ 观测一致**。每个用例都构造一种“缺少有效观测”的组合，
/// 断言结论是 `NotComparable`，且不进入通过率分母。

///|
/// 一个同实例观测。
fn same_inst(
  result : String,
  fuel : Int64,
  status : Int32,
) -> @lab.LabObservation {
  {
    engine: "v8",
    engine_version: "1",
    capability: "same_instance",
    ok: true,
    result,
    trapped: false,
    fuel: Some(fuel),
    fuel_phase: @lab.ObservationPhase::PostCallSameInstance,
    status: Some(status),
    status_phase: @lab.ObservationPhase::PostCallSameInstance,
    class: "completed",
    error: "",
  }
}

///|
/// 一个进程级观测：账本来自新实例。
fn proc_per_call(
  result : String,
  fresh_fuel : Int64,
  fresh_status : Int32,
) -> @lab.LabObservation {
  {
    engine: "wasm5",
    engine_version: "1",
    capability: "process_per_call",
    ok: true,
    result,
    trapped: false,
    fuel: Some(fresh_fuel),
    fuel_phase: @lab.ObservationPhase::FreshInstance,
    status: Some(fresh_status),
    status_phase: @lab.ObservationPhase::FreshInstance,
    class: "completed",
    error: "",
  }
}

///|
test "R-02 both sides unobservable is not_comparable, never agreement" {
  // 两个进程级观测（或两个缺账本观测）不能因为“都拿不到”就判一致。
  let a = proc_per_call("3", 100L, 0)
  let b = proc_per_call("3", 100L, 0)
  assert_true(@lab.compare_ledger([a, b]) is @lab.Comparison::NotComparable)
  assert_true(@lab.compare_trap([a, b]) is @lab.Comparison::NotComparable)
}

///|
test "R-02 one side missing ledger is not_comparable" {
  let a = same_inst("3", 42L, 0)
  let b : @lab.LabObservation = {
    engine: "wasm5",
    engine_version: "1",
    capability: "process_per_call",
    ok: true,
    result: "3",
    trapped: false,
    fuel: None,
    fuel_phase: @lab.ObservationPhase::FreshInstance,
    status: None,
    status_phase: @lab.ObservationPhase::FreshInstance,
    class: "completed",
    error: "",
  }
  assert_true(@lab.compare_ledger([a, b]) is @lab.Comparison::NotComparable)
}

///|
test "R-02 fresh-instance read never enters ledger comparison" {
  // 关键场景：两边 fuel 值相同，但一侧来自新实例。仍必须 not_comparable——
  // 因为那不是我刚调用完的那个实例的状态（R-03）。
  let a = same_inst("3", 100L, 0)
  let b = proc_per_call("3", 100L, 0)
  assert_true(@lab.compare_ledger([a, b]) is @lab.Comparison::NotComparable)
}

///|
test "R-02 two same-instance ledgers are comparable and can mismatch" {
  let ok_pair = [same_inst("3", 100L, 0), same_inst("3", 100L, 0)]
  assert_true(@lab.compare_ledger(ok_pair) is @lab.Comparison::Comparable)
  let bad_pair = [same_inst("3", 100L, 0), same_inst("3", 99L, 0)]
  assert_true(@lab.compare_ledger(bad_pair) is @lab.Comparison::Mismatch)
}

///|
test "R-02 execution error is distinct from semantics mismatch" {
  let a = same_inst("3", 100L, 0)
  let b : @lab.LabObservation = {
    engine: "v8",
    engine_version: "1",
    capability: "same_instance",
    ok: false,
    result: "",
    trapped: false,
    fuel: None,
    fuel_phase: @lab.ObservationPhase::PostCallSameInstance,
    status: None,
    status_phase: @lab.ObservationPhase::PostCallSameInstance,
    class: "",
    error: "node exited 1",
  }
  assert_true(@lab.compare_result([a, b]) is @lab.Comparison::ExecutionError)
  assert_true(@lab.compare_ledger([a, b]) is @lab.Comparison::ExecutionError)
}

///|
test "R-02 result comparison ignores ledger entirely" {
  // 返回值一致、账本不可得：result 通过，ledger 不可比较。
  let rows = [
    @lab.make_row("v1", [same_inst("3", 100L, 0), proc_per_call("3", 7L, 0)]),
  ]
  let r = @lab.summarize(rows, ["wasm5", "v8"])
  assert_eq(r.result_pass, 1)
  assert_eq(r.result_measured, 1)
  assert_eq(r.ledger_pass, 0)
  assert_eq(r.ledger_measured, 0)
}

///|
test "R-02 incomparable rows are excluded from pass rate denominators" {
  // 两个向量都不可比较账本：分母为 0，而不是“0/2 失败”。
  let rows = [
    @lab.make_row("a", [same_inst("1", 10L, 0), proc_per_call("1", 1L, 0)]),
    @lab.make_row("b", [same_inst("2", 20L, 0), proc_per_call("2", 2L, 0)]),
  ]
  let r = @lab.summarize(rows, ["wasm5", "v8"])
  assert_eq(r.ledger_measured, 0)
  assert_eq(r.ledger_pass, 0)
  // 账本不可比较时，退出码不受影响（结果都一致）。
  assert_eq(@lab.exit_code_of(r), 0)
}

///|
test "R-02 mismatch in result drives failure exit code" {
  let rows = [
    @lab.make_row("a", [same_inst("1", 10L, 0), same_inst("2", 10L, 0)]),
  ]
  let r = @lab.summarize(rows, ["v8a", "v8b"])
  assert_true(@lab.compare_result(rows[0].obs) is @lab.Comparison::Mismatch)
  assert_eq(@lab.exit_code_of(r), 3)
}

///|
test "R-02 trap-only mismatch drives failure exit code" {
  let a : @lab.LabObservation = {
    engine: "v8a",
    engine_version: "1",
    capability: "same_instance",
    ok: true,
    result: "",
    trapped: true,
    fuel: Some(0L),
    fuel_phase: @lab.ObservationPhase::PostCallSameInstance,
    status: Some(1),
    status_phase: @lab.ObservationPhase::PostCallSameInstance,
    class: "fuel_exhausted",
    error: "",
  }
  let b : @lab.LabObservation = {
    engine: "v8b",
    engine_version: "1",
    capability: "same_instance",
    ok: true,
    result: "",
    trapped: true,
    fuel: Some(0L),
    fuel_phase: @lab.ObservationPhase::PostCallSameInstance,
    status: Some(1),
    status_phase: @lab.ObservationPhase::PostCallSameInstance,
    class: "guest_trap",
    error: "",
  }
  let rows = [@lab.make_row("a", [a, b])]
  let r = @lab.summarize(rows, ["v8a", "v8b"])
  assert_true(@lab.compare_result(rows[0].obs) is @lab.Comparison::Comparable)
  assert_true(@lab.compare_trap(rows[0].obs) is @lab.Comparison::Mismatch)
  assert_eq(@lab.exit_code_of(r), 3)
}

///|
test "R-02 ledger-only mismatch drives failure exit code" {
  let rows = [
    @lab.make_row("a", [same_inst("3", 100L, 0), same_inst("3", 99L, 0)]),
  ]
  let r = @lab.summarize(rows, ["v8a", "v8b"])
  assert_true(@lab.compare_result(rows[0].obs) is @lab.Comparison::Comparable)
  assert_true(@lab.compare_trap(rows[0].obs) is @lab.Comparison::Comparable)
  assert_true(@lab.compare_ledger(rows[0].obs) is @lab.Comparison::Mismatch)
  assert_eq(@lab.exit_code_of(r), 3)
}

///|
test "R-02 trap comparison needs both sides same-instance" {
  let a = same_inst("", 0L, 1)
  let b = proc_per_call("", 0L, 0)
  assert_true(@lab.compare_trap([a, b]) is @lab.Comparison::NotComparable)
  // 两个同实例：可比较。
  let c = same_inst("", 0L, 1)
  assert_true(@lab.compare_trap([a, c]) is @lab.Comparison::Comparable)
}
