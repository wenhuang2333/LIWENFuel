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
pub fn classify(trapped : Bool, status : Int?) -> CallClass {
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
