///|
/// GC 类型节结构图报告（远期规划 §3.2 第一条）。
///
/// 报告只描述类型节的形状，不改变 `gc-restricted-0` 的准入结论：
/// 含 GC 类型或引用类型的模块仍由 `gc-admit` 返回 `LF-E002`。

///|
pub const GC_TYPE_GRAPH_SCHEMA_VERSION : String = "gc-type-graph-v1"

///|
pub(all) struct GcTypeGraphReport {
  schema_version : String
  profile_version : String
  status : String
  module_sha256 : String
  first_gc_offset : Int32?
  types : Array[@wasm.GcTypeDef]
  graph_sha256 : String
}

///|
/// 解析模块类型节并生成报告。
pub fn gc_type_graph_report(
  bytes : Bytes,
) -> GcTypeGraphReport raise @wasm.LfError {
  let graph = @wasm.parse_gc_type_graph(bytes)
  let status = match graph.first_gc_offset {
    None => "no-gc-types"
    Some(_) => "parsed-unsupported"
  }
  let module_sha = @cert.sha256_hex(bytes)
  let canonical = gc_graph_canonical(
    status,
    module_sha,
    graph.first_gc_offset,
    graph.types,
  )
  {
    schema_version: GC_TYPE_GRAPH_SCHEMA_VERSION,
    profile_version: GC_PROFILE_VERSION,
    status,
    module_sha256: module_sha,
    first_gc_offset: graph.first_gc_offset,
    types: graph.types,
    graph_sha256: @cert.sha256_hex(@utf8.encode(canonical)),
  }
}

///|
/// 结构图的规范化文本。
fn gc_graph_canonical(
  status : String,
  module_sha : String,
  first_gc : Int32?,
  types : Array[@wasm.GcTypeDef],
) -> String {
  let b = StringBuilder()
  b.write_string(GC_TYPE_GRAPH_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + GC_PROFILE_VERSION + "\n")
  b.write_string("status=" + status + "\n")
  b.write_string("module_sha256=" + module_sha + "\n")
  match first_gc {
    Some(value) => b.write_string("first_gc_offset=" + value.to_string() + "\n")
    None => b.write_string("first_gc_offset=none\n")
  }
  for type_def in types {
    b.write_string(
      "type|" +
      type_def.index.to_string() +
      "|" +
      option_int_text(type_def.rec_group) +
      "|" +
      type_def.kind +
      "|" +
      bool_text(type_def.is_final) +
      "|" +
      type_def.offset.to_string() +
      "\n",
    )
    for supertype in type_def.supertypes {
      b.write_string("super|" + supertype.to_string() + "\n")
    }
    for param in type_def.params {
      b.write_string("param|" + param + "\n")
    }
    for result in type_def.results {
      b.write_string("result|" + result + "\n")
    }
    for field in type_def.fields {
      b.write_string(
        "field|" +
        field.storage +
        "|" +
        bool_text(field.mutable) +
        "|" +
        field.offset.to_string() +
        "\n",
      )
    }
    b.write_string("end-type|" + type_def.index.to_string() + "\n")
  }
  b.to_string()
}

///|
fn option_int_text(value : Int32?) -> String {
  match value {
    Some(value) => value.to_string()
    None => "none"
  }
}

///|
fn bool_text(value : Bool) -> String {
  if value {
    "true"
  } else {
    "false"
  }
}

///|
/// 结构图的规范文本；摘要由它计算，第三方可从这个入口重算。
pub fn GcTypeGraphReport::canonical(self : GcTypeGraphReport) -> String {
  gc_graph_canonical(
    self.status,
    self.module_sha256,
    self.first_gc_offset,
    self.types,
  )
}

///|
/// 结构图报告的规范 JSON。
pub fn GcTypeGraphReport::to_json(self : GcTypeGraphReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string("  \"module_sha256\": " + json_q(self.module_sha256) + ",\n")
  b.write_string(
    "  \"first_gc_offset\": " + int_or_null(self.first_gc_offset) + ",\n",
  )
  b.write_string("  \"types\": [")
  let mut i = 0
  for type_def in self.types {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { \"index\": " + type_def.index.to_string())
    b.write_string(", \"rec_group\": " + int_or_null(type_def.rec_group))
    b.write_string(", \"kind\": " + json_q(type_def.kind))
    b.write_string(", \"is_final\": " + bool_text(type_def.is_final))
    b.write_string(", \"supertypes\": [")
    let mut j = 0
    for supertype in type_def.supertypes {
      if j > 0 {
        b.write_string(", ")
      }
      b.write_string(supertype.to_string())
      j = j + 1
    }
    b.write_string("], \"params\": [")
    write_string_array(b, type_def.params)
    b.write_string("], \"results\": [")
    write_string_array(b, type_def.results)
    b.write_string("], \"fields\": [")
    let mut k = 0
    for field in type_def.fields {
      if k > 0 {
        b.write_string(", ")
      }
      b.write_string(
        "{ \"storage\": " +
        json_q(field.storage) +
        ", \"mutable\": " +
        bool_text(field.mutable) +
        ", \"offset\": " +
        field.offset.to_string() +
        " }",
      )
      k = k + 1
    }
    b.write_string("], \"offset\": " + type_def.offset.to_string() + " }")
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"graph_sha256\": " + json_q(self.graph_sha256) + "\n")
  b.write_string("}")
  b.to_string()
}
