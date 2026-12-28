///|
/// `run-context <job.json>`：C3 Invocation Budget Context 的宿主原型。
///
/// 作业声明一次外层调用和一个可选的内层调用。CLI 读取并验证两个插桩模块，
/// 把它们的字节和摘要写入本次调用独占的暂存目录，再交给内嵌 V8 执行器。
/// 执行器在外层调用内层导入时把外层的剩余余额写入内层实例，内层返回后把
/// 结算后的余额交回外层；边界不会重新给满预算。
///
/// 退出码：0 完成，20 耗尽，21 guest trap，22 未分类 trap，3 检查拒绝，
/// 4 模块未通过验证或执行器失败，2 作业/模块输入畸形，1 用法错误。

///|
async fn cmd_run_context(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln("usage: liwenfuel run-context <job.json> [--json] [-o FILE]")
    return 1
  }
  let job_path = opts.positional[0]
  let job_bytes = match read_input(job_path) {
    Some(value) => value
    None => return 2
  }
  let job_text = @utf8.decode_lossy(job_bytes)
  let job = try @invocation.parse_invocation_job(job_text) catch {
    @invocation.InvocationError::InvocationMalformed(message) =>
      return context_input_error(opts, "malformed", "IC-E001", message, 2)
    @invocation.InvocationError::InvocationUnsupported(message) =>
      return context_input_error(opts, "unknown-format", "IC-E002", message, 6)
    @invocation.InvocationError::InvocationResourceLimit(message) =>
      return context_input_error(opts, "resource-limit", "IC-E003", message, 7)
  } noraise {
    value => value
  }
  let base = job_parent_dir(job_path)
  let outer_path = job_resolve(base, job.outer.module_path)
  let outer = match read_context_module(outer_path, "outer") {
    Ok(value) => value
    Err(message) =>
      return context_input_error(opts, "malformed", "IC-E005", message, 2)
  }
  let outer_original = match
    read_optional_module(base, job.outer.original_path, "outer original") {
    Ok(value) => value
    Err(message) =>
      return context_input_error(opts, "malformed", "IC-E005", message, 2)
  }
  let (outer_level, outer_error) = verify_context_module(
    outer, outer_original, "outer",
  )
  if outer_error is Some(message) {
    return context_input_error(opts, "rejected", "IC-E004", message, 4)
  }
  let outer_module = @wasm.decode_module(outer) catch {
    e =>
      return context_input_error(
        opts,
        "malformed",
        "IC-E005",
        "cannot decode the outer module: " + e.describe(),
        2,
      )
  }
  if !module_has_function_export(outer_module, job.outer.export_name) {
    return context_input_error(
      opts,
      "rejected",
      "IC-E004",
      "outer module has no function export '" + job.outer.export_name + "'",
      4,
    )
  }
  let mut inner : Bytes? = None
  let mut inner_original : Bytes? = None
  let mut inner_level : String? = None
  let mut inner_export : String? = None
  let mut import_module : String? = None
  let mut import_field : String? = None
  match job.inner {
    Some(nested) => {
      if !module_imports_function(
          outer_module,
          nested.import_module,
          nested.import_field,
        ) {
        return context_input_error(
          opts,
          "rejected",
          "IC-E004",
          "outer module does not import " +
          nested.import_module +
          "." +
          nested.import_field,
          4,
        )
      }
      let path = job_resolve(base, nested.module_path)
      let bytes = match read_context_module(path, "inner") {
        Ok(value) => value
        Err(message) =>
          return context_input_error(opts, "malformed", "IC-E005", message, 2)
      }
      let original = match
        read_optional_module(base, nested.original_path, "inner original") {
        Ok(value) => value
        Err(message) =>
          return context_input_error(opts, "malformed", "IC-E005", message, 2)
      }
      let (level, error) = verify_context_module(bytes, original, "inner")
      if error is Some(message) {
        return context_input_error(opts, "rejected", "IC-E004", message, 4)
      }
      let m = @wasm.decode_module(bytes) catch {
        e =>
          return context_input_error(
            opts,
            "malformed",
            "IC-E005",
            "cannot decode the inner module: " + e.describe(),
            2,
          )
      }
      if !module_has_function_export(m, nested.export_name) {
        return context_input_error(
          opts,
          "rejected",
          "IC-E004",
          "inner module has no function export '" + nested.export_name + "'",
          4,
        )
      }
      inner = Some(bytes)
      inner_original = original
      inner_level = Some(level)
      inner_export = Some(nested.export_name)
      import_module = Some(nested.import_module)
      import_field = Some(nested.import_field)
    }
    None => ()
  }
  let artifact : @invocation.InvocationArtifact = {
    outer_module_sha256: @cert.sha256_hex(outer),
    outer_original_sha256: match outer_original {
      Some(value) => Some(@cert.sha256_hex(value))
      None => None
    },
    outer_verification: outer_level,
    outer_export: job.outer.export_name,
    inner_module_sha256: match inner {
      Some(value) => Some(@cert.sha256_hex(value))
      None => None
    },
    inner_original_sha256: match inner_original {
      Some(value) => Some(@cert.sha256_hex(value))
      None => None
    },
    inner_verification: inner_level,
    inner_export,
    import_module,
    import_field,
    job_sha256: job.job_sha256,
  }
  let (exec_code, raw) = run_v8_context_exec(job, outer, inner)
  if exec_code != 0 && raw == "" {
    return context_input_error(
      opts, "engine-error", "IC-E006", "the V8 context executor did not produce a report",
      4,
    )
  }
  let execution = try @invocation.parse_invocation_execution(raw) catch {
    @invocation.InvocationError::InvocationMalformed(message) =>
      return context_input_error(opts, "engine-error", "IC-E006", message, 4)
    @invocation.InvocationError::InvocationUnsupported(message) =>
      return context_input_error(opts, "engine-error", "IC-E006", message, 4)
    @invocation.InvocationError::InvocationResourceLimit(message) =>
      return context_input_error(opts, "engine-error", "IC-E006", message, 4)
  } noraise {
    value => value
  }
  let report = @invocation.settle_invocation(job, artifact, execution)
  let text = report.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the invocation context report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_context_summary(report)
      }
    }
    _ => if opts.json { println(text) } else { print_context_summary(report) }
  }
  context_exit_code(report)
}

///|
fn context_input_error(
  opts : Opts,
  result : String,
  code : String,
  message : String,
  exit_code : Int32,
) -> Int32 {
  if opts.json {
    println(@invocation.invocation_error_json(result, code, message))
  } else {
    eprintln(message)
  }
  exit_code
}

///|
fn context_exit_code(report : @invocation.InvocationReport) -> Int32 {
  if report.result == "incomplete" {
    return 4
  }
  for check in report.checks {
    if check.status != "pass" {
      return 3
    }
  }
  match report.class {
    "completed" => 0
    "outer_fuel_exhausted" | "nested_fuel_exhausted" => 20
    "outer_unclassified_trap" | "nested_unclassified_trap" => 22
    _ => 21
  }
}

///|
fn print_context_summary(report : @invocation.InvocationReport) -> Unit {
  println("invocation-context: " + report.result + " (" + report.class + ")")
  println("  context_id=" + report.context_id)
  println(
    "  budget=" +
    report.budget.to_string() +
    " consumed=" +
    i64_text(report.consumed) +
    " remaining=" +
    i64_text(report.remaining) +
    " overrun=" +
    i64_text(report.overrun),
  )
  println("  ledger=" + report.ledger + " claim=" + report.claim)
  for frame in report.frames {
    let label = if frame.role == "outer" {
      "outer " + frame.export_name
    } else {
      "inner[" +
      frame.invocation.to_string() +
      "] " +
      frame.export_name +
      " via " +
      report.artifact.import_module.unwrap_or("?") +
      "." +
      report.artifact.import_field.unwrap_or("?")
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
      " self=" +
      frame.self_fuel.to_string(),
    )
  }
  for check in report.checks {
    if check.status != "pass" {
      println("  " + check.id + " " + check.status + ": " + check.detail)
    }
  }
}

///|
fn i64_text(value : Int64?) -> String {
  match value {
    Some(value) => value.to_string()
    None => "-"
  }
}

///|
fn read_context_module(path : String, label : String) -> Result[Bytes, String] {
  match read_input(path) {
    Some(value) => Ok(value)
    None => Err("cannot read the " + label + " module: " + path)
  }
}

///|
fn read_optional_module(
  base : String,
  path : String?,
  label : String,
) -> Result[Bytes?, String] {
  match path {
    None => Ok(None)
    Some(value) => {
      let resolved = job_resolve(base, value)
      match read_input(resolved) {
        Some(bytes) => Ok(Some(bytes))
        None => Err("cannot read the " + label + " module: " + resolved)
      }
    }
  }
}

///|
/// 验证一个上下文模块。返回验证级别；失败时返回错误文本。
fn verify_context_module(
  bytes : Bytes,
  original : Bytes?,
  label : String,
) -> (String, String?) {
  let report = match original {
    Some(value) => @facade.verify(bytes, original=value)
    None => @facade.verify(bytes)
  }
  if !report.ok {
    let detail = if report.violations.length() > 0 {
      report.violations[0].code + " " + report.violations[0].message
    } else {
      "the module does not pass structural verification"
    }
    return (
      "",
      Some("the " + label + " module does not pass verification: " + detail),
    )
  }
  if original is Some(_) && report.verification_level != "original-bound" {
    return (
      "",
      Some(
        "the " +
        label +
        " module is not original-bound: verification_level=" +
        report.verification_level,
      ),
    )
  }
  if original is Some(_) {
    ("original-bound", None)
  } else {
    ("structural", None)
  }
}

///|
fn module_has_function_export(m : @wasm.Module, name : String) -> Bool {
  for item in m.exports {
    if item.kind == 0x00 && item.name == name {
      return true
    }
  }
  false
}

///|
fn module_imports_function(
  m : @wasm.Module,
  module_name : String,
  field : String,
) -> Bool {
  for item in m.imports {
    if item.kind == 0x00 &&
      item.module_name == module_name &&
      item.field_name == field {
      return true
    }
  }
  false
}

///|
/// 在独占暂存目录中执行一次调用上下文，返回 (node 退出码, 原始 JSON)。
async fn run_v8_context_exec(
  job : @invocation.InvocationJob,
  outer : Bytes,
  inner : Bytes?,
) -> (Int32, String) {
  let outer_sha = @cert.sha256_hex(outer)
  let inner_sha = match inner {
    Some(value) => Some(@cert.sha256_hex(value))
    None => None
  }
  let stage_dir = make_stage_dir("liwenfuel-context")
  if stage_dir == "" {
    eprintln(
      "cannot stage the invocation context: no unique temporary directory",
    )
    return (4, "")
  }
  let outer_path = stage_dir + "/outer.wasm"
  if !write_output_atomic(outer_path, outer, permission=0o600) {
    drop_stage_dir(stage_dir)
    eprintln("cannot write the staged outer module")
    return (4, "")
  }
  let inner_path = match inner {
    Some(value) => {
      let path = stage_dir + "/inner.wasm"
      if !write_output_atomic(path, value, permission=0o600) {
        drop_stage_dir(stage_dir)
        eprintln("cannot write the staged inner module")
        return (4, "")
      }
      Some(path)
    }
    None => None
  }
  let job_text = context_exec_job_json(
    job, outer_path, outer_sha, inner_path, inner_sha,
  )
  let job_path = stage_dir + "/context.json"
  if !write_output_atomic(job_path, @utf8.encode(job_text), permission=0o600) {
    drop_stage_dir(stage_dir)
    eprintln("cannot write the executor context job")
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
    "LF_CONTEXT_JOB": job_path,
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
fn context_exec_job_json(
  job : @invocation.InvocationJob,
  outer_path : String,
  outer_sha : String,
  inner_path : String?,
  inner_sha : String?,
) -> String {
  let b = StringBuilder()
  b.write_string("{\"budget\":")
  b.write_string(json_q(job.budget.to_string()))
  b.write_string(",\"outer\":{\"path\":")
  b.write_string(json_q(outer_path))
  b.write_string(",\"sha256\":")
  b.write_string(json_q(outer_sha))
  b.write_string(",\"export\":")
  b.write_string(json_q(job.outer.export_name))
  b.write_string(",\"args\":")
  b.write_string(json_string_array(job.outer.args))
  b.write_string("}")
  match job.inner {
    Some(nested) => {
      b.write_string(",\"inner\":{\"path\":")
      b.write_string(json_q(inner_path.unwrap_or("")))
      b.write_string(",\"sha256\":")
      b.write_string(json_q(inner_sha.unwrap_or("")))
      b.write_string(",\"export\":")
      b.write_string(json_q(nested.export_name))
      b.write_string(",\"args\":")
      b.write_string(json_string_array(nested.args))
      b.write_string(",\"import_module\":")
      b.write_string(json_q(nested.import_module))
      b.write_string(",\"import_field\":")
      b.write_string(json_q(nested.import_field))
      b.write_string("}")
    }
    None => ()
  }
  b.write_string("}")
  b.to_string()
}

///|
fn json_string_array(items : Array[String]) -> String {
  let b = StringBuilder()
  b.write_char('[')
  let mut i = 0
  for item in items {
    if i > 0 {
      b.write_char(',')
    }
    b.write_string(json_q(item))
    i = i + 1
  }
  b.write_char(']')
  b.to_string()
}
