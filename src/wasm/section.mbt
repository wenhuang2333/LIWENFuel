///|
/// Wasm 二进制节的 id 与顺序。
///
/// 规范节序（自定义节除外，可出现在任意位置）：
/// 1 类型、2 导入、3 函数、4 表、5 内存、6 全局、7 导出、8 start、
/// 9 元素、10 代码、11 数据、12 数据计数。
pub const SEC_CUSTOM : Int = 0
pub const SEC_TYPE : Int = 1
pub const SEC_IMPORT : Int = 2
pub const SEC_FUNCTION : Int = 3
pub const SEC_TABLE : Int = 4
pub const SEC_MEMORY : Int = 5
pub const SEC_GLOBAL : Int = 6
pub const SEC_EXPORT : Int = 7
pub const SEC_START : Int = 8
pub const SEC_ELEMENT : Int = 9
pub const SEC_CODE : Int = 10
pub const SEC_DATA : Int = 11
pub const SEC_DATACOUNT : Int = 12

///|
/// 规范节序表。自定义节（0）不参与排序。
pub fn canonical_section_order() -> Array[Int] {
  [SEC_TYPE, SEC_IMPORT, SEC_FUNCTION, SEC_TABLE, SEC_MEMORY, SEC_GLOBAL,
   SEC_EXPORT, SEC_START, SEC_ELEMENT, SEC_CODE, SEC_DATA, SEC_DATACOUNT]
}

///|
/// 节 id 的名称，用于报告。
pub fn section_name(id : Int) -> String {
  match id {
    SEC_CUSTOM => "custom"
    SEC_TYPE => "type"
    SEC_IMPORT => "import"
    SEC_FUNCTION => "function"
    SEC_TABLE => "table"
    SEC_MEMORY => "memory"
    SEC_GLOBAL => "global"
    SEC_EXPORT => "export"
    SEC_START => "start"
    SEC_ELEMENT => "element"
    SEC_CODE => "code"
    SEC_DATA => "data"
    SEC_DATACOUNT => "datacount"
    _ => "unknown"
  }
}
