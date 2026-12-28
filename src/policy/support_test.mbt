///|
/// `src/policy` 测试共用的 Wasm 构造器。
///
/// 黑盒测试只能使用 `@wasm` / `@policy` / `@cost` 的公开 API，因此这里
/// 重新实现少量字节级构造糖，而不依赖包内私有函数。

///|
/// 构造一条指令。
fn t_ins(opcode : Int32, imm : @wasm.Imm) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm, offset: 0, }
}

///|
/// 无立即数指令。
fn t_op(opcode : Int32) -> @wasm.Instr {
  t_ins(opcode, @wasm.Imm::None)
}

///|
/// `i32.const`。
fn t_i32(v : Int32) -> @wasm.Instr {
  t_ins(0x41, @wasm.Imm::I32(v))
}

///|
/// 函数体。
fn t_body(instrs : Array[@wasm.Instr]) -> @wasm.FuncBody {
  { locals: [], instrs, }
}

///|
/// 函数类型条目。
fn t_func_type(params : Array[Byte], results : Array[Byte]) -> Bytes {
  let out : Array[Byte] = [0x60]
  out.push(params.length().to_byte())
  for p in params {
    out.push(p)
  }
  out.push(results.length().to_byte())
  for r in results {
    out.push(r)
  }
  Bytes::from_array(out)
}

///|
/// 一个最小模块。
fn t_module(
  types : Array[Bytes],
  funcs : Array[Int32],
  codes : Array[@wasm.FuncBody],
) -> @wasm.Module {
  let imports : Array[@wasm.Import] = []
  let globals : Array[Bytes] = []
  let exports : Array[@wasm.Export] = []
  let passthrough : Array[(Int32, Bytes)] = []
  let customs : Array[@wasm.Custom] = []
  {
    types,
    imports,
    funcs,
    globals,
    exports,
    start: None,
    codes,
    passthrough,
    customs,
  }
}

///|
/// 带导入、内存、表、start 与导出的模块构造。
fn t_module_full(
  types : Array[Bytes],
  imports : Array[@wasm.Import],
  funcs : Array[Int32],
  codes : Array[@wasm.FuncBody],
  passthrough : Array[(Int32, Bytes)],
  exports : Array[@wasm.Export],
  start : Int32?,
) -> @wasm.Module {
  let globals : Array[Bytes] = []
  let customs : Array[@wasm.Custom] = []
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
/// 一个函数导入。
fn t_func_import(
  module_name : String,
  field_name : String,
  type_idx : Int32,
) -> @wasm.Import {
  {
    module_name,
    field_name,
    kind: 0x00,
    desc: Bytes::from_array([type_idx.to_byte()]),
  }
}

///|
/// 一个可变 i32 全局导入。
fn t_mut_global_import(
  module_name : String,
  field_name : String,
) -> @wasm.Import {
  { module_name, field_name, kind: 0x03, desc: b"\x7f\x01", }
}

///|
/// 编码后再解码，验证模块结构自洽。
fn t_roundtrip(m : @wasm.Module) -> @wasm.Module raise @wasm.LfError {
  @wasm.decode_module(@wasm.encode_module(m))
}
