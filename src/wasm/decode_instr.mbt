///|
/// 指令解码。把函数体字节流解码为 `Array[Instr]`。
///
/// fail-closed（FR-02、LFS-1 §4.10）：SIMD、原子、GC、异常处理、多内存、
/// memory64、扩展常量表达式一律拒绝，抛 LF-E002 并带特性名与字节偏移。
pub struct InstrDecoder {
  index : OpIndex
}

///|
/// 新建解码器。
pub fn InstrDecoder::new() -> InstrDecoder {
  { index: OpIndex::new() }
}

///|
/// 解码一条指令。
///
/// `depth` 是当前控制嵌套深度，用于 NFR-07 的 1000 层上限。
pub fn InstrDecoder::decode_instr(
  self : InstrDecoder,
  r : Reader,
  depth : Int,
) -> Instr raise LfError {
  if depth > 1000 {
    raise LfError::LimitExceeded("control nesting depth")
  }
  let offset = r.offset()
  let b = r.read_byte()
  let code = b.to_int()
  // 被拒前缀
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
      None => raise LfError::Unsupported("unknown opcode 0xfc " + sub.to_string(), offset)
    }
    let imm = decode_imm(info, r)
    return { opcode, name: info.name, imm, offset }
  }
  let info = match self.index.get(code) {
    Some(i) => i
    None => raise LfError::Unsupported("unknown opcode 0x" + hex_of(code), offset)
  }
  let imm = decode_imm(info, r)
  { opcode: code, name: info.name, imm, offset }
}

///|
/// 按 `OpInfo` 的立即数种类读取立即数。
fn decode_imm(
  info : OpInfo,
  r : Reader,
) -> Imm raise LfError {
  match info.imm {
    ImmKind::None => Imm::None
    ImmKind::BlockType => Imm::BlockType(r.read_byte())
    ImmKind::Idx => Imm::Idx(u32_index(read_uleb32(r)))
    ImmKind::Idx2 => {
      let a = u32_index(read_uleb32(r))
      let b = u32_index(read_uleb32(r))
      Imm::Idx2(a, b)
    }
    ImmKind::BrTable => {
      let n = u32_index(read_uleb32(r))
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
    ImmKind::Special => {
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
        0xD0 => Imm::RefType(r.read_byte())
        _ => Imm::None
      }
    }
    ImmKind::SelectT => {
      // select：vec(valtype)，每个 valtype 一个字节（本项目支持的 valtype 都是单字节）
      let n = u32_index(read_uleb32(r))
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
