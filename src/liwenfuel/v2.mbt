///|
/// LFS-2 硬件无关门面（Doc 02 §2、Doc 08 §3.2）。
///
/// 本文件只做**组合**：把插桩器、独立验证器、静态 WCET 与准入裁决串成
/// 干净的 `Bytes -> Bytes` API。它不导入 `engine`，因此 `wasm`、
/// `wasm-gc`、`js`、`native` 四个后端都能直接加载；Studio v2 的浏览器
/// 核心（`src/web_abi`）在此之上再加一层 JSON 编解码。

///|
/// 对原始模块执行 LFS-2 统一治理插桩，返回治理后字节、`cert-v2`、
/// `OptWitness` 与各维统计。
///
/// 这是 CLI `govern` 与 Studio v2 `web_govern` 的共同入口；调用方仍需
/// 用 [`verify_v2`] 独立复核，不能把生产端结果当作证明。
pub fn govern(
  orig_bytes : Bytes,
  policy : @cost.PolicyIdentity,
  cost? : @cost.CostModel,
) -> @instrument.InstrumentV2Result raise @instrument.InstrumentV2Error {
  match cost {
    Some(cm) => @instrument.instrument_v2(orig_bytes, policy, cost=cm)
    None => @instrument.instrument_v2(orig_bytes, policy)
  }
}

///|
/// 零信任验证一个 LFS-2 计量模块。
///
/// `original` 给出时做 `original-bound` 逆序擦除等价检查；`witness` 用于
/// 复核证明守恒优化。验证器只依赖 `wasm`、`cost`、`cert` 与 `verify`
/// （Red Line 4），不调用本函数所在包的插桩实现。
pub fn verify_v2(
  metered_bytes : Bytes,
  policy : @cost.PolicyIdentity,
  original? : Bytes,
  witness? : @cert.OptWitness,
  cost? : @cost.CostModel,
) -> @verify_v2.VerifyV2Report {
  match cost {
    Some(cm) =>
      @verify_v2.verify_v2(
        metered_bytes,
        original,
        policy,
        witness,
        false,
        cost=cm,
      )
    None =>
      @verify_v2.verify_v2(metered_bytes, original, policy, witness, false)
  }
}

///|
/// 静态 `bound-v2`：仿射循环上界、跨函数 SCC 传播与可解释无界诊断。
pub fn bound_v2(
  orig_bytes : Bytes,
  export_name : String,
  params : Array[@wcet.ParamConstraint],
  stack_mode? : @cost.StackLimitMode,
) -> @wcet.BoundV2Report raise @wcet.WcetError {
  match stack_mode {
    Some(mode) =>
      @wcet.analyze_bound_v2(orig_bytes, export_name, params, stack_mode=mode)
    None => @wcet.analyze_bound_v2(orig_bytes, export_name, params)
  }
}

///|
/// 执行前多维准入裁决。返回报告；`report.exit_code` 为 0（放行）或
/// 20（0 指令拒收）。
pub fn admit_v2(
  report : @wcet.BoundV2Report,
  orig_bytes : Bytes,
  args : Array[Int64],
  budget : @wcet.AdmitV2Budget,
) -> @wcet.AdmitV2Report {
  @wcet.admit_v2(report, orig_bytes, args, budget)
}

///|
/// `gc-restricted-2` 去共模独立线扫（V5）。
///
/// 检查器不导入 `gcprofile` / `plan` / `instrument`；它只从原模块与受检
/// 字节重建 GC 站点、Core 预扣与擦除等价。
pub fn verify_gc_independent(
  orig_bytes : Bytes,
  metered_bytes : Bytes,
  cost? : @cost.CostModel,
) -> @verify_v2.VerifyV2Report {
  let violations : Array[@verify_v2.ViolationV2] = []
  let result = match cost {
    Some(cm) =>
      @verify_v2.verify_gc_v2(
        metered_bytes,
        Some(orig_bytes),
        violations,
        cost=cm,
      )
    None => @verify_v2.verify_gc_v2(metered_bytes, Some(orig_bytes), violations)
  }
  {
    ok: result.checked && violations.length() == 0,
    level: "original-bound",
    violations,
    functions_checked: 0,
    charge_points: result.sites.to_int64(),
    max_segment_cost: 0L,
    erased_sha256: result.erased_sha256,
    cert: None,
    gc_checked: true,
  }
}

///|
/// LFS-2 默认策略（Fuel + Mem/Table 配额 + 栈深 + NaN 净化 + 导入能力 +
/// 证明守恒优化；Trace 默认关闭）。
pub fn default_policy() -> @cost.PolicyIdentity {
  @policy.PolicySpec::default_lfs2().to_identity()
}

///|
/// 解析 `policy-v1` JSON。未知键与类型错误 fail-closed。
pub fn policy_from_json(
  text : String,
) -> @cost.PolicyIdentity raise @policy.PolicyError {
  @policy.PolicySpec::parse_json(text).to_identity()
}

///|
/// 策略实际启用的 Pass 名称，按规范组合序返回。
pub fn enabled_passes(policy : @cost.PolicyIdentity) -> Array[String] {
  @policy.enabled_passes_canonical(policy)
}

///|
/// 一个模块的结构概览，供 Studio v2 的 CFG 视图使用。
pub(all) struct CfgOverview {
  functions : Int32
  regions : Int32
  loops : Int32
  recursive_sccs : Int32
}

///|
/// 用 `src/cfg` 的单趟结构化扫描统计区域、循环与递归 SCC。
pub fn cfg_overview(input : Bytes) -> CfgOverview raise @wasm.LfError {
  let m = @wasm.decode_module(input)
  let call_graph = @cfg.build_call_graph(m.imported_func_count(), m.codes)
  let mut regions = 0
  let mut loops = 0
  for body in m.codes {
    let tree = @cfg.build_region_tree(body.instrs)
    for node in tree.nodes {
      regions = regions + 1
      if node.kind == @cfg.RegionKind::Loop {
        loops = loops + 1
      }
    }
  }
  let mut recursive_sccs = 0
  for flag in call_graph.is_recursive_scc {
    if flag {
      recursive_sccs = recursive_sccs + 1
    }
  }
  { functions: m.codes.length(), regions, loops, recursive_sccs, }
}

///|
/// NaN 格消除的候选站点（`opt-v1` 的只读规划视图）。
pub fn nan_elision_sites(
  instrs : Array[@wasm.Instr],
) -> Array[@cert.ElidedNanSite] {
  @opt.plan_nan_elision(instrs)
}

///|
/// 策略对应的追踪选项；Trace 未启用时返回 `None`。
pub fn trace_options(
  policy : @cost.PolicyIdentity,
  base_offset : Int32,
) -> @trace.TraceOptions? {
  match policy.trace {
    Some(t) => Some(@trace.TraceOptions::from_policy(t, base_offset))
    None => None
  }
}
