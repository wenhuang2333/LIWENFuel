///|
/// `gc-cost`：发布评估中的 GC 成本规则（远期规划 §3.2）。
///
/// 模型身份是独立的 `gc-cost-v0`，不修改 Core `cost-v1` 的规则摘要，
/// 也不签发收据：所有规则的 `receipt_ready` 为 `false`。命令只打印目录
/// 与独立摘要，不执行计量。
///
/// 退出码：0 成功、1 用法、2 写文件失败。

///|
async fn cmd_gc_cost(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 0 {
    eprintln("usage: liwenfuel gc-cost [--profile VERSION] [--json] [-o FILE]")
    return 1
  }
  let report = match opts.profile {
    None => @gcprofile.gc_cost_model_report()
    Some("gc-restricted-0") => @gcprofile.gc_cost_model_report()
    Some("gc-restricted-1") => @gcprofile.gc_cost_model_report_v1()
    Some("gc-restricted-2") => @gcprofile.gc_cost_model_report_v2()
    Some(other) => {
      eprintln("unknown GC profile: " + other)
      return 1
    }
  }
  let text = report.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC cost model report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_cost_summary(report)
      }
    }
    _ => if opts.json { println(text) } else { print_gc_cost_summary(report) }
  }
  0
}

///|
fn print_gc_cost_summary(report : @gcprofile.GcCostModelReport) -> Unit {
  println("gc-cost: " + report.cost_model + " (" + report.status + ")")
  println(
    "  profile=" +
    report.profile_version +
    " core_cost_model=" +
    report.core_cost_model,
  )
  println(
    "  rules=" +
    report.total_instructions.to_string() +
    " defined=" +
    report.defined_rules.to_string() +
    " receipt_ready=" +
    report.receipt_ready_rules.to_string(),
  )
  println("  ledgers=" + join_text(report.ledgers))
  println("  host=" + join_text(report.host_recorded))
  for rule in report.rules {
    println(
      "  rule 0x" +
      hex2_text(rule.subopcode) +
      " " +
      rule.name +
      " " +
      rule.source.kind() +
      " base=" +
      rule.base.to_string() +
      " per=" +
      rule.per_unit.to_string() +
      " unit=" +
      rule.unit +
      " zero=" +
      rule.zero_length +
      " overflow=" +
      rule.overflow +
      " trap=" +
      rule.trap_order,
    )
  }
  println("  model_sha256=" + report.model_sha256)
}

///|
fn join_text(values : Array[String]) -> String {
  let b = StringBuilder()
  let mut i = 0
  for value in values {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(value)
    i = i + 1
  }
  b.to_string()
}

///|
fn hex2_text(value : Int32) -> String {
  let chars = "0123456789abcdef"
  let hi = (value >> 4) & 0x0F
  let lo = value & 0x0F
  let b = StringBuilder()
  b.write_char(chars[hi].to_int().unsafe_to_char())
  b.write_char(chars[lo].to_int().unsafe_to_char())
  b.to_string()
}
