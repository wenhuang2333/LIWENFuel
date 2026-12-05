///|
/// `component-receipt <job.json>` 与 `check-component-receipt <receipt.json> <job.json>`：
/// C4 组件级收据原型。
///
/// 生成命令读取组件制品、契约描述和两对 Core 模块，从实际字节重新计算
/// 契约身份、组件摘要、Core 收据和规则身份，输出 `component-receipt-v1`。
/// 检查命令不信任收据：它用同一作业与制品重新生成一份，逐字段比对并
/// 重算 `receipt_sha256`。
///
/// 退出码：0 complete / verified，3 rejected，2 输入畸形，6 未知格式，
/// 7 资源上限，1 用法错误。

///|
struct ComponentArtifacts {
  component : Bytes
  contract_text : String
  outer_metered : Bytes
  outer_original : Bytes
  inner_metered : Bytes
  inner_original : Bytes
}

///|
async fn cmd_component_receipt(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln("usage: liwenfuel component-receipt <job.json> [--json] [-o FILE]")
    return 1
  }
  let job_path = opts.positional[0]
  let job = match read_component_job(opts, job_path) {
    Ok(value) => value
    Err(code) => return code
  }
  let artifacts = match
    load_component_artifacts(opts, job_parent_dir(job_path), job) {
    Ok(value) => value
    Err(code) => return code
  }
  let receipt = match make_receipt(opts, job, artifacts) {
    Ok(value) => value
    Err(code) => return code
  }
  let text = receipt.to_json() + "\n"
  if emit_json(opts, text, fn() { print_component_summary(receipt) }) {
    return 2
  }
  if receipt.result == "complete" {
    0
  } else {
    3
  }
}

///|
async fn cmd_check_component_receipt(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 2 {
    eprintln(
      "usage: liwenfuel check-component-receipt <receipt.json> <job.json> [--json]",
    )
    return 1
  }
  let receipt_path = opts.positional[0]
  let job_path = opts.positional[1]
  let declared = match read_declared_receipt(opts, receipt_path) {
    Ok(value) => value
    Err(code) => return code
  }
  let job = match read_component_job(opts, job_path) {
    Ok(value) => value
    Err(code) => return code
  }
  let artifacts = match
    load_component_artifacts(opts, job_parent_dir(job_path), job) {
    Ok(value) => value
    Err(code) => return code
  }
  let recomputed = match make_receipt(opts, job, artifacts) {
    Ok(value) => value
    Err(code) => return code
  }
  let report = @component.check_component_receipt(declared, recomputed)
  let text = report.to_json() + "\n"
  if emit_json(opts, text, fn() { print_component_check_summary(report) }) {
    return 2
  }
  if report.result == "verified" {
    0
  } else {
    3
  }
}

///|
/// 输出 JSON 或摘要；写入失败时返回 `true`。
async fn emit_json(opts : Opts, text : String, summary : () -> Unit) -> Bool {
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the component receipt output")
        return true
      }
      if opts.json {
        @asyncstdio.stdout.write(@utf8.encode(text))
      } else {
        summary()
      }
    }
    _ =>
      if opts.json {
        @asyncstdio.stdout.write(@utf8.encode(text))
      } else {
        summary()
      }
  }
  false
}

///|
fn read_component_job(
  opts : Opts,
  path : String,
) -> Result[@component.ComponentJob, Int32] {
  let bytes = match read_input(path) {
    Some(value) => value
    None => return Err(2)
  }
  let text = @utf8.decode_lossy(bytes)
  try @component.parse_component_job(text) catch {
    @component.ComponentError::ComponentMalformed(message) => {
      let _ = component_input_error(opts, "malformed", "CR-E001", message, 2)
      Err(2)
    }
    @component.ComponentError::ComponentUnsupported(message) => {
      let _ = component_input_error(
        opts, "unknown-format", "CR-E002", message, 6,
      )
      Err(6)
    }
    @component.ComponentError::ComponentResourceLimit(message) => {
      let _ = component_input_error(
        opts, "resource-limit", "CR-E003", message, 7,
      )
      Err(7)
    }
  } noraise {
    value => Ok(value)
  }
}

///|
fn read_declared_receipt(
  opts : Opts,
  path : String,
) -> Result[@component.ComponentReceipt, Int32] {
  let bytes = match read_input(path) {
    Some(value) => value
    None => return Err(2)
  }
  let text = @utf8.decode_lossy(bytes)
  try @component.parse_component_receipt(text) catch {
    @component.ComponentError::ComponentMalformed(message) => {
      let _ = component_input_error(opts, "malformed", "CR-E001", message, 2)
      Err(2)
    }
    @component.ComponentError::ComponentUnsupported(message) => {
      let _ = component_input_error(
        opts, "unknown-format", "CR-E002", message, 6,
      )
      Err(6)
    }
    @component.ComponentError::ComponentResourceLimit(message) => {
      let _ = component_input_error(
        opts, "resource-limit", "CR-E003", message, 7,
      )
      Err(7)
    }
  } noraise {
    value => Ok(value)
  }
}

///|
fn load_component_artifacts(
  opts : Opts,
  base : String,
  job : @component.ComponentJob,
) -> Result[ComponentArtifacts, Int32] {
  let component = match
    read_component_input(job_resolve(base, job.component_path), "component") {
    Ok(value) => value
    Err(message) => {
      let _ = component_input_error(opts, "malformed", "CR-E005", message, 2)
      return Err(2)
    }
  }
  let contract_bytes = match
    read_component_input(job_resolve(base, job.contract_path), "contract") {
    Ok(value) => value
    Err(message) => {
      let _ = component_input_error(opts, "malformed", "CR-E005", message, 2)
      return Err(2)
    }
  }
  let contract_text = @utf8.decode_lossy(contract_bytes)
  let outer_metered = match read_core_module(opts, base, job.outer, "outer") {
    Ok(value) => value
    Err(code) => return Err(code)
  }
  let outer_original = match
    read_core_original(opts, base, job.outer, "outer") {
    Ok(value) => value
    Err(code) => return Err(code)
  }
  let inner_metered = match read_core_module(opts, base, job.inner, "inner") {
    Ok(value) => value
    Err(code) => return Err(code)
  }
  let inner_original = match
    read_core_original(opts, base, job.inner, "inner") {
    Ok(value) => value
    Err(code) => return Err(code)
  }
  Ok({
    component,
    contract_text,
    outer_metered,
    outer_original,
    inner_metered,
    inner_original,
  })
}

///|
fn read_core_module(
  opts : Opts,
  base : String,
  instance : @component.ComponentJobInstance,
  label : String,
) -> Result[Bytes, Int32] {
  match read_component_input(job_resolve(base, instance.module_path), label) {
    Ok(value) => Ok(value)
    Err(message) => {
      let _ = component_input_error(opts, "malformed", "CR-E005", message, 2)
      Err(2)
    }
  }
}

///|
fn read_core_original(
  opts : Opts,
  base : String,
  instance : @component.ComponentJobInstance,
  label : String,
) -> Result[Bytes, Int32] {
  match
    read_component_input(
      job_resolve(base, instance.original_path),
      label + " original",
    ) {
    Ok(value) => Ok(value)
    Err(message) => {
      let _ = component_input_error(opts, "malformed", "CR-E005", message, 2)
      Err(2)
    }
  }
}

///|
fn read_component_input(path : String, label : String) -> Result[Bytes, String] {
  match read_input(path) {
    Some(value) => Ok(value)
    None => Err("cannot read the " + label + " file: " + path)
  }
}

///|
fn make_receipt(
  opts : Opts,
  job : @component.ComponentJob,
  artifacts : ComponentArtifacts,
) -> Result[@component.ComponentReceipt, Int32] {
  try
    @component.make_component_receipt(
      job,
      artifacts.component,
      artifacts.contract_text,
      artifacts.outer_metered,
      artifacts.outer_original,
      artifacts.inner_metered,
      artifacts.inner_original,
    )
  catch {
    @component.ComponentError::ComponentMalformed(message) => {
      let _ = component_input_error(opts, "malformed", "CR-E004", message, 2)
      Err(2)
    }
    @component.ComponentError::ComponentUnsupported(message) => {
      let _ = component_input_error(
        opts, "unknown-format", "CR-E004", message, 6,
      )
      Err(6)
    }
    @component.ComponentError::ComponentResourceLimit(message) => {
      let _ = component_input_error(
        opts, "resource-limit", "CR-E004", message, 7,
      )
      Err(7)
    }
  } noraise {
    value => Ok(value)
  }
}

///|
fn component_input_error(
  opts : Opts,
  result : String,
  code : String,
  message : String,
  exit_code : Int32,
) -> Int32 {
  if opts.json {
    println(@component.component_error_json(result, code, message))
  } else {
    eprintln(message)
  }
  exit_code
}

///|
fn print_component_summary(receipt : @component.ComponentReceipt) -> Unit {
  println("component-receipt: " + receipt.result)
  println("  contract_sha256=" + receipt.contract_sha256)
  println(
    "  component_sha256=" +
    receipt.component.sha256 +
    " (" +
    receipt.component.size_bytes.to_string() +
    " bytes)",
  )
  print_core_summary("outer", receipt.outer)
  print_core_summary("inner", receipt.inner)
  println(
    "  wiring=" +
    receipt.wiring.import_module +
    "." +
    receipt.wiring.import_field,
  )
  for check in receipt.checks {
    println("  " + check.id + ": " + check.status)
  }
}

///|
fn print_core_summary(
  label : String,
  core : @component.ComponentCoreReceipt,
) -> Unit {
  println(
    "  " +
    label +
    " " +
    core.name +
    " export=" +
    core.export_name +
    " level=" +
    core.verification_level +
    " cert=" +
    core.certificate_sha256,
  )
}

///|
fn print_component_check_summary(
  report : @component.ComponentCheckReport,
) -> Unit {
  println("component-receipt-check: " + report.result)
  println(
    "  digest=" + report.digest_status + " binding=" + report.binding_status,
  )
  println("  receipt_sha256=" + report.receipt_sha256)
  if report.mismatches.length() > 0 {
    println("  mismatches:")
    let mut i = 0
    for item in report.mismatches {
      if i >= 10 {
        break
      }
      println(
        "    " +
        item.field +
        ": declared=" +
        item.declared +
        " recomputed=" +
        item.recomputed,
      )
      i = i + 1
    }
  }
  for check in report.checks {
    println("  " + check.id + ": " + check.status)
  }
}
