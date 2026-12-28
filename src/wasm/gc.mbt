///|
/// Wasm-GC 二进制形状目录（远期规划 §3.1/§3.2、DOC-16 Phase A）。
///
/// 本文件只登记 GC 的指令、类型形式与堆类型编码，供解码器给出精确的
/// fail-closed 诊断，并供 `gc-profile` 发布关闭的 Profile 目录。它不表示
/// 任何 GC 指令已经可计量；`gc_opcode_table()` 的条目全部处于未支持状态。
///
/// 子操作码是 0xFB 前缀之后的 u32 值；名称取自 GC 提案的规范助记符。
/// `immediate` 只描述编码形状，不参与解码（解码器在读完子操作码后即拒绝）。

///|
/// 一条 GC 指令的目录记录。
pub(all) struct GcOpcodeInfo {
  /// 0xFB 前缀之后的子操作码
  subopcode : Int32
  /// 规范助记符
  name : String
  /// 立即数字段形状，例如 `typeidx`、`fieldidx`、`heaptype`
  immediate : String
}

///|
/// 一种 GC 类型形式。
pub(all) struct GcTypeForm {
  /// 类型节中的首字节
  tag : Int32
  /// 形式的规范名称
  name : String
}

///|
/// 全部标准 GC 指令（0xFB 0x00–0x1E）。
///
/// 表中没有“已支持”的子集；Profile 的 `supported_instructions` 为空。
pub fn gc_opcode_table() -> Array[GcOpcodeInfo] {
  [
    { subopcode: 0x00, name: "struct.new", immediate: "typeidx", },
    { subopcode: 0x01, name: "struct.new_default", immediate: "typeidx", },
    { subopcode: 0x02, name: "struct.get", immediate: "typeidx,fieldidx", },
    { subopcode: 0x03, name: "struct.get_s", immediate: "typeidx,fieldidx", },
    { subopcode: 0x04, name: "struct.get_u", immediate: "typeidx,fieldidx", },
    { subopcode: 0x05, name: "struct.set", immediate: "typeidx,fieldidx", },
    { subopcode: 0x06, name: "array.new", immediate: "typeidx", },
    { subopcode: 0x07, name: "array.new_default", immediate: "typeidx", },
    { subopcode: 0x08, name: "array.new_fixed", immediate: "typeidx,u32", },
    { subopcode: 0x09, name: "array.new_data", immediate: "typeidx,dataidx", },
    { subopcode: 0x0A, name: "array.new_elem", immediate: "typeidx,elemidx", },
    { subopcode: 0x0B, name: "array.get", immediate: "typeidx", },
    { subopcode: 0x0C, name: "array.get_s", immediate: "typeidx", },
    { subopcode: 0x0D, name: "array.get_u", immediate: "typeidx", },
    { subopcode: 0x0E, name: "array.set", immediate: "typeidx", },
    { subopcode: 0x0F, name: "array.len", immediate: "none", },
    { subopcode: 0x10, name: "array.fill", immediate: "typeidx", },
    { subopcode: 0x11, name: "array.copy", immediate: "typeidx,typeidx", },
    { subopcode: 0x12, name: "array.init_data", immediate: "typeidx,dataidx", },
    { subopcode: 0x13, name: "array.init_elem", immediate: "typeidx,elemidx", },
    { subopcode: 0x14, name: "ref.test", immediate: "heaptype", },
    { subopcode: 0x15, name: "ref.test null", immediate: "heaptype", },
    { subopcode: 0x16, name: "ref.cast", immediate: "heaptype", },
    { subopcode: 0x17, name: "ref.cast null", immediate: "heaptype", },
    {
      subopcode: 0x18,
      name: "br_on_cast",
      immediate: "castflags,labelidx,heaptype,heaptype",
    },
    {
      subopcode: 0x19,
      name: "br_on_cast_fail",
      immediate: "castflags,labelidx,heaptype,heaptype",
    },
    { subopcode: 0x1A, name: "any.convert_extern", immediate: "none", },
    { subopcode: 0x1B, name: "extern.convert_any", immediate: "none", },
    { subopcode: 0x1C, name: "ref.i31", immediate: "none", },
    { subopcode: 0x1D, name: "i31.get_s", immediate: "none", },
    { subopcode: 0x1E, name: "i31.get_u", immediate: "none", },
  ]
}

///|
/// 全部 GC 类型形式。
pub fn gc_type_form_table() -> Array[GcTypeForm] {
  [
    { tag: 0x4E, name: "rec group", },
    { tag: 0x50, name: "sub type", },
    { tag: 0x4F, name: "final sub type", },
    { tag: 0x5F, name: "struct type", },
    { tag: 0x5E, name: "array type", },
    { tag: 0x63, name: "ref null type", },
    { tag: 0x64, name: "ref type", },
  ]
}

///|
/// 抽象堆类型（负 s33 编码的单字节形式）。0x70/0x6F 同时是 Core 值类型。
pub fn gc_heap_type_table() -> Array[GcTypeForm] {
  [
    { tag: 0x69, name: "exn heap type", },
    { tag: 0x6A, name: "array heap type", },
    { tag: 0x6B, name: "struct heap type", },
    { tag: 0x6C, name: "i31 heap type", },
    { tag: 0x6D, name: "eq heap type", },
    { tag: 0x6E, name: "any heap type", },
    { tag: 0x70, name: "func heap type", },
    { tag: 0x71, name: "none heap type", },
    { tag: 0x72, name: "noextern heap type", },
    { tag: 0x73, name: "nofunc heap type", },
    { tag: 0x74, name: "noexn heap type", },
  ]
}

///|
/// 按子操作码查 GC 指令名。
pub fn gc_opcode_name(subopcode : Int32) -> String? {
  for info in gc_opcode_table() {
    if info.subopcode == subopcode {
      return Some(info.name)
    }
  }
  None
}

///|
/// 按首字节查 GC 类型形式。
pub fn gc_type_form_name(tag : Int32) -> String? {
  for form in gc_type_form_table() {
    if form.tag == tag {
      return Some(form.name)
    }
  }
  None
}

///|
/// 按首字节查抽象堆类型。0x70/0x6F 属于 Core 支持的引用类型，不在拒绝名中。
pub fn gc_heap_type_name(tag : Int32) -> String? {
  if tag == 0x70 || tag == 0x6F {
    return None
  }
  for form in gc_heap_type_table() {
    if form.tag == tag {
      return Some(form.name)
    }
  }
  None
}

///|
/// 一个 GC 类型形式或堆类型的诊断名，例如 `GC (struct type)`。
pub fn gc_type_diagnostic(tag : Int32) -> String? {
  match gc_type_form_name(tag) {
    Some(name) => Some("GC (" + name + ")")
    None =>
      match gc_heap_type_name(tag) {
        Some(name) => Some("GC (" + name + ")")
        None => None
      }
  }
}
