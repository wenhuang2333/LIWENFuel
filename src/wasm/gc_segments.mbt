///|
/// 数据段与元素段的索引空间计数（远期规划 §3.2 第一条的解码层）。
///
/// `array.new_data` / `array.init_data` 的 `dataidx` 与
/// `array.new_elem` / `array.init_elem` 的 `elemidx` 需要按模块声明的
/// 段数量做界内检查。数据索引的上界取 DataCount 节的声明值；DataCount
/// 节缺失时为 0（规范要求使用数据段指令的模块必须声明该节）。元素索引
/// 的上界取 Element 节条目数。
///
/// `element_types` 按段索引记录元素段声明的元素类型文本（例如
/// `(ref null func)` 或 `(ref null struct)`），供 `array.new_elem` /
/// `array.init_elem` 与数组元素类型的兼容性检查使用。数据段内容是无类型
/// 字节，因此没有对应的逐段类型。
///
/// 本扫描读取段计数与元素段类型，并校验 DataCount 声明值与数据节条目数
/// 一致；数据节逐段按 flags、偏移表达式与字节向量长度跳过，不解释数据
/// 内容，也不改变 `gc-restricted-0` 的准入。

///|
/// 模块声明的数据段与元素段数量，以及每个元素段的声明类型。
pub(all) struct GcSegmentCounts {
  data_count : Int32
  element_count : Int32
  element_types : Array[String]
}

///|
/// 给载荷内部的错误偏移加上模块绝对基址。
fn seg_rebase(error : LfError, base : Int32) -> LfError {
  match error {
    LfError::Malformed(reason, offset) =>
      LfError::Malformed(reason, base + offset)
    LfError::Unsupported(reason, offset) =>
      LfError::Unsupported(reason, base + offset)
    _ => error
  }
}

///|
/// 读一个 u32 LEB，错误偏移换算成模块绝对偏移。
fn read_u32_seg(r : Reader, base : Int32) -> Int32 raise LfError {
  try u32_index(read_uleb32(r)) catch {
    err => raise seg_rebase(err, base)
  } noraise {
    value => value
  }
}

///|
/// 读 `n` 个字节，错误偏移换算成模块绝对偏移。
fn read_bytes_seg(r : Reader, base : Int32, n : Int32) -> Unit raise LfError {
  let _ = try r.read_bytes(n) catch {
    err => raise seg_rebase(err, base)
  } noraise {
    bytes => bytes
  }
}

///|
/// 校验数据节载荷并返回段数：逐段读取 flags、活动段偏移表达式与字节
/// 向量长度；flags 只接受 0（内存 0 活动）、1（被动）与 2（显式内存
/// 活动），偏移表达式按常量表达式跳过，C83 起接受 i32 add/sub/mul 扩展
/// 表达式。返回值供 DataCount 一致性核对。
pub fn scan_data_section_layout(
  payload : Bytes,
  base : Int32,
) -> Int32 raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_seg(r, base)
  let mut i = 0
  while i < n {
    let flags_off = r.offset()
    let flags = read_u32_seg(r, base)
    if flags == 0 {
      skip_const_expr_ext_at(r, base)
    } else if flags == 1 {
      ()
    } else if flags == 2 {
      let _ = read_u32_seg(r, base)
      skip_const_expr_ext_at(r, base)
    } else {
      raise LfError::Malformed(
        "bad data segment flags " + flags.to_string(),
        base + flags_off,
      )
    }
    let size = read_u32_seg(r, base)
    read_bytes_seg(r, base, size)
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in data section",
      base + r.offset(),
    )
  }
  n
}

///|
/// 校验内存节载荷并返回条目数：逐条读取 limits（flags 与可选 max），
/// memory64/table64 按不支持特性拒绝；末尾多余字节按畸形拒绝，与准入
/// 解码器使用同一套 limits 解析。
pub fn scan_memory_section(
  payload : Bytes,
  base : Int32,
) -> Int32 raise LfError {
  scan_memory_section_core(payload, base, true)
}

///|
/// 内存节扫描内部入口；`check_order = false` 供类型图/指令清单检查器使用，
/// 使其能够报告 `memory-limit-min-greater-than-max` 而不是在解析阶段提前中止。
fn scan_memory_section_core(
  payload : Bytes,
  base : Int32,
  check_order : Bool,
) -> Int32 raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_seg(r, base)
  let mut i = 0
  while i < n {
    try read_limits_core(r, check_order) catch {
      err => raise seg_rebase(err, base)
    } noraise {
      _ => ()
    }
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in memory section",
      base + r.offset(),
    )
  }
  n
}

///|
/// 读一个元素段声明类型（reftype）并渲染为文本。
fn module_reftype_text(r : Reader, base : Int32) -> String raise LfError {
  let off = r.offset()
  let first = read_byte_inv(r, base).to_int()
  if first == 0x63 || first == 0x64 {
    let (text, _) = parse_inventory_heaptype(r, base)
    if first == 0x63 {
      "(ref null " + text + ")"
    } else {
      "(ref " + text + ")"
    }
  } else {
    match first {
      0x70 => "(ref null func)"
      0x6F => "(ref null extern)"
      0x69 => "(ref null exn)"
      0x6A => "(ref null array)"
      0x6B => "(ref null struct)"
      0x6C => "(ref null i31)"
      0x6D => "(ref null eq)"
      0x6E => "(ref null any)"
      0x71 => "(ref null none)"
      0x72 => "(ref null noextern)"
      0x73 => "(ref null nofunc)"
      0x74 => "(ref null noexn)"
      _ =>
        raise LfError::Malformed("bad reftype 0x" + hex_of(first), base + off)
    }
  }
}

///|
/// 解析一个元素段，返回声明的元素类型文本。
fn scan_element_segment(
  r : Reader,
  base : Int32,
  uses : Array[GcModuleTypeUse],
) -> String raise LfError {
  let flags_off = r.offset()
  let flags = read_u32_inv(r, base)
  if flags == 0 {
    shape_scan_const_expr(r, base, "element offset", uses)
    shape_skip_funcidx_vec(r, base)
    "(ref func)"
  } else if flags == 1 {
    shape_scan_elemkind(r, base)
    shape_skip_funcidx_vec(r, base)
    "(ref func)"
  } else if flags == 2 {
    let _ = read_u32_inv(r, base)
    shape_scan_const_expr(r, base, "element offset", uses)
    shape_scan_elemkind(r, base)
    shape_skip_funcidx_vec(r, base)
    "(ref func)"
  } else if flags == 3 {
    shape_scan_elemkind(r, base)
    shape_skip_funcidx_vec(r, base)
    "(ref func)"
  } else if flags == 4 {
    shape_scan_const_expr(r, base, "element offset", uses)
    shape_skip_expr_vec(r, base, "element expression", uses)
    "(ref null func)"
  } else if flags == 5 {
    let text = module_reftype_text(r, base)
    shape_skip_expr_vec(r, base, "element expression", uses)
    text
  } else if flags == 6 {
    let _ = read_u32_inv(r, base)
    shape_scan_const_expr(r, base, "element offset", uses)
    let text = module_reftype_text(r, base)
    shape_skip_expr_vec(r, base, "element expression", uses)
    text
  } else if flags == 7 {
    let text = module_reftype_text(r, base)
    shape_skip_expr_vec(r, base, "element expression", uses)
    text
  } else {
    raise LfError::Malformed(
      "bad element segment flags " + flags.to_string(),
      base + flags_off,
    )
  }
}

///|
/// 解析 Element 节，返回段数量与逐段元素类型。
fn scan_element_section(
  payload : Bytes,
  base : Int32,
) -> (Int32, Array[String]) raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let uses : Array[GcModuleTypeUse] = []
  let types : Array[String] = []
  let mut i = 0
  while i < n {
    types.push(scan_element_segment(r, base, uses))
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in element section",
      base + r.offset(),
    )
  }
  (n, types)
}

///|
/// 读取模块的 DataCount 与 Element 节计数及元素段类型。
pub fn scan_segment_counts(bytes : Bytes) -> GcSegmentCounts raise LfError {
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
  let mut data_count = 0
  let mut data_declared : Int32? = None
  let mut data_count_offset = 0
  let mut data_segments = 0
  let mut data_present = false
  let mut element_count = 0
  let mut element_types : Array[String] = []
  let mut last_rank = 0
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
    if id == SEC_DATACOUNT {
      let pr = Reader::new(payload)
      let declared = read_u32_seg(pr, payload_start)
      if !pr.at_end() {
        raise LfError::Malformed(
          "trailing bytes in data count section",
          payload_start + pr.offset(),
        )
      }
      data_count = declared
      data_declared = Some(declared)
      data_count_offset = payload_start
    } else if id == SEC_DATA {
      data_segments = scan_data_section_layout(payload, payload_start)
      data_present = true
    } else if id == SEC_ELEMENT {
      let (count, types) = scan_element_section(payload, payload_start)
      element_count = count
      element_types = types
    }
  }
  match data_declared {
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
  { data_count, element_count, element_types, }
}
