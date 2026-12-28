///|
/// 宿主侧“预算调用”的完整结果（路线图 R-02 / R-05 / Phase 4）。
///
/// 一次预算调用 = `__lf_fuel_set(budget)` → 调用业务函数 → 读回状态 → 分类；
/// 分类之后按 `must_discard` 决定是否丢弃实例。
///
/// 本结构只承载结果，不依赖任何引擎；执行见 `ProcessEngine::invoke_classified`
/// （native-only，位于 adapter）。
pub(all) struct BudgetOutcome {
  /// 分类
  class : CallClass
  /// 业务函数的退出码
  exit_code : Int32
  /// 业务函数的标准输出
  stdout : String
  /// trap 后读到的 `__lf_status`（读不到为 `None`）
  status : Int32?
}
