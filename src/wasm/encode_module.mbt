///|
/// 模块编码。按规范节序输出，自定义节保持相对顺序放在末尾之前。
pub fn encode_module(m : Module) -> Bytes {
  let out = []
  out.push(b'\x00')
  out.push(b'\x61')
  out.push(b'\x73')
  out.push(b'\x6d')
  out.push(b'\x01')
  out.push(b'\x00')
  out.push(b'\x00')
  out.push(b'\x00')
  // 类型节
  if m.types.length() > 0 {
    let payload = []
    push_uleb(payload, m.types.length())
    for t in m.types {
      for b in t.to_array() {
        payload.push(b)
      }
    }
    push_section(out, SEC_TYPE, Bytes::from_array(payload))
  }
  // 导入节
  if m.imports.length() > 0 {
    let payload = []
    push_uleb(payload, m.imports.length())
    for imp in m.imports {
      push_name(payload, imp.module_name)
      push_name(payload, imp.field_name)
      payload.push(imp.kind)
      match imp.kind.to_int() {
        0x00 => push_uleb(payload, imp.desc)
        0x01 | 0x02 => {
          push_uleb(payload, imp.desc)
          push_uleb(payload, 0)
        }
        _ => {
          payload.push(imp.desc.to_byte())
          payload.push(b'\x00')
        }
      }
    }
    push_section(out, SEC_IMPORT, Bytes::from_array(payload))
  }
  // 函数节
  if m.funcs.length() > 0 {
    let payload = []
    push_uleb(payload, m.funcs.length())
    for t in m.funcs {
      push_uleb(payload, t)
    }
    push_section(out, SEC_FUNCTION, Bytes::from_array(payload))
  }
  // 透传节：table、memory 按原顺序
  for (id, payload) in m.passthrough {
    if id == SEC_TABLE || id == SEC_MEMORY {
      push_section(out, id, payload)
    }
  }
  // 全局节
  if m.globals.length() > 0 {
    let payload = []
    push_uleb(payload, m.globals.length())
    for g in m.globals {
      for b in g.to_array() {
        payload.push(b)
      }
    }
    push_section(out, SEC_GLOBAL, Bytes::from_array(payload))
  }
  // 导出节
  if m.exports.length() > 0 {
    let payload = []
    push_uleb(payload, m.exports.length())
    for e in m.exports {
      push_name(payload, e.name)
      payload.push(e.kind)
      push_uleb(payload, e.index)
    }
    push_section(out, SEC_EXPORT, Bytes::from_array(payload))
  }
  // start 节
  match m.start {
    Some(idx) => {
      let payload = []
      push_uleb(payload, idx)
      push_section(out, SEC_START, Bytes::from_array(payload))
    }
    None => ()
  }
  // 元素节
  for (id, payload) in m.passthrough {
    if id == SEC_ELEMENT {
      push_section(out, id, payload)
    }
  }
  // 代码节
  if m.codes.length() > 0 {
    let payload = []
    push_uleb(payload, m.codes.length())
    for body in m.codes {
      let body_bytes = encode_func_body(body)
      push_uleb(payload, body_bytes.length())
      for b in body_bytes.to_array() {
        payload.push(b)
      }
    }
    push_section(out, SEC_CODE, Bytes::from_array(payload))
  }
  // 数据节
  for (id, payload) in m.passthrough {
    if id == SEC_DATA {
      push_section(out, id, payload)
    }
  }
  // 数据计数节：规范位置在 element 之前
  for (id, payload) in m.passthrough {
    if id == SEC_DATACOUNT {
      push_section(out, id, payload)
    }
  }
  // 自定义节
  for c in m.customs {
    let payload = []
    push_name(payload, c.name)
    for b in c.payload.to_array() {
      payload.push(b)
    }
    push_section(out, SEC_CUSTOM, Bytes::from_array(payload))
  }
  Bytes::from_array(out)
}

///|
/// 编码一个函数体。
pub fn encode_func_body(body : FuncBody) -> Bytes {
  let out = []
  push_uleb(out, body.locals.length())
  for l in body.locals {
    push_uleb(out, l.count)
    out.push(l.valtype)
  }
  for instr in body.instrs {
    for b in encode_instr(instr).to_array() {
      out.push(b)
    }
  }
  Bytes::from_array(out)
}

///|
/// 追加一个节：id + 长度 + 载荷。
fn push_section(out : Array[Byte], id : Int, payload : Bytes) -> Unit {
  out.push(id.to_byte())
  push_uleb(out, payload.length())
  for b in payload.to_array() {
    out.push(b)
  }
}

///|
/// 追加一个名称：长度前缀 + UTF-8 字节。
fn push_name(out : Array[Byte], name : String) -> Unit {
  let bytes = @utf8.encode(name)
  push_uleb(out, bytes.length())
  for b in bytes.to_array() {
    out.push(b)
  }
}
