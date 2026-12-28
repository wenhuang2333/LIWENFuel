///|
/// 独立第二 Wasm 解码器（Proof 检查用）。
///
/// 它按公开的 Core Module 二进制格式读取完整的结构：类型、导入、函数、
/// 表/内存/元素/数据计数/数据透传、全局、导出、起始、代码和自定义节。
/// 它有自己的 LEB128、指令长度与立即数解码，不调用
/// `@wasm.decode_module`、`@wasm.Reader` 或 `@wasm.OpIndex`。
///
/// Bound 检查器直接用第二解码结果构造分析输入。Coverage 检查器把第二
/// 解码结果与共享解码器逐节比较；任何不一致都返回 `unknown-format`。
/// Coverage 的第二扫描、擦除摘要和擦除结构比对也消费第二构造的模块，
/// 共享解码结果只用于这一步交叉核对和证书节提取。

///|
priv suberror SecondDecodeError {
  SecondDecode(String)
}

///|
priv struct SecondReader {
  bytes : Bytes
  mut pos : Int32
}

///|
fn SecondReader::new(bytes : Bytes) -> SecondReader {
  { bytes, pos: 0, }
}

///|
fn SecondReader::at_end(self : SecondReader) -> Bool {
  self.pos >= self.bytes.length()
}

///|
fn SecondReader::remaining(self : SecondReader) -> Int32 {
  self.bytes.length() - self.pos
}

///|
fn SecondReader::skip_bytes(
  self : SecondReader,
  n : Int32,
) -> Unit raise SecondDecodeError {
  if n < 0 || n > self.remaining() {
    raise SecondDecodeError::SecondDecode("truncated immediate")
  }
  self.pos = self.pos + n
}

///|
fn SecondReader::take_byte(self : SecondReader) -> Byte raise SecondDecodeError {
  if self.pos >= self.bytes.length() {
    raise SecondDecodeError::SecondDecode("unexpected end of input")
  }
  let b = self.bytes[self.pos]
  self.pos = self.pos + 1
  b
}

///|
/// 读 u32 LEB128，返回 0..=0xFFFFFFFF 的值（用 Int64 承载）。
fn SecondReader::take_u32(self : SecondReader) -> Int64 raise SecondDecodeError {
  let mut result : Int64 = 0L
  let mut shift = 0
  let mut count = 0
  while true {
    let b = self.take_byte()
    let low = (b.to_int() & 0x7F).to_int64()
    result = result | (low << shift)
    count = count + 1
    if (b.to_int() & 0x80) == 0 {
      if shift == 28 && (b.to_int() & 0xF0) != 0 {
        raise SecondDecodeError::SecondDecode("u32 LEB128 exceeds 32 bits")
      }
      return result
    }
    if count >= 5 {
      raise SecondDecodeError::SecondDecode("u32 LEB128 is too long")
    }
    shift = shift + 7
  }
  result
}

///|
fn SecondReader::take_index(
  self : SecondReader,
) -> Int32 raise SecondDecodeError {
  let v = self.take_u32()
  if v > 2147483647L {
    raise SecondDecodeError::SecondDecode("index exceeds the addressable range")
  }
  v.to_int()
}

///|
/// 读有符号 LEB128，最多 `max_bytes` 字节；返回未截断的 Int64 值。
fn SecondReader::take_sleb(
  self : SecondReader,
  max_bytes : Int32,
) -> Int64 raise SecondDecodeError {
  let mut result : Int64 = 0L
  let mut shift = 0
  let mut count = 0
  while true {
    let b = self.take_byte()
    let raw = b.to_int()
    let low = (raw & 0x7F).to_int64()
    result = result | (low << shift)
    shift = shift + 7
    count = count + 1
    if (raw & 0x80) == 0 {
      if shift < 64 && (raw & 0x40) != 0 {
        result = result | (-1L << shift)
      }
      return result
    }
    if count >= max_bytes {
      raise SecondDecodeError::SecondDecode("signed LEB128 is too long")
    }
  }
  result
}

///|
fn SecondReader::take_fixed_u32(
  self : SecondReader,
) -> Int32 raise SecondDecodeError {
  if self.remaining() < 4 {
    raise SecondDecodeError::SecondDecode("truncated 4-byte immediate")
  }
  let b0 = self.take_byte().to_int64()
  let b1 = self.take_byte().to_int64()
  let b2 = self.take_byte().to_int64()
  let b3 = self.take_byte().to_int64()
  ((b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)) & 0xFFFFFFFFL).to_int()
}

///|
fn SecondReader::take_fixed_u64(
  self : SecondReader,
) -> Int64 raise SecondDecodeError {
  if self.remaining() < 8 {
    raise SecondDecodeError::SecondDecode("truncated 8-byte immediate")
  }
  let mut result : Int64 = 0L
  let mut shift = 0
  let mut i = 0
  while i < 8 {
    result = result | (self.take_byte().to_int64() << shift)
    shift = shift + 8
    i = i + 1
  }
  result
}

///|
fn SecondReader::take_name(
  self : SecondReader,
) -> String raise SecondDecodeError {
  let n = self.take_index()
  if n > self.remaining() {
    raise SecondDecodeError::SecondDecode("truncated name")
  }
  let start = self.pos
  self.pos = self.pos + n
  @utf8.decode(self.bytes[start:self.pos].to_owned()) catch {
    _ => raise SecondDecodeError::SecondDecode("invalid UTF-8 name")
  }
}

///|
priv enum SecondImmKind {
  NoImm
  BlockTypeKind
  IndexKind
  TwoIndexKind
  BrTableKind
  I32Kind
  I64Kind
  F32Kind
  F64Kind
  MemArgKind
  SelectTKind
  RefTypeKind
}

///|
priv enum SecondImm {
  NoValue
  BlockType(Byte)
  BlockTypeIdx(Int32)
  IndexValue(Int32)
  TwoIndexValue(Int32, Int32)
  BrTableValue(Array[Int32], Int32)
  I32Value(Int32)
  I64Value(Int64)
  F32Value(Int32)
  F64Value(Int64)
  MemArgValue(Int32, Int32)
  RefValue(Byte)
  TypesValue(Array[Byte])
}

///|
priv struct SecondDecodedLocal {
  count : Int32
  valtype : Bytes
}

///|
priv struct SecondDecodedInstr {
  offset : Int32
  opcode : Int32
  imm : SecondImm
}

///|
priv struct SecondDecodedCode {
  locals : Array[SecondDecodedLocal]
  instrs : Array[SecondDecodedInstr]
}

///|
priv struct SecondDecodedExport {
  name : String
  kind : Int32
  index : Int32
}

///|
priv struct SecondDecodedModule {
  types : Array[Bytes]
  imports : Array[@wasm.Import]
  funcs : Array[Int32]
  globals : Array[Bytes]
  exports : Array[SecondDecodedExport]
  start : Int32?
  codes : Array[SecondDecodedCode]
  passthrough : Array[(Int32, Bytes)]
  customs : Array[@wasm.Custom]
  imported_funcs : Int32
}

///|
fn second_valtype_ok(v : Int32) -> Bool {
  v == 0x7F || v == 0x7E || v == 0x7D || v == 0x7C || v == 0x70 || v == 0x6F
}

///|
fn SecondReader::take_valtype(
  self : SecondReader,
) -> Byte raise SecondDecodeError {
  let b = self.take_byte()
  let v = b.to_int()
  if v == 0x7B {
    raise SecondDecodeError::SecondDecode("SIMD v128 value type")
  }
  if !second_valtype_ok(v) {
    raise SecondDecodeError::SecondDecode(
      "unsupported value type 0x" + v.to_string(),
    )
  }
  b
}

///|
fn second_imm_kind(opcode : Int32) -> SecondImmKind raise SecondDecodeError {
  match opcode {
    0x00 | 0x01 | 0x05 | 0x0B | 0x0F | 0x1A | 0x1B => NoImm
    0x02 | 0x03 | 0x04 => BlockTypeKind
    0x0C | 0x0D | 0x10 | 0x12 | 0x14 | 0x15 => IndexKind
    0x20 | 0x21 | 0x22 | 0x23 | 0x24 | 0x25 | 0x26 => IndexKind
    0x0E => BrTableKind
    0x11 | 0x13 => TwoIndexKind
    0x1C => SelectTKind
    0x28 | 0x29 | 0x2A | 0x2B | 0x2C | 0x2D | 0x2E | 0x2F => MemArgKind
    0x30 | 0x31 | 0x32 | 0x33 | 0x34 | 0x35 | 0x36 | 0x37 => MemArgKind
    0x38 | 0x39 | 0x3A | 0x3B | 0x3C | 0x3D | 0x3E => MemArgKind
    0x3F | 0x40 => IndexKind
    0x41 => I32Kind
    0x42 => I64Kind
    0x43 => F32Kind
    0x44 => F64Kind
    0x45..<=0xC4 => NoImm
    0xD0 => RefTypeKind
    0xD1 | 0xD3 | 0xD4 => NoImm
    0xD2 | 0xD5 | 0xD6 => IndexKind
    0xFC00..<=0xFC07 => NoImm
    0xFC08 | 0xFC0A | 0xFC0C | 0xFC0E => TwoIndexKind
    0xFC09 | 0xFC0B | 0xFC0D | 0xFC0F | 0xFC10 | 0xFC11 => IndexKind
    _ =>
      raise SecondDecodeError::SecondDecode(
        "unsupported opcode 0x" + opcode.to_string(),
      )
  }
}

///|
/// 读块类型：单字节空块/值类型，或正数 s33 类型索引。
fn second_take_blocktype(r : SecondReader) -> SecondImm raise SecondDecodeError {
  let first = r.take_byte().to_int()
  if first == 0x40 ||
    first == 0x7F ||
    first == 0x7E ||
    first == 0x7D ||
    first == 0x7C ||
    first == 0x7B ||
    first == 0x70 ||
    first == 0x6F {
    return BlockType(first.to_byte())
  }
  let mut value : Int64 = (first & 0x7F).to_int64()
  let mut last = first
  let mut count = 1
  let mut shift = 7
  while (last & 0x80) != 0 {
    if count >= 5 {
      raise SecondDecodeError::SecondDecode("block type LEB too long")
    }
    let b = r.take_byte().to_int()
    last = b
    count = count + 1
    if count == 5 {
      let payload = b & 0x7F
      if (payload & 0x70) != 0 {
        raise SecondDecodeError::SecondDecode("block type index overflow")
      }
      value = value | ((payload & 0x0F).to_int64() << 28)
    } else {
      value = value | ((b & 0x7F).to_int64() << shift)
      shift = shift + 7
    }
  }
  if count < 5 && (last & 0x40) != 0 {
    raise SecondDecodeError::SecondDecode("negative block type index")
  }
  if value > 2147483647L {
    raise SecondDecodeError::SecondDecode(
      "block type index exceeds addressable range",
    )
  }
  BlockTypeIdx(value.to_int())
}

///|
fn second_take_imm(
  opcode : Int32,
  r : SecondReader,
) -> SecondImm raise SecondDecodeError {
  match second_imm_kind(opcode) {
    NoImm => NoValue
    BlockTypeKind => second_take_blocktype(r)
    IndexKind => IndexValue(r.take_index())
    TwoIndexKind => {
      let a = r.take_index()
      let b = r.take_index()
      TwoIndexValue(a, b)
    }
    BrTableKind => {
      let n = r.take_index()
      if n > r.remaining() {
        raise SecondDecodeError::SecondDecode(
          "br_table target count exceeds input",
        )
      }
      let targets : Array[Int32] = []
      let mut i = 0
      while i < n {
        targets.push(r.take_index())
        i = i + 1
      }
      let default = r.take_index()
      BrTableValue(targets, default)
    }
    I32Kind => {
      let v = r.take_sleb(5)
      if v < -2147483648L || v > 2147483647L {
        raise SecondDecodeError::SecondDecode("i32 immediate is out of range")
      }
      I32Value(v.to_int())
    }
    I64Kind => I64Value(r.take_sleb(10))
    F32Kind => F32Value(r.take_fixed_u32())
    F64Kind => F64Value(r.take_fixed_u64())
    MemArgKind => {
      let align = (r.take_u32() & 0xFFFFFFFFL).to_int()
      let offset = (r.take_u32() & 0xFFFFFFFFL).to_int()
      MemArgValue(align, offset)
    }
    SelectTKind => {
      let n = r.take_index()
      if n != 1 {
        raise SecondDecodeError::SecondDecode("select result arity must be 1")
      }
      if n > r.remaining() {
        raise SecondDecodeError::SecondDecode("select type count exceeds input")
      }
      let types : Array[Byte] = []
      let mut i = 0
      while i < n {
        types.push(r.take_valtype())
        i = i + 1
      }
      TypesValue(types)
    }
    RefTypeKind => RefValue(r.take_byte())
  }
}

///|
fn second_decode_body(
  body : Bytes,
  body_abs_start : Int32,
) -> SecondDecodedCode raise SecondDecodeError {
  let r = SecondReader::new(body)
  let nl = r.take_index()
  let locals : Array[SecondDecodedLocal] = []
  let mut local_total = 0
  let mut i = 0
  while i < nl {
    let count = r.take_index()
    if count > 100000 - local_total {
      raise SecondDecodeError::SecondDecode("too many locals in function body")
    }
    local_total = local_total + count
    let valtype = r.take_valtype()
    locals.push({ count, valtype: Bytes::from_array([valtype]), })
    i = i + 1
  }
  let instrs : Array[SecondDecodedInstr] = []
  let frames : Array[Int32] = []
  let mut closed = false
  while !r.at_end() {
    let offset = body_abs_start + r.pos
    let b = r.take_byte()
    let code = b.to_int()
    let opcode = if code == 0xFC {
      let sub = r.take_index()
      if sub > 0x11 {
        raise SecondDecodeError::SecondDecode("unsupported 0xFC subopcode")
      }
      0xFC00 + sub
    } else {
      if code == 0xFB ||
        code == 0xFD ||
        code == 0xFE ||
        (code >= 0x06 && code <= 0x0A) {
        raise SecondDecodeError::SecondDecode(
          "unsupported instruction prefix 0x" + code.to_string(),
        )
      }
      code
    }
    let imm = second_take_imm(opcode, r)
    if opcode == 0x0C || opcode == 0x0D || opcode == 0xD5 || opcode == 0xD6 {
      match imm {
        IndexValue(label) =>
          if label > frames.length() {
            raise SecondDecodeError::SecondDecode(
              "control label index out of bounds",
            )
          }
        _ => ()
      }
    } else if opcode == 0x0E {
      match imm {
        BrTableValue(targets, default) => {
          let mut ok = default <= frames.length()
          for target in targets {
            if target > frames.length() {
              ok = false
            }
          }
          if !ok {
            raise SecondDecodeError::SecondDecode(
              "control label index out of bounds",
            )
          }
        }
        _ => ()
      }
    }
    if opcode == 0x02 || opcode == 0x03 || opcode == 0x04 {
      frames.push(if opcode == 0x04 { 1 } else { 0 })
      if frames.length() > 1000 {
        raise SecondDecodeError::SecondDecode("control nesting depth")
      }
    } else if opcode == 0x05 {
      if frames.length() == 0 || frames[frames.length() - 1] != 1 {
        raise SecondDecodeError::SecondDecode("else outside if")
      }
      frames[frames.length() - 1] = 2
    } else if opcode == 0x0B {
      if frames.length() > 0 {
        let _ = frames.pop()
      } else {
        if !r.at_end() {
          raise SecondDecodeError::SecondDecode(
            "trailing bytes after function end",
          )
        }
        closed = true
      }
    }
    instrs.push({ offset, opcode, imm, })
  }
  if !closed {
    raise SecondDecodeError::SecondDecode("function body does not end with end")
  }
  { locals, instrs, }
}

///|
fn second_decode_types(
  payload : Bytes,
  out : Array[Bytes],
) -> Unit raise SecondDecodeError {
  let r = SecondReader::new(payload)
  let n = r.take_index()
  let mut i = 0
  while i < n {
    let start = r.pos
    let tag = r.take_byte()
    if tag.to_int() != 0x60 {
      raise SecondDecodeError::SecondDecode("type form must be 0x60")
    }
    let np = r.take_index()
    let mut j = 0
    while j < np {
      let _ = r.take_valtype()
      j = j + 1
    }
    let nr = r.take_index()
    let mut k = 0
    while k < nr {
      let _ = r.take_valtype()
      k = k + 1
    }
    out.push(payload[start:r.pos].to_owned())
    i = i + 1
  }
  if !r.at_end() {
    raise SecondDecodeError::SecondDecode("trailing bytes in type section")
  }
}

///|
fn second_skip_limits(r : SecondReader) -> Unit raise SecondDecodeError {
  // limits flags 是单字节字面量，不是 u32 LEB 字段。
  let flags = r.take_byte().to_int()
  if (flags & 0x04) != 0 {
    raise SecondDecodeError::SecondDecode("memory64/table64 limits")
  }
  let _ = r.take_index()
  if (flags & 0x01) != 0 {
    let _ = r.take_index()
  }
}

///|
fn second_skip_table_limits(r : SecondReader) -> Unit raise SecondDecodeError {
  // 表只接受 flags 0/1；shared 表与 64 位表都属于未支持提案。
  let flags = r.take_byte().to_int()
  if flags != 0 && flags != 1 {
    raise SecondDecodeError::SecondDecode(
      "unsupported table limits flags " + flags.to_string(),
    )
  }
  let _ = r.take_index()
  if flags == 1 {
    let _ = r.take_index()
  }
}

///|
fn second_decode_imports(
  payload : Bytes,
) -> Array[@wasm.Import] raise SecondDecodeError {
  let r = SecondReader::new(payload)
  let n = r.take_index()
  let out : Array[@wasm.Import] = []
  let mut i = 0
  while i < n {
    let module_name = r.take_name()
    let field_name = r.take_name()
    let kind = r.take_byte()
    let desc_start = r.pos
    if kind.to_int() == 0x00 {
      let _ = r.take_index()
    } else if kind.to_int() == 0x01 {
      let _ = r.take_valtype()
      second_skip_table_limits(r)
    } else if kind.to_int() == 0x02 {
      second_skip_limits(r)
    } else if kind.to_int() == 0x03 {
      let _ = r.take_valtype()
      let mutability = r.take_byte().to_int()
      if mutability > 1 {
        raise SecondDecodeError::SecondDecode("bad global mutability")
      }
    } else if kind.to_int() == 0x04 {
      raise SecondDecodeError::SecondDecode("exception handling tag import")
    } else {
      match @wasm.import_kind_diagnostic(kind.to_int()) {
        Some(feature) => raise SecondDecodeError::SecondDecode(feature)
        None => raise SecondDecodeError::SecondDecode("bad import kind")
      }
    }
    out.push({
      module_name,
      field_name,
      kind,
      desc: payload[desc_start:r.pos].to_owned(),
    })
    i = i + 1
  }
  if !r.at_end() {
    raise SecondDecodeError::SecondDecode("trailing bytes in import section")
  }
  out
}

///|
fn second_skip_const_expr(r : SecondReader) -> Unit raise SecondDecodeError {
  while true {
    let b = r.take_byte().to_int()
    if b == 0x0B {
      return
    } else if b == 0x41 {
      let _ = r.take_sleb(5)
    } else if b == 0x42 {
      let _ = r.take_sleb(10)
    } else if b == 0x43 {
      r.skip_bytes(4)
    } else if b == 0x44 {
      r.skip_bytes(8)
    } else if b == 0x23 {
      let _ = r.take_index()
    } else if b == 0xD0 {
      let _ = r.take_byte()
    } else if b == 0xD2 {
      let _ = r.take_index()
    } else if b == 0x6A ||
      b == 0x6B ||
      b == 0x6C ||
      b == 0x7C ||
      b == 0x7D ||
      b == 0x7E {
      // 扩展常量表达式：全局初始化接受 add/sub/mul，无立即数。
    } else if b == 0x0C {
      raise SecondDecodeError::SecondDecode("extended constant expression")
    } else {
      raise SecondDecodeError::SecondDecode(
        "unsupported constant expression opcode 0x" + b.to_string(),
      )
    }
  }
}

///|
fn second_decode_globals(
  payload : Bytes,
) -> Array[Bytes] raise SecondDecodeError {
  let r = SecondReader::new(payload)
  let n = r.take_index()
  let out : Array[Bytes] = []
  let mut i = 0
  while i < n {
    let start = r.pos
    let _ = r.take_valtype()
    let mutability = r.take_byte().to_int()
    if mutability > 1 {
      raise SecondDecodeError::SecondDecode("bad global mutability")
    }
    second_skip_const_expr(r)
    out.push(payload[start:r.pos].to_owned())
    i = i + 1
  }
  if !r.at_end() {
    raise SecondDecodeError::SecondDecode("trailing bytes in global section")
  }
  out
}

///|
fn second_decode_custom(
  payload : Bytes,
) -> @wasm.Custom raise SecondDecodeError {
  let r = SecondReader::new(payload)
  let name = r.take_name()
  { name, payload: payload[r.pos:].to_owned(), }
}

///|
fn second_decode_functions(
  payload : Bytes,
) -> Array[Int32] raise SecondDecodeError {
  let r = SecondReader::new(payload)
  let n = r.take_index()
  let out : Array[Int32] = []
  let mut i = 0
  while i < n {
    out.push(r.take_index())
    i = i + 1
  }
  if !r.at_end() {
    raise SecondDecodeError::SecondDecode("trailing bytes in function section")
  }
  out
}

///|
fn second_decode_exports(
  payload : Bytes,
) -> Array[SecondDecodedExport] raise SecondDecodeError {
  let r = SecondReader::new(payload)
  let n = r.take_index()
  let out : Array[SecondDecodedExport] = []
  let mut i = 0
  while i < n {
    let name = r.take_name()
    let kind = r.take_byte().to_int()
    let index = r.take_index()
    out.push({ name, kind, index, })
    i = i + 1
  }
  if !r.at_end() {
    raise SecondDecodeError::SecondDecode("trailing bytes in export section")
  }
  out
}

///|
fn second_decode_codes(
  payload : Bytes,
  payload_abs_start : Int32,
) -> Array[SecondDecodedCode] raise SecondDecodeError {
  let r = SecondReader::new(payload)
  let n = r.take_index()
  let out : Array[SecondDecodedCode] = []
  let mut i = 0
  while i < n {
    let size = r.take_index()
    if size > r.remaining() {
      raise SecondDecodeError::SecondDecode(
        "function body exceeds the code section",
      )
    }
    let body_start = r.pos
    let body_abs_start = payload_abs_start + body_start
    let body = payload[body_start:body_start + size].to_owned()
    r.pos = r.pos + size
    out.push(second_decode_body(body, body_abs_start))
    i = i + 1
  }
  if !r.at_end() {
    raise SecondDecodeError::SecondDecode("trailing bytes in code section")
  }
  out
}

///|
fn second_fixed_u32_le(r : SecondReader) -> Int32 raise SecondDecodeError {
  if r.remaining() < 4 {
    raise SecondDecodeError::SecondDecode("truncated header")
  }
  let b0 = r.take_byte().to_int64()
  let b1 = r.take_byte().to_int64()
  let b2 = r.take_byte().to_int64()
  let b3 = r.take_byte().to_int64()
  (b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)).to_int()
}

///|
/// 读表/内存节的项目计数；空节按畸形拒绝。
fn second_section_count(payload : Bytes) -> Int32 raise SecondDecodeError {
  if payload.length() == 0 {
    raise SecondDecodeError::SecondDecode("empty section")
  }
  let r = SecondReader::new(payload)
  r.take_index()
}

///|
/// 统计第二解码器中指定 external kind 的导入项数量（表 0x01、内存 0x02）。
fn second_import_kind_count(
  imports : Array[@wasm.Import],
  kind : Byte,
) -> Int32 {
  let mut n = 0
  for imp in imports {
    if imp.kind == kind {
      n = n + 1
    }
  }
  n
}

///|
/// 独立解码一个 Core Module。
fn second_decode_module(
  bytes : Bytes,
) -> SecondDecodedModule raise SecondDecodeError {
  let r = SecondReader::new(bytes)
  if r.remaining() < 8 {
    raise SecondDecodeError::SecondDecode("module is shorter than its header")
  }
  let magic0 = r.take_byte()
  let magic1 = r.take_byte()
  let magic2 = r.take_byte()
  let magic3 = r.take_byte()
  if magic0 != b'\x00' ||
    magic1 != b'\x61' ||
    magic2 != b'\x73' ||
    magic3 != b'\x6d' {
    raise SecondDecodeError::SecondDecode("bad magic")
  }
  let version = second_fixed_u32_le(r)
  if version != 1 {
    raise SecondDecodeError::SecondDecode("unsupported version")
  }
  let types : Array[Bytes] = []
  let imports : Array[@wasm.Import] = []
  let funcs : Array[Int32] = []
  let globals : Array[Bytes] = []
  let exports : Array[SecondDecodedExport] = []
  let mut start : Int32? = None
  let codes : Array[SecondDecodedCode] = []
  let passthrough : Array[(Int32, Bytes)] = []
  let customs : Array[@wasm.Custom] = []
  let mut last_rank = 0
  while !r.at_end() {
    let id = r.take_byte().to_int()
    let size = r.take_u32()
    if size > 67108864L || size > r.remaining().to_int64() {
      raise SecondDecodeError::SecondDecode("section size exceeds the module")
    }
    let n = size.to_int()
    let payload_start = r.pos
    let payload = bytes[payload_start:payload_start + n].to_owned()
    if id != 0 {
      if id == 13 {
        raise SecondDecodeError::SecondDecode("exception handling tag section")
      }
      if id < 1 || id > 12 {
        raise SecondDecodeError::SecondDecode("unknown section id")
      }
      // 数据计数节物理位置在元素节之后、代码节之前，秩取 19。
      let rank = if id == 12 { 19 } else { id * 2 }
      if rank <= last_rank {
        raise SecondDecodeError::SecondDecode("section out of order")
      }
      last_rank = rank
    }
    match id {
      0 => customs.push(second_decode_custom(payload))
      1 => second_decode_types(payload, types)
      2 => {
        for imp in second_decode_imports(payload) {
          imports.push(imp)
        }
        // 导入表/导入内存计入索引空间总数，两张导入已超出 Profile 上限。
        if second_import_kind_count(imports, 0x01) > 1 {
          raise SecondDecodeError::SecondDecode("multiple tables")
        }
        if second_import_kind_count(imports, 0x02) > 1 {
          raise SecondDecodeError::SecondDecode("multi-memory")
        }
      }
      3 =>
        for x in second_decode_functions(payload) {
          funcs.push(x)
        }
      4 => {
        if second_import_kind_count(imports, 0x01) +
          second_section_count(payload) >
          1 {
          raise SecondDecodeError::SecondDecode("multiple tables")
        }
        passthrough.push((id, payload))
      }
      5 => {
        if second_import_kind_count(imports, 0x02) +
          second_section_count(payload) >
          1 {
          raise SecondDecodeError::SecondDecode("multi-memory")
        }
        passthrough.push((id, payload))
      }
      6 =>
        for x in second_decode_globals(payload) {
          globals.push(x)
        }
      7 =>
        for x in second_decode_exports(payload) {
          exports.push(x)
        }
      8 => {
        let sr = SecondReader::new(payload)
        start = Some(sr.take_index())
        if !sr.at_end() {
          raise SecondDecodeError::SecondDecode(
            "trailing bytes in start section",
          )
        }
      }
      9 | 11 | 12 => passthrough.push((id, payload))
      10 =>
        for x in second_decode_codes(payload, payload_start) {
          codes.push(x)
        }
      _ => ()
    }
    r.pos = payload_start + n
  }
  if funcs.length() != codes.length() {
    raise SecondDecodeError::SecondDecode("function and code lengths differ")
  }
  let mut imported_funcs = 0
  for imp in imports {
    if imp.kind == b'\x00' {
      imported_funcs = imported_funcs + 1
    }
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
    imported_funcs,
  }
}

///|
fn second_imm_to_wasm(opcode : Int32, imm : SecondImm) -> @wasm.Imm {
  match imm {
    NoValue => @wasm.Imm::None
    BlockType(b) => @wasm.Imm::BlockType(b)
    BlockTypeIdx(i) => @wasm.Imm::BlockTypeIdx(i)
    IndexValue(i) =>
      if opcode == 0x3F || opcode == 0x40 {
        @wasm.Imm::U32(i)
      } else {
        @wasm.Imm::Idx(i)
      }
    TwoIndexValue(a, b) =>
      if opcode == 0x11 || opcode == 0x13 {
        @wasm.Imm::CallIndirect(a, b)
      } else {
        @wasm.Imm::Idx2(a, b)
      }
    BrTableValue(targets, default) => @wasm.Imm::BrTable(targets, default)
    I32Value(v) => @wasm.Imm::I32(v)
    I64Value(v) => @wasm.Imm::I64(v)
    F32Value(v) => @wasm.Imm::F32Bits(v)
    F64Value(v) => @wasm.Imm::F64Bits(v)
    MemArgValue(align, offset) => @wasm.Imm::MemArg(align, offset)
    RefValue(b) => @wasm.Imm::RefType(b)
    TypesValue(types) => @wasm.Imm::ValTypes(types)
  }
}

///|
/// 用第二解码结果构造分析器需要的模块视图。
///
/// 检查器不调用 `@wasm.decode_module`；它只使用这里的第二解码结果。
/// 类型、导入、函数、全局、导出、起始、代码、透传和自定义节都按第二
/// 解码器读出的原始内容重建，Coverage 的第二扫描与擦除比对可直接消费。
fn second_module_from_bytes(
  bytes : Bytes,
) -> @wasm.Module raise SecondDecodeError {
  let d = second_decode_module(bytes)
  let exports : Array[@wasm.Export] = []
  for e in d.exports {
    exports.push({ name: e.name, kind: e.kind.to_byte(), index: e.index, })
  }
  let codes : Array[@wasm.FuncBody] = []
  for c in d.codes {
    let locals : Array[@wasm.LocalDecl] = []
    for l in c.locals {
      locals.push({ count: l.count, valtype: l.valtype, })
    }
    let instrs : Array[@wasm.Instr] = []
    for ins in c.instrs {
      instrs.push({
        opcode: ins.opcode,
        name: "",
        imm: second_imm_to_wasm(ins.opcode, ins.imm),
        offset: ins.offset,
      })
    }
    codes.push({ locals, instrs, })
  }
  {
    types: d.types,
    imports: d.imports,
    funcs: d.funcs,
    globals: d.globals,
    exports,
    start: d.start,
    codes,
    passthrough: d.passthrough,
    customs: d.customs,
  }
}

///|
fn second_bytes_equal(a : Bytes, b : Bytes) -> Bool {
  if a.length() != b.length() {
    return false
  }
  let mut i = 0
  while i < a.length() {
    if a[i] != b[i] {
      return false
    }
    i = i + 1
  }
  true
}

///|
fn second_int_array_equal(a : Array[Int32], b : Array[Int32]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  let mut i = 0
  while i < a.length() {
    if a[i] != b[i] {
      return false
    }
    i = i + 1
  }
  true
}

///|
fn second_byte_array_equal(a : Array[Byte], b : Array[Byte]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  let mut i = 0
  while i < a.length() {
    if a[i] != b[i] {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 用第二解码器核对一份已由共享解码器解出的模块。
///
/// 返回 `None` 表示两边一致；否则返回不能继续使用共享结果的说明。
fn second_decode_check(bytes : Bytes, m : @wasm.Module) -> String? {
  let d = second_decode_module(bytes) catch {
    SecondDecodeError::SecondDecode(msg) =>
      return Some("independent decoder cannot parse the module: " + msg)
  }
  match second_decode_mismatch(m, d) {
    Some((func, msg)) =>
      Some(
        "independent decoder disagrees with the shared decoder" +
        (if func >= 0 { " at function " + func.to_string() } else { "" }) +
        ": " +
        msg,
      )
    None => None
  }
}

///|
fn second_imm_matches(a : SecondImm, b : @wasm.Imm) -> Bool {
  match (a, b) {
    (NoValue, @wasm.Imm::None) => true
    (BlockType(x), @wasm.Imm::BlockType(y)) => x == y
    (BlockTypeIdx(x), @wasm.Imm::BlockTypeIdx(y)) => x == y
    (IndexValue(x), @wasm.Imm::Idx(y)) => x == y
    (IndexValue(x), @wasm.Imm::U32(y)) => x == y
    (TwoIndexValue(x, y), @wasm.Imm::Idx2(p, q)) => x == p && y == q
    (TwoIndexValue(x, y), @wasm.Imm::CallIndirect(p, q)) => x == p && y == q
    (BrTableValue(t, d), @wasm.Imm::BrTable(u, e)) =>
      second_int_array_equal(t, u) && d == e
    (I32Value(x), @wasm.Imm::I32(y)) => x == y
    (I64Value(x), @wasm.Imm::I64(y)) => x == y
    (F32Value(x), @wasm.Imm::F32Bits(y)) => x == y
    (F64Value(x), @wasm.Imm::F64Bits(y)) => x == y
    (MemArgValue(x, y), @wasm.Imm::MemArg(p, q)) => x == p && y == q
    (RefValue(x), @wasm.Imm::RefType(y)) => x == y
    (TypesValue(x), @wasm.Imm::ValTypes(y)) => second_byte_array_equal(x, y)
    _ => false
  }
}

///|
/// 比较第二解码结果与共享解码结果。返回第一条不一致的定位。
fn second_decode_mismatch(
  m : @wasm.Module,
  d : SecondDecodedModule,
) -> (Int32, String)? {
  if m.types.length() != d.types.length() {
    return Some(
      (
        -1,
        "type entry count " +
        m.types.length().to_string() +
        " vs " +
        d.types.length().to_string(),
      ),
    )
  }
  let mut i = 0
  while i < m.types.length() {
    if !second_bytes_equal(m.types[i], d.types[i]) {
      return Some((-1, "type entry " + i.to_string() + " differs"))
    }
    i = i + 1
  }
  if m.imports.length() != d.imports.length() {
    return Some((-1, "import count differs"))
  }
  i = 0
  while i < m.imports.length() {
    let a = m.imports[i]
    let b = d.imports[i]
    if a.module_name != b.module_name ||
      a.field_name != b.field_name ||
      a.kind != b.kind ||
      !second_bytes_equal(a.desc, b.desc) {
      return Some((-1, "import " + i.to_string() + " differs"))
    }
    i = i + 1
  }
  if m.funcs.length() != d.funcs.length() {
    return Some((-1, "function count differs"))
  }
  i = 0
  while i < m.funcs.length() {
    if m.funcs[i] != d.funcs[i] {
      return Some((-1, "function " + i.to_string() + " type index differs"))
    }
    i = i + 1
  }
  if m.imported_func_count() != d.imported_funcs {
    return Some((-1, "imported function count differs"))
  }
  if m.globals.length() != d.globals.length() {
    return Some((-1, "global count differs"))
  }
  i = 0
  while i < m.globals.length() {
    if !second_bytes_equal(m.globals[i], d.globals[i]) {
      return Some((-1, "global " + i.to_string() + " differs"))
    }
    i = i + 1
  }
  let start_matches = match (m.start, d.start) {
    (None, None) => true
    (Some(a), Some(b)) => a == b
    _ => false
  }
  if !start_matches {
    return Some((-1, "start function differs"))
  }
  if m.exports.length() != d.exports.length() {
    return Some((-1, "export count differs"))
  }
  i = 0
  while i < m.exports.length() {
    let a = m.exports[i]
    let b = d.exports[i]
    if a.name != b.name || a.kind.to_int() != b.kind || a.index != b.index {
      return Some((-1, "export " + i.to_string() + " differs"))
    }
    i = i + 1
  }
  if m.passthrough.length() != d.passthrough.length() {
    return Some((-1, "passthrough section count differs"))
  }
  i = 0
  while i < m.passthrough.length() {
    if m.passthrough[i].0 != d.passthrough[i].0 ||
      !second_bytes_equal(m.passthrough[i].1, d.passthrough[i].1) {
      return Some((-1, "passthrough section " + i.to_string() + " differs"))
    }
    i = i + 1
  }
  if m.customs.length() != d.customs.length() {
    return Some((-1, "custom section count differs"))
  }
  i = 0
  while i < m.customs.length() {
    if m.customs[i].name != d.customs[i].name ||
      !second_bytes_equal(m.customs[i].payload, d.customs[i].payload) {
      return Some((-1, "custom section " + i.to_string() + " differs"))
    }
    i = i + 1
  }
  if m.codes.length() != d.codes.length() {
    return Some((-1, "code body count differs"))
  }
  i = 0
  while i < m.codes.length() {
    let a = m.codes[i]
    let b = d.codes[i]
    if a.locals.length() != b.locals.length() {
      return Some((i, "local declaration count differs"))
    }
    let mut j = 0
    while j < a.locals.length() {
      if a.locals[j].count != b.locals[j].count ||
        a.locals[j].valtype != b.locals[j].valtype {
        return Some((i, "local declaration " + j.to_string() + " differs"))
      }
      j = j + 1
    }
    if a.instrs.length() != b.instrs.length() {
      return Some(
        (
          i,
          "instruction count " +
          a.instrs.length().to_string() +
          " vs " +
          b.instrs.length().to_string(),
        ),
      )
    }
    j = 0
    while j < a.instrs.length() {
      let x = a.instrs[j]
      let y = b.instrs[j]
      if x.offset != y.offset {
        return Some((i, "instruction " + j.to_string() + " offset differs"))
      }
      if x.opcode != y.opcode {
        return Some((i, "instruction " + j.to_string() + " opcode differs"))
      }
      if !second_imm_matches(y.imm, x.imm) {
        return Some((i, "instruction " + j.to_string() + " immediate differs"))
      }
      j = j + 1
    }
    i = i + 1
  }
  None
}
