///|
/// 指令解码。把函数体字节流解码为 `Array[Instr]`。
///
/// fail-closed（FR-02、LFS-1 §4.10）：SIMD、原子、GC、异常处理、多内存、
/// memory64、扩展常量表达式一律拒绝，抛 LF-E002 并带特性名与字节偏移。
pub struct InstrDecoder {
  index : OpIndex
  /// Phase C：允许 `ref.test` / `ref.test null` / `ref.cast` / `ref.cast null`
  /// 且堆类型操作数只接受 `func` / `extern`。默认关闭，保持 Phase A 的
  /// 全量 GC 拒绝。
  gc_casts : Bool
  /// Phase B（`gc-restricted-2`）：解码 GC 类型引用、抽象/具体堆类型与
  /// `0xFB 0x00`–`0x13` 的 array/struct 指令。默认关闭。
  gc_types : Bool
}

///|
/// 新建解码器。
pub fn InstrDecoder::new() -> InstrDecoder {
  { index: OpIndex::new(), gc_casts: false, gc_types: false, }
}

///|
/// 新建允许 Core 堆类型 `ref.test` / `ref.cast` 子集的解码器。
pub fn InstrDecoder::new_gc_casts() -> InstrDecoder {
  { index: OpIndex::new(), gc_casts: true, gc_types: false, }
}

///|
/// 新建 Phase B 解码器：GC 类型引用、堆类型与 array/struct 指令。
pub fn InstrDecoder::new_gc_types() -> InstrDecoder {
  { index: OpIndex::new(), gc_casts: true, gc_types: true, }
}

///|
/// 解码一条指令。
///
/// `depth` 是当前控制嵌套深度，用于 NFR-07 的 1000 层上限。
pub fn InstrDecoder::decode_instr(
  self : InstrDecoder,
  r : Reader,
  depth : Int32,
) -> Instr raise LfError {
  if depth > 1000 {
    raise LfError::LimitExceeded("control nesting depth")
  }
  let offset = r.offset()
  let b = r.read_byte()
  let code = b.to_int()
  // GC 前缀：读出子操作码。Phase C 的 `gc-restricted-1` 只放行四条
  // 转换指令，且堆类型操作数只接受单字节的 `func` / `extern`；其余
  // 子操作码与堆类型仍用 Profile 目录里的规范助记符拒绝。
  if code == 0xFB {
    let sub = u32_index(read_uleb32(r))
    if self.gc_types && sub >= 0x00 && sub <= 0x13 {
      let (name, imm) = decode_gc_mem_op_imm(sub, r)
      return { opcode: 0xFB00 + sub, name, imm, offset, }
    }
    if self.gc_types && sub >= 0x14 && sub <= 0x17 {
      let (name, imm) = decode_gc_mem_op_imm(sub, r)
      return { opcode: 0xFB00 + sub, name, imm, offset, }
    }
    if self.gc_types && sub >= 0x18 && sub <= 0x1E {
      let (name, imm) = decode_gc_mem_op_imm(sub, r)
      return { opcode: 0xFB00 + sub, name, imm, offset, }
    }
    if self.gc_casts && sub >= 0x14 && sub <= 0x17 {
      let heap = r.read_byte()
      if heap == b'\x70' || heap == b'\x6f' {
        let name = match sub {
          0x14 => "ref.test"
          0x15 => "ref.test null"
          0x16 => "ref.cast"
          _ => "ref.cast null"
        }
        return { opcode: 0xFB00 + sub, name, imm: Imm::RefType(heap), offset, }
      }
      let reason = match gc_heap_type_name(heap.to_int()) {
        Some(name) => "GC (" + name + ")"
        None => "GC (heap type operand is not func or extern)"
      }
      raise LfError::Unsupported(reason, offset)
    }
    let name = match gc_opcode_name(sub) {
      Some(name) => name
      None => "unknown opcode 0xfb " + sub.to_string()
    }
    raise LfError::Unsupported("GC " + name, offset)
  }
  // 其他被拒前缀
  match classify_prefix(b) {
    Some(feature) => raise LfError::Unsupported(feature, offset)
    None => ()
  }
  // 0xFC 前缀
  if code == 0xFC {
    let sub = u32_index(read_uleb32(r))
    let opcode = 0xFC00 + sub
    let info = match self.index.get(opcode) {
      Some(i) => i
      None =>
        raise LfError::Unsupported(
          "unknown opcode 0xfc " + sub.to_string(),
          offset,
        )
    }
    let imm = decode_imm(info, r, self.gc_types)
    return { opcode, name: info.name, imm, offset, }
  }
  let info = match self.index.get(code) {
    Some(i) => i
    None =>
      raise LfError::Unsupported("unknown opcode 0x" + hex_of(code), offset)
  }
  let imm = decode_imm(info, r, self.gc_types)
  { opcode: code, name: info.name, imm, offset, }
}

///|
/// 读块类型。`0x40` 为空块，Core 值类型返回单字节形式；v128 与 GC 值
/// 类型按不支持特性拒绝（`LF-E002`）；其余字节按 s33 解码，负数与超出
/// 可寻址范围的索引按畸形拒绝（`LF-E001`）。
///
/// `gc_types` 为真时接受类型化引用作为块类型（多字节，按原编码保存）。
fn decode_blocktype(r : Reader, gc_types : Bool) -> Imm raise LfError {
  let off = r.offset()
  let b = r.read_byte()
  let v = b.to_int()
  if v == 0x40 ||
    v == 0x7F ||
    v == 0x7E ||
    v == 0x7D ||
    v == 0x7C ||
    v == 0x70 ||
    v == 0x6F {
    return Imm::BlockType(b)
  }
  if v == 0x7B {
    raise LfError::Unsupported("SIMD v128 value type", off)
  }
  if gc_types && (v == 0x63 || v == 0x64) {
    let _ = read_heaptype_imm(r)
    return Imm::BlockTypeBytes(r.slice(off, r.offset()))
  }
  if gc_types && ((v >= 0x6A && v <= 0x6E) || (v >= 0x71 && v <= 0x73)) {
    // 抽象 GC 引用类型的单字节块类型（anyref/eqref/i31ref/structref/
    // arrayref/nullref/nullexternref/nullfuncref），按原字节保存。
    return Imm::BlockType(b)
  }
  match gc_type_diagnostic(v) {
    Some(diagnostic) => raise LfError::Unsupported(diagnostic, off)
    None => Imm::BlockTypeIdx(read_blocktype_index(r, v, off))
  }
}

///|
/// 读一个值类型的原编码字节，`gc_types` 为真时接受抽象 GC 引用与
/// `0x63/0x64 <heaptype>` 具体引用。
fn read_valtype_bytes_gc(r : Reader, gc_types : Bool) -> Bytes raise LfError {
  let off = r.offset()
  let b = r.read_byte()
  let v = b.to_int()
  if v == 0x7B {
    raise LfError::Unsupported("SIMD v128 value type", off)
  }
  if v == 0x7F || v == 0x7E || v == 0x7D || v == 0x7C || v == 0x70 || v == 0x6F {
    return r.slice(off, r.offset())
  }
  if gc_types && (v == 0x63 || v == 0x64) {
    let _ = read_heaptype_imm(r)
    return r.slice(off, r.offset())
  }
  if gc_types && ((v >= 0x6A && v <= 0x6E) || (v >= 0x71 && v <= 0x73)) {
    return r.slice(off, r.offset())
  }
  match gc_type_diagnostic(v) {
    Some(diagnostic) => raise LfError::Unsupported(diagnostic, off)
    None => raise LfError::Malformed("unknown value type 0x" + hex_of(v), off)
  }
}

///|
/// 读一个堆类型立即数。正值是类型索引，负值是抽象堆类型字节的相反数
/// （例如 `0x70` 记为 `-0x70`）。单字节抽象形式与多字节 s33 索引都接受。
pub fn read_heaptype_imm(r : Reader) -> Int32 raise LfError {
  let off = r.offset()
  let first = r.read_byte()
  let v = first.to_int()
  if v >= 0x40 && v < 0x80 {
    if v == 0x69 || v == 0x74 {
      let diag = match gc_heap_type_name(v) {
        Some(name) => "exception handling (" + name + ")"
        None => "exception handling"
      }
      raise LfError::Unsupported(diag, off)
    }
    if v == 0x70 || v == 0x6F || gc_heap_type_name(v) != None {
      return -v
    }
    raise LfError::Malformed("unknown heap type 0x" + hex_of(v), off)
  }
  read_blocktype_index(r, v, off)
}

///|
/// `0xFB 0x00`–`0x17` 的立即数：typeidx、typeidx+fieldidx、typeidx+u32、
/// typeidx+索引或 heap type。返回规范助记符与立即数。
pub fn decode_gc_mem_op_imm(
  sub : Int32,
  r : Reader,
) -> (String, Imm) raise LfError {
  let name = match gc_opcode_name(sub) {
    Some(value) => value
    None =>
      raise LfError::Unsupported(
        "GC unknown opcode 0xfb " + sub.to_string(),
        r.offset(),
      )
  }
  let imm = match sub {
    0x00 | 0x01 | 0x06 | 0x07 | 0x0B | 0x0C | 0x0D | 0x0E | 0x10 =>
      Imm::Idx(u32_index(read_uleb32(r)))
    0x02 | 0x03 | 0x04 | 0x05 => {
      let ty = u32_index(read_uleb32(r))
      let field = u32_index(read_uleb32(r))
      Imm::Idx2(ty, field)
    }
    0x08 => {
      let ty = u32_index(read_uleb32(r))
      let count = u32_index(read_uleb32(r))
      Imm::Idx2(ty, count)
    }
    0x09 | 0x0A | 0x11 | 0x12 | 0x13 => {
      let a = u32_index(read_uleb32(r))
      let b = u32_index(read_uleb32(r))
      Imm::Idx2(a, b)
    }
    0x0F => Imm::None
    0x14 | 0x15 | 0x16 | 0x17 => Imm::HeapType(read_heaptype_imm(r))
    0x18 | 0x19 => {
      let flags_off = r.offset()
      let flags = r.read_byte().to_int()
      if flags > 0x03 {
        raise LfError::Malformed("invalid br_on_cast flags", flags_off)
      }
      let label = u32_index(read_uleb32(r))
      let source = read_heaptype_imm(r)
      let target = read_heaptype_imm(r)
      Imm::BrOnCast(flags, label, source, target)
    }
    0x1A | 0x1B | 0x1C | 0x1D | 0x1E => Imm::None
    _ => Imm::None
  }
  (name, imm)
}

///|
/// 从首字节之后继续读正数 s33 类型索引；最多 5 字节，负数与溢出拒绝。
pub fn read_blocktype_index(
  r : Reader,
  first : Int32,
  off : Int32,
) -> Int32 raise LfError {
  let mut value : Int64 = (first & 0x7F).to_int64()
  let mut last = first
  let mut count = 1
  let mut shift = 7
  while (last & 0x80) != 0 {
    if count >= 5 {
      raise LfError::Malformed("block type LEB too long", off)
    }
    let b = r.read_byte().to_int()
    last = b
    count = count + 1
    if count == 5 {
      let payload = b & 0x7F
      if (payload & 0x70) != 0 {
        raise LfError::Malformed("block type index overflow", off)
      }
      value = value | ((payload & 0x0F).to_int64() << 28)
    } else {
      value = value | ((b & 0x7F).to_int64() << shift)
      shift = shift + 7
    }
  }
  if count < 5 && (last & 0x40) != 0 {
    raise LfError::Malformed("negative block type index", off)
  }
  if value > 2147483647L {
    raise LfError::Malformed("block type index exceeds addressable range", off)
  }
  value.to_int()
}

///|
/// 按 `OpInfo` 的立即数种类读取立即数。
fn decode_imm(info : OpInfo, r : Reader, gc_types : Bool) -> Imm raise LfError {
  match info.imm {
    ImmKind::None => Imm::None
    ImmKind::BlockType => decode_blocktype(r, gc_types)
    ImmKind::Idx => Imm::Idx(u32_index(read_uleb32(r)))
    ImmKind::Idx2 => {
      let a = u32_index(read_uleb32(r))
      let b = u32_index(read_uleb32(r))
      Imm::Idx2(a, b)
    }
    ImmKind::BrTable => {
      let n = u32_index(read_uleb32(r))
      if n > 65536 {
        raise LfError::LimitExceeded("br_table target count")
      }
      let targets = []
      let mut i = 0
      while i < n {
        targets.push(u32_index(read_uleb32(r)))
        i = i + 1
      }
      let default = u32_index(read_uleb32(r))
      Imm::BrTable(targets, default)
    }
    ImmKind::I32 => Imm::I32(read_sleb32(r))
    ImmKind::I64 => Imm::I64(read_sleb64(r))
    ImmKind::F32 => {
      let raw = r.read_u32_le()
      Imm::F32Bits(raw.reinterpret_as_int())
    }
    ImmKind::F64 => Imm::F64Bits(r.read_i64_le())
    ImmKind::MemArg => {
      // align/offset 是任意 u32，不是索引；offset=0xFFFFFFFF 在官方套件
      // 的 address 测试里是合法编码。
      let align = u32_bits(read_uleb32(r))
      let offset = u32_bits(read_uleb32(r))
      Imm::MemArg(align, offset)
    }
    ImmKind::MemIdx => {
      // memory.size / memory.grow：一个内存索引。保留原值以便逐字节还原。
      let idx = u32_index(read_uleb32(r))
      if idx != 0 {
        raise LfError::Unsupported("multi-memory", r.offset())
      }
      Imm::U32(idx)
    }
    ImmKind::MemFill => {
      // memory.fill：一个内存索引（保留原值以便逐字节还原）。
      let idx = u32_index(read_uleb32(r))
      if idx != 0 {
        raise LfError::Unsupported("multi-memory", r.offset())
      }
      Imm::U32(idx)
    }
    ImmKind::Mem2 => {
      // memory.copy：两个内存索引（源、目标）。保留原值以便逐字节还原。
      let a = u32_index(read_uleb32(r))
      let b = u32_index(read_uleb32(r))
      if a != 0 || b != 0 {
        raise LfError::Unsupported("multi-memory", r.offset())
      }
      Imm::Idx2(a, b)
    }
    ImmKind::DataIdx => {
      // memory.init：数据段索引 + 内存索引。两者都保留。
      let data = u32_index(read_uleb32(r))
      let mem = u32_index(read_uleb32(r))
      if mem != 0 {
        raise LfError::Unsupported("multi-memory", r.offset())
      }
      Imm::Idx2(data, mem)
    }
    ImmKind::Table2 => {
      let a = u32_index(read_uleb32(r))
      let b = u32_index(read_uleb32(r))
      Imm::Idx2(a, b)
    }
    ImmKind::ElemIdx => {
      let elem = u32_index(read_uleb32(r))
      let table = u32_index(read_uleb32(r))
      Imm::Idx2(elem, table)
    }
    ImmKind::Special =>
      match info.opcode {
        0x11 => {
          // call_indirect：类型索引 + 表索引
          let ty = u32_index(read_uleb32(r))
          let table = u32_index(read_uleb32(r))
          Imm::CallIndirect(ty, table)
        }
        0x13 => {
          // return_call_indirect：类型索引 + 表索引
          let ty = u32_index(read_uleb32(r))
          let table = u32_index(read_uleb32(r))
          Imm::CallIndirect(ty, table)
        }
        0xD0 => {
          // ref.null：Core 只接受 func/extern 抽象堆类型；Phase B 的
          // `gc-restricted-2` 另接受全部抽象堆类型与具体类型索引。
          if gc_types {
            return Imm::HeapType(read_heaptype_imm(r))
          }
          let hoff = r.offset()
          let heap = r.read_byte()
          let h = heap.to_int()
          if h != 0x70 && h != 0x6F {
            match gc_heap_type_name(h) {
              Some(name) =>
                raise LfError::Unsupported("GC (" + name + ")", hoff)
              None =>
                raise LfError::Unsupported(
                  "ref.null heap type 0x" + hex_of(h),
                  hoff,
                )
            }
          }
          Imm::RefType(heap)
        }
        _ => Imm::None
      }
    ImmKind::SelectT => {
      // select：vec(valtype)。规范要求类型向量恰好一个元素；0 个或多个
      // 结果类型是畸形。GC 模式下 valtype 可以是多字节具体引用或抽象 GC
      // 引用，整段原编码保存以便无损往返。
      let arity_off = r.offset()
      if gc_types {
        let n = u32_index(read_uleb32(r))
        if n != 1 {
          raise LfError::Malformed("select result arity must be 1", arity_off)
        }
        let mut i = 0
        while i < n {
          let _ = read_valtype_bytes_gc(r, gc_types)
          i = i + 1
        }
        Imm::SelectTypeBytes(r.slice(arity_off, r.offset()))
      } else {
        let n = u32_index(read_uleb32(r))
        if n != 1 {
          raise LfError::Malformed("select result arity must be 1", arity_off)
        }
        let types = []
        let mut i = 0
        while i < n {
          types.push(read_valtype(r))
          i = i + 1
        }
        Imm::ValTypes(types)
      }
    }
  }
}
