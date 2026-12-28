///|
/// `gc-precharge-plan`：把 `gc-cost-v2` 的成本来源展开成预扣检查点。
///
/// 静态、立即数与字面长度站点在 `precharge` 检查点结算；长度不是紧邻
/// 字面量的数组族站点在 `runtime-precharge` 检查点读取长度，并按规则
/// 的 `zero_length` / `overflow` / `trap_order` 执行先扣费后 Trap。
/// 计划不插桩、不执行、不签发收据。
///
/// 退出码：0 成功、1 用法、2 输入或解析错误、2 写文件失败。

///|
async fn cmd_gc_precharge_plan(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-precharge-plan <module.wasm> [--profile gc-restricted-2] [--json] [-o FILE]",
    )
    return 1
  }
  match opts.profile {
    None | Some("gc-restricted-2") => ()
    Some(other) => {
      eprintln("gc-precharge-plan supports gc-restricted-2 only: " + other)
      return 1
    }
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  let plan = try @gcprofile.gc_precharge_plan_v2(bytes) catch {
    error => {
      eprintln("gc-precharge-plan: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let text = plan.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC precharge plan")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_precharge_summary(plan)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_precharge_summary(plan)
      }
  }
  0
}

///|
fn print_gc_precharge_summary(plan : @gcprofile.GcPrechargePlan) -> Unit {
  println(
    "gc-precharge-plan: " + plan.cost_model + " (" + plan.profile_version + ")",
  )
  println(
    "  status=" +
    plan.status +
    " instructions=" +
    plan.instruction_count.to_string() +
    " precharge=" +
    plan.precharge_sites.to_string() +
    " runtime=" +
    plan.runtime_sites.to_string(),
  )
  match plan.precharge_total {
    Some(value) => println("  precharge_total=" + value.to_string())
    None => println("  precharge_total=null")
  }
  for site in plan.sites {
    if site.checkpoint == "runtime-precharge" {
      println(
        "  runtime " +
        site.name +
        " body=" +
        site.body_index.to_string() +
        " offset=" +
        site.offset.to_string() +
        " operand=" +
        site.operand +
        " " +
        site.trap_order,
      )
    }
  }
}
