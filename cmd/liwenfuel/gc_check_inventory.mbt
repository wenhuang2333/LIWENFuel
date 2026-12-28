///|
/// `gc-check-inventory`：独立检查 GC 指令清单（远期规划 §3.2）。
///
/// 第二实现从模块字节重建每条 GC 指令的子操作码、名称、立即数种类/值与
/// 绝对偏移，并与第一份清单逐行比对。给 `--inventory FILE` 时先严格读取
/// 已发布清单并重算摘要，再进入同一比对。检查不改变准入，也不验证插桩制品。
///
/// 退出码：0 `verified`、3 `mismatch`、1 用法、2 输入错误。

///|
async fn cmd_gc_check_inventory(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-check-inventory <module.wasm|-> [--profile VERSION] [--inventory FILE] [--json] [-o FILE]",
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
  match opts.inventory {
    Some(path) if path == "-" && opts.positional[0] == "-" => {
      eprintln("module and --inventory cannot both read standard input")
      return 1
    }
    _ => ()
  }
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(b) => b
    None => return 2
  }
  let check = match opts.inventory {
    Some(path) => {
      let inventory_text = match read_input_or_stdin(path) {
        Some(value) => @utf8.decode_lossy(value)
        None => return 2
      }
      try
        @gcprofile.gc_inventory_report_check_for(bytes, inventory_text, profile)
      catch {
        e => {
          eprintln("cannot check the published inventory: " + e.describe())
          return 2
        }
      } noraise {
        c => c
      }
    }
    None => {
      let report = try
        @gcprofile.gc_instruction_inventory_report_for(bytes, profile)
      catch {
        e => {
          eprintln("cannot inventory the module: " + e.describe())
          return 2
        }
      } noraise {
        r => r
      }
      try @gcprofile.gc_inventory_check_for(bytes, report, profile) catch {
        e => {
          eprintln("cannot check the inventory: " + e.describe())
          return 2
        }
      } noraise {
        c => c
      }
    }
  }
  let text = check.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC inventory check report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_inventory_check_summary(check)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_inventory_check_summary(check)
      }
  }
  if check.status == "verified" {
    0
  } else {
    3
  }
}

///|
fn print_gc_inventory_check_summary(
  report : @gcprofile.GcInventoryCheck,
) -> Unit {
  println(
    "gc-check-inventory: " +
    report.status +
    " instructions expected=" +
    report.expected_instructions.to_string() +
    " actual=" +
    report.actual_instructions.to_string() +
    " immediates expected=" +
    report.expected_immediates.to_string() +
    " actual=" +
    report.actual_immediates.to_string() +
    " mismatches=" +
    report.mismatches.length().to_string(),
  )
  println("  module_sha256=" + report.module_sha256)
  println("  inventory_sha256=" + report.inventory_sha256)
  println("  second_sha256=" + report.second_sha256)
  for item in report.mismatches {
    println(
      "  mismatch " +
      item.field +
      " expected=" +
      item.expected +
      " actual=" +
      item.actual,
    )
  }
}
