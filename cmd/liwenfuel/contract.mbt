///|
/// `contract-id <contract.json|-> [--json]`：C0 契约身份的 CLI 入口。
///
/// 输入是外部 WIT 工具按 `wit-canonical-v1` 输出的契约描述。本命令只做
/// 严格校验、规范化和 SHA-256，不读取成本模型，也不修改 Core 规则身份。

///|
async fn cmd_contract_id(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 1 {
    eprintln("usage: liwenfuel contract-id <contract.json|-> [--json]")
    return 1
  }
  let text = match read_input_or_stdin(opts.positional[0]) {
    Some(b) => @utf8.decode_lossy(b)
    None => return 2
  }
  let contract = try @contract.parse_contract(text) catch {
    @contract.ContractUnsupported(msg) => {
      eprintln("unsupported contract: " + msg)
      return 6
    }
    @contract.ContractResourceLimit(msg) => {
      eprintln("contract resource limit: " + msg)
      return 7
    }
    @contract.ContractMalformed(msg) => {
      eprintln("bad contract: " + msg)
      return 2
    }
  } noraise {
    c => c
  }
  let id = contract.identity()
  if opts.json {
    println(contract_report_json(contract, id))
  } else {
    println("contract_sha256=" + id)
  }
  0
}

///|
fn contract_report_json(
  contract : @contract.ContractDescription,
  id : String,
) -> String {
  let mut exports = 0
  let mut imports = 0
  for world in contract.worlds {
    exports = exports + world.exports.length()
    imports = imports + world.imports.length()
  }
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"contract-report-v1\",\n")
  b.write_string("  \"contract_sha256\": " + json_q(id) + ",\n")
  b.write_string(
    "  \"canonicalization\": " + json_q(contract.canonicalization) + ",\n",
  )
  b.write_string("  \"package\": {\n")
  b.write_string("    \"namespace\": " + json_q(contract.pkg.ns) + ",\n")
  b.write_string("    \"name\": " + json_q(contract.pkg.name) + ",\n")
  b.write_string("    \"version\": " + json_q(contract.pkg.version) + "\n")
  b.write_string("  },\n")
  b.write_string("  \"counts\": {\n")
  b.write_string(
    "    \"worlds\": " + contract.worlds.length().to_string() + ",\n",
  )
  b.write_string("    \"exports\": " + exports.to_string() + ",\n")
  b.write_string("    \"imports\": " + imports.to_string() + ",\n")
  b.write_string(
    "    \"types\": " + contract.types.length().to_string() + ",\n",
  )
  b.write_string(
    "    \"dependencies\": " + contract.dependencies.length().to_string() + "\n",
  )
  b.write_string("  }\n")
  b.write_string("}")
  b.to_string()
}
