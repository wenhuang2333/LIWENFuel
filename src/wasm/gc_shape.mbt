///|
/// 模块形状中的类型引用（远期规划 §3.2 输入变化验收表）。
///
/// 扫描类型节之外的模块结构：导入、函数、表、全局与元素段，以及每个
/// 函数体的局部变量声明。记录必须指向 func 类型的类型索引与具体堆类型
/// 索引；不执行栈类型检查，也不改变 `gc-restricted-0` 的准入结论。

///|
pub(all) struct GcModuleTypeUse {
  /// 位置名称，例如 `imported function`、`function`、`local`
  position : String
  /// `typeidx-func` 或 `heaptype`
  kind : String
  value : Int32
  /// 立即数首字节的模块绝对偏移
  offset : Int32
}

///|
fn shape_is_valtype_tag(v : Int32) -> Bool {
  v == 0x7F ||
  v == 0x7E ||
  v == 0x7D ||
  v == 0x7C ||
  v == 0x7B ||
  v == 0x70 ||
  v == 0x6F ||
  v == 0x69 ||
  v == 0x6A ||
  v == 0x6B ||
  v == 0x6C ||
  v == 0x6D ||
  v == 0x6E ||
  v == 0x71 ||
  v == 0x72 ||
  v == 0x73 ||
  v == 0x74
}

///|
fn shape_read_bytes(r : Reader, base : Int32, n : Int32) -> Unit raise LfError {
  let _ = try r.read_bytes(n) catch {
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
fn shape_skip_name(r : Reader, base : Int32) -> Unit raise LfError {
  let n = read_u32_inv(r, base)
  let start = r.offset()
  let bytes = try r.read_bytes(n) catch {
    LfError::Malformed(reason, offset) =>
      raise LfError::Malformed(reason, base + offset)
    LfError::Unsupported(reason, offset) =>
      raise LfError::Unsupported(reason, base + offset)
    error => raise error
  } noraise {
    value => value
  }
  // 名称必须是合法 UTF-8；与准入解码器一致，非法编码按畸形拒绝。
  let _ = @utf8.decode(bytes) catch {
    _ => raise LfError::Malformed("invalid UTF-8 name", base + start)
  }
}

///|
fn shape_type_index_text(text : String) -> Int32? {
  if !text.has_prefix("type#") {
    return None
  }
  let bytes = @utf8.encode(text.replace(old="type#", new=""))
  if bytes.length() == 0 {
    return None
  }
  let mut value = 0
  let mut i = 0
  while i < bytes.length() {
    let c = bytes[i]
    if c < b'0' || c > b'9' {
      return None
    }
    value = value * 10 + (c.to_int() - 48)
    i = i + 1
  }
  Some(value)
}

///|
fn shape_push_heaptype(
  text : String,
  offset : Int32,
  position : String,
  uses : Array[GcModuleTypeUse],
) -> Unit {
  match shape_type_index_text(text) {
    Some(value) => uses.push({ position, kind: "heaptype", value, offset, })
    None => ()
  }
}

///|
fn shape_scan_valtype(
  r : Reader,
  base : Int32,
  position : String,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  let off = r.offset()
  let b = read_byte_inv(r, base)
  let v = b.to_int()
  if shape_is_valtype_tag(v) {
    return
  }
  if v == 0x63 || v == 0x64 {
    let (text, text_offset) = parse_inventory_heaptype(r, base)
    shape_push_heaptype(text, text_offset, position, uses)
    return
  }
  raise LfError::Malformed("unknown GC value type 0x" + hex_of(v), base + off)
}

///|
fn shape_decimal(text : String) -> Int32? {
  let bytes = @utf8.encode(text)
  if bytes.length() == 0 {
    return None
  }
  let mut value = 0
  let mut i = 0
  while i < bytes.length() {
    let c = bytes[i]
    if c < b'0' || c > b'9' {
      return None
    }
    value = value * 10 + (c.to_int() - 48)
    i = i + 1
  }
  Some(value)
}

///|
fn shape_push_typeidx(
  r : Reader,
  base : Int32,
  position : String,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  let off = base + r.offset()
  let value = read_u32_inv(r, base)
  uses.push({ position, kind: "typeidx-func", value, offset: off, })
}

///|
/// 读任意 u32（按位重解释、不做下标范围检查），畸形偏移按 `base` 重定位。
/// 用于 limits 的 min/max：规范允许取值到 `0xFFFFFFFF`，它们不是数组下标。
fn shape_read_u32_bits(r : Reader, base : Int32) -> Int32 raise LfError {
  try u32_bits(read_uleb32(r)) catch {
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
/// 读内存 limits，返回 `(min, max, flags 偏移)`：`max` 仅在 flags bit 0
/// 置位时存在，偏移为 flags 字节的模块绝对偏移。min/max 是任意 u32，
/// 大于 `2^31−1` 的值以负的位模式存入 `Int`，比较时按无符号语义处理。
fn shape_read_limits(
  r : Reader,
  base : Int32,
) -> (Int32, Int32?, Int32) raise LfError {
  let off = r.offset()
  let flags = read_byte_inv(r, base).to_int()
  if flags < 0 || flags > 3 {
    raise LfError::Unsupported(
      "unsupported limits flags " + flags.to_string(),
      base + off,
    )
  }
  if (flags & 2) != 0 && (flags & 1) == 0 {
    // threads 提案要求 shared 内存必须声明 max。
    raise LfError::Malformed("shared memory must have maximum size", base + off)
  }
  let min = shape_read_u32_bits(r, base)
  let mut max : Int32? = None
  if (flags & 1) != 0 {
    max = Some(shape_read_u32_bits(r, base))
  }
  (min, max, base + off)
}

///|
/// 读表 limits，返回 `(min, max, flags 偏移)`，与 `shape_read_limits`
/// 相同；表只接受 flags 0 与 1。
fn shape_read_table_limits(
  r : Reader,
  base : Int32,
) -> (Int32, Int32?, Int32) raise LfError {
  let off = r.offset()
  let flags = read_byte_inv(r, base).to_int()
  if flags != 0 && flags != 1 {
    raise LfError::Unsupported(
      "unsupported table limits flags " + flags.to_string(),
      base + off,
    )
  }
  let min = shape_read_u32_bits(r, base)
  let mut max : Int32? = None
  if flags == 1 {
    max = Some(shape_read_u32_bits(r, base))
  }
  (min, max, base + off)
}

///|
fn shape_scan_tabletype(
  r : Reader,
  base : Int32,
  position : String,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  shape_scan_valtype(r, base, position, uses)
  let _ = shape_read_table_limits(r, base)
}

///|
fn shape_scan_globaltype(
  r : Reader,
  base : Int32,
  position : String,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  shape_scan_valtype(r, base, position, uses)
  let off = r.offset()
  let mutability = read_byte_inv(r, base).to_int()
  if mutability != 0 && mutability != 1 {
    raise LfError::Malformed(
      "bad global mutability " + mutability.to_string(),
      base + off,
    )
  }
}

///|
fn shape_skip_sleb(
  r : Reader,
  base : Int32,
  max_bytes : Int32,
) -> Unit raise LfError {
  let off = r.offset()
  let mut count = 0
  while true {
    let b = read_byte_inv(r, base).to_int()
    count = count + 1
    if (b & 0x80) == 0 {
      return
    }
    if count >= max_bytes {
      raise LfError::Malformed("constant expression LEB too long", base + off)
    }
  }
}

///|
fn shape_scan_const_expr(
  r : Reader,
  base : Int32,
  position : String,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  while true {
    let off = r.offset()
    let b = read_byte_inv(r, base)
    let v = b.to_int()
    if v == 0x0B {
      return
    }
    if v == 0x41 {
      shape_skip_sleb(r, base, 5)
    } else if v == 0x42 {
      shape_skip_sleb(r, base, 10)
    } else if v == 0x43 {
      shape_read_bytes(r, base, 4)
    } else if v == 0x44 {
      shape_read_bytes(r, base, 8)
    } else if v == 0x23 || v == 0xD2 {
      let _ = read_u32_inv(r, base)
    } else if v == 0xD0 {
      let (text, text_offset) = parse_inventory_heaptype(r, base)
      shape_push_heaptype(text, text_offset, position, uses)
    } else if v == 0x6A ||
      v == 0x6B ||
      v == 0x6C ||
      v == 0x7C ||
      v == 0x7D ||
      v == 0x7E {
      // 扩展常量表达式：i32/i64 的 add/sub/mul，无立即数。
    } else if v == 0xFB {
      let sub = read_u32_inv(r, base)
      let name = match gc_opcode_name(sub) {
        Some(value) => value
        None =>
          raise LfError::Unsupported(
            "GC unknown opcode 0xfb " + sub.to_string(),
            base + off,
          )
      }
      if sub != 0x1C &&
        sub != 0x00 &&
        sub != 0x01 &&
        sub != 0x06 &&
        sub != 0x07 &&
        sub != 0x08 {
        raise LfError::Unsupported("constant expression GC " + name, base + off)
      }
      let imms = parse_gc_immediates(r, base, sub, None)
      for imm in imms {
        if imm.kind == "heaptype" {
          shape_push_heaptype(imm.value, imm.offset, position, uses)
        } else if imm.kind == "typeidx" {
          match shape_decimal(imm.value) {
            Some(value) =>
              uses.push({
                position,
                kind: "typeidx",
                value,
                offset: imm.offset,
              })
            None => ()
          }
        }
      }
    } else {
      raise LfError::Unsupported(
        "constant expression opcode 0x" + hex_of(v),
        base + off,
      )
    }
  }
}

///|
fn shape_skip_funcidx_vec(r : Reader, base : Int32) -> Unit raise LfError {
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    let _ = read_u32_inv(r, base)
    i = i + 1
  }
}

///|
fn shape_skip_expr_vec(
  r : Reader,
  base : Int32,
  position : String,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    shape_scan_const_expr(r, base, position, uses)
    i = i + 1
  }
}

///|
fn shape_scan_elemkind(r : Reader, base : Int32) -> Unit raise LfError {
  let off = r.offset()
  let kind = read_byte_inv(r, base).to_int()
  if kind != 0 {
    raise LfError::Malformed("bad element kind 0x" + hex_of(kind), base + off)
  }
}

///|
fn shape_scan_import_section(
  payload : Bytes,
  base : Int32,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    shape_skip_name(r, base)
    shape_skip_name(r, base)
    let off = r.offset()
    let tag = read_byte_inv(r, base).to_int()
    if tag == 0 {
      shape_push_typeidx(r, base, "imported function", uses)
    } else if tag == 1 {
      shape_scan_tabletype(r, base, "imported table", uses)
    } else if tag == 2 {
      let _ = shape_read_limits(r, base)
    } else if tag == 3 {
      shape_scan_globaltype(r, base, "imported global", uses)
    } else if tag == 4 {
      // 异常处理的 tag 导入属于不支持特性（LF-E002），与准入解码器一致。
      raise LfError::Unsupported("exception handling (tag import)", base + off)
    } else {
      match import_kind_diagnostic(tag) {
        Some(feature) => raise LfError::Unsupported(feature, base + off)
        None =>
          raise LfError::Malformed(
            "bad import kind 0x" + hex_of(tag),
            base + off,
          )
      }
    }
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in import section",
      base + r.offset(),
    )
  }
}

///|
fn shape_scan_function_section(
  payload : Bytes,
  base : Int32,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    shape_push_typeidx(r, base, "function", uses)
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in function section",
      base + r.offset(),
    )
  }
}

///|
/// 一个定义表；`0x40` 前缀表示表带初始化表达式。
fn shape_scan_table_entry(
  r : Reader,
  base : Int32,
  position : String,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  let has_init = match r.peek_byte() {
    Some(b) => b.to_int() == 0x40
    None => false
  }
  if has_init {
    let _ = read_byte_inv(r, base)
    let reserved_off = r.offset()
    let reserved = read_byte_inv(r, base).to_int()
    if reserved != 0 {
      raise LfError::Malformed(
        "bad table flags " + reserved.to_string(),
        base + reserved_off,
      )
    }
  }
  shape_scan_tabletype(r, base, position, uses)
  if has_init {
    shape_scan_const_expr(r, base, position + " initializer", uses)
  }
}

///|
fn shape_scan_table_section(
  payload : Bytes,
  base : Int32,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    shape_scan_table_entry(r, base, "table", uses)
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in table section",
      base + r.offset(),
    )
  }
}

///|
fn shape_scan_global_section(
  payload : Bytes,
  base : Int32,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    shape_scan_globaltype(r, base, "global", uses)
    shape_scan_const_expr(r, base, "global initializer", uses)
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in global section",
      base + r.offset(),
    )
  }
}

///|
fn shape_scan_element_section(
  payload : Bytes,
  base : Int32,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    let flags_off = r.offset()
    let flags = read_u32_inv(r, base)
    if flags == 0 {
      shape_scan_const_expr(r, base, "element offset", uses)
      shape_skip_funcidx_vec(r, base)
    } else if flags == 1 {
      shape_scan_elemkind(r, base)
      shape_skip_funcidx_vec(r, base)
    } else if flags == 2 {
      let _ = read_u32_inv(r, base)
      shape_scan_const_expr(r, base, "element offset", uses)
      shape_scan_elemkind(r, base)
      shape_skip_funcidx_vec(r, base)
    } else if flags == 3 {
      shape_scan_elemkind(r, base)
      shape_skip_funcidx_vec(r, base)
    } else if flags == 4 {
      shape_scan_const_expr(r, base, "element offset", uses)
      shape_skip_expr_vec(r, base, "element expression", uses)
    } else if flags == 5 {
      shape_scan_valtype(r, base, "element type", uses)
      shape_skip_expr_vec(r, base, "element expression", uses)
    } else if flags == 6 {
      let _ = read_u32_inv(r, base)
      shape_scan_const_expr(r, base, "element offset", uses)
      shape_scan_valtype(r, base, "element type", uses)
      shape_skip_expr_vec(r, base, "element expression", uses)
    } else if flags == 7 {
      shape_scan_valtype(r, base, "element type", uses)
      shape_skip_expr_vec(r, base, "element expression", uses)
    } else {
      raise LfError::Malformed(
        "bad element segment flags " + flags.to_string(),
        base + flags_off,
      )
    }
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in element section",
      base + r.offset(),
    )
  }
}

///|
fn shape_scan_code_section(
  payload : Bytes,
  base : Int32,
  uses : Array[GcModuleTypeUse],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut body_index = 0
  while body_index < n {
    let size = read_u32_inv(r, base)
    if size > MAX_FUNC_BODY_BYTES {
      raise LfError::LimitExceeded("function body size")
    }
    let body_abs = base + r.offset()
    let body = r.read_bytes(size)
    let br = Reader::new(body)
    let groups = read_u32_inv(br, body_abs)
    let mut g = 0
    let mut total_locals = 0L
    while g < groups {
      let count = read_u32_inv(br, body_abs)
      total_locals = total_locals + count.to_int64()
      if count > 100000 || total_locals > 100000L {
        raise LfError::LimitExceeded("local count")
      }
      shape_scan_valtype(br, body_abs, "local", uses)
      g = g + 1
    }
    body_index = body_index + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in code section",
      base + r.offset(),
    )
  }
}

///|
/// 扫描模块形状中的类型引用。
pub fn scan_module_type_uses(
  bytes : Bytes,
) -> Array[GcModuleTypeUse] raise LfError {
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
  let uses : Array[GcModuleTypeUse] = []
  let mut saw_import = false
  let mut saw_function = false
  let mut saw_table = false
  let mut saw_global = false
  let mut saw_element = false
  let mut saw_code = false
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
    if id == 2 {
      if saw_import {
        raise LfError::Malformed("duplicate import section", section_start)
      }
      saw_import = true
      shape_scan_import_section(payload, payload_start, uses)
    } else if id == 3 {
      if saw_function {
        raise LfError::Malformed("duplicate function section", section_start)
      }
      saw_function = true
      shape_scan_function_section(payload, payload_start, uses)
    } else if id == 4 {
      if saw_table {
        raise LfError::Malformed("duplicate table section", section_start)
      }
      saw_table = true
      shape_scan_table_section(payload, payload_start, uses)
    } else if id == 6 {
      if saw_global {
        raise LfError::Malformed("duplicate global section", section_start)
      }
      saw_global = true
      shape_scan_global_section(payload, payload_start, uses)
    } else if id == 9 {
      if saw_element {
        raise LfError::Malformed("duplicate element section", section_start)
      }
      saw_element = true
      shape_scan_element_section(payload, payload_start, uses)
    } else if id == 10 {
      if saw_code {
        raise LfError::Malformed("duplicate code section", section_start)
      }
      saw_code = true
      shape_scan_code_section(payload, payload_start, uses)
    }
  }
  uses
}

///|
/// 一个模块表的声明。`offset` 是元素类型首字节的模块绝对偏移。
pub(all) struct GcTableDecl {
  element_type : String
  imported : Bool
  has_init : Bool
  offset : Int32
}

///|
/// 扫描模块表声明：导入表在前、定义表在后，记录是否带初始化表达式。
pub fn scan_table_decls(bytes : Bytes) -> Array[GcTableDecl] raise LfError {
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
  let tables : Array[GcTableDecl] = []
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
    if id == 2 {
      shape_scan_import_table_types(payload, payload_start, tables)
    } else if id == 4 {
      shape_scan_defined_table_types(payload, payload_start, tables)
    }
  }
  tables
}

///|
/// 一个活动元素段及其目标表与声明类型。只有活动段（flags 0、2、4、6）
/// 会初始化表，因此只有它们参与表元素类型匹配；被动与声明段不记录。
pub(all) struct GcElementDecl {
  /// 目标表索引
  table_index : Int32
  /// 声明类型文本：索引式段（flags 0–3）为非空 `(ref func)`，
  /// 表达式段（flags 4）为可空 `(ref null func)`，显式 reftype 段按声明
  element_type : String
  /// 表索引字段（flags 2/6）或段起始（flags 0/4）的绝对偏移
  offset : Int32
}

///|
/// 扫描元素段声明：记录活动段的目标表、声明类型与偏移。
pub fn scan_element_decls(bytes : Bytes) -> Array[GcElementDecl] raise LfError {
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
  let elements : Array[GcElementDecl] = []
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
    if id == SEC_ELEMENT {
      shape_scan_element_decls(payload, payload_start, elements)
    }
  }
  elements
}

///|
fn shape_scan_element_decls(
  payload : Bytes,
  base : Int32,
  elements : Array[GcElementDecl],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    let flags_off = r.offset()
    let flags = read_u32_inv(r, base)
    let uses : Array[GcModuleTypeUse] = []
    if flags == 0 {
      shape_scan_const_expr(r, base, "element offset", uses)
      shape_skip_funcidx_vec(r, base)
      elements.push({
        table_index: 0,
        element_type: "(ref func)",
        offset: base + flags_off,
      })
    } else if flags == 1 {
      shape_scan_elemkind(r, base)
      shape_skip_funcidx_vec(r, base)
    } else if flags == 2 {
      let table_off = r.offset()
      let table_index = read_u32_inv(r, base)
      shape_scan_const_expr(r, base, "element offset", uses)
      shape_scan_elemkind(r, base)
      shape_skip_funcidx_vec(r, base)
      elements.push({
        table_index,
        element_type: "(ref func)",
        offset: base + table_off,
      })
    } else if flags == 3 {
      shape_scan_elemkind(r, base)
      shape_skip_funcidx_vec(r, base)
    } else if flags == 4 {
      shape_scan_const_expr(r, base, "element offset", uses)
      shape_skip_expr_vec(r, base, "element expression", uses)
      elements.push({
        table_index: 0,
        element_type: "(ref null func)",
        offset: base + flags_off,
      })
    } else if flags == 5 {
      let _ = module_reftype_text(r, base)
      shape_skip_expr_vec(r, base, "element expression", uses)
    } else if flags == 6 {
      let table_off = r.offset()
      let table_index = read_u32_inv(r, base)
      shape_scan_const_expr(r, base, "element offset", uses)
      let element_type = module_reftype_text(r, base)
      shape_skip_expr_vec(r, base, "element expression", uses)
      elements.push({ table_index, element_type, offset: base + table_off, })
    } else if flags == 7 {
      let _ = module_reftype_text(r, base)
      shape_skip_expr_vec(r, base, "element expression", uses)
    } else {
      raise LfError::Malformed(
        "bad element segment flags " + flags.to_string(),
        base + flags_off,
      )
    }
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in element section",
      base + r.offset(),
    )
  }
}

///|
fn shape_scan_import_table_types(
  payload : Bytes,
  base : Int32,
  tables : Array[GcTableDecl],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    shape_skip_name(r, base)
    shape_skip_name(r, base)
    let off = r.offset()
    let tag = read_byte_inv(r, base).to_int()
    if tag == 0 {
      let _ = read_u32_inv(r, base)
    } else if tag == 1 {
      let elem_off = r.offset()
      tables.push({
        element_type: module_reftype_text(r, base),
        imported: true,
        has_init: false,
        offset: base + elem_off,
      })
      let _ = shape_read_table_limits(r, base)
    } else if tag == 2 {
      let _ = shape_read_limits(r, base)
    } else if tag == 3 {
      let uses : Array[GcModuleTypeUse] = []
      shape_scan_valtype(r, base, "imported global", uses)
      let mut_off = r.offset()
      let mutability = read_byte_inv(r, base).to_int()
      if mutability != 0 && mutability != 1 {
        raise LfError::Malformed(
          "bad global mutability " + mutability.to_string(),
          base + mut_off,
        )
      }
    } else if tag == 4 {
      // 异常处理的 tag 导入属于不支持特性（LF-E002），与准入解码器一致。
      raise LfError::Unsupported("exception handling (tag import)", base + off)
    } else {
      match import_kind_diagnostic(tag) {
        Some(feature) => raise LfError::Unsupported(feature, base + off)
        None =>
          raise LfError::Malformed(
            "bad import kind 0x" + hex_of(tag),
            base + off,
          )
      }
    }
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in import section",
      base + r.offset(),
    )
  }
}

///|
fn shape_scan_defined_table_types(
  payload : Bytes,
  base : Int32,
  tables : Array[GcTableDecl],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    let entry_off = r.offset()
    let has_init = match r.peek_byte() {
      Some(b) => b.to_int() == 0x40
      None => false
    }
    if has_init {
      let _ = read_byte_inv(r, base)
      let reserved_off = r.offset()
      let reserved = read_byte_inv(r, base).to_int()
      if reserved != 0 {
        raise LfError::Malformed(
          "bad table flags " + reserved.to_string(),
          base + reserved_off,
        )
      }
    }
    tables.push({
      element_type: module_reftype_text(r, base),
      imported: false,
      has_init,
      offset: base + entry_off,
    })
    let _ = shape_read_table_limits(r, base)
    if has_init {
      let uses : Array[GcModuleTypeUse] = []
      shape_scan_const_expr(r, base, "table initializer", uses)
    }
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in table section",
      base + r.offset(),
    )
  }
}
