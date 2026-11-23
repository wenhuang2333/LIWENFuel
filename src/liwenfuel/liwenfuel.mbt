///|
/// LIWENFuel 门面 API（DOC-07 §7.2）。
///
/// 宿主侧使用约定（DOC-07 §7.2）：每次调用导出函数前先 `__lf_fuel_set(budget)`；
/// 调用返回后用 `budget − __lf_fuel_get()` 读取实际消耗；捕获 trap 后读
/// `__lf_status`，为 1 即耗尽，并丢弃该实例。
///
/// 本包只处理 `Bytes`，文件与进程能力留在 `cmd`。

///|
/// 内建成本模型 `cost-v1`。
pub fn default_cost_model() -> @cost.CostModel {
  @cost.default_cost_model()
}

///|
/// 对模块注入计量。
pub fn instrument(
  input : Bytes,
  config : @instrument.Config,
) -> @instrument.InstrumentResult raise @wasm.LfError {
  @instrument.instrument(input, config)
}

///|
/// 独立验证一个已计量模块。
pub fn verify(
  instrumented : Bytes,
  original? : Bytes,
  cost? : @cost.CostModel,
) -> @verify.VerifyReport {
  let cfg = @verify.VerifyConfig::{
    exact: false,
    cost: cost.unwrap_or(@cost.default_cost_model()),
    prefix: "__lf_",
    check_lazy: false,
    check_points: true,
  }
  @verify.verify(instrumented, original, cfg)
}

///|
/// 插桩并立即验证，返回 (结果, 报告)。
pub fn instrument_checked(
  input : Bytes,
  config : @instrument.Config,
) -> (@instrument.InstrumentResult, @verify.VerifyReport) raise @wasm.LfError {
  let result = @instrument.instrument(input, config)
  // 用策略决定检查点完整性检查：strict 要求每段带检查，bounded-lazy 要求检查点带检查。
  let is_bounded_lazy = match config.policy {
    @instrument.Policy::BoundedLazy => true
    @instrument.Policy::Strict => false
  }
  let cfg = @verify.VerifyConfig::{
    exact: false,
    cost: @cost.default_cost_model(),
    prefix: config.prefix,
    check_lazy: is_bounded_lazy,
    check_points: true,
  }
  let report = @verify.verify(result.bytes, Some(input), cfg)
  (result, report)
}

///|
/// 成本表的 `rule_id`。
pub fn rule_id(cost : @cost.CostModel) -> String {
  @cost.rule_id(cost)
}
