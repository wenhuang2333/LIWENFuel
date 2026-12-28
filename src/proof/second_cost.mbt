///|
/// `cost-v1` 的第二实现（Proof 检查用）。
///
/// 第二分析器不再调用 `@cost.CostModel` 的 `cost_of`、`segment_cost`、
/// `dynamic_cost` 或 `import_call_cost`。这里按公开的 cost-v1 规则重新
/// 写出操作码成本类别、K4/K5 的细分值、动态公式和导入调用权重；
/// 检查器用它重算分段成本、循环成本和证明声明的上界。
///
/// 这不是独立的规范来源：数值仍来自 cost-v1。目的是让生成器与检查器
/// 不在同一份查表代码上共模失效；任何抄写偏差由差分测试和证明检查暴露。

///|
/// `cost-v1` 的导入函数调用权重。
const SECOND_IMPORT_CALL_COST : Int32 = 20

///|
/// 动态成本公式中的常量。
const SECOND_DYN_BASE : Int64 = 10L

///|
const SECOND_GROW_BASE : Int64 = 200L

///|
const SECOND_GROW_PER_PAGE : Int64 = 8192L

///|
const SECOND_TABLE_FIXED_COST : Int64 = 100L

///|
/// 操作码的 cost-v1 类别：0–3 对应 K0–K3，4 K4，5 K5，6 K6；
/// 返回 -1 表示未登记。
fn second_cost_class(opcode : Int32) -> Int32 {
  match opcode {
    0x00 => 1
    0x01..<=0x03 => 0
    0x04 => 2
    0x05 => 0
    0x0B => 0
    0x0C..<=0x0D => 2
    0x0E => 3
    0x0F => 2
    0x10 => 4
    0x11..<=0x15 => 5
    0x1A..<=0x1C => 1
    0x20..<=0x24 => 1
    0x25..<=0x26 => 3
    0x28..<=0x3E => 3
    0x3F => 4
    0x40 => 6
    0x41..<=0x5A => 1
    0x5B..<=0x66 => 2
    0x67..<=0x6B => 1
    0x6C => 2
    0x6D..<=0x70 => 5
    0x71..<=0x7D => 1
    0x7E => 2
    0x7F..<=0x82 => 5
    0x83..<=0x8A => 1
    0x8B..<=0x90 => 2
    0x91 => 5
    0x92..<=0x93 => 2
    0x94 => 3
    0x95 => 5
    0x96..<=0x9E => 2
    0x9F => 5
    0xA0..<=0xA1 => 2
    0xA2 => 3
    0xA3 => 5
    0xA4..<=0xA6 => 2
    0xA7 => 1
    0xA8..<=0xAB => 3
    0xAC..<=0xAD => 1
    0xAE..<=0xBB => 3
    0xBC..<=0xC4 => 1
    0xD0..<=0xD1 => 1
    0xD2 => 3
    0xD3..<=0xD4 => 1
    0xD5..<=0xD6 => 2
    0xFC00..<=0xFC07 => 3
    0xFC08 => 6
    0xFC09 => 4
    0xFC0A..<=0xFC0C => 6
    0xFC0D => 4
    0xFC0E..<=0xFC0F => 6
    0xFC10 => 4
    0xFC11 => 6
    _ => -1
  }
}

///|
fn second_k4_cost(opcode : Int32) -> Int32 {
  match opcode {
    0x3F => 2
    0x40 => 0
    0xFC09 => 2
    0xFC0D => 2
    0xFC10 => 2
    _ => 5
  }
}

///|
fn second_k5_cost(opcode : Int32) -> Int32 {
  match opcode {
    0x11 | 0x13 => 8
    0x6D | 0x6E | 0x6F | 0x70 => 6
    0x7F | 0x80 | 0x81 | 0x82 => 6
    0x95 => 6
    0xA3 => 6
    0x91 => 8
    0x9F => 8
    _ => 5
  }
}

///|
/// 操作码的静态成本；未登记按 0，与 `CostModel::cost_of` 一致。
fn second_static_cost(opcode : Int32) -> Int32 {
  let class = second_cost_class(opcode)
  if class < 0 {
    0
  } else if class <= 3 {
    class
  } else if class == 4 {
    second_k4_cost(opcode)
  } else if class == 5 {
    second_k5_cost(opcode)
  } else {
    0
  }
}

///|
/// 动态指令中与操作数无关的常数部分（table.grow / table.fill）。
fn second_fixed_dynamic_cost(opcode : Int32) -> Int32 {
  match opcode {
    0xFC0F | 0xFC11 => 100
    _ => 0
  }
}

///|
/// 分段预扣费使用的成本：静态成本 + 动态指令的常数部分。
fn second_segment_cost(opcode : Int32) -> Int32 {
  second_static_cost(opcode) + second_fixed_dynamic_cost(opcode)
}

///|
/// 导入函数调用的静态成本。
fn second_import_call_cost() -> Int32 {
  SECOND_IMPORT_CALL_COST
}

///|
/// cost-v1 的动态成本公式。
fn second_dynamic_cost(opcode : Int32, n : Int64) -> Int64 {
  match opcode {
    0x40 => SECOND_GROW_BASE + n * SECOND_GROW_PER_PAGE
    0xFC0A | 0xFC0B => SECOND_DYN_BASE + ((n + 7L) >> 3)
    0xFC08 | 0xFC0C | 0xFC0E => SECOND_DYN_BASE + n
    0xFC0F | 0xFC11 => SECOND_TABLE_FIXED_COST
    _ => 0L
  }
}
