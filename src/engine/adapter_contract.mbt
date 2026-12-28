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
  result : Int32?
  /// trap 后读到的状态（读不到为 `None`）
  status : Int32?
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
/// 适配器的**显式能力声明**（I-06，第二轮基线决策 §四）。
///
/// 不要用 `runtime = v8` 之类名称去推断能力。名称只说明"是谁"，能力说明
/// "能做什么"。C0–C4 分级据此决定某一级能否执行、还是必须报
/// `NOT_APPLICABLE`——判断依据是能力位，不是运行时名字。
///
/// 一个适配器可以具备其中任意子集。例如 wasm5（进程级）能执行（`same_instance_execution`
/// 为假，因为它每次新起进程）但没有 `post_execution_ledger`；V8 全都有。
pub(all) struct AdapterCapabilities {
  /// 能在同一实例上执行（set → call → get 不变实例）
  same_instance_execution : Bool
  /// 能在调用前设置预算
  pre_execution_budget : Bool
  /// 能读取**该次调用后、同一实例**的账本（fuel/status）
  post_execution_ledger : Bool
  /// 能把 trap 分类为 fuel_exhausted / guest_trap
  trap_classification : Bool
  /// 能施加内存上限（宿主侧）
  memory_limit : Bool
  /// 能施加墙钟上限（宿主侧）
  wall_clock_limit : Bool
}

///|
/// V8 进程内适配器：全部能力。
pub fn v8_capabilities() -> AdapterCapabilities {
  {
    same_instance_execution: true,
    pre_execution_budget: true,
    post_execution_ledger: true,
    trap_classification: true,
    memory_limit: false,
    wall_clock_limit: false,
  }
}

///|
/// wasm5 子进程适配器：进程级。能执行，但不能设预算、不能读后置账本、
/// 不能分类 trap。
pub fn wasm5_capabilities() -> AdapterCapabilities {
  {
    same_instance_execution: false,
    pre_execution_budget: false,
    post_execution_ledger: false,
    trap_classification: false,
    memory_limit: false,
    wall_clock_limit: false,
  }
}

///|
/// wasmoon 子进程适配器：只有语义执行，没有预算、后置账本或 Trap 分类。
pub fn wasmoon_capabilities() -> AdapterCapabilities {
  {
    same_instance_execution: false,
    pre_execution_budget: false,
    post_execution_ledger: false,
    trap_classification: false,
    memory_limit: false,
    wall_clock_limit: false,
  }
}

///|
/// 能力对象是否满足某一测试等级的最低要求。
///
/// 这是 C0–C4 分级的判据：达不到就报 `NOT_APPLICABLE`，而不是硬跑再判失败。
pub fn AdapterCapabilities::meets(
  self : AdapterCapabilities,
  need : AdapterCapabilities,
) -> Bool {
  (!need.same_instance_execution || self.same_instance_execution) &&
  (!need.pre_execution_budget || self.pre_execution_budget) &&
  (!need.post_execution_ledger || self.post_execution_ledger) &&
  (!need.trap_classification || self.trap_classification) &&
  (!need.memory_limit || self.memory_limit) &&
  (!need.wall_clock_limit || self.wall_clock_limit)
}

///|
/// 只声明"需要在同一实例上读后置账本"的能力需求（C2 用）。
pub fn needs_same_instance_ledger() -> AdapterCapabilities {
  {
    same_instance_execution: true,
    pre_execution_budget: true,
    post_execution_ledger: true,
    trap_classification: false,
    memory_limit: false,
    wall_clock_limit: false,
  }
}

///|
/// 只声明"需要能分类 trap"的能力需求（C3 用）。
pub fn needs_trap_classification() -> AdapterCapabilities {
  {
    same_instance_execution: true,
    pre_execution_budget: true,
    post_execution_ledger: false,
    trap_classification: true,
    memory_limit: false,
    wall_clock_limit: false,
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
  status : Int32?,
) -> CallClass {
  if !trapped {
    return CallClass::Completed
  }
  if !capability.can_classify_traps() {
    return CallClass::UnclassifiedTrap
  }
  classify(trapped, status)
}
