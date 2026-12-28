///|
/// `gc-inventory`：列出代码节中的 GC 指令与立即数（Phase A 静态分析层）。
///
/// 清单不改变 `gc-restricted-0` 的准入结论；含 GC 指令的模块仍由
/// `gc-admit` 返回 `LF-E002`。
///
/// 退出码：0 扫描成功、1 用法、2 输入或解析错误、2 写文件失败。

///|
async fn cmd_gc_inventory(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-inventory <module.wasm> [--profile VERSION] [--json] [-o FILE]",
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
  let report = try {
    if selector == 1 {
      @gcprofile.gc_instruction_inventory_report_v1(bytes)
    } else {
      @gcprofile.gc_instruction_inventory_report(bytes)
    }
  } catch {
    error => {
      eprintln("gc-inventory: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let text = report.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC instruction inventory")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_inventory_summary(report)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_gc_inventory_summary(report)
      }
  }
  0
}

///|
fn print_gc_inventory_summary(
  report : @gcprofile.GcInstructionInventoryReport,
) -> Unit {
  println(
    "gc-inventory: " + report.status + " (" + report.profile_version + ")",
  )
  println("  module_sha256=" + report.module_sha256)
  println(
    "  bodies=" +
    report.body_count.to_string() +
    " instructions=" +
    report.instruction_count.to_string(),
  )
  for item in report.instructions {
    let mut imm_text = ""
    let mut i = 0
    for imm in item.immediates {
      if i > 0 {
        imm_text = imm_text + ", "
      }
      imm_text = imm_text + imm.kind + "=" + imm.value
      i = i + 1
    }
    println(
      "  body[" +
      item.body_index.to_string() +
      "] @" +
      item.offset.to_string() +
      " " +
      item.name +
      " (" +
      imm_text +
      ")",
    )
  }
  println("  inventory_sha256=" + report.inventory_sha256)
}
