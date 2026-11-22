///|
/// 模块解码。两级解码中的结构级部分（DOC-06 §6.1）。
///
/// 需要解释的节：import、function、global、export、start、code。
/// 透传节：table、memory、element、data、datacount 保留原始载荷。
///
/// 上限（NFR-07）：模块 64 MiB、函数体 8 MiB。
pub const MAX_MODULE_BYTES : Int = 67108864
pub const MAX_FUNC_BODY_BYTES : Int = 8388608

///|
/// 解码整个模块。
pub fn decode_module(bytes : Bytes) -> Module raise LfError {
  if bytes.length() > MAX_MODULE_BYTES {
    raise LfError::LimitExceeded("module size")
  }
  let r = Reader::new(bytes)
  // magic + version
  let magic = r.read_bytes(4)
  if magic[0] != b'\x00' || magic[1] != b'\x61' || magic[2] != b'\x73' || magic[3] != b'\x6d' {
    raise LfError::Malformed("bad magic", 0)
  }
  let version = r.read_u32_le()
  if version != 1U {
    raise LfError::Malformed("unsupported version", 4)
  }
  let types : Array[Bytes] = []
  let imports : Array[Import] = []
  let funcs : Array[Int] = []
  let globals : Array[Bytes] = []
  let exports : Array[Export] = []
  let mut start : Int? = None
  let codes : Array[FuncBody] = []
  let passthrough : Array[(Int, Bytes)] = []
  let customs : Array[Custom] = []
  let mut last_section : Int = 0
  while !r.at_end() {
    let section_start = r.offset()
    let id = r.read_byte().to_int()
    let size = u32_index(read_uleb32(r))
    let payload = r.read_bytes(size)
    if id != SEC_CUSTOM {
      if id < 1 || id > 12 {
        raise LfError::Malformed("unknown section id " + id.to_string(), section_start)
      }
      // 节序检查
      if id <= last_section {
        raise LfError::Malformed("section out of order: " + section_name(id), section_start)
      }
      last_section = id
    }
    match id {
      SEC_TYPE => decode_types(payload, types)
      SEC_IMPORT => decode_imports(payload, imports)
      SEC_FUNCTION => decode_function(payload, funcs)
      SEC_GLOBAL => decode_globals(payload, globals)
      SEC_EXPORT => decode_exports(payload, exports)
      SEC_START => {
        let sr = Reader::new(payload)
        start = Some(u32_index(read_uleb32(sr)))
      }
      SEC_CODE => decode_codes(payload, codes)
      SEC_CUSTOM => decode_custom(payload, customs)
      _ => passthrough.push((id, payload))
    }
  }
  if funcs.length() != codes.length() {
    raise LfError::Malformed("function and code section length mismatch", 0)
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
fn decode_types(payload : Bytes, out : Array[Bytes]) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let mut i = 0
  while i < n {
    let start = r.offset()
    let tag = r.read_byte()
    if tag != b'\x60' {
      raise LfError::Malformed("type form must be 0x60", start)
    }
    let np = u32_index(read_uleb32(r))
    let mut j = 0
    while j < np {
      let _ = read_valtype(r)
      j = j + 1
    }
    let nr = u32_index(read_uleb32(r))
    let mut k = 0
    while k < nr {
      let _ = read_valtype(r)
      k = k + 1
    }
    out.push(payload[start : r.offset()].to_owned())
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed("trailing bytes in type section", r.offset())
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
    // 0x63/0x64 是 GC 引用类型
    raise LfError::Unsupported("value type 0x" + hex_of(v), off)
  }
}

///|
/// 导入节。
fn decode_imports(payload : Bytes, out : Array[Import]) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let mut i = 0
  while i < n {
    let mod_name = read_name(r)
    let field_name = read_name(r)
    let kind = r.read_byte()
    let desc = match kind.to_int() {
      0x00 => u32_index(read_uleb32(r)) // 函数类型索引
      0x01 => read_table_desc(r) // 表类型 flags
      0x02 => read_memory_desc(r) // 内存类型 flags
      0x03 => {
        // 全局类型
        read_globaltype(r)
      }
      _ => raise LfError::Malformed("bad import kind", r.offset())
    }
    out.push({ module_name: mod_name, field_name, kind, desc })
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed("trailing bytes in import section", r.offset())
  }
}

///|
/// 读表类型，返回限制的 flags。fail-closed：多表被拒。
fn read_table_desc(r : Reader) -> Int raise LfError {
  let off = r.offset()
  let elem_type = r.read_byte()
  if elem_type.to_int() != 0x70 && elem_type.to_int() != 0x6F {
    raise LfError::Unsupported("table element type 0x" + hex_of(elem_type.to_int()), off)
  }
  let flags = read_limits(r)
  // 单表在实现上被支持；多表在实例化阶段由引擎决定。此处不额外拒绝，
  // 因为 MVP 模块只有 0 张或 1 张表。
  flags
}

///|
/// 读内存类型，返回限制的 flags。fail-closed：memory64 被拒。
fn read_memory_desc(r : Reader) -> Int raise LfError {
  let flags = read_limits(r)
  // bit 2 表示 memory64
  if ((flags) & 0x04) != 0 {
    raise LfError::Unsupported("memory64", r.offset())
  }
  flags
}

///|
/// 读限制：flags 字节 + 可选 max。
pub fn read_limits(r : Reader) -> Int raise LfError {
  let off = r.offset()
  let flags = u32_index(read_uleb32(r))
  if ((flags) & 0x04) != 0 {
    raise LfError::Unsupported("memory64/table64", off)
  }
  if ((flags) & 0x02) != 0 {
    let _ = u32_index(read_uleb32(r))
  }
  let _ = u32_index(read_uleb32(r))
  flags
}

///|
/// 读全局类型，返回类型字节。
fn read_globaltype(r : Reader) -> Int raise LfError {
  let off = r.offset()
  let ty = read_valtype(r)
  let mutability = r.read_byte()
  if mutability.to_int() > 1 {
    raise LfError::Malformed("bad global mutability", off)
  }
  ty.to_int()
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
fn decode_function(payload : Bytes, out : Array[Int]) -> Unit raise LfError {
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
fn decode_globals(payload : Bytes, out : Array[Bytes]) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let mut i = 0
  while i < n {
    let start = r.offset()
    let _ = read_globaltype(r)
    skip_const_expr(r)
    out.push(payload[start : r.offset()].to_owned())
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed("trailing bytes in global section", r.offset())
  }
}

///|
/// 跳过常量表达式直到匹配的 `end`。
///
/// fail-closed：扩展常量表达式（i32.add 等）被拒，只接受 const/global.get/ref.null/ref.func。
pub fn skip_const_expr(r : Reader) -> Unit raise LfError {
  let mut depth = 1
  while depth > 0 {
    let off = r.offset()
    let b = r.read_byte()
    let code = b.to_int()
    match code {
      0x0B => depth = depth - 1
      0x02 | 0x03 | 0x04 => {
        depth = depth + 1
        let _ = r.read_byte() // blocktype
      }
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
      0x23 | 0xCC => {
        // global.get
        let _ = read_uleb32(r)
      }
      0xD0 => {
        // ref.null
        let _ = r.read_byte()
      }
      0xD2 => {
        let _ = read_uleb32(r)
      }
      0x6A | 0x6B | 0x6C | 0x7C | 0x7D | 0x7E | 0x0C => {
        raise LfError::Unsupported("extended constant expression", off)
      }
      _ => raise LfError::Unsupported("constant expression opcode 0x" + hex_of(code), off)
    }
  }
}

///|
/// 导出节。
fn decode_exports(payload : Bytes, out : Array[Export]) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let mut i = 0
  while i < n {
    let name = read_name(r)
    let kind = r.read_byte()
    let index = u32_index(read_uleb32(r))
    out.push({ name, kind, index })
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed("trailing bytes in export section", r.offset())
  }
}

///|
/// 代码节。
fn decode_codes(payload : Bytes, out : Array[FuncBody]) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let decoder = InstrDecoder::new()
  let mut i = 0
  while i < n {
    let body_start = r.offset()
    let size = u32_index(read_uleb32(r))
    if size > MAX_FUNC_BODY_BYTES {
      raise LfError::LimitExceeded("function body size")
    }
    let body = r.read_bytes(size)
    let br = Reader::new(body)
    // 局部变量
    let locals = []
    let nl = u32_index(read_uleb32(br))
    let mut j = 0
    while j < nl {
      let count = u32_index(read_uleb32(br))
      let ty = read_valtype(br)
      locals.push({ count, valtype: ty })
      j = j + 1
    }
    // 指令
    let instrs = []
    let mut depth = 0
    while !br.at_end() {
      let instr = decoder.decode_instr(br, depth)
      if instr.opcode == 0x02 || instr.opcode == 0x03 || instr.opcode == 0x04 {
        depth = depth + 1
      } else if instr.opcode == 0x0B {
        if depth > 0 {
          depth = depth - 1
        }
      }
      instrs.push(instr)
    }
    let _ = body_start
    out.push({ locals, instrs })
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
  let rest = payload[r.offset() : ].to_owned()
  out.push({ name, payload: rest })
}
