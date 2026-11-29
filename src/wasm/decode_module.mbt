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
  if version == 0x0001000dU {
    raise LfError::Unsupported("component model", 4)
  }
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
  let mut last_rank : Int = 0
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
        raise LfError::Unsupported("exception handling (tag section)", section_start)
      }
      if id < 1 || id > 12 {
        raise LfError::Malformed("unknown section id " + id.to_string(), section_start)
      }
      // 节序检查：用规范物理秩比较（数据计数节在元素与代码之间，D05）
      let rank = section_rank(id)
      if rank <= last_rank {
        raise LfError::Malformed("section out of order: " + section_name(id), section_start)
      }
      last_rank = rank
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
      SEC_CODE => decode_codes(payload, payload_abs_start, codes)
      SEC_CUSTOM => decode_custom(payload, customs)
      SEC_TABLE => {
        // fail-closed：多表未支持。
        let n = count_entries(payload, "table")
        if n > 1 {
          raise LfError::Unsupported("multiple tables", section_start)
        }
        passthrough.push((id, payload))
      }
      SEC_MEMORY => {
        // fail-closed：多内存未支持（MVP 只有一张内存，指令层用内存索引 0）。
        let n = count_entries(payload, "memory")
        if n > 1 {
          raise LfError::Unsupported("multi-memory", section_start)
        }
        passthrough.push((id, payload))
      }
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
      // GC 的 rec group 以 0x4E 起头；这是不支持特性（LF-E002），不是畸形（D09）。
      if tag.to_int() == 0x4E {
        raise LfError::Unsupported("GC (rec group)", start)
      }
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
/// 读一个节的向量长度（首字节起 u32 LEB），用于表/内存节的条目数检查。
fn count_entries(payload : Bytes, what : String) -> Int raise LfError {
  if payload.length() == 0 {
    raise LfError::Malformed("empty " + what + " section", 0)
  }
  let r = Reader::new(payload)
  u32_index(read_uleb32(r))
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
/// 导入节。描述符按原始字节保存，读写原样往返（D01/D02/D13）。
fn decode_imports(payload : Bytes, out : Array[Import]) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let mut i = 0
  while i < n {
    let mod_name = read_name(r)
    let field_name = read_name(r)
    let kind = r.read_byte()
    let desc_start = r.offset()
    match kind.to_int() {
      0x00 => {
        // 函数类型索引
        let _ = u32_index(read_uleb32(r))
      }
      0x01 => {
        // 表类型：elemtype + limits；elemtype 必须是受支持的引用类型
        let elem_off = r.offset()
        let elem_type = r.read_byte()
        if elem_type.to_int() != 0x70 && elem_type.to_int() != 0x6F {
          raise LfError::Unsupported("table element type 0x" + hex_of(elem_type.to_int()), elem_off)
        }
        let _ = read_limits(r)
      }
      0x02 => {
        // 内存类型：limits；memory64 被拒
        let _ = read_memory_desc(r)
      }
      0x03 => {
        // 全局类型：valtype + mutability
        let _ = read_valtype(r)
        let mut_off = r.offset()
        let mutability = r.read_byte()
        if mutability.to_int() > 1 {
          raise LfError::Malformed("bad global mutability", mut_off)
        }
      }
      _ => {
        // kind 0x04 是异常处理的 tag 导入；列为不支持特性（LF-E002），
        // 而不是畸形（LF-E001）（D09）。
        if kind.to_int() == 0x04 {
          raise LfError::Unsupported("exception handling (tag import)", r.offset())
        }
        raise LfError::Malformed("bad import kind", r.offset())
      }
    }
    let desc = payload[desc_start : r.offset()].to_owned()
    out.push({ module_name: mod_name, field_name, kind, desc })
    i = i + 1
  }
  if !r.at_end() {
    raise LfError::Malformed("trailing bytes in import section", r.offset())
  }
}

///|
/// 读内存类型，校验 memory64。限制本身由 `read_limits` 读入。
fn read_memory_desc(r : Reader) -> Unit raise LfError {
  let _ = read_limits(r)
}

///|
/// 读限制：flags（u32 LEB）+ 可选 max。
///
/// 按 Wasm 规范，flags bit 0 表示“有 max”，bit 1 是 threads 的 shared 标记，
/// bit 2 是 64 位（memory64/table64，本项目 fail-closed）。只有 bit 0 置位时才读
/// max，其余情况不再无条件多读一个值（D01）。
pub fn read_limits(r : Reader) -> Unit raise LfError {
  let off = r.offset()
  let flags = u32_index(read_uleb32(r))
  if (flags & 0x04) != 0 {
    raise LfError::Unsupported("memory64/table64", off)
  }
  let _ = u32_index(read_uleb32(r)) // min
  if (flags & 0x01) != 0 {
    let _ = u32_index(read_uleb32(r)) // max
  }
}

///|
/// 读全局类型，返回类型字节。
fn read_globaltype(r : Reader) -> Int raise LfError {
  let ty = read_valtype(r)
  let mut_off = r.offset()
  let mutability = r.read_byte()
  if mutability.to_int() > 1 {
    raise LfError::Malformed("bad global mutability", mut_off)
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
/// 代码节。`code_payload_start` 是代码节载荷在模块中的绝对偏移，用于把指令
/// 偏移从“函数体相对”换算成“模块绝对”（D06）。
fn decode_codes(
  payload : Bytes,
  code_payload_start : Int,
  out : Array[FuncBody],
) -> Unit raise LfError {
  let r = Reader::new(payload)
  let n = u32_index(read_uleb32(r))
  let decoder = InstrDecoder::new()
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
    let mut j = 0
    while j < nl {
      let count = u32_index(read_uleb32(br))
      let ty = read_valtype(br)
      locals.push({ count, valtype: ty })
      j = j + 1
    }
    // 指令偏移：函数体绝对起点 + 函数体内偏移（含局部声明后的偏移）
    let instr_base = body_abs_start + br.offset()
    // 指令
    let instrs = []
    let mut depth = 0
    while !br.at_end() {
      let instr = decoder.decode_instr(br, depth)
      let absolute = Instr::{
        opcode: instr.opcode,
        name: instr.name,
        imm: instr.imm,
        offset: instr_base + instr.offset,
      }
      if absolute.opcode == 0x02 || absolute.opcode == 0x03 || absolute.opcode == 0x04 {
        depth = depth + 1
      } else if absolute.opcode == 0x0B {
        if depth > 0 {
          depth = depth - 1
        }
      }
      instrs.push(absolute)
    }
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
