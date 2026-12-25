///|
/// `gc-check-instrument`：独立复核 GC 插桩制品。
///
/// 从原模块与插桩模块重建站点，核对 `gc-cost-v1` 规则、布局追加和站点
/// 片段；擦除后的模块必须与原模块逐字节相等。给出 `--report FILE` 时，
/// 还从报告字段重建规范摘要并绑定模块、成本模型与布局身份。
///
/// 退出码：0 `verified`、3 `mismatch`、2 输入或解析错误、1 用法。

///|
async fn cmd_gc_check_instrument(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 2 {
    eprintln(
      "usage: liwenfuel gc-check-instrument <original.wasm> <metered.wasm> [--profile gc-restricted-1|gc-restricted-2] [--exact] [--report FILE] [--json] [-o FILE]",
    )
    return 1
  }
  let original_path = opts.positional[0]
  let metered_path = opts.positional[1]
  if original_path == "-" && metered_path == "-" {
    eprintln("original and metered modules cannot both read standard input")
    return 1
  }
  if opts.profile == Some("gc-restricted-2") {
    match opts.report {
      Some(_) => {
        eprintln("gc-check-instrument does not bind a report for gc-restricted-2")
        return 1
      }
      None => ()
    }
    let original = match read_input_or_stdin(original_path) {
      Some(value) => value
      None => return 2
    }
    let metered = match read_input_or_stdin(metered_path) {
      Some(value) => value
      None => return 2
    }
    if opts.independent {
      let report = @gcprofile.verify_gc_restricted_2_independent(
        metered, Some(original),
      )
      let text = "{\"schema_version\":\"gc-check-instrument-v2\",\"ok\":" +
        (if report.ok { "true" } else { "false" }) +
        ",\"level\":" +
        json_q(report.level) +
        ",\"functions_checked\":" +
        report.functions_checked.to_string() +
        ",\"charge_points\":" +
        report.charge_points.to_string() +
        ",\"erased_sha256\":" +
        json_q(report.erased_sha256) +
        ",\"violations\":[" +
        gc_violations_json(report.violations) +
        "]}\n"
      match opts.output {
        Some(path) if path != "-" => {
          if !write_text_atomic(path, text) {
            eprintln("cannot write the GC instrument check report")
            return 2
          }
        }
        _ => ()
      }
      if opts.json {
        println(text)
      } else {
        println(
          "gc-check-instrument: " +
          (if report.ok { "verified" } else { "mismatch" }) +
          " (gc-restricted-2 independent V5 line scan)",
        )
        println(
          "  level=" +
          report.level +
          " functions=" +
          report.functions_checked.to_string() +
          " charge_points=" +
          report.charge_points.to_string(),
        )
        for violation in report.violations {
          println(
            "  " +
            violation.code +
            " func[" +
            violation.func_index.to_string() +
            "] @" +
            violation.instr_offset.to_string() +
            " " +
            violation.detail,
          )
        }
      }
      if report.ok {
        return 0
      }
      return 3
    }
    if opts.exact {
      let report = try
        @gcprofile.verify_gc_restricted_2_coalesced(original, metered)
      catch {
        error => {
          eprintln("gc-check-instrument: " + error.describe())
          return 2
        }
      } noraise {
        value => value
      }
      let text = "{\"schema_version\":\"gc-check-instrument-v2\",\"ok\":" +
        (if report.ok { "true" } else { "false" }) +
        ",\"level\":" +
        json_q(report.level) +
        ",\"functions_checked\":" +
        report.functions_checked.to_string() +
        ",\"charge_points\":" +
        report.charge_points.to_string() +
        ",\"erased_sha256\":" +
        json_q(report.erased_sha256) +
        ",\"violations\":[" +
        gc_violations_json(report.violations) +
        "]}\n"
      match opts.output {
        Some(path) if path != "-" => {
          if !write_text_atomic(path, text) {
            eprintln("cannot write the GC instrument check report")
            return 2
          }
        }
        _ => ()
      }
      if opts.json {
        println(text)
      } else {
        println(
          "gc-check-instrument: " +
          (if report.ok { "verified" } else { "mismatch" }) +
          " (gc-restricted-2 exact-coalesced)",
        )
        println(
          "  level=" +
          report.level +
          " charge_points=" +
          report.charge_points.to_string(),
        )
        println("  erased_sha256=" + report.erased_sha256)
        for violation in report.violations {
          println(
            "  " +
            violation.code +
            " func[" +
            violation.func_index.to_string() +
            "] @" +
            violation.instr_offset.to_string() +
            " " +
            violation.detail,
          )
        }
      }
      if report.ok {
        return 0
      }
      return 3
    }
    let check = try @gcprofile.gc_instrument_check_v2(original, metered) catch {
      error => {
        eprintln("gc-check-instrument: " + error.describe())
        return 2
      }
    } noraise {
      value => value
    }
    let text = check.to_json() + "\n"
    match opts.output {
      Some(path) if path != "-" => {
        if !write_text_atomic(path, text) {
          eprintln("cannot write the GC instrument check report")
          return 2
        }
        if opts.json {
          println(text)
        } else {
          print_gc_instrument2_check_summary(check)
        }
      }
      _ => if opts.json {
        println(text)
      } else {
        print_gc_instrument2_check_summary(check)
      }
    }
    if check.status == "verified" {
      return 0
    }
    return 3
  }
  match opts.profile {
    None | Some("gc-restricted-1") => ()
    Some(other) => {
      eprintln(
        "gc-check-instrument supports gc-restricted-1 or gc-restricted-2, got " + other,
      )
      return 1
    }
  }
  if opts.independent || opts.exact {
    eprintln(
      "gc-check-instrument: --independent and --exact require --profile gc-restricted-2",
    )
    return 1
  }
  let report_path = match opts.report {
    Some("-") => {
      eprintln("--report does not read standard input; point it at a file")
      return 1
    }
    Some(value) => Some(value)
    None => None
  }
  let original = match read_input_or_stdin(original_path) {
    Some(value) => value
    None => return 2
  }
  let metered = match read_input_or_stdin(metered_path) {
    Some(value) => value
    None => return 2
  }
  let report = match report_path {
    Some(path) => {
      let text = match read_input_or_stdin(path) {
        Some(value) => @utf8.decode_lossy(value)
        None => return 2
      }
      let parsed = try @gcprofile_legacy.parse_gc_instrument_report(text) catch {
        error => {
          eprintln("gc-check-instrument: " + error.describe())
          return 2
        }
      } noraise {
        value => value
      }
      Some(parsed)
    }
    None => None
  }
  let check = try @gcprofile_legacy.gc_instrument_check_v1(original, metered, report) catch {
    error => {
      eprintln("gc-check-instrument: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let text = check.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC instrument check report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_instrument_check_summary(check)
      }
    }
    _ => if opts.json {
      println(text)
    } else {
      print_gc_instrument_check_summary(check)
    }
  }
  if check.status == "verified" {
    0
  } else {
    3
  }
}

///|
fn print_gc_instrument_check_summary(
  check : @gcprofile_legacy.GcInstrumentCheckReport,
) -> Unit {
  println(
    "gc-check-instrument: " +
    check.status +
    " (" +
    check.profile_version +
    ")",
  )
  println(
    "  expected_sites=" +
    check.expected_sites.to_string() +
    " checked_sites=" +
    check.checked_sites.to_string(),
  )
  println(
    "  erased_bytes_equal=" +
    (if check.erased_bytes_equal { "true" } else { "false" }) +
    " report_bound=" +
    (if check.report_bound { "true" } else { "false" }),
  )
  println("  erased_sha256=" + check.erased_sha256)
  for mismatch in check.mismatches {
    println("  mismatch: " + mismatch)
  }
  println("  check_sha256=" + check.check_sha256)
}

///|
fn print_gc_instrument2_check_summary(
  check : @gcprofile.GcInstrument2CheckReport,
) -> Unit {
  println(
    "gc-check-instrument: " +
    check.status +
    " (" +
    check.profile_version +
    ")",
  )
  println(
    "  expected_sites=" +
    check.expected_sites.to_string() +
    " checked_sites=" +
    check.checked_sites.to_string(),
  )
  println(
    "  erased_bytes_equal=" +
    (if check.erased_bytes_equal { "true" } else { "false" }),
  )
  println("  erased_sha256=" + check.erased_sha256)
  for mismatch in check.mismatches {
    println("  mismatch: " + mismatch)
  }
  println("  check_sha256=" + check.check_sha256)
}
