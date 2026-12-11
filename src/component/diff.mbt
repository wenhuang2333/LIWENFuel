///|
/// 组件图比较（P0-4 反例定位）。
///
/// 对两份 `component-graph-v1` 逐字段比较，输出 `component-graph-diff-v1`。
/// 差异路径定位到具体边界：内层 Core Module 摘要、Core Instance 连线、
/// Alias、Canonical `lift`/`lower` 选项、Export、嵌套组件字节摘要。
/// 比较只读外层图，不执行 Canonical ABI，也不判断组件行为是否安全。

///|
/// 组件图差异 schema。
pub const COMPONENT_GRAPH_DIFF_SCHEMA_VERSION : String = "component-graph-diff-v1"

///|
/// 一次组件图比较结果。
pub(all) struct ComponentGraphDiff {
  /// `identical` 或 `changed`
  status : String
  /// 期望组件的 SHA-256
  expected_sha256 : String
  /// 实际组件的 SHA-256
  actual_sha256 : String
  /// 逐字段差异；空表示图结构相同
  differences : Array[String]
}

///|
fn diff_add(
  differences : Array[String],
  path : String,
  expected : String,
  actual : String,
) -> Unit {
  differences.push(path + ": " + expected + " -> " + actual)
}

///|
fn diff_int(
  differences : Array[String],
  path : String,
  expected : Int,
  actual : Int,
) -> Unit {
  if expected != actual {
    diff_add(differences, path, expected.to_string(), actual.to_string())
  }
}

///|
fn diff_string(
  differences : Array[String],
  path : String,
  expected : String,
  actual : String,
) -> Unit {
  if expected != actual {
    diff_add(differences, path, expected, actual)
  }
}

///|
fn diff_bool(
  differences : Array[String],
  path : String,
  expected : Bool,
  actual : Bool,
) -> Unit {
  if expected != actual {
    diff_add(differences, path, expected.to_string(), actual.to_string())
  }
}

///|
fn diff_length(
  differences : Array[String],
  path : String,
  expected : Int,
  actual : Int,
) -> Unit {
  if expected != actual {
    diff_add(
      differences,
      path + ".length",
      expected.to_string(),
      actual.to_string(),
    )
  }
}

///|
fn diff_min(a : Int, b : Int) -> Int {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn diff_string_array(
  differences : Array[String],
  path : String,
  expected : Array[String],
  actual : Array[String],
) -> Unit {
  diff_length(differences, path, expected.length(), actual.length())
  let n = diff_min(expected.length(), actual.length())
  for i in 0..<n {
    diff_string(
      differences,
      path + "[" + i.to_string() + "]",
      expected[i],
      actual[i],
    )
  }
}

///|
fn diff_options(options : Array[String]) -> String {
  let b = StringBuilder()
  let mut first = true
  for item in options {
    if !first {
      b.write_string(" ")
    }
    b.write_string(item)
    first = false
  }
  b.to_string()
}

///|
/// 比较两份组件图。差异按图字段顺序稳定输出，便于逐字节比较与摘要。
pub fn diff_component_graph(
  expected : ComponentGraph,
  actual : ComponentGraph,
) -> ComponentGraphDiff {
  let differences : Array[String] = []
  diff_int(differences, "version", expected.version, actual.version)
  diff_int(differences, "layer", expected.layer, actual.layer)
  diff_string_array(differences, "sections", expected.sections, actual.sections)

  diff_length(
    differences,
    "core_modules",
    expected.core_modules.length(),
    actual.core_modules.length(),
  )
  let module_count = diff_min(
    expected.core_modules.length(),
    actual.core_modules.length(),
  )
  for i in 0..<module_count {
    let e = expected.core_modules[i]
    let a = actual.core_modules[i]
    let path = "core_modules[" + i.to_string() + "]"
    diff_int(differences, path + ".index", e.index, a.index)
    diff_int(differences, path + ".offset", e.offset, a.offset)
    diff_int(differences, path + ".bytes", e.bytes, a.bytes)
    diff_string(differences, path + ".sha256", e.sha256, a.sha256)
  }

  diff_length(
    differences,
    "core_instances",
    expected.core_instances.length(),
    actual.core_instances.length(),
  )
  let instance_count = diff_min(
    expected.core_instances.length(),
    actual.core_instances.length(),
  )
  for i in 0..<instance_count {
    let e = expected.core_instances[i]
    let a = actual.core_instances[i]
    let path = "core_instances[" + i.to_string() + "]"
    diff_int(differences, path + ".index", e.index, a.index)
    diff_string(differences, path + ".kind", e.kind, a.kind)
    diff_int(
      differences,
      path + ".module_index",
      e.module_index,
      a.module_index,
    )
    diff_int(differences, path + ".arguments", e.arguments, a.arguments)
    diff_length(
      differences,
      path + ".argument_items",
      e.argument_items.length(),
      a.argument_items.length(),
    )
    let arg_count = diff_min(e.argument_items.length(), a.argument_items.length())
    for j in 0..<arg_count {
      let (en, ei) = e.argument_items[j]
      let (an, ai) = a.argument_items[j]
      let arg_path = path + ".argument_items[" + j.to_string() + "]"
      diff_string(differences, arg_path + ".name", en, an)
      diff_int(differences, arg_path + ".instance_index", ei, ai)
    }
    diff_int(differences, path + ".exports", e.exports, a.exports)
    diff_length(
      differences,
      path + ".export_items",
      e.export_items.length(),
      a.export_items.length(),
    )
    let exp_count = diff_min(e.export_items.length(), a.export_items.length())
    for j in 0..<exp_count {
      let (en, es, ei) = e.export_items[j]
      let (an, asort, ai) = a.export_items[j]
      let exp_path = path + ".export_items[" + j.to_string() + "]"
      diff_string(differences, exp_path + ".name", en, an)
      diff_string(differences, exp_path + ".sort", es, asort)
      diff_int(differences, exp_path + ".index", ei, ai)
    }
  }

  diff_length(
    differences,
    "aliases",
    expected.aliases.length(),
    actual.aliases.length(),
  )
  let alias_count = diff_min(
    expected.aliases.length(),
    actual.aliases.length(),
  )
  for i in 0..<alias_count {
    let e = expected.aliases[i]
    let a = actual.aliases[i]
    let path = "aliases[" + i.to_string() + "]"
    diff_int(differences, path + ".index", e.index, a.index)
    diff_string(differences, path + ".scope", e.scope, a.scope)
    diff_string(differences, path + ".sort", e.sort, a.sort)
    diff_int(
      differences,
      path + ".instance_index",
      e.instance_index,
      a.instance_index,
    )
    diff_string(differences, path + ".name", e.name, a.name)
    diff_int(
      differences,
      path + ".outer_count",
      e.outer_count,
      a.outer_count,
    )
    diff_int(
      differences,
      path + ".outer_index",
      e.outer_index,
      a.outer_index,
    )
  }

  diff_length(
    differences,
    "canons",
    expected.canons.length(),
    actual.canons.length(),
  )
  let canon_count = diff_min(expected.canons.length(), actual.canons.length())
  for i in 0..<canon_count {
    let e = expected.canons[i]
    let a = actual.canons[i]
    let path = "canons[" + i.to_string() + "]"
    diff_int(differences, path + ".index", e.index, a.index)
    diff_string(differences, path + ".kind", e.kind, a.kind)
    diff_int(
      differences,
      path + ".core_func_index",
      e.core_func_index,
      a.core_func_index,
    )
    diff_int(
      differences,
      path + ".func_index",
      e.func_index,
      a.func_index,
    )
    diff_int(
      differences,
      path + ".type_index",
      e.type_index,
      a.type_index,
    )
    diff_string(
      differences,
      path + ".options",
      diff_options(e.options),
      diff_options(a.options),
    )
  }

  diff_length(
    differences,
    "exports",
    expected.exports.length(),
    actual.exports.length(),
  )
  let export_count = diff_min(
    expected.exports.length(),
    actual.exports.length(),
  )
  for i in 0..<export_count {
    let e = expected.exports[i]
    let a = actual.exports[i]
    let path = "exports[" + i.to_string() + "]"
    diff_int(differences, path + ".index", e.index, a.index)
    diff_string(differences, path + ".name", e.name, a.name)
    diff_string(differences, path + ".kind", e.kind, a.kind)
    diff_int(differences, path + ".item_index", e.item_index, a.item_index)
    diff_bool(differences, path + ".has_type", e.has_type, a.has_type)
  }

  diff_length(
    differences,
    "opaque_sections",
    expected.opaque_sections.length(),
    actual.opaque_sections.length(),
  )
  let section_count = diff_min(
    expected.opaque_sections.length(),
    actual.opaque_sections.length(),
  )
  for i in 0..<section_count {
    let e = expected.opaque_sections[i]
    let a = actual.opaque_sections[i]
    let path = "opaque_sections[" + i.to_string() + "]"
    diff_int(differences, path + ".id", e.id, a.id)
    diff_string(differences, path + ".name", e.name, a.name)
    diff_int(differences, path + ".offset", e.offset, a.offset)
    diff_int(differences, path + ".bytes", e.bytes, a.bytes)
    diff_string(differences, path + ".sha256", e.sha256, a.sha256)
  }

  diff_int(
    differences,
    "nested_components",
    expected.nested_components,
    actual.nested_components,
  )
  diff_string_array(
    differences,
    "nested_component_digests",
    expected.nested_component_digests,
    actual.nested_component_digests,
  )
  // 兜底：图字段完全一致但原始字节摘要不同，说明差异落在未解析字节里
  // （或解析器漏掉了字段）。绝不能报 identical。
  if differences.length() == 0 && expected.sha256 != actual.sha256 {
    diff_add(differences, "raw-bytes-changed", expected.sha256, actual.sha256)
  }

  let status = if differences.length() == 0 {
    "identical"
  } else {
    "changed"
  }
  {
    status,
    expected_sha256: expected.sha256,
    actual_sha256: actual.sha256,
    differences,
  }
}

///|
/// 组件图差异的 JSON 表示；键序固定。
pub fn ComponentGraphDiff::to_json(self : ComponentGraphDiff) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": \"" + COMPONENT_GRAPH_DIFF_SCHEMA_VERSION + "\",\n",
  )
  b.write_string("  \"status\": \"" + self.status + "\",\n")
  b.write_string("  \"expected_sha256\": \"" + self.expected_sha256 + "\",\n")
  b.write_string("  \"actual_sha256\": \"" + self.actual_sha256 + "\",\n")
  b.write_string("  \"differences\": [")
  let mut first = true
  for item in self.differences {
    if !first {
      b.write_string(",")
    }
    b.write_string("\n    \"" + json_escape(item) + "\"")
    first = false
  }
  if !first {
    b.write_string("\n  ")
  }
  b.write_string("]\n")
  b.write_string("}")
  b.to_string()
}
