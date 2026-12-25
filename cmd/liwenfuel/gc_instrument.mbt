///|
/// `gc-instrument`：对 `gc-restricted-1` 模块插入静态预扣片段并追加
/// `gc-metering-layout-v1`。
///
/// 只接受规范编码的模块；输出制品与报告绑定 `gc-cost-v1`、布局摘要、
/// 原模块与插桩模块摘要。`receipt_ready` 固定为 `false`。
///
/// 退出码：0 成功、1 用法、2 输入或解析错误、2 写文件失败。

///|
async fn cmd_gc_instrument(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-instrument <module.wasm> [--profile gc-restricted-1|gc-restricted-2] [--exact] [--stack-depth N] [--nan-canon] -o FILE [--report FILE] [--json]",
    )
    return 1
  }
  let v2 = match opts.profile {
    None => false
    Some("gc-restricted-1") => false
    Some("gc-restricted-2") => true
    Some(other) => {
      eprintln(
        "gc-instrument supports gc-restricted-1 or gc-restricted-2, got " + other,
      )
      return 1
    }
  }
  let out_path = match opts.output {
    Some(value) => value
    None => {
      eprintln("missing -o <out.wasm>")
      return 1
    }
  }
  let report_to_stdout = match opts.report {
    Some("-") => true
    _ => false
  }
  if out_path == "-" && report_to_stdout {
    eprintln("cannot write both the module and the report to standard output")
    return 1
  }
  if out_path == "-" && opts.json {
    eprintln("cannot print JSON to standard output while writing the module there")
    return 1
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  let metered = if v2 {
    let has_v2_opts = opts.exact ||
      opts.stack_depth_guard is Some(_) ||
      opts.nan_canon
    let (artifact, report) = if has_v2_opts {
      let gc_opts : @gcprofile.GcV2Options = {
        exact_coalesce: opts.exact,
        stack_depth: match opts.stack_depth_guard {
          Some(limit) =>
            Some(@cost.StackDepthPolicy::{
              mode: @cost.StackLimitMode::UnitDepth,
              max_limit: limit,
              elide_leaf: true,
            })
          None => None
        },
        determinism: if opts.nan_canon {
          Some(@cost.DeterminismPolicy::{
            canonicalize_nan: true,
            reject_nondet_imports: false,
            reject_mutable_imported_globals: false,
            forbid_floats: false,
          })
        } else {
          None
        },
      }
      try @gcprofile.instrument_gc_restricted_2_v2(bytes, gc_opts) catch {
        error => {
          eprintln("gc-instrument: " + error.describe())
          return 2
        }
      } noraise {
        value => value
      }
    } else {
      try @gcprofile.gc_instrument_v2(bytes) catch {
        error => {
          eprintln("gc-instrument: " + error.describe())
          return 2
        }
      } noraise {
        value => value
      }
    }
    if !write_output_atomic(out_path, artifact) {
      eprintln("cannot write the metered module")
      return 2
    }
    let text = report.to_json() + "\n"
    match opts.report {
      Some(path) if path != "-" => {
        if !write_text_atomic(path, text) {
          eprintln("cannot write the GC instrument report")
          return 2
        }
      }
      _ => ()
    }
    if report_to_stdout {
      println(text)
    } else if out_path == "-" {
      eprintln(text)
    } else if opts.json {
      println(text)
    } else {
      print_gc_instrument2_summary(report)
    }
    artifact
  } else {
    if opts.exact || opts.stack_depth_guard is Some(_) || opts.nan_canon {
      eprintln(
        "gc-instrument: --exact, --stack-depth and --nan-canon require --profile gc-restricted-2",
      )
      return 1
    }
    let (artifact, report) = try @gcprofile.gc_instrument_v1(bytes) catch {
      error => {
        eprintln("gc-instrument: " + error.describe())
        return 2
      }
    } noraise {
      value => value
    }
    if !write_output_atomic(out_path, artifact) {
      eprintln("cannot write the metered module")
      return 2
    }
    let text = report.to_json() + "\n"
    match opts.report {
      Some(path) if path != "-" => {
        if !write_text_atomic(path, text) {
          eprintln("cannot write the GC instrument report")
          return 2
        }
      }
      _ => ()
    }
    if report_to_stdout {
      println(text)
    } else if out_path == "-" {
      eprintln(text)
    } else if opts.json {
      println(text)
    } else {
      print_gc_instrument_summary(report)
    }
    artifact
  }
  let _ = metered
  0
}

///|
fn print_gc_instrument2_summary(report : @gcprofile.GcInstrument2Report) -> Unit {
  println(
    "gc-instrument: " +
    report.status +
    " (" +
    report.profile_version +
    ")",
  )
  println("  cost_model=" + report.cost_model)
  println("  layout=" + report.layout_id + " sha256=" + report.layout_sha256)
  println("  original_sha256=" + report.original_sha256)
  println("  instrumented_sha256=" + report.instrumented_sha256)
  println(
    "  bodies=" +
    report.body_count.to_string() +
    " sites=" +
    report.site_count.to_string() +
    " precharge=" +
    report.precharge_sites.to_string() +
    " runtime=" +
    report.runtime_sites.to_string(),
  )
  println(
    "  static_cost_total=" +
    (match report.static_cost_total {
      Some(value) => value.to_string()
      None => "null"
    }) +
    " runtime_operand=" +
    report.runtime_operand,
  )
  for site in report.sites {
    println(
      "  body[" +
      site.body_index.to_string() +
      "] @" +
      site.offset.to_string() +
      " " +
      site.name +
      " " +
      site.checkpoint +
      " cost=" +
      (match site.cost {
        Some(value) => value.to_string()
        None => "null"
      }),
    )
  }
  println("  report_sha256=" + report.report_sha256)
}

///|
fn print_gc_instrument_summary(report : @gcprofile.GcInstrumentReport) -> Unit {
  println(
    "gc-instrument: " +
    report.status +
    " (" +
    report.profile_version +
    ")",
  )
  println("  cost_model=" + report.cost_model)
  println("  layout=" + report.layout_id + " sha256=" + report.layout_sha256)
  println("  original_sha256=" + report.original_sha256)
  println("  instrumented_sha256=" + report.instrumented_sha256)
  println(
    "  bodies=" +
    report.body_count.to_string() +
    " sites=" +
    report.site_count.to_string() +
    " charge_points=" +
    report.charge_points.to_string() +
    " static_cost_total=" +
    report.static_cost_total.to_string(),
  )
  for site in report.sites {
    println(
      "  body[" +
      site.body_index.to_string() +
      "] @" +
      site.offset.to_string() +
      " " +
      site.name +
      " cost=" +
      site.cost.to_string(),
    )
  }
  println("  report_sha256=" + report.report_sha256)
}
