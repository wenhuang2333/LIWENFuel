///|
/// CLI v2 领域命令：`govern` / `verify --v2` / `bound --v2` / `admit` /
/// `trace instrument`（Doc 08 §1）。
///
/// 旧的平铺命令（`instrument`、LFS-1 `verify`、常量 `bound`）保持原语义；
/// 只有显式选择 v2 路径（`--v2`、`govern`、`admit`、`trace`）时才进入本文件。

///|
/// 仅加载 `--policy` 文件（缺省为 LFS-2 默认策略），不用运行期配额标志覆盖。
fn v2_load_policy_base(policy_path : String?) -> @cost.PolicyIdentity? {
  match policy_path {
    Some(path) => {
      let text = try @fs.read_file_to_string(path) catch {
        _ => {
          eprintln("cannot read policy " + path)
          return None
        }
      } noraise {
        t => t
      }
      try @policy.parse_policy_json(text) catch {
        e => {
          eprintln("policy: " + e.describe())
          return None
        }
      } noraise {
        p => Some(p)
      }
    }
    None => Some(@policy.PolicySpec::default_lfs2().to_identity())
  }
}

///|
/// 读取策略文件；`--policy` 缺省时用 LFS-2 默认策略。
fn v2_load_policy(opts : Opts) -> @cost.PolicyIdentity? {
  let mut policy = match v2_load_policy_base(opts.policy) {
    Some(p) => p
    None => return None
  }
  // opt-v1 覆盖。
  if opts.no_opt {
    policy = { ..policy, opt: None, }
  } else {
    match opts.opt_slack {
      Some(slack) => {
        if slack < 0L || slack > MAX_COALESCE_SLACK {
          eprintln(
            "--opt-slack must be in [0, " + MAX_COALESCE_SLACK.to_string() + "]",
          )
          return None
        }
        policy = {
          ..policy,
          opt: Some(
            match policy.opt {
              Some(opt) => { ..opt, max_coalesce_slack: slack, }
              None =>
                @cost.OptPolicyIdentity::{
                  coalesce: true,
                  max_coalesce_slack: slack,
                  loop_consolidate: true,
                  leaf_stack_elision: true,
                  nan_lattice_elision: true,
                }
            },
          ),
        }
      }
      None => ()
    }
  }
  // 栈深模式。
  match opts.stack_mode {
    Some(name) => {
      let mode = match name {
        "unit_depth" => @cost.StackLimitMode::UnitDepth
        "weighted_frame" => @cost.StackLimitMode::WeightedFrame
        _ => {
          eprintln(
            "unknown --stack-mode '" +
            name +
            "'; use unit_depth or weighted_frame",
          )
          return None
        }
      }
      policy = {
        ..policy,
        stack_depth: Some(
          match policy.stack_depth {
            Some(s) => { ..s, mode, }
            None =>
              @cost.StackDepthPolicy::{
                mode,
                max_limit: 256,
                elide_leaf: false,
              }
          },
        ),
      }
    }
    None => ()
  }
  // 内存 / 表配额覆盖。
  match opts.mem_pages {
    Some(pages) => {
      if pages < 0L || pages > 65536L {
        eprintln("--mem-pages out of range [0, 65536]")
        return None
      }
      policy = {
        ..policy,
        memory_quota: Some(
          match policy.memory_quota {
            Some(q) => { ..q, max_pages: pages.to_int(), }
            None =>
              @cost.MemoryQuotaPolicy::{
                max_pages: pages.to_int(),
                on_exceed: @cost.QuotaExceedAction::TrapStatus,
                enforce_static_initial: true,
              }
          },
        ),
      }
    }
    None => ()
  }
  match opts.tbl_elems {
    Some(elems) => {
      if elems < 0L || elems > 2147483647L {
        eprintln("--tbl-elems out of range [0, 2147483647]")
        return None
      }
      policy = {
        ..policy,
        table_quota: Some(
          match policy.table_quota {
            Some(q) => { ..q, max_elems: elems.to_int(), }
            None =>
              @cost.TableQuotaPolicy::{
                max_elems: elems.to_int(),
                on_exceed: @cost.QuotaExceedAction::TrapStatus,
              }
          },
        ),
      }
    }
    None => ()
  }
  if opts.forbid_floats {
    policy = {
      ..policy,
      determinism: Some(
        match policy.determinism {
          Some(d) => { ..d, forbid_floats: true, }
          None =>
            @cost.DeterminismPolicy::{
              canonicalize_nan: true,
              reject_nondet_imports: false,
              reject_mutable_imported_globals: false,
              forbid_floats: true,
            }
        },
      ),
    }
  }
  Some(policy)
}

///|
/// 验证报告的 JSON。
fn v2_verify_json(report : @verify_v2.VerifyV2Report) -> String {
  let b = StringBuilder()
  b.write_string("{")
  b.write_string("\"schema_version\":\"verify-v2\"")
  b.write_string(",\"ok\":" + (if report.ok { "true" } else { "false" }))
  b.write_string(",\"level\":" + json_q(report.level))
  b.write_string(",\"violations\":[")
  let mut first = true
  for v in report.violations {
    if !first {
      b.write_string(",")
    }
    first = false
    b.write_string("{")
    b.write_string("\"code\":" + json_q(v.code))
    b.write_string(",\"name\":" + json_q(@verify_v2.violation_v2_name(v.code)))
    b.write_string(",\"func_index\":" + v.func_index.to_string())
    b.write_string(",\"instr_offset\":" + v.instr_offset.to_string())
    b.write_string(",\"detail\":" + json_q(v.detail))
    b.write_string("}")
  }
  b.write_string("]")
  b.write_string(
    ",\"functions_checked\":" + report.functions_checked.to_string(),
  )
  b.write_string(",\"charge_points\":" + report.charge_points.to_string())
  b.write_string(",\"max_segment_cost\":" + report.max_segment_cost.to_string())
  b.write_string(",\"erased_sha256\":" + json_q(report.erased_sha256))
  b.write_string(
    ",\"gc_checked\":" + (if report.gc_checked { "true" } else { "false" }),
  )
  match report.cert {
    Some(cert) =>
      b.write_string(",\"cert_v2\":" + @cert.encode_certificate_v2(cert))
    None => b.write_string(",\"cert_v2\":null")
  }
  b.write_string("}")
  b.to_string()
}

///|
/// `liwenfuel govern`：一次完成策略插桩、优化、自检与证书输出。
async fn cmd_govern(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel govern <in.wasm|-> -o <out.wasm> [--policy FILE] [--opt-slack N] [--no-opt] [--witness FILE] [--cert-out FILE] [--json]",
    )
    return 1
  }
  let path = opts.positional[0]
  let out_path = opts.output.unwrap_or("-")
  if opts.json && out_path == "-" {
    eprintln(
      "cannot print the JSON report and the governed module to standard output",
    )
    return 1
  }
  let input = match read_input_or_stdin(path) {
    Some(b) => b
    None => return 2
  }
  let policy = match v2_load_policy(opts) {
    Some(p) => p
    None => return 2
  }
  let governed = try @facade.govern(input, policy) catch {
    e => {
      eprintln("govern: " + e.describe())
      return 2
    }
  } noraise {
    r => r
  }
  let verify = @facade.verify_v2(
    governed.bytes,
    policy,
    original=input,
    witness=governed.witness,
  )
  // CM-20 / MC-07：必须先通过 verify_v2 再落盘，避免留下未经验证的制品。
  if verify.ok {
    if !write_output_atomic(out_path, governed.bytes) {
      eprintln("cannot write the governed module")
      return 2
    }
    match opts.witness {
      Some(path_out) =>
        if !write_text_atomic(
            path_out,
            @cert.encode_opt_witness(governed.witness),
          ) {
          eprintln("cannot write the opt-witness")
          return 2
        }
      None => ()
    }
    match opts.cert_out {
      Some(path_out) =>
        if !write_text_atomic(
            path_out,
            @cert.encode_certificate_v2(governed.cert),
          ) {
          eprintln("cannot write the certificate")
          return 2
        }
      None => ()
    }
  }
  if opts.json {
    let b = StringBuilder()
    b.write_string("{")
    b.write_string("\"schema_version\":\"govern-v2\"")
    b.write_string(",\"ok\":" + (if verify.ok { "true" } else { "false" }))
    b.write_string(",\"output\":" + json_q(out_path))
    b.write_string(",\"cert_v2\":" + @cert.encode_certificate_v2(governed.cert))
    b.write_string(
      ",\"opt_witness\":" + json_q(@cert.encode_opt_witness(governed.witness)),
    )
    b.write_string(",\"enabled_passes\":[")
    let mut first = true
    for p in @policy.enabled_passes_canonical(policy) {
      if !first {
        b.write_string(",")
      }
      first = false
      b.write_string(json_q(p))
    }
    b.write_string("]")
    b.write_string(",\"verify_initial\":" + v2_verify_json(verify))
    b.write_string("}")
    println(b.to_string())
  } else {
    println("govern: " + (if verify.ok { "ok" } else { "FAILED" }))
    println("  output: " + out_path)
    println(
      "  enabled_passes: " + @policy.enabled_passes_canonical(policy).join(","),
    )
    println(
      "  verify: " +
      (if verify.ok { "ok" } else { "FAILED" }) +
      " level=" +
      verify.level,
    )
    for v in verify.violations {
      println("  " + v.code + " " + v.detail)
    }
  }
  if verify.ok {
    0
  } else {
    3
  }
}

///|
/// 选择性地带上 original / witness 调用 facade 验证。
fn v2_run_verify(
  input : Bytes,
  policy : @cost.PolicyIdentity,
  original : Bytes?,
  witness : @cert.OptWitness?,
) -> @verify_v2.VerifyV2Report {
  match (original, witness) {
    (Some(o), Some(w)) =>
      @facade.verify_v2(input, policy, original=o, witness=w)
    (Some(o), None) => @facade.verify_v2(input, policy, original=o)
    (None, Some(w)) => @facade.verify_v2(input, policy, witness=w)
    (None, None) => @facade.verify_v2(input, policy)
  }
}

///|
/// `verify --v2`：自动识别 cert-v2 并执行 V1–V4（可选 V5）。
async fn cmd_verify_v2(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel verify --v2 <m.wasm|-> [--original FILE] [--policy FILE] [--witness FILE] [--json]",
    )
    return 1
  }
  let path = opts.positional[0]
  let input = match read_input_or_stdin(path) {
    Some(b) => b
    None => return 2
  }
  let original : Bytes? = match opts.original {
    Some(p) => {
      if path == "-" && p == "-" {
        eprintln("module and --original cannot both read standard input")
        return 1
      }
      match read_input_or_stdin(p) {
        Some(b) => Some(b)
        None => return 2
      }
    }
    None => None
  }
  let policy = match v2_load_policy(opts) {
    Some(p) => p
    None => return 2
  }
  let witness : @cert.OptWitness? = match opts.witness {
    Some(p) => {
      let text = try @fs.read_file_to_string(p) catch {
        _ => {
          eprintln("cannot read the opt-witness " + p)
          return 2
        }
      } noraise {
        t => t
      }
      let w = try @cert.parse_opt_witness_strict(text) catch {
        _ => {
          eprintln("invalid opt-witness JSON: " + p)
          return 2
        }
      } noraise {
        value => value
      }
      Some(w)
    }
    None => None
  }
  let report = v2_run_verify(input, policy, original, witness)
  if opts.json {
    println(v2_verify_json(report))
  } else if report.ok {
    println(
      "ok: level=" +
      report.level +
      " functions=" +
      report.functions_checked.to_string() +
      " charge_points=" +
      report.charge_points.to_string(),
    )
  } else {
    println("FAILED: level=" + report.level)
    for v in report.violations {
      println(
        "  " +
        v.code +
        " func=" +
        v.func_index.to_string() +
        " offset=" +
        v.instr_offset.to_string() +
        " " +
        v.detail,
      )
    }
  }
  if report.ok {
    0
  } else {
    3
  }
}

///|
/// 解析 `--param N:lo:hi`。
fn parse_param_constraints(
  specs : Array[String],
) -> Array[@wcet.ParamConstraint]? {
  let out : Array[@wcet.ParamConstraint] = []
  for spec in specs {
    let parts : Array[String] = []
    for part in spec.split(":") {
      parts.push(part.to_owned())
    }
    if parts.length() != 3 {
      eprintln("invalid --param '" + spec + "'; expected N:lo:hi")
      return None
    }
    let idx = match parse_i64_text(parts[0]) {
      Some(v) =>
        if v < 0L || v > 2147483647L {
          eprintln("parameter index out of range in --param '" + spec + "'")
          return None
        } else {
          v
        }
      None => {
        eprintln("invalid parameter index in --param '" + spec + "'")
        return None
      }
    }
    let lo = match parse_i64_text(parts[1]) {
      Some(v) => v
      None => {
        eprintln("invalid lower bound in --param '" + spec + "'")
        return None
      }
    }
    let hi = match parse_i64_text(parts[2]) {
      Some(v) => v
      None => {
        eprintln("invalid upper bound in --param '" + spec + "'")
        return None
      }
    }
    if hi < lo {
      eprintln("invalid range (hi < lo) in --param '" + spec + "'")
      return None
    }
    out.push({ param_idx: idx.to_int(), min: lo, max: hi, })
  }
  Some(out)
}

///|
/// `bound --v2`：仿射循环 / 跨函数 SCC 的静态最坏上界。
async fn cmd_bound_v2(input : Bytes, opts : Opts) -> Int32 {
  let export_name = match opts.export_name {
    Some(name) => name
    None => {
      eprintln("bound --v2 requires --export NAME")
      return 1
    }
  }
  let params = match parse_param_constraints(opts.params) {
    Some(p) => p
    None => return 1
  }
  let stack_mode : @cost.StackLimitMode? = match opts.stack_mode {
    Some("weighted_frame") => Some(@cost.StackLimitMode::WeightedFrame)
    Some("unit_depth") | None => None
    Some(other) => {
      eprintln("unknown --stack-mode '" + other + "'")
      return 1
    }
  }
  let report = match stack_mode {
    Some(mode) =>
      try
        @wcet.analyze_bound_v2(input, export_name, params, stack_mode=mode)
      catch {
        e => {
          eprintln("bound-v2: " + wcet_error_text(e))
          return 2
        }
      } noraise {
        r => r
      }
    None =>
      try @wcet.analyze_bound_v2(input, export_name, params) catch {
        e => {
          eprintln("bound-v2: " + wcet_error_text(e))
          return 2
        }
      } noraise {
        r => r
      }
  }
  let text = @wcet.encode_bound_v2_json(report)
  match opts.report {
    Some(path) =>
      if !write_text_atomic(path, text) {
        eprintln("cannot write the bound-v2 report")
        return 2
      }
    None => ()
  }
  if opts.json {
    println(text)
  } else {
    println("bound-v2: " + report.status + " export=" + report.export_name)
    match report.fuel_poly {
      Some(poly) => println("  fuel_poly: " + poly)
      None => ()
    }
    match report.fuel_upper {
      Some(v) => println("  fuel_upper: " + v.to_string())
      None => ()
    }
    match report.max_depth {
      Some(v) => println("  max_depth: " + v.to_string())
      None => ()
    }
    match report.max_mem_pages {
      Some(v) => println("  max_mem_pages: " + v.to_string())
      None => ()
    }
    for p in report.loop_proofs {
      println(
        "  loop func=" +
        p.func_index.to_string() +
        " iv=local#" +
        p.iv_local.to_string() +
        " bound=" +
        p.bound_expr +
        " step=" +
        p.step.to_string(),
      )
    }
    match report.explanation {
      Some(e) => println("  unbounded: " + e.reason_code + " " + e.detail)
      None => ()
    }
  }
  if report.status == "bounded" {
    0
  } else {
    3
  }
}

///|
/// `WcetError` 的可读文本（该类型没有 describe）。
fn wcet_error_text(e : @wcet.WcetError) -> String {
  match e {
    @wcet.WcetDecode(m) => "decode: " + m
    @wcet.WcetExportNotFound(m) =>
      if m.has_prefix("export not found: ") {
        m
      } else {
        "export not found: " + m
      }
    @wcet.WcetAnalysisFailed(m) => "analysis failed: " + m
    @wcet.WcetJson(m) => "json: " + m
  }
}

///|
/// `liwenfuel admit`：0 指令执行前的多维准入裁决。
async fn cmd_admit(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  let bound_path = match opts.bound_file {
    Some(p) => p
    None => {
      eprintln(
        "usage: liwenfuel admit --bound FILE --original FILE --arg V [--arg V]... [--fuel N] [--depth N] [--mem-pages N] [--json]",
      )
      return 1
    }
  }
  let original_path = match opts.original {
    Some(p) => {
      if opts.positional.length() != 0 {
        eprintln("unexpected positional argument: " + opts.positional[0])
        return 1
      }
      p
    }
    None =>
      if opts.positional.length() == 1 {
        opts.positional[0]
      } else {
        eprintln("admit requires --original FILE")
        return 1
      }
  }
  let bound_text = try @fs.read_file_to_string(bound_path) catch {
    _ => {
      eprintln("cannot read the bound-v2 report " + bound_path)
      return 2
    }
  } noraise {
    t => t
  }
  let bound = try @wcet.parse_bound_v2_json(bound_text) catch {
    e => {
      eprintln("bound-v2: " + wcet_error_text(e))
      return 2
    }
  } noraise {
    r => r
  }
  match bound.fuel_upper {
    Some(v) if v < 0L => {
      eprintln("bound-v2: fuel_upper must be non-negative")
      return 2
    }
    _ => ()
  }
  match bound.fuel_poly {
    Some(poly) =>
      match parse_i64_checked(poly) {
        Some(v) if v < 0L => {
          eprintln("bound-v2: fuel_poly must be non-negative")
          return 2
        }
        _ => ()
      }
    None => ()
  }
  match bound.max_depth {
    Some(d) if d < 0 => {
      eprintln("bound-v2: max_depth must be non-negative")
      return 2
    }
    _ => ()
  }
  match bound.max_mem_pages {
    Some(p) if p < 0L => {
      eprintln("bound-v2: max_mem_pages must be non-negative")
      return 2
    }
    _ => ()
  }
  let original = match read_input_or_stdin(original_path) {
    Some(b) => b
    None => return 2
  }
  let args : Array[Int64] = []
  for text in opts.args {
    match parse_i64_text(text) {
      Some(v) => args.push(v)
      None => {
        eprintln("invalid --arg '" + text + "'; expected a decimal integer")
        return 1
      }
    }
  }
  let fuel_budget = opts.fuel.unwrap_or(0L)
  let depth_budget = opts.depth_limit.unwrap_or(0)
  let mem_budget = opts.mem_pages.unwrap_or(0L)
  if fuel_budget < 0L || depth_budget < 0 || mem_budget < 0L {
    eprintln("admit budgets must be non-negative")
    return 1
  }
  let budget : @wcet.AdmitV2Budget = {
    fuel: fuel_budget,
    depth: depth_budget,
    mem_pages: mem_budget,
  }
  let report = @wcet.admit_v2(bound, original, args, budget)
  println(@wcet.encode_admit_v2_json(report))
  report.exit_code
}

///|
/// `trace` 组：`trace instrument`。
async fn cmd_trace_instrument(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel trace instrument <in.wasm|-> -o <out.wasm> [--mode digest|bitmap] [--json]",
    )
    return 1
  }
  let path = opts.positional[0]
  let out_path = opts.output.unwrap_or("-")
  if opts.json && out_path == "-" {
    eprintln("cannot print JSON and the traced module to standard output")
    return 1
  }
  let input = match read_input_or_stdin(path) {
    Some(b) => b
    None => return 2
  }
  let mode = match opts.mode {
    Some(m) => m
    None => opts.trace.unwrap_or("digest")
  }
  if mode != "digest" && mode != "bitmap" {
    eprintln("unknown trace mode '" + mode + "'; use digest or bitmap")
    return 1
  }
  let base = match v2_load_policy(opts) {
    Some(p) => p
    None => return 2
  }
  let policy = {
    ..base,
    trace: Some(@cost.TracePolicyIdentity::{
      enabled: true,
      mode,
      include_edges: true,
    }),
  }
  let governed = try @facade.govern(input, policy) catch {
    e => {
      eprintln("trace instrument: " + e.describe())
      return 2
    }
  } noraise {
    r => r
  }
  if mode == "digest" {
    let verify = @facade.verify_v2(
      governed.bytes,
      policy,
      original=input,
      witness=governed.witness,
    )
    if !verify.ok {
      if opts.json {
        println(v2_verify_json(verify))
      } else {
        eprintln("trace instrument: verify_v2 FAILED level=" + verify.level)
        for v in verify.violations {
          eprintln("  " + v.code + " " + v.detail)
        }
      }
      return 3
    }
  } else {
    // ABI v2 currently supports verify_v2 only for digest trace mode.
    eprintln(
      "trace instrument: warning: bitmap trace is outside verify_v2 V1 scope (digest only)",
    )
  }
  if !write_output_atomic(out_path, governed.bytes) {
    eprintln("cannot write the traced module")
    return 2
  }
  if opts.json {
    println(
      "{\"schema_version\":\"trace-instrument-v1\",\"ok\":true,\"mode\":" +
      json_q(mode) +
      ",\"trace_sites\":" +
      governed.stats.trace_sites.to_string() +
      ",\"output\":" +
      json_q(out_path) +
      "}",
    )
  } else {
    println("trace instrument: ok")
    println("  mode: " + mode)
    println("  trace_sites: " + governed.stats.trace_sites.to_string())
    println("  output: " + out_path)
  }
  0
}

///|
/// 违规列表的 JSON 片段（不含外层方括号）。
fn gc_violations_json(vs : Array[@verify_v2.ViolationV2]) -> String {
  let b = StringBuilder()
  let mut first = true
  for v in vs {
    if !first {
      b.write_string(",")
    }
    first = false
    b.write_string("{")
    b.write_string("\"code\":" + json_q(v.code))
    b.write_string(",\"name\":" + json_q(@verify_v2.violation_v2_name(v.code)))
    b.write_string(",\"func_index\":" + v.func_index.to_string())
    b.write_string(",\"instr_offset\":" + v.instr_offset.to_string())
    b.write_string(",\"detail\":" + json_q(v.detail))
    b.write_string("}")
  }
  b.to_string()
}
