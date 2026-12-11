///|
/// 指令编码。把 `Instr` 重新编码为字节。
///
/// 编码必须与解码严格互逆：LFS-1 §4.8 的 V3 擦除等价依赖这一点。
pub fn encode_instr(instr : Instr) -> Bytes {
  let out = []
  if instr.opcode >= 0xFB00 && instr.opcode < 0xFC00 {
    // 0xFB 前缀：Phase C 的 GC 转换子集使用 `opcode = 0xFB00 + 子操作码`
    out.push(b'\xfb')
    let sub = instr.opcode - 0xFB00
    let sub_bytes = encode_uleb32(sub.reinterpret_as_uint())
    for b in sub_bytes.to_array() {
      out.push(b)
    }
  } else if instr.opcode >= 0xFC00 {
    // 0xFC 前缀：子操作码用 uleb32
    out.push(b'\xfc')
    let sub = instr.opcode - 0xFC00
    let sub_bytes = encode_uleb32(sub.reinterpret_as_uint())
    for b in sub_bytes.to_array() {
      out.push(b)
    }
  } else {
    out.push(instr.opcode.to_byte())
  }
  match instr.imm {
    Imm::None => ()
    Imm::U32(v) => push_uleb(out, v)
    Imm::BlockType(b) => out.push(b)
    Imm::BlockTypeBytes(bytes) => {
      for b in bytes.to_array() {
        out.push(b)
      }
    }
    Imm::BlockTypeIdx(i) => {
      for b in encode_sleb32(i).to_array() {
        out.push(b)
      }
    }
    Imm::Idx(i) => push_uleb(out, i)
    Imm::Idx2(a, b) => {
      push_uleb(out, a)
      push_uleb(out, b)
    }
    Imm::BrTable(targets, default) => {
      push_uleb(out, targets.length())
      for t in targets {
        push_uleb(out, t)
      }
      push_uleb(out, default)
    }
    Imm::I32(v) => {
      for b in encode_sleb32(v).to_array() {
        out.push(b)
      }
    }
    Imm::I64(v) => {
      for b in encode_sleb64(v).to_array() {
        out.push(b)
      }
    }
    Imm::F32Bits(v) => {
      let u = v.reinterpret_as_uint()
      out.push((u & 0xFFU).to_byte())
      out.push(((u >> 8) & 0xFFU).to_byte())
      out.push(((u >> 16) & 0xFFU).to_byte())
      out.push(((u >> 24) & 0xFFU).to_byte())
    }
    Imm::F64Bits(v) => {
      let u = v.reinterpret_as_uint64()
      out.push((u & 0xFFUL).to_byte())
      out.push(((u >> 8) & 0xFFUL).to_byte())
      out.push(((u >> 16) & 0xFFUL).to_byte())
      out.push(((u >> 24) & 0xFFUL).to_byte())
      out.push(((u >> 32) & 0xFFUL).to_byte())
      out.push(((u >> 40) & 0xFFUL).to_byte())
      out.push(((u >> 48) & 0xFFUL).to_byte())
      out.push(((u >> 56) & 0xFFUL).to_byte())
    }
    Imm::MemArg(align, offset) => {
      push_uleb(out, align)
      push_uleb(out, offset)
    }
    Imm::CallIndirect(ty, table) => {
      push_uleb(out, ty)
      push_uleb(out, table)
    }
    Imm::RefType(b) => out.push(b)
    Imm::HeapType(v) => push_heaptype_imm(out, v)
    Imm::ValTypes(types) => {
      push_uleb(out, types.length())
      for t in types {
        out.push(t)
      }
    }
    Imm::SelectTypeBytes(bytes) => {
      for b in bytes.to_array() {
        out.push(b)
      }
    }
    Imm::BrOnCast(flags, label, source, target) => {
      out.push(flags.to_byte())
      push_uleb(out, label)
      push_heaptype_imm(out, source)
      push_heaptype_imm(out, target)
    }
  }
  Bytes::from_array(out)
}

///|
/// 向字节数组追加一个 uleb32。
fn push_uleb(out : Array[Byte], v : Int) -> Unit {
  for b in encode_uleb32(v.reinterpret_as_uint()).to_array() {
    out.push(b)
  }
}

///|
/// 追加堆类型立即数：负值是抽象堆类型的单字节形式，正值是 s33 索引。
fn push_heaptype_imm(out : Array[Byte], v : Int) -> Unit {
  if v < 0 {
    out.push((-v).to_byte())
  } else {
    for b in encode_sleb32(v).to_array() {
      out.push(b)
    }
  }
}
