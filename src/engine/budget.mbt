///|
/// 宿主侧“预算调用”的完整结果（路线图 R-02 / R-05 / Phase 4）。
///
/// 一次预算调用 = `__lf_fuel_set(budget)` → 调用业务函数 → 读回状态 → 分类；
/// 分类之后按 `must_discard` 决定是否丢弃实例。进程级适配器没有可复用的实例，
/// 因此每一步都是新进程、各自独立；`class` 只反映业务函数所在进程的 trap 与其后
/// 对 `__lf_status` 的独立读取。
pub(all) struct BudgetOutcome {
  /// 分类
  class : CallClass
  /// 业务函数的退出码
  exit_code : Int
  /// 业务函数的标准输出
  stdout : String
  /// trap 后读到的 `__lf_status`（读不到为 `None`）
  status : Int?
}

///|
/// 执行一次预算调用并分类。
///
/// **进程级适配器的分类边界（路线图 R-02）**：本适配器每次调用都新起进程、
/// 新实例。trap 之后，能读到的 `__lf_status` 属于一个**全新实例**（其
/// `G_STATUS` 初值为 0），而不是发生 trap 的那个实例。把它当成 0 会把
/// 燃料耗尽误分类为业务 trap——这正是 R-02 禁止的猜测。
///
/// 因此这里对任何 trap 都返回 `UnclassifiedTrap`：诚实地说“当前适配器无法
/// 可靠分类”。要区分耗尽与业务 trap，需要能在**同一实例**上 trap 后读状态的
/// 适配器（库内嵌），见 `classify` 的四态定义。
pub async fn ProcessEngine::invoke_classified(
  self : ProcessEngine,
  module_path : String,
  func : String,
  args : Array[String],
) -> BudgetOutcome {
  let r = self.invoke(module_path, func, args)
  let trapped = r.exit_code != 0 || r.stdout.contains("Unreachable")
  // 进程级适配器无法观测 trap 实例的状态：一律 None ⇒ UnclassifiedTrap。
  let status : Int? = None
  {
    class: classify(trapped, status),
    exit_code: r.exit_code,
    stdout: r.stdout,
    status,
  }
}
