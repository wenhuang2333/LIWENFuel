///|
/// `instrument` 子命令。
///
/// `in.wasm` 为 `-` 时从标准输入读，`-o -` 写标准输出；为目录时进入批量模式，
/// 逐 `*.wasm` 输出到 `-o <dir>`。输出一律原子写入（路线图 §3.7）。
async fn cmd_instrument(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() < 1 {
    eprintln("usage: liwenfuel instrument <in.wasm|dir|-> -o <out.wasm|dir|->")
    return 1
  }
  let path = opts.positional[0]
  let out_opt = match opts.output {
    Some(o) => o
    None => {
      eprintln("missing -o <out.wasm>")
      return 1
    }
  }
  if stdout_conflict(out_opt, opts) {
    eprintln(
      "cannot write both the module and --report to stdout: " +
      "`-o -` guarantees stdout contains only Wasm bytes. Point --report at a file " +
      "(or omit it), or write the module to a file.",
    )
    return 1
  }
  let cfg = build_config(opts) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  // 批量模式：输入目录 → 输出目录。
  if is_directory(path) {
    return instrument_batch(path, out_opt, cfg, opts)
  }
  let input = match read_input_or_stdin(path) {
    Some(b) => b
    None => return 2
  }
  instrument_one(path, out_opt, input, cfg, opts)
}

///|
/// 两个目的地同时是 stdout 是用法错误：R-10 保证 `-o -` 的 stdout 只有
/// Wasm 字节，报告不能追加在后面。要求调用方把 `--report` 指向文件，或把
/// `-o` 指向文件。
fn stdout_conflict(out_path : String, opts : Opts) -> Bool {
  match opts.report {
    Some(rp) => out_path == "-" && rp == "-"
    None => false
  }
}

///|
/// 插桩单个模块（已读入内容）。返回退出码。
async fn instrument_one(
  path : String,
  out_path : String,
  input : Bytes,
  cfg : @instrument.Config,
  opts : Opts,
) -> Int32 {
  let result = @instrument.instrument(input, cfg) catch {
    e => {
      eprintln(e.describe())
      return exit_code_of(e)
    }
  }
  if !write_output_atomic(out_path, result.bytes) {
    return 4
  }
  let cm = @cost.default_cost_model()
  let rule_id = @cost.rule_id(cm)
  let report = @facade.instrument_report_json(
    rule_id,
    @cost.rule_sha256(cm),
    policy_name(cfg.policy),
    enforcement_name(cfg.policy),
    emit_name(cfg.emit),
    cfg.start_fuel,
    input.length(),
    result.input_functions,
    @cert.sha256_hex(input),
    result.output_bytes,
    result.charge_points,
    result.max_segment_cost,
    result.max_overrun_fuel,
    result.dyn_grow,
    result.dyn_bulk8,
    result.dyn_bulk1,
    result.flat_table_ops,
    result.warnings,
  )
  match opts.report {
    Some(rp) => {
      let _ = write_text_atomic(rp, report)
    }
    None => ()
  }
  // R-10：`-o -` 时 stdout 必须**只有** Wasm 二进制，管道下游才能直接落盘。
  // 报告与状态改为写 stderr；`--json` 也一样（结构化报告不是二进制的一部分）。
  let binary_stdout = out_path == "-"
  let status = StringBuilder()
  if opts.json {
    status.write_string(report)
  } else {
    status.write_string("instrumented " + path + " -> " + out_path + "\n")
    status.write_string("  rule_id=" + rule_id + "\n")
    status.write_string(
      "  enforcement=" +
      enforcement_name(cfg.policy) +
      " max_overrun_fuel=" +
      result.max_overrun_fuel.to_string() +
      "\n",
    )
    status.write_string(
      "  charge_points=" +
      result.charge_points.to_string() +
      " max_segment_cost=" +
      result.max_segment_cost.to_string() +
      "\n",
    )
    status.write_string(
      "  input=" +
      input.length().to_string() +
      "B output=" +
      result.output_bytes.to_string() +
      "B\n",
    )
    for w in result.warnings {
      status.write_string("  warning: " + w + "\n")
    }
  }
  if binary_stdout {
    eprintln(status.to_string())
  } else {
    println(status.to_string())
  }
  0
}

///|
/// 批量插桩：`dir/*.wasm` → `outdir/<name>.<ext>`。
///
/// 单个文件失败不中断其余文件；退出码取最坏值（路线图 §3.7 汇总规则）。
async fn instrument_batch(
  dir : String,
  out_dir : String,
  cfg : @instrument.Config,
  opts : Opts,
) -> Int32 {
  @fs.create_dir(out_dir) catch {
    _ => ()
  }
  let files = list_files_with_suffix(dir, ".wasm")
  if files.length() == 0 {
    eprintln("no .wasm files in " + dir)
    return 2
  }
  let codes : Array[Int32] = []
  for name in files {
    let in_path = dir + "/" + name
    let out_path = out_dir + "/" + name
    let input = match read_input_or_stdin(in_path) {
      Some(b) => b
      None => {
        codes.push(2)
        continue
      }
    }
    let code = instrument_one(in_path, out_path, input, cfg, opts) catch {
      _ => 4
    }
    codes.push(code)
  }
  println(
    "batch: " +
    files.length().to_string() +
    " file(s) from " +
    dir +
    " -> " +
    out_dir,
  )
  aggregate_exit(codes)
}

///|
/// `verify` 子命令。
async fn cmd_verify(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() < 1 {
    eprintln("usage: liwenfuel verify <m.wasm> [--original in.wasm]")
    return 1
  }
  let instrumented = match read_input_or_stdin(opts.positional[0]) {
    Some(b) => b
    None => return 2
  }
  let original = match opts.original {
    Some(p) =>
      match read_input_or_stdin(p) {
        Some(b) => Some(b)
        None => return 2
      }
    None => None
  }
  let cfg = @verify.VerifyConfig::{
    exact: opts.exact,
    cost: @cost.default_cost_model(),
    prefix: opts.prefix.unwrap_or("__lf_"),
    check_lazy: opts.policy == Some("bounded-lazy") ||
    opts.policy == Some("bounded_lazy") ||
    opts.policy == Some("lazy"),
    check_points: true,
  }
  let report = @verify.verify(instrumented, original, cfg)
  if opts.json {
    let vs : Array[String] = []
    for v in report.violations {
      vs.push(@facade.violation_json(v.code, v.func, v.offset, v.message))
    }
    println(
      @facade.verify_report_json(
        report.ok,
        report.verification_level,
        vs,
        report.functions_checked,
        report.charge_points,
        report.max_segment_cost,
        report.erased_sha256,
      ),
    )
  } else if report.ok {
    println(
      "ok: " +
      report.functions_checked.to_string() +
      " functions, " +
      report.charge_points.to_string() +
      " charge points, max_segment_cost=" +
      report.max_segment_cost.to_string(),
    )
    println("  verification_level=" + report.verification_level)
    println("  erased_sha256=" + report.erased_sha256)
  } else {
    println(
      "FAILED: " +
      report.violations.length().to_string() +
      " violation(s) (verification_level=" +
      report.verification_level +
      ")",
    )
    for v in report.violations {
      println(
        "  " +
        v.code +
        " func=" +
        v.func.to_string() +
        " offset=" +
        v.offset.to_string() +
        " " +
        v.message,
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
/// `inspect` 子命令。
fn cmd_inspect(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() < 1 {
    eprintln("usage: liwenfuel inspect <in.wasm>")
    return 1
  }
  let input = match read_input(opts.positional[0]) {
    Some(b) => b
    None => return 2
  }
  let m = @wasm.decode_module(input) catch {
    e => {
      eprintln(e.describe())
      return exit_code_of(e)
    }
  }
  let cm = @cost.default_cost_model()
  let planner = @plan.Planner::new(cm, m.imported_func_count())
  let mut total_charge = 0
  let mut max_seg = 0
  let lines : Array[String] = []
  let mut fi = 0
  while fi < m.codes.length() {
    let fp = planner.plan_func(fi, m.codes[fi])
    total_charge = total_charge + fp.segments.length()
    if fp.max_segment_cost > max_seg {
      max_seg = fp.max_segment_cost
    }
    match opts.segments {
      Some(want) =>
        if want == fi {
          for s in fp.segments {
            lines.push(
              "  seg start=" +
              s.start_index.to_string() +
              " cost=" +
              s.cost.to_string() +
              " offset=" +
              s.offset.to_string(),
            )
          }
        }
      None => ()
    }
    fi = fi + 1
  }
  if opts.json {
    let w = StringBuilder()
    w.write_string("{\n")
    w.write_string("  \"schema_version\": \"report-v1\",\n")
    w.write_string("  \"spec\": \"LFS-1\",\n")
    w.write_string("  \"bytes\": " + input.length().to_string() + ",\n")
    w.write_string("  \"functions\": " + m.funcs.length().to_string() + ",\n")
    w.write_string(
      "  \"imported_functions\": " + m.imported_func_count().to_string() + ",\n",
    )
    w.write_string("  \"globals\": " + m.globals.length().to_string() + ",\n")
    w.write_string("  \"exports\": " + m.exports.length().to_string() + ",\n")
    w.write_string("  \"charge_points\": " + total_charge.to_string() + ",\n")
    w.write_string("  \"max_segment_cost\": " + max_seg.to_string() + ",\n")
    w.write_string("  \"rule_id\": " + json_q(@cost.rule_id(cm)) + "\n")
    w.write_string("}\n")
    println(w.to_string())
  } else {
    println("module: " + input.length().to_string() + " bytes")
    println(
      "  functions: " +
      m.funcs.length().to_string() +
      " (imported " +
      m.imported_func_count().to_string() +
      ")",
    )
    println(
      "  globals: " +
      m.globals.length().to_string() +
      "  exports: " +
      m.exports.length().to_string(),
    )
    println(
      "  charge points: " +
      total_charge.to_string() +
      "  max_segment_cost: " +
      max_seg.to_string(),
    )
    for l in lines {
      println(l)
    }
  }
  0
}

///|
/// 简单的 JSON 字符串转义（用于 inspect 报告）。
fn bool_json(b : Bool) -> String {
  if b {
    "true"
  } else {
    "false"
  }
}

///|
fn json_q(s : String) -> String {
  let out = StringBuilder()
  out.write_char('"')
  let hex = "0123456789abcdef"
  for i in 0..<s.length() {
    let code = s[i].to_int()
    match code {
      0x22 => out.write_string("\\\"")
      0x5C => out.write_string("\\\\")
      0x08 => out.write_string("\\b")
      0x0C => out.write_string("\\f")
      0x0A => out.write_string("\\n")
      0x0D => out.write_string("\\r")
      0x09 => out.write_string("\\t")
      _ =>
        if code < 0x20 {
          out.write_string("\\u00")
          out.write_char(hex[code >> 4].to_int().unsafe_to_char())
          out.write_char(hex[code & 0x0F].to_int().unsafe_to_char())
        } else {
          out.write_char(code.unsafe_to_char())
        }
    }
  }
  out.write_char('"')
  out.to_string()
}

///|
/// `cost-table` 子命令。

///|
/// `cost-table` 子命令：打印逐操作码成本表。
///
/// 同时给出两个数，避免"静态成本 0"被读成"不收费"：
/// - `cost`：成本表里的静态成本（K6 动态指令在这里都是 0）；
/// - `segment_cost`：静态成本 + 动态指令的常数部分，即该指令实际计入所在
///   分段预扣费的金额。只有 `table.grow` / `table.fill` 两者不同（+100）。
fn cmd_cost_table(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  let cm = @cost.default_cost_model()
  let rid = @cost.rule_id(cm)
  if opts.json {
    let w = StringBuilder()
    w.write_string("{\n")
    w.write_string("  \"schema_version\": \"report-v1\",\n")
    w.write_string("  \"spec\": \"LFS-1\",\n")
    w.write_string("  \"name\": \"cost-v1\",\n")
    w.write_string("  \"rule_id\": " + json_q(rid) + ",\n")
    w.write_string(
      "  \"note\": \"`cost` is the static table entry; `segment_cost` adds the constant part of fixed-weight dynamic ops (table.grow/fill: 100)\",\n",
    )
    w.write_string("  \"entries\": [\n")
    let table = @wasm.op_table()
    let mut first = true
    for info in table {
      let c = match cm.static_cost(info.opcode) {
        Some(x) => x
        None => 0
      }
      if !first {
        w.write_string(",\n")
      }
      w.write_string(
        "    { \"opcode\": " +
        info.opcode.to_string() +
        ", \"name\": \"" +
        info.name +
        "\", \"cost\": " +
        c.to_string() +
        ", \"segment_cost\": " +
        cm.segment_cost(info.opcode).to_string() +
        " }",
      )
      first = false
    }
    w.write_string("\n  ]\n}\n")
    println(w.to_string())
  } else {
    println("cost-v1  rule_id=" + rid)
    println(
      "  (segment = static cost + constant part of fixed-weight dynamic ops)",
    )
    for info in @wasm.op_table() {
      let c = match cm.static_cost(info.opcode) {
        Some(x) => x
        None => 0
      }
      let seg = cm.segment_cost(info.opcode)
      let extra = if seg != c {
        "  (segment=" + seg.to_string() + ")"
      } else {
        ""
      }
      println(
        "  0x" +
        @wasm.hex_of(info.opcode) +
        " " +
        info.name +
        " = " +
        c.to_string() +
        extra,
      )
    }
  }
  0
}

///|
/// `bound` 子命令。
async fn cmd_bound(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() < 1 {
    eprintln("usage: liwenfuel bound <in.wasm> [--export NAME]")
    return 1
  }
  let input = match read_input(opts.positional[0]) {
    Some(b) => b
    None => return 2
  }
  let m = @wasm.decode_module(input) catch {
    e => {
      eprintln(e.describe())
      return exit_code_of(e)
    }
  }
  // --symbolic：给出条件上界（表达式 + 约束），而不是一个脱离参数的常数。
  // 决策 I-03：第一版只覆盖"参数 n 决定动态成本规模"这一形态：
  //   constant_base + per_unit * ceil_div(n, per_chunk)
  // 约束由调用方给出（--param "N:lo:hi"），分析器不臆造。
  if opts.symbolic {
    return symbolic_bound_report(m, opts, @cert.digest_hex(input))
  }
  let report = @plan.bound_module(
    m,
    @cost.default_cost_model(),
    opts.export_name,
  )
  for (name, fb) in report.export_details {
    match fb.bound {
      @plan.Bound::Bounded(v) if v < 0L || fb.import_call_cost < 0L => {
        eprintln("bound analysis produced a negative cost for export " + name)
        return 1
      }
      _ => ()
    }
  }
  // 若给了 --report，写 `liwenfuel.contract`（LFS-1 §4.9）：宿主据此做准入控制。
  match opts.report {
    Some(rp) => {
      let lines = StringBuilder()
      for (name, b) in report.exports {
        match b {
          @plan.Bound::Bounded(v) =>
            lines.write_string(
              "{ \"export\": \"" +
              name +
              "\", \"bound\": " +
              v.to_string() +
              ", \"kind\": \"Bounded\" }\n",
            )
          @plan.Bound::Unbounded(r) =>
            lines.write_string(
              "{ \"export\": \"" +
              name +
              "\", \"bound\": 0, \"kind\": \"Unbounded\", \"reason\": \"" +
              r.name() +
              "\" }\n",
            )
        }
      }
      @fs.write_string_to_file(rp, lines.to_string()) catch {
        _ => ()
      }
    }
    None => ()
  }
  for (name, fb) in report.export_details {
    match fb.bound {
      @plan.Bound::Bounded(v) =>
        if opts.json {
          println(@facade.bound_bounded_json(name, v, fb.import_call_cost))
        } else {
          let note = if fb.import_call_cost > 0L {
            " (import calls charged " +
            fb.import_call_cost.to_string() +
            ", host work excluded)"
          } else {
            ""
          }
          println(name + ": Bounded(" + v.to_string() + ")" + note)
        }
      @plan.Bound::Unbounded(r) =>
        if opts.json {
          println(
            @facade.bound_unbounded_json(
              name,
              r.name(),
              fb.func_index,
              fb.reason_pos,
              fb.chain,
            ),
          )
        } else {
          let loc = if fb.reason_pos >= 0 {
            " at func " +
            fb.func_index.to_string() +
            " offset " +
            fb.reason_pos.to_string()
          } else if fb.func_index >= 0 {
            " at func " + fb.func_index.to_string()
          } else {
            ""
          }
          let chs = if fb.chain.length() > 1 {
            let b = StringBuilder()
            let mut k = 0
            for c in fb.chain {
              if k > 0 {
                b.write_string(">")
              }
              b.write_string(c.to_string())
              k = k + 1
            }
            " via " + b.to_string()
          } else {
            ""
          }
          println(name + ": Unbounded(" + r.name() + ")" + loc + chs)
        }
    }
  }
  if report.exports.length() == 0 {
    eprintln("no matching exported function")
    return 1
  }
  0
}

///|
/// 条件上界里一个参数的类型语义。
///
/// 数学表达式只有配上“这个参数在 Wasm 里是什么、怎么解释”才完整：
/// 规模操作数是 i32，按无符号解释，取值范围 0..=2^32-1。Host 把实参
/// 转换成 Wasm 位模式时也必须按同一口径。
priv struct ParamSem {
  index : Int32
  wasm_type : String
  bit_width : Int32
  interpretation : String
  minimum : Int64
  maximum : Int64
}

///|
/// `--symbolic` 形式的 bound 报告。
///
/// 对一个含动态成本指令且声明了参数区间的导出函数，输出条件上界：
///
/// ```json
/// { "export": "process", "bound_type": "conditional",
///   "expression": "(100 + (ceil_div(n0, 8) * 20))",
///   "constraints": "n0 in [0, 1024]",
///   "verification_level": "conditional-bound", ... }
/// ```
///
/// 约束来自 `--param "0:0:1024"`（下标:下界:上界）。**分析器不发明约束**：
/// 没给 `--param` 就报错，因为"调用方永远传合法参数"不是分析器能断言的事实
/// （决策 §2.2）。
async fn symbolic_bound_report(
  m : @wasm.Module,
  opts : Opts,
  input_sha : String,
) -> Int32 {
  let cm = @cost.default_cost_model()
  let exported = match opts.export_name {
    Some(name) => name
    None => {
      // 默认取第一个函数导出
      let mut first = ""
      for e in m.exports {
        if e.kind == 0x00 && first == "" {
          first = e.name
        }
      }
      first
    }
  }
  if exported == "" {
    eprintln("no exported function")
    return 1
  }
  // 收集约束
  let constraints : Array[@symbolic.ParamConstraint] = []
  for p in opts.params {
    match parse_param_spec(p) {
      Some(c) => constraints.push(c)
      None => {
        eprintln("bad --param '" + p + "'; expected idx:lo:hi")
        return 1
      }
    }
  }
  // 不在这里强制“必须给 --param”：没有参数驱动的成本表达式不需要前提；
  // 若表达式确实用到了参数，下面会逐个检查它有没有约束。
  // 分析该函数的符号化成本形态。内部调用递归展开，循环/间接调用/
  // 非参数驱动的动态指令一律拒绝——条件上界必须是真上界，不能是近似。
  let fi = match exported_func_local_index(m, exported) {
    Some(x) => x
    None => {
      eprintln("export not found: " + exported)
      return 1
    }
  }
  let memo : Array[SymShape?] = Array::make(m.codes.length(), None)
  let visiting : Array[Bool] = Array::make(m.codes.length(), false)
  let shape = try analyse_sym_shape(m, cm, fi, memo, visiting) catch {
    e => {
      eprintln("no conditional bound: " + describe_sym(e))
      return 1
    }
  } noraise {
    s => s
  }
  let expr = match shape.dynamic {
    Some(d) => @symbolic.Expr::Add(@symbolic.Expr::Const(shape.static_cost), d)
    None => @symbolic.Expr::Const(shape.static_cost)
  }
  // 约束必须指向真实的 i32 参数，并落在 u32 域内：
  // - 动态指令的规模操作数在 Wasm 里是 i32，按无符号解释；
  // - 负值会被零扩展成接近 2^32 的工作量，数学表达式在那一段不是上界；
  // - 超过 2^32-1 的约束不可能由 i32 实参满足，属于无效前提。
  let param_types = func_param_types(m, fi)
  for c in constraints {
    if c.param_index < 0 || c.param_index >= param_types.length() {
      eprintln(
        "bad --param: n" +
        c.param_index.to_string() +
        " is not a parameter of " +
        exported,
      )
      return 1
    }
    if param_types[c.param_index].to_int() != 0x7F {
      eprintln(
        "bad --param: n" +
        c.param_index.to_string() +
        " is not an i32 parameter",
      )
      return 1
    }
    if c.lo < 0L || c.hi > 4294967295L {
      eprintln(
        "bad --param: n" +
        c.param_index.to_string() +
        " range is outside the u32 domain [0, 4294967295]",
      )
      return 1
    }
  }
  // 表达式里出现的每个参数都必须有调用方给的约束，否则“条件”是缺的。
  let infos : Array[ParamSem] = []
  for p in expr_params(expr) {
    let mut lo : Int64 = 0L
    let mut hi : Int64 = 0L
    let mut first = true
    for c in constraints {
      if c.param_index == p {
        if first {
          lo = c.lo
          hi = c.hi
          first = false
        } else {
          if c.lo > lo {
            lo = c.lo
          }
          if c.hi < hi {
            hi = c.hi
          }
        }
      }
    }
    if first {
      eprintln(
        "no conditional bound: n" +
        p.to_string() +
        " drives the cost but has no --param constraint",
      )
      return 1
    }
    infos.push({
      index: p,
      wasm_type: "i32",
      bit_width: 32,
      interpretation: "unsigned",
      minimum: lo,
      maximum: hi,
    })
  }
  let bound : @symbolic.ConditionalBound = { expr, constraints, }
  let claim = bound.claim()
  let json = build_claim_json(claim, exported, input_sha, infos)
  if opts.json {
    println(json)
  } else {
    println(exported + ": conditional bound")
    println("  expression: " + claim.expression)
    println("  constraints: " + claim.constraints)
    println("  verification_level: " + claim.verification_level)
    println("  expression_hash: " + claim.expression_hash)
    println("  constraint_hash: " + claim.constraint_hash)
    for info in infos {
      println(
        "  parameter n" +
        info.index.to_string() +
        ": " +
        info.wasm_type +
        " " +
        info.interpretation +
        " [" +
        info.minimum.to_string() +
        ", " +
        info.maximum.to_string() +
        "]",
      )
    }
    println("  precondition_enforced: false (caller must validate)")
  }
  // `--report FILE` 写的是可被 `run --under-bound FILE` 读取的 claim：
  // 与 `--json` 同一份 JSON，额外带模块摘要，便于把 claim 绑定到具体模块。
  match opts.report {
    Some(rp) => {
      let _ = write_text_atomic(rp, json + "\n")
    }
    None => ()
  }
  0
}

///|
/// 条件上界 claim 的 JSON（`bound --symbolic --json` 与 `--report` 同源）。
fn build_claim_json(
  claim : @symbolic.BoundClaim,
  exported : String,
  input_sha : String,
  infos : Array[ParamSem],
) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"report-v1\",\n")
  b.write_string("  \"export\": " + json_q(exported) + ",\n")
  b.write_string("  \"module_sha256\": " + json_q(input_sha) + ",\n")
  b.write_string(claim.to_json("  ") + ",\n")
  b.write_string("  \"parameters\": [")
  let mut pi = 0
  for info in infos {
    if pi > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"index\": " +
      info.index.to_string() +
      ", \"wasm_type\": " +
      json_q(info.wasm_type) +
      ", \"bit_width\": " +
      info.bit_width.to_string() +
      ", \"interpretation\": " +
      json_q(info.interpretation) +
      ", \"minimum\": " +
      info.minimum.to_string() +
      ", \"maximum\": " +
      info.maximum.to_string() +
      " }",
    )
    pi = pi + 1
  }
  if pi > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  // 这个上界依赖调用方给出的前提；`run --under-bound` 在调用前校验它，
  // 而 `bound` 只声明它，不冒充“已经检查过”。
  b.write_string("  \"precondition_enforced\": false,\n")
  b.write_string("  \"host_work\": \"excluded\"\n")
  b.write_string("}")
  b.to_string()
}

///|
/// 解析 `idx:lo:hi`。
fn parse_param_spec(s : String) -> @symbolic.ParamConstraint? {
  let parts = split_colon(s)
  if parts.length() != 3 {
    return None
  }
  match (parse_dec(parts[0]), parse_dec(parts[1]), parse_dec(parts[2])) {
    (Some(i), Some(lo), Some(hi)) =>
      if hi < lo {
        None
      } else {
        Some({ param_index: i.to_int(), lo, hi, })
      }
    _ => None
  }
}

///|
/// 按 ':' 切分。
fn split_colon(s : String) -> Array[String] {
  let out : Array[String] = []
  let mut start = 0
  let mut i = 0
  while i < s.length() {
    if s[i].to_int() == 0x3A {
      out.push(s[start:i].to_owned())
      start = i + 1
    }
    i = i + 1
  }
  out.push(s[start:].to_owned())
  out
}

///|
/// 解析十进制整数（含负号）。
fn parse_dec(s : String) -> Int64? {
  if s.length() == 0 {
    return None
  }
  let mut i = 0
  let mut neg = false
  if s[0].to_int() == 0x2D {
    neg = true
    i = 1
  }
  if i >= s.length() {
    return None
  }
  let mut v : Int64 = 0L
  while i < s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      return None
    }
    v = v * 10L + (c - 0x30).to_int64()
    i = i + 1
  }
  Some(if neg { -v } else { v })
}

///|
/// 符号化形态：与参数无关的常数部分 + 参数相关部分。
priv struct SymShape {
  /// 与参数无关的成本合计
  static_cost : Int64
  /// 参数相关部分；`None` 表示成本与参数无关
  dynamic : @symbolic.Expr?
}

///|
/// 形态分析失败的原因。每一种都意味着“无法给出条件上界”，必须拒绝，
/// 而不是回落到一个可能偏小的常数。
priv suberror SymShapeError {
  /// 含循环：执行次数无法静态限定
  SymLoop(Int32)
  /// 含间接调用：目标不在代码内
  SymIndirectCall(Int32)
  /// 调用图成环
  SymRecursion(Int32)
  /// 动态指令的操作数既不是参数也不是常数
  SymDynamicOperand(Int32)
  /// 直接调用的实参无法表达成 caller 的参数表达式（R-07）
  SymCallArgument(Int32)
  /// 成本累加溢出 i64（R-06）
  SymOverflow(Int32)
}

///|
/// 失败原因的可读描述（附模块内字节偏移）。
fn describe_sym(e : SymShapeError) -> String {
  match e {
    SymShapeError::SymLoop(off) => "loop at offset " + off.to_string()
    SymShapeError::SymIndirectCall(off) =>
      "indirect call at offset " + off.to_string()
    SymShapeError::SymRecursion(fi) =>
      "call graph cycle through function " + fi.to_string()
    SymShapeError::SymDynamicOperand(off) =>
      "dynamic cost at offset " +
      off.to_string() +
      " takes its size from a value that is not a parameter or constant"
    SymShapeError::SymCallArgument(off) =>
      "call at offset " +
      off.to_string() +
      " passes an argument that cannot be expressed in the caller's parameters"
    SymShapeError::SymOverflow(off) =>
      "cost accumulation overflows i64 at offset " + off.to_string()
  }
}

///|
/// 这对操作码是否是需要操作数才能计费的动态指令。
///
/// `table.grow` / `table.fill` 不在其中：它们的成本是常数 100，与操作数无关。
fn sym_dynamic_operand_code(code : Int32) -> Bool {
  match code {
    0x40 | 0xFC08 | 0xFC0A | 0xFC0B | 0xFC0C | 0xFC0E => true
    _ => false
  }
}

///|
/// 合并两个可选表达式。
fn combine_expr(a : @symbolic.Expr?, b : @symbolic.Expr?) -> @symbolic.Expr? {
  match (a, b) {
    (None, x) => x
    (x, None) => x
    (Some(x), Some(y)) => Some(@symbolic.Expr::Add(x, y))
  }
}

///|
/// 动态指令的成本拆成“固定部分 + 操作数决定的表达式”。
///
/// 操作数取**紧邻的前一条指令**：Wasm 的栈纪律保证动态指令消耗的最后一个
/// 操作数由上一条指令压入。上一条是 `local.get K`（K 必须是函数参数）时，
/// 成本才能表达成参数表达式；上一条是 `i32.const C` 时，成本是一个已知常数。
/// 其余情况（`i32.mul` 的结果、`block/if` 的 `end` 等）无从得知取值，拒绝。
fn dynamic_term(
  instrs : Array[@wasm.Instr],
  i : Int32,
  param_count : Int32,
) -> (Int64, @symbolic.Expr?)? {
  let code = instrs[i].opcode
  if code == 0xFC0F || code == 0xFC11 {
    // 固定权重：与操作数无关
    return Some((@cost.TABLE_FIXED_COST.to_int64(), None))
  }
  if i == 0 {
    return None
  }
  let prev = instrs[i - 1]
  if prev.opcode == 0x41 {
    // i32.const C：成本是一个可直接代入的常数
    match prev.imm {
      @wasm.Imm::I32(c) =>
        if c < 0 {
          None
        } else {
          Some((@cost.dynamic_cost(code, c.to_int64()), None))
        }
      _ => None
    }
  } else if prev.opcode == 0x20 {
    // local.get K：只有函数参数才有调用方可校验的约束
    match prev.imm {
      @wasm.Imm::Idx(k) =>
        if k < 0 || k >= param_count {
          None
        } else {
          let base = match code {
            0x40 => @cost.GROW_BASE.to_int64()
            _ => @cost.DYN_BASE.to_int64()
          }
          let unit = match code {
            0x40 =>
              // 200 + 8192 * delta
              @symbolic.Expr::MulConst(
                @symbolic.Expr::Param(k),
                @cost.GROW_PER_PAGE.to_int64(),
              )
            0xFC0A | 0xFC0B =>
              // 10 + ceil(n / 8)
              @symbolic.Expr::CeilDiv(@symbolic.Expr::Param(k), 8L)
            _ =>
              // 10 + n
              @symbolic.Expr::Param(k)
          }
          Some((base, Some(unit)))
        }
      _ => None
    }
  } else {
    None
  }
}

///|
/// 读一个函数类型条目的参数类型字节；无法解析时返回空数组。
///
/// 条件上界需要的不只是“第几个参数”，还需要这个参数在 Wasm 里的类型：
/// 只有 i32 参数才能作为 `memory.fill` 等指令的规模操作数，按无符号解释。
fn func_param_types(m : @wasm.Module, fi : Int32) -> Array[Byte] {
  let out : Array[Byte] = []
  if fi < 0 || fi >= m.funcs.length() {
    return out
  }
  let ti = m.funcs[fi]
  if ti < 0 || ti >= m.types.length() {
    return out
  }
  let t = m.types[ti]
  if t.length() < 2 || t[0].to_int() != 0x60 {
    return out
  }
  let mut i = 1
  let mut n = 0
  let mut shift = 0
  while i < t.length() {
    let b = t[i].to_int()
    n = n | ((b & 0x7F) << shift)
    i = i + 1
    if (b & 0x80) == 0 {
      break
    }
    shift = shift + 7
  }
  let mut k = 0
  while k < n && i < t.length() {
    out.push(t[i])
    i = i + 1
    k = k + 1
  }
  out
}

///|
/// 读一个函数类型条目的参数个数；无法解析时返回 0。
fn func_param_count(m : @wasm.Module, fi : Int32) -> Int32 {
  if fi < 0 || fi >= m.funcs.length() {
    return 0
  }
  let ti = m.funcs[fi]
  if ti < 0 || ti >= m.types.length() {
    return 0
  }
  let t = m.types[ti]
  if t.length() < 2 || t[0].to_int() != 0x60 {
    return 0
  }
  let mut i = 1
  let mut n = 0
  let mut shift = 0
  while i < t.length() {
    let b = t[i].to_int()
    n = n | ((b & 0x7F) << shift)
    i = i + 1
    if (b & 0x80) == 0 {
      break
    }
    shift = shift + 7
  }
  n
}

///|
/// 递归分析一个函数的符号化成本形态。
///
/// 与旧实现的区别：旧实现只扫导出函数一层，把内部调用一律按 20 计、把循环
/// 当直线代码，得到的“条件上界”可能远小于实际成本。这里：
/// - 内部调用递归展开（带记忆化与成环检测）；
/// - 循环、间接调用直接拒绝；
/// - 动态指令的操作数必须能追溯到函数参数或常数，否则拒绝。
///
/// 分支按“全部执行”累计（flat 指令序列求和），对直线代码精确、对分支是
/// 上界——方向正确。
fn analyse_sym_shape(
  m : @wasm.Module,
  cm : @cost.CostModel,
  fi : Int32,
  memo : Array[SymShape?],
  visiting : Array[Bool],
) -> SymShape raise SymShapeError {
  if fi < 0 || fi >= m.codes.length() {
    raise SymShapeError::SymIndirectCall(-1)
  }
  match memo[fi] {
    Some(s) => s
    None => {
      if visiting[fi] {
        raise SymShapeError::SymRecursion(fi)
      }
      visiting[fi] = true
      let param_count = func_param_count(m, fi)
      let instrs = m.codes[fi].instrs
      let imported = m.imported_func_count()
      let mut st : Int64 = 0L
      let mut dynpart : @symbolic.Expr? = None
      let mut i = 0
      while i < instrs.length() {
        let instr = instrs[i]
        let code = instr.opcode
        if code == 0x03 {
          raise SymShapeError::SymLoop(instr.offset)
        }
        if code == 0x11 ||
          code == 0x13 ||
          code == 0x14 ||
          code == 0x15 ||
          code == 0xD5 ||
          code == 0xD6 {
          raise SymShapeError::SymIndirectCall(instr.offset)
        }
        if code == 0x10 || code == 0x12 {
          match instr.imm {
            @wasm.Imm::Idx(t) => {
              let lf = t - imported
              if lf >= 0 && lf < m.codes.length() {
                // R-07：callee 的动态表达式写在自己的参数上，必须按调用点
                // 的实参表达式代换后才能合并进 caller。实参无法表达成
                // caller 参数/常数时 fail-closed，不能沿用 callee 的参数名。
                let pcount = func_param_count(m, lf)
                let arg_exprs = match
                  call_arg_exprs(instrs, i, pcount, param_count) {
                  Some(a) => a
                  None => raise SymShapeError::SymCallArgument(instr.offset)
                }
                st = sym_add(st, cm.cost_of(code).to_int64(), instr.offset)
                let callee = analyse_sym_shape(m, cm, lf, memo, visiting)
                st = sym_add(st, callee.static_cost, instr.offset)
                match callee.dynamic {
                  None => ()
                  Some(d) =>
                    match d.substitute(arg_exprs) {
                      Some(x) => dynpart = combine_expr(dynpart, Some(x))
                      None => raise SymShapeError::SymCallArgument(instr.offset)
                    }
                }
              } else {
                // 导入函数：`call` 用固定权重；`return_call` 用自身成本（spec §4.5）
                st = sym_add(
                  st,
                  (if code == 0x10 {
                    cm.import_call_cost
                  } else {
                    cm.cost_of(code)
                  }).to_int64(),
                  instr.offset,
                )
              }
            }
            _ => st = sym_add(st, cm.cost_of(code).to_int64(), instr.offset)
          }
        } else if sym_dynamic_operand_code(code) {
          match dynamic_term(instrs, i, param_count) {
            Some((c, e)) => {
              st = sym_add(st, c, instr.offset)
              dynpart = combine_expr(dynpart, e)
            }
            None => raise SymShapeError::SymDynamicOperand(instr.offset)
          }
        } else {
          st = sym_add(st, cm.segment_cost(code).to_int64(), instr.offset)
        }
        i = i + 1
      }
      visiting[fi] = false
      let s = { static_cost: st, dynamic: dynpart, }
      memo[fi] = Some(s)
      s
    }
  }
}

///|
/// checked 成本累加（R-06）：溢出即“无法给出条件上界”。
fn sym_add(st : Int64, c : Int64, off : Int32) -> Int64 raise SymShapeError {
  if st < 0L || c < 0L || st > 9223372036854775807L - c {
    raise SymShapeError::SymOverflow(off)
  }
  st + c
}

///|
/// 收集直接调用的实参表达式（R-07）。
///
/// Wasm 的栈纪律保证 `call` 的实参由紧邻的前 `pcount` 条指令压入，且顺序
/// 与参数一一对应。这里只接受两种可表示形态：
/// - `local.get K`，K 是 **caller 的参数**；
/// - `i32.const C`（非负常数）。
///
/// 其余（局部变量、算术结果、`block` 的 `end` 等）返回 `None`，由调用方
/// fail-closed。这不是保守到“总是拒绝”：常见的 `g(b)`、`g(0)`、`g(b, a)`
/// 都能给出正确公式。
fn call_arg_exprs(
  instrs : Array[@wasm.Instr],
  call_pos : Int32,
  pcount : Int32,
  caller_params : Int32,
) -> Array[@symbolic.Expr?]? {
  if pcount < 0 || call_pos < pcount {
    return None
  }
  let out : Array[@symbolic.Expr?] = Array::make(pcount, None)
  let mut k = 0
  while k < pcount {
    let x = instrs[call_pos - pcount + k]
    if x.opcode == 0x20 {
      match x.imm {
        @wasm.Imm::Idx(idx) =>
          if idx < 0 || idx >= caller_params {
            return None
          } else {
            out[k] = Some(@symbolic.Expr::Param(idx))
          }
        _ => return None
      }
    } else if x.opcode == 0x41 {
      match x.imm {
        @wasm.Imm::I32(c) =>
          if c < 0 {
            return None
          } else {
            out[k] = Some(@symbolic.Expr::Const(c.to_int64()))
          }
        _ => return None
      }
    } else {
      return None
    }
    k = k + 1
  }
  Some(out)
}

///|
/// 表达式用到的参数下标（去重，升序）。
fn expr_params(e : @symbolic.Expr) -> Array[Int32] {
  let out : Array[Int32] = []
  collect_expr_params(e, out)
  out
}

///|
/// 递归收集参数下标。
fn collect_expr_params(e : @symbolic.Expr, out : Array[Int32]) -> Unit {
  match e {
    @symbolic.Expr::Const(_) => ()
    @symbolic.Expr::Param(i) => if !out.contains(i) { out.push(i) }
    @symbolic.Expr::Add(a, b) | @symbolic.Expr::Sub(a, b) => {
      collect_expr_params(a, out)
      collect_expr_params(b, out)
    }
    @symbolic.Expr::MulConst(a, _) | @symbolic.Expr::CeilDiv(a, _) =>
      collect_expr_params(a, out)
  }
}

///|
/// 取导出函数在 `m.codes` 中的局部下标（导入函数不计入）。
fn exported_func_local_index(m : @wasm.Module, name : String) -> Int32? {
  let n_imp = m.imported_func_count()
  for e in m.exports {
    if e.kind == 0x00 && e.name == name {
      let li = e.index - n_imp
      if li >= 0 && li < m.codes.length() {
        return Some(li)
      }
    }
  }
  None
}

///|
/// `spec` 子命令：输出机器可读的规则定义（LFS-1 cost-v1）。
///
/// 与 `cost-table` 的区别：这里给出**规则语义**而非逐 opcode 成本——
/// 动态成本公式、操作数解释、失败计费、舍入、检查点与超额上界定义、
/// 以及完整规则摘要。用于第三方按同一份定义复核实现。
fn cmd_spec(argv : Array[String]) -> Int32 {
  let _ = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  let cm = @cost.default_cost_model()
  let w = StringBuilder()
  w.write_string("{\n")
  w.write_string("  \"schema_version\": \"report-v1\",\n")
  w.write_string("  \"spec\": \"LFS-1\",\n")
  w.write_string("  \"tool\": \"liwenfuel@0.1.1\",\n")
  w.write_string("  \"cost_model\": \"cost-v1\",\n")
  w.write_string("  \"rule_id\": " + json_q(@cost.rule_id(cm)) + ",\n")
  w.write_string("  \"rule_sha256\": " + json_q(@cost.rule_sha256(cm)) + ",\n")
  w.write_string(
    "  \"fuel\": { \"signed\": true, \"bits\": 64, \"fuel_max\": 4611686018427387903,\n",
  )
  w.write_string("            \"exhausted_when\": \"F < 0\" },\n")
  w.write_string(
    "  \"opcodes_covered\": " + @wasm.op_table().length().to_string() + ",\n",
  )
  w.write_string(
    "  \"import_call_cost\": " + cm.import_call_cost.to_string() + ",\n",
  )
  w.write_string("  \"dynamic\": [\n")
  w.write_string(
    "    { \"op\": \"memory.grow\", \"formula\": \"200 + 8192 * delta\",\n",
  )
  w.write_string(
    "      \"operand\": \"delta (u32, unsigned), multiply in i64\",\n",
  )
  w.write_string(
    "      \"charged_by\": \"F_DYN_GROW before the instruction\" },\n",
  )
  w.write_string(
    "    { \"op\": \"memory.fill|copy\", \"formula\": \"10 + ceil(n / 8)\",\n",
  )
  w.write_string(
    "      \"operand\": \"n (u32, unsigned); ceil via (n + 7) >> 3\",\n",
  )
  w.write_string("      \"boundary\": \"base only when n = 0\",\n")
  w.write_string(
    "      \"charged_by\": \"F_DYN_BULK8 before the instruction\" },\n",
  )
  w.write_string(
    "    { \"op\": \"memory.init|table.init|table.copy\", \"formula\": \"10 + n\",\n",
  )
  w.write_string("      \"operand\": \"n (u32, unsigned)\",\n")
  w.write_string(
    "      \"charged_by\": \"F_DYN_BULK1 before the instruction\" },\n",
  )
  w.write_string("    { \"op\": \"table.grow|fill\", \"formula\": \"100\",\n")
  w.write_string(
    "      \"note\": \"fixed weight, not scaled with n (LIM-3)\",\n",
  )
  w.write_string(
    "      \"charged_by\": \"folded into the segment pre-charge (no helper)\" }\n",
  )
  w.write_string("  ],\n")
  w.write_string("  \"charging\": {\n")
  w.write_string("    \"granularity\": \"segment (basic block)\",\n")
  w.write_string(
    "    \"rule\": \"pre-charge the whole segment before executing its first instruction\",\n",
  )
  w.write_string(
    "    \"fixed_dynamic\": \"table.grow/fill's constant 100 is part of the segment cost\",\n",
  )
  w.write_string(
    "    \"failure\": \"grow/size charges are by requested work, independent of success\",\n",
  )
  w.write_string(
    "    \"guest_trap\": \"a mid-segment trap keeps the whole segment pre-charge\"\n",
  )
  w.write_string("  },\n")
  w.write_string("  \"enforcement\": {\n")
  w.write_string(
    "    \"strict\": { \"check\": \"after every segment charge\", \"max_overrun\": 0 },\n",
  )
  w.write_string("    \"bounded_lazy\": {\n")
  w.write_string("      \"check\": \"after charge at check points only\",\n")
  w.write_string(
    "      \"check_points\": \"loop head, function entry, call-bearing segment\",\n",
  )
  w.write_string(
    "      \"max_overrun\": \"max cumulative cost between check points; refused if unprovable\"\n",
  )
  w.write_string("    }\n")
  w.write_string("  },\n")
  w.write_string(
    "  \"verification_levels\": [\"structural\", \"original-bound\", \"conditional-bound\"],\n",
  )
  w.write_string("  \"cost_models\": [\n")
  let cvs = @cost.cost_model_versions()
  let mut ci = 0
  for v in cvs {
    let st = match v.status {
      @cost.CostModelStatus::Frozen => "frozen"
      @cost.CostModelStatus::Evaluating => "evaluating"
    }
    if ci > 0 {
      w.write_string(",\n")
    }
    w.write_string(
      "    { \"id\": " +
      json_q(v.id) +
      ", \"status\": " +
      json_q(st) +
      ", \"verifier_support\": " +
      json_q(@cost.support_status(v.id)) +
      ", \"table_fee\": " +
      json_q(v.table_fee) +
      " }",
    )
    ci = ci + 1
  }
  w.write_string("\n  ],\n")
  w.write_string(
    "  \"unsupported\": [\"exception handling\", \"GC\", \"multi-memory\", \"SIMD\",\n",
  )
  w.write_string(
    "                   \"atomics/threads\", \"memory64\", \"extended const expr\"]\n",
  )
  w.write_string("}\n")
  println(w.to_string())
  0
}

///|
/// `capabilities` 子命令（路线图 Phase 4）：列出本工具与可用运行时适配器的能力。
///
/// 宿主据此决定能否依赖某个能力：
/// - `can_classify_traps`：能否区分燃料耗尽与业务 trap（需同实例语义）；
/// - `can_set_runtime_budget`：能否在调用前设置运行期预算。
fn cmd_capabilities(argv : Array[String]) -> Int32 {
  let _ = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  let cm = @cost.default_cost_model()
  let w = StringBuilder()
  w.write_string("{\n")
  w.write_string("  \"schema_version\": \"report-v1\",\n")
  w.write_string("  \"tool\": \"liwenfuel@0.1.1\",\n")
  w.write_string("  \"spec\": \"LFS-1\",\n")
  w.write_string("  \"cost_model\": \"cost-v1\",\n")
  w.write_string("  \"rule_id\": " + json_q(@cost.rule_id(cm)) + ",\n")
  w.write_string("  \"rule_sha256\": " + json_q(@cost.rule_sha256(cm)) + ",\n")
  w.write_string(
    "  \"opcodes_covered\": " + @wasm.op_table().length().to_string() + ",\n",
  )
  w.write_string("  \"enforcements\": [\"strict\", \"bounded_lazy\"],\n")
  w.write_string(
    "  \"verification_levels\": [\"structural\", \"original-bound\", \"conditional-bound\"],\n",
  )
  w.write_string("  \"cost_models\": [\n")
  let cvs = @cost.cost_model_versions()
  let mut ci = 0
  for v in cvs {
    let st = match v.status {
      @cost.CostModelStatus::Frozen => "frozen"
      @cost.CostModelStatus::Evaluating => "evaluating"
    }
    if ci > 0 {
      w.write_string(",\n")
    }
    w.write_string(
      "    { \"id\": " +
      json_q(v.id) +
      ", \"status\": " +
      json_q(st) +
      ", \"verifier_support\": " +
      json_q(@cost.support_status(v.id)) +
      ", \"table_fee\": " +
      json_q(v.table_fee) +
      " }",
    )
    ci = ci + 1
  }
  w.write_string("\n  ],\n")
  w.write_string("  \"adapters\": [\n")
  // I-06：能力用显式布尔位声明，不用运行时名字推断。
  let v8c = @engine.v8_capabilities()
  let w5c = @engine.wasm5_capabilities()
  w.write_string(
    "    { \"adapter_id\": \"v8-same-instance\", \"capabilities\": { ",
  )
  w.write_string(
    "\"same_instance_execution\": " +
    bool_json(v8c.same_instance_execution) +
    ", ",
  )
  w.write_string(
    "\"pre_execution_budget\": " + bool_json(v8c.pre_execution_budget) + ", ",
  )
  w.write_string(
    "\"post_execution_ledger\": " + bool_json(v8c.post_execution_ledger) + ", ",
  )
  w.write_string(
    "\"trap_classification\": " + bool_json(v8c.trap_classification) + ", ",
  )
  w.write_string("\"memory_limit\": " + bool_json(v8c.memory_limit) + ", ")
  w.write_string(
    "\"wall_clock_limit\": " + bool_json(v8c.wall_clock_limit) + " } },\n",
  )
  w.write_string(
    "    { \"adapter_id\": \"wasm5-process-per-call\", \"capabilities\": { ",
  )
  w.write_string(
    "\"same_instance_execution\": " +
    bool_json(w5c.same_instance_execution) +
    ", ",
  )
  w.write_string(
    "\"pre_execution_budget\": " + bool_json(w5c.pre_execution_budget) + ", ",
  )
  w.write_string(
    "\"post_execution_ledger\": " + bool_json(w5c.post_execution_ledger) + ", ",
  )
  w.write_string(
    "\"trap_classification\": " + bool_json(w5c.trap_classification) + ", ",
  )
  w.write_string("\"memory_limit\": " + bool_json(w5c.memory_limit) + ", ")
  w.write_string(
    "\"wall_clock_limit\": " + bool_json(w5c.wall_clock_limit) + " } }\n",
  )
  w.write_string("  ],\n")
  w.write_string(
    "  \"conformance_levels\": [\"C0\", \"C1\", \"C2\", \"C3\", \"C4\"],\n",
  )
  w.write_string("  \"engines\": [")
  // 引擎适配器：按 LIWENFUEL_WASM5 是否配置给出。
  let engines = match @env.get_env_var("LIWENFUEL_WASM5") {
    Some(exe) => {
      let eng = @engine.ProcessEngine::new(exe)
      let info = eng.info()
      w.write_string(
        "\n    { \"name\": \"" +
        info.name +
        "\", \"version\": \"" +
        info.version +
        "\", \"capability\": \"process_per_call\", \"can_classify_traps\": false, " +
        "\"can_set_runtime_budget\": false }",
      )
      1
    }
    None => 0
  }
  let _ = engines
  w.write_string("\n  ]\n")
  w.write_string("}\n")
  println(w.to_string())
  0
}
