///|
/// `run-future <job.json>`：C5 Future/Stream 预算传播的宿主原型。
///
/// 作业声明一个初始预算、外层 start/resume 两个导出和一个内层 poll 导出。
/// CLI 读取并验证两个插桩模块，把字节和摘要写入本次调用独占的暂存目录，
/// 再交给内嵌 V8 执行器。执行器在 start 之后把结算余额写入内层；每次轮询
/// 都把当前余额写入内层，轮询结束后写回外层；待定轮询之间只记录宿主等待，
/// 不计燃料；就绪后调用一次 resume。
///
/// 退出码：0 完成，20 耗尽，21 guest trap，22 未分类 trap，3 检查拒绝，
/// 4 模块未通过验证或执行器失败，2 作业/模块输入畸形，1 用法错误。

///|
async fn cmd_run_future(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln("usage: liwenfuel run-future <job.json> [--json] [-o FILE]")
    return 1
  }
  let job_path = opts.positional[0]
  let job_bytes = match read_input(job_path) {
    Some(value) => value
    None => return 2
  }
  let job_text = @utf8.decode_lossy(job_bytes)
  let job = try @future.parse_future_job(job_text) catch {
    @future.FutureError::FutureMalformed(message) =>
      return future_input_error(opts, "malformed", "FC-E001", message, 2)
    @future.FutureError::FutureUnsupported(message) =>
      return future_input_error(opts, "unknown-format", "FC-E002", message, 6)
    @future.FutureError::FutureResourceLimit(message) =>
      return future_input_error(opts, "resource-limit", "FC-E003", message, 7)
  } noraise {
    value => value
  }
  let base = job_parent_dir(job_path)
  let outer_path = job_resolve(base, job.outer.module_path)
  let outer = match read_context_module(outer_path, "outer") {
    Ok(value) => value
    Err(message) =>
      return future_input_error(opts, "malformed", "FC-E005", message, 2)
  }
  let outer_original = match
    read_optional_module(base, job.outer.original_path, "outer original") {
    Ok(value) => value
    Err(message) =>
      return future_input_error(opts, "malformed", "FC-E005", message, 2)
  }
  let (outer_level, outer_error) = verify_context_module(
    outer, outer_original, "outer",
  )
  if outer_error is Some(message) {
    return future_input_error(opts, "rejected", "FC-E004", message, 4)
  }
  let outer_module = @wasm.decode_module(outer) catch {
    e =>
      return future_input_error(
        opts,
        "malformed",
        "FC-E005",
        "cannot decode the outer module: " + e.describe(),
        2,
      )
  }
  if !module_has_function_export(outer_module, job.outer.start_export) {
    return future_input_error(
      opts,
      "rejected",
      "FC-E004",
      "outer module has no function export '" + job.outer.start_export + "'",
      4,
    )
  }
  if !module_has_function_export(outer_module, job.outer.resume_export) {
    return future_input_error(
      opts,
      "rejected",
      "FC-E004",
      "outer module has no function export '" + job.outer.resume_export + "'",
      4,
    )
  }
  let inner_path = job_resolve(base, job.inner.module_path)
  let inner = match read_context_module(inner_path, "inner") {
    Ok(value) => value
    Err(message) =>
      return future_input_error(opts, "malformed", "FC-E005", message, 2)
  }
  let inner_original = match
    read_optional_module(base, job.inner.original_path, "inner original") {
    Ok(value) => value
    Err(message) =>
      return future_input_error(opts, "malformed", "FC-E005", message, 2)
  }
  let (inner_level, inner_error) = verify_context_module(
    inner, inner_original, "inner",
  )
  if inner_error is Some(message) {
    return future_input_error(opts, "rejected", "FC-E004", message, 4)
  }
  let inner_module = @wasm.decode_module(inner) catch {
    e =>
      return future_input_error(
        opts,
        "malformed",
        "FC-E005",
        "cannot decode the inner module: " + e.describe(),
        2,
      )
  }
  if !module_has_function_export(inner_module, job.inner.poll_export) {
    return future_input_error(
      opts,
      "rejected",
      "FC-E004",
      "inner module has no function export '" + job.inner.poll_export + "'",
      4,
    )
  }
  let artifact : @future.FutureArtifact = {
    outer_module_sha256: @cert.sha256_hex(outer),
    outer_original_sha256: match outer_original {
      Some(value) => Some(@cert.sha256_hex(value))
      None => None
    },
    outer_verification: outer_level,
    start_export: job.outer.start_export,
    resume_export: job.outer.resume_export,
    inner_module_sha256: @cert.sha256_hex(inner),
    inner_original_sha256: match inner_original {
      Some(value) => Some(@cert.sha256_hex(value))
      None => None
    },
    inner_verification: inner_level,
    poll_export: job.inner.poll_export,
    job_sha256: job.job_sha256,
  }
  let (exec_code, raw) = run_v8_future_exec(job, outer, inner)
  if exec_code != 0 && raw == "" {
    return future_input_error(
      opts, "engine-error", "FC-E006", "the V8 future executor did not produce a report",
      4,
    )
  }
  let execution = try @future.parse_future_execution(raw) catch {
    @future.FutureError::FutureMalformed(message) =>
      return future_input_error(opts, "engine-error", "FC-E006", message, 4)
    @future.FutureError::FutureUnsupported(message) =>
      return future_input_error(opts, "engine-error", "FC-E006", message, 4)
    @future.FutureError::FutureResourceLimit(message) =>
      return future_input_error(opts, "engine-error", "FC-E006", message, 4)
  } noraise {
    value => value
  }
  let report = @future.settle_future(job, artifact, execution)
  let text = report.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the future continuation report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_future_summary(report)
      }
    }
    _ => if opts.json { println(text) } else { print_future_summary(report) }
  }
  future_exit_code(report)
}

///|
fn future_input_error(
  opts : Opts,
  result : String,
  code : String,
  message : String,
  exit_code : Int32,
) -> Int32 {
  if opts.json {
    println(@future.future_error_json(result, code, message))
  } else {
    eprintln(message)
  }
  exit_code
}

///|
fn future_exit_code(report : @future.FutureReport) -> Int32 {
  if report.result == "incomplete" {
    return 4
  }
  for check in report.checks {
    if check.status != "pass" {
      return 3
    }
  }
  match report.class {
    "completed" | "cancelled" => 0
    "start_fuel_exhausted" | "poll_fuel_exhausted" | "resume_fuel_exhausted" =>
      20
    "start_unclassified_trap"
    | "poll_unclassified_trap"
    | "resume_unclassified_trap" => 22
    _ => 21
  }
}

///|
fn print_future_summary(report : @future.FutureReport) -> Unit {
  println("future-context: " + report.result + " (" + report.class + ")")
  println("  context_id=" + report.context_id)
  println("  continuation_id=" + report.continuation_id)
  println(
    "  budget=" +
    report.budget.to_string() +
    " consumed=" +
    i64_text(report.consumed) +
    " remaining=" +
    i64_text(report.remaining) +
    " overrun=" +
    i64_text(report.overrun) +
    " wait_fuel=" +
    i64_text(report.wait_fuel),
  )
  println(
    "  cancelled=" +
    bool_text(report.cancelled) +
    " released=" +
    bool_text(report.released) +
    " ledger=" +
    report.ledger +
    " claim=" +
    report.claim,
  )
  for frame in report.frames {
    let label = if frame.role == "poll" {
      "poll[" + frame.poll_index.to_string() + "] " + frame.export_name
    } else {
      frame.role + " " + frame.export_name
    }
    println(
      "  " +
      label +
      ": entry=" +
      frame.entry_balance.to_string() +
      " exit=" +
      frame.exit_balance.to_string() +
      " used=" +
      frame.fuel_used.to_string() +
      " ready=" +
      int_text(frame.ready),
    )
  }
  if report.waits.length() > 0 {
    println(
      "  waits=" +
      report.waits.length().to_string() +
      " charged=" +
      i64_text(report.wait_fuel) +
      " (host wait is not fuel)",
    )
  }
  for check in report.checks {
    if check.status != "pass" {
      println("  " + check.id + " " + check.status + ": " + check.detail)
    }
  }
}

///|
fn int_text(value : Int32?) -> String {
  match value {
    Some(value) => value.to_string()
    None => "-"
  }
}

///|
/// 在独占暂存目录中执行一次 Future 上下文，返回 (node 退出码, 原始 JSON)。
async fn run_v8_future_exec(
  job : @future.FutureJob,
  outer : Bytes,
  inner : Bytes,
) -> (Int32, String) {
  let outer_sha = @cert.sha256_hex(outer)
  let inner_sha = @cert.sha256_hex(inner)
  let stage_dir = make_stage_dir("liwenfuel-future")
  if stage_dir == "" {
    eprintln("cannot stage the future context: no unique temporary directory")
    return (4, "")
  }
  let outer_path = stage_dir + "/outer.wasm"
  if !write_output_atomic(outer_path, outer, permission=0o600) {
    drop_stage_dir(stage_dir)
    eprintln("cannot write the staged outer module")
    return (4, "")
  }
  let inner_path = stage_dir + "/inner.wasm"
  if !write_output_atomic(inner_path, inner, permission=0o600) {
    drop_stage_dir(stage_dir)
    eprintln("cannot write the staged inner module")
    return (4, "")
  }
  let job_text = future_exec_job_json(
    job, outer_path, outer_sha, inner_path, inner_sha,
  )
  let job_path = stage_dir + "/future.json"
  if !write_output_atomic(job_path, @utf8.encode(job_text), permission=0o600) {
    drop_stage_dir(stage_dir)
    eprintln("cannot write the executor future job")
    return (4, "")
  }
  let script = match v8_exec_script(stage_dir) {
    Some(path) => path
    None => {
      drop_stage_dir(stage_dir)
      eprintln("cannot stage a verified V8 executor")
      return (4, "")
    }
  }
  let env : Map[String, String] = {
    "NODE_OPTIONS": "",
    "LF_FUTURE_JOB": job_path,
  }
  let argv : Array[String] = [script]
  let result = @process.collect_stdout("node", argv, extra_env=env) catch {
    _ => {
      drop_stage_dir(stage_dir)
      return (127, "")
    }
  }
  drop_stage_dir(stage_dir)
  let (code, out) = result
  (code, out.text())
}

///|
fn future_exec_job_json(
  job : @future.FutureJob,
  outer_path : String,
  outer_sha : String,
  inner_path : String,
  inner_sha : String,
) -> String {
  let b = StringBuilder()
  b.write_string("{\"budget\":")
  b.write_string(json_q(job.budget.to_string()))
  b.write_string(",\"max_polls\":")
  b.write_string(job.max_polls.to_string())
  b.write_string(",\"release\":")
  b.write_string(if job.release { "true" } else { "false" })
  b.write_string(",\"cancel_after_pending\":")
  b.write_string(
    match job.cancel_after_pending {
      Some(value) => value.to_string()
      None => "null"
    },
  )
  b.write_string(",\"outer\":{\"path\":")
  b.write_string(json_q(outer_path))
  b.write_string(",\"sha256\":")
  b.write_string(json_q(outer_sha))
  b.write_string(",\"start\":")
  b.write_string(json_q(job.outer.start_export))
  b.write_string(",\"resume\":")
  b.write_string(json_q(job.outer.resume_export))
  b.write_string("},\"inner\":{\"path\":")
  b.write_string(json_q(inner_path))
  b.write_string(",\"sha256\":")
  b.write_string(json_q(inner_sha))
  b.write_string(",\"poll\":")
  b.write_string(json_q(job.inner.poll_export))
  b.write_string("}}")
  b.to_string()
}
