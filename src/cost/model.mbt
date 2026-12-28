///|
/// 成本模型。LFS-1 §4.5 的 `cost-v1`。
///
/// 成本模型是一张按规范操作码索引的表：静态成本由操作码决定；
/// 动态成本（K6）由栈上操作数决定，公式见 LFS-1 §4.5。
pub struct CostModel {
  /// 按规范操作码索引的静态成本；`None` 表示该操作码无静态成本（动态指令）
  static_costs : Array[Int32?]
  /// 导入函数调用的固定权重（LFS-1 §4.5：默认 20）
  import_call_cost : Int32
  /// 成本模型名称
  name : String
}

///|
/// LFS-1 §4.5：导入函数调用的静态成本。
pub const IMPORT_CALL_COST : Int32 = 20

///|
/// 动态成本公式中的常量。
pub const DYN_BASE : Int32 = 10

///|
pub const GROW_BASE : Int32 = 200

///|
pub const GROW_PER_PAGE : Int32 = 8192

///|
/// `table.grow` / `table.fill` 的固定权重（LIM-3）。
///
/// 这是 cost-v1 对这两条指令的定义：逻辑费率，不随 n 增长。
/// 它是 `dynamic_cost_sha256` 里 `table.grow|100|0|n|ignored|fixed` 那一行
/// 的数值来源，插桩器与验证器都从这里读，避免两处写死不同数字。
pub const TABLE_FIXED_COST : Int32 = 100

///|
/// 动态指令中成本为**常数**的那部分（扣除 n 相关部分）。
///
/// 只有 `table.grow` / `table.fill` 属于这一类：cost-v1 把 `n` 标为 ignored，
/// 因此它们的全部成本都是常数。这部分可以和静态成本一样并入所在分段，
/// 由分段预扣费覆盖，不需要运行时读操作数。
///
/// 其余动态指令返回 0，它们的成本仍由执行前的辅助函数按操作数计算。
pub fn fixed_dynamic_cost(opcode : Int32) -> Int32 {
  match opcode {
    0xFC0F | 0xFC11 => TABLE_FIXED_COST
    _ => 0
  }
}

///|
/// 指令在分段预扣费中应计的静态成本：静态表成本 + 动态指令的常数部分。
///
/// 插桩器与验证器各自独立调用它，因此“该扣多少”只有一个定义来源；
/// 差别只在两边各自重算并互相核对（ADR-008）。
pub fn CostModel::segment_cost(self : CostModel, opcode : Int32) -> Int32 {
  self.cost_of(opcode) + fixed_dynamic_cost(opcode)
}

///|
/// K5 类中按指令细分的成本（LFS-1 §4.5）。
fn k5_cost(opcode : Int32) -> Int32 {
  match opcode {
    0x11 => 8 // call_indirect
    0x13 => 8 // return_call_indirect
    0x6D => 6 // i32.div_s
    0x6E => 6 // i32.div_u
    0x6F => 6 // i32.rem_s
    0x70 => 6 // i32.rem_u
    0x7F => 6 // i64.div_s
    0x80 => 6 // i64.div_u
    0x81 => 6 // i64.rem_s
    0x82 => 6 // i64.rem_u
    0x95 => 6 // f32.div
    0xA3 => 6 // f64.div
    0x91 => 8 // f32.sqrt
    0x9F => 8 // f64.sqrt
    _ => 5
  }
}

///|
/// K4 类中按指令细分的成本（LFS-1 §4.5：查询类为 2）。
fn k4_cost(opcode : Int32) -> Int32 {
  match opcode {
    0x3F => 2 // memory.size
    0x40 => 0 // memory.grow（动态）
    0xFC09 => 2 // data.drop
    0xFC0D => 2 // elem.drop
    0xFC10 => 2 // table.size
    _ => 5
  }
}

///|
/// 建立内建的 `cost-v1` 成本模型。
pub fn default_cost_model() -> CostModel {
  let table : Array[Int32?] = Array::make(0x10000, None)
  for info in @wasm.op_table() {
    let c = match info.class {
      @wasm.CostClass::K0 => 0
      @wasm.CostClass::K1 => 1
      @wasm.CostClass::K2 => 2
      @wasm.CostClass::K3 => 3
      @wasm.CostClass::K4 => k4_cost(info.opcode)
      @wasm.CostClass::K5 => k5_cost(info.opcode)
      @wasm.CostClass::K6 => 0
    }
    table[info.opcode] = Some(c)
  }
  { static_costs: table, import_call_cost: IMPORT_CALL_COST, name: "cost-v1", }
}

///|
/// 取操作码的静态成本。
///
/// 动态指令（K6）返回 0，其真实成本由 `dynamic_cost` 在执行时计算。
/// 未登记的操作码返回 `None`，用于完备性检查（FR-03）。
pub fn CostModel::static_cost(self : CostModel, opcode : Int32) -> Int32? {
  if opcode < 0 || opcode >= 0x10000 {
    None
  } else {
    self.static_costs[opcode]
  }
}

///|
/// 取操作码的静态成本，未知操作码按 0 处理（调用方应先做完备性检查）。
pub fn CostModel::cost_of(self : CostModel, opcode : Int32) -> Int32 {
  match self.static_cost(opcode) {
    Some(c) => c
    None => 0
  }
}

///|
/// 动态成本公式（LFS-1 §4.5 K6）。
///
/// - `memory.grow`：200 + 8192×Δ
/// - `memory.fill/copy`：10 + ⌈n/8⌉
/// - `memory.init/table.copy/table.init`：10 + n
/// - `table.grow/fill`：固定 100 并告警（LIM-3）
pub fn dynamic_cost(opcode : Int32, n : Int64) -> Int64 {
  if n < 0L {
    return 0L
  }
  match opcode {
    0x40 => {
      // memory.grow：Δ 按无符号 32 位扩展为 i64，超出 u32 上界时防溢出。
      if n > 4294967295L {
        return 0L
      }
      GROW_BASE.to_int64() + n * GROW_PER_PAGE.to_int64()
    }
    0xFC0A | 0xFC0B => {
      // memory.copy / memory.fill：10 + ⌈n/8⌉
      if n > 9223372036854775800L {
        return DYN_BASE.to_int64() + ((n >> 3) + 1L)
      }
      DYN_BASE.to_int64() + ((n + 7L) >> 3)
    }
    0xFC08 | 0xFC0C => {
      // memory.init / table.init：10 + n
      if n > 9223372036854775807L - DYN_BASE.to_int64() {
        return 9223372036854775807L
      }
      DYN_BASE.to_int64() + n
    }
    0xFC0E => {
      // table.copy：10 + n
      if n > 9223372036854775807L - DYN_BASE.to_int64() {
        return 9223372036854775807L
      }
      DYN_BASE.to_int64() + n
    }
    0xFC0F | 0xFC11 =>
      // table.grow / table.fill：固定权重（LIM-3）
      TABLE_FIXED_COST.to_int64()
    _ => (0).to_int64()
  }
}

///|
/// 按操作码覆写静态成本，返回新的成本模型。供外部 JSON 成本表载入与测试使用。
///
/// 覆写后的模型必须重新通过 `validate_cost_model`。
pub fn CostModel::with_cost(
  self : CostModel,
  opcode : Int32,
  cost : Int32,
) -> CostModel {
  let table = Array::make(0x10000, None)
  let mut i = 0
  while i < 0x10000 {
    table[i] = self.static_costs[i]
    i = i + 1
  }
  table[opcode] = Some(cost)
  {
    static_costs: table,
    import_call_cost: self.import_call_cost,
    name: self.name,
  }
}

///|
/// 覆写导入函数调用的固定权重。
pub fn CostModel::with_import_call_cost(
  self : CostModel,
  cost : Int32,
) -> CostModel {
  { static_costs: self.static_costs, import_call_cost: cost, name: self.name, }
}
