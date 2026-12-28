///|
/// 追加 ABI 项到模块（LFS-1 §4.3、§4.7 INV-1/INV-2/INV-5）。
///
/// 追加式：原 type/function/global/export 索引空间的前缀完全不变，
/// 新增项只出现在末尾。
pub fn append_abi(
  m : @wasm.Module,
  idx : Indices,
  cfg : Config,
  new_codes : Array[@wasm.FuncBody],
) -> @wasm.Module {
  let types = []
  for t in m.types {
    types.push(t)
  }
  // 记下追加前的类型数量，新类型索引从这里开始。
  let t_base = m.types.length()
  // 新增类型条目（Wasm 对函数类型按结构判等，允许重复）
  // T0: () -> ()            F_EXHAUST
  types.push(b"\x60\x00\x00")
  // T1: () -> i64           __lf_fuel_get
  types.push(b"\x60\x00\x01\x7e")
  // T2: (i64) -> ()          __lf_fuel_set
  types.push(b"\x60\x01\x7e\x00")
  // T3: () -> i32           __lf_status
  types.push(b"\x60\x00\x01\x7f")
  // T4: (i32) -> i32        F_DYN_GROW
  types.push(b"\x60\x01\x7f\x01\x7f")
  // T5: (i32,i32,i32) -> (i32,i32,i32)  F_DYN_BULK8 / F_DYN_BULK1
  types.push(b"\x60\x03\x7f\x7f\x7f\x03\x7f\x7f\x7f")
  let t_exhaust = t_base
  let t_fuel_get = t_exhaust + 1
  let t_fuel_set = t_exhaust + 2
  let t_status = t_exhaust + 3
  let t_dyn_grow = t_exhaust + 4
  let t_dyn_bulk = t_exhaust + 5
  // 函数节：追加 7 个定义函数
  let funcs = []
  for t in m.funcs {
    funcs.push(t)
  }
  funcs.push(t_exhaust) // F_EXHAUST
  funcs.push(t_fuel_get) // __lf_fuel_get
  funcs.push(t_fuel_set) // __lf_fuel_set
  funcs.push(t_status) // __lf_status
  funcs.push(t_dyn_grow) // F_DYN_GROW
  funcs.push(t_dyn_bulk) // F_DYN_BULK8
  funcs.push(t_dyn_bulk) // F_DYN_BULK1
  // 全局节：追加两个内部可变全局
  let globals = []
  for g in m.globals {
    globals.push(g)
  }
  globals.push(global_entry(b'\x7e', true, cfg.start_fuel)) // G_FUEL : mut i64
  globals.push(global_entry(b'\x7f', true, 0L)) // G_STATUS : mut i32
  // 代码节：追加 7 个函数体
  let codes = []
  for c in new_codes {
    codes.push(c)
  }
  codes.push({ locals: [], instrs: exhaust_body(idx), })
  codes.push({ locals: [], instrs: fuel_get_body(idx), })
  codes.push({ locals: bulk_locals(1), instrs: fuel_set_body(idx), })
  codes.push({ locals: [], instrs: status_body(idx), })
  codes.push({ locals: bulk_locals(1), instrs: dyn_grow_body(idx), })
  codes.push({ locals: bulk_locals(3), instrs: dyn_bulk8_body(idx), })
  codes.push({ locals: bulk_locals(3), instrs: dyn_bulk1_body(idx), })
  // 导出节：追加三个 ABI 导出
  let exports = []
  for e in m.exports {
    exports.push(e)
  }
  exports.push({
    name: cfg.prefix + "fuel_get",
    kind: 0x00,
    index: idx.fuel_get,
  })
  exports.push({
    name: cfg.prefix + "fuel_set",
    kind: 0x00,
    index: idx.fuel_set,
  })
  exports.push({
    name: cfg.prefix + "status",
    kind: 0x00,
    index: idx.status_fget,
  })
  // 自定义节：默认丢弃 `.debug_*`（LFS-1 §4.10、FR-13），其余原样保留。
  // 函数索引未变，`.name` 等节仍然有效（LFS-1 §4.10）。
  let customs : Array[@wasm.Custom] = []
  for c in m.customs {
    if is_debug_section(c.name) {
      if cfg.keep_debug {
        customs.push(c)
      }
    } else {
      customs.push(c)
    }
  }
  {
    types,
    imports: m.imports,
    funcs,
    globals,
    exports,
    start: m.start,
    codes,
    passthrough: m.passthrough,
    customs,
  }
}

///|
/// 自定义节是否为调试节（`.debug_` 前缀）。
fn is_debug_section(name : String) -> Bool {
  name.has_prefix(".debug_")
}

///|
/// 构造一个全局条目：valtype + mutability + 常量初值 + end。
fn global_entry(valtype : Byte, mutable : Bool, init : Int64) -> Bytes {
  let out = []
  out.push(valtype)
  out.push(if mutable { b'\x01' } else { b'\x00' })
  if valtype.to_int() == 0x7E {
    out.push(b'\x42') // i64.const
    for b in @wasm.encode_sleb64(init).to_array() {
      out.push(b)
    }
  } else {
    out.push(b'\x41') // i32.const
    for b in @wasm.encode_sleb32(init.to_int()).to_array() {
      out.push(b)
    }
  }
  out.push(b'\x0B')
  Bytes::from_array(out)
}

///|
/// 构造 n 个 i32 局部变量（每个计数为 1，便于按索引访问）。
fn bulk_locals(n : Int32) -> Array[@wasm.LocalDecl] {
  let out : Array[@wasm.LocalDecl] = []
  let mut i = 0
  while i < n {
    out.push({ count: 1, valtype: b"\x7f", })
    i = i + 1
  }
  out
}
