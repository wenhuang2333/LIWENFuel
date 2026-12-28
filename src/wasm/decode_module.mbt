///|
/// 模块解码。两级解码中的结构级部分（DOC-06 §6.1）。
///
/// 需要解释的节：import、function、global、export、start、code。
/// 透传节：table、memory、element、data、datacount 保留原始载荷。
///
/// 上限（NFR-07）：模块 64 MiB、函数体 8 MiB。
pub const MAX_MODULE_BYTES : Int32 = 67108864

///|
pub const MAX_FUNC_BODY_BYTES : Int32 = 8388608

///|
/// 解码整个模块，保持 Phase A 的全量 GC 拒绝。
pub fn decode_module(bytes : Bytes) -> Module raise LfError {
  decode_module_impl(bytes, false, false)
}

///|
/// 解码整个模块，允许 Phase C 的 Core 堆类型 `ref.test` / `ref.cast` 子集。
/// 类型节、导入、表、全局、元素段与局部声明仍按原规则拒绝 GC 类型。
pub fn decode_module_gc_casts(bytes : Bytes) -> Module raise LfError {
  decode_module_impl(bytes, true, false)
}

///|
/// 解码整个模块，允许 Phase B 的 GC 类型层：复合类型形式、递归组、
/// 类型化引用与堆类型，以及 `0xFB 0x00`–`0x13` 的 array/struct 指令。
/// 表、元素段与数据的表达式仍按原规则拒绝 GC 构造。
pub fn decode_module_gc_v2(bytes : Bytes) -> Module raise LfError {
  decode_module_impl(bytes, true, true)
}

///|
/// 解码实现的共享入口。
fn decode_module_impl(
  bytes : Bytes,
  allow_gc_casts : Bool,
  allow_gc_types : Bool,
) -> Module raise LfError {
  if bytes.length() > MAX_MODULE_BYTES {
    raise LfError::LimitExceeded("module size")
  }
  let r = Reader::new(bytes)
  // magic + version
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
  let types : Array[Bytes] = []
  let imports : Array[Import] = []
  let funcs : Array[Int32] = []
  let globals : Array[Bytes] = []
  let exports : Array[Export] = []
  let mut start : Int32? = None
  let codes : Array[FuncBody] = []
  let passthrough : Array[(Int32, Bytes)] = []
  let customs : Array[Custom] = []
  let mut last_rank : Int32 = 0
  let mut data_count_declared : Int32? = None
  let mut data_count_offset = 0
  let mut data_segments = 0
  let mut data_present = false
  while !r.at_end() {
    let section_start = r.offset()
    let id = r.read_byte().to_int()
    let size = u32_index(read_uleb32(r))
    // 节载荷在模块中的绝对偏移（D06）
    let payload_abs_start = r.offset()
    let payload = r.read_bytes(size)
    if id != SEC_CUSTOM {
      // 13 = tag 节，属于异常处理提案；按不支持特性拒绝（LF-E002），
      // 不是畸形（LF-E001）。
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
      // 节序检查：用规范物理秩比较（数据计数节在元素与代码之间，D05）
      let rank = section_rank(id)
      if rank <= last_rank {
        raise LfError::Malformed(
          "section out of order: " + section_name(id),
          section_start,
        )
      }
      last_rank = rank
    }
    match id {
      SEC_TYPE =>
        decode_types(payload, payload_abs_start, types, allow_gc_types)
      SEC_IMPORT =>
        decode_imports(payload, payload_abs_start, imports, allow_gc_types)
      SEC_FUNCTION => decode_function(payload, funcs)
      SEC_GLOBAL =>
        decode_globals(payload, payload_abs_start, globals, allow_gc_types)
      SEC_EXPORT => decode_exports(payload, payload_abs_start, exports)
      SEC_START => {
        let sr = Reader::new(payload)
        let value = try u32_index(read_uleb32(sr)) catch {
          err => raise rebase_error(err, payload_abs_start)
        } noraise {
          value => value
        }
        if !sr.at_end() {
          raise LfError::Malformed(
            "trailing bytes in start section",
            payload_abs_start + sr.offset(),
          )
        }
        start = Some(value)
      }
      SEC_CODE =>
        decode_codes(
          payload, payload_abs_start, codes, allow_gc_casts, allow_gc_types,
        )
      SEC_CUSTOM => decode_custom(payload, customs)
      SEC_TABLE => {
        // fail-closed：多表未支持；默认表元素类型必须是 Core 的 func/extern
        // 引用，`gc-restricted-2` 下另行接受 GC 引用类型与常量表达式。
        // 导入表与定义表共用同一表索引空间，数量按两者之和计算。
        let n = validate_tables(payload, payload_abs_start, allow_gc_types)
        let imported = count_import_kind(imports, 0x01)
        if imported + n > 1 {
          raise LfError::Unsupported("multiple tables", section_start)
        }
        passthrough.push((id, payload))
      }
      SEC_ELEMENT => {
        // 元素段按表达式扫描；默认拒绝 GC 堆类型和 GC 引用类型，
        // `gc-restricted-2` 下接受 GC 引用类型与 GC 构造常量表达式。
        validate_elements(payload, payload_abs_start, allow_gc_types)
        passthrough.push((id, payload))
      }
      SEC_MEMORY => {
        // 逐条校验 limits；fail-closed：多内存未支持（MVP 只有一张内存，
        // 指令层用内存索引 0）。导入内存与定义内存合计为内存数。
        let n = scan_memory_section_core(payload, payload_abs_start, false)
        let imported = count_import_kind(imports, 0x02)
        if imported + n > 1 {
          raise LfError::Unsupported("multi-memory", section_start)
        }
        passthrough.push((id, payload))
      }
      SEC_DATACOUNT => {
        // 数据计数值必须恰好是一个 u32，且与数据节段数一致。
        let dr = Reader::new(payload)
        let declared = try u32_index(read_uleb32(dr)) catch {
          err => raise rebase_error(err, payload_abs_start)
        } noraise {
          value => value
        }
        if !dr.at_end() {
          raise LfError::Malformed(
            "trailing bytes in data count section",
            payload_abs_start + dr.offset(),
          )
        }
        data_count_declared = Some(declared)
        data_count_offset = payload_abs_start
        passthrough.push((id, payload))
      }
      SEC_DATA => {
        data_segments = scan_data_section_layout(payload, payload_abs_start)
        data_present = true
        passthrough.push((id, payload))
      }
      _ => passthrough.push((id, payload))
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
  if funcs.length() != codes.length() {
    raise LfError::Malformed("function and code section length mismatch", 0)
  }
  if allow_gc_types {
    validate_gc_instruction_indices(types, codes)
  }
  {
    types,
    imports,
    funcs,
    globals,
    exports,
    start,
    codes,
    passthrough,
    customs,
  }
}

///|
/// 类型节：向量长度 + 每条 raw 字节。
fn decode_types(
  payload : Bytes,
  payload_abs_start : Int32,
  out : Array[Bytes],
  allow_gc : Bool,
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let scan = { next_index: 0, pending: [], }
  let mut i = 0
  while i < n {
    let start = r.offset()
    let tag = r.read_byte()
    if allow_gc && tag.to_int() == 0x4E {
      let count = u32_index(read_uleb32(r))
      if count == 0 {
        raise LfError::Malformed("empty rec group", payload_abs_start + start)
      }
      let mut j = 0
      while j < count {
        let sub_tag = r.read_byte()
        skip_gc_subtype(r, payload_abs_start, scan, sub_tag)
        j = j + 1
      }
    } else if allow_gc && is_gc_type_tag(tag.to_int()) {
      skip_gc_subtype(r, payload_abs_start, scan, tag)
    } else if tag == b'\x60' {
      if allow_gc {
        skip_func_type_body(r, payload_abs_start, scan, true)
      } else {
        skip_func_type_body(r, payload_abs_start, scan, false)
      }
    } else {
      // GC 的 rec group、subtype、struct/array 类型形式是不支持特性
      // （LF-E002），不是畸形（LF-E001）。
      match gc_type_form_name(tag.to_int()) {
        Some(name) =>
          raise LfError::Unsupported(
            "GC (" + name + ")",
            payload_abs_start + start,
          )
        None =>
          raise LfError::Malformed(
            "type form must be 0x60",
            payload_abs_start + start,
          )
      }
    }
    out.push(payload[start:r.offset()].to_owned())
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in type section",
      payload_abs_start + r.offset(),
    )
  }
  for (offset, index) in scan.pending {
    if index >= scan.next_index {
      raise LfError::Malformed("heap type index out of range", offset)
    }
  }
}

///|
/// GC 类型层扫描状态：已定义类型数与前向引用检查。
priv struct GcTypeScan {
  mut next_index : Int32
  pending : Array[(Int32, Int32)]
}

///|
/// Phase B 类型节里除函数类型之外的组合类型标记。
fn is_gc_type_tag(tag : Int32) -> Bool {
  tag == 0x50 || tag == 0x4F || tag == 0x5F || tag == 0x5E
}

///|
/// 读取函数类型体（参数与结果向量）。
fn skip_func_type_body(
  r : Reader,
  base : Int32,
  scan : GcTypeScan,
  allow_gc : Bool,
) -> Unit raise LfError {
  let np = u32_index(read_uleb32(r))
  let mut i = 0
  while i < np {
    if allow_gc {
      skip_gc_valtype(r, base, scan)
    } else {
      let _ = read_valtype_bytes_abs(r, base, false)
    }
    i = i + 1
  }
  let nr = u32_index(read_uleb32(r))
  let mut j = 0
  while j < nr {
    if allow_gc {
      skip_gc_valtype(r, base, scan)
    } else {
      let _ = read_valtype_bytes_abs(r, base, false)
    }
    j = j + 1
  }
}

///|
/// 读取一个 subtype：可选的 0x50/0x4F 包装，后面是 comptype。
fn skip_gc_subtype(
  r : Reader,
  base : Int32,
  scan : GcTypeScan,
  first_tag : Byte,
) -> Unit raise LfError {
  let mut comptag = first_tag
  let v = first_tag.to_int()
  if v == 0x50 || v == 0x4F {
    let count = u32_index(read_uleb32(r))
    let mut i = 0
    while i < count {
      let off = r.offset()
      let index = u32_index(read_uleb32(r))
      if index >= scan.next_index {
        raise LfError::Malformed(
          "supertype must precede the subtype",
          base + off,
        )
      }
      i = i + 1
    }
    comptag = r.read_byte()
  }
  match comptag.to_int() {
    0x60 => skip_func_type_body(r, base, scan, true)
    0x5F => {
      let count = u32_index(read_uleb32(r))
      let mut i = 0
      while i < count {
        skip_gc_field(r, base, scan)
        i = i + 1
      }
    }
    0x5E => skip_gc_field(r, base, scan)
    other =>
      match gc_type_form_name(other) {
        Some(name) =>
          raise LfError::Unsupported("GC (" + name + ")", base + r.offset() - 1)
        None =>
          raise LfError::Malformed(
            "unknown GC comptype 0x" + hex_of(other),
            base + r.offset() - 1,
          )
      }
  }
  scan.next_index = scan.next_index + 1
}

///|
/// 读取一个结构字段：存储类型 + 可变性。
fn skip_gc_field(
  r : Reader,
  base : Int32,
  scan : GcTypeScan,
) -> Unit raise LfError {
  let off = r.offset()
  let b = r.read_byte()
  let v = b.to_int()
  if v == 0x78 || v == 0x77 {
    // packed storage i8 / i16
  } else {
    skip_gc_valtype_byte(r, base, off, b, scan)
  }
  let mut_off = r.offset()
  let mutability = r.read_byte()
  if mutability.to_int() > 1 {
    raise LfError::Malformed("bad field mutability", base + mut_off)
  }
}

///|
/// 读取一个值类型；`scan` 为 `None` 时不做索引范围记录。
fn skip_gc_valtype(
  r : Reader,
  base : Int32,
  scan : GcTypeScan,
) -> Unit raise LfError {
  let off = r.offset()
  let b = r.read_byte()
  skip_gc_valtype_byte(r, base, off, b, scan)
}

///|
/// 已经读出首字节的值类型；类型化引用继续读 heap type。
fn skip_gc_valtype_byte(
  r : Reader,
  base : Int32,
  off : Int32,
  b : Byte,
  scan : GcTypeScan,
) -> Unit raise LfError {
  let v = b.to_int()
  if v == 0x7F || v == 0x7E || v == 0x7D || v == 0x7C || v == 0x70 || v == 0x6F {
    return
  }
  if v == 0x7B {
    raise LfError::Unsupported("SIMD v128 value type", base + off)
  }
  if v == 0x63 || v == 0x64 {
    skip_gc_heaptype(r, base, scan)
    return
  }
  if (v >= 0x6A && v <= 0x6E) || (v >= 0x71 && v <= 0x73) {
    // 抽象 GC 引用类型（any/eq/i31/struct/array/none/noextern/nofunc）。
    return
  }
  match gc_type_diagnostic(v) {
    Some(diagnostic) => raise LfError::Unsupported(diagnostic, base + off)
    None =>
      raise LfError::Malformed(
        "unknown GC value type 0x" + hex_of(v),
        base + off,
      )
  }
}

///|
/// 读取 heap type：单字节抽象类型或正数 s33 类型索引。
fn skip_gc_heaptype(
  r : Reader,
  base : Int32,
  scan : GcTypeScan,
) -> Unit raise LfError {
  let off = r.offset()
  let first = r.read_byte()
  let v = first.to_int()
  if v >= 0x40 && v < 0x80 {
    if v == 0x69 || v == 0x74 {
      let diag = match gc_heap_type_name(v) {
        Some(name) => "exception handling (" + name + ")"
        None => "exception handling"
      }
      raise LfError::Unsupported(diag, base + off)
    }
    if v == 0x70 || v == 0x6F || gc_heap_type_name(v) != None {
      return
    }
    raise LfError::Malformed("unknown heap type 0x" + hex_of(v), base + off)
  }
  let index = read_blocktype_index(r, v, base + off)
  scan.pending.push((base + off, index))
}

///|
/// 读取一个值类型的原编码字节；`allow_gc` 为真时接受类型化引用与堆类型。
fn read_valtype_bytes_abs(
  r : Reader,
  base : Int32,
  allow_gc : Bool,
) -> Bytes raise LfError {
  let off = r.offset()
  let b = r.read_byte()
  let v = b.to_int()
  if v == 0x7F || v == 0x7E || v == 0x7D || v == 0x7C || v == 0x70 || v == 0x6F {
    return r.slice(off, r.offset())
  }
  if v == 0x7B {
    raise LfError::Unsupported("SIMD v128 value type", base + off)
  }
  if allow_gc && (v == 0x63 || v == 0x64) {
    let _ = read_heaptype_imm(r)
    return r.slice(off, r.offset())
  }
  if allow_gc && ((v >= 0x6A && v <= 0x6E) || (v >= 0x71 && v <= 0x73)) {
    return r.slice(off, r.offset())
  }
  match gc_type_diagnostic(v) {
    Some(diagnostic) => raise LfError::Unsupported(diagnostic, base + off)
    None =>
      raise LfError::Malformed("unknown value type 0x" + hex_of(v), base + off)
  }
}

///|
/// 给一个解码错误的字节偏移加上模块基址；没有偏移的错误原样返回。
fn rebase_error(error : LfError, base : Int32) -> LfError {
  match error {
    LfError::Malformed(reason, offset) =>
      LfError::Malformed(reason, base + offset)
    LfError::Unsupported(reason, offset) =>
      LfError::Unsupported(reason, base + offset)
    _ => error
  }
}

///|
/// 读一个值类型字节，校验是否受支持（fail-closed：v128 被拒）。
pub fn read_valtype(r : Reader) -> Byte raise LfError {
  let off = r.offset()
  let b = r.read_byte()
  let v = b.to_int()
  if v == 0x7B {
    raise LfError::Unsupported("SIMD v128 value type", off)
  }
  if v == 0x7F || v == 0x7E || v == 0x7D || v == 0x7C || v == 0x70 || v == 0x6F {
    b
  } else {
    // 0x63/0x64 是 GC 引用类型，0x69–0x6E/0x71–0x74 是 GC 抽象堆类型。
    match gc_type_diagnostic(v) {
      Some(diagnostic) => raise LfError::Unsupported(diagnostic, off)
      None => raise LfError::Malformed("unknown value type 0x" + hex_of(v), off)
    }
  }
}

///|
/// 导入节。描述符按原始字节保存，读写原样往返（D01/D02/D13）。

///|
/// 统计已解码导入项中指定 external kind 的数量。导入表与导入内存计入
/// 各自的索引空间，Profile 的单表/单内存上限必须按导入与定义的总和计算。
fn count_import_kind(imports : Array[Import], kind : Byte) -> Int32 {
  let mut n = 0
  for imp in imports {
    if imp.kind == kind {
      n = n + 1
    }
  }
  n
}

///|
fn decode_imports(
  payload : Bytes,
  payload_abs_start : Int32,
  out : Array[Import],
  allow_gc : Bool,
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = try u32_index(read_uleb32(r)) catch {
    err => raise rebase_error(err, payload_abs_start)
  } noraise {
    value => value
  }
  let mut i = 0
  let mut table_imports = 0
  let mut memory_imports = 0
  while i < n {
    let mod_name = try read_name(r) catch {
      err => raise rebase_error(err, payload_abs_start)
    } noraise {
      value => value
    }
    let field_name = try read_name(r) catch {
      err => raise rebase_error(err, payload_abs_start)
    } noraise {
      value => value
    }
    let kind_off = r.offset()
    let kind = r.read_byte()
    let desc_start = r.offset()
    match kind.to_int() {
      0x00 => {
        // 函数类型索引
        let _ = try u32_index(read_uleb32(r)) catch {
          err => raise rebase_error(err, payload_abs_start)
        } noraise {
          value => value
        }
      }
      0x01 => {
        // 表类型：elemtype + limits；默认只接受 Core 的 func/extern，`gc-restricted-2` 允许 GC 引用类型。
        let elem_off = r.offset()
        let elem_type = r.read_byte()
        try check_reftype_first(r, elem_type, 0, elem_off, allow_gc) catch {
          err => raise rebase_error(err, payload_abs_start)
        } noraise {
          _ => ()
        }
        try read_table_limits(r) catch {
          err => raise rebase_error(err, payload_abs_start)
        } noraise {
          _ => ()
        }
        // 导入表计入表索引空间；两张导入表已超出 Profile 的单表上限。
        table_imports = table_imports + 1
        if table_imports > 1 {
          raise LfError::Unsupported(
            "multiple tables",
            payload_abs_start + kind_off,
          )
        }
      }
      0x02 => {
        // 内存类型：limits；memory64 被拒，min > max 留给类型检查器与插桩入口。
        try read_limits_core(r, false) catch {
          err => raise rebase_error(err, payload_abs_start)
        } noraise {
          _ => ()
        }
        // 导入内存计入内存数；两张导入内存已超出 Profile 的单内存上限。
        memory_imports = memory_imports + 1
        if memory_imports > 1 {
          raise LfError::Unsupported(
            "multi-memory",
            payload_abs_start + kind_off,
          )
        }
      }
      0x03 => {
        // 全局类型：valtype + mutability
        let _ = read_valtype_bytes_abs(r, payload_abs_start, allow_gc)
        let mut_off = r.offset()
        let mutability = r.read_byte()
        if mutability.to_int() > 1 {
          raise LfError::Malformed(
            "bad global mutability",
            payload_abs_start + mut_off,
          )
        }
      }
      _ => {
        // kind 0x04 是异常处理的 tag 导入；列为不支持特性（LF-E002），
        // 而不是畸形（LF-E001）（D09）。
        if kind.to_int() == 0x04 {
          raise LfError::Unsupported(
            "exception handling (tag import)",
            payload_abs_start + kind_off,
          )
        }
        match import_kind_diagnostic(kind.to_int()) {
          Some(feature) =>
            raise LfError::Unsupported(feature, payload_abs_start + kind_off)
          None =>
            raise LfError::Malformed(
              "bad import kind",
              payload_abs_start + kind_off,
            )
        }
      }
    }
    let desc = payload[desc_start:r.offset()].to_owned()
    out.push({ module_name: mod_name, field_name, kind, desc, })
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in import section",
      payload_abs_start + r.offset(),
    )
  }
}

///|
/// 读限制：flags（u32 LEB）+ 可选 max。
///
/// 按 Wasm 规范，flags bit 0 表示“有 max”，bit 1 是 threads 的 shared 标记，
/// bit 2 是 64 位（memory64/table64，本项目 fail-closed）。只有 bit 0 置位时才读
/// max，其余情况不再无条件多读一个值（D01）。
pub fn read_limits(r : Reader) -> Unit raise LfError {
  read_limits_core(r, true)
}

///|
/// 内存 limits 内部解析入口；`check_order = false` 仅用于 GC 类型图/清单检查器
/// （由 `gc_type_check_report` 自己报告 `memory-limit-min-greater-than-max`）。
fn read_limits_core(r : Reader, check_order : Bool) -> Unit raise LfError {
  let off = r.offset()
  // limits flags 是单字节字面量（0x00/0x01/...），不是 u32 LEB 字段；
  // 按 LEB 读取会把填充编码（例如 `80 00`）误当成 flags 0。
  let flags = r.read_byte().to_int()
  if (flags & 0x04) != 0 {
    raise LfError::Unsupported("memory64/table64", off)
  }
  if flags > 7 {
    // bit 3 起属于其它提案（例如 custom page sizes），按不支持特性拒绝。
    raise LfError::Unsupported(
      "unsupported limits flags " + flags.to_string(),
      off,
    )
  }
  if (flags & 0x02) != 0 && (flags & 0x01) == 0 {
    raise LfError::Malformed("shared memory must have maximum size", off)
  }
  // min/max 是任意 u32，不是数组下标；取值到 0xFFFFFFFF 仍合法，
  // 用按位重解释避免把大值误报为畸形。
  let min_u = read_uleb32(r) // min
  if (flags & 0x01) != 0 {
    let max_u = read_uleb32(r) // max
    if check_order && min_u > max_u {
      raise LfError::Malformed("limits min exceeds max", off)
    }
  }
}

///|
/// 读表限制：表只接受 flags 0（无 max）与 1（有 max）。
///
/// threads 的 shared 表标记（bit 1）与 64 位表（bit 2）都属于未支持提案，
/// 与分析扫描器 `shape_read_table_limits` 保持同一分类（LF-E002）。
fn read_table_limits(r : Reader) -> Unit raise LfError {
  let off = r.offset()
  // 与内存 limits 相同，flags 是单字节字面量而非 u32 LEB 字段。
  let flags = r.read_byte().to_int()
  if flags != 0 && flags != 1 {
    raise LfError::Unsupported(
      "unsupported table limits flags " + flags.to_string(),
      off,
    )
  }
  let _ = read_uleb32(r) // min
  if flags == 1 {
    let _ = read_uleb32(r) // max（min > max 留给类型检查器与插桩入口）
  }
}

///|
/// 读全局类型，返回值类型的原编码字节。
fn read_globaltype(
  r : Reader,
  base : Int32,
  allow_gc : Bool,
) -> Bytes raise LfError {
  let ty = read_valtype_bytes_abs(r, base, allow_gc)
  let mut_off = r.offset()
  let mutability = r.read_byte()
  if mutability.to_int() > 1 {
    raise LfError::Malformed("bad global mutability", base + mut_off)
  }
  ty
}

///|
/// 导入项的 external kind 位置出现值类型字节时，说明导入节使用了
/// shared-everything-threads 的 import groups 编码；按不支持特性拒绝。
pub fn import_kind_diagnostic(kind : Int32) -> String? {
  match kind {
    0x63
    | 0x64
    | 0x69
    | 0x6A
    | 0x6B
    | 0x6C
    | 0x6D
    | 0x6E
    | 0x6F
    | 0x70
    | 0x71
    | 0x72
    | 0x73
    | 0x74
    | 0x7B
    | 0x7C
    | 0x7D
    | 0x7E
    | 0x7F => Some("import groups (shared-everything-threads)")
    _ => None
  }
}

///|
/// 校验自定义节载荷：名称长度必须落在载荷内，名称必须是合法 UTF-8。
/// 名称之后的内容是任意字节，不解释。准入与分析扫描器共用同一规则。
fn validate_custom_section(payload : Bytes, base : Int32) -> Unit raise LfError {
  let r = Reader::new(payload)
  try read_name(r) catch {
    err => raise rebase_error(err, base)
  } noraise {
    _ => ()
  }
}

///|
/// 读一个长度前缀的名称（UTF-8 字节）。
pub fn read_name(r : Reader) -> String raise LfError {
  let n = u32_index(read_uleb32(r))
  let bytes = r.read_bytes(n)
  // 名称必须是合法 UTF-8；这里只做拒绝处理，不解释内容
  @utf8.decode(bytes) catch {
    _ => raise LfError::Malformed("invalid UTF-8 name", r.offset())
  }
}

///|
/// 函数节：每个定义函数的类型索引。
fn decode_function(payload : Bytes, out : Array[Int32]) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let mut i = 0
  while i < n {
    out.push(u32_index(read_uleb32(r)))
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed("trailing bytes in function section", r.offset())
  }
}

///|
/// 全局节：每条 raw 字节（globaltype + init expr）。
fn decode_globals(
  payload : Bytes,
  payload_abs_start : Int32,
  out : Array[Bytes],
  allow_gc : Bool,
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let mut i = 0
  while i < n {
    let start = r.offset()
    let _ = read_globaltype(r, payload_abs_start, allow_gc)
    skip_const_expr_core(r, payload_abs_start, true, allow_gc)
    out.push(payload[start:r.offset()].to_owned())
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed("trailing bytes in global section", r.offset())
  }
}

///|
/// 跳过常量表达式直到匹配的 `end`。
///
/// 表初始化与元素表达式保持严格的 fail-closed 集合：扩展常量表达式
/// （i32.add 等）仍被拒，只接受 const/global.get/ref.null/ref.func。
/// 全局初始化表达式与元素/数据段偏移走 `skip_const_expr_ext_at`，另接受
/// 0x6A..0x6C/0x7C..0x7E。
pub fn skip_const_expr(r : Reader) -> Unit raise LfError {
  skip_const_expr_abs(r, 0)
}

///|
/// 跳过常量表达式直到匹配的 `end`，错误偏移以 `base` 为模块绝对基址。
pub fn skip_const_expr_at(r : Reader, base : Int32) -> Unit raise LfError {
  skip_const_expr_abs(r, base)
}

///|
/// 跳过扩展常量表达式直到匹配的 `end`，错误偏移以 `base` 为模块绝对基址。
pub fn skip_const_expr_ext_at(r : Reader, base : Int32) -> Unit raise LfError {
  skip_const_expr_ext_abs(r, base)
}

///|
/// 跳过常量表达式，错误偏移以 `base` 为模块绝对基址。
fn skip_const_expr_abs(r : Reader, base : Int32) -> Unit raise LfError {
  skip_const_expr_core(r, base, false, false)
}

///|
/// 跳过扩展常量表达式：在常量表达式基础上接受
/// `i32.add`/`i32.sub`/`i32.mul`（0x6A..0x6C）与
/// `i64.add`/`i64.sub`/`i64.mul`（0x7C..0x7E）。这些操作码没有立即数，
/// 只影响栈；其他操作码与 `br` 仍 fail-closed。
fn skip_const_expr_ext_abs(r : Reader, base : Int32) -> Unit raise LfError {
  skip_const_expr_core(r, base, true, false)
}

///|
/// 常量表达式扫描核心。`allow_extended` 只对全局初始化与元素/数据段
/// 偏移开放 0x6A..0x6C/0x7C..0x7E；表初始化与元素表达式保持严格集合。
/// C97 固定后两个位置的边界：它们按表类型与段 reftype 只接受 `func`/
/// `extern` 引用表达式，0x6A..0x6C 只产出 i32，含算术的表达式无法通过
/// WebAssembly 类型检查（`wasm-tools` 对算术与纯 `i32.const` 报同一
/// `type mismatch`）；放宽只会扩大结构化解码面，不产生可计量模块。
/// 合法类别 `ref.func`/`ref.null`/`global.get` 已在接受集合内。
fn skip_const_expr_core(
  r : Reader,
  base : Int32,
  allow_extended : Bool,
  allow_gc_ops : Bool,
) -> Unit raise LfError {
  let mut depth = 1
  while depth > 0 {
    let off = r.offset()
    let b = r.read_byte()
    let code = b.to_int()
    match code {
      0x0B => depth = depth - 1
      0x02 | 0x03 | 0x04 =>
        raise LfError::Unsupported(
          "constant expression opcode 0x" + hex_of(code),
          base + off,
        )
      0x41 => {
        let _ = read_sleb32(r)
      }
      0x42 => {
        let _ = read_sleb64(r)
      }
      0x43 => {
        let _ = r.read_bytes(4)
      }
      0x44 => {
        let _ = r.read_bytes(8)
      }
      0x23 => {
        // global.get
        let _ = read_uleb32(r)
      }
      0xFB => {
        if !allow_gc_ops {
          raise LfError::Unsupported(
            "constant expression opcode 0xfb",
            base + off,
          )
        }
        let sub = u32_index(read_uleb32(r))
        // 常量表达式中只放行合法的 WasmGC 构造指令：struct.new、struct.new_default、
        // array.new、array.new_default、array.new_fixed 与 ref.i31。
        // array.new_data/array.new_elem 在 WasmGC 规范中不属于常量表达式。
        if sub == 0x1C {
          // ref.i31，无立即数。
        } else if sub == 0x00 ||
          sub == 0x01 ||
          sub == 0x06 ||
          sub == 0x07 ||
          sub == 0x08 {
          let _ = decode_gc_mem_op_imm(sub, r)
        } else {
          let name = match gc_opcode_name(sub) {
            Some(value) => value
            None => "unknown opcode 0xfb " + sub.to_string()
          }
          raise LfError::Unsupported(
            "constant expression GC " + name,
            base + off,
          )
        }
      }
      0xD0 =>
        if allow_gc_ops {
          let _ = read_heaptype_imm(r)
        } else {
          // ref.null：只接受 func/extern；GC 堆类型 fail-closed。
          let hoff = r.offset()
          let heap = r.read_byte()
          let h = heap.to_int()
          if h != 0x70 && h != 0x6F {
            match gc_heap_type_name(h) {
              Some(name) =>
                raise LfError::Unsupported("GC (" + name + ")", base + hoff)
              None =>
                raise LfError::Unsupported(
                  "ref.null heap type 0x" + hex_of(h),
                  base + hoff,
                )
            }
          }
        }
      0xD2 => {
        let _ = read_uleb32(r)
      }
      0x6A | 0x6B | 0x6C | 0x7C | 0x7D | 0x7E =>
        if !allow_extended {
          raise LfError::Unsupported("extended constant expression", base + off)
        }
      0x0C =>
        raise LfError::Unsupported("extended constant expression", base + off)
      _ =>
        raise LfError::Unsupported(
          "constant expression opcode 0x" + hex_of(code),
          base + off,
        )
    }
  }
}

///|
/// 校验表节：默认只接受 Core 的 func/extern 引用；`allow_gc` 时同时接受
/// 抽象 GC 引用与具体 `0x63/0x64` 引用类型。返回条目数，供多表检查使用。
fn validate_tables(
  payload : Bytes,
  base : Int32,
  allow_gc : Bool,
) -> Int32 raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let mut i = 0
  while i < n {
    let first_off = r.offset()
    let first = r.read_byte()
    if first.to_int() == 0x40 {
      // 带初始化表达式的表：0x40 0x00 <reftype> <limits> <expr>。
      // 保留字节必须是 0；初始化表达式沿用常量表达式扫描。
      let reserved_off = r.offset()
      let reserved = r.read_byte()
      if reserved.to_int() != 0 {
        raise LfError::Malformed("bad table init flag", base + reserved_off)
      }
      let _ = read_reftype_abs(r, base, allow_gc)
      try read_table_limits(r) catch {
        error => raise rebase_error(error, base)
      } noraise {
        _ => ()
      }
      skip_const_expr_core(r, base, false, allow_gc)
    } else {
      check_reftype_first(r, first, base, first_off, allow_gc)
      try read_table_limits(r) catch {
        error => raise rebase_error(error, base)
      } noraise {
        _ => ()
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
/// 读一个引用类型：默认 Core 只接受 0x70/0x6F；`allow_gc` 时接受抽象 GC
/// 引用与具体 `0x63/0x64` 引用（含堆类型立即数）。返回首字节。
fn read_reftype_abs(
  r : Reader,
  base : Int32,
  allow_gc : Bool,
) -> Byte raise LfError {
  let off = r.offset()
  let b = r.read_byte()
  check_reftype_first(r, b, base, off, allow_gc)
  b
}

///|
/// 校验并读完整一个引用类型首字节；偏移来自调用方读该字节之前的位置。
fn check_reftype_first(
  r : Reader,
  b : Byte,
  base : Int32,
  off : Int32,
  allow_gc : Bool,
) -> Unit raise LfError {
  if allow_gc {
    let v = b.to_int()
    if v == 0x63 || v == 0x64 {
      try read_heaptype_imm(r) catch {
        error => raise rebase_error(error, base)
      } noraise {
        _ => ()
      }
      return
    }
    if (v >= 0x6A && v <= 0x6E) || (v >= 0x71 && v <= 0x73) {
      return
    }
  }
  check_reftype_byte(b, base, off)
}

///|
/// 校验单个引用类型字节；偏移来自调用方读该字节之前的位置。
fn check_reftype_byte(
  b : Byte,
  base : Int32,
  off : Int32,
) -> Unit raise LfError {
  let v = b.to_int()
  if v != 0x70 && v != 0x6F {
    match gc_type_diagnostic(v) {
      Some(diagnostic) => raise LfError::Unsupported(diagnostic, base + off)
      None => raise LfError::Malformed("bad reftype 0x" + hex_of(v), base + off)
    }
  }
}

///|
/// 读元素种类字节，当前只接受 0x00（funcref）。
fn read_elemkind(r : Reader, base : Int32) -> Unit raise LfError {
  let off = r.offset()
  let kind = r.read_byte()
  if kind.to_int() != 0x00 {
    raise LfError::Malformed(
      "bad element kind 0x" + hex_of(kind.to_int()),
      base + off,
    )
  }
}

///|
/// 读一个函数索引向量。
fn read_funcidx_vec(r : Reader) -> Unit raise LfError {
  let n = u32_index(read_uleb32(r))
  let mut i = 0
  while i < n {
    let _ = u32_index(read_uleb32(r))
    i = i + 1
  }
}

///|
/// 读一个元素表达式向量；每个表达式必须是受支持的常量表达式。
/// `allow_gc` 时元素表达式接受 GC 构造指令；算术仍不在元素表达式中开放。
fn read_expr_vec(
  r : Reader,
  base : Int32,
  allow_gc : Bool,
) -> Unit raise LfError {
  let n = u32_index(read_uleb32(r))
  let mut i = 0
  while i < n {
    skip_const_expr_core(r, base, false, allow_gc)
    i = i + 1
  }
}

///|
/// 校验元素节。默认拒绝 GC 引用类型和 GC 堆类型；`allow_gc` 时元素段的
/// 引用类型与表达式接受 GC 形式。
fn validate_elements(
  payload : Bytes,
  base : Int32,
  allow_gc : Bool,
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let mut i = 0
  while i < n {
    let flags = u32_index(read_uleb32(r))
    match flags {
      0 => {
        skip_const_expr_ext_abs(r, base)
        read_funcidx_vec(r)
      }
      1 => {
        read_elemkind(r, base)
        read_funcidx_vec(r)
      }
      2 => {
        let table_idx = u32_index(read_uleb32(r))
        if table_idx != 0 {
          raise LfError::Unsupported("multiple tables", base + r.offset())
        }
        skip_const_expr_ext_abs(r, base)
        read_elemkind(r, base)
        read_funcidx_vec(r)
      }
      3 => {
        read_elemkind(r, base)
        read_funcidx_vec(r)
      }
      4 => {
        skip_const_expr_ext_abs(r, base)
        read_expr_vec(r, base, allow_gc)
      }
      5 => {
        let _ = read_reftype_abs(r, base, allow_gc)
        read_expr_vec(r, base, allow_gc)
      }
      6 => {
        let table_idx = u32_index(read_uleb32(r))
        if table_idx != 0 {
          raise LfError::Unsupported("multiple tables", base + r.offset())
        }
        skip_const_expr_ext_abs(r, base)
        let _ = read_reftype_abs(r, base, allow_gc)
        read_expr_vec(r, base, allow_gc)
      }
      7 => {
        let _ = read_reftype_abs(r, base, allow_gc)
        read_expr_vec(r, base, allow_gc)
      }
      _ =>
        raise LfError::Malformed(
          "bad element segment flags " + flags.to_string(),
          base + r.offset(),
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
/// 导出节。
fn decode_exports(
  payload : Bytes,
  payload_abs_start : Int32,
  out : Array[Export],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = try u32_index(read_uleb32(r)) catch {
    err => raise rebase_error(err, payload_abs_start)
  } noraise {
    value => value
  }
  let mut i = 0
  while i < n {
    let name = try read_name(r) catch {
      err => raise rebase_error(err, payload_abs_start)
    } noraise {
      value => value
    }
    let kind_off = r.offset()
    let kind = r.read_byte()
    // 导出种类 0x04 是 tag，属于异常处理提案；按不支持特性拒绝（LF-E002）。
    // 0x00–0x03（函数、表、内存、全局）之外的值是畸形。
    if kind.to_int() == 4 {
      raise LfError::Unsupported(
        "exception handling (tag export)",
        payload_abs_start + kind_off,
      )
    }
    if kind.to_int() < 0 || kind.to_int() > 4 {
      raise LfError::Malformed(
        "bad export kind " + kind.to_int().to_string(),
        payload_abs_start + kind_off,
      )
    }
    let index = try u32_index(read_uleb32(r)) catch {
      err => raise rebase_error(err, payload_abs_start)
    } noraise {
      value => value
    }
    out.push({ name, kind, index, })
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed(
      "trailing bytes in export section",
      payload_abs_start + r.offset(),
    )
  }
}

///|
/// 代码节。`code_payload_start` 是代码节载荷在模块中的绝对偏移，用于把指令
/// 偏移从“函数体相对”换算成“模块绝对”（D06）。
fn decode_codes(
  payload : Bytes,
  code_payload_start : Int32,
  out : Array[FuncBody],
  allow_gc_casts : Bool,
  allow_gc_types : Bool,
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let decoder = if allow_gc_types {
    InstrDecoder::new_gc_types()
  } else if allow_gc_casts {
    InstrDecoder::new_gc_casts()
  } else {
    InstrDecoder::new()
  }
  let mut i = 0
  while i < n {
    let size = u32_index(read_uleb32(r))
    if size > MAX_FUNC_BODY_BYTES {
      raise LfError::LimitExceeded("function body size")
    }
    // 函数体在模块中的绝对起点 = 载荷绝对起点 + 读取 size 后载荷内当前偏移
    let body_abs_start = code_payload_start + r.offset()
    let body = r.read_bytes(size)
    let br = Reader::new(body)
    // 局部变量
    let locals = []
    let nl = u32_index(read_uleb32(br))
    let mut local_total = 0L
    let mut j = 0
    while j < nl {
      let count = u32_index(read_uleb32(br))
      local_total = local_total + count.to_int64()
      if local_total > 100000L {
        raise LfError::LimitExceeded("function local count")
      }
      let ty = read_valtype_bytes_abs(br, body_abs_start, allow_gc_types)
      locals.push({ count, valtype: ty, })
      j = j + 1
    }
    // decode_instr 的偏移已包含局部声明，基址使用函数体起点。
    // 指令与控制结构：维护 0=block、1=if、2=else 的帧栈，与分析扫描器
    // 使用同一套配对规则，避免准入接受未闭合或多余的 end/else。
    let instrs = []
    let frames : Array[Int32] = []
    let mut closed = false
    while !br.at_end() {
      let instr = try decoder.decode_instr(br, frames.length()) catch {
        error => raise rebase_error(error, body_abs_start)
      } noraise {
        value => value
      }
      let absolute = Instr::{
        opcode: instr.opcode,
        name: instr.name,
        imm: instr.imm,
        offset: body_abs_start + instr.offset,
      }
      // 分支标签深度：函数体自身构成隐含标签，因此允许的最大深度是
      // 当前帧数；超出按畸形拒绝，偏移指向指令首字节（与分析扫描器一致）。
      if absolute.opcode == 0x0C ||
        absolute.opcode == 0x0D ||
        absolute.opcode == 0xD5 ||
        absolute.opcode == 0xD6 {
        match absolute.imm {
          Imm::Idx(label) =>
            if label > frames.length() {
              raise LfError::Malformed(
                "control label index out of bounds",
                absolute.offset,
              )
            }
          _ => ()
        }
      } else if absolute.opcode == 0xFB18 || absolute.opcode == 0xFB19 {
        match absolute.imm {
          Imm::BrOnCast(_, label, _, _) =>
            if label > frames.length() {
              raise LfError::Malformed(
                "control label index out of bounds",
                absolute.offset,
              )
            }
          _ => ()
        }
      } else if absolute.opcode == 0x0E {
        match absolute.imm {
          Imm::BrTable(targets, default) => {
            let mut ok = default <= frames.length()
            for target in targets {
              if target > frames.length() {
                ok = false
              }
            }
            if !ok {
              raise LfError::Malformed(
                "control label index out of bounds",
                absolute.offset,
              )
            }
          }
          _ => ()
        }
      }
      if absolute.opcode == 0x02 ||
        absolute.opcode == 0x03 ||
        absolute.opcode == 0x04 {
        frames.push(if absolute.opcode == 0x04 { 1 } else { 0 })
        if frames.length() > 1000 {
          raise LfError::LimitExceeded("control nesting depth")
        }
      } else if absolute.opcode == 0x05 {
        if frames.length() == 0 || frames[frames.length() - 1] != 1 {
          raise LfError::Malformed("else outside if", absolute.offset)
        }
        frames[frames.length() - 1] = 2
      } else if absolute.opcode == 0x0B {
        if frames.length() > 0 {
          let _ = frames.pop()
        } else {
          if !br.at_end() {
            raise LfError::Malformed(
              "trailing bytes after function end",
              body_abs_start + br.offset(),
            )
          }
          closed = true
        }
      }
      instrs.push(absolute)
    }
    if !closed {
      raise LfError::Malformed(
        "function body does not end with end", body_abs_start,
      )
    }
    out.push({ locals, instrs, })
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed("trailing bytes in code section", r.offset())
  }
}

///|
/// 自定义节：节名 + 剩余载荷。
fn decode_custom(payload : Bytes, out : Array[Custom]) -> Unit raise LfError {
  let r = Reader::new(payload)
  let name = read_name(r)
  let rest = payload[r.offset():].to_owned()
  out.push({ name, payload: rest, })
}

///|
/// 校验 Phase B 指令立即数中的类型索引：类型索引空间以类型节的实际
/// 条数（含 rec group 展开）为上界。字段索引与数据/元素索引不在此处
/// 展开，分别由结构分析与外部 Validator 覆盖。
fn validate_gc_instruction_indices(
  types : Array[Bytes],
  codes : Array[FuncBody],
) -> Unit raise LfError {
  let total = type_index_count(types)
  for body in codes {
    for ins in body.instrs {
      let opcode = ins.opcode
      if opcode >= 0xFB00 && opcode <= 0xFB13 {
        match ins.imm {
          Imm::Idx(ty) =>
            if ty >= total {
              raise LfError::Malformed("type index out of range", ins.offset)
            }
          Imm::Idx2(a, b) => {
            if a >= total {
              raise LfError::Malformed("type index out of range", ins.offset)
            }
            if opcode == 0xFB11 && b >= total {
              raise LfError::Malformed("type index out of range", ins.offset)
            }
          }
          _ => ()
        }
      } else if opcode >= 0xFB14 && opcode <= 0xFB17 {
        match ins.imm {
          Imm::HeapType(ty) =>
            if ty >= 0 && ty >= total {
              raise LfError::Malformed(
                "heap type index out of range",
                ins.offset,
              )
            }
          _ => ()
        }
      } else if opcode == 0xFB18 || opcode == 0xFB19 {
        match ins.imm {
          Imm::BrOnCast(_, _, src, dst) => {
            if src >= 0 && src >= total {
              raise LfError::Malformed(
                "heap type index out of range",
                ins.offset,
              )
            }
            if dst >= 0 && dst >= total {
              raise LfError::Malformed(
                "heap type index out of range",
                ins.offset,
              )
            }
          }
          _ => ()
        }
      } else if opcode == 0xD0 {
        match ins.imm {
          Imm::HeapType(ty) =>
            if ty >= 0 && ty >= total {
              raise LfError::Malformed(
                "heap type index out of range",
                ins.offset,
              )
            }
          _ => ()
        }
      }
    }
  }
}
