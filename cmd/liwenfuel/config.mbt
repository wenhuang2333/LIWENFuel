///|
/// 由命令行选项构造插桩配置。
pub fn build_config(opts : Opts) -> @instrument.Config raise UsageError {
  let policy = match opts.policy {
    Some(p) =>
      match p {
        // 兼容旧标签 eager/lazy；新名称 strict/bounded-lazy 语义更明确。
        "strict" | "eager" => @instrument.Policy::Strict
        "bounded-lazy" | "bounded_lazy" | "lazy" =>
          @instrument.Policy::BoundedLazy
        _ => raise UsageError("unknown policy: " + p)
      }
    None => @instrument.Policy::Strict
  }
  let emit = match opts.emit {
    Some(e) =>
      match e {
        "inline" => @instrument.Emit::Inline
        // `--emit call`（FR-15）尚未实现；显式拒绝，避免静默降级成 inline（D08）。
        "call" =>
          raise UsageError(
            "--emit call is not implemented yet (FR-15); use --emit inline (the default)",
          )
        _ => raise UsageError("unknown emit: " + e)
      }
    None => @instrument.Emit::Inline
  }
  let dynamic = match opts.dynamic {
    Some(d) =>
      match d {
        "helper" => @instrument.DynamicMode::Helper
        "reject" => @instrument.DynamicMode::Reject
        _ => raise UsageError("unknown dynamic mode: " + d)
      }
    None => @instrument.DynamicMode::Helper
  }
  let start_fuel = match opts.start_fuel {
    Some(v) => v
    None => @instrument.DEFAULT_START_FUEL
  }
  let cert_on = match opts.cert {
    Some("on") | None => true
    Some("off") => false
    Some(other) =>
      raise UsageError("unknown --cert value: " + other + " (use on or off)")
  }
  {
    policy,
    emit,
    start_fuel,
    prefix: opts.prefix.unwrap_or("__lf_"),
    dynamic,
    keep_debug: opts.keep_debug,
    cert: cert_on,
  }
}

///|
/// 策略的显示名（短标签）。
pub fn policy_name(p : @instrument.Policy) -> String {
  match p {
    @instrument.Policy::Strict => "eager"
    @instrument.Policy::BoundedLazy => "lazy"
  }
}

///|
/// 强制级别的稳定名称：`strict` / `bounded_lazy`。
pub fn enforcement_name(p : @instrument.Policy) -> String {
  @instrument.enforcement_name(p)
}

///|
/// 发射模式的显示名。
pub fn emit_name(e : @instrument.Emit) -> String {
  match e {
    @instrument.Emit::Inline => "inline"
    @instrument.Emit::Call => "call"
  }
}

///|
/// 用法错误的可读描述。
pub fn describe_usage(e : UsageError) -> String {
  match e {
    UsageError::UsageError(msg) => msg
  }
}
