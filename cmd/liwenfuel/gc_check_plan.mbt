///|
/// `gc-check-plan`：用独立第二实现重建 GC 计量计划并逐项比对。
///
/// 不给 `--plan` 时检查由当前模块重新生成的计划；给 `--plan FILE` 时先严格
/// 读取已发布计划，重算其规范摘要，并把模块、Profile 与成本模型绑定逐项
/// 核对后，再交给第二实现重建比对。这是分析层的独立检查：不验证插桩制品，
/// 也不签发收据。差异即 fail-closed。
///
/// 退出码：0 一致、3 差异、2 输入或解析错误、1 用法。

///|
async fn cmd_gc_check_plan(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-check-plan <module.wasm> [--profile VERSION] [--plan FILE] [--json] [-o FILE]",
    )
    return 1
  }
  let profile = match opts.profile {
    None => "gc-restricted-0"
    Some("gc-restricted-0") => "gc-restricted-0"
    Some("gc-restricted-1") => "gc-restricted-1"
    Some(other) => {
      eprintln("unknown GC profile: " + other)
      return 1
    }
  }
  match opts.plan {
    Some(path) if path == "-" && opts.positional[0] == "-" => {
      eprintln("module and --plan cannot both read standard input")
      return 1
    }
    _ => ()
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  let check = match opts.plan {
    Some(path) => {
      let plan_text = match read_input_or_stdin(path) {
        Some(value) => @utf8.decode_lossy(value)
        None => return 2
      }
      try @gcprofile_legacy.gc_plan_report_check_for(bytes, plan_text, profile) catch {
        error => {
          eprintln("gc-check-plan: " + error.describe())
          return 2
        }
      } noraise {
        value => value
      }
    }
    None => {
      let plan = try @gcprofile_legacy.gc_metering_plan_for(bytes, profile) catch {
        error => {
          eprintln("gc-check-plan: " + error.describe())
          return 2
        }
      } noraise {
        value => value
      }
      try @gcprofile_legacy.gc_plan_check_for(bytes, plan, profile) catch {
        error => {
          eprintln("gc-check-plan: " + error.describe())
          return 2
        }
      } noraise {
        value => value
      }
    }
  }
  let text = check.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC plan check report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_plan_check_summary(check)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_plan_check_summary(check)
      }
  }
  if check.status == "verified" {
    0
  } else {
    3
  }
}

///|
fn print_gc_plan_check_summary(check : @gcprofile_legacy.GcPlanCheck) -> Unit {
  println("gc-check-plan: " + check.status + " (" + check.profile_version + ")")
  println("  module_sha256=" + check.module_sha256)
  println("  plan_sha256=" + check.plan_sha256)
  println("  second_sha256=" + check.second_sha256)
  println(
    "  sites expected=" +
    check.expected_sites.to_string() +
    " actual=" +
    check.actual_sites.to_string() +
    " mismatches=" +
    check.mismatches.length().to_string(),
  )
  for item in check.mismatches {
    println(
      "  mismatch[" +
      item.index.to_string() +
      "] " +
      item.field +
      ": expected=" +
      item.expected +
      " actual=" +
      item.actual,
    )
  }
}
