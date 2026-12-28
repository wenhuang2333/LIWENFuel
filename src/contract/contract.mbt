///|
/// C0 契约身份（远期规划 §3.3）：为一组规范化 WIT 契约描述生成稳定摘要。
///
/// LIWENFuel 不建设 WIT 解析器。外部工具按 `wit-canonical-v1` 规则输出
/// 契约描述；本包只校验字段、消除输入顺序和空白差异，再对长度前缀的
/// 规范编码求 SHA-256。
///
/// 契约身份与 Core 的 `rule_sha256` 分层：本包不读取成本模型，也不把
/// 契约摘要写进任何 Core 规则身份。

///|
pub const CONTRACT_SCHEMA_VERSION : String = "contract-description-v1"

///|
pub const CONTRACT_CANONICALIZATION : String = "wit-canonical-v1"

///|
pub const CONTRACT_MAX_BYTES : Int32 = 1048576

///|
pub const CONTRACT_MAX_FIELD_BYTES : Int32 = 8192

///|
pub const CONTRACT_MAX_WORLDS : Int32 = 1000

///|
pub const CONTRACT_MAX_ITEMS : Int32 = 10000

///|
pub(all) struct ContractPackage {
  ns : String
  name : String
  version : String
}

///|
pub(all) struct ContractItem {
  name : String
  signature : String
}

///|
pub(all) struct ContractWorld {
  name : String
  imports : Array[ContractItem]
  exports : Array[ContractItem]
}

///|
pub(all) struct ContractType {
  name : String
  definition : String
}

///|
pub(all) struct ContractDependency {
  name : String
  contract_sha256 : String
}

///|
pub(all) struct ContractDescription {
  schema_version : String
  canonicalization : String
  pkg : ContractPackage
  types : Array[ContractType]
  dependencies : Array[ContractDependency]
  worlds : Array[ContractWorld]
}

///|
pub(all) suberror ContractError {
  ContractMalformed(String)
  ContractUnsupported(String)
  ContractResourceLimit(String)
}

///|
/// 解析并校验一份契约描述。字段顺序、数组顺序和文本空白不构成身份差异；
/// 语义字段变化会改变身份。
pub fn parse_contract(text : String) -> ContractDescription raise ContractError {
  if @utf8.encode(text).length() > CONTRACT_MAX_BYTES {
    raise ContractError::ContractResourceLimit(
      "contract description exceeds " +
      CONTRACT_MAX_BYTES.to_string() +
      " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise ContractError::ContractMalformed("contract is not valid JSON")
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ =>
      raise ContractError::ContractMalformed("contract must be a JSON object")
  }
  require_keys(
    top,
    [
      "schema_version", "canonicalization", "package", "types", "dependencies", "worlds",
    ],
    "contract",
  )
  let schema = require_string(top, "schema_version", "contract")
  if schema != CONTRACT_SCHEMA_VERSION {
    raise ContractError::ContractUnsupported("unsupported schema: " + schema)
  }
  let canonicalization = require_string(top, "canonicalization", "contract")
  if canonicalization != CONTRACT_CANONICALIZATION {
    raise ContractError::ContractUnsupported(
      "unsupported canonicalization: " + canonicalization,
    )
  }
  let pkg = parse_package(require_object(top, "package", "contract"))
  let types = parse_types(require_array(top, "types", "contract"))
  let dependencies = parse_dependencies(
    require_array(top, "dependencies", "contract"),
  )
  let worlds = parse_worlds(require_array(top, "worlds", "contract"))
  {
    schema_version: schema,
    canonicalization,
    pkg,
    types,
    dependencies,
    worlds,
  }
}

///|
fn parse_package(
  fields : Map[String, Json],
) -> ContractPackage raise ContractError {
  require_keys(fields, ["namespace", "name", "version"], "contract.package")
  {
    ns: require_string(fields, "namespace", "contract.package"),
    name: require_string(fields, "name", "contract.package"),
    version: require_string(fields, "version", "contract.package"),
  }
}

///|
fn parse_types(items : Array[Json]) -> Array[ContractType] raise ContractError {
  if items.length() > CONTRACT_MAX_ITEMS {
    raise ContractError::ContractResourceLimit("contract has too many types")
  }
  let out : Array[ContractType] = []
  let names : Array[String] = []
  for item in items {
    let f = match item {
      Object(inner) => inner
      _ =>
        raise ContractError::ContractMalformed(
          "contract.types entry is not an object",
        )
    }
    require_keys(f, ["name", "definition"], "contract.types entry")
    let name = require_string(f, "name", "contract.types entry")
    require_unique(names, name, "type")
    out.push({
      name,
      definition: require_string(f, "definition", "contract.types entry"),
    })
  }
  out
}

///|
fn parse_dependencies(
  items : Array[Json],
) -> Array[ContractDependency] raise ContractError {
  if items.length() > CONTRACT_MAX_ITEMS {
    raise ContractError::ContractResourceLimit(
      "contract has too many dependencies",
    )
  }
  let out : Array[ContractDependency] = []
  let names : Array[String] = []
  for item in items {
    let f = match item {
      Object(inner) => inner
      _ =>
        raise ContractError::ContractMalformed(
          "contract.dependencies entry is not an object",
        )
    }
    require_keys(f, ["name", "contract_sha256"], "contract.dependencies entry")
    let name = require_string(f, "name", "contract.dependencies entry")
    require_unique(names, name, "dependency")
    out.push({
      name,
      contract_sha256: require_hex64(
        f, "contract_sha256", "contract.dependencies entry",
      ),
    })
  }
  out
}

///|
fn parse_worlds(
  items : Array[Json],
) -> Array[ContractWorld] raise ContractError {
  if items.length() > CONTRACT_MAX_WORLDS {
    raise ContractError::ContractResourceLimit("contract has too many worlds")
  }
  if items.length() == 0 {
    raise ContractError::ContractMalformed("contract.worlds must not be empty")
  }
  let out : Array[ContractWorld] = []
  let names : Array[String] = []
  for item in items {
    let f = match item {
      Object(inner) => inner
      _ =>
        raise ContractError::ContractMalformed(
          "contract.worlds entry is not an object",
        )
    }
    require_keys(f, ["name", "imports", "exports"], "contract.worlds entry")
    let name = require_string(f, "name", "contract.worlds entry")
    require_unique(names, name, "world")
    out.push({
      name,
      imports: parse_items(require_array(f, "imports", "contract.worlds entry")),
      exports: parse_items(require_array(f, "exports", "contract.worlds entry")),
    })
  }
  out
}

///|
fn parse_items(items : Array[Json]) -> Array[ContractItem] raise ContractError {
  if items.length() > CONTRACT_MAX_ITEMS {
    raise ContractError::ContractResourceLimit("a world has too many items")
  }
  let out : Array[ContractItem] = []
  let names : Array[String] = []
  for item in items {
    let f = match item {
      Object(inner) => inner
      _ => raise ContractError::ContractMalformed("world item is not an object")
    }
    require_keys(f, ["name", "signature"], "world item")
    let name = require_string(f, "name", "world item")
    require_unique(names, name, "world item")
    out.push({ name, signature: require_string(f, "signature", "world item"), })
  }
  out
}

///|
fn require_unique(
  names : Array[String],
  name : String,
  what : String,
) -> Unit raise ContractError {
  for existing in names {
    if existing == name {
      raise ContractError::ContractMalformed("duplicate " + what + ": " + name)
    }
  }
  names.push(name)
}

///|
/// 规范编码。每个字段带 UTF-8 字节长度前缀，数组按名称的字节序排序，
/// 因此输入 JSON 的键顺序、数组顺序和空白不影响结果。
pub fn ContractDescription::canonical_body(
  self : ContractDescription,
) -> String {
  let b = StringBuilder()
  b.write_string("lf-contract-v1\n")
  add_field(b, "schema", self.schema_version)
  add_field(b, "canonicalization", self.canonicalization)
  b.write_string("package:")
  add_len(b, self.pkg.ns)
  add_len(b, self.pkg.name)
  add_len(b, self.pkg.version)
  b.write_string("\n")
  let types = sorted_types(self.types)
  b.write_string("types:" + types.length().to_string() + "\n")
  for t in types {
    b.write_string("type:")
    add_len(b, t.name)
    add_len(b, t.definition)
    b.write_string("\n")
  }
  let deps = sorted_dependencies(self.dependencies)
  b.write_string("dependencies:" + deps.length().to_string() + "\n")
  for d in deps {
    b.write_string("dependency:")
    add_len(b, d.name)
    add_len(b, d.contract_sha256)
    b.write_string("\n")
  }
  let worlds = sorted_worlds(self.worlds)
  b.write_string("worlds:" + worlds.length().to_string() + "\n")
  for w in worlds {
    b.write_string("world:")
    add_len(b, w.name)
    b.write_string("\n")
    let imports = sorted_items(w.imports)
    b.write_string("imports:" + imports.length().to_string() + "\n")
    for item in imports {
      b.write_string("import:")
      add_len(b, item.name)
      add_len(b, item.signature)
      b.write_string("\n")
    }
    let exports = sorted_items(w.exports)
    b.write_string("exports:" + exports.length().to_string() + "\n")
    for item in exports {
      b.write_string("export:")
      add_len(b, item.name)
      add_len(b, item.signature)
      b.write_string("\n")
    }
  }
  b.to_string()
}

///|
/// 契约身份：规范编码的 SHA-256。它只回答“这是同一份规范化契约吗”，
/// 不回答成本规则、执行预算或发布者身份。
pub fn ContractDescription::identity(self : ContractDescription) -> String {
  @cert.sha256_hex(@utf8.encode(self.canonical_body()))
}

///|
fn add_field(b : StringBuilder, tag : String, value : String) -> Unit {
  b.write_string(tag)
  b.write_string(":")
  add_len(b, value)
  b.write_string("\n")
}

///|
fn add_len(b : StringBuilder, value : String) -> Unit {
  b.write_string(@utf8.encode(value).length().to_string())
  b.write_string(":")
  b.write_string(value)
}

///|
fn sorted_types(items : Array[ContractType]) -> Array[ContractType] {
  let out = items.copy()
  out.sort_by(fn(a, b) { compare_name(a.name, b.name) })
  out
}

///|
fn sorted_dependencies(
  items : Array[ContractDependency],
) -> Array[ContractDependency] {
  let out = items.copy()
  out.sort_by(fn(a, b) { compare_name(a.name, b.name) })
  out
}

///|
fn sorted_worlds(items : Array[ContractWorld]) -> Array[ContractWorld] {
  let out = items.copy()
  out.sort_by(fn(a, b) { compare_name(a.name, b.name) })
  out
}

///|
fn sorted_items(items : Array[ContractItem]) -> Array[ContractItem] {
  let out = items.copy()
  out.sort_by(fn(a, b) { compare_name(a.name, b.name) })
  out
}

///|
fn compare_name(a : String, b : String) -> Int32 {
  let x = @utf8.encode(a)
  let y = @utf8.encode(b)
  let n = if x.length() < y.length() { x.length() } else { y.length() }
  let mut i = 0
  while i < n {
    let d = x[i].to_int() - y[i].to_int()
    if d != 0 {
      return d
    }
    i = i + 1
  }
  x.length() - y.length()
}

///|
fn require_keys(
  fields : Map[String, Json],
  keys : Array[String],
  what : String,
) -> Unit raise ContractError {
  if fields.length() != keys.length() {
    raise ContractError::ContractMalformed(
      what +
      " has " +
      fields.length().to_string() +
      " fields, expected " +
      keys.length().to_string(),
    )
  }
  for key in keys {
    if !fields.contains(key) {
      raise ContractError::ContractMalformed(what + " is missing " + key)
    }
  }
}

///|
fn require_object(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Map[String, Json] raise ContractError {
  match fields.get(key) {
    Some(Object(inner)) => inner
    _ =>
      raise ContractError::ContractMalformed(
        what + "." + key + " must be an object",
      )
  }
}

///|
fn require_array(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Array[Json] raise ContractError {
  match fields.get(key) {
    Some(Array(items)) => items
    _ =>
      raise ContractError::ContractMalformed(
        what + "." + key + " must be an array",
      )
  }
}

///|
fn require_string(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise ContractError {
  match fields.get(key) {
    Some(String(value)) =>
      if value.length() == 0 {
        raise ContractError::ContractMalformed(
          what + "." + key + " must not be empty",
        )
      } else if @utf8.encode(value).length() > CONTRACT_MAX_FIELD_BYTES {
        raise ContractError::ContractResourceLimit(
          what +
          "." +
          key +
          " exceeds " +
          CONTRACT_MAX_FIELD_BYTES.to_string() +
          " bytes",
        )
      } else {
        reject_control(value, what + "." + key)
        value
      }
    _ =>
      raise ContractError::ContractMalformed(
        what + "." + key + " must be a string",
      )
  }
}

///|
fn reject_control(value : String, what : String) -> Unit raise ContractError {
  for i in 0..<value.length() {
    let c = value[i].to_int()
    if c < 0x20 || c == 0x7F {
      raise ContractError::ContractMalformed(
        what + " contains a control character",
      )
    }
  }
}

///|
fn require_hex64(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> String raise ContractError {
  let value = require_string(fields, key, what)
  if value.length() != 64 {
    raise ContractError::ContractMalformed(
      what + "." + key + " must be 64 lowercase hex characters",
    )
  }
  for i in 0..<64 {
    let c = value[i].to_int()
    let ok = (c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x66)
    if !ok {
      raise ContractError::ContractMalformed(
        what + "." + key + " must be 64 lowercase hex characters",
      )
    }
  }
  value
}
