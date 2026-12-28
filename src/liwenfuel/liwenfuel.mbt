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
  cost? : @cost.CostModel,
) -> @instrument.InstrumentResult raise @wasm.LfError {
  match cost {
    Some(cm) => @instrument.instrument(input, config, cost=cm)
    None => @instrument.instrument(input, config)
  }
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
  cost? : @cost.CostModel,
) -> (@instrument.InstrumentResult, @verify.VerifyReport) raise @wasm.LfError {
  let cm = cost.unwrap_or(@cost.default_cost_model())
  let result = match cost {
    Some(c) => @instrument.instrument(input, config, cost=c)
    None => @instrument.instrument(input, config)
  }
  // 用策略决定检查点完整性检查：strict 要求每段带检查，bounded-lazy 要求检查点带检查。
  let is_bounded_lazy = match config.policy {
    @instrument.Policy::BoundedLazy => true
    @instrument.Policy::Strict => false
  }
  let cfg = @verify.VerifyConfig::{
    exact: false,
    cost: cm,
    prefix: config.prefix,
    check_lazy: is_bounded_lazy,
    check_points: true,
  }
  let report = @verify.verify(result.bytes, Some(input), cfg)
  (result, report)
}

///|
/// 默认插桩配置，供只使用门面包的调用方直接构造。
pub fn default_config() -> @instrument.Config {
  @instrument.Config::default()
}

///|
/// 用默认配置插桩，不要求调用方导入 `src/instrument`。
pub fn instrument_default(
  input : Bytes,
) -> @instrument.InstrumentResult raise @wasm.LfError {
  @instrument.instrument(input, @instrument.Config::default())
}

///|
/// 用默认配置插桩并立即验证。
pub fn instrument_checked_default(
  input : Bytes,
) -> (@instrument.InstrumentResult, @verify.VerifyReport) raise @wasm.LfError {
  instrument_checked(input, @instrument.Config::default())
}

///|
/// 成本表的 `rule_id`。
pub fn rule_id(cost : @cost.CostModel) -> String {
  @cost.rule_id(cost)
}

///|
/// 静态最坏情况燃料上界。
///
/// `export_name` 为空或不传时汇总所有导出；模块不可解码时抛
/// `@wasm.LfError`。返回值是结构化的 `BoundReport`，不再要求调用方解析
/// CLI 文本。
pub fn bound(
  input : Bytes,
  export_name? : String,
  cost? : @cost.CostModel,
) -> @plan.BoundReport raise @wasm.LfError {
  let decoded = @wasm.decode_module(input)
  @plan.bound_module(
    decoded,
    cost.unwrap_or(@cost.default_cost_model()),
    export_name,
  )
}

///|
/// 逐函数静态上界分析；默认与 `bound` 共用 `cost-v1`。
pub fn analyse(
  input : Bytes,
  cost? : @cost.CostModel,
) -> Array[@plan.BoundResult] raise @wasm.LfError {
  let decoded = @wasm.decode_module(input)
  @plan.analyse_module(decoded, cost.unwrap_or(@cost.default_cost_model()))
}

///|
/// 版本化身份清单（`identity-manifest-v1`）。
pub fn identity_manifest() -> @identity.IdentityManifest {
  @identity.identity_manifest()
}

///|
/// 生成 Coverage Proof；输入为原模块与已计量模块。
pub fn prove_coverage(
  original : Bytes,
  metered : Bytes,
) -> @proof.CoverageProof raise @proof.ProveError {
  @proof.prove_coverage(original, metered)
}

///|
/// 独立复核 Coverage Proof。
pub fn check_coverage(
  proof : @proof.CoverageProof,
  original : Bytes,
  metered : Bytes,
) -> @proof.ProofCheck {
  @proof.check_coverage(proof, original, metered)
}

///|
/// 实验性 `gc-restricted-2` 入口：GC 站点与 Core 指令统一预扣。
///
/// 该 API 随 `gc-cost-v2` 与 `gc-metering-layout-v2` 演进，尚未进入
/// `core-mvp.1` 稳定面；生产准入仍以 CLI 的独立复查为准。
pub fn gc_instrument(
  input : Bytes,
) -> (Bytes, @gcprofile.GcInstrument2Report) raise @wasm.LfError {
  @gcprofile.gc_instrument_v2(input)
}

///|
/// 实验性 `gc-restricted-2` 独立复查。
pub fn gc_check_instrument(
  original : Bytes,
  metered : Bytes,
) -> @gcprofile.GcInstrument2CheckReport raise @wasm.LfError {
  @gcprofile.gc_instrument_check_v2(original, metered)
}

///|
/// 实验性 `gc-restricted-2` Core 计费汇总：(点数, 静态成本)。
pub fn gc_core_charge_summary(
  input : Bytes,
) -> (Int32, Int64) raise @wasm.LfError {
  @gcprofile.gc_core_charge_summary_v2(input)
}

///|
/// 实验性 `gc-restricted-2` 无循环静态上界（`gc-bound-v1`，直线、无环分支或
/// 无环直接调用图）。
///
/// 无上界时不抛错，返回 `kind = "unbounded"` 与 `reason`。
pub fn gc_bound(
  input : Bytes,
  export_name? : String,
) -> @gcprofile.GcBoundReport raise @wasm.LfError {
  match export_name {
    Some(name) => @gcprofile.gc_bound_v2(input, export_name=name)
    None => @gcprofile.gc_bound_v2(input)
  }
}

///|
/// 实验性 Component 外层图读取（`component-graph-v1`）。
///
/// 只解析版本 13 / layer 1 的 Core Module、实例、Alias、Canonical
/// `lift`/`lower` 选项与导出，不执行 Canonical ABI，也不递归解析嵌套组件。
pub fn component_graph(
  input : Bytes,
) -> @component.ComponentGraph raise @component.ComponentError {
  @component.parse_component_graph(input)
}

///|
/// 实验性组件图比较（`component-graph-diff-v1`）。
///
/// 差异路径定位到 Core Module 摘要、实例连线、Alias、Canonical 选项、
/// 导出与嵌套组件字节摘要；结构相同时 `status` 为 `identical`。
pub fn component_graph_diff(
  expected : Bytes,
  actual : Bytes,
) -> @component.ComponentGraphDiff raise @component.ComponentError {
  let a = @component.parse_component_graph(expected)
  let b = @component.parse_component_graph(actual)
  @component.diff_component_graph(a, b)
}
