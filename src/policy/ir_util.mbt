///|
/// `src/policy` 内部共用的 Wasm 指令构造器。
///
/// 所有 Pass 都只生成与 `src/wasm` 解码结果同构的 `Instr`，这样编码器
/// （`encode_instr`）可以逐字节还原，V3 逆序擦除也能按操作码精确匹配。
/// 这些函数只是构造语法糖，不改变任何语义。

///|
/// 构造一条带立即数的指令。
fn mk(opcode : Int32, imm : @wasm.Imm) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm, offset: -1, }
}

///|
/// 构造一条无立即数的指令。
fn op(opcode : Int32) -> @wasm.Instr {
  mk(opcode, @wasm.Imm::None)
}

///|
/// 构造一条 `local.get` / `global.get` 这类带单个索引的指令。
fn idx(opcode : Int32, i : Int32) -> @wasm.Instr {
  mk(opcode, @wasm.Imm::Idx(i))
}

///|
/// 构造一条 `i32.const`。
fn i32_const(v : Int32) -> @wasm.Instr {
  mk(0x41, @wasm.Imm::I32(v))
}

///|
/// 构造一条 `i64.const`。
fn i64_const(v : Int64) -> @wasm.Instr {
  mk(0x42, @wasm.Imm::I64(v))
}

///|
/// 构造一条 `block` / `loop` / `if`。
fn block(opcode : Int32, bt : @wasm.Imm) -> @wasm.Instr {
  mk(opcode, bt)
}

///|
/// 构造一条 `end`。
fn end() -> @wasm.Instr {
  op(0x0B)
}

///|
/// 一个 i32 可变/不可变全局的定义条目：valtype + mutability + 常量初值。
pub fn i32_global_entry(init : Int32, mutable : Bool) -> Bytes {
  let out : Array[Byte] = [0x7F, if mutable { 0x01 } else { 0x00 }, 0x41]
  for b in @wasm.encode_sleb32(init).to_array() {
    out.push(b)
  }
  out.push(0x0B)
  Bytes::from_array(out)
}

///|
/// 把 u32 追加到字节数组。
pub fn push_uleb_bytes(out : Array[Byte], value : Int32) -> Unit {
  for b in @wasm.encode_uleb32(value.reinterpret_as_uint()).to_array() {
    out.push(b)
  }
}

///|
/// 统计一串编码后的 valtype 中的类型个数。GC 引用类型
/// （`0x63`/`0x64`）带一个 s33 堆类型立即数，占多个字节。
fn valtype_count(bytes : Array[Byte]) -> Int32 {
  let mut i = 0
  let mut count = 0
  while i < bytes.length() {
    let b = bytes[i]
    if b == b'\x63' || b == b'\x64' {
      i = i + 1
      let mut more = true
      while more && i < bytes.length() {
        let c = bytes[i]
        i = i + 1
        if (c.to_int() & 0x80) == 0 {
          more = false
        }
      }
    } else {
      i = i + 1
    }
    count = count + 1
  }
  count
}

///|
/// 构造一个 Core 函数类型条目：`0x60 vec(param) vec(result)`。
pub fn func_type_entry(params : Array[Byte], results : Array[Byte]) -> Bytes {
  let out : Array[Byte] = [0x60]
  push_uleb_bytes(out, valtype_count(params))
  for p in params {
    out.push(p)
  }
  push_uleb_bytes(out, valtype_count(results))
  for r in results {
    out.push(r)
  }
  Bytes::from_array(out)
}
