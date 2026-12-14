///|
/// `gc-metering-plan`：把 GC 指令清单与 `gc-cost-v0` 规则绑定成计量点。
///
/// 计划不插桩、不执行、不签发收据；存在运行期站点时状态为
/// `planned-incomplete`。
///
/// 退出码：0 成功、1 用法、2 输入/解析错误、2 写文件失败。

///|
async fn cmd_gc_metering_plan(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-metering-plan <module.wasm> [--profile VERSION] [--json] [-o FILE]",
    )
    return 1
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  let selector = match opts.profile {
    None => 0
    Some("gc-restricted-0") => 0
    Some("gc-restricted-1") => 1
    Some(other) => {
      eprintln("unknown GC profile: " + other)
      return 1
    }
  }
  let plan = try {
    if selector == 1 {
      @gcprofile_legacy.gc_metering_plan_v1(bytes)
    } else {
      @gcprofile_legacy.gc_metering_plan(bytes)
    }
  } catch {
    error => {
      eprintln("gc-metering-plan: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let text = plan.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC metering plan")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_metering_summary(plan)
      }
    }
    _ => if opts.json { println(text) } else { print_gc_metering_summary(plan) }
  }
  0
}

///|
fn print_gc_metering_summary(plan : @gcprofile_legacy.GcMeteringPlan) -> Unit {
  println("gc-metering-plan: " + plan.status + " (" + plan.profile_version + ")")
  println("  module_sha256=" + plan.module_sha256)
  println(
    "  cost_model=" +
    plan.cost_model +
    " cost_model_sha256=" +
    plan.cost_model_sha256,
  )
  println(
    "  bodies=" +
    plan.body_count.to_string() +
    " sites=" +
    plan.instruction_count.to_string() +
    " static=" +
    plan.static_sites.to_string() +
    " immediate=" +
    plan.immediate_sites.to_string() +
    " dynamic=" +
    plan.dynamic_sites.to_string(),
  )
  println(
    "  static_precharge_total=" +
    plan.static_precharge_total.to_string() +
    " static_complete=" +
    meter_bool_text(plan.static_complete) +
    " receipt_ready=" +
    meter_bool_text(plan.receipt_ready),
  )
  for site in plan.sites {
    let cost_text = match site.static_cost {
      Some(value) => "cost=" + value.to_string()
      None => "cost=runtime"
    }
    println(
      "  body[" +
      site.body_index.to_string() +
      "] @" +
      site.offset.to_string() +
      " " +
      site.name +
      " " +
      site.source +
      " " +
      site.checkpoint +
      " " +
      cost_text,
    )
  }
  println("  plan_sha256=" + plan.plan_sha256)
}

///|
fn meter_bool_text(value : Bool) -> String {
  if value {
    "true"
  } else {
    "false"
  }
}
