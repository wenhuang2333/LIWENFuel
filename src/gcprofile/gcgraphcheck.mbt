///|
/// GC 类型节结构图的独立检查（远期规划 §3.2 第三条）。
///
/// 第二实现从原始字节重建类型节的 rec group、sub/final subtype、func/struct/
/// array comptype、字段存储类型、可变性和绝对偏移，并与第一份
/// `gc-type-graph-v1` 报告逐行比对。它不调用 `@wasm.parse_gc_type_graph`，
/// 也不改变准入。

///|
pub const GC_GRAPH_CHECK_SCHEMA_VERSION : String = "gc-graph-check-v1"

///|
pub(all) struct GcGraphCheck {
  schema_version : String
  profile_version : String
  module_sha256 : String
  graph_sha256 : String
  second_sha256 : String
  status : String
  expected_first_gc_offset : Int32?
  actual_first_gc_offset : Int32?
  expected_types : Int32
  actual_types : Int32
  expected_fields : Int32
  actual_fields : Int32
  mismatches : Array[GcPlanMismatch]
}

///|
/// 第二实现记录的一个具体类型引用。
priv struct Gcg2Ref {
  type_index : Int32
}

///|
/// 第二实现记录的一个类型定义，供类型完整性复查使用。
priv struct Gcg2FieldMeta {
  storage : String
  mutable : Bool
}

///|
priv struct Gcg2TypeMeta {
  index : Int32
  rec_group : Int32?
  kind : String
  is_final : Bool
  offset : Int32
  supertypes : Array[Int32]
  refs : Array[Gcg2Ref]
  params : Array[String]
  results : Array[String]
  fields : Array[Gcg2FieldMeta]
}

///|
/// 第二实现构建期状态。
priv struct Gcg2Builder {
  lines : Array[String]
  mut first_gc : Int32?
  mut next_index : Int32
  mut field_count : Int32
  metas : Array[Gcg2TypeMeta]
  mut pending_refs : Array[Gcg2Ref]
}

///|
/// 从模块字节与第一份结构图独立重建并比对。
pub fn gc_graph_check(
  bytes : Bytes,
  report : GcTypeGraphReport,
) -> GcGraphCheck raise @wasm.LfError {
  let builder : Gcg2Builder = {
    lines: [],
    first_gc: None,
    next_index: 0,
    field_count: 0,
    metas: [],
    pending_refs: [],
  }
  gcg2_parse_module(bytes, builder)
  let module_sha = @cert.sha256_hex(bytes)
  let expected_lines = gc_graph_report_lines(report)
  let actual_lines = builder.lines
  let expected_fields = gc_graph_report_field_count(report)
  let status = match builder.first_gc {
    None => "no-gc-types"
    Some(_) => "parsed-unsupported"
  }
  let mismatches : Array[GcPlanMismatch] = []
  if report.schema_version != GC_TYPE_GRAPH_SCHEMA_VERSION {
    mismatches.push({
      index: -1,
      field: "schema_version",
      expected: report.schema_version,
      actual: GC_TYPE_GRAPH_SCHEMA_VERSION,
    })
  }
  if report.profile_version != GC_PROFILE_VERSION {
    mismatches.push({
      index: -1,
      field: "profile_version",
      expected: report.profile_version,
      actual: GC_PROFILE_VERSION,
    })
  }
  if report.module_sha256 != module_sha {
    mismatches.push({
      index: -1,
      field: "module_sha256",
      expected: report.module_sha256,
      actual: module_sha,
    })
  }
  let expected_first = match report.first_gc_offset {
    Some(value) => value.to_string()
    None => "none"
  }
  let actual_first = match builder.first_gc {
    Some(value) => value.to_string()
    None => "none"
  }
  if expected_first != actual_first {
    mismatches.push({
      index: -1,
      field: "first_gc_offset",
      expected: expected_first,
      actual: actual_first,
    })
  }
  if report.status != status {
    mismatches.push({
      index: -1,
      field: "status",
      expected: report.status,
      actual: status,
    })
  }
  if report.types.length() != builder.next_index {
    mismatches.push({
      index: -1,
      field: "types",
      expected: report.types.length().to_string(),
      actual: builder.next_index.to_string(),
    })
  }
  if expected_fields != builder.field_count {
    mismatches.push({
      index: -1,
      field: "fields",
      expected: expected_fields.to_string(),
      actual: builder.field_count.to_string(),
    })
  }
  let limit = if expected_lines.length() < actual_lines.length() {
    expected_lines.length()
  } else {
    actual_lines.length()
  }
  for i in 0..<limit {
    if expected_lines[i] != actual_lines[i] {
      mismatches.push({
        index: i,
        field: "graph-line",
        expected: expected_lines[i],
        actual: actual_lines[i],
      })
    }
  }
  for i in limit..<expected_lines.length() {
    mismatches.push({
      index: i,
      field: "graph-line",
      expected: expected_lines[i],
      actual: "",
    })
  }
  for i in limit..<actual_lines.length() {
    mismatches.push({
      index: i,
      field: "graph-line",
      expected: "",
      actual: actual_lines[i],
    })
  }
  let second_canonical = "gc-second-graph-v1\n" +
    module_sha +
    "\n" +
    actual_lines.join("\n")
  let second_sha = @cert.sha256_hex(@utf8.encode(second_canonical))
  {
    schema_version: GC_GRAPH_CHECK_SCHEMA_VERSION,
    profile_version: GC_PROFILE_VERSION,
    module_sha256: module_sha,
    graph_sha256: report.graph_sha256,
    second_sha256: second_sha,
    status: if mismatches.length() == 0 {
      "verified"
    } else {
      "mismatch"
    },
    expected_first_gc_offset: report.first_gc_offset,
    actual_first_gc_offset: builder.first_gc,
    expected_types: report.types.length(),
    actual_types: builder.next_index,
    expected_fields,
    actual_fields: builder.field_count,
    mismatches,
  }
}

///|
fn gcg2_parse_module(
  bytes : Bytes,
  b : Gcg2Builder,
) -> Unit raise @wasm.LfError {
  if bytes.length() > @wasm.MAX_MODULE_BYTES {
    raise @wasm.LfError::LimitExceeded("module size")
  }
  let r = Gc2Reader::new(bytes)
  let m0 = r.take_byte()
  let m1 = r.take_byte()
  let m2 = r.take_byte()
  let m3 = r.take_byte()
  if m0 != 0x00 || m1 != 0x61 || m2 != 0x73 || m3 != 0x6D {
    raise @wasm.LfError::Malformed("second GC graph: bad magic", 0)
  }
  let v0 = r.take_byte()
  let v1 = r.take_byte()
  let v2 = r.take_byte()
  let v3 = r.take_byte()
  let version = v0 | (v1 << 8) | (v2 << 16) | (v3 << 24)
  if version == 0x0001000D {
    raise @wasm.LfError::Unsupported("component model", 4)
  }
  if version != 1 {
    raise @wasm.LfError::Malformed("second GC graph: unsupported version", 4)
  }
  let mut saw_type = false
  while !r.at_end() {
    let section_start = r.pos
    let id = r.take_byte()
    let size = r.take_u32()
    let payload_start = r.pos
    let payload_end = payload_start + size
    if id == 0 {
      r.take_bytes(size)
      continue
    }
    if id == 13 {
      raise @wasm.LfError::Unsupported(
        "exception handling (tag section)", section_start,
      )
    }
    if id < 1 || id > 12 {
      raise @wasm.LfError::Malformed(
        "second GC graph: unknown section id " + id.to_string(),
        section_start,
      )
    }
    if id == 1 {
      if saw_type {
        raise @wasm.LfError::Malformed(
          "second GC graph: duplicate type section", section_start,
        )
      }
      saw_type = true
      gcg2_parse_type_section(r, payload_end, b)
    } else {
      r.take_bytes(size)
    }
  }
}

///|
fn gcg2_mark(b : Gcg2Builder, offset : Int32) -> Unit {
  match b.first_gc {
    None => b.first_gc = Some(offset)
    Some(_) => ()
  }
}

///|
fn gcg2_parse_type_section(
  r : Gc2Reader,
  end : Int32,
  b : Gcg2Builder,
) -> Unit raise @wasm.LfError {
  if end > r.bytes.length() {
    raise @wasm.LfError::Malformed(
      "second GC graph: type section exceeds module",
      r.pos,
    )
  }
  let n = r.take_u32()
  if n > @wasm.MAX_GC_TYPES {
    raise @wasm.LfError::LimitExceeded("GC type count")
  }
  let mut i = 0
  let mut rec_group = 0
  while i < n {
    let start = r.pos
    let tag = r.take_byte()
    if tag == 0x4E {
      gcg2_mark(b, start)
      let count = r.take_u32()
      if count > @wasm.MAX_GC_TYPES || b.next_index + count > @wasm.MAX_GC_TYPES {
        raise @wasm.LfError::LimitExceeded("GC type count")
      }
      let mut j = 0
      while j < count {
        let sub_start = r.pos
        let sub_tag = r.take_byte()
        gcg2_parse_subtype(r, Some(rec_group), sub_start, sub_tag, b)
        j = j + 1
      }
      rec_group = rec_group + 1
    } else {
      gcg2_parse_subtype(r, None, start, tag, b)
    }
    i = i + 1
  }
  if r.pos != end {
    raise @wasm.LfError::Malformed(
      "second GC graph: trailing bytes in type section",
      r.pos,
    )
  }
}

///|
fn gcg2_parse_subtype(
  r : Gc2Reader,
  rec_group : Int32?,
  tag_offset : Int32,
  first_tag : Int32,
  b : Gcg2Builder,
) -> Unit raise @wasm.LfError {
  let mut is_final = true
  let supers : Array[Int32] = []
  b.pending_refs = []
  let mut comp_offset = tag_offset
  let mut comp_tag = first_tag
  if first_tag == 0x50 || first_tag == 0x4F {
    gcg2_mark(b, tag_offset)
    is_final = first_tag == 0x4F
    let count = r.take_u32()
    if count > @wasm.MAX_GC_SUPERTYPES {
      raise @wasm.LfError::LimitExceeded("GC supertype count")
    }
    let mut i = 0
    while i < count {
      let index = r.take_u32()
      if index >= b.next_index {
        raise @wasm.LfError::Malformed(
          "supertype must precede the subtype", tag_offset,
        )
      }
      supers.push(index)
      i = i + 1
    }
    comp_offset = r.pos
    comp_tag = r.take_byte()
  }
  let params : Array[String] = []
  let results : Array[String] = []
  let fields : Array[String] = []
  let field_metas : Array[Gcg2FieldMeta] = []
  let kind = match comp_tag {
    0x60 => {
      let np = r.take_u32()
      let mut i = 0
      while i < np {
        let at = r.pos
        let tag = r.take_byte()
        params.push(gcg2_valtype(r, at, tag, b))
        i = i + 1
      }
      let nr = r.take_u32()
      let mut j = 0
      while j < nr {
        let at = r.pos
        let tag = r.take_byte()
        results.push(gcg2_valtype(r, at, tag, b))
        j = j + 1
      }
      "func"
    }
    0x5F => {
      gcg2_mark(b, comp_offset)
      let count = r.take_u32()
      if count > @wasm.MAX_GC_FIELDS {
        raise @wasm.LfError::LimitExceeded("GC field count")
      }
      let mut i = 0
      while i < count {
        let (line, meta) = gcg2_parse_field(r, b)
        fields.push(line)
        field_metas.push(meta)
        i = i + 1
      }
      "struct"
    }
    0x5E => {
      gcg2_mark(b, comp_offset)
      let (line, meta) = gcg2_parse_field(r, b)
      fields.push(line)
      field_metas.push(meta)
      "array"
    }
    _ =>
      raise @wasm.LfError::Malformed(
        "unknown GC comptype 0x" + gc2_hex(comp_tag),
        comp_offset,
      )
  }
  b.metas.push({
    index: b.next_index,
    rec_group,
    kind,
    is_final,
    offset: tag_offset,
    supertypes: supers,
    refs: b.pending_refs,
    params,
    results,
    fields: field_metas,
  })
  b.pending_refs = []
  let rec_text = match rec_group {
    Some(value) => value.to_string()
    None => "none"
  }
  b.lines.push(
    "type|" +
    b.next_index.to_string() +
    "|" +
    rec_text +
    "|" +
    kind +
    "|" +
    (if is_final { "true" } else { "false" }) +
    "|" +
    tag_offset.to_string(),
  )
  for supertype in supers {
    b.lines.push("super|" + supertype.to_string())
  }
  for param in params {
    b.lines.push("param|" + param)
  }
  for result in results {
    b.lines.push("result|" + result)
  }
  for field in fields {
    b.lines.push(field)
  }
  b.lines.push("end-type|" + b.next_index.to_string())
  b.next_index = b.next_index + 1
}

///|
fn gcg2_parse_field(
  r : Gc2Reader,
  b : Gcg2Builder,
) -> (String, Gcg2FieldMeta) raise @wasm.LfError {
  let offset = r.pos
  let first = r.take_byte()
  let storage = match first {
    0x78 => "i8"
    0x77 => "i16"
    _ => gcg2_valtype(r, offset, first, b)
  }
  let mut_offset = r.pos
  let mutability = r.take_byte()
  if mutability > 1 {
    raise @wasm.LfError::Malformed("bad field mutability", mut_offset)
  }
  b.field_count = b.field_count + 1
  let line = "field|" +
    storage +
    "|" +
    (if mutability == 1 { "true" } else { "false" }) +
    "|" +
    offset.to_string()
  (line, { storage, mutable: mutability == 1, })
}

///|
fn gcg2_valtype(
  r : Gc2Reader,
  offset : Int32,
  tag : Int32,
  b : Gcg2Builder,
) -> String raise @wasm.LfError {
  match tag {
    0x7F => "i32"
    0x7E => "i64"
    0x7D => "f32"
    0x7C => "f64"
    0x7B => "v128"
    0x70 => "funcref"
    0x6F => "externref"
    0x63 => {
      gcg2_mark(b, offset)
      "(ref null " + gcg2_heaptype(r, b) + ")"
    }
    0x64 => {
      gcg2_mark(b, offset)
      "(ref " + gcg2_heaptype(r, b) + ")"
    }
    0x69 => {
      gcg2_mark(b, offset)
      "(ref null exn)"
    }
    0x6A => {
      gcg2_mark(b, offset)
      "(ref null array)"
    }
    0x6B => {
      gcg2_mark(b, offset)
      "(ref null struct)"
    }
    0x6C => {
      gcg2_mark(b, offset)
      "(ref null i31)"
    }
    0x6D => {
      gcg2_mark(b, offset)
      "(ref null eq)"
    }
    0x6E => {
      gcg2_mark(b, offset)
      "(ref null any)"
    }
    0x71 => {
      gcg2_mark(b, offset)
      "(ref null none)"
    }
    0x72 => {
      gcg2_mark(b, offset)
      "(ref null noextern)"
    }
    0x73 => {
      gcg2_mark(b, offset)
      "(ref null nofunc)"
    }
    0x74 => {
      gcg2_mark(b, offset)
      "(ref null noexn)"
    }
    _ =>
      raise @wasm.LfError::Malformed(
        "unknown GC value type 0x" + gc2_hex(tag),
        offset,
      )
  }
}

///|
fn gcg2_heaptype(r : Gc2Reader, b : Gcg2Builder) -> String raise @wasm.LfError {
  let offset = r.pos
  let first = r.take_byte()
  match first {
    0x70 => "func"
    0x6F => "extern"
    0x69 => {
      gcg2_mark(b, offset)
      "exn"
    }
    0x6A => {
      gcg2_mark(b, offset)
      "array"
    }
    0x6B => {
      gcg2_mark(b, offset)
      "struct"
    }
    0x6C => {
      gcg2_mark(b, offset)
      "i31"
    }
    0x6D => {
      gcg2_mark(b, offset)
      "eq"
    }
    0x6E => {
      gcg2_mark(b, offset)
      "any"
    }
    0x71 => {
      gcg2_mark(b, offset)
      "none"
    }
    0x72 => {
      gcg2_mark(b, offset)
      "noextern"
    }
    0x73 => {
      gcg2_mark(b, offset)
      "nofunc"
    }
    0x74 => {
      gcg2_mark(b, offset)
      "noexn"
    }
    _ => {
      let index = r.take_s33(first, offset)
      b.pending_refs.push({ type_index: index, })
      "type#" + index.to_string()
    }
  }
}

///|
fn gc_graph_report_lines(report : GcTypeGraphReport) -> Array[String] {
  let lines : Array[String] = []
  for type_def in report.types {
    let rec_text = match type_def.rec_group {
      Some(value) => value.to_string()
      None => "none"
    }
    lines.push(
      "type|" +
      type_def.index.to_string() +
      "|" +
      rec_text +
      "|" +
      type_def.kind +
      "|" +
      (if type_def.is_final { "true" } else { "false" }) +
      "|" +
      type_def.offset.to_string(),
    )
    for supertype in type_def.supertypes {
      lines.push("super|" + supertype.to_string())
    }
    for param in type_def.params {
      lines.push("param|" + param)
    }
    for result in type_def.results {
      lines.push("result|" + result)
    }
    for field in type_def.fields {
      lines.push(
        "field|" +
        field.storage +
        "|" +
        (if field.mutable { "true" } else { "false" }) +
        "|" +
        field.offset.to_string(),
      )
    }
    lines.push("end-type|" + type_def.index.to_string())
  }
  lines
}

///|
fn gc_graph_report_field_count(report : GcTypeGraphReport) -> Int32 {
  let mut count = 0
  for type_def in report.types {
    count = count + type_def.fields.length()
  }
  count
}

///|
/// 检查报告的规范 JSON。
pub fn GcGraphCheck::to_json(self : GcGraphCheck) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"module_sha256\": " + json_q(self.module_sha256) + ",\n")
  b.write_string("  \"graph_sha256\": " + json_q(self.graph_sha256) + ",\n")
  b.write_string("  \"second_sha256\": " + json_q(self.second_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string(
    "  \"expected_first_gc_offset\": " +
    int_or_null(self.expected_first_gc_offset) +
    ",\n",
  )
  b.write_string(
    "  \"actual_first_gc_offset\": " +
    int_or_null(self.actual_first_gc_offset) +
    ",\n",
  )
  b.write_string(
    "  \"expected_types\": " + self.expected_types.to_string() + ",\n",
  )
  b.write_string("  \"actual_types\": " + self.actual_types.to_string() + ",\n")
  b.write_string(
    "  \"expected_fields\": " + self.expected_fields.to_string() + ",\n",
  )
  b.write_string(
    "  \"actual_fields\": " + self.actual_fields.to_string() + ",\n",
  )
  b.write_string("  \"mismatches\": [")
  let mut i = 0
  for item in self.mismatches {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"index\": " +
      item.index.to_string() +
      ", \"field\": " +
      json_q(item.field) +
      ", \"expected\": " +
      json_q(item.expected) +
      ", \"actual\": " +
      json_q(item.actual) +
      " }",
    )
    i = i + 1
  }
  b.write_string("\n  ]\n")
  b.write_string("}\n")
  b.to_string()
}
