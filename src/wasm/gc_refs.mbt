///|
/// 一条 `ref.func` 的函数索引及其操作码首字节的模块绝对偏移。
pub(all) struct GcRefFuncUse {
  value : Int32
  offset : Int32
}

///|
/// 一条常量表达式中的 `global.get`：全局索引、立即数字节偏移，以及该
/// 位置可见的全局索引空间大小。
pub(all) struct GcConstGlobalUse {
  value : Int32
  offset : Int32
  available : Int32
}

///|
/// 一条常量表达式的结果类型记录：位置、期望类型、推断出的结果类型、
/// 产生值的指令数，以及表达式首指令的模块绝对偏移。`known=false` 表示
/// 表达式含 GC 构造指令，类型推断不进入比较。
pub(all) struct GcConstTypeUse {
  position : String
  expected : String
  actual : String
  pushed : Int32
  known : Bool
  offset : Int32
}

///|
/// 一条活动数据段使用的内存索引及其标志立即数的模块绝对偏移。被动段
/// 不产生记录。
pub(all) struct GcDataMemoryUse {
  value : Int32
  offset : Int32
}

///|
/// 一条导出项的目标索引与名称：`kind` 为 `function`、`table`、`memory`、
/// `global` 或 `tag`，`offset` 为索引立即数的模块绝对偏移，`name` 为
/// UTF-8 导出名，`name_offset` 为名称长度前缀的模块绝对偏移。
pub(all) struct GcExportUse {
  kind : String
  value : Int32
  offset : Int32
  name : String
  name_offset : Int32
}

///|
/// 一条表或内存 limits 声明：种类（`table` 或 `memory`）、最小值、
/// 最大值（仅在声明 max 时存在）与 limits 标志字节的模块绝对偏移。
pub(all) struct GcLimitUse {
  kind : String
  min : Int32
  max : Int32?
  offset : Int32
}

///|
/// 模块的索引空间校验范围：函数索引空间大小与每个函数的类型索引、
/// 全局索引空间大小、值与可变性、内存与表索引空间大小及其 limits、
/// 导出项的目标索引、start 节入口、由导出或元素段声明的函数索引集合，
/// 以及常量表达式中的 `ref.func`、`global.get` 与结果类型使用。
pub(all) struct GcRefFuncScope {
  func_count : Int32
  func_types : Array[Int32]
  global_count : Int32
  global_mutable : Array[Bool]
  global_types : Array[String]
  memory_count : Int32
  table_count : Int32
  limits : Array[GcLimitUse]
  export_uses : Array[GcExportUse]
  data_memories : Array[GcDataMemoryUse]
  start_index : Int32?
  start_offset : Int32
  declared : Array[Int32]
  const_uses : Array[GcRefFuncUse]
  elem_func_uses : Array[GcRefFuncUse]
  const_global_uses : Array[GcConstGlobalUse]
  const_type_uses : Array[GcConstTypeUse]
}

///|
/// 扫描模块索引空间校验范围。函数索引空间由导入函数与函数节条目组成，
/// 每个函数的类型索引按同一顺序记入 `func_types`；全局索引空间由导入
/// 全局与全局节条目组成；start 节记录入口函数索引与立即数字节偏移；
/// 函数声明集合来自导出节的函数导出与元素段中的函数引用（索引式段的
/// 函数索引列表与表达式段中的 `ref.func`）；常量表达式中的
/// `ref.func` 只记录索引与偏移，不进入声明集合。
pub fn scan_ref_func_scope(bytes : Bytes) -> GcRefFuncScope raise LfError {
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
  let const_uses : Array[GcRefFuncUse] = []
  let elem_func_uses : Array[GcRefFuncUse] = []
  let const_global_uses : Array[GcConstGlobalUse] = []
  let const_type_uses : Array[GcConstTypeUse] = []
  let export_uses : Array[GcExportUse] = []
  let data_memories : Array[GcDataMemoryUse] = []
  let limits : Array[GcLimitUse] = []
  let mut data_count_declared : Int32? = None
  let mut data_count_offset = 0
  let mut data_segments = 0
  let mut data_present = false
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
    // 节序与重复检查：规范物理秩必须严格递增（数据计数节在元素与代码
    // 之间，见 section_rank）；秩持平或回退即重复或乱序。
    let rank = section_rank(id)
    if rank <= last_rank {
      raise LfError::Malformed(
        "section out of order: " + section_name(id),
        section_start,
      )
    }
    last_rank = rank
    if id == SEC_IMPORT {
      let (imported_funcs, imported_globals, imported_memories, imported_tables) = shape_scan_ref_imports(
        payload, payload_start, func_types, global_mutable, global_types, limits,
      )
      func_count = func_count + imported_funcs
      global_count = global_count + imported_globals
      imported_global_count = imported_global_count + imported_globals
      memory_count = memory_count + imported_memories
      table_count = table_count + imported_tables
    } else if id == SEC_FUNCTION {
      let n = shape_scan_ref_functions(payload, payload_start, func_types)
      func_count = func_count + n
      defined_func_count = defined_func_count + n
      func_section_offset = payload_start
    } else if id == SEC_CODE {
      let code_r = Reader::new(payload)
      code_body_count = read_u32_inv(code_r, payload_start)
      code_present = true
      code_offset = payload_start
    } else if id == 5 {
      memory_count = memory_count +
        shape_scan_ref_memories(payload, payload_start, limits)
    } else if id == SEC_TABLE {
      table_count = table_count +
        shape_scan_ref_tables(
          payload, payload_start, declared, const_uses, const_global_uses, const_type_uses,
          imported_global_count, func_types, global_types, limits,
        )
    } else if id == SEC_GLOBAL {
      global_count = global_count +
        shape_scan_ref_globals(
          payload, payload_start, declared, const_uses, global_mutable, global_types,
          const_global_uses, const_type_uses, imported_global_count, func_types,
        )
    } else if id == SEC_EXPORT {
      shape_scan_ref_exports(payload, payload_start, declared, export_uses)
    } else if id == SEC_START {
      match start_index {
        Some(_) =>
          raise LfError::Malformed("multiple start sections", section_start)
        None => ()
      }
      let start_r = Reader::new(payload)
      start_index = Some(read_u32_inv(start_r, payload_start))
      start_offset = payload_start
      if !start_r.at_end() {
        raise LfError::Malformed(
          "trailing bytes in start section",
          payload_start + start_r.offset(),
        )
      }
    } else if id == SEC_ELEMENT {
      shape_scan_ref_elements(
        payload, payload_start, declared, const_uses, elem_func_uses, const_global_uses,
        const_type_uses, global_count, func_types, global_types,
      )
    } else if id == SEC_DATA {
      data_segments = shape_scan_ref_data(
        payload, payload_start, const_global_uses, const_type_uses, data_memories,
        global_count, func_types, global_types,
      )
      data_present = true
    } else if id == SEC_DATACOUNT {
      let pr = Reader::new(payload)
      let declared = read_u32_inv(pr, payload_start)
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
  if defined_func_count != code_body_count {
    let offset = if code_present { code_offset } else { func_section_offset }
    raise LfError::Malformed(
      "function and code section length mismatch", offset,
    )
  }
  {
    func_count,
    func_types,
    global_count,
    global_mutable,
    global_types,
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
/// 读取值类型并返回其规范文本：基本类型、v128、抽象引用与
/// `(ref null ht)` / `(ref ht)`。具体堆类型同时记入模块类型使用。
fn shape_scan_valtype_text(
  r : Reader,
  base : Int32,
  position : String,
  uses : Array[GcModuleTypeUse],
) -> String raise LfError {
  let off = r.offset()
  let first = read_byte_inv(r, base).to_int()
  if first == 0x63 || first == 0x64 {
    let (text, text_offset) = parse_inventory_heaptype(r, base)
    shape_push_heaptype(text, text_offset, position, uses)
    if first == 0x63 {
      return "(ref null " + text + ")"
    }
    return "(ref " + text + ")"
  }
  let text = match first {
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
    _ => ""
  }
  if text.length() == 0 {
    raise LfError::Malformed(
      "unknown GC value type 0x" + hex_of(first),
      base + off,
    )
  }
  text
}

///|
fn shape_scan_ref_memories(
  payload : Bytes,
  base : Int32,
  limits : Array[GcLimitUse],
) -> Int32 raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    let (min, max, offset) = shape_read_limits(r, base)
    limits.push({ kind: "memory", min, max, offset, })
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
fn shape_scan_ref_imports(
  payload : Bytes,
  base : Int32,
  func_types : Array[Int32],
  global_mutable : Array[Bool],
  global_types : Array[String],
  limits : Array[GcLimitUse],
) -> (Int32, Int32, Int32, Int32) raise LfError {
  let r = Reader::new(payload)
  let mut func_count = 0
  let mut global_count = 0
  let mut memory_count = 0
  let mut table_count = 0
  let n = read_u32_inv(r, base)
  let uses : Array[GcModuleTypeUse] = []
  let mut i = 0
  while i < n {
    shape_skip_name(r, base)
    shape_skip_name(r, base)
    let off = r.offset()
    let tag = read_byte_inv(r, base).to_int()
    if tag == 0 {
      func_types.push(read_u32_inv(r, base))
      func_count = func_count + 1
    } else if tag == 1 {
      let _ = module_reftype_text(r, base)
      let (min, max, offset) = shape_read_table_limits(r, base)
      limits.push({ kind: "table", min, max, offset, })
      table_count = table_count + 1
    } else if tag == 2 {
      let (min, max, offset) = shape_read_limits(r, base)
      limits.push({ kind: "memory", min, max, offset, })
      memory_count = memory_count + 1
    } else if tag == 3 {
      let value_type = shape_scan_valtype_text(r, base, "imported global", uses)
      let mut_off = r.offset()
      let mutability = read_byte_inv(r, base).to_int()
      if mutability != 0 && mutability != 1 {
        raise LfError::Malformed("bad global mutability", base + mut_off)
      }
      global_mutable.push(mutability == 1)
      global_types.push(value_type)
      global_count = global_count + 1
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
  (func_count, global_count, memory_count, table_count)
}

///|
fn shape_scan_ref_functions(
  payload : Bytes,
  base : Int32,
  func_types : Array[Int32],
) -> Int32 raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    func_types.push(read_u32_inv(r, base))
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in function section",
      base + r.offset(),
    )
  }
  n
}

///|
fn shape_scan_ref_tables(
  payload : Bytes,
  base : Int32,
  declared : Array[Int32],
  const_uses : Array[GcRefFuncUse],
  const_global_uses : Array[GcConstGlobalUse],
  const_type_uses : Array[GcConstTypeUse],
  available_globals : Int32,
  func_types : Array[Int32],
  global_types : Array[String],
  limits : Array[GcLimitUse],
) -> Int32 raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let uses : Array[GcModuleTypeUse] = []
  let mut i = 0
  while i < n {
    let has_init = match r.peek_byte() {
      Some(b) => b.to_int() == 0x40
      None => false
    }
    if has_init {
      let _ = read_byte_inv(r, base)
      let reserved_off = r.offset()
      let reserved = read_byte_inv(r, base).to_int()
      if reserved != 0 {
        raise LfError::Malformed("bad table flags", base + reserved_off)
      }
    }
    let element_type = module_reftype_text(r, base)
    let (min, max, offset) = shape_read_table_limits(r, base)
    limits.push({ kind: "table", min, max, offset, })
    if has_init {
      let before = const_uses.length()
      shape_scan_ref_const_expr_typed(
        r, base, uses, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, element_type, "table initializer",
      )
      // 表初始化表达式中的 `ref.func` 与元素段一样声明该函数，供代码节
      // 中的 `ref.func` 使用。
      let mut j = before
      while j < const_uses.length() {
        declared.push(const_uses[j].value)
        j = j + 1
      }
    }
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in table section",
      base + r.offset(),
    )
  }
  n
}

///|
fn shape_scan_ref_globals(
  payload : Bytes,
  base : Int32,
  declared : Array[Int32],
  const_uses : Array[GcRefFuncUse],
  global_mutable : Array[Bool],
  global_types : Array[String],
  const_global_uses : Array[GcConstGlobalUse],
  const_type_uses : Array[GcConstTypeUse],
  imported_global_count : Int32,
  func_types : Array[Int32],
) -> Int32 raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let uses : Array[GcModuleTypeUse] = []
  let mut i = 0
  while i < n {
    let value_type = shape_scan_valtype_text(r, base, "global", uses)
    let mut_off = r.offset()
    let mutability = read_byte_inv(r, base).to_int()
    if mutability != 0 && mutability != 1 {
      raise LfError::Malformed("bad global mutability", base + mut_off)
    }
    global_mutable.push(mutability == 1)
    let before = const_uses.length()
    shape_scan_ref_const_expr_typed(
      r,
      base,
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
    global_types.push(value_type)
    // 全局初始化表达式中的 `ref.func` 同样声明该函数。
    let mut j = before
    while j < const_uses.length() {
      declared.push(const_uses[j].value)
      j = j + 1
    }
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in global section",
      base + r.offset(),
    )
  }
  n
}

///|
/// 读一个导出名并返回文本与长度前缀的模块绝对偏移；非法 UTF-8 以
/// `LF-E001` 拒绝，与准入解码器的名称处理一致。
fn shape_read_ref_name(
  r : Reader,
  base : Int32,
) -> (String, Int32) raise LfError {
  let start = r.offset()
  let n = u32_index(read_uleb32(r))
  let bytes = try r.read_bytes(n) catch {
    LfError::Malformed(reason, offset) =>
      raise LfError::Malformed(reason, base + offset)
    LfError::Unsupported(reason, offset) =>
      raise LfError::Unsupported(reason, base + offset)
    error => raise error
  } noraise {
    value => value
  }
  let text = @utf8.decode(bytes) catch {
    _ => raise LfError::Malformed("invalid UTF-8 export name", base + start)
  }
  (text, base + start)
}

///|
fn shape_scan_ref_exports(
  payload : Bytes,
  base : Int32,
  declared : Array[Int32],
  export_uses : Array[GcExportUse],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    let (name, name_offset) = shape_read_ref_name(r, base)
    let kind_off = r.offset()
    let kind = read_byte_inv(r, base).to_int()
    // 导出种类 4 是 tag，属于异常处理提案；按不支持特性拒绝（LF-E002）。
    if kind == 4 {
      raise LfError::Unsupported(
        "exception handling (tag export)",
        base + kind_off,
      )
    }
    if kind < 0 || kind > 4 {
      raise LfError::Malformed(
        "bad export kind " + kind.to_string(),
        base + kind_off,
      )
    }
    let index_off = r.offset()
    let index = read_u32_inv(r, base)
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
      offset: base + index_off,
      name,
      name_offset,
    })
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in export section",
      base + r.offset(),
    )
  }
}

///|
fn shape_scan_ref_elements(
  payload : Bytes,
  base : Int32,
  declared : Array[Int32],
  const_uses : Array[GcRefFuncUse],
  elem_func_uses : Array[GcRefFuncUse],
  const_global_uses : Array[GcConstGlobalUse],
  const_type_uses : Array[GcConstTypeUse],
  available_globals : Int32,
  func_types : Array[Int32],
  global_types : Array[String],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let uses : Array[GcModuleTypeUse] = []
  let mut i = 0
  while i < n {
    let flags_off = r.offset()
    let flags = read_u32_inv(r, base)
    if flags == 0 {
      shape_scan_ref_const_expr_typed(
        r, base, uses, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "element offset",
      )
      shape_scan_ref_funcidx_vec(r, base, declared, elem_func_uses)
    } else if flags == 1 {
      shape_skip_elemkind(r, base)
      shape_scan_ref_funcidx_vec(r, base, declared, elem_func_uses)
    } else if flags == 2 {
      let _ = read_u32_inv(r, base)
      shape_scan_ref_const_expr_typed(
        r, base, uses, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "element offset",
      )
      shape_skip_elemkind(r, base)
      shape_scan_ref_funcidx_vec(r, base, declared, elem_func_uses)
    } else if flags == 3 {
      shape_skip_elemkind(r, base)
      shape_scan_ref_funcidx_vec(r, base, declared, elem_func_uses)
    } else if flags == 4 {
      shape_scan_ref_const_expr_typed(
        r, base, uses, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "element offset",
      )
      shape_scan_ref_expr_vec(
        r, base, uses, declared, const_uses, const_global_uses, const_type_uses,
        available_globals, func_types, global_types, "(ref null func)", "element expression",
      )
    } else if flags == 5 {
      let element_type = module_reftype_text(r, base)
      shape_scan_ref_expr_vec(
        r, base, uses, declared, const_uses, const_global_uses, const_type_uses,
        available_globals, func_types, global_types, element_type, "element expression",
      )
    } else if flags == 6 {
      let _ = read_u32_inv(r, base)
      shape_scan_ref_const_expr_typed(
        r, base, uses, const_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "element offset",
      )
      let element_type = module_reftype_text(r, base)
      shape_scan_ref_expr_vec(
        r, base, uses, declared, const_uses, const_global_uses, const_type_uses,
        available_globals, func_types, global_types, element_type, "element expression",
      )
    } else if flags == 7 {
      let element_type = module_reftype_text(r, base)
      shape_scan_ref_expr_vec(
        r, base, uses, declared, const_uses, const_global_uses, const_type_uses,
        available_globals, func_types, global_types, element_type, "element expression",
      )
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
fn shape_scan_ref_funcidx_vec(
  r : Reader,
  base : Int32,
  declared : Array[Int32],
  func_uses : Array[GcRefFuncUse],
) -> Unit raise LfError {
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    let off = r.offset()
    let value = read_u32_inv(r, base)
    declared.push(value)
    func_uses.push({ value, offset: base + off, })
    i = i + 1
  }
}

///|
fn shape_scan_ref_expr_vec(
  r : Reader,
  base : Int32,
  uses : Array[GcModuleTypeUse],
  declared : Array[Int32],
  const_uses : Array[GcRefFuncUse],
  const_global_uses : Array[GcConstGlobalUse],
  const_type_uses : Array[GcConstTypeUse],
  available_globals : Int32,
  func_types : Array[Int32],
  global_types : Array[String],
  expected : String,
  position : String,
) -> Unit raise LfError {
  let n = read_u32_inv(r, base)
  let mut i = 0
  while i < n {
    let before = const_uses.length()
    shape_scan_ref_const_expr_typed(
      r, base, uses, const_uses, const_global_uses, const_type_uses, available_globals,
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
/// 扫描数据节每条段的标志与偏移表达式，记录常量表达式中的 `global.get`；
/// 数据字节本身只按长度跳过。
fn shape_scan_ref_data(
  payload : Bytes,
  base : Int32,
  const_global_uses : Array[GcConstGlobalUse],
  const_type_uses : Array[GcConstTypeUse],
  data_memories : Array[GcDataMemoryUse],
  available_globals : Int32,
  func_types : Array[Int32],
  global_types : Array[String],
) -> Int32 raise LfError {
  let r = Reader::new(payload)
  let n = read_u32_inv(r, base)
  let uses : Array[GcModuleTypeUse] = []
  let func_uses : Array[GcRefFuncUse] = []
  let mut i = 0
  while i < n {
    let flags_off = r.offset()
    let flags = read_u32_inv(r, base)
    if flags == 0 {
      data_memories.push({ value: 0, offset: base + flags_off, })
      shape_scan_ref_const_expr_typed(
        r, base, uses, func_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "data offset",
      )
    } else if flags == 1 {
      ()
    } else if flags == 2 {
      let memory = read_u32_inv(r, base)
      data_memories.push({ value: memory, offset: base + flags_off, })
      shape_scan_ref_const_expr_typed(
        r, base, uses, func_uses, const_global_uses, const_type_uses, available_globals,
        func_types, global_types, "i32", "data offset",
      )
    } else {
      raise LfError::Malformed(
        "bad data segment flags " + flags.to_string(),
        base + flags_off,
      )
    }
    let size = read_u32_inv(r, base)
    shape_read_bytes(r, base, size)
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
fn shape_skip_elemkind(r : Reader, base : Int32) -> Unit raise LfError {
  let off = r.offset()
  let kind = read_byte_inv(r, base).to_int()
  if kind != 0 {
    raise LfError::Malformed("bad element kind " + kind.to_string(), base + off)
  }
}

///|
/// 扫描常量表达式，记录 `ref.func` 的函数索引与偏移，并收集其中的类型
/// 引用。其余指令与 `shape_scan_const_expr` 一致。
fn shape_scan_ref_const_expr_typed(
  r : Reader,
  base : Int32,
  uses : Array[GcModuleTypeUse],
  func_uses : Array[GcRefFuncUse],
  global_uses : Array[GcConstGlobalUse],
  type_uses : Array[GcConstTypeUse],
  available_globals : Int32,
  func_types : Array[Int32],
  global_types : Array[String],
  expected : String,
  position : String,
) -> Unit raise LfError {
  let start = r.offset()
  let mut pushed = 0
  let mut actual = ""
  let mut known = true
  let types : Array[String] = []
  while true {
    let off = r.offset()
    let v = read_byte_inv(r, base).to_int()
    if v == 0x0B {
      type_uses.push({
        position,
        expected,
        actual,
        pushed,
        known,
        offset: base + start,
      })
      return
    }
    if v == 0x41 {
      shape_skip_sleb(r, base, 5)
      actual = "i32"
      pushed = pushed + 1
      types.push("i32")
    } else if v == 0x42 {
      shape_skip_sleb(r, base, 10)
      actual = "i64"
      pushed = pushed + 1
      types.push("i64")
    } else if v == 0x43 {
      shape_read_bytes(r, base, 4)
      actual = "f32"
      pushed = pushed + 1
      types.push("f32")
    } else if v == 0x44 {
      shape_read_bytes(r, base, 8)
      actual = "f64"
      pushed = pushed + 1
      types.push("f64")
    } else if v == 0x23 {
      let value = read_u32_inv(r, base)
      global_uses.push({
        value,
        offset: base + off + 1,
        available: available_globals,
      })
      if value >= 0 &&
        value < available_globals &&
        value < global_types.length() {
        actual = global_types[value]
        types.push(global_types[value])
      } else {
        known = false
        types.push("")
      }
      pushed = pushed + 1
    } else if v == 0xD2 {
      let value = read_u32_inv(r, base)
      func_uses.push({ value, offset: base + off, })
      if value >= 0 && value < func_types.length() {
        actual = "(ref type#" + func_types[value].to_string() + ")"
        types.push(actual)
      } else {
        known = false
        types.push("")
      }
      pushed = pushed + 1
    } else if v == 0xD0 {
      let (text, text_offset) = parse_inventory_heaptype(r, base)
      shape_push_heaptype(text, text_offset, position, uses)
      actual = "(ref null " + text + ")"
      pushed = pushed + 1
      types.push(actual)
    } else if v == 0x6A ||
      v == 0x6B ||
      v == 0x6C ||
      v == 0x7C ||
      v == 0x7D ||
      v == 0x7E {
      let kind = if v < 0x7C { "i32" } else { "i64" }
      let n = types.length()
      if n >= 2 && types[n - 1] == kind && types[n - 2] == kind {
        let _ = types.pop()
        types[n - 2] = kind
        pushed = pushed - 1
        actual = kind
      } else {
        raise LfError::Malformed(
          "constant expression arithmetic stack underflow or type mismatch",
          base + off,
        )
      }
    } else if v == 0xFB {
      known = false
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
