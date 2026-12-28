///|
/// V5：`gc-restricted-2` 的独立验证入口（Doc 06 §2.5、Doc 07 §2.2）。
///
/// 生产侧（`gcinst2`）与检查侧曾经共用 `@plan.Planner`，规划器一旦漏掉
/// 零成本动态指令，两侧会同时失明。这里把检查路径切到 `src/verify_v2`
/// 的独立扁平线扫实现：它不导入 `gcprofile`、`plan` 或其他生产端，只从
/// 受检字节重新建立 Core 分段、GC 站点与擦除等价。
///
/// 本包装只负责提供 `gc-restricted-2` 的空策略身份；所有裁决都在
/// `src/verify_v2` 内完成。

///|
/// `gc-restricted-2` 独立验证使用的策略身份：不带 LFS-1 多维策略，
/// 只有 GC 布局与站点约束。
pub fn gc_restricted_2_policy() -> @cost.PolicyIdentity {
  @cost.PolicyIdentity::{
    schema_version: @cost.POLICY_V1_SCHEMA_VERSION,
    fuel: None,
    memory_quota: None,
    table_quota: None,
    stack_depth: None,
    determinism: None,
    capability: None,
    opt: None,
    trace: None,
  }
}

///|
/// 独立复核一对 `gc-restricted-2` 原模块与插桩模块。
pub fn check_gc_instrument_v2_independent(
  orig : Bytes,
  metered : Bytes,
) -> @verify_v2.VerifyV2Report {
  @verify_v2.verify_v2(
    metered,
    Some(orig),
    gc_restricted_2_policy(),
    None,
    true,
  )
}

///|
/// 只凭受检字节做结构级独立复核（没有原始模块绑定）。
pub fn verify_gc_restricted_2_independent(
  metered : Bytes,
  original : Bytes?,
) -> @verify_v2.VerifyV2Report {
  @verify_v2.verify_v2(metered, original, gc_restricted_2_policy(), None, true)
}

///|
/// `receipt_ready` 晋级门槛（Doc 07 §2.2 第 3 条）：V5 独立验证必须通过。
pub fn gc_restricted_2_receipt_ready(orig : Bytes, metered : Bytes) -> Bool {
  let policy = gc_restricted_2_policy()
  if @verify_v2.verify_v2_gc_mode(metered, Some(orig), policy, false).ok {
    return true
  }
  @verify_v2.verify_v2_gc_mode(metered, Some(orig), policy, true).ok
}

///|
/// `gc-restricted-2` 的可选优化与多维策略。
pub(all) struct GcV2Options {
  /// 零松弛精确合并（`B_max = 0`）
  exact_coalesce : Bool
  /// 栈深守卫；只追加全局与辅助块，不触碰线性内存
  stack_depth : @cost.StackDepthPolicy?
  /// NaN 规范化；只重写浮点运算，不触碰线性内存
  determinism : @cost.DeterminismPolicy?
}

///|
/// 默认选项：保持既有 `gc-restricted-2` 行为。
pub fn gc_v2_default_options() -> GcV2Options {
  { exact_coalesce: false, stack_depth: None, determinism: None, }
}

///|
/// 选项对应的策略身份，供独立验证与收据绑定使用。
pub fn gc_v2_policy_identity(opts : GcV2Options) -> @cost.PolicyIdentity {
  {
    schema_version: @cost.POLICY_V1_SCHEMA_VERSION,
    fuel: None,
    memory_quota: None,
    table_quota: None,
    stack_depth: opts.stack_depth,
    determinism: opts.determinism,
    capability: None,
    opt: None,
    trace: None,
  }
}

///|
/// 按选项插桩 `gc-restricted-2`：精确合并、栈深守卫与 NaN 规范化。
pub fn instrument_gc_restricted_2_v2(
  orig : Bytes,
  opts : GcV2Options,
) -> (Bytes, GcInstrument2Report) raise @wasm.LfError {
  let (metered0, report0) = gc_instrument_v2_opts(orig, opts.exact_coalesce)
  if opts.stack_depth is None && opts.determinism is None {
    let ready = gc_restricted_2_receipt_ready(orig, metered0)
    if ready == report0.receipt_ready {
      return (metered0, report0)
    }
    let draft = { ..report0, receipt_ready: ready, report_sha256: "", }
    let report = {
      ..draft,
      report_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())),
    }
    return (metered0, report)
  }
  let metered = gc_v2_apply_policy(metered0, opts)
  let draft = {
    ..report0,
    instrumented_sha256: @cert.sha256_hex(metered),
    report_sha256: "",
  }
  let report = {
    ..draft,
    report_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())),
  }
  (metered, report)
}

///|
/// 对原模块施加栈深与确定性策略，返回重新编码的模块。
fn gc_v2_apply_policy(
  orig : Bytes,
  opts : GcV2Options,
) -> Bytes raise @wasm.LfError {
  let spec : @policy.PolicySpec = { identity: gc_v2_policy_identity(opts), }
  let result = try @policy.apply_policy_bytes_gc(orig, spec) catch {
    e =>
      raise @wasm.LfError::Unsupported(
        "gc-restricted-2 策略叠加失败：" + e.describe(),
        -1,
      )
  } noraise {
    value => value
  }
  @wasm.encode_module(result.rewritten)
}

///|
/// 按选项做独立复核；`exact_coalesce` 选择合并形态。
pub fn check_gc_instrument_v2_independent_opts(
  orig : Bytes,
  metered : Bytes,
  opts : GcV2Options,
) -> @verify_v2.VerifyV2Report raise @wasm.LfError {
  let has_stack = opts.stack_depth is Some(_)
  let has_det = opts.determinism is Some(_)
  if has_stack || has_det {
    // 策略 Pass 在 GC 布局之后追加辅助类型/函数，V5 的定长尾部布局复核
    // 不覆盖这种形态；显式 fail-closed 而不是给出错误的 verified。
    raise @wasm.LfError::Unsupported(
      "V5 GC 复核不支持在 gc-metering-layout-v2 之后叠加策略布局",
      -1,
    )
  }
  @verify_v2.verify_v2_gc_mode(
    metered,
    Some(orig),
    gc_v2_policy_identity(opts),
    opts.exact_coalesce,
  )
}

///|
/// 精确合并输出的独立验证便捷入口。
pub fn verify_gc_restricted_2_coalesced(
  orig : Bytes,
  metered : Bytes,
) -> @verify_v2.VerifyV2Report raise @wasm.LfError {
  check_gc_instrument_v2_independent_opts(orig, metered, {
    exact_coalesce: true,
    stack_depth: None,
    determinism: None,
  })
}
