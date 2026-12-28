///|
/// C3：跨组件预算上下文（Doc 07 §3）。
///
/// 宿主在进入组件 B 前，把本级 `remaining_fuel` 与剩余深度限额写入 B 的
/// `__lf_fuel_set` / `__lf_depth_limit_set`；B 返回或 Trap 后，宿主读回
/// B 的 `__lf_fuel_get` 与 `__lf_status`。本文件把这条同步调用协议实现为
/// 一个显式状态机，核心安全不变式是：
///
/// - 进入子帧时先扣除 Canonical ABI lift 成本，再把余额交给子实例；
/// - 退出时余额只能减少（`exit_fuel <= entry_fuel`），绝不因捕获异常或
///   Trap 恢复已消耗燃料；
/// - 每层深度必须显式记账，禁止在跨组件边界重置预算。
///
/// 结构字段与 Doc 07 §3 一一对应。

///|
/// 一次跨组件调用的账本帧。
pub(all) struct ComponentCallFrame {
  /// 组件实例编号
  component_instance : Int32
  /// 被调导出名
  export_name : String
  /// 进入子实例时的燃料余额（即写入 `__lf_fuel_set` 的值）
  entry_fuel : Int64
  /// 从子实例读回的燃料余额；`-1` 表示帧尚未退出
  exit_fuel : Int64
  /// Canonical ABI lift 成本（宿主进入子实例前支付）
  canonical_abi_lift_cost : Int64
  /// Canonical ABI lower 成本（宿主读回结果后支付）
  canonical_abi_lower_cost : Int64
  /// 子实例返回的状态码，与 `G_STATUS` 码表统一
  status : Int32
}

///|
/// 未退出帧的哨兵值。
pub const COMPONENT_FRAME_OPEN : Int64 = -1L

///|
/// 跨组件同步调用共享预算上下文。
pub(all) struct InvocationBudgetContext {
  /// 本次根调用标识
  invocation_id : String
  /// 根燃料预算
  root_fuel_budget : Int64
  /// 当前剩余燃料
  mut remaining_fuel : Int64
  /// 最大栈深
  max_stack_depth : Int32
  /// 当前栈深
  mut current_depth : Int32
  /// 绑定的策略摘要
  policy_sha256 : String
  /// A -> B -> C 每层入口/出口余额账本
  frames : Array[ComponentCallFrame]
}

///|
/// 进入子帧后返回给宿主、用于写入子实例的授权值。
pub(all) struct BudgetGrant {
  /// 写入子实例 `__lf_fuel_set` 的初始燃料
  initial_fuel : Int64
  /// 写入子实例 `__lf_depth_limit_set` 的剩余深度限额
  depth_limit : Int32
}

///|
/// 预算状态机错误。
pub(all) enum BudgetError {
  /// 成本为负
  NegativeCost(String, Int64)
  /// 剩余燃料不足以支付 lift 成本
  FuelExhausted(Int64, Int64)
  /// 超过最大栈深
  StackDepthExceeded(Int32, Int32)
  /// 没有待退出的帧
  NoOpenFrame
  /// 退出帧的实例或导出名不匹配
  FrameMismatch(Int32, Int32, String, String)
  /// 读回的余额大于进入余额
  FuelInflation(Int64, Int64)
  /// 读回余额为负
  NegativeFuel(Int64)
  /// lower 成本超过读回余额
  LowerCostExceedsRemaining(Int64, Int64)
}

///|
/// 新建一个根预算上下文。
pub fn InvocationBudgetContext::new(
  invocation_id : String,
  root_fuel_budget : Int64,
  max_stack_depth : Int32,
  policy_sha256 : String,
) -> InvocationBudgetContext {
  {
    invocation_id,
    root_fuel_budget,
    remaining_fuel: root_fuel_budget,
    max_stack_depth,
    current_depth: 0,
    policy_sha256,
    frames: [],
  }
}

///|
/// 当前未退出的帧数量。
pub fn InvocationBudgetContext::open_frames(
  self : InvocationBudgetContext,
) -> Int32 {
  let mut n = 0
  for frame in self.frames {
    if frame.exit_fuel == COMPONENT_FRAME_OPEN {
      n = n + 1
    }
  }
  n
}

///|
/// 已消耗燃料：`root_fuel_budget - remaining_fuel`。
pub fn InvocationBudgetContext::consumed(
  self : InvocationBudgetContext,
) -> Int64 {
  self.root_fuel_budget - self.remaining_fuel
}

///|
/// 进入一个子组件帧。
///
/// 依次检查成本非负、深度上限与燃料下限，然后扣除 lift 成本、增加深度，
/// 并把扣费后的余额登记为子帧的 `entry_fuel`。
pub fn InvocationBudgetContext::enter_frame(
  self : InvocationBudgetContext,
  component_instance : Int32,
  export_name : String,
  lift_cost : Int64,
) -> Result[BudgetGrant, BudgetError] {
  if lift_cost < 0L {
    return Err(BudgetError::NegativeCost("lift", lift_cost))
  }
  if self.current_depth + 1 > self.max_stack_depth {
    return Err(
      BudgetError::StackDepthExceeded(
        self.current_depth + 1,
        self.max_stack_depth,
      ),
    )
  }
  if self.remaining_fuel < lift_cost {
    return Err(BudgetError::FuelExhausted(lift_cost, self.remaining_fuel))
  }
  self.remaining_fuel = self.remaining_fuel - lift_cost
  self.current_depth = self.current_depth + 1
  let entry = self.remaining_fuel
  self.frames.push({
    component_instance,
    export_name,
    entry_fuel: entry,
    exit_fuel: COMPONENT_FRAME_OPEN,
    canonical_abi_lift_cost: lift_cost,
    canonical_abi_lower_cost: 0L,
    status: 0,
  })
  Ok({
    initial_fuel: entry,
    depth_limit: self.max_stack_depth - self.current_depth,
  })
}

///|
/// 退出一帧：读回子实例的余额与状态，支付 lower 成本。
///
/// Trap 时调用方传入 `exit_fuel = 0` 与 `lower_cost = 0`；无论 `status`
/// 为何，本函数都不会把已消耗的燃料加回去。
pub fn InvocationBudgetContext::exit_frame(
  self : InvocationBudgetContext,
  component_instance : Int32,
  export_name : String,
  exit_fuel : Int64,
  lower_cost : Int64,
  status : Int32,
) -> Result[ComponentCallFrame, BudgetError] {
  if lower_cost < 0L {
    return Err(BudgetError::NegativeCost("lower", lower_cost))
  }
  if exit_fuel < 0L {
    return Err(BudgetError::NegativeFuel(exit_fuel))
  }
  let mut index = self.frames.length() - 1
  let mut found = -1
  while index >= 0 {
    if self.frames[index].exit_fuel == COMPONENT_FRAME_OPEN {
      found = index
      break
    }
    index = index - 1
  }
  if found < 0 {
    return Err(BudgetError::NoOpenFrame)
  }
  let frame = self.frames[found]
  if frame.component_instance != component_instance ||
    frame.export_name != export_name {
    return Err(
      BudgetError::FrameMismatch(
        frame.component_instance,
        component_instance,
        frame.export_name,
        export_name,
      ),
    )
  }
  if exit_fuel > frame.entry_fuel {
    return Err(BudgetError::FuelInflation(frame.entry_fuel, exit_fuel))
  }
  if lower_cost > exit_fuel {
    return Err(BudgetError::LowerCostExceedsRemaining(lower_cost, exit_fuel))
  }
  self.remaining_fuel = exit_fuel - lower_cost
  if self.current_depth > 0 {
    self.current_depth = self.current_depth - 1
  }
  let done : ComponentCallFrame = {
    ..frame,
    exit_fuel,
    canonical_abi_lower_cost: lower_cost,
    status,
  }
  self.frames[found] = done
  Ok(done)
}

///|
/// Trap 路径的便捷退出：余额归零、不支付 lower 成本，绝不退款。
pub fn InvocationBudgetContext::exit_frame_trap(
  self : InvocationBudgetContext,
  component_instance : Int32,
  export_name : String,
  status : Int32,
) -> Result[ComponentCallFrame, BudgetError] {
  self.exit_frame(component_instance, export_name, 0L, 0L, status)
}
