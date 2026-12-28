///|
/// Wasm-GC 类型节结构图（远期规划 §3.2 第一条）。
///
/// 本模块只重建类型节：rec group、sub/final subtype、func/struct/array
/// comptype、字段与引用类型。它不判断子类型合法性，也不把任何类型带入
/// 计量流水线；`gc-admit` 仍按 `gc-restricted-0` 拒绝全部 GC 构造。
///
/// 所有错误偏移都是模块绝对字节偏移。
pub const MAX_GC_TYPES : Int32 = 65536

///|
pub const MAX_GC_FIELDS : Int32 = 65536

///|
pub const MAX_GC_SUPERTYPES : Int32 = 1024

///|
/// 结构字段：存储类型、可变性与绝对偏移。
pub(all) struct GcFieldDef {
  storage : String
  mutable : Bool
  offset : Int32
}

///|
/// 一个类型定义。`index` 是模块类型索引；`rec_group` 为 `None` 表示该类型
/// 不在 rec group 中。函数类型有 `params` / `results`，结构类型与数组类型
/// 有 `fields`。
pub(all) struct GcTypeDef {
  index : Int32
  rec_group : Int32?
  kind : String
  is_final : Bool
  supertypes : Array[Int32]
  params : Array[String]
  results : Array[String]
  fields : Array[GcFieldDef]
  offset : Int32
}

///|
/// 类型节结构图。`first_gc_offset` 是首个 GC 构造的绝对偏移；`None` 表示
/// 类型节只含 Core 函数类型。
pub(all) struct GcTypeGraph {
  types : Array[GcTypeDef]
  first_gc_offset : Int32?
}

///|
/// 构建期状态。
priv struct GcGraphBuilder {
  types : Array[GcTypeDef]
  mut first_gc : Int32?
  mut next_index : Int32
}

///|
/// 解析整个模块的类型节。
///
/// 先用引用与索引空间扫描器校验导入、函数、表、全局、导出、start、
/// 元素、数据与 DataCount 节的载荷，再只重建类型节结构图。函数体指令
/// 编码由 `gc-inventory` 的扫描器校验；类型图命令按契约不解析函数体，
/// 因此未知 GC 子操作码不阻止类型图输出。
pub fn parse_gc_type_graph(bytes : Bytes) -> GcTypeGraph raise LfError {
  let _ = scan_ref_func_scope(bytes)
  parse_gc_type_graph_body(bytes)
}

///|
/// 类型节结构图的实际扫描；不校验其它节。
fn parse_gc_type_graph_body(bytes : Bytes) -> GcTypeGraph raise LfError {
  if bytes.length() > MAX_MODULE_BYTES {
    raise LfError::LimitExceeded("module size")
  }
  let r = Reader::new(bytes)
  let magic = r.read_bytes(4)
  if magic[0] != b'\x00' ||
    magic[1] != b'\x61' ||
    magic[2] != b'\x73' ||
    magic[3] != b'\x6d' {
    raise LfError::Malformed("bad magic", 0)
  }
  let version = r.read_u32_le()
  if version == 0x0001000dU {
    raise LfError::Unsupported("component model", 4)
  }
  if version != 1U {
    raise LfError::Malformed("unsupported version", 4)
  }
  let builder : GcGraphBuilder = { types: [], first_gc: None, next_index: 0, }
  let mut saw_type = false
  let mut last_rank = 0
  let mut data_count_declared : Int32? = None
  let mut data_count_offset = 0
  let mut data_segments = 0
  let mut data_present = false
  while !r.at_end() {
    let section_start = r.offset()
    let id = r.read_byte().to_int()
    let size = u32_index(read_uleb32(r))
    let payload_start = r.offset()
    let payload = r.read_bytes(size)
    if id == SEC_CUSTOM {
      validate_custom_section(payload, payload_start)
      continue
    }
    // 13 = tag 节，属于异常处理提案；按不支持特性拒绝（LF-E002）。
    if id == 13 {
      raise LfError::Unsupported(
        "exception handling (tag section)", section_start,
      )
    }
    if id < 1 || id > 12 {
      raise LfError::Malformed(
        "unknown section id " + id.to_string(),
        section_start,
      )
    }
    // 节序与重复检查：规范物理秩必须严格递增；秩持平或回退即重复或乱序。
    let rank = section_rank(id)
    if rank <= last_rank {
      raise LfError::Malformed(
        "section out of order: " + section_name(id),
        section_start,
      )
    }
    last_rank = rank
    if id == SEC_TYPE {
      if saw_type {
        raise LfError::Malformed("duplicate type section", section_start)
      }
      saw_type = true
      parse_gc_type_section(payload, payload_start, builder)
    } else if id == SEC_IMPORT {
      // 导入节不参与类型图，但必须结构合法（名称 UTF-8、kind 与描述符）。
      let uses : Array[GcModuleTypeUse] = []
      shape_scan_import_section(payload, payload_start, uses)
    } else if id == SEC_MEMORY {
      // 内存节不参与类型图；limits 必须可解析，min > max 留给类型检查器报告。
      let _ = scan_memory_section_core(payload, payload_start, false)
    } else if id == SEC_DATA {
      data_segments = scan_data_section_layout(payload, payload_start)
      data_present = true
    } else if id == SEC_DATACOUNT {
      let pr = Reader::new(payload)
      let declared = read_u32_abs(pr, payload_start)
      if !pr.at_end() {
        raise LfError::Malformed(
          "trailing bytes in data count section",
          payload_start + pr.offset(),
        )
      }
      data_count_declared = Some(declared)
      data_count_offset = payload_start
    }
  }
  match data_count_declared {
    Some(declared) =>
      if !data_present && declared != 0 {
        raise LfError::Malformed(
          "data count is non-zero but data section is absent", data_count_offset,
        )
      } else if data_present && declared != data_segments {
        raise LfError::Malformed(
          "data count and data section length mismatch", data_count_offset,
        )
      }
    None => ()
  }
  { types: builder.types, first_gc_offset: builder.first_gc, }
}

///|
fn mark_gc(builder : GcGraphBuilder, offset : Int32) -> Unit {
  match builder.first_gc {
    None => builder.first_gc = Some(offset)
    Some(_) => ()
  }
}

///|
/// 读一个 u32 LEB 并把错误偏移换算成模块绝对偏移。
fn read_u32_abs(r : Reader, base : Int32) -> Int32 raise LfError {
  try u32_index(read_uleb32(r)) catch {
    LfError::Malformed(reason, offset) =>
      raise LfError::Malformed(reason, base + offset)
    LfError::Unsupported(reason, offset) =>
      raise LfError::Unsupported(reason, base + offset)
    error => raise error
  } noraise {
    value => value
  }
}

///|
/// 读一个字节并把错误偏移换算成模块绝对偏移。
fn read_byte_abs(r : Reader, base : Int32) -> Byte raise LfError {
  try r.read_byte() catch {
    LfError::Malformed(reason, offset) =>
      raise LfError::Malformed(reason, base + offset)
    LfError::Unsupported(reason, offset) =>
      raise LfError::Unsupported(reason, base + offset)
    error => raise error
  } noraise {
    value => value
  }
}

///|
/// 类型节：向量长度 + rectype。rec group 内的每个 subtype 共享组号；
/// 单条 rectype 的 `rec_group` 为 `None`。
fn parse_gc_type_section(
  payload : Bytes,
  base : Int32,
  builder : GcGraphBuilder,
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_abs(r, base)
  if n > MAX_GC_TYPES {
    raise LfError::LimitExceeded("GC type count")
  }
  let mut i = 0
  let mut rec_group = 0
  while i < n {
    let start = r.offset()
    let tag = read_byte_abs(r, base)
    if tag.to_int() == 0x4E {
      mark_gc(builder, base + start)
      let count = read_u32_abs(r, base)
      if count == 0 {
        raise LfError::Malformed("empty rec group", base + start)
      }
      if count > MAX_GC_TYPES || builder.types.length() + count > MAX_GC_TYPES {
        raise LfError::LimitExceeded("GC type count")
      }
      let mut j = 0
      while j < count {
        let sub_off = r.offset()
        let sub_tag = read_byte_abs(r, base)
        parse_gc_subtype(r, base, builder, Some(rec_group), sub_off, sub_tag)
        j = j + 1
      }
      rec_group = rec_group + 1
    } else {
      if builder.types.length() >= MAX_GC_TYPES {
        raise LfError::LimitExceeded("GC type count")
      }
      parse_gc_subtype(r, base, builder, None, start, tag)
    }
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in type section",
      base + r.offset(),
    )
  }
}

///|
/// 一个 subtype：可选的 `0x50` sub / `0x4F` final sub 包装，或直接的 comptype。
fn parse_gc_subtype(
  r : Reader,
  base : Int32,
  builder : GcGraphBuilder,
  rec_group : Int32?,
  tag_offset : Int32,
  first_tag : Byte,
) -> Unit raise LfError {
  let mut is_final = true
  let supertypes : Array[Int32] = []
  let first = first_tag.to_int()
  let mut comp_offset = tag_offset
  let mut comp_tag = first_tag
  if first == 0x50 || first == 0x4F {
    mark_gc(builder, base + tag_offset)
    is_final = first == 0x4F
    let count = read_u32_abs(r, base)
    if count > MAX_GC_SUPERTYPES {
      raise LfError::LimitExceeded("GC supertype count")
    }
    let mut i = 0
    while i < count {
      let index = read_u32_abs(r, base)
      if index >= builder.next_index {
        raise LfError::Malformed(
          "supertype must precede the subtype",
          base + tag_offset,
        )
      }
      supertypes.push(index)
      i = i + 1
    }
    comp_offset = r.offset()
    comp_tag = read_byte_abs(r, base)
  }
  let kind_tag = comp_tag.to_int()
  let params : Array[String] = []
  let results : Array[String] = []
  let fields : Array[GcFieldDef] = []
  let kind = match kind_tag {
    0x60 => {
      let np = read_u32_abs(r, base)
      if np > MAX_GC_FIELDS {
        raise LfError::LimitExceeded("GC func param count")
      }
      let mut i = 0
      while i < np {
        params.push(parse_gc_valtype(r, base, builder))
        i = i + 1
      }
      let nr = read_u32_abs(r, base)
      if nr > MAX_GC_FIELDS {
        raise LfError::LimitExceeded("GC func result count")
      }
      let mut j = 0
      while j < nr {
        results.push(parse_gc_valtype(r, base, builder))
        j = j + 1
      }
      "func"
    }
    0x5F => {
      mark_gc(builder, base + comp_offset)
      let count = read_u32_abs(r, base)
      if count > MAX_GC_FIELDS {
        raise LfError::LimitExceeded("GC field count")
      }
      let mut i = 0
      while i < count {
        fields.push(parse_gc_field(r, base, builder))
        i = i + 1
      }
      "struct"
    }
    0x5E => {
      mark_gc(builder, base + comp_offset)
      fields.push(parse_gc_field(r, base, builder))
      "array"
    }
    _ =>
      raise LfError::Malformed(
        "unknown GC comptype 0x" + hex_of(kind_tag),
        base + comp_offset,
      )
  }
  builder.types.push({
    index: builder.next_index,
    rec_group,
    kind,
    is_final,
    supertypes,
    params,
    results,
    fields,
    offset: base + tag_offset,
  })
  builder.next_index = builder.next_index + 1
}

///|
/// 一个字段：存储类型 + 可变性。
fn parse_gc_field(
  r : Reader,
  base : Int32,
  builder : GcGraphBuilder,
) -> GcFieldDef raise LfError {
  let offset = r.offset()
  let storage = parse_gc_storage(r, base, builder)
  let mut_off = r.offset()
  let mutability = read_byte_abs(r, base)
  if mutability.to_int() > 1 {
    raise LfError::Malformed("bad field mutability", base + mut_off)
  }
  { storage, mutable: mutability.to_int() == 1, offset: base + offset, }
}

///|
/// 字段存储类型：packed i8/i16 或一般值类型。
fn parse_gc_storage(
  r : Reader,
  base : Int32,
  builder : GcGraphBuilder,
) -> String raise LfError {
  match r.peek_byte() {
    Some(b) if b.to_int() == 0x78 => {
      let _ = read_byte_abs(r, base)
      "i8"
    }
    Some(b) if b.to_int() == 0x77 => {
      let _ = read_byte_abs(r, base)
      "i16"
    }
    _ => parse_gc_valtype(r, base, builder)
  }
}

///|
/// 值类型。抽象堆类型的单字节简写也按 `(ref null <heap>)` 形式报告。
fn parse_gc_valtype(
  r : Reader,
  base : Int32,
  builder : GcGraphBuilder,
) -> String raise LfError {
  let offset = r.offset()
  let tag = read_byte_abs(r, base)
  let v = tag.to_int()
  match v {
    0x7F => "i32"
    0x7E => "i64"
    0x7D => "f32"
    0x7C => "f64"
    0x7B => "v128"
    0x70 => "funcref"
    0x6F => "externref"
    0x63 => {
      mark_gc(builder, base + offset)
      "(ref null " + parse_gc_heaptype(r, base, builder) + ")"
    }
    0x64 => {
      mark_gc(builder, base + offset)
      "(ref " + parse_gc_heaptype(r, base, builder) + ")"
    }
    0x69 => {
      mark_gc(builder, base + offset)
      "(ref null exn)"
    }
    0x6A => {
      mark_gc(builder, base + offset)
      "(ref null array)"
    }
    0x6B => {
      mark_gc(builder, base + offset)
      "(ref null struct)"
    }
    0x6C => {
      mark_gc(builder, base + offset)
      "(ref null i31)"
    }
    0x6D => {
      mark_gc(builder, base + offset)
      "(ref null eq)"
    }
    0x6E => {
      mark_gc(builder, base + offset)
      "(ref null any)"
    }
    0x71 => {
      mark_gc(builder, base + offset)
      "(ref null none)"
    }
    0x72 => {
      mark_gc(builder, base + offset)
      "(ref null noextern)"
    }
    0x73 => {
      mark_gc(builder, base + offset)
      "(ref null nofunc)"
    }
    0x74 => {
      mark_gc(builder, base + offset)
      "(ref null noexn)"
    }
    _ =>
      raise LfError::Malformed(
        "unknown GC value type 0x" + hex_of(v),
        base + offset,
      )
  }
}

///|
/// 堆类型：抽象堆类型名称，或 `type#N` 形式的具体类型索引。
fn parse_gc_heaptype(
  r : Reader,
  base : Int32,
  builder : GcGraphBuilder,
) -> String raise LfError {
  let offset = r.offset()
  let first = read_byte_abs(r, base)
  let v = first.to_int()
  let name = match v {
    0x70 => "func"
    0x6F => "extern"
    0x69 => {
      mark_gc(builder, base + offset)
      "exn"
    }
    0x6A => {
      mark_gc(builder, base + offset)
      "array"
    }
    0x6B => {
      mark_gc(builder, base + offset)
      "struct"
    }
    0x6C => {
      mark_gc(builder, base + offset)
      "i31"
    }
    0x6D => {
      mark_gc(builder, base + offset)
      "eq"
    }
    0x6E => {
      mark_gc(builder, base + offset)
      "any"
    }
    0x71 => {
      mark_gc(builder, base + offset)
      "none"
    }
    0x72 => {
      mark_gc(builder, base + offset)
      "noextern"
    }
    0x73 => {
      mark_gc(builder, base + offset)
      "nofunc"
    }
    0x74 => {
      mark_gc(builder, base + offset)
      "noexn"
    }
    _ => {
      // 具体类型索引：复用 `read_blocktype_index`（Int64 + 第 5 字节高位掩码检查）。
      let value = read_blocktype_index(r, v, base + offset)
      "type#" + value.to_string()
    }
  }
  name
}
