///|
/// `check-identity`：对照已发布的身份向量检查兼容性（远期规划 §4.1 / §6.2）。
///
/// 参考向量是旧的 `identity-manifest-v1` JSON。命令先从向量自身的规范文本
/// 重算摘要，再与当前构建逐身份比较：摘要、ID、状态变化和身份删除判为
/// 不兼容，新增身份单独计数。参考向量不可复算时按畸形输入拒绝。
///
/// 退出码：0 兼容、3 不兼容、1 用法、2 畸形、6 不支持的版本、7 资源超限。

///|
async fn cmd_check_identity(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln(
      "usage: liwenfuel check-identity <manifest.json|-> [--json] [-o FILE]",
    )
    return 1
  }
  let text = match read_input_or_stdin(opts.positional[0]) {
    Some(b) => @utf8.decode_lossy(b)
    None => return 2
  }
  let report = try @identity.check_identity_manifest(text) catch {
    @identity.IdentityCompatMalformed(msg) => {
      eprintln("bad identity vector: " + msg)
      return 2
    }
    @identity.IdentityCompatUnsupported(msg) => {
      eprintln("unsupported identity vector: " + msg)
      return 6
    }
    @identity.IdentityCompatResourceLimit(msg) => {
      eprintln("identity vector resource limit: " + msg)
      return 7
    }
  } noraise {
    r => r
  }
  let output = report.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, output) {
        eprintln("cannot write the identity compatibility report")
        return 2
      }
      if opts.json {
        println(output)
      } else {
        print_identity_compat_summary(report)
      }
    }
    _ =>
      if opts.json {
        println(output)
      } else {
        print_identity_compat_summary(report)
      }
  }
  if report.status == "compatible" {
    0
  } else {
    3
  }
}

///|
fn print_identity_compat_summary(
  report : @identity.IdentityCompatReport,
) -> Unit {
  println("identity-compat: " + report.status)
  println("  reference_manifest_sha256=" + report.reference_manifest_sha256)
  println("  current_manifest_sha256=" + report.current_manifest_sha256)
  println(
    "  unchanged=" +
    report.unchanged_entries.to_string() +
    " added=" +
    report.added_entries.to_string() +
    " incompatible=" +
    report.incompatible_entries.to_string() +
    " incompatible_formats=" +
    report.incompatible_formats.to_string() +
    " incompatible_adapters=" +
    report.incompatible_adapters.to_string(),
  )
  for entry in report.entries {
    if entry.changes.length() > 0 {
      println("  " + entry.kind + " " + join_text(entry.changes))
    }
  }
  for entry in report.formats {
    if entry.changes.length() > 0 {
      println("  format " + entry.id + " " + join_text(entry.changes))
    }
  }
  for entry in report.adapters {
    if entry.changes.length() > 0 {
      let detail = if entry.changed_capabilities.length() > 0 {
        " " + join_text(entry.changed_capabilities)
      } else {
        ""
      }
      println("  adapter " + entry.id + " " + join_text(entry.changes) + detail)
    }
  }
}
