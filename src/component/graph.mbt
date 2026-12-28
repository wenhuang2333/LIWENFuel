///|
/// C4 组件图读取（P0-4 第一段）。
///
/// 解析 Component Model 二进制的外层结构：Core Module 段、Core Instance 段、
/// Alias 段、Canonical Function 段与 Export 段。输出只描述读到的图，不执行
/// Canonical ABI，也不把 Core Module 当作 LIWENFuel 已准入的模块。
///
/// 范围：只接受 `component` 版本 13、layer 1。Canonical Function 只解析
/// `lift` / `lower`；其他种类 fail-closed。嵌套组件只计数，不递归解析。

///|
/// 组件图 schema。
pub const COMPONENT_GRAPH_SCHEMA_VERSION : String = "component-graph-v1"

///|
/// 组件图中的 Core Module。
pub(all) struct ComponentGraphModule {
  /// Core Module 索引
  index : Int32
  /// 模块字节在组件中的绝对偏移
  offset : Int32
  /// 模块字节数
  bytes : Int32
  /// 模块字节的 SHA-256
  sha256 : String
}

///|
/// 组件图中的 Core Instance。
pub(all) struct ComponentGraphInstance {
  /// Core Instance 索引
  index : Int32
  /// `instantiate` 或 `export-items`
  kind : String
  /// 被实例化的 Core Module 索引；`export-items` 时为 -1
  module_index : Int32
  /// 实例化实参个数
  arguments : Int32
  /// 实例化实参 `(name, instance_index)`，保留连线目标
  argument_items : Array[(String, Int32)]
  /// 直接导出的项个数
  exports : Int32
  /// 直接导出项 `(name, sort, index)`
  export_items : Array[(String, String, Int32)]
}

///|
/// 未深度解析但必须参与图比较的段摘要。
pub(all) struct ComponentGraphSection {
  /// 段 id
  id : Int32
  /// 段名
  name : String
  /// 载荷在组件中的绝对偏移
  offset : Int32
  /// 载荷字节数
  bytes : Int32
  /// 载荷字节的 SHA-256
  sha256 : String
}

///|
/// 组件图中的 Alias。
pub(all) struct ComponentGraphAlias {
  /// Alias 索引
  index : Int32
  /// `core-export` / `export` / `outer`
  scope : String
  /// `func` / `table` / `memory` / `global` / `tag` / `module` / `type` /
  /// `value` / `component` / `instance`
  sort : String
  /// 来源实例索引；`outer` 时为 -1
  instance_index : Int32
  /// 导出名；`outer` 时为空串
  name : String
  /// `outer` 的层数；其他为 -1
  outer_count : Int32
  /// `outer` 的索引；其他为 -1
  outer_index : Int32
}

///|
/// 组件图中的 Canonical Function。
pub(all) struct ComponentGraphCanon {
  /// Canon 索引
  index : Int32
  /// `lift` 或 `lower`
  kind : String
  /// lift 的被调用 Core 函数索引；lower 时为 -1
  core_func_index : Int32
  /// lower 的被降低组件函数索引；lift 时为 -1
  func_index : Int32
  /// lift 的组件函数类型索引；lower 时为 -1
  type_index : Int32
  /// Canonical ABI 选项文本，例如 `utf8`、`memory=0`、`post-return=3`
  options : Array[String]
}

///|
/// 组件图中的 Export。
pub(all) struct ComponentGraphExport {
  /// Export 索引
  index : Int32
  /// 外部名
  name : String
  /// `func` / `module` / `value` / `type` / `instance` / `component`
  kind : String
  /// 被导出的项索引
  item_index : Int32
  /// 是否带显式类型标注
  has_type : Bool
}

///|
/// 一次组件图读取结果。
pub(all) struct ComponentGraph {
  /// 组件字节的 SHA-256
  sha256 : String
  /// Component Model 版本（当前只接受 13）
  version : Int32
  /// Component Model layer（当前只接受 1）
  layer : Int32
  /// 段名序列，保持文件中的出现顺序
  sections : Array[String]
  /// Core Module 列表
  core_modules : Array[ComponentGraphModule]
  /// Core Instance 列表
  core_instances : Array[ComponentGraphInstance]
  /// Alias 列表
  aliases : Array[ComponentGraphAlias]
  /// Canonical Function 列表
  canons : Array[ComponentGraphCanon]
  /// Export 列表
  exports : Array[ComponentGraphExport]
  /// 未深度解析段的摘要（custom/core-type/instance/type/start/import）
  opaque_sections : Array[ComponentGraphSection]
  /// 嵌套组件个数（只计数，不解析）
  mut nested_components : Int32
  /// 嵌套组件字节的 SHA-256，按出现顺序；不递归解析
  nested_component_digests : Array[String]
}

///|
fn graph_error(message : String) -> ComponentError {
  ComponentError::ComponentMalformed("component graph: " + message)
}

///|
fn graph_u32(r : @wasm.Reader) -> Int32 raise ComponentError {
  let raw = @wasm.read_uleb32(r) catch { e => raise graph_error(e.describe()) }
  @wasm.u32_index(raw) catch {
    e => raise graph_error(e.describe())
  }
}

///|
fn graph_byte(r : @wasm.Reader) -> Int32 raise ComponentError {
  let b = r.read_byte() catch { e => raise graph_error(e.describe()) }
  b.to_int()
}

///|
fn graph_bytes(r : @wasm.Reader, n : Int32) -> Bytes raise ComponentError {
  r.read_bytes(n) catch {
    e => raise graph_error(e.describe())
  }
}

///|
fn graph_name(r : @wasm.Reader) -> String raise ComponentError {
  let n = graph_u32(r)
  if n > COMPONENT_MAX_FIELD_BYTES {
    raise graph_error(
      "name exceeds " + COMPONENT_MAX_FIELD_BYTES.to_string() + " bytes",
    )
  }
  let raw = graph_bytes(r, n)
  @utf8.decode(raw) catch {
    _ => raise graph_error("name is not valid UTF-8")
  }
}

///|
fn graph_count(r : @wasm.Reader) -> Int32 raise ComponentError {
  let n = graph_u32(r)
  if n > 1000000 {
    raise graph_error("count exceeds 1000000")
  }
  n
}

///|
fn core_sort_name(sort : Int32) -> String raise ComponentError {
  match sort {
    0x00 => "func"
    0x01 => "table"
    0x02 => "memory"
    0x03 => "global"
    0x04 => "tag"
    0x10 => "core-type"
    0x11 => "module"
    0x12 => "instance"
    _ => raise graph_error("unknown core sort 0x" + sort.to_string())
  }
}

///|
fn component_sort_name(sort : Int32) -> String raise ComponentError {
  match sort {
    0x01 => "func"
    0x02 => "value"
    0x03 => "type"
    0x04 => "component"
    0x05 => "instance"
    _ => raise graph_error("unknown component sort 0x" + sort.to_string())
  }
}

///|
fn graph_expect_end(
  r : @wasm.Reader,
  section : String,
) -> Unit raise ComponentError {
  if !r.at_end() {
    raise graph_error("trailing bytes in " + section + " section")
  }
}

///|
fn parse_core_module(
  payload : Bytes,
  offset : Int32,
  graph : ComponentGraph,
) -> Unit raise ComponentError {
  if payload.length() < 8 ||
    payload[0] != b'\x00' ||
    payload[1] != b'\x61' ||
    payload[2] != b'\x73' ||
    payload[3] != b'\x6d' {
    raise graph_error("core module section does not start with the wasm magic")
  }
  if payload[4] != b'\x01' ||
    payload[5] != b'\x00' ||
    payload[6] != b'\x00' ||
    payload[7] != b'\x00' {
    raise graph_error("core module section is not a version 1 core module")
  }
  graph.core_modules.push({
    index: graph.core_modules.length(),
    offset,
    bytes: payload.length(),
    sha256: @cert.sha256_hex(payload),
  })
}

///|
fn read_module_argument(r : @wasm.Reader) -> Int32 raise ComponentError {
  let sort = graph_byte(r)
  if sort != 0x12 {
    raise graph_error("unsupported core instantiate argument sort")
  }
  graph_u32(r)
}

///|
fn parse_core_instances(
  payload : Bytes,
  graph : ComponentGraph,
) -> Unit raise ComponentError {
  let r = @wasm.Reader::new(payload)
  let count = graph_count(r)
  let mut i = 0
  while i < count {
    let kind = graph_byte(r)
    if kind == 0x00 {
      let module_index = graph_u32(r)
      let args = graph_count(r)
      let argument_items : Array[(String, Int32)] = []
      let mut a = 0
      while a < args {
        let name = graph_name(r)
        let target = read_module_argument(r)
        argument_items.push((name, target))
        a = a + 1
      }
      graph.core_instances.push({
        index: graph.core_instances.length(),
        kind: "instantiate",
        module_index,
        arguments: args,
        argument_items,
        exports: 0,
        export_items: [],
      })
    } else if kind == 0x01 {
      // `from_exports`：0x01 后直接是 vec(core:inlineexport)，没有额外字节。
      let exports = graph_count(r)
      let export_items : Array[(String, String, Int32)] = []
      let mut e = 0
      while e < exports {
        let name = graph_name(r)
        let sort = core_sort_name(graph_byte(r))
        let index = graph_u32(r)
        export_items.push((name, sort, index))
        e = e + 1
      }
      graph.core_instances.push({
        index: graph.core_instances.length(),
        kind: "export-items",
        module_index: -1,
        arguments: 0,
        argument_items: [],
        exports,
        export_items,
      })
    } else {
      raise graph_error("unknown core instance kind 0x" + kind.to_string())
    }
    i = i + 1
  }
  graph_expect_end(r, "core instance")
}

///|

///|
fn parse_aliases(
  payload : Bytes,
  graph : ComponentGraph,
) -> Unit raise ComponentError {
  let r = @wasm.Reader::new(payload)
  let count = graph_count(r)
  let mut i = 0
  while i < count {
    let first = graph_byte(r)
    let index = graph.aliases.length()
    if first == 0x00 {
      let second = graph_byte(r)
      if second == 0x10 || second == 0x11 {
        let marker = graph_byte(r)
        if marker != 0x02 {
          raise graph_error("outer alias is missing the 0x02 marker")
        }
        let outer_count = graph_u32(r)
        let outer_index = graph_u32(r)
        graph.aliases.push({
          index,
          scope: "outer",
          sort: core_sort_name(second),
          instance_index: -1,
          name: "",
          outer_count,
          outer_index,
        })
      } else {
        let marker = graph_byte(r)
        if marker != 0x01 {
          raise graph_error("core export alias is missing the 0x01 marker")
        }
        let instance_index = graph_u32(r)
        let name = graph_name(r)
        graph.aliases.push({
          index,
          scope: "core-export",
          sort: core_sort_name(second),
          instance_index,
          name,
          outer_count: -1,
          outer_index: -1,
        })
      }
    } else if first >= 0x01 && first <= 0x05 {
      let marker = graph_byte(r)
      let sort = component_sort_name(first)
      if marker == 0x00 {
        let instance_index = graph_u32(r)
        let name = graph_name(r)
        graph.aliases.push({
          index,
          scope: "export",
          sort,
          instance_index,
          name,
          outer_count: -1,
          outer_index: -1,
        })
      } else if marker == 0x02 {
        // 组件级 `outer` 别名：`0x02 count index`。
        let outer_count = graph_u32(r)
        let outer_index = graph_u32(r)
        graph.aliases.push({
          index,
          scope: "outer",
          sort,
          instance_index: -1,
          name: "",
          outer_count,
          outer_index,
        })
      } else {
        raise graph_error(
          "component alias has an unknown marker 0x" + marker.to_string(),
        )
      }
    } else {
      raise graph_error("unknown alias kind 0x" + first.to_string())
    }
    i = i + 1
  }
  graph_expect_end(r, "alias")
}

///|
fn parse_canon_options(r : @wasm.Reader) -> Array[String] raise ComponentError {
  let count = graph_count(r)
  let out : Array[String] = []
  let mut seen_encoding = false
  let mut seen_memory = false
  let mut seen_realloc = false
  let mut seen_post_return = false
  let mut seen_async = false
  let mut seen_callback = false
  let mut seen_core_type = false
  let mut seen_gc = false
  let mut i = 0
  while i < count {
    let tag = graph_byte(r)
    match tag {
      0x00 => {
        if seen_encoding {
          raise graph_error("duplicate string-encoding option")
        }
        seen_encoding = true
        out.push("utf8")
      }
      0x01 => {
        if seen_encoding {
          raise graph_error("duplicate string-encoding option")
        }
        seen_encoding = true
        out.push("utf16")
      }
      0x02 => {
        if seen_encoding {
          raise graph_error("duplicate string-encoding option")
        }
        seen_encoding = true
        out.push("compact-utf16")
      }
      0x03 => {
        if seen_memory {
          raise graph_error("duplicate memory option")
        }
        seen_memory = true
        out.push("memory=" + graph_u32(r).to_string())
      }
      0x04 => {
        if seen_realloc {
          raise graph_error("duplicate realloc option")
        }
        seen_realloc = true
        out.push("realloc=" + graph_u32(r).to_string())
      }
      0x05 => {
        if seen_post_return {
          raise graph_error("duplicate post-return option")
        }
        seen_post_return = true
        out.push("post-return=" + graph_u32(r).to_string())
      }
      0x06 => {
        if seen_async {
          raise graph_error("duplicate async option")
        }
        seen_async = true
        out.push("async")
      }
      0x07 => {
        if seen_callback {
          raise graph_error("duplicate callback option")
        }
        seen_callback = true
        out.push("callback=" + graph_u32(r).to_string())
      }
      0x08 => {
        if seen_core_type {
          raise graph_error("duplicate core-type option")
        }
        seen_core_type = true
        out.push("core-type=" + graph_u32(r).to_string())
      }
      0x09 => {
        if seen_gc {
          raise graph_error("duplicate gc option")
        }
        seen_gc = true
        out.push("gc")
      }
      _ => raise graph_error("unknown canonical option 0x" + tag.to_string())
    }
    i = i + 1
  }
  out
}

///|
fn parse_canons(
  payload : Bytes,
  graph : ComponentGraph,
) -> Unit raise ComponentError {
  let r = @wasm.Reader::new(payload)
  let count = graph_count(r)
  let mut i = 0
  while i < count {
    let tag = graph_byte(r)
    let index = graph.canons.length()
    if tag == 0x00 {
      let async_flag = graph_byte(r)
      if async_flag != 0x00 {
        raise graph_error("only the synchronous lift ABI is supported")
      }
      let core_func_index = graph_u32(r)
      let options = parse_canon_options(r)
      let type_index = graph_u32(r)
      graph.canons.push({
        index,
        kind: "lift",
        core_func_index,
        func_index: -1,
        type_index,
        options,
      })
    } else if tag == 0x01 {
      let async_flag = graph_byte(r)
      if async_flag != 0x00 {
        raise graph_error("only the synchronous lower ABI is supported")
      }
      let func_index = graph_u32(r)
      let options = parse_canon_options(r)
      graph.canons.push({
        index,
        kind: "lower",
        core_func_index: -1,
        func_index,
        type_index: -1,
        options,
      })
    } else {
      raise graph_error(
        "unsupported canonical function kind 0x" + tag.to_string(),
      )
    }
    i = i + 1
  }
  graph_expect_end(r, "canonical function")
}

///|
fn skip_extern_name(r : @wasm.Reader) -> String raise ComponentError {
  let tag = graph_byte(r)
  // 0x00 plain, 0x01 interface name (`wasi:cli/run@0.2.0`), 0x02 URL-like.
  if tag != 0x00 && tag != 0x01 && tag != 0x02 {
    raise graph_error(
      "unsupported component extern name tag 0x" + tag.to_string(),
    )
  }
  let name = graph_name(r)
  if tag == 0x02 {
    let options = graph_count(r)
    let mut i = 0
    while i < options {
      let kind = graph_byte(r)
      if kind > 0x02 {
        raise graph_error("unknown component extern name option")
      }
      let _ = graph_name(r)
      i = i + 1
    }
  }
  name
}

///|
fn skip_export_type(r : @wasm.Reader) -> Unit raise ComponentError {
  let kind = graph_byte(r)
  match kind {
    0x00 => {
      let module_sort = graph_byte(r)
      if module_sort != 0x11 {
        raise graph_error("core module type ref is missing sort 0x11")
      }
      let _ = graph_u32(r)
    }
    0x01 => {
      let _ = graph_u32(r)
    }
    0x02 => {
      // value type：0x00 + typeidx，或单个基本值类型字节。
      let first = graph_byte(r)
      if first == 0x00 {
        let _ = graph_u32(r)
      } else if first < 0x73 || first > 0x7F {
        raise graph_error("unknown component value type 0x" + first.to_string())
      }
    }
    0x03 => {
      // typebound：0x00 + typeidx，或 0x01（无载荷）。
      let inner = graph_byte(r)
      if inner == 0x00 {
        let _ = graph_u32(r)
      } else if inner != 0x01 {
        raise graph_error("unknown component typebound 0x" + inner.to_string())
      }
    }
    _ =>
      raise graph_error("unknown component type ref kind 0x" + kind.to_string())
  }
}

///|
fn parse_exports(
  payload : Bytes,
  graph : ComponentGraph,
) -> Unit raise ComponentError {
  let r = @wasm.Reader::new(payload)
  let count = graph_count(r)
  let mut i = 0
  while i < count {
    let name = skip_extern_name(r)
    let first = graph_byte(r)
    let kind = if first == 0x00 {
      let module_sort = graph_byte(r)
      if module_sort != 0x11 {
        raise graph_error("core module export is missing sort 0x11")
      }
      "module"
    } else {
      component_sort_name(first)
    }
    let item_index = graph_u32(r)
    let has_type_byte = graph_byte(r)
    if has_type_byte != 0x00 && has_type_byte != 0x01 {
      raise graph_error("export has_type flag must be 0x00 or 0x01")
    }
    let has_type = has_type_byte == 0x01
    if has_type {
      skip_export_type(r)
    }
    graph.exports.push({
      index: graph.exports.length(),
      name,
      kind,
      item_index,
      has_type,
    })
    i = i + 1
  }
  graph_expect_end(r, "export")
}

///|
fn validate_graph(graph : ComponentGraph) -> Unit raise ComponentError {
  for instance in graph.core_instances {
    if instance.kind == "instantiate" &&
      (
        instance.module_index < 0 ||
        instance.module_index >= graph.core_modules.length()
      ) {
      raise graph_error(
        "core instance " +
        instance.index.to_string() +
        " references module " +
        instance.module_index.to_string(),
      )
    }
    for item in instance.argument_items {
      let (_, target) = item
      if target < 0 || target >= graph.core_instances.length() {
        raise graph_error(
          "core instance " +
          instance.index.to_string() +
          " argument references core instance " +
          target.to_string(),
        )
      }
    }
  }
  for entry in graph.aliases {
    // 组件实例别名引用的是组件实例索引空间，不能用 Core Instance 数量做
    // 越界检查；只有 `core-export` 别名才属于 Core 实例空间。
    if entry.scope == "core-export" &&
      (
        entry.instance_index < 0 ||
        entry.instance_index >= graph.core_instances.length()
      ) {
      raise graph_error(
        "alias " +
        entry.index.to_string() +
        " references core instance " +
        entry.instance_index.to_string(),
      )
    }
  }
  let seen : Map[String, Bool] = Map([])
  for item in graph.exports {
    if seen.contains(item.name) {
      raise graph_error("duplicate component export '" + item.name + "'")
    }
    seen[item.name] = true
  }
  // 组件函数索引空间由导入、别名与 canonical lift 共同构成；仅凭 lift
  // 数量做上界会误拒合法的导入函数或实例别名函数。这里只要求索引非负。
  for item in graph.exports {
    if item.item_index < 0 {
      raise graph_error(
        "export '" + item.name + "' references a negative index",
      )
    }
  }
}

///|
fn section_name(id : Int32) -> String raise ComponentError {
  match id {
    0x00 => "custom"
    0x01 => "core-module"
    0x02 => "core-instance"
    0x03 => "core-type"
    0x04 => "component"
    0x05 => "instance"
    0x06 => "alias"
    0x07 => "type"
    0x08 => "canon"
    0x09 => "start"
    0x0A => "import"
    0x0B => "export"
    _ => raise graph_error("unknown component section id 0x" + id.to_string())
  }
}

///|
/// 读取组件二进制的外层图。格式错误或越界引用抛 `ComponentMalformed`。
pub fn parse_component_graph(
  component : Bytes,
) -> ComponentGraph raise ComponentError {
  if component.length() > COMPONENT_MAX_COMPONENT_BYTES {
    raise ComponentError::ComponentResourceLimit(
      "component exceeds " +
      COMPONENT_MAX_COMPONENT_BYTES.to_string() +
      " bytes",
    )
  }
  let header = component_header_error(component)
  if header != "" {
    raise graph_error(header)
  }
  let version = component[4].to_uint() | (component[5].to_uint() << 8)
  let layer = component[6].to_uint() | (component[7].to_uint() << 8)
  let graph : ComponentGraph = {
    sha256: @cert.sha256_hex(component),
    version: version.reinterpret_as_int(),
    layer: layer.reinterpret_as_int(),
    sections: [],
    core_modules: [],
    core_instances: [],
    aliases: [],
    canons: [],
    exports: [],
    opaque_sections: [],
    nested_components: 0,
    nested_component_digests: [],
  }
  let r = @wasm.Reader::new(component)
  let mut header_bytes = 0
  while header_bytes < 8 {
    let _ = graph_byte(r)
    header_bytes = header_bytes + 1
  }
  while !r.at_end() {
    let id = graph_byte(r)
    let size = graph_u32(r)
    let offset = r.offset()
    if size > COMPONENT_MAX_COMPONENT_BYTES ||
      size > component.length() - offset {
      raise graph_error("component section size exceeds remaining bytes")
    }
    let payload = graph_bytes(r, size)
    let name = section_name(id)
    graph.sections.push(name)
    match id {
      0x01 => parse_core_module(payload, offset, graph)
      0x02 => parse_core_instances(payload, graph)
      0x04 => {
        graph.nested_components = graph.nested_components + 1
        graph.nested_component_digests.push(@cert.sha256_hex(payload))
      }
      0x06 => parse_aliases(payload, graph)
      0x08 => parse_canons(payload, graph)
      0x0B => parse_exports(payload, graph)
      _ =>
        // custom(0x00)、core-type(0x03)、instance(0x05)、type(0x07)、
        // start(0x09)、import(0x0A) 暂不展开，但必须保留摘要参与 diff，
        // 否则改写这些段会被判成 identical。
        graph.opaque_sections.push({
          id,
          name,
          offset,
          bytes: payload.length(),
          sha256: @cert.sha256_hex(payload),
        })
    }
  }
  validate_graph(graph)
  graph
}

///|
fn graph_array_json(items : Array[String]) -> String {
  let b = StringBuilder()
  b.write_string("[")
  let mut first = true
  for item in items {
    if !first {
      b.write_string(", ")
    }
    b.write_string("\"" + json_escape(item) + "\"")
    first = false
  }
  b.write_string("]")
  b.to_string()
}

///|
fn json_escape(value : String) -> String {
  @cert.json_escape(value)
}

///|
/// 组件图的 JSON 表示；键序固定，便于逐字节比较与摘要。
pub fn ComponentGraph::to_json(self : ComponentGraph) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": \"" + COMPONENT_GRAPH_SCHEMA_VERSION + "\",\n",
  )
  b.write_string("  \"sha256\": \"" + self.sha256 + "\",\n")
  b.write_string("  \"version\": " + self.version.to_string() + ",\n")
  b.write_string("  \"layer\": " + self.layer.to_string() + ",\n")
  b.write_string("  \"sections\": " + graph_array_json(self.sections) + ",\n")
  b.write_string("  \"core_modules\": [")
  let mut first = true
  for m in self.core_modules {
    if !first {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"index\": " +
      m.index.to_string() +
      ", \"offset\": " +
      m.offset.to_string() +
      ", \"bytes\": " +
      m.bytes.to_string() +
      ", \"sha256\": \"" +
      m.sha256 +
      "\" }",
    )
    first = false
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"core_instances\": [")
  first = true
  for i in self.core_instances {
    if !first {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"index\": " +
      i.index.to_string() +
      ", \"kind\": \"" +
      i.kind +
      "\", \"module_index\": " +
      i.module_index.to_string() +
      ", \"arguments\": " +
      i.arguments.to_string() +
      ", \"argument_items\": [",
    )
    let mut arg_first = true
    for item in i.argument_items {
      let (name, target) = item
      if !arg_first {
        b.write_string(", ")
      }
      b.write_string(
        "{ \"name\": \"" +
        json_escape(name) +
        "\", \"instance_index\": " +
        target.to_string() +
        " }",
      )
      arg_first = false
    }
    b.write_string(
      "], \"exports\": " + i.exports.to_string() + ", \"export_items\": [",
    )
    let mut exp_first = true
    for item in i.export_items {
      let (name, sort, index) = item
      if !exp_first {
        b.write_string(", ")
      }
      b.write_string(
        "{ \"name\": \"" +
        json_escape(name) +
        "\", \"sort\": \"" +
        sort +
        "\", \"index\": " +
        index.to_string() +
        " }",
      )
      exp_first = false
    }
    b.write_string("] }")
    first = false
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"aliases\": [")
  first = true
  for a in self.aliases {
    if !first {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"index\": " +
      a.index.to_string() +
      ", \"scope\": \"" +
      a.scope +
      "\", \"sort\": \"" +
      a.sort +
      "\", \"instance_index\": " +
      a.instance_index.to_string() +
      ", \"name\": \"" +
      json_escape(a.name) +
      "\", \"outer_count\": " +
      a.outer_count.to_string() +
      ", \"outer_index\": " +
      a.outer_index.to_string() +
      " }",
    )
    first = false
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"canons\": [")
  first = true
  for c in self.canons {
    if !first {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"index\": " +
      c.index.to_string() +
      ", \"kind\": \"" +
      c.kind +
      "\", \"core_func_index\": " +
      c.core_func_index.to_string() +
      ", \"func_index\": " +
      c.func_index.to_string() +
      ", \"type_index\": " +
      c.type_index.to_string() +
      ", \"options\": " +
      graph_array_json(c.options) +
      " }",
    )
    first = false
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"exports\": [")
  first = true
  for e in self.exports {
    if !first {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"index\": " +
      e.index.to_string() +
      ", \"name\": \"" +
      json_escape(e.name) +
      "\", \"kind\": \"" +
      e.kind +
      "\", \"item_index\": " +
      e.item_index.to_string() +
      ", \"has_type\": " +
      (if e.has_type { "true" } else { "false" }) +
      " }",
    )
    first = false
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"opaque_sections\": [")
  first = true
  for s in self.opaque_sections {
    if !first {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"id\": " +
      s.id.to_string() +
      ", \"name\": \"" +
      s.name +
      "\", \"offset\": " +
      s.offset.to_string() +
      ", \"bytes\": " +
      s.bytes.to_string() +
      ", \"sha256\": \"" +
      s.sha256 +
      "\" }",
    )
    first = false
  }
  b.write_string("\n  ],\n")
  b.write_string(
    "  \"nested_components\": " + self.nested_components.to_string() + ",\n",
  )
  b.write_string(
    "  \"nested_component_digests\": " +
    graph_array_json(self.nested_component_digests) +
    "\n",
  )
  b.write_string("}\n")
  b.to_string()
}
