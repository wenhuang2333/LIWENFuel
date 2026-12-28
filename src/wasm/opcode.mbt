///|
/// Wasm 特性分类。用于 fail-closed 支持性判定（FR-02）与成本表完备性。
pub(all) enum Feature {
  /// MVP 核心
  Mvp
  /// 符号扩展（0xC0–0xC4）
  SignExt
  /// 饱和转换（0xFC 0–7）
  SatConv
  /// 批量内存（0xFC 8–17）
  BulkMem
  /// 引用类型（0xD0–0xD2）
  RefTypes
  /// 扩展引用类型（0xD3–0xD6：ref.eq / ref.as_non_null / br_on_null 等）
  RefTypesExt
  /// typed function references（0x14 call_ref / 0x15 return_call_ref）
  TypedFuncRef
  /// 异常处理（tag 导入、tag 段、throw/try）
  ExceptionHandling
  /// 尾调用（0x12/0x13）
  TailCall
}

///|
/// 立即数种类。决定解码器在操作码之后还要读多少字节。
pub(all) enum ImmKind {
  /// 无立即数
  None
  /// 一个 blocktype
  BlockType
  /// 一个 u32 索引
  Idx
  /// 一个 u32 索引加一个 u32 索引
  Idx2
  /// br_table：计数 + 计数个标签 + 默认标签
  BrTable
  /// 一个 i32 常量
  I32
  /// 一个 i64 常量
  I64
  /// 一个 f32 常量（4 字节）
  F32
  /// 一个 f64 常量（8 字节）
  F64
  /// 内存参数：对齐 + 偏移
  MemArg
  /// memory.size / memory.grow：一个内存索引
  MemIdx
  /// memory.fill：一个内存索引（易与 memory.copy 混淆：后者才是两个）
  MemFill
  /// memory.copy / memory.fill：两个内存索引
  Mem2
  /// memory.init：数据段索引 + 内存索引
  DataIdx
  /// table.copy：两个表索引
  Table2
  /// table.init：元素段索引 + 表索引
  ElemIdx
  /// 各操作码的专属立即数
  Special
  /// select 带类型立即数：vec(valtype)
  SelectT
}

///|
/// 成本类别，对应 LFS-1 §4.5 的 K0–K6。
pub(all) enum CostClass {
  /// K0 结构指令，成本 0
  K0
  /// K1 简单算术与存取
  K1
  /// K2 控制流、整数乘、浮点加减
  K2
  /// K3 访存、重运算
  K3
  /// K4 调用与查询
  K4
  /// K5 重指令
  K5
  /// K6 动态成本（成本取决于栈上操作数）
  K6
}

///|
/// 一个操作码的完整描述。解码、编码与成本三者共用这一张表（DOC-06 §6.1），
/// 因此成本完备性（FR-03）天然成立，任何新增操作码只改一处。
pub(all) struct OpInfo {
  /// 助记名，用于报告与错误信息
  name : String
  /// 规范操作码。单字节指令为其值；0xFC 前缀指令为 `0xFC00 + 子操作码`；
  /// 0xFD/0xFE/0xFB 前缀的指令不被支持（fail-closed），不出现在表中
  opcode : Int32
  /// 立即数种类
  imm : ImmKind
  /// 所属特性
  feature : Feature
  /// 成本类别
  class : CostClass
}

///|
/// 指令是否终结当前分段（LFS-1 §4.4.1 R2）。
///
/// 终结指令属于当前分段且是其最后一条，其后开启新分段。
pub fn OpInfo::is_terminator(self : OpInfo) -> Bool {
  match self.opcode {
    0x0C => true // br
    0x0D => true // br_if
    0x0E => true // br_table
    0x0F => true // return
    0x10 => false // call
    0x11 => false // call_indirect
    0x12 => true // return_call
    0x13 => true // return_call_indirect
    0x15 => true // return_call_ref
    0xD5 => true // br_on_null
    0xD6 => true // br_on_non_null
    0x00 => true // unreachable
    0x04 => true // if
    0x05 => true // else
    0x0B => true // end
    _ => false
  }
}

///|
/// 指令是否开启新的结构块（LFS-1 §4.4.1 R3）。
pub fn OpInfo::opens_block(self : OpInfo) -> Bool {
  self.opcode == 0x02 || self.opcode == 0x03
}

///|
/// 指令是否是无条件转移（LFS-1 §4.4.1 R4：其后为死区）。
pub fn OpInfo::is_unconditional_branch(self : OpInfo) -> Bool {
  match self.opcode {
    0x0C => true // br
    0x0E => true // br_table
    0x0F => true // return
    0x12 => true // return_call
    0x13 => true // return_call_indirect
    0x00 => true // unreachable
    _ => false
  }
}

///|
/// 指令是否为动态成本指令（LFS-1 §4.6 插入规则）。
pub fn OpInfo::is_dynamic(self : OpInfo) -> Bool {
  match self.opcode {
    0x40 => true // memory.grow
    0xFC08 => true // memory.init
    0xFC09 => true // data.drop
    0xFC0A => true // memory.copy
    0xFC0B => true // memory.fill
    0xFC0C => true // table.init
    0xFC0D => true // elem.drop
    0xFC0E => true // table.copy
    0xFC0F => true // table.grow
    0xFC10 => true // table.size
    0xFC11 => true // table.fill
    _ => false
  }
}

///|
/// 动态指令对应的辅助函数种类。
///
/// `table.grow` / `table.fill` 不在此列：cost-v1 给它们的是**常数** 100
/// （`n` 标记为 ignored），常数成本并入所在分段的预扣费即可，不需要在运行期
/// 读操作数。LFS-1 §4.6 的插入规则同样只列了需要辅助函数的那些指令。
pub(all) enum DynKind {
  /// memory.grow
  Grow
  /// memory.copy / memory.fill（按字节）
  Bulk8
  /// memory.init / table.init / table.copy（按元素）
  Bulk1
}

///|
/// 动态指令的辅助函数种类。
///
/// 这个映射是**计费口径的一部分**：每个动态操作码必须落到 cost-v1 声明的那条
/// 公式上。`table.copy` 的公式是 `10 + n`（按元素线性），因此归入 `Bulk1`；
/// 曾经把它和固定权重的表操作归在一起，结果是它一分钱都没扣。
pub fn OpInfo::dyn_kind(self : OpInfo) -> DynKind? {
  match self.opcode {
    0x40 => Some(DynKind::Grow) // memory.grow：200 + 8192×Δ
    0xFC0A => Some(DynKind::Bulk8) // memory.copy：10 + ⌈n/8⌉
    0xFC0B => Some(DynKind::Bulk8) // memory.fill：10 + ⌈n/8⌉
    0xFC08 => Some(DynKind::Bulk1) // memory.init：10 + n
    0xFC0C => Some(DynKind::Bulk1) // table.init：10 + n
    0xFC0E => Some(DynKind::Bulk1) // table.copy：10 + n
    _ => None // table.grow / table.fill：固定 100，并入分段成本
  }
}
