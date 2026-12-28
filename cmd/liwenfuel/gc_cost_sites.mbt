///|
/// `gc-cost-sites`：为 `gc-restricted-2` 解码出的 GC 指令推导成本。
///
/// 命令只做静态分析：长度操作数能由紧邻的 `i32.const` 确定时按
/// `gc-cost-v2` 的公式求值，否则站点标记为未解析且整体总成本为
/// `null`。不插桩、不计量、不签发收据。
///
/// 退出码：0 成功、1 用法、2 输入或解析错误、2 写文件失败。

///|
async fn cmd_gc_cost_sites(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-cost-sites <module.wasm> [--profile gc-restricted-2] [--json] [-o FILE]",
    )
    return 1
  }
  match opts.profile {
    None | Some("gc-restricted-2") => ()
    Some(other) => {
      eprintln("gc-cost-sites supports gc-restricted-2 only: " + other)
      return 1
    }
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  let report = try @gcprofile.gc_cost_sites_v2(bytes) catch {
    error => {
      eprintln("gc-cost-sites: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let text = report.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC cost site report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_cost_sites_summary(report)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_cost_sites_summary(report)
      }
  }
  0
}

///|
fn print_gc_cost_sites_summary(report : @gcprofile.GcCostSitesReport) -> Unit {
  println(
    "gc-cost-sites: " + report.cost_model + " (" + report.profile_version + ")",
  )
  println(
    "  status=" +
    report.status +
    " gc_instructions=" +
    report.gc_instruction_count.to_string() +
    " resolved=" +
    report.resolved_sites.to_string() +
    " unresolved=" +
    report.unresolved_sites.to_string(),
  )
  match report.total_cost {
    Some(value) => println("  total_cost=" + value.to_string())
    None => println("  total_cost=null")
  }
  for site in report.sites {
    match site.cost {
      Some(value) =>
        println(
          "  site body=" +
          site.body_index.to_string() +
          " offset=0x" +
          @wasm.hex_of(site.offset) +
          " 0x" +
          hex2_text(site.subopcode) +
          " " +
          site.name +
          " units=" +
          site.units.to_string() +
          " cost=" +
          value.to_string(),
        )
      None =>
        println(
          "  site body=" +
          site.body_index.to_string() +
          " offset=0x" +
          @wasm.hex_of(site.offset) +
          " 0x" +
          hex2_text(site.subopcode) +
          " " +
          site.name +
          " unresolved=" +
          site.reason,
        )
    }
  }
  println("  report_sha256=" + report.report_sha256)
}
