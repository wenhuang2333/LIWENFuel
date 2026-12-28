///|
/// 宿主消费一次受计量调用的结果分类（路线图 R-02）。
///
/// 只靠“是否 trap”不足以判断预算是否生效：业务自身 trap 也会打断调用。
/// 因此结果分四态；当运行时无法在 trap 后可靠读取 `__lf_status` 时，
/// **不得**猜测为耗尽，必须归为 `UnclassifiedTrap` 并丢弃实例。
pub(all) enum CallClass {
  /// 正常结束，得到结果与实际消耗
  Completed
  /// trap 后读回 `__lf_status == 1`，可确认燃料耗尽
  FuelExhausted
  /// trap 后读回 `__lf_status == 0`，是业务自身 trap
  GuestTrap
  /// 发生 trap，但运行时不允许安全读取状态，或状态值无法唯一分类
  UnclassifiedTrap
}

///|
/// 分类结果的稳定名称（稳定字符串，供报告与日志使用）。
pub fn CallClass::name(self : CallClass) -> String {
  match self {
    CallClass::Completed => "completed"
    CallClass::FuelExhausted => "fuel_exhausted"
    CallClass::GuestTrap => "guest_trap"
    CallClass::UnclassifiedTrap => "unclassified_trap"
  }
}

///|
/// 根据一次调用的原始观测进行分类。
///
/// - `trapped`：调用是否以 trap 结束。
/// - `status`：trap 后 `__lf_status()` 的读数；`None` 表示读不到（实例不可再进入、
///   进程已退出、或引擎不提供该导出）。
///
/// 规则（fail-closed）：
/// - 未 trap → `Completed`。
/// - trap 且读到 status == 1 → `FuelExhausted`。
/// - trap 且读到 status == 0 → `GuestTrap`。
/// - trap 且读不到、或 status 不是 0/1 → `UnclassifiedTrap`（绝不猜测为耗尽）。
pub fn classify(trapped : Bool, status : Int32?) -> CallClass {
  if !trapped {
    CallClass::Completed
  } else {
    match status {
      Some(1) => CallClass::FuelExhausted
      Some(0) => CallClass::GuestTrap
      _ => CallClass::UnclassifiedTrap
    }
  }
}

///|
/// 该实例在本次调用后是否必须丢弃。
///
/// 只有正常结束（`Completed`）的实例可以继续复用；任何 trap（耗尽、业务 trap、
/// 不可分类）之后实例状态可能不一致，必须丢弃（路线图 R-02 / R-05）。
pub fn CallClass::must_discard(self : CallClass) -> Bool {
  match self {
    CallClass::Completed => false
    _ => true
  }
}

///|
/// LFS-2 `G_STATUS` 状态码（Doc 02 §3.2）。
pub const STATUS_OK : Int32 = 0

///|
/// CPU 燃料耗尽。
pub const STATUS_FUEL_EXHAUSTED : Int32 = 1

///|
/// 触发确定性调用栈深度上限。
pub const STATUS_STACK_EXCEEDED : Int32 = 2

///|
/// `memory.grow` 超出线性内存配额。
pub const STATUS_MEMORY_QUOTA : Int32 = 3

///|
/// `table.grow` 超出表配额。
pub const STATUS_TABLE_QUOTA : Int32 = 4

///|
/// 运行期能力策略拦截（保留码）。
pub const STATUS_POLICY_TRAP : Int32 = 5

///|
/// LFS-2 的五维 Trap 分类。
///
/// 与 LFS-1 的 [`CallClass`] 并存：旧适配器/测试继续使用四态分类，
/// 新适配器可以在此保留 `G_STATUS == 2..5` 的精确原因。进程级适配器
/// 仍然不得猜测：读不到状态时只能是 `UnclassifiedTrap`。
pub(all) enum CallClassV2 {
  /// 正常结束
  Completed
  /// 燃料耗尽（`G_STATUS == 1`）
  FuelExhausted
  /// 业务自身 trap（`G_STATUS == 0`）
  GuestTrap
  /// 栈深超限（`G_STATUS == 2`）
  StackDepthExceeded
  /// 内存配额超限（`G_STATUS == 3`）
  MemoryQuotaExceeded
  /// 表配额超限（`G_STATUS == 4`）
  TableQuotaExceeded
  /// 运行期能力策略拦截（`G_STATUS == 5`）
  PolicyViolationTrap
  /// trap 但无法读取或识别状态
  UnclassifiedTrap
}

///|
/// 五维分类的稳定名称。
pub fn CallClassV2::name(self : CallClassV2) -> String {
  match self {
    CallClassV2::Completed => "completed"
    CallClassV2::FuelExhausted => "fuel_exhausted"
    CallClassV2::GuestTrap => "guest_trap"
    CallClassV2::StackDepthExceeded => "stack_depth_exceeded"
    CallClassV2::MemoryQuotaExceeded => "memory_quota_exceeded"
    CallClassV2::TableQuotaExceeded => "table_quota_exceeded"
    CallClassV2::PolicyViolationTrap => "policy_violation_trap"
    CallClassV2::UnclassifiedTrap => "unclassified_trap"
  }
}

///|
/// 按 `G_STATUS` 精确分类 LFS-2 调用结果。
///
/// 规则（fail-closed）：
/// - 未 trap → `Completed`；
/// - trap + status 0 → `GuestTrap`（客体自身 trap）；
/// - trap + status 1..5 → 对应维度；
/// - trap + 读不到或未知 status → `UnclassifiedTrap`。
pub fn classify_status_v2(trapped : Bool, status : Int32?) -> CallClassV2 {
  if !trapped {
    return CallClassV2::Completed
  }
  match status {
    Some(0) => CallClassV2::GuestTrap
    Some(1) => CallClassV2::FuelExhausted
    Some(2) => CallClassV2::StackDepthExceeded
    Some(3) => CallClassV2::MemoryQuotaExceeded
    Some(4) => CallClassV2::TableQuotaExceeded
    Some(5) => CallClassV2::PolicyViolationTrap
    _ => CallClassV2::UnclassifiedTrap
  }
}

///|
/// 五维分类后实例是否必须丢弃：只有正常完成可复用。
pub fn CallClassV2::must_discard(self : CallClassV2) -> Bool {
  match self {
    CallClassV2::Completed => false
    _ => true
  }
}

///|
/// 把五维分类投影回 LFS-1 的四态分类。
///
/// `2..5` 在 LFS-1 四态中没有对应项，按“可确认 trap 但不是耗尽/业务 trap”
/// 归入 `UnclassifiedTrap`，绝不伪装成 `FuelExhausted`。
pub fn CallClassV2::to_call_class(self : CallClassV2) -> CallClass {
  match self {
    CallClassV2::Completed => CallClass::Completed
    CallClassV2::FuelExhausted => CallClass::FuelExhausted
    CallClassV2::GuestTrap => CallClass::GuestTrap
    _ => CallClass::UnclassifiedTrap
  }
}
