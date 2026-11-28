///|
/// 验证器识别出的 ABI。
pub struct Abi {
  /// 三个导出是否齐全且签名正确
  constants_ok : Bool
  /// `G_FUEL` 全局索引
  fuel_global : Int
  /// `G_STATUS` 全局索引
  status_global : Int
  /// `F_EXHAUST` 函数索引
  exhaust_func : Int
  /// 动态辅助函数索引
  dyn_grow : Int
  dyn_bulk8 : Int
  dyn_bulk1 : Int
  /// ABI 导出的函数索引
  fuel_get : Int
  fuel_set : Int
  status : Int
  /// 每个辅助函数的规范体是否一致
  exhaust_body_ok : Bool
  fuel_get_body_ok : Bool
  fuel_set_body_ok : Bool
  status_body_ok : Bool
  dyn_grow_body_ok : Bool
  dyn_bulk8_body_ok : Bool
  dyn_bulk1_body_ok : Bool
  /// 动态辅助函数里的费率常量是否等于 cost-v1 声明的值。
  ///
  /// 只比形态是不够的：把 `i64.const 100` 改成 0 或 1，指令序列一模一样，
  /// 但计费已经错了。因此把常量也纳入 V1。
  dyn_grow_rate_ok : Bool
  dyn_bulk8_rate_ok : Bool
  dyn_bulk1_rate_ok : Bool
}

///|
/// 规范体的逐指令签名：操作码与立即数种类的组合。
///
/// 验证器**不依赖** instrument 包（红线 4、ADR-008），因此这里独立写出
/// 每条辅助函数的期望形态（LFS-1 §4.6）。
fn instr_sig(opcode : Int, imm : @wasm.Imm) -> String {
  let imm_sig = match imm {
    @wasm.Imm::None => "n"
    @wasm.Imm::Idx(_) => "idx"
    @wasm.Imm::Idx2(_, _) => "idx2"
    @wasm.Imm::I32(_) => "i32"
    @wasm.Imm::I64(_) => "i64"
    @wasm.Imm::BlockType(_) => "bt"
    @wasm.Imm::MemArg(_, _) => "memarg"
    _ => "other"
  }
  opcode.to_string() + ":" + imm_sig
}

///|
/// 抽取函数体的签名序列（不含末尾 `end`）。
fn sigs(instrs : Array[@wasm.Instr]) -> Array[String] {
  let out = []
  let mut i = 0
  let n = if instrs.length() > 0 && instrs[instrs.length() - 1].opcode == 0x0B {
    instrs.length() - 1
  } else {
    instrs.length()
  }
  while i < n {
    out.push(instr_sig(instrs[i].opcode, instrs[i].imm))
    i = i + 1
  }
  out
}

///|
/// 期望：`F_EXHAUST` = i32.const / global.set / unreachable。
fn expect_exhaust() -> Array[String] {
  ["65:i32", "36:idx", "0:n"]
}

///|
/// 期望：`__lf_fuel_get` = global.get。
fn expect_fuel_get() -> Array[String] {
  ["35:idx"]
}

///|
/// 期望：`__lf_status` = global.get。
fn expect_status() -> Array[String] {
  ["35:idx"]
}

///|
/// 期望：`__lf_fuel_set` 的指令形态（LFS-1 §4.3 的 clamp 实现）。
fn expect_fuel_set() -> Array[String] {
  [
    "66:i64", "66:i64", "32:idx", "32:idx", "66:i64", "85:n", "27:n",
    "32:idx", "66:i64", "83:n", "27:n",
    "36:idx", "65:i32", "36:idx",
  ]
}

///|
/// 期望：`F_DYN_GROW` 的指令形态（LFS-1 §4.6）。
fn expect_dyn_grow() -> Array[String] {
  [
    "35:idx", "66:i64", "32:idx", "173:n", "66:i64", "126:n", "124:n",
    "125:n", "36:idx", "35:idx", "66:i64", "83:n", "4:bt", "16:idx", "11:n",
    "32:idx",
  ]
}

///|
/// 期望：`F_DYN_BULK8` 的指令形态。
fn expect_dyn_bulk8() -> Array[String] {
  [
    "35:idx", "66:i64", "32:idx", "173:n", "66:i64", "124:n", "66:i64",
    "136:n", "124:n", "125:n", "36:idx", "35:idx", "66:i64", "83:n",
    "4:bt", "16:idx", "11:n", "32:idx", "32:idx", "32:idx",
  ]
}

///|
/// 期望：`F_DYN_BULK1` 的指令形态。
fn expect_dyn_bulk1() -> Array[String] {
  [
    "35:idx", "66:i64", "32:idx", "173:n", "124:n", "125:n", "36:idx",
    "35:idx", "66:i64", "83:n", "4:bt", "16:idx", "11:n",
    "32:idx", "32:idx", "32:idx",
  ]
}

///|
/// 比较两个签名序列。
fn sigs_equal(a : Array[String], b : Array[String]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i in 0..<a.length() {
    if a[i] != b[i] {
      return false
    }
  }
  true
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
  let has_abi_funcs = n_f >= 7
  // 辅助函数索引：模块末尾 7 个
  let exhaust_func = if has_abi_funcs { n_f - 7 + m.imported_func_count() } else { -1 }
  let dyn_grow = if has_abi_funcs { n_f - 3 + m.imported_func_count() } else { -1 }
  let dyn_bulk8 = if has_abi_funcs { n_f - 2 + m.imported_func_count() } else { -1 }
  let dyn_bulk1 = if has_abi_funcs { n_f - 1 + m.imported_func_count() } else { -1 }
  let n_g = m.globals.length()
  let fuel_global = if n_g >= 2 { n_g - 2 + m.imported_global_count() } else { -1 }
  let status_global = if n_g >= 2 { n_g - 1 + m.imported_global_count() } else { -1 }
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
  }
  // 检查各辅助函数体
  let mut a = idx
  if has_abi_funcs {
    let base = m.funcs.length() - 7
    a = {
      ..a,
      exhaust_body_ok: body_matches(m.codes[base], expect_exhaust()),
      fuel_get_body_ok: body_matches(m.codes[base + 1], expect_fuel_get()),
      fuel_set_body_ok: body_matches(m.codes[base + 2], expect_fuel_set()),
      status_body_ok: body_matches(m.codes[base + 3], expect_status()),
      dyn_grow_body_ok: body_matches(m.codes[base + 4], expect_dyn_grow()),
      dyn_bulk8_body_ok: body_matches(m.codes[base + 5], expect_dyn_bulk8()),
      dyn_bulk1_body_ok: body_matches(m.codes[base + 6], expect_dyn_bulk1()),
      dyn_grow_rate_ok: dyn_rates_ok(m.codes[base + 4].instrs, "grow"),
      dyn_bulk8_rate_ok: dyn_rates_ok(m.codes[base + 5].instrs, "bulk8"),
      dyn_bulk1_rate_ok: dyn_rates_ok(m.codes[base + 6].instrs, "bulk1"),
    }
  }
  a
}

///|
/// 按名称查导出函数索引；不存在返回 -1。
fn find_export_func(m : @wasm.Module, name : String) -> Int {
  for e in m.exports {
    if e.name == name && e.kind == 0x00 {
      return e.index
    }
  }
  -1
}

///|
/// 函数体是否匹配给定签名序列。
fn body_matches(body : @wasm.FuncBody, expected : Array[String]) -> Bool {
  sigs_equal(sigs(body.instrs), expected)
}

///|
/// 函数体里第 `n` 个 `i64.const` 是否等于 `want`（0 起算）。
///
/// 用于核对动态辅助函数的费率常量。形态一致但常量被改写时，
/// 指令序列不变而计费已错，这是 VF-102 必须覆盖的变异。
fn nth_i64_const_is(instrs : Array[@wasm.Instr], n : Int, want : Int64) -> Bool {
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
    "grow" => {
      nth_i64_const_is(instrs, 0, (@cost.GROW_BASE).to_int64()) &&
      nth_i64_const_is(instrs, 1, (@cost.GROW_PER_PAGE).to_int64()) &&
      nth_i64_const_is(instrs, 2, 0L)
    }
    "bulk8" => {
      nth_i64_const_is(instrs, 0, (@cost.DYN_BASE).to_int64()) &&
      nth_i64_const_is(instrs, 1, 7L) &&
      nth_i64_const_is(instrs, 2, 3L) &&
      nth_i64_const_is(instrs, 3, 0L)
    }
    "bulk1" => {
      nth_i64_const_is(instrs, 0, (@cost.DYN_BASE).to_int64()) &&
      nth_i64_const_is(instrs, 1, 0L)
    }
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
    violations.push({ code: "VF-101", func: -1, offset: 0, message: "ABI export missing" })
    return
  }
  // 签名检查：从类型节取函数类型
  if !export_signature_ok(m, abi.fuel_get, b"\x60\x00\x01\x7e") {
    violations.push({ code: "VF-101", func: abi.fuel_get, offset: -1, message: "fuel_get signature mismatch" })
  }
  if !export_signature_ok(m, abi.fuel_set, b"\x60\x01\x7e\x00") {
    violations.push({ code: "VF-101", func: abi.fuel_set, offset: -1, message: "fuel_set signature mismatch" })
  }
  if !export_signature_ok(m, abi.status, b"\x60\x00\x01\x7f") {
    violations.push({ code: "VF-101", func: abi.status, offset: -1, message: "status signature mismatch" })
  }
  // 两个内部全局必须存在且为 mut
  if abi.fuel_global < 0 || abi.status_global < 0 {
    violations.push({ code: "VF-101", func: -1, offset: -1, message: "ABI globals missing" })
    return
  }
  if !global_ok(m, abi.fuel_global, b'\x7e') {
    violations.push({ code: "VF-101", func: -1, offset: -1, message: "G_FUEL type or mutability wrong" })
  }
  if !global_ok(m, abi.status_global, b'\x7f') {
    violations.push({ code: "VF-101", func: -1, offset: -1, message: "G_STATUS type or mutability wrong" })
  }
  // VF-105：初始化值必须是单条常量。只查类型与可变性不够——把
  // `G_FUEL` 的初值从 1000 改成 1_000_000 仍是合法模块，但实例化预算
  // （尤其是 start function 阶段）已经与收据不符。与收据数值的绑定在 V4。
  match global_init_const(m, abi.fuel_global) {
    Some((ty, _)) =>
      if ty.to_int() != 0x7E {
        violations.push({
          code: "VF-105",
          func: -1,
          offset: -1,
          message: "G_FUEL initializer is not i64.const",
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
  // 辅助函数体必须与模板逐字节一致（VF-102）
  if !abi.exhaust_body_ok {
    violations.push({ code: "VF-102", func: abi.exhaust_func, offset: -1, message: "F_EXHAUST body mismatch" })
  }
  if !abi.fuel_get_body_ok {
    violations.push({ code: "VF-102", func: abi.fuel_get, offset: -1, message: "fuel_get body mismatch" })
  }
  if !abi.fuel_set_body_ok {
    violations.push({ code: "VF-102", func: abi.fuel_set, offset: -1, message: "fuel_set body mismatch" })
  }
  if !abi.status_body_ok {
    violations.push({ code: "VF-102", func: abi.status, offset: -1, message: "status body mismatch" })
  }
  // 动态辅助函数：形态与费率常量都必须是规范值。
  //
  // 之前这里只算了 `*_body_ok` 却从没判断——于是篡改一个动态辅助函数
  // （例如把 `memory.grow` 的 200+8192×Δ 改成只扣 1，或删掉辅助调用）
  // 能通过 V1，而 V2 只核对分段金额、不核对运行时动态计费。
  if !abi.dyn_grow_body_ok {
    violations.push({ code: "VF-102", func: abi.dyn_grow, offset: -1, message: "F_DYN_GROW body mismatch" })
  } else if !abi.dyn_grow_rate_ok {
    violations.push({ code: "VF-102", func: abi.dyn_grow, offset: -1, message: "F_DYN_GROW rate constant mismatch" })
  }
  if !abi.dyn_bulk8_body_ok {
    violations.push({ code: "VF-102", func: abi.dyn_bulk8, offset: -1, message: "F_DYN_BULK8 body mismatch" })
  } else if !abi.dyn_bulk8_rate_ok {
    violations.push({ code: "VF-102", func: abi.dyn_bulk8, offset: -1, message: "F_DYN_BULK8 rate constant mismatch" })
  }
  if !abi.dyn_bulk1_body_ok {
    violations.push({ code: "VF-102", func: abi.dyn_bulk1, offset: -1, message: "F_DYN_BULK1 body mismatch" })
  } else if !abi.dyn_bulk1_rate_ok {
    violations.push({ code: "VF-102", func: abi.dyn_bulk1, offset: -1, message: "F_DYN_BULK1 rate constant mismatch" })
  }
}

///|
/// 导出函数的类型是否等于给定类型字节。
fn export_signature_ok(m : @wasm.Module, func_index : Int, want : Bytes) -> Bool {
  let n_imp_f = m.imported_func_count()
  if func_index < n_imp_f {
    // 导入函数：类型索引记录在 imports 中
    let mut k = 0
    for imp in m.imports {
      if imp.kind == 0x00 {
        if k == func_index {
          match imp.func_type_index() {
            Some(idx) => {
              if idx >= 0 && idx < m.types.length() {
                return m.types[idx] == want
              }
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
    (@wasm.read_sleb32(r)).to_int64()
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
fn global_init_const(m : @wasm.Module, global_index : Int) -> (Byte, Int64)? {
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
fn global_ok(m : @wasm.Module, global_index : Int, want_type : Byte) -> Bool {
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
