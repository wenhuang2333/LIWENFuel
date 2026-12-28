///|
/// 支持的操作码表。表驱动解码、编码与成本（DOC-06 §6.1）。
///
/// 表中不含 SIMD（0xFD）、原子（0xFE）、GC（0xFB）、异常处理前缀——
/// 这些在解码阶段被 fail-closed 拒绝（FR-02、LFS-1 §4.10）。
///
/// 成本类别对应 LFS-1 §4.5：
/// - K0 结构（nop/block/loop/else/end）
/// - K1 简单算术与存取
/// - K2 控制流、整数乘、浮点加减
/// - K3 访存、重运算
/// - K4 调用与查询
/// - K5 重指令
/// - K6 动态成本
pub fn op_table() -> Array[OpInfo] {
  let t : Array[OpInfo] = []
  // ---- K0 结构 ----
  t.push({
    name: "unreachable",
    opcode: 0x00,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "nop",
    opcode: 0x01,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K0,
  })
  t.push({
    name: "block",
    opcode: 0x02,
    imm: ImmKind::BlockType,
    feature: Feature::Mvp,
    class: CostClass::K0,
  })
  t.push({
    name: "loop",
    opcode: 0x03,
    imm: ImmKind::BlockType,
    feature: Feature::Mvp,
    class: CostClass::K0,
  })
  t.push({
    name: "if",
    opcode: 0x04,
    imm: ImmKind::BlockType,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "else",
    opcode: 0x05,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K0,
  })
  t.push({
    name: "end",
    opcode: 0x0B,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K0,
  })
  // ---- 控制流 ----
  t.push({
    name: "br",
    opcode: 0x0C,
    imm: ImmKind::Idx,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "br_if",
    opcode: 0x0D,
    imm: ImmKind::Idx,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "br_table",
    opcode: 0x0E,
    imm: ImmKind::BrTable,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "return",
    opcode: 0x0F,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "call",
    opcode: 0x10,
    imm: ImmKind::Idx,
    feature: Feature::Mvp,
    class: CostClass::K4,
  })
  t.push({
    name: "call_indirect",
    opcode: 0x11,
    imm: ImmKind::Special,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "return_call",
    opcode: 0x12,
    imm: ImmKind::Idx,
    feature: Feature::TailCall,
    class: CostClass::K5,
  })
  t.push({
    name: "return_call_indirect",
    opcode: 0x13,
    imm: ImmKind::Special,
    feature: Feature::TailCall,
    class: CostClass::K5,
  })
  // typed function references：call_ref / return_call_ref（类型索引立即数）。
  // 当前 fail-closed：解码后由验证阶段以 LF-E002 拒绝（特性未实现）。
  t.push({
    name: "call_ref",
    opcode: 0x14,
    imm: ImmKind::Idx,
    feature: Feature::TypedFuncRef,
    class: CostClass::K5,
  })
  t.push({
    name: "return_call_ref",
    opcode: 0x15,
    imm: ImmKind::Idx,
    feature: Feature::TypedFuncRef,
    class: CostClass::K5,
  })
  // ---- 参数与变量 ----
  t.push({
    name: "drop",
    opcode: 0x1A,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "select",
    opcode: 0x1B,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  // select 带类型立即数（多值）：立即数是 vec(valtype)
  t.push({
    name: "select_t",
    opcode: 0x1C,
    imm: ImmKind::SelectT,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "local.get",
    opcode: 0x20,
    imm: ImmKind::Idx,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "local.set",
    opcode: 0x21,
    imm: ImmKind::Idx,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "local.tee",
    opcode: 0x22,
    imm: ImmKind::Idx,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "global.get",
    opcode: 0x23,
    imm: ImmKind::Idx,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "global.set",
    opcode: 0x24,
    imm: ImmKind::Idx,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "table.get",
    opcode: 0x25,
    imm: ImmKind::Idx,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "table.set",
    opcode: 0x26,
    imm: ImmKind::Idx,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  // ---- 内存加载 ----
  t.push({
    name: "i32.load",
    opcode: 0x28,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.load",
    opcode: 0x29,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f32.load",
    opcode: 0x2A,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f64.load",
    opcode: 0x2B,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.load8_s",
    opcode: 0x2C,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.load8_u",
    opcode: 0x2D,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.load16_s",
    opcode: 0x2E,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.load16_u",
    opcode: 0x2F,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.load8_s",
    opcode: 0x30,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.load8_u",
    opcode: 0x31,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.load16_s",
    opcode: 0x32,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.load16_u",
    opcode: 0x33,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.load32_s",
    opcode: 0x34,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.load32_u",
    opcode: 0x35,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  // ---- 内存存储 ----
  t.push({
    name: "i32.store",
    opcode: 0x36,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.store",
    opcode: 0x37,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f32.store",
    opcode: 0x38,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f64.store",
    opcode: 0x39,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.store8",
    opcode: 0x3A,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.store16",
    opcode: 0x3B,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.store8",
    opcode: 0x3C,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.store16",
    opcode: 0x3D,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.store32",
    opcode: 0x3E,
    imm: ImmKind::MemArg,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  // ---- 内存查询与增长 ----
  t.push({
    name: "memory.size",
    opcode: 0x3F,
    imm: ImmKind::MemIdx,
    feature: Feature::Mvp,
    class: CostClass::K4,
  })
  t.push({
    name: "memory.grow",
    opcode: 0x40,
    imm: ImmKind::MemIdx,
    feature: Feature::Mvp,
    class: CostClass::K6,
  })
  // ---- 常量 ----
  t.push({
    name: "i32.const",
    opcode: 0x41,
    imm: ImmKind::I32,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.const",
    opcode: 0x42,
    imm: ImmKind::I64,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "f32.const",
    opcode: 0x43,
    imm: ImmKind::F32,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "f64.const",
    opcode: 0x44,
    imm: ImmKind::F64,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  // ---- i32 比较 ----
  t.push({
    name: "i32.eqz",
    opcode: 0x45,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.eq",
    opcode: 0x46,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.ne",
    opcode: 0x47,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.lt_s",
    opcode: 0x48,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.lt_u",
    opcode: 0x49,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.gt_s",
    opcode: 0x4A,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.gt_u",
    opcode: 0x4B,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.le_s",
    opcode: 0x4C,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.le_u",
    opcode: 0x4D,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.ge_s",
    opcode: 0x4E,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.ge_u",
    opcode: 0x4F,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  // ---- i64 比较 ----
  t.push({
    name: "i64.eqz",
    opcode: 0x50,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.eq",
    opcode: 0x51,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.ne",
    opcode: 0x52,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.lt_s",
    opcode: 0x53,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.lt_u",
    opcode: 0x54,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.gt_s",
    opcode: 0x55,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.gt_u",
    opcode: 0x56,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.le_s",
    opcode: 0x57,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.le_u",
    opcode: 0x58,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.ge_s",
    opcode: 0x59,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.ge_u",
    opcode: 0x5A,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  // ---- 浮点比较 ----
  t.push({
    name: "f32.eq",
    opcode: 0x5B,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.ne",
    opcode: 0x5C,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.lt",
    opcode: 0x5D,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.gt",
    opcode: 0x5E,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.le",
    opcode: 0x5F,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.ge",
    opcode: 0x60,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.eq",
    opcode: 0x61,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.ne",
    opcode: 0x62,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.lt",
    opcode: 0x63,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.gt",
    opcode: 0x64,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.le",
    opcode: 0x65,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.ge",
    opcode: 0x66,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  // ---- i32 算术 ----
  t.push({
    name: "i32.clz",
    opcode: 0x67,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.ctz",
    opcode: 0x68,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.popcnt",
    opcode: 0x69,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.add",
    opcode: 0x6A,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.sub",
    opcode: 0x6B,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.mul",
    opcode: 0x6C,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "i32.div_s",
    opcode: 0x6D,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "i32.div_u",
    opcode: 0x6E,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "i32.rem_s",
    opcode: 0x6F,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "i32.rem_u",
    opcode: 0x70,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "i32.and",
    opcode: 0x71,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.or",
    opcode: 0x72,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.xor",
    opcode: 0x73,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.shl",
    opcode: 0x74,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.shr_s",
    opcode: 0x75,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.shr_u",
    opcode: 0x76,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.rotl",
    opcode: 0x77,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.rotr",
    opcode: 0x78,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  // ---- i64 算术 ----
  t.push({
    name: "i64.clz",
    opcode: 0x79,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.ctz",
    opcode: 0x7A,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.popcnt",
    opcode: 0x7B,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.add",
    opcode: 0x7C,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.sub",
    opcode: 0x7D,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.mul",
    opcode: 0x7E,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "i64.div_s",
    opcode: 0x7F,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "i64.div_u",
    opcode: 0x80,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "i64.rem_s",
    opcode: 0x81,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "i64.rem_u",
    opcode: 0x82,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "i64.and",
    opcode: 0x83,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.or",
    opcode: 0x84,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.xor",
    opcode: 0x85,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.shl",
    opcode: 0x86,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.shr_s",
    opcode: 0x87,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.shr_u",
    opcode: 0x88,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.rotl",
    opcode: 0x89,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.rotr",
    opcode: 0x8A,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  // ---- f32 ----
  t.push({
    name: "f32.abs",
    opcode: 0x8B,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.neg",
    opcode: 0x8C,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.ceil",
    opcode: 0x8D,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.floor",
    opcode: 0x8E,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.trunc",
    opcode: 0x8F,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.nearest",
    opcode: 0x90,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.sqrt",
    opcode: 0x91,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "f32.add",
    opcode: 0x92,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.sub",
    opcode: 0x93,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.mul",
    opcode: 0x94,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f32.div",
    opcode: 0x95,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "f32.min",
    opcode: 0x96,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.max",
    opcode: 0x97,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f32.copysign",
    opcode: 0x98,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  // ---- f64 ----
  t.push({
    name: "f64.abs",
    opcode: 0x99,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.neg",
    opcode: 0x9A,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.ceil",
    opcode: 0x9B,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.floor",
    opcode: 0x9C,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.trunc",
    opcode: 0x9D,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.nearest",
    opcode: 0x9E,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.sqrt",
    opcode: 0x9F,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "f64.add",
    opcode: 0xA0,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.sub",
    opcode: 0xA1,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.mul",
    opcode: 0xA2,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f64.div",
    opcode: 0xA3,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K5,
  })
  t.push({
    name: "f64.min",
    opcode: 0xA4,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.max",
    opcode: 0xA5,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  t.push({
    name: "f64.copysign",
    opcode: 0xA6,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K2,
  })
  // ---- 转换 ----
  t.push({
    name: "i32.wrap_i64",
    opcode: 0xA7,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.trunc_f32_s",
    opcode: 0xA8,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.trunc_f32_u",
    opcode: 0xA9,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.trunc_f64_s",
    opcode: 0xAA,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.trunc_f64_u",
    opcode: 0xAB,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.extend_i32_s",
    opcode: 0xAC,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.extend_i32_u",
    opcode: 0xAD,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.trunc_f32_s",
    opcode: 0xAE,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.trunc_f32_u",
    opcode: 0xAF,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.trunc_f64_s",
    opcode: 0xB0,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.trunc_f64_u",
    opcode: 0xB1,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f32.convert_i32_s",
    opcode: 0xB2,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f32.convert_i32_u",
    opcode: 0xB3,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f32.convert_i64_s",
    opcode: 0xB4,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f32.convert_i64_u",
    opcode: 0xB5,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f32.demote_f64",
    opcode: 0xB6,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f64.convert_i32_s",
    opcode: 0xB7,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f64.convert_i32_u",
    opcode: 0xB8,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f64.convert_i64_s",
    opcode: 0xB9,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f64.convert_i64_u",
    opcode: 0xBA,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "f64.promote_f32",
    opcode: 0xBB,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.reinterpret_f32",
    opcode: 0xBC,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.reinterpret_f64",
    opcode: 0xBD,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "f32.reinterpret_i32",
    opcode: 0xBE,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  t.push({
    name: "f64.reinterpret_i64",
    opcode: 0xBF,
    imm: ImmKind::None,
    feature: Feature::Mvp,
    class: CostClass::K1,
  })
  // ---- 符号扩展 ----
  t.push({
    name: "i32.extend8_s",
    opcode: 0xC0,
    imm: ImmKind::None,
    feature: Feature::SignExt,
    class: CostClass::K1,
  })
  t.push({
    name: "i32.extend16_s",
    opcode: 0xC1,
    imm: ImmKind::None,
    feature: Feature::SignExt,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.extend8_s",
    opcode: 0xC2,
    imm: ImmKind::None,
    feature: Feature::SignExt,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.extend16_s",
    opcode: 0xC3,
    imm: ImmKind::None,
    feature: Feature::SignExt,
    class: CostClass::K1,
  })
  t.push({
    name: "i64.extend32_s",
    opcode: 0xC4,
    imm: ImmKind::None,
    feature: Feature::SignExt,
    class: CostClass::K1,
  })
  // ---- 引用类型 ----
  t.push({
    name: "ref.null",
    opcode: 0xD0,
    imm: ImmKind::Special,
    feature: Feature::RefTypes,
    class: CostClass::K1,
  })
  t.push({
    name: "ref.is_null",
    opcode: 0xD1,
    imm: ImmKind::None,
    feature: Feature::RefTypes,
    class: CostClass::K1,
  })
  t.push({
    name: "ref.func",
    opcode: 0xD2,
    imm: ImmKind::Idx,
    feature: Feature::RefTypes,
    class: CostClass::K3,
  })
  // 扩展引用类型（D07）：ref.eq / ref.as_non_null / br_on_null / br_on_non_null。
  // 前两个无立即数；br_on_* 带一个标签索引。
  t.push({
    name: "ref.eq",
    opcode: 0xD3,
    imm: ImmKind::None,
    feature: Feature::RefTypesExt,
    class: CostClass::K1,
  })
  t.push({
    name: "ref.as_non_null",
    opcode: 0xD4,
    imm: ImmKind::None,
    feature: Feature::RefTypesExt,
    class: CostClass::K1,
  })
  t.push({
    name: "br_on_null",
    opcode: 0xD5,
    imm: ImmKind::Idx,
    feature: Feature::RefTypesExt,
    class: CostClass::K2,
  })
  t.push({
    name: "br_on_non_null",
    opcode: 0xD6,
    imm: ImmKind::Idx,
    feature: Feature::RefTypesExt,
    class: CostClass::K2,
  })
  // ---- 0xFC 前缀：饱和转换、批量内存 ----
  t.push({
    name: "i32.trunc_sat_f32_s",
    opcode: 0xFC00,
    imm: ImmKind::None,
    feature: Feature::SatConv,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.trunc_sat_f32_u",
    opcode: 0xFC01,
    imm: ImmKind::None,
    feature: Feature::SatConv,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.trunc_sat_f64_s",
    opcode: 0xFC02,
    imm: ImmKind::None,
    feature: Feature::SatConv,
    class: CostClass::K3,
  })
  t.push({
    name: "i32.trunc_sat_f64_u",
    opcode: 0xFC03,
    imm: ImmKind::None,
    feature: Feature::SatConv,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.trunc_sat_f32_s",
    opcode: 0xFC04,
    imm: ImmKind::None,
    feature: Feature::SatConv,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.trunc_sat_f32_u",
    opcode: 0xFC05,
    imm: ImmKind::None,
    feature: Feature::SatConv,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.trunc_sat_f64_s",
    opcode: 0xFC06,
    imm: ImmKind::None,
    feature: Feature::SatConv,
    class: CostClass::K3,
  })
  t.push({
    name: "i64.trunc_sat_f64_u",
    opcode: 0xFC07,
    imm: ImmKind::None,
    feature: Feature::SatConv,
    class: CostClass::K3,
  })
  t.push({
    name: "memory.init",
    opcode: 0xFC08,
    imm: ImmKind::DataIdx,
    feature: Feature::BulkMem,
    class: CostClass::K6,
  })
  t.push({
    name: "data.drop",
    opcode: 0xFC09,
    imm: ImmKind::Idx,
    feature: Feature::BulkMem,
    class: CostClass::K4,
  })
  t.push({
    name: "memory.copy",
    opcode: 0xFC0A,
    imm: ImmKind::Mem2,
    feature: Feature::BulkMem,
    class: CostClass::K6,
  })
  t.push({
    name: "memory.fill",
    opcode: 0xFC0B,
    imm: ImmKind::MemFill,
    feature: Feature::BulkMem,
    class: CostClass::K6,
  })
  t.push({
    name: "table.init",
    opcode: 0xFC0C,
    imm: ImmKind::ElemIdx,
    feature: Feature::BulkMem,
    class: CostClass::K6,
  })
  t.push({
    name: "elem.drop",
    opcode: 0xFC0D,
    imm: ImmKind::Idx,
    feature: Feature::BulkMem,
    class: CostClass::K4,
  })
  t.push({
    name: "table.copy",
    opcode: 0xFC0E,
    imm: ImmKind::Table2,
    feature: Feature::BulkMem,
    class: CostClass::K6,
  })
  t.push({
    name: "table.grow",
    opcode: 0xFC0F,
    imm: ImmKind::Idx,
    feature: Feature::BulkMem,
    class: CostClass::K6,
  })
  t.push({
    name: "table.size",
    opcode: 0xFC10,
    imm: ImmKind::Idx,
    feature: Feature::BulkMem,
    class: CostClass::K4,
  })
  t.push({
    name: "table.fill",
    opcode: 0xFC11,
    imm: ImmKind::Idx,
    feature: Feature::BulkMem,
    class: CostClass::K6,
  })
  t
}

///|
/// 助记名查表：只查名称、不建索引，避免每个指令片段重建 64 KiB 索引表（O10）。
fn mnemonic_of(opcode : Int32) -> String {
  for info in op_table() {
    if info.opcode == opcode {
      return info.name
    }
  }
  "?"
}

///|
/// 操作码的助记名；未知操作码返回 `"?"`。
pub fn opcode_name(opcode : Int32) -> String {
  mnemonic_of(opcode)
}
