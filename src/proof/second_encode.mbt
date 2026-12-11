///|
/// 独立第二 Wasm 编码器（Proof 检查用）。
///
/// Coverage 检查器用共享编码器核对擦除结构时，编码器本身也在可信计算基内。
/// 这里按公开的 Core Module 格式重新实现 uleb/sleb、指令、函数体和模块
/// 编码，不调用 `@wasm.encode_instr`、`@wasm.encode_func_body`、
/// `@wasm.encode_module` 或 `@wasm.encode_uleb32`。第二扫描器用它把擦除
/// 后的函数体和擦除摘要重新编码，再与验证器的结果逐字节比较。

///|
fn second_push_uleb(out : Array[Byte], value : Int) -> Unit {
  let mut v = value.reinterpret_as_uint()
  while true {
    let b = (v & 0x7FU).reinterpret_as_int()
    v = v >> 7
    if v == 0U {
      out.push(b.to_byte())
      break
    }
    out.push((b | 0x80).to_byte())
  }
}

///|
fn second_push_sleb32(out : Array[Byte], value : Int) -> Unit {
  let mut v = value
  while true {
    let b = v & 0x7F
    v = v >> 7
    let sign_bit_set = (b & 0x40) != 0
    if (v == 0 && !sign_bit_set) || (v == -1 && sign_bit_set) {
      out.push(b.to_byte())
      break
    }
    out.push((b | 0x80).to_byte())
  }
}

///|
fn second_push_sleb64(out : Array[Byte], value : Int64) -> Unit {
  let mut v = value
  while true {
    let b = (v & 0x7FL).to_int()
    v = v >> 7
    let sign_bit_set = (b & 0x40) != 0
    if (v == 0L && !sign_bit_set) || (v == -1L && sign_bit_set) {
      out.push(b.to_byte())
      break
    }
    out.push((b | 0x80).to_byte())
  }
}

///|
fn second_encode_instr(instr : @wasm.Instr) -> Bytes {
  let out : Array[Byte] = []
  if instr.opcode >= 0xFC00 {
    out.push(b'\xfc')
    second_push_uleb(out, instr.opcode - 0xFC00)
  } else {
    out.push(instr.opcode.to_byte())
  }
  match instr.imm {
    @wasm.Imm::None => ()
    @wasm.Imm::U32(v) => second_push_uleb(out, v)
    @wasm.Imm::BlockType(b) => out.push(b)
    @wasm.Imm::BlockTypeBytes(bytes) => {
      for b in bytes.to_array() {
        out.push(b)
      }
    }
    @wasm.Imm::BlockTypeIdx(i) => second_push_sleb32(out, i)
    @wasm.Imm::Idx(i) => second_push_uleb(out, i)
    @wasm.Imm::Idx2(a, b) => {
      second_push_uleb(out, a)
      second_push_uleb(out, b)
    }
    @wasm.Imm::BrTable(targets, default) => {
      second_push_uleb(out, targets.length())
      for t in targets {
        second_push_uleb(out, t)
      }
      second_push_uleb(out, default)
    }
    @wasm.Imm::I32(v) => second_push_sleb32(out, v)
    @wasm.Imm::I64(v) => second_push_sleb64(out, v)
    @wasm.Imm::F32Bits(v) => {
      let u = v.reinterpret_as_uint()
      out.push((u & 0xFFU).to_byte())
      out.push(((u >> 8) & 0xFFU).to_byte())
      out.push(((u >> 16) & 0xFFU).to_byte())
      out.push(((u >> 24) & 0xFFU).to_byte())
    }
    @wasm.Imm::F64Bits(v) => {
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
    @wasm.Imm::MemArg(align, offset) => {
      second_push_uleb(out, align)
      second_push_uleb(out, offset)
    }
    @wasm.Imm::CallIndirect(ty, table) => {
      second_push_uleb(out, ty)
      second_push_uleb(out, table)
    }
    @wasm.Imm::RefType(b) => out.push(b)
    @wasm.Imm::HeapType(v) => {
      if v < 0 {
        out.push((-v).to_byte())
      } else {
        second_push_sleb32(out, v)
      }
    }
    @wasm.Imm::ValTypes(types) => {
      second_push_uleb(out, types.length())
      for t in types {
        out.push(t)
      }
    }
    @wasm.Imm::SelectTypeBytes(bytes) => {
      for b in bytes.to_array() {
        out.push(b)
      }
    }
    @wasm.Imm::BrOnCast(flags, label, source, target) => {
      out.push(flags.to_byte())
      second_push_uleb(out, label)
      if source < 0 {
        out.push((-source).to_byte())
      } else {
        second_push_sleb32(out, source)
      }
      if target < 0 {
        out.push((-target).to_byte())
      } else {
        second_push_sleb32(out, target)
      }
    }
  }
  Bytes::from_array(out)
}

///|
fn second_encode_func_body(body : @wasm.FuncBody) -> Bytes {
  let out : Array[Byte] = []
  second_push_uleb(out, body.locals.length())
  for l in body.locals {
    second_push_uleb(out, l.count)
    for b in l.valtype.to_array() {
      out.push(b)
    }
  }
  for instr in body.instrs {
    for b in second_encode_instr(instr).to_array() {
      out.push(b)
    }
  }
  Bytes::from_array(out)
}

///|
fn second_encode_name(out : Array[Byte], name : String) -> Unit {
  let bytes = @utf8.encode(name)
  second_push_uleb(out, bytes.length())
  for b in bytes.to_array() {
    out.push(b)
  }
}

///|
fn second_push_section(out : Array[Byte], id : Int, payload : Bytes) -> Unit {
  out.push(id.to_byte())
  second_push_uleb(out, payload.length())
  for b in payload.to_array() {
    out.push(b)
  }
}

///|
/// 按规范节序重新编码一个模块。透传节保留原始载荷，代码节按第二编码器
/// 重写；节序与共享编码器一致：类型、导入、函数、表、内存、全局、导出、
/// 起始、元素、数据计数、代码、数据、自定义。
fn second_encode_module(m : @wasm.Module) -> Bytes {
  let out : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    out.push(b)
  }
  if m.types.length() > 0 {
    let payload : Array[Byte] = []
    second_push_uleb(payload, m.types.length())
    for t in m.types {
      for b in t.to_array() {
        payload.push(b)
      }
    }
    second_push_section(out, 1, Bytes::from_array(payload))
  }
  if m.imports.length() > 0 {
    let payload : Array[Byte] = []
    second_push_uleb(payload, m.imports.length())
    for imp in m.imports {
      second_encode_name(payload, imp.module_name)
      second_encode_name(payload, imp.field_name)
      payload.push(imp.kind)
      for b in imp.desc.to_array() {
        payload.push(b)
      }
    }
    second_push_section(out, 2, Bytes::from_array(payload))
  }
  if m.funcs.length() > 0 {
    let payload : Array[Byte] = []
    second_push_uleb(payload, m.funcs.length())
    for t in m.funcs {
      second_push_uleb(payload, t)
    }
    second_push_section(out, 3, Bytes::from_array(payload))
  }
  for (id, payload) in m.passthrough {
    if id == 4 || id == 5 {
      second_push_section(out, id, payload)
    }
  }
  if m.globals.length() > 0 {
    let payload : Array[Byte] = []
    second_push_uleb(payload, m.globals.length())
    for g in m.globals {
      for b in g.to_array() {
        payload.push(b)
      }
    }
    second_push_section(out, 6, Bytes::from_array(payload))
  }
  if m.exports.length() > 0 {
    let payload : Array[Byte] = []
    second_push_uleb(payload, m.exports.length())
    for e in m.exports {
      second_encode_name(payload, e.name)
      payload.push(e.kind)
      second_push_uleb(payload, e.index)
    }
    second_push_section(out, 7, Bytes::from_array(payload))
  }
  match m.start {
    Some(idx) => {
      let payload : Array[Byte] = []
      second_push_uleb(payload, idx)
      second_push_section(out, 8, Bytes::from_array(payload))
    }
    None => ()
  }
  for (id, payload) in m.passthrough {
    if id == 9 {
      second_push_section(out, id, payload)
    }
  }
  for (id, payload) in m.passthrough {
    if id == 12 {
      second_push_section(out, id, payload)
    }
  }
  if m.codes.length() > 0 {
    let payload : Array[Byte] = []
    second_push_uleb(payload, m.codes.length())
    for body in m.codes {
      let body_bytes = second_encode_func_body(body)
      second_push_uleb(payload, body_bytes.length())
      for b in body_bytes.to_array() {
        payload.push(b)
      }
    }
    second_push_section(out, 10, Bytes::from_array(payload))
  }
  for (id, payload) in m.passthrough {
    if id == 11 {
      second_push_section(out, id, payload)
    }
  }
  for c in m.customs {
    let payload : Array[Byte] = []
    second_encode_name(payload, c.name)
    for b in c.payload.to_array() {
      payload.push(b)
    }
    second_push_section(out, 0, Bytes::from_array(payload))
  }
  Bytes::from_array(out)
}
