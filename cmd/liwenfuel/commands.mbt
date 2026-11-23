///|
/// `instrument` 子命令。
///
/// `in.wasm` 为 `-` 时从标准输入读，`-o -` 写标准输出；为目录时进入批量模式，
/// 逐 `*.wasm` 输出到 `-o <dir>`。输出一律原子写入（路线图 §3.7）。
async fn cmd_instrument(argv : Array[String]) -> Int {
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
/// 插桩单个模块（已读入内容）。返回退出码。
async fn instrument_one(
  path : String,
  out_path : String,
  input : Bytes,
  cfg : @instrument.Config,
  opts : Opts,
) -> Int {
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
  if opts.json {
    println(report)
  } else {
    println("instrumented " + path + " -> " + out_path)
    println("  rule_id=" + rule_id)
    println("  enforcement=" + enforcement_name(cfg.policy) + " max_overrun_fuel=" + result.max_overrun_fuel.to_string())
    println("  charge_points=" + result.charge_points.to_string() + " max_segment_cost=" + result.max_segment_cost.to_string())
    println("  input=" + input.length().to_string() + "B output=" + result.output_bytes.to_string() + "B")
    for w in result.warnings {
      println("  warning: " + w)
    }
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
) -> Int {
  try {
    @fs.create_dir(out_dir)
  } catch {
    _ => ()
  }
  let files = list_files_with_suffix(dir, ".wasm")
  if files.length() == 0 {
    eprintln("no .wasm files in " + dir)
    return 2
  }
  let codes : Array[Int] = []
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
  println("batch: " + files.length().to_string() + " file(s) from " + dir + " -> " + out_dir)
  aggregate_exit(codes)
}

///|
/// `verify` 子命令。
async fn cmd_verify(argv : Array[String]) -> Int {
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
    Some(p) => {
      match read_input_or_stdin(p) {
        Some(b) => Some(b)
        None => return 2
      }
    }
    None => None
  }
  let cfg = @verify.VerifyConfig::{
    exact: opts.exact,
    cost: @cost.default_cost_model(),
    prefix: opts.prefix.unwrap_or("__lf_"),
    check_lazy: opts.policy == Some("bounded-lazy") || opts.policy == Some("bounded_lazy") ||
      opts.policy == Some("lazy"),
    check_points: true,
  }
  let report = @verify.verify(instrumented, original, cfg)
  if opts.json {
    let vs : Array[String] = []
    for v in report.violations {
      vs.push(@facade.violation_json(v.code, v.func, v.offset, v.message))
    }
    println(@facade.verify_report_json(
      report.ok,
      report.verification_level,
      vs,
      report.functions_checked,
      report.charge_points,
      report.max_segment_cost,
      report.erased_sha256,
    ))
  } else if report.ok {
    println("ok: " + report.functions_checked.to_string() + " functions, " +
      report.charge_points.to_string() + " charge points, max_segment_cost=" +
      report.max_segment_cost.to_string())
    println("  verification_level=" + report.verification_level)
    println("  erased_sha256=" + report.erased_sha256)
  } else {
    println("FAILED: " + report.violations.length().to_string() + " violation(s) (verification_level=" + report.verification_level + ")")
    for v in report.violations {
      println("  " + v.code + " func=" + v.func.to_string() + " offset=" + v.offset.to_string() + " " + v.message)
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
fn cmd_inspect(argv : Array[String]) -> Int {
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
      Some(want) => {
        if want == fi {
          for s in fp.segments {
            lines.push("  seg start=" + s.start_index.to_string() + " cost=" + s.cost.to_string() + " offset=" + s.offset.to_string())
          }
        }
      }
      None => ()
    }
    fi = fi + 1
  }
  if opts.json {
    let w = StringBuilder()
    w.write_string("{\n")
    w.write_string("  \"spec\": \"LFS-1\",\n")
    w.write_string("  \"bytes\": " + input.length().to_string() + ",\n")
    w.write_string("  \"functions\": " + m.funcs.length().to_string() + ",\n")
    w.write_string("  \"imported_functions\": " + m.imported_func_count().to_string() + ",\n")
    w.write_string("  \"globals\": " + m.globals.length().to_string() + ",\n")
    w.write_string("  \"exports\": " + m.exports.length().to_string() + ",\n")
    w.write_string("  \"charge_points\": " + total_charge.to_string() + ",\n")
    w.write_string("  \"max_segment_cost\": " + max_seg.to_string() + ",\n")
    w.write_string("  \"rule_id\": " + json_q(@cost.rule_id(cm)) + "\n")
    w.write_string("}\n")
    println(w.to_string())
  } else {
    println("module: " + input.length().to_string() + " bytes")
    println("  functions: " + m.funcs.length().to_string() + " (imported " + m.imported_func_count().to_string() + ")")
    println("  globals: " + m.globals.length().to_string() + "  exports: " + m.exports.length().to_string())
    println("  charge points: " + total_charge.to_string() + "  max_segment_cost: " + max_seg.to_string())
    for l in lines {
      println(l)
    }
  }
  0
}

///|
/// 简单的 JSON 字符串转义（用于 inspect 报告）。
fn json_q(s : String) -> String {
  "\"" + s + "\""
}

///|
/// `cost-table` 子命令。
fn cmd_cost_table(argv : Array[String]) -> Int {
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
    w.write_string("  \"spec\": \"LFS-1\",\n")
    w.write_string("  \"name\": \"cost-v1\",\n")
    w.write_string("  \"rule_id\": " + json_q(rid) + ",\n")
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
      w.write_string("    { \"opcode\": " + info.opcode.to_string() + ", \"name\": \"" + info.name +
        "\", \"cost\": " + c.to_string() + " }")
      first = false
    }
    w.write_string("\n  ]\n}\n")
    println(w.to_string())
  } else {
    println("cost-v1  rule_id=" + rid)
    for info in @wasm.op_table() {
      let c = match cm.static_cost(info.opcode) {
        Some(x) => x
        None => 0
      }
      println("  0x" + @wasm.hex_of(info.opcode) + " " + info.name + " = " + c.to_string())
    }
  }
  0
}

///|
/// `bound` 子命令。
fn cmd_bound(argv : Array[String]) -> Int {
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
  let report = @plan.bound_module(m, @cost.default_cost_model(), opts.export_name)
  // 若给了 --report，写 `liwenfuel.contract`（LFS-1 §4.9）：宿主据此做准入控制。
  match opts.report {
    Some(rp) => {
      let lines = StringBuilder()
      for (name, b) in report.exports {
        match b {
          @plan.Bound::Bounded(v) => {
            lines.write_string("{ \"export\": \"" + name + "\", \"bound\": " + v.to_string() + ", \"kind\": \"Bounded\" }\n")
          }
          @plan.Bound::Unbounded(r) => {
            lines.write_string("{ \"export\": \"" + name + "\", \"bound\": 0, \"kind\": \"Unbounded\", \"reason\": \"" + r.name() + "\" }\n")
          }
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
      @plan.Bound::Bounded(v) => {
        if opts.json {
          println(@facade.bound_bounded_json(name, v, fb.import_call_cost))
        } else {
          let note = if fb.import_call_cost > 0L {
            " (import calls charged " + fb.import_call_cost.to_string() +
            ", host work excluded)"
          } else {
            ""
          }
          println(name + ": Bounded(" + v.to_string() + ")" + note)
        }
      }
      @plan.Bound::Unbounded(r) => {
        if opts.json {
          println(@facade.bound_unbounded_json(name, r.name(), fb.func_index, fb.reason_pos, fb.chain))
        } else {
          let loc = if fb.reason_pos >= 0 {
            " at func " + fb.func_index.to_string() + " offset " + fb.reason_pos.to_string()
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
  }
  if report.exports.length() == 0 {
    eprintln("no matching exported function")
    return 1
  }
  0
}

///|
/// `spec` 子命令：输出机器可读的规则定义（LFS-1 cost-v1）。
///
/// 与 `cost-table` 的区别：这里给出**规则语义**而非逐 opcode 成本——
/// 动态成本公式、操作数解释、失败计费、舍入、检查点与超额上界定义、
/// 以及完整规则摘要。用于第三方按同一份定义复核实现。
fn cmd_spec(argv : Array[String]) -> Int {
  let _ = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  let cm = @cost.default_cost_model()
  let w = StringBuilder()
  w.write_string("{\n")
  w.write_string("  \"spec\": \"LFS-1\",\n")
  w.write_string("  \"tool\": \"liwenfuel@0.1.0\",\n")
  w.write_string("  \"cost_model\": \"cost-v1\",\n")
  w.write_string("  \"rule_id\": " + json_q(@cost.rule_id(cm)) + ",\n")
  w.write_string("  \"rule_sha256\": " + json_q(@cost.rule_sha256(cm)) + ",\n")
  w.write_string("  \"fuel\": { \"signed\": true, \"bits\": 64, \"fuel_max\": 4611686018427387903,\n")
  w.write_string("            \"exhausted_when\": \"F < 0\" },\n")
  w.write_string("  \"opcodes_covered\": " + @wasm.op_table().length().to_string() + ",\n")
  w.write_string("  \"import_call_cost\": " + cm.import_call_cost.to_string() + ",\n")
  w.write_string("  \"dynamic\": [\n")
  w.write_string("    { \"op\": \"memory.grow\", \"formula\": \"200 + 8192 * delta\",\n")
  w.write_string("      \"operand\": \"delta (u32, unsigned), multiply in i64\" },\n")
  w.write_string("    { \"op\": \"memory.fill|copy|init\", \"formula\": \"10 + ceil(n / 8)\",\n")
  w.write_string("      \"operand\": \"n (u32, unsigned); ceil via (n + 7) >> 3\",\n")
  w.write_string("      \"boundary\": \"base only when n = 0\" },\n")
  w.write_string("    { \"op\": \"table.copy|init\", \"formula\": \"10 + n\", \"operand\": \"n (u32, unsigned)\" },\n")
  w.write_string("    { \"op\": \"table.grow|fill\", \"formula\": \"100\",\n")
  w.write_string("      \"note\": \"fixed weight, not scaled with n (LIM-3)\" }\n")
  w.write_string("  ],\n")
  w.write_string("  \"charging\": {\n")
  w.write_string("    \"granularity\": \"segment (basic block)\",\n")
  w.write_string("    \"rule\": \"pre-charge the whole segment before executing its first instruction\",\n")
  w.write_string("    \"failure\": \"grow/size charges are by requested work, independent of success\",\n")
  w.write_string("    \"guest_trap\": \"a mid-segment trap keeps the whole segment pre-charge\"\n")
  w.write_string("  },\n")
  w.write_string("  \"enforcement\": {\n")
  w.write_string("    \"strict\": { \"check\": \"after every segment charge\", \"max_overrun\": 0 },\n")
  w.write_string("    \"bounded_lazy\": {\n")
  w.write_string("      \"check\": \"after charge at check points only\",\n")
  w.write_string("      \"check_points\": \"loop head, function entry, call-bearing segment\",\n")
  w.write_string("      \"max_overrun\": \"max cumulative cost between check points; refused if unprovable\"\n")
  w.write_string("    }\n")
  w.write_string("  },\n")
  w.write_string("  \"verification_levels\": [\"structural\", \"original-bound\"],\n")
  w.write_string("  \"unsupported\": [\"exception handling\", \"GC\", \"multi-memory\", \"SIMD\",\n")
  w.write_string("                   \"atomics/threads\", \"memory64\", \"extended const expr\"]\n")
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
fn cmd_capabilities(argv : Array[String]) -> Int {
  let _ = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  let cm = @cost.default_cost_model()
  let w = StringBuilder()
  w.write_string("{\n")
  w.write_string("  \"tool\": \"liwenfuel@0.1.0\",\n")
  w.write_string("  \"spec\": \"LFS-1\",\n")
  w.write_string("  \"cost_model\": \"cost-v1\",\n")
  w.write_string("  \"rule_id\": " + json_q(@cost.rule_id(cm)) + ",\n")
  w.write_string("  \"rule_sha256\": " + json_q(@cost.rule_sha256(cm)) + ",\n")
  w.write_string("  \"opcodes_covered\": " + @wasm.op_table().length().to_string() + ",\n")
  w.write_string("  \"enforcements\": [\"strict\", \"bounded_lazy\"],\n")
  w.write_string("  \"verification_levels\": [\"structural\", \"original-bound\"],\n")
  w.write_string("  \"engines\": [")
  // 引擎适配器：按 LIWENFUEL_WASM5 是否配置给出。
  let engines = match @env.get_env_var("LIWENFUEL_WASM5") {
    Some(exe) => {
      let eng = @engine.ProcessEngine::new(exe)
      let info = eng.info()
      w.write_string("\n    { \"name\": \"" + info.name + "\", \"version\": \"" + info.version +
        "\", \"capability\": \"process_per_call\", \"can_classify_traps\": false, " +
        "\"can_set_runtime_budget\": false }")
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
