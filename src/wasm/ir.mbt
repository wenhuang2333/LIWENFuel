///|
/// 立即数的统一表示。
///
/// 结构级解码不解释立即数内部（DOC-06 §6.1），但指令级解码需要原样保留，
/// 以便重新编码时逐字节还原。
pub(all) enum Imm {
  /// 无立即数
  None
  /// 一个 u32
  U32(Int)
  /// 一个 u32 索引
  Idx(Int)
  /// 两个 u32
  Idx2(Int, Int)
  /// br_table：目标标签列表 + 默认标签
  BrTable(Array[Int], Int)
  /// 一个 i32
  I32(Int)
  /// 一个 i64
  I64(Int64)
  /// 一个 f32 的 4 字节原始位模式
  F32Bits(Int)
  /// 一个 f64 的 8 字节原始位模式
  F64Bits(Int64)
  /// 内存参数：对齐 + 偏移
  MemArg(Int, Int)
  /// blocktype 的原始字节（0x40 表示空）
  BlockType(Byte)
  /// call_indirect / return_call_indirect：类型索引 + 表索引
  CallIndirect(Int, Int)
  /// ref.null 的堆类型
  RefType(Byte)
}

///|
/// 一条指令。立即数原样保留，编码时逐字节还原。
pub(all) struct Instr {
  /// 规范操作码
  opcode : Int
  /// 助记名
  name : String
  /// 立即数
  imm : Imm
  /// 在函数体中的字节偏移
  offset : Int
}

///|
/// 函数体的局部变量声明。
pub(all) struct LocalDecl {
  /// 数量
  count : Int
  /// 值类型
  valtype : Byte
}

///|
/// 一个函数体。
pub(all) struct FuncBody {
  /// 局部变量声明
  locals : Array[LocalDecl]
  /// 指令序列
  instrs : Array[Instr]
}

///|
/// 导入项。函数导入只需知道类型索引，全局导入只需知道类型字节。
pub(all) struct Import {
  /// 模块名
  module_name : String
  /// 字段名
  field_name : String
  /// 种类字节：0x00 函数、0x01 表、0x02 内存、0x03 全局
  kind : Byte
  /// 函数：类型索引；表/内存：限制的 flags 字节；全局：类型字节
  desc : Int
}

///|
/// 导出项。
pub(all) struct Export {
  /// 导出名
  name : String
  /// 种类字节：0x00 函数、0x01 表、0x02 内存、0x03 全局
  kind : Byte
  /// 索引
  index : Int
}

///|
/// 自定义节。
pub(all) struct Custom {
  /// 节名
  name : String
  /// 载荷原始字节
  payload : Bytes
}

///|
/// 解码后的模块。
///
/// 按 DOC-06 §6.1 的两级解码：需要解释的节有专门字段；
/// 透传节（table/memory/element/data/datacount）保留原始字节，
/// 因为追加式改动不会让它们引用的索引失效。
pub(all) struct Module {
  /// 类型节条目（原始字节，仅用于追加与比较）
  types : Array[Bytes]
  /// 导入节
  imports : Array[Import]
  /// 函数节：每个定义函数的类型索引
  funcs : Array[Int]
  /// 全局节条目（原始字节）
  globals : Array[Bytes]
  /// 导出节
  exports : Array[Export]
  /// start 函数索引，无则为 `None`
  start : Int?
  /// 代码节
  codes : Array[FuncBody]
  /// 透传节：节 id 与原始载荷
  passthrough : Array[(Int, Bytes)]
  /// 自定义节
  customs : Array[Custom]
}

///|
/// 模块中导入的函数数量。函数索引空间中，导入函数排在定义函数之前。
pub fn Module::imported_func_count(self : Module) -> Int {
  let mut n = 0
  for imp in self.imports {
    if imp.kind == 0x00 {
      n = n + 1
    }
  }
  n
}

///|
/// 模块中导入的全局数量。全局索引空间中，导入全局排在定义全局之前。
pub fn Module::imported_global_count(self : Module) -> Int {
  let mut n = 0
  for imp in self.imports {
    if imp.kind == 0x03 {
      n = n + 1
    }
  }
  n
}

///|
/// 模块中定义的函数数量。
pub fn Module::func_count(self : Module) -> Int {
  self.funcs.length()
}

///|
/// 模块中定义的全局数量。
pub fn Module::global_count(self : Module) -> Int {
  self.globals.length()
}
