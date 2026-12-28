///|
/// 模块形状类型引用的独立第二扫描（远期规划 §3.2 输入变化验收表）。
///
/// 只使用本包自己的节遍历、LEB128 与值类型/堆类型解码，不调用
/// `@wasm.scan_module_type_uses` 或 `@wasm.Reader`。记录导入、函数、表、
/// 全局、元素段与函数局部中的类型引用，供 `gc-type-check` 的独立复查使用。

///|
priv struct Gc2ShapeUse {
  kind : String
  value : Int32
  offset : Int32
}

///|
fn gc2_shape_skip_name(r : Gc2Reader) -> Unit raise @wasm.LfError {
  let start = r.pos
  let n = r.take_u32()
  let bytes_start = r.pos
  r.take_bytes(n)
  let bytes = r.bytes[bytes_start:r.pos].to_owned()
  // 导入名必须是合法 UTF-8；非法编码按畸形拒绝（与导出名处理一致）。
  let _ = @utf8.decode(bytes) catch {
    _ =>
      raise @wasm.LfError::Malformed(
        "second GC scan: invalid UTF-8 name", start,
      )
  }
}

///|
fn gc2_shape_record_heaptype(
  text : String,
  offset : Int32,
  uses : Array[Gc2ShapeUse],
) -> Unit {
  if text.has_prefix("type#") {
    let digits = text.replace(old="type#", new="")
    let bytes = @utf8.encode(digits)
    if bytes.length() > 0 {
      let mut value = 0
      let mut i = 0
      let mut ok = true
      while i < bytes.length() {
        let c = bytes[i]
        if c < b'0' || c > b'9' {
          ok = false
        } else {
          value = value * 10 + (c.to_int() - 48)
        }
        i = i + 1
      }
      if ok {
        let item : Gc2ShapeUse = { kind: "heaptype", value, offset, }
        uses.push(item)
      }
    }
  }
}

///|
/// 第二实现读取值类型并返回规范文本；具体堆类型记入模块类型使用。
fn gc2_shape_valtype_text(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
) -> String raise @wasm.LfError {
  let start = r.pos
  let first = r.take_byte()
  if first == 0x63 || first == 0x64 {
    let (text, offset) = gc2_heaptype_text(r)
    gc2_shape_record_heaptype(text, offset, uses)
    if first == 0x63 {
      return "(ref null " + text + ")"
    }
    return "(ref " + text + ")"
  }
  match first {
    0x7F => "i32"
    0x7E => "i64"
    0x7D => "f32"
    0x7C => "f64"
    0x7B => "v128"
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
      raise @wasm.LfError::Malformed(
        "second shape scan: unknown value type", start,
      )
  }
}

///|
fn gc2_shape_valtype(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
) -> Unit raise @wasm.LfError {
  let start = r.pos
  let first = r.take_byte()
  if gc2_is_valtype(first) {
    return
  }
  if first == 0x63 || first == 0x64 {
    let (text, offset) = gc2_heaptype_text(r)
    gc2_shape_record_heaptype(text, offset, uses)
    return
  }
  raise @wasm.LfError::Malformed("second shape scan: unknown value type", start)
}

///|
fn gc2_shape_push_typeidx(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
) -> Unit raise @wasm.LfError {
  let at = r.pos
  let value = r.take_u32()
  let item : Gc2ShapeUse = { kind: "typeidx-func", value, offset: at, }
  uses.push(item)
}

///|
/// 读表或内存 limits，返回 `(min, max, flags 偏移)`；`max` 仅在 flags
/// bit 0 置位时存在，偏移为 flags 字节的模块绝对偏移。
fn gc2_shape_limits(
  r : Gc2Reader,
  table : Bool,
) -> (Int32, Int32?, Int32) raise @wasm.LfError {
  let start = r.pos
  let flags = r.take_byte()
  let max_flags = if table { 1 } else { 3 }
  if flags < 0 || flags > max_flags {
    raise @wasm.LfError::Unsupported(
      "second shape scan: unsupported limits flags " + flags.to_string(),
      start,
    )
  }
  if (flags & 2) != 0 && (flags & 1) == 0 {
    // threads 提案要求 shared 内存必须声明 max。
    raise @wasm.LfError::Malformed(
      "second shape scan: shared memory must have maximum size", start,
    )
  }
  let min = r.take_u32()
  let mut max : Int32? = None
  if (flags & 1) != 0 {
    max = Some(r.take_u32())
  }
  (min, max, start)
}

///|
fn gc2_shape_tabletype(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
) -> Unit raise @wasm.LfError {
  gc2_shape_valtype(r, uses)
  let _ = gc2_shape_limits(r, true)
}

///|
fn gc2_shape_globaltype(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
) -> Unit raise @wasm.LfError {
  gc2_shape_valtype(r, uses)
  let start = r.pos
  let mutability = r.take_byte()
  if mutability != 0 && mutability != 1 {
    raise @wasm.LfError::Malformed(
      "second shape scan: bad global mutability", start,
    )
  }
}

///|
fn gc2_shape_decimal(text : String) -> Int32? {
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
fn gc2_shape_const_expr(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
) -> Unit raise @wasm.LfError {
  while true {
    let start = r.pos
    let opcode = r.take_byte()
    if opcode == 0x0B {
      return
    } else if opcode == 0x41 {
      r.take_sleb(5)
    } else if opcode == 0x42 {
      r.take_sleb(10)
    } else if opcode == 0x43 {
      r.take_bytes(4)
    } else if opcode == 0x44 {
      r.take_bytes(8)
    } else if opcode == 0x23 || opcode == 0xD2 {
      let _ = r.take_u32()
    } else if opcode == 0xD0 {
      let (text, offset) = gc2_heaptype_text(r)
      gc2_shape_record_heaptype(text, offset, uses)
    } else if opcode == 0x6A ||
      opcode == 0x6B ||
      opcode == 0x6C ||
      opcode == 0x7C ||
      opcode == 0x7D ||
      opcode == 0x7E {
      // 扩展常量表达式：i32/i64 的 add/sub/mul，无立即数。
    } else if opcode == 0xFB {
      let sub = r.take_u32()
      match gc2_name(sub) {
        Some(_) => ()
        None =>
          raise @wasm.LfError::Unsupported(
            "GC unknown opcode 0xfb " + sub.to_string(),
            start,
          )
      }
      let imms : Array[Gc2Imm] = []
      let _ = gc2_read_gc_immediates(r, sub, start, imms, None)
      for imm in imms {
        if imm.kind == "heaptype" {
          gc2_shape_record_heaptype(imm.value, imm.offset, uses)
        } else if imm.kind == "typeidx" {
          match gc2_shape_decimal(imm.value) {
            Some(value) =>
              uses.push({ kind: "typeidx", value, offset: imm.offset, })
            None => ()
          }
        }
      }
    } else {
      raise @wasm.LfError::Unsupported(
        "second shape scan: constant expression opcode 0x" + gc2_hex(opcode),
        start,
      )
    }
  }
}

///|
fn gc2_shape_funcidx_vec(r : Gc2Reader) -> Unit raise @wasm.LfError {
  let n = r.take_u32()
  let mut i = 0
  while i < n {
    let _ = r.take_u32()
    i = i + 1
  }
}

///|
fn gc2_shape_expr_vec(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
) -> Unit raise @wasm.LfError {
  let n = r.take_u32()
  let mut i = 0
  while i < n {
    gc2_shape_const_expr(r, uses)
    i = i + 1
  }
}

///|
fn gc2_shape_elemkind(r : Gc2Reader) -> Unit raise @wasm.LfError {
  let start = r.pos
  let kind = r.take_byte()
  if kind != 0 {
    raise @wasm.LfError::Malformed("second shape scan: bad element kind", start)
  }
}

///|
fn gc2_shape_imports(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
) -> Unit raise @wasm.LfError {
  let n = r.take_u32()
  let mut i = 0
  while i < n {
    gc2_shape_skip_name(r)
    gc2_shape_skip_name(r)
    let start = r.pos
    let tag = r.take_byte()
    if tag == 0 {
      gc2_shape_push_typeidx(r, uses)
    } else if tag == 1 {
      gc2_shape_tabletype(r, uses)
    } else if tag == 2 {
      let _ = gc2_shape_limits(r, false)
    } else if tag == 3 {
      gc2_shape_globaltype(r, uses)
    } else if tag == 4 {
      // 异常处理的 tag 导入属于不支持特性（LF-E002），与准入解码器一致。
      raise @wasm.LfError::Unsupported("exception handling (tag import)", start)
    } else {
      match @wasm.import_kind_diagnostic(tag) {
        Some(feature) => raise @wasm.LfError::Unsupported(feature, start)
        None =>
          raise @wasm.LfError::Malformed(
            "second shape scan: bad import kind", start,
          )
      }
    }
    i = i + 1
  }
}

///|
/// 一个定义表；`0x40` 前缀表示表带初始化表达式。
fn gc2_shape_table_entry(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
) -> Unit raise @wasm.LfError {
  let start = r.pos
  let marker = r.take_byte()
  if marker == 0x40 {
    let reserved = r.take_byte()
    if reserved != 0 {
      raise @wasm.LfError::Malformed(
        "second shape scan: bad table flags",
        r.pos - 1,
      )
    }
    gc2_shape_tabletype(r, uses)
    gc2_shape_const_expr(r, uses)
  } else {
    r.pos = start
    gc2_shape_tabletype(r, uses)
  }
}

///|
fn gc2_shape_elements(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
) -> Unit raise @wasm.LfError {
  let n = r.take_u32()
  let mut i = 0
  while i < n {
    let start = r.pos
    let flags = r.take_u32()
    if flags == 0 {
      gc2_shape_const_expr(r, uses)
      gc2_shape_funcidx_vec(r)
    } else if flags == 1 {
      gc2_shape_elemkind(r)
      gc2_shape_funcidx_vec(r)
    } else if flags == 2 {
      let _ = r.take_u32()
      gc2_shape_const_expr(r, uses)
      gc2_shape_elemkind(r)
      gc2_shape_funcidx_vec(r)
    } else if flags == 3 {
      gc2_shape_elemkind(r)
      gc2_shape_funcidx_vec(r)
    } else if flags == 4 {
      gc2_shape_const_expr(r, uses)
      gc2_shape_expr_vec(r, uses)
    } else if flags == 5 {
      gc2_shape_valtype(r, uses)
      gc2_shape_expr_vec(r, uses)
    } else if flags == 6 {
      let _ = r.take_u32()
      gc2_shape_const_expr(r, uses)
      gc2_shape_valtype(r, uses)
      gc2_shape_expr_vec(r, uses)
    } else if flags == 7 {
      gc2_shape_valtype(r, uses)
      gc2_shape_expr_vec(r, uses)
    } else {
      raise @wasm.LfError::Malformed(
        "second shape scan: bad element flags", start,
      )
    }
    i = i + 1
  }
}

///|
fn gc2_shape_code(
  r : Gc2Reader,
  end : Int32,
  uses : Array[Gc2ShapeUse],
) -> Unit raise @wasm.LfError {
  let n = r.take_u32()
  let mut body_index = 0
  while body_index < n {
    let size = r.take_u32()
    let body_start = r.pos
    let body_end = body_start + size
    if body_end > end {
      raise @wasm.LfError::Malformed(
        "second shape scan: body exceeds section", body_start,
      )
    }
    let groups = r.take_u32()
    let mut g = 0
    while g < groups {
      let count = r.take_u32()
      if count > 1000000 {
        raise @wasm.LfError::LimitExceeded("local count")
      }
      gc2_shape_valtype(r, uses)
      g = g + 1
    }
    if r.pos > body_end {
      raise @wasm.LfError::Malformed(
        "second shape scan: locals exceed body", body_start,
      )
    }
    r.pos = body_end
    body_index = body_index + 1
  }
}

///|
/// 从原始字节独立重建模块形状类型引用。
fn gc2_shape_scan(bytes : Bytes) -> Array[Gc2ShapeUse] raise @wasm.LfError {
  if bytes.length() > @wasm.MAX_MODULE_BYTES {
    raise @wasm.LfError::LimitExceeded("module size")
  }
  let r = Gc2Reader::new(bytes)
  let magic0 = r.take_byte()
  let magic1 = r.take_byte()
  let magic2 = r.take_byte()
  let magic3 = r.take_byte()
  if magic0 != 0x00 || magic1 != 0x61 || magic2 != 0x73 || magic3 != 0x6D {
    raise @wasm.LfError::Malformed("second shape scan: bad magic", 0)
  }
  let version = r.take_byte() |
    (r.take_byte() << 8) |
    (r.take_byte() << 16) |
    (r.take_byte() << 24)
  if version != 1 {
    raise @wasm.LfError::Malformed("second shape scan: unsupported version", 4)
  }
  let uses : Array[Gc2ShapeUse] = []
  let mut saw_import = false
  let mut saw_function = false
  let mut saw_table = false
  let mut saw_global = false
  let mut saw_element = false
  let mut saw_code = false
  while !r.at_end() {
    let section_start = r.pos
    let id = r.take_byte()
    let size = r.take_u32()
    let payload_start = r.pos
    let payload_end = payload_start + size
    if payload_end > bytes.length() {
      raise @wasm.LfError::Malformed(
        "second shape scan: section exceeds module", section_start,
      )
    }
    if id == 0 {
      r.pos = payload_end
      continue
    }
    if id == 13 {
      raise @wasm.LfError::Unsupported(
        "exception handling (tag section)", section_start,
      )
    }
    if id < 1 || id > 12 {
      raise @wasm.LfError::Malformed(
        "second shape scan: unknown section", section_start,
      )
    }
    if id == 2 {
      if saw_import {
        raise @wasm.LfError::Malformed(
          "second shape scan: duplicate import section", section_start,
        )
      }
      saw_import = true
      gc2_shape_imports(r, uses)
    } else if id == 3 {
      if saw_function {
        raise @wasm.LfError::Malformed(
          "second shape scan: duplicate function section", section_start,
        )
      }
      saw_function = true
      let n = r.take_u32()
      let mut i = 0
      while i < n {
        gc2_shape_push_typeidx(r, uses)
        i = i + 1
      }
    } else if id == 4 {
      if saw_table {
        raise @wasm.LfError::Malformed(
          "second shape scan: duplicate table section", section_start,
        )
      }
      saw_table = true
      let n = r.take_u32()
      let mut i = 0
      while i < n {
        gc2_shape_table_entry(r, uses)
        i = i + 1
      }
    } else if id == 6 {
      if saw_global {
        raise @wasm.LfError::Malformed(
          "second shape scan: duplicate global section", section_start,
        )
      }
      saw_global = true
      let n = r.take_u32()
      let mut i = 0
      while i < n {
        gc2_shape_globaltype(r, uses)
        gc2_shape_const_expr(r, uses)
        i = i + 1
      }
    } else if id == 9 {
      if saw_element {
        raise @wasm.LfError::Malformed(
          "second shape scan: duplicate element section", section_start,
        )
      }
      saw_element = true
      gc2_shape_elements(r, uses)
    } else if id == 10 {
      if saw_code {
        raise @wasm.LfError::Malformed(
          "second shape scan: duplicate code section", section_start,
        )
      }
      saw_code = true
      gc2_shape_code(r, payload_end, uses)
    } else {
      r.pos = payload_end
    }
    if r.pos != payload_end {
      raise @wasm.LfError::Malformed(
        "second shape scan: trailing section bytes",
        r.pos,
      )
    }
  }
  uses
}

///|
/// 第二实现的一个活动元素段声明：目标表索引、声明类型与表索引字段
/// （flags 2/6）或段起始（flags 0/4）的偏移。
priv struct Gc2ElementDecl {
  table_index : Int32
  element_type : String
  offset : Int32
}

///|
/// 第二实现的一个表声明。
priv struct Gc2TableDecl {
  element_type : String
  imported : Bool
  has_init : Bool
  offset : Int32
}

///|
/// 第二实现独立扫描模块表声明：导入表在前、定义表在后，记录是否带
/// 初始化表达式。
fn gc2_scan_table_decls(
  bytes : Bytes,
) -> Array[Gc2TableDecl] raise @wasm.LfError {
  if bytes.length() > @wasm.MAX_MODULE_BYTES {
    raise @wasm.LfError::LimitExceeded("module size")
  }
  let r = Gc2Reader::new(bytes)
  let magic0 = r.take_byte()
  let magic1 = r.take_byte()
  let magic2 = r.take_byte()
  let magic3 = r.take_byte()
  if magic0 != 0x00 || magic1 != 0x61 || magic2 != 0x73 || magic3 != 0x6D {
    raise @wasm.LfError::Malformed("second shape scan: bad magic", 0)
  }
  let version = r.take_byte() |
    (r.take_byte() << 8) |
    (r.take_byte() << 16) |
    (r.take_byte() << 24)
  if version != 1 {
    raise @wasm.LfError::Malformed("second shape scan: unsupported version", 4)
  }
  let tables : Array[Gc2TableDecl] = []
  while !r.at_end() {
    let section_start = r.pos
    let id = r.take_byte()
    let size = r.take_u32()
    let payload_start = r.pos
    let payload_end = payload_start + size
    if payload_end > bytes.length() {
      raise @wasm.LfError::Malformed(
        "second shape scan: section exceeds module", section_start,
      )
    }
    if id == 0 {
      r.pos = payload_end
      continue
    }
    if id == 13 {
      raise @wasm.LfError::Unsupported(
        "exception handling (tag section)", section_start,
      )
    }
    if id < 1 || id > 12 {
      raise @wasm.LfError::Malformed(
        "second shape scan: unknown section", section_start,
      )
    }
    if id == 2 {
      gc2_shape_import_table_decls(r, tables)
    } else if id == 4 {
      gc2_shape_defined_table_decls(r, tables)
    } else {
      r.pos = payload_end
    }
  }
  tables
}

///|
fn gc2_shape_import_table_decls(
  r : Gc2Reader,
  tables : Array[Gc2TableDecl],
) -> Unit raise @wasm.LfError {
  let n = r.take_u32()
  let mut i = 0
  while i < n {
    gc2_shape_skip_name(r)
    gc2_shape_skip_name(r)
    let start = r.pos
    let tag = r.take_byte()
    if tag == 0 {
      let _ = r.take_u32()
    } else if tag == 1 {
      let elem_off = r.pos
      tables.push({
        element_type: gc2_reftype_text(r),
        imported: true,
        has_init: false,
        offset: elem_off,
      })
      let _ = gc2_shape_limits(r, true)
    } else if tag == 2 {
      let _ = gc2_shape_limits(r, false)
    } else if tag == 3 {
      let uses : Array[Gc2ShapeUse] = []
      gc2_shape_valtype(r, uses)
      let mut_start = r.pos
      let mutability = r.take_byte()
      if mutability != 0 && mutability != 1 {
        raise @wasm.LfError::Malformed(
          "second shape scan: bad global mutability", mut_start,
        )
      }
    } else if tag == 4 {
      // 异常处理的 tag 导入属于不支持特性（LF-E002），与准入解码器一致。
      raise @wasm.LfError::Unsupported("exception handling (tag import)", start)
    } else {
      match @wasm.import_kind_diagnostic(tag) {
        Some(feature) => raise @wasm.LfError::Unsupported(feature, start)
        None =>
          raise @wasm.LfError::Malformed(
            "second shape scan: bad import kind", start,
          )
      }
    }
    i = i + 1
  }
}

///|
fn gc2_shape_defined_table_decls(
  r : Gc2Reader,
  tables : Array[Gc2TableDecl],
) -> Unit raise @wasm.LfError {
  let n = r.take_u32()
  let mut i = 0
  while i < n {
    let entry_off = r.pos
    let marker = r.take_byte()
    let has_init = marker == 0x40
    if has_init {
      let reserved_off = r.pos
      let reserved = r.take_byte()
      if reserved != 0 {
        raise @wasm.LfError::Malformed(
          "second shape scan: bad table flags", reserved_off,
        )
      }
    } else {
      r.pos = entry_off
    }
    tables.push({
      element_type: gc2_reftype_text(r),
      imported: false,
      has_init,
      offset: entry_off,
    })
    let _ = gc2_shape_limits(r, true)
    if has_init {
      let uses : Array[Gc2ShapeUse] = []
      gc2_shape_const_expr(r, uses)
    }
    i = i + 1
  }
}

///|
/// 第二实现的一条 `ref.func` 使用：函数索引与操作码首字节的模块绝对偏移。
priv struct Gc2RefFuncUse {
  value : Int32
  offset : Int32
}

///|
/// 第二实现的一条常量表达式 `global.get`：全局索引、立即数字节偏移与
/// 该位置可见的全局索引空间大小。
priv struct Gc2ConstGlobalUse {
  value : Int32
  offset : Int32
  available : Int32
}

///|
/// 第二实现的常量表达式结果类型记录。
priv struct Gc2ConstTypeUse {
  expected : String
  actual : String
  pushed : Int32
  known : Bool
  offset : Int32
}

///|
/// 第二实现记录的一条活动数据段内存索引与标志立即数偏移。
priv struct Gc2DataMemoryUse {
  value : Int32
  offset : Int32
}

///|
/// 第二实现记录的一条导出项目标索引、名称与偏移：`kind` 为
/// `function`、`table`、`memory`、`global` 或 `tag`。
priv struct Gc2ExportUse {
  kind : String
  value : Int32
  offset : Int32
  name : String
  name_offset : Int32
}

///|
/// 第二实现记录的一条表或内存 limits 声明：种类、最小值、最大值
/// （仅在声明 max 时存在）与 limits 标志字节的模块绝对偏移。
priv struct Gc2LimitUse {
  kind : String
  min : Int32
  max : Int32?
  offset : Int32
}

///|
/// 第二实现的索引空间校验范围：函数索引空间大小与每个函数的类型索引、
/// 全局索引空间大小、值与可变性、内存与表索引空间大小及其 limits、
/// 导出项的目标索引、start 节入口、由导出或元素段声明的函数索引集合，
/// 以及常量表达式中的 `ref.func`、`global.get` 与结果类型使用。
priv struct Gc2RefFuncScope {
  func_count : Int32
  func_types : Array[Int32]
  global_count : Int32
  global_mutable : Array[Bool]
  memory_count : Int32
  table_count : Int32
  limits : Array[Gc2LimitUse]
  export_uses : Array[Gc2ExportUse]
  data_memories : Array[Gc2DataMemoryUse]
  start_index : Int32?
  start_offset : Int32
  declared : Array[Int32]
  const_uses : Array[Gc2RefFuncUse]
  elem_func_uses : Array[Gc2RefFuncUse]
  const_global_uses : Array[Gc2ConstGlobalUse]
  const_type_uses : Array[Gc2ConstTypeUse]
}

///|
/// 第二实现独立扫描模块索引空间校验范围。函数索引空间由导入函数与
/// 函数节条目组成，每个函数的类型索引按同一顺序记入 `func_types`；
/// 全局索引空间由导入全局与全局节条目组成；start 节记录入口函数索引
/// 与立即数字节偏移；声明集合来自导出节的函数导出与元素段中的函数
/// 引用；常量表达式中的 `ref.func` 只记录索引与偏移。
fn gc2_scan_ref_func_scope(
  bytes : Bytes,
) -> Gc2RefFuncScope raise @wasm.LfError {
  if bytes.length() > @wasm.MAX_MODULE_BYTES {
    raise @wasm.LfError::LimitExceeded("module size")
  }
  let r = Gc2Reader::new(bytes)
  let m0 = r.take_byte()
  let m1 = r.take_byte()
  let m2 = r.take_byte()
  let m3 = r.take_byte()
  if m0 != 0x00 || m1 != 0x61 || m2 != 0x73 || m3 != 0x6D {
    raise @wasm.LfError::Malformed("second GC scan: bad magic", 0)
  }
  let version = r.take_byte() |
    (r.take_byte() << 8) |
    (r.take_byte() << 16) |
    (r.take_byte() << 24)
  if version != 1 {
    raise @wasm.LfError::Malformed("second GC scan: unsupported version", 4)
  }
  let mut func_count = 0
  let mut defined_func_count = 0
  let mut code_body_count = 0
  let mut code_present = false
  let mut code_offset = 0
  let mut func_section_offset = 0
  let mut global_count = 0
  let mut imported_global_count = 0
  let mut memory_count = 0
  let mut table_count = 0
  let mut start_index : Int32? = None
  let mut start_offset = 0
  let func_types : Array[Int32] = []
  let global_mutable : Array[Bool] = []
  let global_types : Array[String] = []
  let declared : Array[Int32] = []
  let const_uses : Array[Gc2RefFuncUse] = []
  let elem_func_uses : Array[Gc2RefFuncUse] = []
  let const_global_uses : Array[Gc2ConstGlobalUse] = []
  let const_type_uses : Array[Gc2ConstTypeUse] = []
  let export_uses : Array[Gc2ExportUse] = []
  let data_memories : Array[Gc2DataMemoryUse] = []
  let limits : Array[Gc2LimitUse] = []
  let mut data_count_declared : Int32? = None
  let mut data_count_offset = 0
  let mut data_segments = 0
  let mut data_present = false
  let mut last_rank = 0
  while !r.at_end() {
    let section_start = r.pos
    let id = r.take_byte()
    let size = r.take_u32()
    let payload_start = r.pos
    let payload_end = payload_start + size
    if payload_end > bytes.length() {
      raise @wasm.LfError::Malformed(
        "second GC scan: section exceeds module", section_start,
      )
    }
    if id == 0 {
      r.pos = payload_end
      continue
    }
    if id == 13 {
      raise @wasm.LfError::Unsupported(
        "exception handling (tag section)", section_start,
      )
    }
    if id < 1 || id > 12 {
      raise @wasm.LfError::Malformed(
        "second GC scan: unknown section", section_start,
      )
    }
    // 节序与重复检查：与 `section_rank` 同一规则，数据计数节在元素与
    // 代码之间；秩持平或回退即重复或乱序。
    let rank = @wasm.section_rank(id)
    if rank <= last_rank {
      raise @wasm.LfError::Malformed(
        "second GC scan: section out of order: " + @wasm.section_name(id),
        section_start,
      )
    }
    last_rank = rank
    if id == 2 {
      let (imported_funcs, imported_globals, imported_memories, imported_tables) = gc2_ref_imports(
        r, func_types, global_mutable, global_types, limits,
      )
      func_count = func_count + imported_funcs
      global_count = global_count + imported_globals
      imported_global_count = imported_global_count + imported_globals
      memory_count = memory_count + imported_memories
      table_count = table_count + imported_tables
    } else if id == 3 {
      let n = r.take_u32()
      let mut i = 0
      while i < n {
        func_types.push(r.take_u32())
        i = i + 1
      }
      func_count = func_count + n
      defined_func_count = defined_func_count + n
      func_section_offset = payload_start
    } else if id == 10 {
      code_body_count = r.take_u32()
      code_present = true
      code_offset = payload_start
      r.pos = payload_end
    } else if id == 4 {
      table_count = table_count +
        gc2_ref_tables(
          r, declared, const_uses, const_global_uses, const_type_uses, imported_global_count,
          func_types, global_types, limits,
        )
    } else if id == 5 {
      let n = r.take_u32()
      let mut i = 0
      while i < n {
        let (min, max, offset) = gc2_shape_limits(r, false)
        limits.push({ kind: "memory", min, max, offset, })
        i = i + 1
      }
      memory_count = memory_count + n
    } else if id == 6 {
      global_count = global_count +
        gc2_ref_globals(
          r, declared, const_uses, global_mutable, global_types, const_global_uses,
          const_type_uses, imported_global_count, func_types,
        )
    } else if id == 7 {
      gc2_ref_exports(r, declared, export_uses)
    } else if id == 8 {
      match start_index {
        Some(_) =>
          raise @wasm.LfError::Malformed(
            "second GC scan: multiple start sections", section_start,
          )
        None => ()
      }
      start_index = Some(r.take_u32())
      start_offset = payload_start
    } else if id == 9 {
      gc2_ref_elements(
        r, declared, const_uses, elem_func_uses, const_global_uses, const_type_uses,
        global_count, func_types, global_types,
      )
    } else if id == 11 {
      data_segments = gc2_ref_data(
        r, const_global_uses, const_type_uses, data_memories, global_count, func_types,
        global_types,
      )
      data_present = true
    } else if id == 12 {
      data_count_declared = Some(r.take_u32())
      data_count_offset = payload_start
    } else {
      r.pos = payload_end
    }
    if r.pos != payload_end {
      raise @wasm.LfError::Malformed(
        "second GC scan: trailing section bytes",
        r.pos,
      )
    }
  }
  match data_count_declared {
    Some(declared) =>
      if !data_present && declared != 0 {
        raise @wasm.LfError::Malformed(
          "second GC scan: data count is non-zero but data section is absent", data_count_offset,
        )
      } else if data_present && declared != data_segments {
        raise @wasm.LfError::Malformed(
          "second GC scan: data count and data section length mismatch", data_count_offset,
        )
      }
    None => ()
  }
  if defined_func_count != code_body_count {
    let offset = if code_present { code_offset } else { func_section_offset }
    raise @wasm.LfError::Malformed(
      "second GC scan: function and code section length mismatch", offset,
    )
  }
  {
    func_count,
    func_types,
    global_count,
    global_mutable,
    memory_count,
    table_count,
    limits,
    export_uses,
    data_memories,
    start_index,
    start_offset,
    declared,
    const_uses,
    elem_func_uses,
    const_global_uses,
    const_type_uses,
  }
}

///|
fn gc2_ref_imports(
  r : Gc2Reader,
  func_types : Array[Int32],
  global_mutable : Array[Bool],
  global_types : Array[String],
  limits : Array[Gc2LimitUse],
) -> (Int32, Int32, Int32, Int32) raise @wasm.LfError {
  let n = r.take_u32()
  let mut funcs = 0
  let mut globals = 0
  let mut memories = 0
  let mut tables = 0
  let mut i = 0
  while i < n {
    gc2_shape_skip_name(r)
    gc2_shape_skip_name(r)
    let start = r.pos
    let tag = r.take_byte()
    if tag == 0 {
      func_types.push(r.take_u32())
      funcs = funcs + 1
    } else if tag == 1 {
      let _ = gc2_reftype_text(r)
      let (min, max, offset) = gc2_shape_limits(r, true)
      limits.push({ kind: "table", min, max, offset, })
      tables = tables + 1
    } else if tag == 2 {
      let (min, max, offset) = gc2_shape_limits(r, false)
      limits.push({ kind: "memory", min, max, offset, })
      memories = memories + 1
    } else if tag == 3 {
      let uses : Array[Gc2ShapeUse] = []
      let value_type = gc2_shape_valtype_text(r, uses)
      let mut_start = r.pos
      let mutability = r.take_byte()
      if mutability != 0 && mutability != 1 {
        raise @wasm.LfError::Malformed(
          "second GC scan: bad global mutability", mut_start,
        )
      }
      global_mutable.push(mutability == 1)
      global_types.push(value_type)
      globals = globals + 1
    } else if tag == 4 {
      // 异常处理的 tag 导入属于不支持特性（LF-E002），与准入解码器一致。
      raise @wasm.LfError::Unsupported("exception handling (tag import)", start)
    } else {
      match @wasm.import_kind_diagnostic(tag) {
        Some(feature) => raise @wasm.LfError::Unsupported(feature, start)
        None =>
          raise @wasm.LfError::Malformed(
            "second GC scan: bad import kind", start,
          )
      }
    }
    i = i + 1
  }
  (funcs, globals, memories, tables)
}

///|
fn gc2_ref_tables(
  r : Gc2Reader,
  declared : Array[Int32],
  const_uses : Array[Gc2RefFuncUse],
  const_global_uses : Array[Gc2ConstGlobalUse],
  const_type_uses : Array[Gc2ConstTypeUse],
  available_globals : Int32,
  func_types : Array[Int32],
  global_types : Array[String],
  limits : Array[Gc2LimitUse],
) -> Int32 raise @wasm.LfError {
  let n = r.take_u32()
  let mut i = 0
  while i < n {
    let entry_off = r.pos
    let marker = r.take_byte()
    let has_init = marker == 0x40
    if has_init {
      let reserved_off = r.pos
      let reserved = r.take_byte()
      if reserved != 0 {
        raise @wasm.LfError::Malformed(
          "second GC scan: bad table flags", reserved_off,
        )
      }
    } else {
      r.pos = entry_off
    }
    let element_type = gc2_reftype_text(r)
    let (min, max, offset) = gc2_shape_limits(r, true)
    limits.push({ kind: "table", min, max, offset, })
    if has_init {
      let uses : Array[Gc2ShapeUse] = []
      let before = const_uses.length()
      gc2_shape_ref_const_expr_typed(
        r, uses, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, element_type, "table initializer",
      )
      let mut j = before
      while j < const_uses.length() {
        declared.push(const_uses[j].value)
        j = j + 1
      }
    }
    i = i + 1
  }
  n
}

///|
fn gc2_ref_globals(
  r : Gc2Reader,
  declared : Array[Int32],
  const_uses : Array[Gc2RefFuncUse],
  global_mutable : Array[Bool],
  global_types : Array[String],
  const_global_uses : Array[Gc2ConstGlobalUse],
  const_type_uses : Array[Gc2ConstTypeUse],
  imported_global_count : Int32,
  func_types : Array[Int32],
) -> Int32 raise @wasm.LfError {
  let n = r.take_u32()
  let mut i = 0
  while i < n {
    let uses : Array[Gc2ShapeUse] = []
    let value_type = gc2_shape_valtype_text(r, uses)
    let mut_start = r.pos
    let mutability = r.take_byte()
    if mutability != 0 && mutability != 1 {
      raise @wasm.LfError::Malformed(
        "second GC scan: bad global mutability", mut_start,
      )
    }
    global_mutable.push(mutability == 1)
    global_types.push(value_type)
    let before = const_uses.length()
    gc2_shape_ref_const_expr_typed(
      r,
      uses,
      const_uses,
      const_global_uses,
      const_type_uses,
      imported_global_count + i,
      func_types,
      global_types,
      value_type,
      "global initializer",
    )
    let mut j = before
    while j < const_uses.length() {
      declared.push(const_uses[j].value)
      j = j + 1
    }
    i = i + 1
  }
  n
}

///|
/// 第二实现的导出名读取：返回文本与长度前缀绝对偏移，非法 UTF-8 以
/// `LF-E001` 拒绝。
fn gc2_ref_name(r : Gc2Reader) -> (String, Int32) raise @wasm.LfError {
  let start = r.pos
  let n = r.take_u32()
  let bytes_start = r.pos
  r.take_bytes(n)
  let bytes = r.bytes[bytes_start:r.pos].to_owned()
  let text = @utf8.decode(bytes) catch {
    _ =>
      raise @wasm.LfError::Malformed(
        "second GC scan: invalid UTF-8 export name", start,
      )
  }
  (text, start)
}

///|
fn gc2_ref_exports(
  r : Gc2Reader,
  declared : Array[Int32],
  export_uses : Array[Gc2ExportUse],
) -> Unit raise @wasm.LfError {
  let n = r.take_u32()
  let mut i = 0
  while i < n {
    let (name, name_offset) = gc2_ref_name(r)
    let kind_off = r.pos
    let kind = r.take_byte()
    if kind == 4 {
      raise @wasm.LfError::Unsupported(
        "exception handling (tag export)", kind_off,
      )
    }
    if kind < 0 || kind > 4 {
      raise @wasm.LfError::Malformed(
        "second GC scan: bad export kind", kind_off,
      )
    }
    let index_off = r.pos
    let index = r.take_u32()
    if kind == 0 {
      declared.push(index)
    }
    let kind_text = match kind {
      0 => "function"
      1 => "table"
      2 => "memory"
      3 => "global"
      _ => "tag"
    }
    export_uses.push({
      kind: kind_text,
      value: index,
      offset: index_off,
      name,
      name_offset,
    })
    i = i + 1
  }
}

///|
fn gc2_ref_elements(
  r : Gc2Reader,
  declared : Array[Int32],
  const_uses : Array[Gc2RefFuncUse],
  elem_func_uses : Array[Gc2RefFuncUse],
  const_global_uses : Array[Gc2ConstGlobalUse],
  const_type_uses : Array[Gc2ConstTypeUse],
  available_globals : Int32,
  func_types : Array[Int32],
  global_types : Array[String],
) -> Unit raise @wasm.LfError {
  let n = r.take_u32()
  let uses : Array[Gc2ShapeUse] = []
  let mut i = 0
  while i < n {
    let flags_start = r.pos
    let flags = r.take_u32()
    if flags == 0 {
      gc2_shape_ref_const_expr_typed(
        r, uses, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "element offset",
      )
      gc2_ref_funcidx_vec(r, declared, elem_func_uses)
    } else if flags == 1 {
      gc2_shape_elemkind(r)
      gc2_ref_funcidx_vec(r, declared, elem_func_uses)
    } else if flags == 2 {
      let _ = r.take_u32()
      gc2_shape_ref_const_expr_typed(
        r, uses, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "element offset",
      )
      gc2_shape_elemkind(r)
      gc2_ref_funcidx_vec(r, declared, elem_func_uses)
    } else if flags == 3 {
      gc2_shape_elemkind(r)
      gc2_ref_funcidx_vec(r, declared, elem_func_uses)
    } else if flags == 4 {
      gc2_shape_ref_const_expr_typed(
        r, uses, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "element offset",
      )
      gc2_ref_expr_vec(
        r, uses, declared, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "(ref null func)", "element expression",
      )
    } else if flags == 5 {
      let element_type = gc2_reftype_text(r)
      gc2_ref_expr_vec(
        r, uses, declared, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, element_type, "element expression",
      )
    } else if flags == 6 {
      let _ = r.take_u32()
      gc2_shape_ref_const_expr_typed(
        r, uses, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "element offset",
      )
      let element_type = gc2_reftype_text(r)
      gc2_ref_expr_vec(
        r, uses, declared, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, element_type, "element expression",
      )
    } else if flags == 7 {
      let element_type = gc2_reftype_text(r)
      gc2_ref_expr_vec(
        r, uses, declared, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, element_type, "element expression",
      )
    } else {
      raise @wasm.LfError::Malformed(
        "second GC scan: bad element flags", flags_start,
      )
    }
    i = i + 1
  }
}

///|
/// 第二实现扫描数据节的段标志与偏移表达式，记录常量表达式中的
/// `global.get`；数据字节按长度跳过。
fn gc2_ref_data(
  r : Gc2Reader,
  const_global_uses : Array[Gc2ConstGlobalUse],
  const_type_uses : Array[Gc2ConstTypeUse],
  data_memories : Array[Gc2DataMemoryUse],
  available_globals : Int32,
  func_types : Array[Int32],
  global_types : Array[String],
) -> Int32 raise @wasm.LfError {
  let n = r.take_u32()
  let uses : Array[Gc2ShapeUse] = []
  let func_uses : Array[Gc2RefFuncUse] = []
  let mut i = 0
  while i < n {
    let flags_start = r.pos
    let flags = r.take_u32()
    if flags == 0 {
      data_memories.push({ value: 0, offset: flags_start, })
      gc2_shape_ref_const_expr_typed(
        r, uses, func_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "data offset",
      )
    } else if flags == 1 {
      ()
    } else if flags == 2 {
      let memory = r.take_u32()
      data_memories.push({ value: memory, offset: flags_start, })
      gc2_shape_ref_const_expr_typed(
        r, uses, func_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "data offset",
      )
    } else {
      raise @wasm.LfError::Malformed(
        "second GC scan: bad data segment flags", flags_start,
      )
    }
    let size = r.take_u32()
    r.take_bytes(size)
    i = i + 1
  }
  n
}

///|
fn gc2_ref_funcidx_vec(
  r : Gc2Reader,
  declared : Array[Int32],
  func_uses : Array[Gc2RefFuncUse],
) -> Unit raise @wasm.LfError {
  let n = r.take_u32()
  let mut i = 0
  while i < n {
    let at = r.pos
    let value = r.take_u32()
    declared.push(value)
    func_uses.push({ value, offset: at, })
    i = i + 1
  }
}

///|
fn gc2_ref_expr_vec(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
  declared : Array[Int32],
  const_uses : Array[Gc2RefFuncUse],
  const_global_uses : Array[Gc2ConstGlobalUse],
  const_type_uses : Array[Gc2ConstTypeUse],
  available_globals : Int32,
  func_types : Array[Int32],
  global_types : Array[String],
  expected : String,
  position : String,
) -> Unit raise @wasm.LfError {
  let n = r.take_u32()
  let mut i = 0
  while i < n {
    let before = const_uses.length()
    gc2_shape_ref_const_expr_typed(
      r, uses, const_uses, const_global_uses, const_type_uses, available_globals,
      func_types, global_types, expected, position,
    )
    let mut j = before
    while j < const_uses.length() {
      declared.push(const_uses[j].value)
      j = j + 1
    }
    i = i + 1
  }
}

///|
/// 第二实现的常量表达式扫描：记录 `ref.func` 的函数索引与偏移，其余
/// 指令与 `gc2_shape_const_expr` 一致。
fn gc2_shape_ref_const_expr_typed(
  r : Gc2Reader,
  uses : Array[Gc2ShapeUse],
  func_uses : Array[Gc2RefFuncUse],
  global_uses : Array[Gc2ConstGlobalUse],
  type_uses : Array[Gc2ConstTypeUse],
  available_globals : Int32,
  func_types : Array[Int32],
  global_types : Array[String],
  expected : String,
  _position : String,
) -> Unit raise @wasm.LfError {
  let start = r.pos
  let mut pushed = 0
  let mut actual = ""
  let mut known = true
  let types : Array[String] = []
  while true {
    let opcode = r.take_byte()
    if opcode == 0x0B {
      type_uses.push({ expected, actual, pushed, known, offset: start, })
      return
    } else if opcode == 0x41 {
      r.take_sleb(5)
      actual = "i32"
      pushed = pushed + 1
      types.push("i32")
    } else if opcode == 0x42 {
      r.take_sleb(10)
      actual = "i64"
      pushed = pushed + 1
      types.push("i64")
    } else if opcode == 0x43 {
      r.take_bytes(4)
      actual = "f32"
      pushed = pushed + 1
      types.push("f32")
    } else if opcode == 0x44 {
      r.take_bytes(8)
      actual = "f64"
      pushed = pushed + 1
      types.push("f64")
    } else if opcode == 0x23 {
      let at = r.pos
      let value = r.take_u32()
      global_uses.push({ value, offset: at, available: available_globals, })
      if value >= 0 && value < global_types.length() {
        actual = global_types[value]
        types.push(global_types[value])
      } else {
        known = false
        types.push("")
      }
      pushed = pushed + 1
    } else if opcode == 0xD2 {
      let value = r.take_u32()
      func_uses.push({ value, offset: start, })
      if value >= 0 && value < func_types.length() {
        actual = "(ref type#" + func_types[value].to_string() + ")"
        types.push(actual)
      } else {
        known = false
        types.push("")
      }
      pushed = pushed + 1
    } else if opcode == 0xD0 {
      let (text, offset) = gc2_heaptype_text(r)
      gc2_shape_record_heaptype(text, offset, uses)
      actual = "(ref null " + text + ")"
      pushed = pushed + 1
      types.push(actual)
    } else if opcode == 0x6A ||
      opcode == 0x6B ||
      opcode == 0x6C ||
      opcode == 0x7C ||
      opcode == 0x7D ||
      opcode == 0x7E {
      let kind = if opcode < 0x7C { "i32" } else { "i64" }
      let n = types.length()
      if n >= 2 && types[n - 1] == kind && types[n - 2] == kind {
        let _ = types.pop()
        types[n - 2] = kind
        pushed = pushed - 1
        actual = kind
      } else {
        known = false
      }
    } else if opcode == 0xFB {
      known = false
      let sub = r.take_u32()
      match gc2_name(sub) {
        Some(_) => ()
        None =>
          raise @wasm.LfError::Unsupported(
            "GC unknown opcode 0xfb " + sub.to_string(),
            start,
          )
      }
      let imms : Array[Gc2Imm] = []
      let _ = gc2_read_gc_immediates(r, sub, start, imms, None)
      for imm in imms {
        if imm.kind == "heaptype" {
          gc2_shape_record_heaptype(imm.value, imm.offset, uses)
        } else if imm.kind == "typeidx" {
          match gc2_shape_decimal(imm.value) {
            Some(value) =>
              uses.push({ kind: "typeidx", value, offset: imm.offset, })
            None => ()
          }
        }
      }
    } else {
      raise @wasm.LfError::Unsupported(
        "second shape scan: constant expression opcode 0x" + gc2_hex(opcode),
        start,
      )
    }
  }
}
