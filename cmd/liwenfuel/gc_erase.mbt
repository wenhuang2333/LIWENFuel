///|
/// `gc-erase`：擦除 `gc-metering-layout-v1` 与全部静态预扣片段。
///
/// 输出是擦除后的模块字节；是否与原模块逐字节相等由
/// `gc-check-instrument <original> <metered>` 独立复核。本命令不读取原模块。
///
/// 退出码：0 成功、1 用法、2 输入或解析错误、2 写文件失败。

///|
async fn cmd_gc_erase(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel gc-erase <metered.wasm> [--profile gc-restricted-1|gc-restricted-2] -o FILE",
    )
    return 1
  }
  let v2 = match opts.profile {
    None => false
    Some("gc-restricted-1") => false
    Some("gc-restricted-2") => true
    Some(other) => {
      eprintln(
        "gc-erase supports gc-restricted-1 or gc-restricted-2, got " + other,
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
  let bytes = match read_input_or_stdin(opts.positional[0]) {
    Some(value) => value
    None => return 2
  }
  let erased = if v2 {
    try @gcprofile.gc_erase_v2(bytes) catch {
      error => {
        eprintln("gc-erase: " + error.describe())
        return 2
      }
    } noraise {
      value => value
    }
  } else {
    try @gcprofile.gc_erase_v1(bytes) catch {
      error => {
        eprintln("gc-erase: " + error.describe())
        return 2
      }
    } noraise {
      value => value
    }
  }
  if !write_output_atomic(out_path, erased) {
    eprintln("cannot write the erased module")
    return 2
  }
  if out_path == "-" {
    eprintln(
      "gc-erase: source_sha256=" +
      @cert.sha256_hex(bytes) +
      " erased_sha256=" +
      @cert.sha256_hex(erased),
    )
  } else {
    println("gc-erase: wrote the erased module")
    println("  source_sha256=" + @cert.sha256_hex(bytes))
    println("  erased_sha256=" + @cert.sha256_hex(erased))
    println("  bytes=" + erased.length().to_string())
  }
  0
}
