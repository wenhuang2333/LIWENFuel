///|
/// `run` 子命令：在真实引擎上执行插桩模块（第二轮基线 §8.1、Phase 3）。
///
/// 两个运行时的能力不同，命令必须**按能力说话**而不是假装一致：
///
/// - `--engine v8`：同一实例上 `__lf_fuel_set` → 调用 → 读 `__lf_status` /
///   `__lf_fuel_get`。因此 `--fuel` 可用，trap 可分类，账本可比较。
/// - `--engine wasm5`（默认）：进程级，每次调用新实例。没有“先设预算再调用”
///   的入口，因此 `--fuel` 显式拒绝（退出 4），trap 一律 `unclassified_trap`。
///
/// 静默忽略 `--fuel` 会让调用方以为限流生效——这正是要避免的（D03）。
async fn cmd_run(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel run <m.wasm> --invoke NAME [--engine v8|wasm5] [--fuel N] [--arg V]... [--under-bound FILE --original FILE [--admission-only --json]]",
    )
    return 1
  }
  let path = opts.positional[0]
  let invoke = match opts.invoke {
    Some(name) => name
    None => {
      eprintln("missing --invoke NAME")
      return 1
    }
  }
  let engine = opts.engine.unwrap_or("wasm5")
  if opts.admission_only && (opts.under_bound is None || !opts.json) {
    eprintln("--admission-only requires --under-bound and --json")
    return 1
  }
  // 先确认输入可读可解码，避免把“文件不存在”伪装成引擎错误。
  //
  // 读到的这一份字节就是后面**验证与执行共用的同一份**：V8 路径把它写进
  // 一个只有本进程知道名字的临时文件，并把它的 SHA-256 交给执行器复核，
  // 不再把用户给的路径交给子进程重开（R-04：验证 A、执行 B）。
  let input = match read_input(path) {
    Some(b) => b
    None => return 2
  }
  let m = @wasm.decode_module(input) catch {
    e => {
      eprintln(e.describe())
      return exit_code_of(e)
    }
  }
  // `--fuel` 的 fail-closed 契约（R-09）：负预算与“没有 ABI 的模块”都在
  // 执行前拒绝。静默退回模块自带初值等于把“给了预算”变成“没给预算”。
  match opts.fuel {
    Some(v) =>
      if v < 0L {
        eprintln("--fuel must be non-negative")
        return 1
      } else if v > FUEL_MAX {
        eprintln("--fuel exceeds maximum " + FUEL_MAX.to_string())
        return 1
      }
    None => ()
  }
  let mut verified_start_fuel : Int64? = None
  // `--under-bound` 自己会在下面完整验证，并以“输入被拒绝”退出 2；
  // 这里跳过，避免同一个失败被前面的预算门抢先报成 4。
  if engine == "v8" && opts.fuel is Some(_) && opts.under_bound is None {
    // 只检查导出名不够：未插桩模块可以伪造 `__lf_fuel_set` / `__lf_fuel_get`
    // 导出，让“设置预算”变成一个空函数。预算可执行的前提是模块通过完整的
    // LFS-1 verify 或带 --original（及可选 --witness/--policy）的 LFS-2 verify_v2；
    // 否则 fail-closed 退出 4，绝不进入引擎。
    let (verified_ok, cert_start_fuel) = verify_run_metered_module(
      input, path, m, opts,
    )
    if !verified_ok {
      return 4
    }
    verified_start_fuel = cert_start_fuel
  } else if engine == "v8" && opts.start_fuel is None {
    verified_start_fuel = extract_verified_start_fuel(m)
  }
  // `--under-bound`：调用前把条件上界变成可执行拒绝。
  // 预算必须由同实例适配器在执行前写入，所以该选项只接受 --engine v8。
  let under = match opts.under_bound {
    Some(_) => {
      if engine != "v8" {
        eprintln(
          "--under-bound needs --engine v8: the budget must be enforced on one instance",
        )
        return 4
      }
      // R-03：claim 与证书只约束“声明”，不约束“将被执行的字节”。
      // 准入必须做 V3 擦除等价；仅 structural 会放行保留计费点的业务指令篡改。
      let original = match opts.original {
        Some(p) => {
          if path == "-" && p == "-" {
            eprintln("module and --original cannot both read standard input")
            return 1
          }
          match read_input(p) {
            Some(b) => b
            None => return 2
          }
        }
        None => {
          eprintln(
            "--under-bound requires --original FILE: admission needs original-bound verification",
          )
          return 2
        }
      }
      let report = @facade.verify(input, original~)
      if !report.ok || report.verification_level != "original-bound" {
        eprintln(
          "refused: the module is not original-bound, so --under-bound cannot bind a claim to it",
        )
        for v in report.violations {
          eprintln("  " + v.code + " " + v.message)
        }
        return 2
      }
      let original_module = @wasm.decode_module(original) catch {
        e => {
          eprintln(e.describe())
          return 2
        }
      }
      let (code, chk) = precheck_under_bound(m, original_module, invoke, opts)
      if opts.admission_only {
        if chk is Some(check) {
          print_bound_admission(check, invoke, original, input, code == 0)
        }
        return code
      }
      if code != 0 {
        return code
      }
      chk
    }
    None => None
  }
  match engine {
    "v8" => run_v8(input, invoke, opts, under, verified_start_fuel)
    "wasm5" => run_wasm5(input, invoke, opts)
    "wasmoon" => run_wasmoon(input, invoke, opts)
    "wasmtime" => run_wasmtime(input, invoke, opts)
    _ => {
      eprintln(
        "unknown --engine '" +
        engine +
        "'; supported: v8, wasm5, wasmoon, wasmtime",
      )
      1
    }
  }
}

///|
fn print_bound_admission(
  check : UnderCheck,
  invoke : String,
  original : Bytes,
  metered : Bytes,
  admitted : Bool,
) -> Unit {
  let decision = if admitted { "pass" } else { "fail" }
  let original_sha = @cert.sha256_hex(original)
  let metered_sha = @cert.sha256_hex(metered)
  let args = check.args.map(value => value.to_string()).join(", ")
  println(
    "{ \"schema_version\": \"bound-admission-v1\", \"decision\": \"\{decision}\", " +
    "\"export\": \{json_q(invoke)}, \"arguments\": [\{args}], " +
    "\"module_sha256\": \"\{original_sha}\", \"metered_sha256\": \"\{metered_sha}\", " +
    "\"rule_sha256\": \"\{@cost.COST_V1_RULE_SHA256}\", \"analysis_rule\": \"\{SYMBOLIC_ANALYSIS_RULE}\", " +
    "\"expression_hash\": \"\{check.expression_hash}\", \"constraint_hash\": \"\{check.constraint_hash}\", " +
    "\"bound\": \{check.bound}, \"recomputed_bound\": \{check.derived}, \"budget\": \{check.budget}, " +
    "\"verification_level\": \"original-bound\", \"guest_executed\": false }",
  )
}

///|
/// V8 路径：同实例 set → call → get。
async fn run_v8(
  input : Bytes,
  invoke : String,
  opts : Opts,
  under : UnderCheck?,
  cert_start_fuel : Int64?,
) -> Int32 {
  // 预算通过环境变量传给子进程（v8_exec.mjs 的 LF_BUDGET）。
  let budget = match opts.fuel {
    Some(v) => v
    None => -1L
  }
  let effective_start_fuel = match opts.start_fuel {
    Some(v) => Some(v)
    None => cert_start_fuel
  }
  let (code, out) = run_v8_exec(
    input,
    invoke,
    opts.args,
    budget,
    effective_start_fuel,
    opts.depth_limit,
    opts.mem_pages,
    opts.tbl_elems,
    opts.trace is Some(_),
  )
  if code != 0 {
    eprintln("node exited " + code.to_string())
    return 4
  }
  let text = out
  let ok = json_get_bool(text, "ok").unwrap_or(false)
  if !ok {
    eprintln(json_get_string(text, "error").unwrap_or("v8 error"))
    return 4
  }
  let trapped = json_get_bool(text, "trapped").unwrap_or(false)
  let result = extract_scalar(text, "result")
  let status = extract_scalar(text, "status")
  let fuel = extract_scalar(text, "fuel")
  let fuel_before = extract_scalar(text, "fuelBefore")
  let budget_set = json_get_bool(text, "budgetSet").unwrap_or(false)
  let class = extract_scalar(text, "class")
  // R-09：调用方给了 --fuel，执行器就必须确认预算确实写入。
  // 没有 `budget_set` 的“completed”是用模块初值跑出来的，不是本次预算。
  if opts.fuel is Some(_) && !budget_set {
    eprintln(
      "refused: --fuel was given but the executor did not set the budget " +
      "(module lacks a working __lf_fuel_set?)",
    )
    return 4
  }
  // 用量：预算前值 - 后值（仅在两者都可得且预算确已设置时）。
  let used = used_fuel(fuel_before, fuel)
  // 条件上界对完成和 Trap 路径使用同一实测账本；缺失或负用量不能视为满足上界。
  let within_bound = match under {
    Some(u) =>
      match parse_i64_text(used) {
        Some(n) => n >= 0L && n <= u.bound
        None => false
      }
    None => true
  }
  if opts.json {
    let w = StringBuilder()
    w.write_string("{\n")
    w.write_string("  \"schema_version\": \"report-v1\",\n")
    w.write_string("  \"engine\": \"v8\",\n")
    w.write_string(
      "  \"engine_version\": " +
      json_q(extract_scalar(text, "engineVersion")) +
      ",\n",
    )
    w.write_string("  \"adapter_capability\": \"same_instance\",\n")
    w.write_string(
      "  \"instance_lifecycle\": \"set_and_call_and_get_on_one_instance\",\n",
    )
    w.write_string("  \"budget_set\": " + budget_set.to_string() + ",\n")
    w.write_string(
      "  \"fuel_before\": " + json_num_or_null(fuel_before) + ",\n",
    )
    w.write_string("  \"fuel_after\": " + json_num_or_null(fuel) + ",\n")
    w.write_string("  \"fuel_used\": " + json_num_or_null(used) + ",\n")
    w.write_string("  \"status\": " + json_num_or_null(status) + ",\n")
    w.write_string("  \"class\": " + json_q(class) + ",\n")
    w.write_string(
      "  \"depth_limit\": " +
      json_num_or_null(extract_scalar(text, "depthLimit")) +
      ",\n",
    )
    w.write_string(
      "  \"mem_pages\": " +
      json_num_or_null(extract_scalar(text, "memPages")) +
      ",\n",
    )
    w.write_string(
      "  \"trace_hash\": " +
      json_num_or_null(extract_scalar(text, "traceHash")) +
      ",\n",
    )
    w.write_string(
      "  \"trace_edges\": " +
      json_num_or_null(extract_scalar(text, "traceEdges")) +
      ",\n",
    )
    w.write_string("  \"trapped\": " + trapped.to_string() + ",\n")
    w.write_string("  \"result\": " + json_q(result))
    match under {
      Some(u) => {
        w.write_string(",\n  \"conditional_bound\": { ")
        w.write_string("\"expression\": " + json_q(u.expression))
        w.write_string(", \"value\": " + u.bound.to_string())
        w.write_string(", \"budget\": " + u.budget.to_string())
        w.write_string(", \"precondition_enforced\": true")
        w.write_string(", \"measured\": " + json_num_or_null(used))
        w.write_string(", \"within_bound\": " + within_bound.to_string())
        w.write_string(" }")
      }
      None => ()
    }
    w.write_string("\n}\n")
    println(w.to_string())
  } else {
    println("engine: v8 (same-instance adapter)")
    if budget_set {
      let shown = match opts.fuel {
        Some(v) => v.to_string()
        None => "?"
      }
      println("  budget: " + shown)
    } else {
      println("  budget: instrument-time start_fuel (no --fuel given)")
    }
    match under {
      Some(u) => {
        println(
          "  conditional bound: " + u.expression + " = " + u.bound.to_string(),
        )
        println("  precondition: satisfied by the actual arguments")
        println(
          "  within bound: " +
          within_bound.to_string() +
          " (measured " +
          used +
          ")",
        )
      }
      None => ()
    }
    println("  fuel: " + fuel_before + " -> " + fuel + "  used=" + used)
    println("  class: " + class + "  status: " + status)
    match opts.trace {
      Some(_) =>
        println(
          "  trace: hash=" +
          extract_scalar(text, "traceHash") +
          " edges=" +
          extract_scalar(text, "traceEdges"),
        )
      None => ()
    }
    println("  result: " + result)
  }
  if !within_bound {
    let claim = match under {
      Some(u) => u.bound.to_string()
      None => "?"
    }
    eprintln(
      "bound violated or unverifiable: measured " + used + ", claimed " + claim,
    )
    return 3
  }
  match class_value(class) {
    "completed" => 0
    "fuel_exhausted" => 20
    "guest_trap"
    | "stack_exceeded"
    | "memory_quota"
    | "table_quota"
    | "policy_trap" => 21
    _ => 22
  }
}

///|
/// wasm5 路径：进程级。
async fn run_wasm5(input : Bytes, invoke : String, opts : Opts) -> Int32 {
  // 进程级适配器无法在调用前设预算：显式拒绝，而不是静默忽略（D03）。
  match opts.fuel {
    Some(_) => {
      eprintln(
        "--fuel is not supported by the wasm5 subprocess adapter (process-per-call: " +
        "no way to set a budget before the call on the same instance).",
      )
      eprintln(
        "Use `--engine v8` for a runtime budget, or `instrument --start-fuel N` " +
        "for an instrument-time budget.",
      )
      return 4
    }
    None => ()
  }
  match @env.get_env_var("LIWENFUEL_WASM5") {
    Some(exe) => {
      let stage_dir = make_stage_dir("liwenfuel-wasm5")
      if stage_dir == "" {
        eprintln(
          "cannot stage the module for wasm5: no unique temporary directory",
        )
        return 4
      }
      let staged = stage_dir + "/module.wasm"
      if !write_output_atomic(staged, input, permission=0o600) {
        remove_staged(staged, stage_dir)
        eprintln("cannot write the staged module for wasm5")
        return 4
      }
      let eng = @engine.ProcessEngine::new(exe)
      let obs = eng.invoke_classified(staged, invoke, opts.args)
      remove_staged(staged, stage_dir)
      let trapped = match obs.class {
        @engine.CallClass::Completed => false
        _ => true
      }
      if opts.json {
        let w = StringBuilder()
        w.write_string("{\n")
        w.write_string("  \"schema_version\": \"report-v1\",\n")
        w.write_string("  \"engine\": \"wasm5\",\n")
        w.write_string(
          "  \"engine_version\": " + json_q(eng.info().version) + ",\n",
        )
        w.write_string("  \"adapter_capability\": \"process_per_call\",\n")
        w.write_string("  \"instance_lifecycle\": \"new_instance_per_call\",\n")
        w.write_string("  \"budget_set\": false,\n")
        w.write_string("  \"fuel_before\": null,\n")
        w.write_string("  \"fuel_after\": null,\n")
        w.write_string("  \"fuel_used\": null,\n")
        w.write_string("  \"status\": null,\n")
        w.write_string("  \"class\": " + json_q(obs.class.name()) + ",\n")
        w.write_string("  \"depth_limit\": null,\n")
        w.write_string("  \"mem_pages\": null,\n")
        w.write_string("  \"trace_hash\": null,\n")
        w.write_string("  \"trace_edges\": null,\n")
        w.write_string("  \"trapped\": " + trapped.to_string() + ",\n")
        w.write_string("  \"result\": null,\n")
        w.write_string("  \"stdout\": " + json_q(obs.stdout) + "\n")
        w.write_string("}\n")
        println(w.to_string())
      } else {
        println("engine: wasm5 (process-per-call adapter)")
        println("  stdout: " + obs.stdout)
        println("  class: " + obs.class.name())
        if obs.class.name() == "unclassified_trap" {
          println(
            "  note: this adapter cannot read the trapped instance's status; " +
            "use --engine v8 to classify.",
          )
        }
      }
      match obs.class {
        @engine.CallClass::Completed => 0
        @engine.CallClass::FuelExhausted => 20
        @engine.CallClass::GuestTrap => 21
        @engine.CallClass::UnclassifiedTrap => 22
      }
    }
    None => {
      eprintln(
        "engine not configured: set LIWENFUEL_WASM5 to a wasm5 executable path, or use --engine v8",
      )
      4
    }
  }
}

///|
/// 调用 v8_exec.mjs，可选通过 LF_BUDGET 传预算。返回 (退出码, 标准输出文本)。
///
/// 执行的模块来自 `input`（调用方已读取、必要时已校验的那一份字节），
/// 先落到本次调用**独占**的暂存目录，再把 SHA-256 交给执行器复核。
/// 子进程从不重开用户给的路径，因此“验证 A、执行 B”的替换窗口不成立。
///
/// 独占性靠 `create_dir` 的原子失败来保证：并发进程即使在同一毫秒拿到
/// 同一个候选名，也只有一个能建成目录，其余改用下一个 attempt。早先直接
/// 用共享路径 + `rename` 覆盖，后一个进程会覆盖/删除前一个进程的暂存文件，
/// 导致执行器读到 ENOENT（96 路并发中 5 次退出 4）。
async fn run_v8_exec(
  input : Bytes,
  invoke : String,
  args : Array[String],
  budget : Int64,
  start_fuel : Int64?,
  depth_limit : Int32?,
  mem_pages : Int64?,
  tbl_elems : Int64?,
  trace : Bool,
) -> (Int32, String) {
  let digest = @cert.sha256_hex(input)
  let stage_dir = make_stage_dir("liwenfuel-run")
  if stage_dir == "" {
    eprintln(
      "cannot stage the module for the executor: no unique temporary directory",
    )
    return (4, "")
  }
  let staged = stage_dir + "/module.wasm"
  if !write_output_atomic(staged, input, permission=0o600) {
    remove_staged(staged, stage_dir)
    eprintln("cannot write the staged module for the executor")
    return (4, "")
  }
  let script = match v8_exec_script(stage_dir) {
    Some(path) => path
    None => {
      remove_staged(staged, stage_dir)
      eprintln("cannot stage a verified V8 executor")
      return (4, "")
    }
  }
  let env : Map[String, String] = {
    "NODE_OPTIONS": "",
    "LF_SET_BUDGET": "0",
    "LF_BUDGET": "",
    "LF_EXPECT_SHA256": digest,
    "LF_START_FUEL": "",
    "LF_DEPTH": "",
    "LF_MEM_PAGES": "",
    "LF_TBL_ELEMS": "",
    "LF_TRACE": "",
    "LF_CONTEXT_JOB": "",
    "LF_FUTURE_JOB": "",
    "LF_STREAM_JOB": "",
  }
  if budget >= 0L {
    env["LF_SET_BUDGET"] = "1"
    env["LF_BUDGET"] = budget.to_string()
  }
  match start_fuel {
    Some(value) => env["LF_START_FUEL"] = value.to_string()
    None => ()
  }
  match depth_limit {
    Some(value) => env["LF_DEPTH"] = value.to_string()
    None => ()
  }
  match mem_pages {
    Some(value) => env["LF_MEM_PAGES"] = value.to_string()
    None => ()
  }
  match tbl_elems {
    Some(value) => env["LF_TBL_ELEMS"] = value.to_string()
    None => ()
  }
  if trace {
    env["LF_TRACE"] = "1"
  }
  let argv : Array[String] = [script, staged, invoke]
  for a in args {
    argv.push(a)
  }
  let res = @process.collect_stdout("node", argv, extra_env=env) catch {
    _ => {
      remove_staged(staged, stage_dir)
      return (127, "")
    }
  }
  remove_staged(staged, stage_dir)
  let (code, out) = res
  (code, out.text())
}

///|
/// 删除本次调用的暂存文件与独占目录。
fn remove_staged(staged : String, stage_dir : String) -> Unit {
  drop_file(staged)
  drop_file(stage_dir + "/v8_exec.mjs")
  drop_stage_dir(stage_dir)
}

///|
/// 计算已用燃料；任一值缺失或减法溢出时返回 "null"。
fn used_fuel(before : String, after : String) -> String {
  if before == "null" || after == "null" || before == "" || after == "" {
    return "null"
  }
  match (parse_i64_text(before), parse_i64_text(after)) {
    (Some(b), Some(a)) =>
      if (a < 0L && b > 9223372036854775807L + a) ||
        (a > 0L && b < -9223372036854775808L + a) {
        "null"
      } else {
        (b - a).to_string()
      }
    _ => "null"
  }
}

///|
/// JSON 数字或 null（仅接受有效十进制整数，其余退回 null）。
fn json_num_or_null(v : String) -> String {
  match parse_i64_text(v) {
    Some(n) => n.to_string()
    None => "null"
  }
}

///|
/// 分类名（把 JSON 里取出的字符串原样返回，供 match 使用）。
fn class_value(s : String) -> String {
  s
}

///|
/// wasmoon 路径：`ProcessPerCall`，诚实声明无预算、无后置账本。
async fn run_wasmoon(input : Bytes, invoke : String, opts : Opts) -> Int32 {
  match opts.fuel {
    Some(_) => {
      eprintln(
        "--fuel is not supported by the wasmoon subprocess adapter (process-per-call: " +
        "no way to set a budget before the call on the same instance).",
      )
      return 4
    }
    None => ()
  }
  match @env.get_env_var("LIWENFUEL_WASMOON") {
    Some(exe) => {
      let stage_dir = make_stage_dir("liwenfuel-wasmoon")
      if stage_dir == "" {
        eprintln("cannot stage the module for wasmoon")
        return 4
      }
      let staged = stage_dir + "/module.wasm"
      if !write_output_atomic(staged, input, permission=0o600) {
        remove_staged(staged, stage_dir)
        eprintln("cannot write the staged module for wasmoon")
        return 4
      }
      let eng = @engine.WasmoonEngine::new(exe)
      let obs = eng.invoke_classified(staged, invoke, opts.args)
      remove_staged(staged, stage_dir)
      let info = eng.info()
      print_per_call_report("wasmoon", info.version, info.capability, obs, opts)
      match obs.class {
        @engine.CallClass::Completed => 0
        @engine.CallClass::FuelExhausted => 20
        @engine.CallClass::GuestTrap => 21
        @engine.CallClass::UnclassifiedTrap => 22
      }
    }
    None => {
      eprintln(
        "engine not configured: set LIWENFUEL_WASMOON to a wasmoon executable path",
      )
      4
    }
  }
}

///|
/// wasmtime 路径：`ProcessPerCall`，可选第四引擎。
async fn run_wasmtime(input : Bytes, invoke : String, opts : Opts) -> Int32 {
  match opts.fuel {
    Some(_) => {
      eprintln(
        "--fuel is not supported by the wasmtime subprocess adapter (process-per-call: " +
        "no way to set a budget before the call on the same instance).",
      )
      return 4
    }
    None => ()
  }
  match @env.get_env_var("LIWENFUEL_WASMTIME") {
    Some(exe) => {
      let stage_dir = make_stage_dir("liwenfuel-wasmtime")
      if stage_dir == "" {
        eprintln("cannot stage the module for wasmtime")
        return 4
      }
      let staged = stage_dir + "/module.wasm"
      if !write_output_atomic(staged, input, permission=0o600) {
        remove_staged(staged, stage_dir)
        eprintln("cannot write the staged module for wasmtime")
        return 4
      }
      let eng = @engine.WasmtimeEngine::new(exe)
      let obs = eng.invoke_classified(staged, invoke, opts.args)
      remove_staged(staged, stage_dir)
      let info = eng.info()
      print_per_call_report(
        "wasmtime",
        info.version,
        info.capability,
        obs,
        opts,
      )
      match obs.class {
        @engine.CallClass::Completed => 0
        @engine.CallClass::FuelExhausted => 20
        @engine.CallClass::GuestTrap => 21
        @engine.CallClass::UnclassifiedTrap => 22
      }
    }
    None => {
      eprintln(
        "engine not configured: set LIWENFUEL_WASMTIME to a wasmtime executable path",
      )
      4
    }
  }
}

///|
/// 进程级引擎的统一报告。
fn print_per_call_report(
  label : String,
  version : String,
  _capability : @engine.AdapterCapability,
  obs : @engine.BudgetOutcome,
  opts : Opts,
) -> Unit {
  let trapped = match obs.class {
    @engine.CallClass::Completed => false
    _ => true
  }
  let lifecycle = "new_instance_per_call"
  if opts.json {
    let w = StringBuilder()
    w.write_string("{\n")
    w.write_string("  \"schema_version\": \"report-v1\",\n")
    w.write_string("  \"engine\": " + json_q(label) + ",\n")
    w.write_string("  \"engine_version\": " + json_q(version) + ",\n")
    w.write_string("  \"adapter_capability\": \"process_per_call\",\n")
    w.write_string("  \"instance_lifecycle\": " + json_q(lifecycle) + ",\n")
    w.write_string("  \"budget_set\": false,\n")
    w.write_string("  \"fuel_before\": null,\n")
    w.write_string("  \"fuel_after\": null,\n")
    w.write_string("  \"fuel_used\": null,\n")
    w.write_string("  \"status\": null,\n")
    w.write_string("  \"class\": " + json_q(obs.class.name()) + ",\n")
    w.write_string("  \"depth_limit\": null,\n")
    w.write_string("  \"mem_pages\": null,\n")
    w.write_string("  \"trace_hash\": null,\n")
    w.write_string("  \"trace_edges\": null,\n")
    w.write_string("  \"trapped\": " + trapped.to_string() + ",\n")
    w.write_string("  \"result\": null,\n")
    w.write_string("  \"stdout\": " + json_q(obs.stdout) + "\n")
    w.write_string("}\n")
    println(w.to_string())
  } else {
    println("engine: " + label + " (process-per-call adapter)")
    println("  stdout: " + obs.stdout)
    println("  class: " + obs.class.name())
    if obs.class.name() == "unclassified_trap" {
      println(
        "  note: this adapter cannot read the trapped instance's status; " +
        "use --engine v8 to classify.",
      )
    }
  }
}

///|
/// 从已解码模块读取唯一的 `liwenfuel.cert` 或 `liwenfuel.cert.v2` 的 `start_fuel`。
fn extract_verified_start_fuel(m : @wasm.Module) -> Int64? {
  let mut v1_payload : Bytes? = None
  let mut v1_count = 0
  let mut v2_payload : Bytes? = None
  let mut v2_count = 0
  for c in m.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      v1_payload = Some(c.payload)
      v1_count = v1_count + 1
    } else if c.name == @cert.CERT_V2_SECTION_NAME {
      v2_payload = Some(c.payload)
      v2_count = v2_count + 1
    }
  }
  if v2_count == 1 && v1_count == 0 {
    match v2_payload {
      Some(p) => {
        let text = try @utf8.decode(p) catch {
          _ => return None
        } noraise {
          t => t
        }
        try @cert.parse_certificate_v2_strict(text) catch {
          _ => None
        } noraise {
          cert => Some(cert.start_fuel)
        }
      }
      None => None
    }
  } else if v1_count == 1 && v2_count == 0 {
    match v1_payload {
      Some(p) =>
        try @cert.parse_certificate_strict(p) catch {
          _ => None
        } noraise {
          cert => Some(cert.start_fuel)
        }
      None => None
    }
  } else {
    None
  }
}

///|
/// 模块是否可执行运行期预算（CM-01 fail-closed）。
///
/// LFS-1 通过完整 `@facade.verify` 验证，且不允许重复 `liwenfuel.cert` 节。
/// LFS-2 不再接受纯语法证书绕过：要求唯一的 `liwenfuel.cert.v2` 节、提供
/// `--original FILE`（优化策略另需 `--witness FILE`，非默认策略另需
/// `--policy FILE`），并通过真实 `@facade.verify_v2` 达到 `original-bound`。
async fn verify_run_metered_module(
  input : Bytes,
  path : String,
  m : @wasm.Module,
  opts : Opts,
) -> (Bool, Int64?) {
  let mut v1_count = 0
  let mut v1_payload : Bytes? = None
  let mut v2_count = 0
  let mut v2_payload : Bytes? = None
  for c in m.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      v1_count = v1_count + 1
      v1_payload = Some(c.payload)
    } else if c.name == @cert.CERT_V2_SECTION_NAME {
      v2_count = v2_count + 1
      v2_payload = Some(c.payload)
    }
  }
  if v1_count > 1 {
    eprintln(
      "--fuel needs a metered module: multiple liwenfuel.cert sections found",
    )
    return (false, None)
  }
  if v2_count > 1 {
    eprintln(
      "--fuel needs a metered module: multiple liwenfuel.cert.v2 sections found",
    )
    return (false, None)
  }
  let v1_report = @facade.verify(input)
  if v1_report.ok && v2_count == 0 {
    let start_fuel = match v1_payload {
      Some(p) =>
        try @cert.parse_certificate_strict(p) catch {
          _ => None
        } noraise {
          cert => Some(cert.start_fuel)
        }
      None => None
    }
    return (true, start_fuel)
  }
  if v2_count == 1 {
    let cert_v2 = match v2_payload {
      Some(p) => {
        let text = try @utf8.decode(p) catch {
          _ => {
            eprintln(
              "--fuel needs a metered module: liwenfuel.cert.v2 is not valid UTF-8",
            )
            return (false, None)
          }
        } noraise {
          t => t
        }
        try @cert.parse_certificate_v2_strict(text) catch {
          _ => {
            eprintln(
              "--fuel needs a metered module: liwenfuel.cert.v2 is not canonical",
            )
            return (false, None)
          }
        } noraise {
          cert => cert
        }
      }
      None => return (false, None)
    }
    let original_path = match opts.original {
      Some(p) => p
      None => {
        eprintln(
          "--fuel on an LFS-2 module requires --original FILE " +
          "(plus --witness FILE if optimized and --policy FILE if non-default) " +
          "to run real verify_v2 verification",
        )
        return (false, None)
      }
    }
    if path == "-" && original_path == "-" {
      eprintln("module and --original cannot both read standard input")
      return (false, None)
    }
    let original = match read_input_or_stdin(original_path) {
      Some(b) => b
      None => return (false, None)
    }
    let policy = match v2_load_policy_base(opts.policy) {
      Some(p) => p
      None => return (false, None)
    }
    let witness : @cert.OptWitness? = match opts.witness {
      Some(p) => {
        let text = try @fs.read_file_to_string(p) catch {
          _ => {
            eprintln("cannot read the opt-witness " + p)
            return (false, None)
          }
        } noraise {
          t => t
        }
        let w = try @cert.parse_opt_witness_strict(text) catch {
          _ => {
            eprintln("invalid opt-witness JSON: " + p)
            return (false, None)
          }
        } noraise {
          value => value
        }
        Some(w)
      }
      None => None
    }
    let report = v2_run_verify(input, policy, Some(original), witness)
    if !report.ok || report.level != "original-bound" {
      eprintln(
        "--fuel needs a verified LFS-2 module: verify_v2 failed (level=" +
        report.level +
        ")",
      )
      for v in report.violations {
        eprintln("  " + v.code + " " + v.detail)
      }
      return (false, None)
    }
    return (true, Some(cert_v2.start_fuel))
  }
  eprintln(
    "--fuel needs a metered module: this module does not pass verification, " +
    "so a runtime budget cannot be enforced",
  )
  for v in v1_report.violations {
    eprintln("  " + v.code + " " + v.message)
  }
  (false, None)
}
