///|
/// 运行时适配器契约（路线图 Phase 4）。
///
/// 一个适配器必须能在**同一实例**上完成预算调用序列，或明确声明做不到。
/// 契约把“能不能可靠分类 trap”变成适配器的显式能力，而不是隐含假设。
///
/// 关键区分：
/// - **同实例语义（same-instance）**：适配器能在调用后、同一实例上读 `__lf_status`。
///   只有这类适配器能区分 `fuel_exhausted` 与 `guest_trap`。
/// - **进程级语义（process-per-call）**：每次调用新实例。此时 trap 后读到的是新实例
///   的状态，**不能**用于分类；适配器必须把所有 trap 报为 `unclassified_trap`。
///
/// 适配器必须诚实地声明自己属于哪一类。把进程级适配器冒充同实例会导致把燃料耗尽
/// 误报成业务 trap——这正是 R-02 要禁止的。
pub(all) enum AdapterCapability {
  /// 能在同一实例上设置预算、调用、读取状态
  SameInstance
  /// 每次调用新实例；trap 后状态不可观测
  ProcessPerCall
  /// 完全不支持预算调用（仅能执行模块）
  NoBudget
}

///|
/// 适配器的执行上下文。
pub(all) struct AdapterInfo {
  /// 适配器名称（如 `wasm5`、`v8`）
  name : String
  /// 能力
  capability : AdapterCapability
  /// 引擎/运行时版本（若已知）
  version : String
}

///|
/// 一次受计量调用的结果（适配器无关）。
pub(all) struct AdapterCall {
  /// 四态分类
  class : CallClass
  /// 业务函数返回值（无返回值或 trap 时为 `None`）
  result : Int?
  /// trap 后读到的状态（读不到为 `None`）
  status : Int?
  /// 调用后剩余燃料（读不到为 `None`）
  fuel : Int64?
}

///|
/// 适配器能力的判定：同实例语义才允许分类 trap。
///
/// 返回 `false` 表示该适配器无法可靠区分耗尽与业务 trap，
/// 适配器必须把 trap 报为 `unclassified_trap`。
pub fn AdapterCapability::can_classify_traps(self : AdapterCapability) -> Bool {
  match self {
    AdapterCapability::SameInstance => true
    _ => false
  }
}

///|
/// 按适配器能力与观测结果分类。
///
/// - 同实例适配器：读到 status 即按 0/1 分类；读不到则 `unclassified_trap`。
/// - 进程级适配器：一律 `unclassified_trap`（不得猜测）。
pub fn classify_for(
  capability : AdapterCapability,
  trapped : Bool,
  status : Int?,
) -> CallClass {
  if !trapped {
    return CallClass::Completed
  }
  if !capability.can_classify_traps() {
    return CallClass::UnclassifiedTrap
  }
  classify(trapped, status)
}
