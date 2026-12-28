///|
/// `OptWitness` 统一编排（Doc 04 §3，ADR-104）。
///
/// 本文件把 Pass 1–4 的规划结果汇总成规范 `@cert.OptWitness`。它**不**修改
/// 字节码：指令重写由 `src/instrument/instrument_v2.mbt` 使用同一份计划完成，
/// 验证器只读取 `OptWitness` 并做 $O(N)$ 独立校验。
///
/// ## 两套下标的边界（Phase 3 的 `verify_v2` 必须按此实现）
///
/// - `coalesced_regions` 的下标指向 **pre-Fuel 函数体**（Pass 2–4 之后、
///   Pass 5 之前的 `M3`）。验证器先逆序擦除 Trace 与 Fuel，得到 `M3` 后用
///   这些下标定位区域。
/// - `elided_nan_sites` 的下标指向 **原始（pre-NaN）函数体**（Pass 2 是第一个
///   修改函数体的 Pass）。验证器在扫描带 `call $__lf_canon_*` 的 `M1` 时，
///   通过跳过已识别的规范化调用对来恢复原始指令序号。

///|
/// 单函数的优化计划。
pub(all) struct FuncOptPlan {
  /// 绝对函数索引（导入函数在前）
  func_index : Int32
  /// Fuel 计划（含合并区域）
  fuel : OptFuelPlan
  /// 省略的 NaN 规范化站点（原始体下标）
  nan_sites : Array[@cert.ElidedNanSite]
  /// 是否消除栈守卫
  elided_leaf : Bool
  /// 调用方预留的直接叶被调余量
  leaf_margin : Int32
}

///|
/// 整个模块的优化计划。
pub(all) struct OptPlanResult {
  /// 规范优化见证
  witness : @cert.OptWitness
  /// 按定义函数顺序排列的单函数计划
  per_func : Array[FuncOptPlan]
  /// 规范序已启用 Pass（来自 `src/policy`）
  enabled_passes : Array[String]
}

///|
/// 编排 Pass 1–4 的规划。`pre_fuel_bodies` 是 Pass 2–4 重写后的函数体，
/// 其指令下标就是 `CoalesceRegion` 采用的下标空间。
pub fn plan_optimizations(
  mod : @wasm.Module,
  policy : @cost.PolicyIdentity,
  orig_bodies : Array[@wasm.FuncBody],
  pre_fuel_bodies : Array[@wasm.FuncBody],
  _weights : Array[Int32],
  leaf_plan : LeafStackPlan,
  cm : @cost.CostModel,
  strict_exact_trap~ : Bool = false,
) -> OptPlanResult {
  let n_imp = mod.imported_func_count()
  let opt = policy.opt
  let has_fuel = match policy.fuel {
    Some(_) => true
    None => false
  }
  let max_slack = match opt {
    Some(o) => o.max_coalesce_slack
    None => 0L
  }
  let enable_coalesce = has_fuel &&
    (match opt {
      Some(o) => o.coalesce
      None => false
    })
  let enable_loop = has_fuel &&
    (match opt {
      Some(o) => o.loop_consolidate
      None => false
    })
  let nan_lattice = match opt {
    Some(o) => o.nan_lattice_elision
    None => false
  }
  let canonicalize = match policy.determinism {
    Some(d) => d.canonicalize_nan
    None => false
  }
  let (bounded_lazy, max_seg_policy) = match policy.fuel {
    Some(f) => (f.enforcement == "bounded_lazy", f.max_segment_cost)
    None => (false, 0L)
  }
  let per_func : Array[FuncOptPlan] = []
  let witness_funcs : Array[@cert.FuncOptWitness] = []
  let mut fi = 0
  while fi < pre_fuel_bodies.length() {
    let abs = n_imp + fi
    let fuel = plan_fuel(
      pre_fuel_bodies[fi].instrs,
      cm,
      n_imp,
      max_slack,
      max_seg_policy,
      strict_exact_trap,
      enable_coalesce,
      enable_loop,
      bounded_lazy,
    )
    let nan_sites = if canonicalize && nan_lattice && fi < orig_bodies.length() {
      plan_nan_elision(orig_bodies[fi].instrs)
    } else {
      let empty : Array[@cert.ElidedNanSite] = []
      empty
    }
    let elided = if abs >= 0 && abs < leaf_plan.elided.length() {
      leaf_plan.elided[abs]
    } else {
      false
    }
    let margin = if abs >= 0 && abs < leaf_plan.leaf_margins.length() {
      leaf_plan.leaf_margins[abs]
    } else {
      0
    }
    per_func.push({
      func_index: abs,
      fuel,
      nan_sites,
      elided_leaf: elided,
      leaf_margin: margin,
    })
    witness_funcs.push({
      func_index: abs,
      coalesced_regions: fuel.regions,
      elided_leaf_stack: elided,
      leaf_callee_margin: margin,
      elided_nan_sites: nan_sites,
    })
    fi = fi + 1
  }
  let witness : @cert.OptWitness = {
    schema_version: @cert.OPT_WITNESS_SCHEMA_VERSION,
    max_coalesce_slack: max_slack,
    functions: witness_funcs,
  }
  {
    witness,
    per_func,
    enabled_passes: @policy.enabled_passes_canonical(policy),
  }
}
