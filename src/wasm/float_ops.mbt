///|
/// IEEE-754 浮点操作码分类表（LFS-2 Determinism Sanitizer，Doc 03 §2.3）。
///
/// Wasm 规范规定：算术浮点操作产生 NaN 时，符号位与 payload 位是未指定的，
/// 不同 CPU/引擎会产出不同比特模式。本表把 Core 浮点操作码严格分成 A–E 类：
/// 只有 A（f32 算术/舍入/降级）与 B（f64 算术/舍入/提升）需要 NaN 规范化；
/// 位精确定义的 abs/neg/copysign（C 类）、整数转换（D 类）、常量/加载/重解释
/// （E 类）一律保持原比特，绝不能包裹规范化函数。
///
/// 分类是**协议的一部分**：插桩器、优化器与验证器必须从同一张表读取，
/// 否则 V2/V3 的模板比对会失配。

///|
/// 规范 Quiet NaN 的 f32 位模式（正号、payload = 0）。
pub const CANON_NAN_F32_BITS : Int32 = 0x7FC00000

///|
/// 规范 Quiet NaN 的 f64 位模式（正号、payload = 0）。
pub const CANON_NAN_F64_BITS : Int64 = 0x7FF8000000000000L

///|
/// 浮点操作码的语义分类。
#derive(Eq)
pub(all) enum FloatOpClass {
  /// A 类：f32 算术与舍入，结果 NaN 必须规范化
  ArithF32
  /// B 类：f64 算术与舍入，结果 NaN 必须规范化
  ArithF64
  /// C 类：逐比特精确定义的 abs / neg / copysign，绝不规范化
  BitExact
  /// D 类：整数转浮点，结果永不为 NaN
  IntConvert
  /// E 类：常量、加载、位重解释，必须忠实保留输入位模式
  Passthrough
  /// 浮点比较：对所有 NaN payload 产出相同的 i32 布尔值
  FloatCmp
  /// 浮点存储、位重解释为整数、截断转换
  FloatStoreOrReinterpret
  /// 不是浮点相关操作码
  NonFloat
}

///|
/// 分类的稳定名称，供报告与诊断使用。
pub fn FloatOpClass::name(self : FloatOpClass) -> String {
  match self {
    FloatOpClass::ArithF32 => "arith_f32"
    FloatOpClass::ArithF64 => "arith_f64"
    FloatOpClass::BitExact => "bit_exact"
    FloatOpClass::IntConvert => "int_convert"
    FloatOpClass::Passthrough => "passthrough"
    FloatOpClass::FloatCmp => "float_cmp"
    FloatOpClass::FloatStoreOrReinterpret => "float_store_or_reinterpret"
    FloatOpClass::NonFloat => "non_float"
  }
}

///|
/// 按规范操作码分类。操作码空间与 [`OpInfo::opcode`] 一致：单字节指令取其值，
/// 0xFC 前缀指令取 `0xFC00 + 子操作码`。
pub fn classify_float_op(opcode : Int32) -> FloatOpClass {
  // A 类：f32.ceil .. f32.max（0x8D..0x97）+ f32.demote_f64（0xB6）
  if (opcode >= 0x8D && opcode <= 0x97) || opcode == 0xB6 {
    return FloatOpClass::ArithF32
  }
  // B 类：f64.ceil .. f64.max（0x9B..0xA5）+ f64.promote_f32（0xBB）
  if (opcode >= 0x9B && opcode <= 0xA5) || opcode == 0xBB {
    return FloatOpClass::ArithF64
  }
  // C 类：abs / neg / copysign
  if opcode == 0x8B ||
    opcode == 0x8C ||
    opcode == 0x98 ||
    opcode == 0x99 ||
    opcode == 0x9A ||
    opcode == 0xA6 {
    return FloatOpClass::BitExact
  }
  // D 类：整数转浮点（f32/f64.convert_i32/i64_s/u）
  if (opcode >= 0xB2 && opcode <= 0xB5) || (opcode >= 0xB7 && opcode <= 0xBA) {
    return FloatOpClass::IntConvert
  }
  // E 类：常量、加载、位重解释
  if opcode == 0x43 ||
    opcode == 0x44 ||
    opcode == 0x2A ||
    opcode == 0x2B ||
    opcode == 0xBE ||
    opcode == 0xBF {
    return FloatOpClass::Passthrough
  }
  // 浮点比较
  if (opcode >= 0x5B && opcode <= 0x60) || (opcode >= 0x61 && opcode <= 0x66) {
    return FloatOpClass::FloatCmp
  }
  // 存储 / 重解释为整数 / 截断转换 / 饱和截断
  if opcode == 0x38 ||
    opcode == 0x39 ||
    opcode == 0xBC ||
    opcode == 0xBD ||
    (opcode >= 0xA8 && opcode <= 0xAB) ||
    (opcode >= 0xAE && opcode <= 0xB1) ||
    (opcode >= 0xFC00 && opcode <= 0xFC07) {
    return FloatOpClass::FloatStoreOrReinterpret
  }
  FloatOpClass::NonFloat
}

///|
/// 该 f32 结果是否必须经过 `$__lf_canon_f32` 规范化。
pub fn needs_nan_canon_f32(opcode : Int32) -> Bool {
  classify_float_op(opcode) == FloatOpClass::ArithF32
}

///|
/// 该 f64 结果是否必须经过 `$__lf_canon_f64` 规范化。
pub fn needs_nan_canon_f64(opcode : Int32) -> Bool {
  classify_float_op(opcode) == FloatOpClass::ArithF64
}

///|
/// 是否属于任一浮点相关操作码（A–E、比较、存储/重解释）。
pub fn is_float_opcode(opcode : Int32) -> Bool {
  classify_float_op(opcode) != FloatOpClass::NonFloat
}

///|
/// 是否为浮点比较指令（输出确定性 i32 布尔值）。
pub fn is_float_cmp(opcode : Int32) -> Bool {
  classify_float_op(opcode) == FloatOpClass::FloatCmp
}
