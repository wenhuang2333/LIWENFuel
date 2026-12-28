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
  if opts.positional.length() != 1 {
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
    Some(rp) =>
      if !write_text_atomic(rp, report) {
        eprintln("cannot write the instrument report to " + rp)
        return 2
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
  if opts.v2 {
    return cmd_verify_v2(argv)
  }
  if opts.positional.length() != 1 {
    eprintln("usage: liwenfuel verify <m.wasm> [--original in.wasm]")
    return 1
  }
  let instrumented = match read_input_or_stdin(opts.positional[0]) {
    Some(b) => b
    None => return 2
  }
  let original = match opts.original {
    Some(p) => {
      if opts.positional[0] == "-" && p == "-" {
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
/// 校验模块的内存/表 limits（与 Wasm 2.0 实现上限及 Int32 配额口径一致）。
fn validate_module_limits(m : @wasm.Module) -> String? {
  let mems = try @wasm.decode_memory_limits(m) catch {
    e => return Some(e.describe())
  } noraise {
    xs => xs
  }
  for lim in mems {
    if lim.is_mem64 {
      return Some("LF-E002 memory64 is not supported")
    }
    let min = lim.min.to_int64() & 0xFFFFFFFFL
    if min > 65536L {
      return Some(
        "LF-E001 memory initial pages " +
        min.to_string() +
        " exceed Wasm limit 65536",
      )
    }
    match lim.max {
      Some(mx_raw) => {
        let mx = mx_raw.to_int64() & 0xFFFFFFFFL
        if mx > 65536L {
          return Some(
            "LF-E001 memory maximum pages " +
            mx.to_string() +
            " exceed Wasm limit 65536",
          )
        }
        if min > mx {
          return Some(
            "LF-E001 memory initial pages " +
            min.to_string() +
            " exceed maximum " +
            mx.to_string(),
          )
        }
      }
      None => ()
    }
  }
  let tbls = try @wasm.decode_table_limits(m) catch {
    e => return Some(e.describe())
  } noraise {
    xs => xs
  }
  for lim in tbls {
    let min = lim.min.to_int64() & 0xFFFFFFFFL
    if min > 2147483647L {
      return Some(
        "LF-E001 table initial elements " +
        min.to_string() +
        " exceed limit 2147483647",
      )
    }
    match lim.max {
      Some(mx_raw) => {
        let mx = mx_raw.to_int64() & 0xFFFFFFFFL
        if mx > 2147483647L {
          return Some(
            "LF-E001 table maximum elements " +
            mx.to_string() +
            " exceed limit 2147483647",
          )
        }
        if min > mx {
          return Some(
            "LF-E001 table initial elements " +
            min.to_string() +
            " exceed maximum " +
            mx.to_string(),
          )
        }
      }
      None => ()
    }
  }
  None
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
  if opts.positional.length() != 1 {
    eprintln("usage: liwenfuel inspect <in.wasm> [--analysis --json]")
    return 1
  }
  if opts.analysis &&
    (!opts.json || opts.segments is Some(_) || opts.policy is Some(_)) {
    eprintln("--analysis requires --json and describes the default strict plan")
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
  match validate_module_limits(m) {
    Some(msg) => {
      eprintln(msg)
      return 2
    }
    None => ()
  }
  let cm = @cost.default_cost_model()
  let planner = @plan.Planner::new(cm, m.imported_func_count())
  let mut total_charge = 0
  let mut max_seg = 0
  let lines : Array[String] = []
  let plans : Array[@plan.FuncPlan] = []
  let mut fi = 0
  while fi < m.codes.length() {
    let fp = planner.plan_func(fi, m.codes[fi])
    if opts.analysis {
      plans.push(fp)
    }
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
    w.write_string("  \"rule_id\": " + json_q(@cost.rule_id(cm)))
    if opts.analysis {
      w.write_string(",\n  \"analysis\": ")
      write_inspect_analysis(w, input, m, cm, plans)
    }
    w.write_string("\n")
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
/// Serialize the default strict plan using absolute offsets in the original wasm.
fn write_inspect_analysis(
  w : StringBuilder,
  input : Bytes,
  m : @wasm.Module,
  cm : @cost.CostModel,
  plans : Array[@plan.FuncPlan],
) -> Unit {
  let op_index = @wasm.OpIndex::new()
  let bounds = @plan.bound_module(m, cm, None)
  let sha = @cert.sha256_hex(input)
  w.write_string(
    "{\"source_sha256\": \"\{sha}\", \"policy\": \"strict\", \"functions\": [",
  )
  for i in 0..<plans.length() {
    if i > 0 {
      w.write_char(',')
    }
    let fp = plans[i]
    let body = m.codes[i]
    let detail = bounds.funcs[i]
    w.write_string("\n    {\"code_index\": \{i}, \"segments\": [")
    for j in 0..<fp.segments.length() {
      if j > 0 {
        w.write_char(',')
      }
      let s = fp.segments[j]
      w.write_string(
        "{\"start_index\": \{s.start_index}, \"length\": \{s.length}, \"cost\": \{s.cost}, \"offset\": \{s.offset}, \"is_entry\": \{s.is_entry}, \"is_loop_head\": \{s.is_loop_head}, \"check_after_charge\": true}",
      )
    }
    w.write_string("], \"dynamic_sites\": [")
    let mut first = true
    for (index, opcode) in fp.dynamic_sites {
      let helper = match op_index.get(opcode) {
        Some(info) =>
          match info.dyn_kind() {
            Some(Grow) => "grow"
            Some(Bulk8) => "bulk8"
            Some(Bulk1) => "bulk1"
            None => continue
          }
        None => continue
      }
      if !first {
        w.write_char(',')
      }
      first = false
      let offset = body.instrs[index].offset
      w.write_string(
        "{\"index\": \{index}, \"offset\": \{offset}, \"helper\": \"\{helper}\"}",
      )
    }
    w.write_string("], \"worst_path\": ")
    match detail.bound {
      Bounded(value) =>
        w.write_string(
          "{\"result\": \"Bounded\", \"bound\": \{value}, \"import_call_cost\": \{detail.import_call_cost}}",
        )
      Unbounded(reason) =>
        w.write_string(
          "{\"result\": \"Unbounded\", \"reason\": \{json_q(reason.name())}, \"offset\": \{detail.reason_pos}}",
        )
    }
    w.write_char('}')
  }
  w.write_string("\n  ]}")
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
  let raw = @utf8.encode(s).to_array()
  let out : Array[Byte] = [b'"']
  let hex = "0123456789abcdef"
  let mut i = 0
  while i < raw.length() {
    let code = raw[i].to_int()
    match code {
      0x22 => {
        out.push(b'\\')
        out.push(b'"')
      }
      0x5C => {
        out.push(b'\\')
        out.push(b'\\')
      }
      0x08 => {
        out.push(b'\\')
        out.push(b'b')
      }
      0x0C => {
        out.push(b'\\')
        out.push(b'f')
      }
      0x0A => {
        out.push(b'\\')
        out.push(b'n')
      }
      0x0D => {
        out.push(b'\\')
        out.push(b'r')
      }
      0x09 => {
        out.push(b'\\')
        out.push(b't')
      }
      _ =>
        if code < 0x20 {
          out.push(b'\\')
          out.push(b'u')
          out.push(b'0')
          out.push(b'0')
          out.push(hex[code >> 4].to_int().to_byte())
          out.push(hex[code & 0x0F].to_int().to_byte())
        } else {
          out.push(raw[i])
        }
    }
    i = i + 1
  }
  out.push(b'"')
  @utf8.decode_lossy(Bytes::from_array(out))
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
  if opts.positional.length() != 1 {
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
  match validate_module_limits(m) {
    Some(msg) => {
      eprintln(msg)
      return 2
    }
    None => ()
  }
  if opts.v2 {
    return cmd_bound_v2(input, opts)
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
  let seen_exports : Map[String, Bool] = Map([])
  for (name, _) in report.export_details {
    if seen_exports.contains(name) {
      eprintln("duplicate export name: " + name)
      return 2
    }
    seen_exports[name] = true
  }
  // 若给了 --report，写 `liwenfuel.contract`（LFS-1 §4.9）：宿主据此做准入控制。
  match opts.report {
    Some(rp) => {
      let lines = StringBuilder()
      for (name, b) in report.exports {
        match b {
          @plan.Bound::Bounded(v) =>
            lines.write_string(
              "{ \"export\": " +
              json_q(name) +
              ", \"bound\": " +
              v.to_string() +
              ", \"kind\": \"Bounded\" }\n",
            )
          @plan.Bound::Unbounded(r) =>
            lines.write_string(
              "{ \"export\": " +
              json_q(name) +
              ", \"bound\": null, \"kind\": \"Unbounded\", \"reason\": " +
              json_q(r.name()) +
              " }\n",
            )
        }
      }
      if !write_text_atomic(rp, lines.to_string()) {
        eprintln("cannot write the bound report to " + rp)
        return 2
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
  // 递归分析调用。无法证明迭代次数或动态成本来源时停止推导。
  let fi = match exported_func_local_index(m, exported) {
    Some(x) => x
    None => {
      eprintln("export not found: " + exported)
      return 1
    }
  }
  let memo : Array[@symbolic.SymShape?] = Array::make(m.codes.length(), None)
  let visiting : Array[Bool] = Array::make(m.codes.length(), false)
  let shape = try analyse_sym_shape(m, cm, fi, memo, visiting) catch {
    e => {
      eprintln("no conditional bound: " + describe_sym(e))
      match e {
        @symbolic.SymShapeError::SymLoop(off, chain) =>
          if opts.json {
            println(
              @facade.bound_unbounded_json(
                exported,
                "Loop",
                if chain.length() > 0 {
                  chain[chain.length() - 1]
                } else {
                  fi
                },
                off,
                chain,
              ),
            )
          }
        _ => ()
      }
      return 1
    }
  } noraise {
    s => s
  }
  let expr = shape.expression()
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
  let params = expr_params(expr)
  for c in constraints {
    if !params.contains(c.param_index) {
      params.push(c.param_index)
    }
  }
  params.sort()
  let max_args : Array[Int64] = Array::make(param_types.length(), 0L)
  for p in params {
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
    if lo > hi {
      eprintln("bad --param: n" + p.to_string() + " has an empty domain")
      return 1
    }
    max_args[p] = hi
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
  // All terms emitted by this prover are monotone over non-negative parameters.
  // Reject claims whose upper edge cannot be represented in the claimed domain.
  let _ = expr.eval(max_args) catch {
    _ => {
      eprintln(
        "no conditional bound: expression overflows within the parameter domain",
      )
      return 1
    }
  }
  let claim = bound.claim()
  let loop_json : Array[String] = []
  for proof in shape.loops {
    let max = proof.iterations.eval(max_args) catch {
      _ => {
        eprintln(
          "no conditional bound: loop iteration limit cannot be evaluated",
        )
        return 1
      }
    }
    loop_json.push(
      "{ \"rule\": \"i32-u32-countdown-v1\", \"func\": \{proof.func}, \"offset\": \{proof.offset}, " +
      "\"counter_param\": \{proof.counter}, \"step\": -1, " +
      "\"max_iterations\": \{json_q(proof.iterations.to_canonical())}, \"max_over_domain\": \{max}, " +
      "\"zero_check_cost\": \{proof.zero_check_cost}, \"iteration_cost\": \{proof.iteration_cost} }",
    )
  }
  let json = build_claim_json(claim, exported, input_sha, infos, loop_json)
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
    Some(rp) =>
      if !write_text_atomic(rp, json + "\n") {
        eprintln("cannot write the conditional bound report")
        return 2
      }
    None => ()
  }
  0
}

///|
/// 条件上界 claim 的 JSON（`bound --symbolic --json` 与 `--report` 同源）。
const SYMBOLIC_ANALYSIS_RULE : String = "symbolic-v2"

///|
fn build_claim_json(
  claim : @symbolic.BoundClaim,
  exported : String,
  input_sha : String,
  infos : Array[ParamSem],
  loop_json : Array[String],
) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"report-v1\",\n")
  b.write_string("  \"export\": " + json_q(exported) + ",\n")
  b.write_string("  \"module_sha256\": " + json_q(input_sha) + ",\n")
  b.write_string(
    "  \"rule_sha256\": " + json_q(@cost.COST_V1_RULE_SHA256) + ",\n",
  )
  b.write_string(
    "  \"analysis_rule\": " + json_q(SYMBOLIC_ANALYSIS_RULE) + ",\n",
  )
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
  if loop_json.length() > 0 {
    b.write_string(
      "  \"loop_proofs\": [\n    " + loop_json.join(",\n    ") + "\n  ],\n",
    )
  }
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
      if i < 0L || i > 2147483647L || hi < lo {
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
/// 解析十进制整数（含负号，严格溢出检查）。
fn parse_dec(s : String) -> Int64? {
  parse_i64_checked(s)
}

///|
/// 条件上界形态分析的 CLI 包装；实现位于 `src/symbolic`，供 Bound Proof 共用。
fn analyse_sym_shape(
  m : @wasm.Module,
  cm : @cost.CostModel,
  fi : Int32,
  memo : Array[@symbolic.SymShape?],
  visiting : Array[Bool],
) -> @symbolic.SymShape raise @symbolic.SymShapeError {
  @symbolic.analyse_sym_shape(m, cm, fi, memo, visiting)
}

///|
fn describe_sym(e : @symbolic.SymShapeError) -> String {
  @symbolic.describe_sym(e)
}

///|
fn func_param_types(m : @wasm.Module, fi : Int32) -> Array[Byte] {
  @symbolic.func_param_types(m, fi)
}

///|
fn expr_params(e : @symbolic.Expr) -> Array[Int32] {
  @symbolic.expr_params(e)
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
  w.write_string("  \"tool\": \"liwenfuel@0.5.1\",\n")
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
    "  \"unsupported\": [\"exception handling\", \"GC (LFS-1 core; see gc-restricted-2)\", \"multi-memory\", \"SIMD\",\n",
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
  w.write_string("  \"tool\": \"liwenfuel@0.5.1\",\n")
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
    "\"wall_clock_limit\": " + bool_json(w5c.wall_clock_limit) + " } },\n",
  )
  let wmc = @engine.wasmoon_capabilities()
  w.write_string(
    "    { \"adapter_id\": \"wasmoon-process-per-call\", \"capabilities\": { ",
  )
  w.write_string(
    "\"same_instance_execution\": " +
    bool_json(wmc.same_instance_execution) +
    ", ",
  )
  w.write_string(
    "\"pre_execution_budget\": " + bool_json(wmc.pre_execution_budget) + ", ",
  )
  w.write_string(
    "\"post_execution_ledger\": " + bool_json(wmc.post_execution_ledger) + ", ",
  )
  w.write_string(
    "\"trap_classification\": " + bool_json(wmc.trap_classification) + ", ",
  )
  w.write_string("\"memory_limit\": " + bool_json(wmc.memory_limit) + ", ")
  w.write_string(
    "\"wall_clock_limit\": " + bool_json(wmc.wall_clock_limit) + " } }\n",
  )
  w.write_string("  ],\n")
  w.write_string(
    "  \"conformance_levels\": [\"C0\", \"C1\", \"C2\", \"C3\", \"C4\"],\n",
  )
  w.write_string("  \"engines\": [")
  // 引擎适配器：按 LIWENFUEL_WASM5 / LIWENFUEL_WASMOON / LIWENFUEL_WASMTIME 是否配置给出。
  let mut engines = 0
  match @env.get_env_var("LIWENFUEL_WASM5") {
    Some(exe) => {
      let eng = @engine.ProcessEngine::new(exe)
      let info = eng.info()
      w.write_string(
        "\n    { \"name\": " +
        json_q(info.name) +
        ", \"version\": " +
        json_q(info.version) +
        ", \"capability\": \"process_per_call\", \"can_classify_traps\": false, " +
        "\"can_set_runtime_budget\": false }",
      )
      engines = engines + 1
    }
    None => ()
  }
  match @env.get_env_var("LIWENFUEL_WASMOON") {
    Some(exe) => {
      let eng = @engine.WasmoonEngine::new(exe)
      let info = eng.info()
      if engines > 0 {
        w.write_string(",")
      }
      w.write_string(
        "\n    { \"name\": " +
        json_q(info.name) +
        ", \"version\": " +
        json_q(info.version) +
        ", \"capability\": \"no_budget\", \"can_classify_traps\": false, " +
        "\"can_set_runtime_budget\": false }",
      )
      engines = engines + 1
    }
    None => ()
  }
  match @env.get_env_var("LIWENFUEL_WASMTIME") {
    Some(exe) => {
      let eng = @engine.WasmtimeEngine::new(exe)
      let info = eng.info()
      if engines > 0 {
        w.write_string(",")
      }
      w.write_string(
        "\n    { \"name\": " +
        json_q(info.name) +
        ", \"version\": " +
        json_q(info.version) +
        ", \"capability\": \"process_per_call\", \"can_classify_traps\": false, " +
        "\"can_set_runtime_budget\": false }",
      )
      engines = engines + 1
    }
    None => ()
  }
  let _ = engines
  w.write_string("\n  ]\n")
  w.write_string("}\n")
  println(w.to_string())
  0
}
