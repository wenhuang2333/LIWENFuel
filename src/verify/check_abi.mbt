///|
/// 验证器识别出的 ABI。
pub struct Abi {
  /// 三个导出是否齐全且签名正确
  constants_ok : Bool
  /// `G_FUEL` 全局索引
  fuel_global : Int32
  /// `G_STATUS` 全局索引
  status_global : Int32
  /// `F_EXHAUST` 函数索引
  exhaust_func : Int32
  /// 动态辅助函数索引
  dyn_grow : Int32
  dyn_bulk8 : Int32
  dyn_bulk1 : Int32
  /// ABI 导出的函数索引
  fuel_get : Int32
  fuel_set : Int32
  status : Int32
  /// 每个辅助函数的规范体是否一致
  exhaust_body_ok : Bool
  fuel_get_body_ok : Bool
  fuel_set_body_ok : Bool
  status_body_ok : Bool
  dyn_grow_body_ok : Bool
  dyn_bulk8_body_ok : Bool
  dyn_bulk1_body_ok : Bool
  /// 动态辅助函数里的费率常量是否等于 cost-v1 声明的值。
  dyn_grow_rate_ok : Bool
  dyn_bulk8_rate_ok : Bool
  dyn_bulk1_rate_ok : Bool
  /// ABI 导出是否指向规范 Helper 索引
  layout_ok : Bool
  /// 七个 Helper 的函数类型是否规范
  helper_types_ok : Bool
  /// 七个 Helper 的局部变量声明是否规范
  helper_locals_ok : Bool
}

///|
/// 规范体的逐指令签名：操作码与立即数的完整值。
///
/// 验证器**不依赖** instrument 包（红线 4、ADR-008），因此这里独立写出
/// 每条辅助函数的期望形态（LFS-1 §4.6）。
fn instr_sig(opcode : Int32, imm : @wasm.Imm) -> String {
  let imm_sig = match imm {
    @wasm.Imm::None => "n"
    @wasm.Imm::Idx(v) => "idx:" + v.to_string()
    @wasm.Imm::I32(v) => "i32:" + v.to_string()
    @wasm.Imm::I64(v) => "i64:" + v.to_string()
    @wasm.Imm::BlockType(v) => "bt:" + v.to_int().to_string()
    _ => "other"
  }
  opcode.to_string() + ":" + imm_sig
}

///|
fn sig(opcode : Int32, imm : @wasm.Imm) -> String {
  instr_sig(opcode, imm)
}

///|
/// 期望：`F_EXHAUST` = i32.const 1 / global.set G_STATUS / unreachable。
fn expect_exhaust(status_global : Int32) -> Array[String] {
  [
    sig(0x41, @wasm.Imm::I32(1)),
    sig(0x24, @wasm.Imm::Idx(status_global)),
    sig(0x00, @wasm.Imm::None),
  ]
}

///|
/// 期望：`__lf_fuel_get` = global.get G_FUEL。
fn expect_fuel_get(fuel_global : Int32) -> Array[String] {
  [sig(0x23, @wasm.Imm::Idx(fuel_global))]
}

///|
/// 期望：`__lf_status` = global.get G_STATUS。
fn expect_status(status_global : Int32) -> Array[String] {
  [sig(0x23, @wasm.Imm::Idx(status_global))]
}

///|
/// 期望：`__lf_fuel_set` 的规范 clamp 实现（LFS-1 §4.3）。
fn expect_fuel_set(fuel_global : Int32, status_global : Int32) -> Array[String] {
  let fuel_max = 4611686018427387903L
  [
    sig(0x42, @wasm.Imm::I64(0L)),
    sig(0x42, @wasm.Imm::I64(fuel_max)),
    sig(0x20, @wasm.Imm::Idx(0)),
    sig(0x20, @wasm.Imm::Idx(0)),
    sig(0x42, @wasm.Imm::I64(fuel_max)),
    sig(0x55, @wasm.Imm::None),
    sig(0x1B, @wasm.Imm::None),
    sig(0x20, @wasm.Imm::Idx(0)),
    sig(0x42, @wasm.Imm::I64(0L)),
    sig(0x53, @wasm.Imm::None),
    sig(0x1B, @wasm.Imm::None),
    sig(0x24, @wasm.Imm::Idx(fuel_global)),
    sig(0x41, @wasm.Imm::I32(0)),
    sig(0x24, @wasm.Imm::Idx(status_global)),
  ]
}

///|
/// 期望：`F_DYN_GROW` 的规范体（LFS-1 §4.6）。
fn expect_dyn_grow(fuel_global : Int32, exhaust_func : Int32) -> Array[String] {
  [
    sig(0x23, @wasm.Imm::Idx(fuel_global)),
    sig(0x42, @wasm.Imm::I64(@cost.GROW_BASE.to_int64())),
    sig(0x20, @wasm.Imm::Idx(0)),
    sig(0xAD, @wasm.Imm::None),
    sig(0x42, @wasm.Imm::I64(@cost.GROW_PER_PAGE.to_int64())),
    sig(0x7E, @wasm.Imm::None),
    sig(0x7C, @wasm.Imm::None),
    sig(0x7D, @wasm.Imm::None),
    sig(0x24, @wasm.Imm::Idx(fuel_global)),
    sig(0x23, @wasm.Imm::Idx(fuel_global)),
    sig(0x42, @wasm.Imm::I64(0L)),
    sig(0x53, @wasm.Imm::None),
    sig(0x04, @wasm.Imm::BlockType(b'\x40')),
    sig(0x10, @wasm.Imm::Idx(exhaust_func)),
    sig(0x0B, @wasm.Imm::None),
    sig(0x20, @wasm.Imm::Idx(0)),
  ]
}

///|
/// 期望：`F_DYN_BULK8` 的规范体。
fn expect_dyn_bulk8(fuel_global : Int32, exhaust_func : Int32) -> Array[String] {
  [
    sig(0x23, @wasm.Imm::Idx(fuel_global)),
    sig(0x42, @wasm.Imm::I64(@cost.DYN_BASE.to_int64())),
    sig(0x20, @wasm.Imm::Idx(2)),
    sig(0xAD, @wasm.Imm::None),
    sig(0x42, @wasm.Imm::I64(7L)),
    sig(0x7C, @wasm.Imm::None),
    sig(0x42, @wasm.Imm::I64(3L)),
    sig(0x88, @wasm.Imm::None),
    sig(0x7C, @wasm.Imm::None),
    sig(0x7D, @wasm.Imm::None),
    sig(0x24, @wasm.Imm::Idx(fuel_global)),
    sig(0x23, @wasm.Imm::Idx(fuel_global)),
    sig(0x42, @wasm.Imm::I64(0L)),
    sig(0x53, @wasm.Imm::None),
    sig(0x04, @wasm.Imm::BlockType(b'\x40')),
    sig(0x10, @wasm.Imm::Idx(exhaust_func)),
    sig(0x0B, @wasm.Imm::None),
    sig(0x20, @wasm.Imm::Idx(0)),
    sig(0x20, @wasm.Imm::Idx(1)),
    sig(0x20, @wasm.Imm::Idx(2)),
  ]
}

///|
/// 期望：`F_DYN_BULK1` 的规范体。
fn expect_dyn_bulk1(fuel_global : Int32, exhaust_func : Int32) -> Array[String] {
  [
    sig(0x23, @wasm.Imm::Idx(fuel_global)),
    sig(0x42, @wasm.Imm::I64(@cost.DYN_BASE.to_int64())),
    sig(0x20, @wasm.Imm::Idx(2)),
    sig(0xAD, @wasm.Imm::None),
    sig(0x7C, @wasm.Imm::None),
    sig(0x7D, @wasm.Imm::None),
    sig(0x24, @wasm.Imm::Idx(fuel_global)),
    sig(0x23, @wasm.Imm::Idx(fuel_global)),
    sig(0x42, @wasm.Imm::I64(0L)),
    sig(0x53, @wasm.Imm::None),
    sig(0x04, @wasm.Imm::BlockType(b'\x40')),
    sig(0x10, @wasm.Imm::Idx(exhaust_func)),
    sig(0x0B, @wasm.Imm::None),
    sig(0x20, @wasm.Imm::Idx(0)),
    sig(0x20, @wasm.Imm::Idx(1)),
    sig(0x20, @wasm.Imm::Idx(2)),
  ]
}

///|
/// 从模块中识别 ABI：三个导出、两个全局、七个辅助函数。
///
/// 识别失败时相关索引为 -1，由 `check_v1` 生成 VF-101。
pub fn identify_abi(m : @wasm.Module, prefix : String) -> Abi {
  let fuel_get = find_export_func(m, prefix + "fuel_get")
  let fuel_set = find_export_func(m, prefix + "fuel_set")
  let status = find_export_func(m, prefix + "status")
  let n_f = m.funcs.length()
  let has_abi_funcs = n_f >= 7 && m.codes.length() == n_f
  // 辅助函数索引：模块末尾 7 个
  let imported_funcs = m.imported_func_count()
  let exhaust_func = if has_abi_funcs { n_f - 7 + imported_funcs } else { -1 }
  let dyn_grow = if has_abi_funcs { n_f - 3 + imported_funcs } else { -1 }
  let dyn_bulk8 = if has_abi_funcs { n_f - 2 + imported_funcs } else { -1 }
  let dyn_bulk1 = if has_abi_funcs { n_f - 1 + imported_funcs } else { -1 }
  let n_g = m.globals.length()
  let fuel_global = if n_g >= 2 {
    n_g - 2 + m.imported_global_count()
  } else {
    -1
  }
  let status_global = if n_g >= 2 {
    n_g - 1 + m.imported_global_count()
  } else {
    -1
  }
  let idx = {
    constants_ok: true,
    fuel_global,
    status_global,
    exhaust_func,
    dyn_grow,
    dyn_bulk8,
    dyn_bulk1,
    fuel_get,
    fuel_set,
    status,
    exhaust_body_ok: false,
    fuel_get_body_ok: false,
    fuel_set_body_ok: false,
    status_body_ok: false,
    dyn_grow_body_ok: false,
    dyn_bulk8_body_ok: false,
    dyn_bulk1_body_ok: false,
    dyn_grow_rate_ok: false,
    dyn_bulk8_rate_ok: false,
    dyn_bulk1_rate_ok: false,
    layout_ok: has_abi_funcs &&
    fuel_get == exhaust_func + 1 &&
    fuel_set == exhaust_func + 2 &&
    status == exhaust_func + 3,
    helper_types_ok: false,
    helper_locals_ok: false,
  }
  // 检查各辅助函数体
  let mut a = idx
  if has_abi_funcs {
    let base = m.funcs.length() - 7
    a = {
      ..a,
      exhaust_body_ok: body_matches(
        m.codes[base],
        expect_exhaust(status_global),
      ),
      fuel_get_body_ok: body_matches(
        m.codes[base + 1],
        expect_fuel_get(fuel_global),
      ),
      fuel_set_body_ok: body_matches(
        m.codes[base + 2],
        expect_fuel_set(fuel_global, status_global),
      ),
      status_body_ok: body_matches(
        m.codes[base + 3],
        expect_status(status_global),
      ),
      dyn_grow_body_ok: body_matches(
        m.codes[base + 4],
        expect_dyn_grow(fuel_global, exhaust_func),
      ),
      dyn_bulk8_body_ok: body_matches(
        m.codes[base + 5],
        expect_dyn_bulk8(fuel_global, exhaust_func),
      ),
      dyn_bulk1_body_ok: body_matches(
        m.codes[base + 6],
        expect_dyn_bulk1(fuel_global, exhaust_func),
      ),
      dyn_grow_rate_ok: dyn_rates_ok(m.codes[base + 4].instrs, "grow"),
      dyn_bulk8_rate_ok: dyn_rates_ok(m.codes[base + 5].instrs, "bulk8"),
      dyn_bulk1_rate_ok: dyn_rates_ok(m.codes[base + 6].instrs, "bulk1"),
      helper_types_ok: helper_types_ok(m, exhaust_func),
      helper_locals_ok: locals_match(m.codes[base], 0) &&
      locals_match(m.codes[base + 1], 0) &&
      locals_match(m.codes[base + 2], 1) &&
      locals_match(m.codes[base + 3], 0) &&
      locals_match(m.codes[base + 4], 1) &&
      locals_match(m.codes[base + 5], 3) &&
      locals_match(m.codes[base + 6], 3),
    }
  }
  a
}

///|
/// 按名称查导出函数索引；不存在返回 -1。
fn find_export_func(m : @wasm.Module, name : String) -> Int32 {
  for e in m.exports {
    if e.name == name && e.kind == 0x00 {
      return e.index
    }
  }
  -1
}

///|
/// 函数体是否精确匹配规范指令序列与末尾 `end`。
fn body_matches(body : @wasm.FuncBody, expected : Array[String]) -> Bool {
  let n = body.instrs.length()
  if n == 0 || body.instrs[n - 1].opcode != 0x0B || n - 1 != expected.length() {
    return false
  }
  for i in 0..<expected.length() {
    let instr = body.instrs[i]
    if instr_sig(instr.opcode, instr.imm) != expected[i] {
      return false
    }
  }
  true
}

///|
/// Helper 局部变量是否为规范的逐条 `count=1, i32` 声明。
fn locals_match(body : @wasm.FuncBody, want : Int32) -> Bool {
  if body.locals.length() != want {
    return false
  }
  for decl in body.locals {
    if decl.count != 1 || decl.valtype_byte() != Some(b'\x7f') {
      return false
    }
  }
  true
}

///|
/// 七个 Helper 的函数类型是否精确等于 LFS-1 ABI。
fn helper_types_ok(m : @wasm.Module, exhaust_func : Int32) -> Bool {
  export_signature_ok(m, exhaust_func, b"\x60\x00\x00") &&
  export_signature_ok(m, exhaust_func + 1, b"\x60\x00\x01\x7e") &&
  export_signature_ok(m, exhaust_func + 2, b"\x60\x01\x7e\x00") &&
  export_signature_ok(m, exhaust_func + 3, b"\x60\x00\x01\x7f") &&
  export_signature_ok(m, exhaust_func + 4, b"\x60\x01\x7f\x01\x7f") &&
  export_signature_ok(
    m,
    exhaust_func + 5,
    b"\x60\x03\x7f\x7f\x7f\x03\x7f\x7f\x7f",
  ) &&
  export_signature_ok(
    m,
    exhaust_func + 6,
    b"\x60\x03\x7f\x7f\x7f\x03\x7f\x7f\x7f",
  )
}

///|
/// 函数体里第 `n` 个 `i64.const` 是否等于 `want`（0 起算）。
///
/// 用于核对动态辅助函数的费率常量。形态一致但常量被改写时，
/// 指令序列不变而计费已错，这是 VF-102 必须覆盖的变异。
fn nth_i64_const_is(
  instrs : Array[@wasm.Instr],
  n : Int32,
  want : Int64,
) -> Bool {
  let mut seen = 0
  for instr in instrs {
    if instr.opcode == 0x42 {
      match instr.imm {
        @wasm.Imm::I64(v) => {
          if seen == n {
            return v == want
          }
          seen = seen + 1
        }
        _ => ()
      }
    }
  }
  false
}

///|
/// 动态辅助函数的全部 `i64.const` 常量是否与消息中声明的费率一致。
///
/// - `F_DYN_GROW`：常量依次为 `GROW_BASE`、`GROW_PER_PAGE`、0（检查阈值）。
/// - `F_DYN_BULK8`：常量依次为 `DYN_BASE`、7（向上取整的加数）、3（右移位数）、0。
/// - `F_DYN_BULK1`：常量依次为 `DYN_BASE`、0。
///
/// 数值取自 `@cost` 的公开常量，验证器与插桩器不各自写死一份。
fn dyn_rates_ok(instrs : Array[@wasm.Instr], kind : String) -> Bool {
  match kind {
    "grow" =>
      nth_i64_const_is(instrs, 0, @cost.GROW_BASE.to_int64()) &&
      nth_i64_const_is(instrs, 1, @cost.GROW_PER_PAGE.to_int64()) &&
      nth_i64_const_is(instrs, 2, 0L)
    "bulk8" =>
      nth_i64_const_is(instrs, 0, @cost.DYN_BASE.to_int64()) &&
      nth_i64_const_is(instrs, 1, 7L) &&
      nth_i64_const_is(instrs, 2, 3L) &&
      nth_i64_const_is(instrs, 3, 0L)
    "bulk1" =>
      nth_i64_const_is(instrs, 0, @cost.DYN_BASE.to_int64()) &&
      nth_i64_const_is(instrs, 1, 0L)
    _ => false
  }
}

///|
/// V1：ABI 与模板（LFS-1 §4.8）。
pub fn check_v1(
  m : @wasm.Module,
  abi : Abi,
  violations : Array[Violation],
) -> Unit {
  // 三个导出必须存在
  if abi.fuel_get < 0 || abi.fuel_set < 0 || abi.status < 0 {
    violations.push({
      code: "VF-101",
      func: -1,
      offset: 0,
      message: "ABI export missing",
    })
    return
  }
  // 签名检查：从类型节取函数类型
  if !export_signature_ok(m, abi.fuel_get, b"\x60\x00\x01\x7e") {
    violations.push({
      code: "VF-101",
      func: abi.fuel_get,
      offset: -1,
      message: "fuel_get signature mismatch",
    })
  }
  if !export_signature_ok(m, abi.fuel_set, b"\x60\x01\x7e\x00") {
    violations.push({
      code: "VF-101",
      func: abi.fuel_set,
      offset: -1,
      message: "fuel_set signature mismatch",
    })
  }
  if !export_signature_ok(m, abi.status, b"\x60\x00\x01\x7f") {
    violations.push({
      code: "VF-101",
      func: abi.status,
      offset: -1,
      message: "status signature mismatch",
    })
  }
  // 两个内部全局必须存在且为 mut
  if abi.fuel_global < 0 || abi.status_global < 0 {
    violations.push({
      code: "VF-101",
      func: -1,
      offset: -1,
      message: "ABI globals missing",
    })
    return
  }
  if !global_ok(m, abi.fuel_global, b'\x7e') {
    violations.push({
      code: "VF-101",
      func: -1,
      offset: -1,
      message: "G_FUEL type or mutability wrong",
    })
  }
  if !global_ok(m, abi.status_global, b'\x7f') {
    violations.push({
      code: "VF-101",
      func: -1,
      offset: -1,
      message: "G_STATUS type or mutability wrong",
    })
  }
  // VF-105：初始化值必须是单条常量。只查类型与可变性不够——把
  // `G_FUEL` 的初值从 1000 改成 1_000_000 仍是合法模块，但实例化预算
  // （尤其是 start function 阶段）已经与收据不符。与收据数值的绑定在 V4。
  match global_init_const(m, abi.fuel_global) {
    Some((ty, v)) =>
      if ty.to_int() != 0x7E {
        violations.push({
          code: "VF-105",
          func: -1,
          offset: -1,
          message: "G_FUEL initializer is not i64.const",
        })
      } else if v < 0L || v > 4611686018427387903L {
        violations.push({
          code: "VF-105",
          func: -1,
          offset: -1,
          message: "G_FUEL initial value must be in [0, 2^62 - 1], got " +
          v.to_string(),
        })
      }
    None =>
      violations.push({
        code: "VF-105",
        func: -1,
        offset: -1,
        message: "G_FUEL initializer is not a single i64.const",
      })
  }
  match global_init_const(m, abi.status_global) {
    Some((ty, v)) =>
      if ty.to_int() != 0x7F {
        violations.push({
          code: "VF-105",
          func: -1,
          offset: -1,
          message: "G_STATUS initializer is not i32.const",
        })
      } else if v != 0L {
        violations.push({
          code: "VF-105",
          func: -1,
          offset: -1,
          message: "G_STATUS must initialize to 0, got " + v.to_string(),
        })
      }
    None =>
      violations.push({
        code: "VF-105",
        func: -1,
        offset: -1,
        message: "G_STATUS initializer is not a single i32.const",
      })
  }
  // ABI 导出必须指向规范 Helper，不能重指到同签名的原函数。
  if !abi.layout_ok {
    violations.push({
      code: "VF-102",
      func: -1,
      offset: -1,
      message: "ABI export does not target its canonical helper",
    })
  }
  if !abi.helper_types_ok {
    violations.push({
      code: "VF-102",
      func: abi.exhaust_func,
      offset: -1,
      message: "helper function type mismatch",
    })
  }
  if !abi.helper_locals_ok {
    violations.push({
      code: "VF-102",
      func: abi.exhaust_func,
      offset: -1,
      message: "helper locals declaration mismatch",
    })
  }
  // 辅助函数体必须与模板逐指令一致（VF-102）
  if !abi.exhaust_body_ok {
    violations.push({
      code: "VF-102",
      func: abi.exhaust_func,
      offset: -1,
      message: "F_EXHAUST body mismatch",
    })
  }
  if !abi.fuel_get_body_ok {
    violations.push({
      code: "VF-102",
      func: abi.fuel_get,
      offset: -1,
      message: "fuel_get body mismatch",
    })
  }
  if !abi.fuel_set_body_ok {
    violations.push({
      code: "VF-102",
      func: abi.fuel_set,
      offset: -1,
      message: "fuel_set body mismatch",
    })
  }
  if !abi.status_body_ok {
    violations.push({
      code: "VF-102",
      func: abi.status,
      offset: -1,
      message: "status body mismatch",
    })
  }
  // 动态辅助函数：形态与费率常量都必须是规范值。
  //
  // 之前这里只算了 `*_body_ok` 却从没判断——于是篡改一个动态辅助函数
  // （例如把 `memory.grow` 的 200+8192×Δ 改成只扣 1，或删掉辅助调用）
  // 能通过 V1，而 V2 只核对分段金额、不核对运行时动态计费。
  if !abi.dyn_grow_rate_ok {
    violations.push({
      code: "VF-102",
      func: abi.dyn_grow,
      offset: -1,
      message: "F_DYN_GROW rate constant mismatch",
    })
  } else if !abi.dyn_grow_body_ok {
    violations.push({
      code: "VF-102",
      func: abi.dyn_grow,
      offset: -1,
      message: "F_DYN_GROW body mismatch",
    })
  }
  if !abi.dyn_bulk8_rate_ok {
    violations.push({
      code: "VF-102",
      func: abi.dyn_bulk8,
      offset: -1,
      message: "F_DYN_BULK8 rate constant mismatch",
    })
  } else if !abi.dyn_bulk8_body_ok {
    violations.push({
      code: "VF-102",
      func: abi.dyn_bulk8,
      offset: -1,
      message: "F_DYN_BULK8 body mismatch",
    })
  }
  // threads 提案的 shared 线性内存不在 LFS-1 支持范围内（fail-closed）。
  check_no_shared_memory(m, violations)
  if !abi.dyn_bulk1_rate_ok {
    violations.push({
      code: "VF-102",
      func: abi.dyn_bulk1,
      offset: -1,
      message: "F_DYN_BULK1 rate constant mismatch",
    })
  } else if !abi.dyn_bulk1_body_ok {
    violations.push({
      code: "VF-102",
      func: abi.dyn_bulk1,
      offset: -1,
      message: "F_DYN_BULK1 body mismatch",
    })
  }
}

///|
/// 拒绝 threads 提案的 shared 线性内存（limits flags bit 1）与畸形内存节。
fn check_no_shared_memory(
  m : @wasm.Module,
  violations : Array[Violation],
) -> Unit {
  for imp in m.imports {
    if imp.kind == 0x02 &&
      imp.desc.length() > 0 &&
      (imp.desc[0].to_int() & 0x02) != 0 {
      violations.push({
        code: "VF-101",
        func: -1,
        offset: -1,
        message: "shared linear memory import is not supported",
      })
    }
  }
  for (id, payload) in m.passthrough {
    if id == @wasm.SEC_MEMORY {
      let r = @wasm.Reader::new(payload)
      let n = @wasm.u32_index(@wasm.read_uleb32(r)) catch {
        _ => {
          violations.push({
            code: "VF-101",
            func: -1,
            offset: -1,
            message: "malformed memory section count",
          })
          return
        }
      }
      let mut i = 0
      while i < n {
        let flags = r.read_byte().to_int() catch {
            _ => {
              violations.push({
                code: "VF-101",
                func: -1,
                offset: -1,
                message: "truncated memory limits flags",
              })
              return
            }
          }
        if (flags & 0x02) != 0 {
          violations.push({
            code: "VF-101",
            func: -1,
            offset: -1,
            message: "shared linear memory is not supported",
          })
        }
        let _ = @wasm.read_uleb32(r) catch {
          _ => {
            violations.push({
              code: "VF-101",
              func: -1,
              offset: -1,
              message: "malformed memory limits min",
            })
            return
          }
        }
        if (flags & 0x01) != 0 {
          let _ = @wasm.read_uleb32(r) catch {
            _ => {
              violations.push({
                code: "VF-101",
                func: -1,
                offset: -1,
                message: "malformed memory limits max",
              })
              return
            }
          }
        }
        i = i + 1
      }
    }
  }
}

///|
/// 导出函数的类型是否等于给定类型字节。
fn export_signature_ok(
  m : @wasm.Module,
  func_index : Int32,
  want : Bytes,
) -> Bool {
  let n_imp_f = m.imported_func_count()
  if func_index < n_imp_f {
    // 导入函数：类型索引记录在 imports 中
    let mut k = 0
    for imp in m.imports {
      if imp.kind == 0x00 {
        if k == func_index {
          match imp.func_type_index() {
            Some(idx) =>
              if idx >= 0 && idx < m.types.length() {
                return m.types[idx] == want
              }
            None => ()
          }
        }
        k = k + 1
      }
    }
    false
  } else {
    let local_idx = func_index - n_imp_f
    if local_idx < 0 || local_idx >= m.funcs.length() {
      return false
    }
    let t = m.funcs[local_idx]
    if t >= 0 && t < m.types.length() {
      m.types[t] == want
    } else {
      false
    }
  }
}

///|
/// 解析一个全局条目的初始化表达式，要求它是**单条常量指令 + end**。
///
/// 返回 `(valtype, 常量值)`。`global.get`、复合表达式、类型不符都会失败。
fn parse_global_init(entry : Bytes) -> (Byte, Int64) raise @wasm.LfError {
  let r = @wasm.Reader::new(entry)
  let ty = r.read_byte()
  let _mut = r.read_byte()
  let op = r.read_byte()
  let v = if op.to_int() == 0x42 {
    @wasm.read_sleb64(r)
  } else if op.to_int() == 0x41 {
    @wasm.read_sleb32(r).to_int64()
  } else {
    raise @wasm.LfError::Malformed("global initializer is not a constant", 0)
  }
  let endb = r.read_byte()
  if endb.to_int() != 0x0B {
    raise @wasm.LfError::Malformed("global initializer missing end", 0)
  }
  if !r.at_end() {
    raise @wasm.LfError::Malformed("global initializer has trailing bytes", 0)
  }
  (ty, v)
}

///|
/// 取某个全局的初始化常量；不存在、是导入全局或形态不对时返回 `None`。
fn global_init_const(m : @wasm.Module, global_index : Int32) -> (Byte, Int64)? {
  let n_imp_g = m.imported_global_count()
  if global_index < n_imp_g {
    return None
  }
  let local_idx = global_index - n_imp_g
  if local_idx < 0 || local_idx >= m.globals.length() {
    return None
  }
  let g = m.globals[local_idx]
  let r = try parse_global_init(g) catch {
    _ => return None
  } noraise {
    v => Some(v)
  }
  r
}

///|
/// 全局条目是否为指定类型且可变。
fn global_ok(m : @wasm.Module, global_index : Int32, want_type : Byte) -> Bool {
  let n_imp_g = m.imported_global_count()
  if global_index < n_imp_g {
    return false
  }
  let local_idx = global_index - n_imp_g
  if local_idx < 0 || local_idx >= m.globals.length() {
    return false
  }
  let g = m.globals[local_idx]
  if g.length() < 2 {
    return false
  }
  g[0] == want_type && g[1] == b'\x01'
}
