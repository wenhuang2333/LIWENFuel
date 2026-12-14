///|
/// `gc-check-cost`：用第二份成本规则表独立复查 GC 成本模型。
///
/// 不给 `--cost` 时核对由当前实现重新生成的模型；给 `--cost FILE` 时先
/// 严格读取已发布的 `gc-cost-model-v1`，重算其规范摘要，再逐项比较
/// 头部计数、账本、宿主观测项与 31 条规则。这是分析层的独立检查：不
/// 校准成本数值，也不签发收据。差异即 fail-closed。
///
/// 退出码：0 一致、3 差异、2 输入或解析错误、1 用法。

///|
async fn cmd_gc_check_cost(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 0 {
    eprintln(
      "usage: liwenfuel gc-check-cost [--profile VERSION] [--cost FILE] [--json] [-o FILE]",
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
  let check = match opts.cost {
    Some(path) => {
      let text = match read_input_or_stdin(path) {
        Some(value) => @utf8.decode_lossy(value)
        None => return 2
      }
      try @gcprofile_legacy.gc_cost_report_check_for(text, profile) catch {
        error => {
          eprintln("gc-check-cost: " + error.describe())
          return 2
        }
      } noraise {
        value => value
      }
    }
    None => {
      let model = match opts.profile {
        Some("gc-restricted-1") => @gcprofile_legacy.gc_cost_model_report_v1()
        _ => @gcprofile_legacy.gc_cost_model_report()
      }
      @gcprofile_legacy.gc_cost_check_for(model, profile)
    }
  }
  let text = check.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC cost check report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_cost_check_summary(check)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_cost_check_summary(check)
      }
  }
  if check.status == "verified" {
    0
  } else {
    3
  }
}

///|
fn print_gc_cost_check_summary(check : @gcprofile_legacy.GcCostCheckReport) -> Unit {
  println("gc-check-cost: " + check.status + " (" + check.profile_version + ")")
  println("  cost_model=" + check.cost_model)
  println("  expected_model_sha256=" + check.expected_model_sha256)
  println("  actual_model_sha256=" + check.actual_model_sha256)
  println(
    "  rules expected=" +
    check.expected_rules.to_string() +
    " actual=" +
    check.actual_rules.to_string(),
  )
  println(
    "  receipt_ready expected=" +
    check.expected_receipt_ready_rules.to_string() +
    " actual=" +
    check.actual_receipt_ready_rules.to_string(),
  )
  println("  mismatches=" + check.mismatches.length().to_string())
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
