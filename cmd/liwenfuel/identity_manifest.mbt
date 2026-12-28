///|
/// `identity-manifest`：发布版本化身份清单（远期规划 §4.1）。
///
/// 清单把成本模型、动态公式、强制策略、Core ABI、特性矩阵、规则集、
/// GC Profile 与 GC 成本模型的独立摘要汇总在一起，并列出公开报告格式、
/// 验证层级、证据能力、适配器能力、观测阶段与不可比较类别。
///
/// 该命令只汇总发布身份，不改变任何身份的计算方式，也不签发收据。
///
/// 退出码：0 成功、1 用法、2 写文件失败。

///|
async fn cmd_identity_manifest(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 0 {
    eprintln("usage: liwenfuel identity-manifest [--json] [-o FILE]")
    return 1
  }
  let manifest = @identity.identity_manifest()
  let text = manifest.to_json() + "\n"
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the identity manifest")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_identity_summary(manifest)
      }
    }
    _ =>
      if opts.json {
        println(text)
      } else {
        print_identity_summary(manifest)
      }
  }
  0
}

///|
fn manifest_bool_text(value : Bool) -> String {
  if value {
    "true"
  } else {
    "false"
  }
}

///|
fn print_identity_summary(manifest : @identity.IdentityManifest) -> Unit {
  println(
    "identity-manifest: " +
    manifest.schema_version +
    " tool=" +
    manifest.tool +
    " spec=" +
    manifest.spec,
  )
  println("  identities=" + manifest.identities.length().to_string())
  for item in manifest.identities {
    println(
      "  identity " +
      item.kind +
      " id=" +
      item.id +
      " status=" +
      item.status +
      " sha256=" +
      item.sha256,
    )
  }
  println(
    "  formats=" +
    manifest.formats.length().to_string() +
    " levels=" +
    manifest.verification_levels.length().to_string() +
    " evidence=" +
    manifest.evidence_capabilities.length().to_string(),
  )
  for item in manifest.adapters {
    println(
      "  adapter " +
      item.id +
      " same_instance=" +
      manifest_bool_text(item.same_instance_execution) +
      " precharge=" +
      manifest_bool_text(item.pre_execution_budget) +
      " ledger=" +
      manifest_bool_text(item.post_execution_ledger) +
      " traps=" +
      manifest_bool_text(item.trap_classification),
    )
  }
  println("  phases=" + join_text(manifest.observation_phases))
  println("  incomparability=" + join_text(manifest.incomparability))
  println("  manifest_sha256=" + manifest.manifest_sha256)
}
