///|
/// 法定插桩片段（LFS-1 §4.6）。
///
/// 所有片段都用表驱动指令表示，编码时逐字节还原。
/// 片段与辅助函数不改变操作数栈类型（INV-3），因此可以插在任意带操作数的位置。
///
/// 索引在运行时由 `Indices` 提供，因为新增项的索引取决于原模块。
pub struct Indices {
  /// `G_FUEL` 全局索引
  fuel_global : Int32
  /// `G_STATUS` 全局索引
  status_global : Int32
  /// `F_EXHAUST` 函数索引
  exhaust_func : Int32
  /// `F_DYN_GROW` 函数索引
  dyn_grow : Int32
  /// `F_DYN_BULK8` 函数索引
  dyn_bulk8 : Int32
  /// `F_DYN_BULK1` 函数索引
  dyn_bulk1 : Int32
  /// 三个 ABI 导出函数索引
  fuel_get : Int32
  fuel_set : Int32
  status_fget : Int32
}

///|
/// 构造一条指令（助记名由操作码表查得）。
fn mk(opcode : Int32, imm : @wasm.Imm, offset : Int32) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm, offset, }
}

///|
/// 无立即数指令。
fn op(code : Int32) -> @wasm.Instr {
  mk(code, @wasm.Imm::None, -1)
}

///|
/// 一览：S-EAGER 片段的指令序列（LFS-1 §4.6）。
///
/// ```
/// global.get G_FUEL
/// i64.const COST
/// i64.sub
/// global.set G_FUEL
/// global.get G_FUEL
/// i64.const 0
/// i64.lt_s
/// if (void)
///   call F_EXHAUST
/// end
/// ```
pub fn eager_fragment(
  idx : Indices,
  cost : Int32,
  offset : Int32,
) -> Array[@wasm.Instr] {
  eager_fragment_i64(idx, cost.to_int64(), offset)
}

///|
/// 64 位成本版本的 S-EAGER 片段，避免 `Int64 -> Int` 截断。
pub fn eager_fragment_i64(
  idx : Indices,
  cost : Int64,
  offset : Int32,
) -> Array[@wasm.Instr] {
  [
    mk(0x23, @wasm.Imm::Idx(idx.fuel_global), offset),
    mk(0x42, @wasm.Imm::I64(cost), offset),
    op(0x7D), // i64.sub
    mk(0x24, @wasm.Imm::Idx(idx.fuel_global), offset),
    mk(0x23, @wasm.Imm::Idx(idx.fuel_global), offset),
    mk(0x42, @wasm.Imm::I64(0L), offset),
    op(0x53), // i64.lt_s
    mk(0x04, @wasm.Imm::BlockType(b'\x40'), offset), // if void
    mk(0x10, @wasm.Imm::Idx(idx.exhaust_func), offset), // call F_EXHAUST
    op(0x0B), // end
  ]
}

///|
/// S-LAZY 的计量点：只扣费，不检查（LFS-1 §4.6）。
pub fn charge_only_fragment(
  idx : Indices,
  cost : Int32,
  offset : Int32,
) -> Array[@wasm.Instr] {
  charge_only_fragment_i64(idx, cost.to_int64(), offset)
}

///|
/// 64 位成本版本的 S-LAZY 计量点片段，避免 `Int64 -> Int` 截断。
pub fn charge_only_fragment_i64(
  idx : Indices,
  cost : Int64,
  offset : Int32,
) -> Array[@wasm.Instr] {
  [
    mk(0x23, @wasm.Imm::Idx(idx.fuel_global), offset),
    mk(0x42, @wasm.Imm::I64(cost), offset),
    op(0x7D), // i64.sub
    mk(0x24, @wasm.Imm::Idx(idx.fuel_global), offset),
  ]
}

///|
/// S-LAZY 的检查点：完整 S-EAGER 片段（只检查，不重复扣费）。
pub fn check_only_fragment(idx : Indices, offset : Int32) -> Array[@wasm.Instr] {
  [
    mk(0x23, @wasm.Imm::Idx(idx.fuel_global), offset),
    mk(0x42, @wasm.Imm::I64(0L), offset),
    op(0x53), // i64.lt_s
    mk(0x04, @wasm.Imm::BlockType(b'\x40'), offset),
    mk(0x10, @wasm.Imm::Idx(idx.exhaust_func), offset),
    op(0x0B),
  ]
}

///|
/// 动态指令前插入的辅助调用（LFS-1 §4.6 插入规则）。
///
/// 辅助函数栈中性，原样返回参数，所以插在动态指令前不改变栈。
///
/// `table.grow` / `table.fill` 不在这里出现：它们的成本是常数 100，
/// 已并入所在分段的预扣费（见 `@cost.CostModel::segment_cost`）。
pub fn dyn_call(
  kind : @wasm.DynKind,
  idx : Indices,
  offset : Int32,
) -> Array[@wasm.Instr] {
  match kind {
    @wasm.DynKind::Grow => [mk(0x10, @wasm.Imm::Idx(idx.dyn_grow), offset)]
    @wasm.DynKind::Bulk8 => [mk(0x10, @wasm.Imm::Idx(idx.dyn_bulk8), offset)]
    @wasm.DynKind::Bulk1 => [mk(0x10, @wasm.Imm::Idx(idx.dyn_bulk1), offset)]
  }
}

///|
/// `F_EXHAUST` 规范体（LFS-1 §4.6）：`i32.const 1 / global.set G_STATUS / unreachable / end`。
pub fn exhaust_body(idx : Indices) -> Array[@wasm.Instr] {
  [
    mk(0x41, @wasm.Imm::I32(1), -1),
    mk(0x24, @wasm.Imm::Idx(idx.status_global), -1),
    op(0x00), // unreachable
    op(0x0B), // end
  ]
}

///|
/// `__lf_fuel_get` 规范体：`global.get G_FUEL / end`。
pub fn fuel_get_body(idx : Indices) -> Array[@wasm.Instr] {
  [mk(0x23, @wasm.Imm::Idx(idx.fuel_global), -1), op(0x0B)]
}

///|
/// `__lf_fuel_set` 规范体（LFS-1 §4.3）：
/// `G_FUEL := clamp(n, 0, FUEL_MAX)`；`G_STATUS := 0`。
///
/// 参数在局部变量 0。clamp 用 `select` 实现：
/// ```
/// local.get 0
/// i64.const 0
/// local.get 0
/// i64.const 0
/// i64.lt_s
/// select            ;; n < 0 ? 0 : n
/// i64.const FUEL_MAX
/// local.get 0 ...   ;; 上界同理
/// ```
pub fn fuel_set_body(idx : Indices) -> Array[@wasm.Instr] {
  let fuel_max = 4611686018427387903L // 2^62 - 1
  // select 的语义是 `c ? val1 : val2`，栈序为 val1、val2、c。
  // clamp(n, 0, MAX) 写成 `(n < 0) ? 0 : ((n > MAX) ? MAX : n)`，
  // 两个分支的取值都直接读局部变量 0，因此不需要额外的局部变量（INV-2）。
  [
    // 外层 select 的 val1：0
    mk(0x42, @wasm.Imm::I64(0L), -1),
    // 内层 select 的 val1：FUEL_MAX
    mk(0x42, @wasm.Imm::I64(fuel_max), -1),
    // 内层 select 的 val2：n
    mk(0x20, @wasm.Imm::Idx(0), -1),
    // 内层条件：n > FUEL_MAX
    mk(0x20, @wasm.Imm::Idx(0), -1),
    mk(0x42, @wasm.Imm::I64(fuel_max), -1),
    op(0x55), // i64.gt_s
    op(0x1B), // select -> v1 = (n > MAX) ? MAX : n
    // 外层条件：n < 0
    mk(0x20, @wasm.Imm::Idx(0), -1),
    mk(0x42, @wasm.Imm::I64(0L), -1),
    op(0x53), // i64.lt_s
    op(0x1B), // select -> (n < 0) ? 0 : v1
    mk(0x24, @wasm.Imm::Idx(idx.fuel_global), -1), // global.set G_FUEL
    // G_STATUS := 0
    mk(0x41, @wasm.Imm::I32(0), -1),
    mk(0x24, @wasm.Imm::Idx(idx.status_global), -1),
    op(0x0B),
  ]
}

///|
/// `__lf_status` 规范体：`global.get G_STATUS / end`。
pub fn status_body(idx : Indices) -> Array[@wasm.Instr] {
  [mk(0x23, @wasm.Imm::Idx(idx.status_global), -1), op(0x0B)]
}

///|
/// `F_DYN_GROW` 规范体（LFS-1 §4.6）：按页数 Δ 计费后原样返回 Δ。
///
/// ```
/// ;; 参数：局部变量 0 = Δ
/// ;; 先扣费 200 + 8192*Δ 并检查
/// global.get G_FUEL
/// i64.const 200
/// local.get 0 (i32) -> i64.extend_i32_u -> i64.const 8192 -> i64.mul -> i64.add
/// i64.sub
/// global.set G_FUEL
/// global.get G_FUEL / i64.const 0 / i64.lt_s / if / call F_EXHAUST / end
/// local.get 0
/// end
/// ```
pub fn dyn_grow_body(idx : Indices) -> Array[@wasm.Instr] {
  [
    mk(0x23, @wasm.Imm::Idx(idx.fuel_global), -1),
    mk(0x42, @wasm.Imm::I64(@cost.GROW_BASE.to_int64()), -1),
    mk(0x20, @wasm.Imm::Idx(0), -1), // local.get 0
    op(0xAD), // i64.extend_i32_u
    mk(0x42, @wasm.Imm::I64(@cost.GROW_PER_PAGE.to_int64()), -1),
    op(0x7E), // i64.mul
    op(0x7C), // i64.add
    op(0x7D), // i64.sub
    mk(0x24, @wasm.Imm::Idx(idx.fuel_global), -1),
    mk(0x23, @wasm.Imm::Idx(idx.fuel_global), -1),
    mk(0x42, @wasm.Imm::I64(0L), -1),
    op(0x53), // i64.lt_s
    mk(0x04, @wasm.Imm::BlockType(b'\x40'), -1),
    mk(0x10, @wasm.Imm::Idx(idx.exhaust_func), -1),
    op(0x0B),
    mk(0x20, @wasm.Imm::Idx(0), -1), // 原样返回 Δ
    op(0x0B),
  ]
}

///|
/// `F_DYN_BULK8` 规范体（LFS-1 §4.6）：按字节数 n 计费后原样返回三个参数。
///
/// 参数：局部变量 0、1、2；n 在局部变量 2（栈顶参数）。
/// 计费 10 + ⌈n/8⌉。
pub fn dyn_bulk8_body(idx : Indices) -> Array[@wasm.Instr] {
  [
    mk(0x23, @wasm.Imm::Idx(idx.fuel_global), -1),
    mk(0x42, @wasm.Imm::I64(@cost.DYN_BASE.to_int64()), -1),
    mk(0x20, @wasm.Imm::Idx(2), -1), // local.get 2
    op(0xAD), // i64.extend_i32_u
    mk(0x42, @wasm.Imm::I64(7L), -1),
    op(0x7C), // i64.add
    mk(0x42, @wasm.Imm::I64(3L), -1),
    op(0x88), // i64.shr_u
    op(0x7C), // i64.add
    op(0x7D), // i64.sub
    mk(0x24, @wasm.Imm::Idx(idx.fuel_global), -1),
    mk(0x23, @wasm.Imm::Idx(idx.fuel_global), -1),
    mk(0x42, @wasm.Imm::I64(0L), -1),
    op(0x53),
    mk(0x04, @wasm.Imm::BlockType(b'\x40'), -1),
    mk(0x10, @wasm.Imm::Idx(idx.exhaust_func), -1),
    op(0x0B),
    mk(0x20, @wasm.Imm::Idx(0), -1),
    mk(0x20, @wasm.Imm::Idx(1), -1),
    mk(0x20, @wasm.Imm::Idx(2), -1),
    op(0x0B),
  ]
}

///|
/// `F_DYN_BULK1` 规范体（LFS-1 §4.6）：按元素数 n 计费后原样返回三个参数。
///
/// 计费 10 + n。
pub fn dyn_bulk1_body(idx : Indices) -> Array[@wasm.Instr] {
  [
    mk(0x23, @wasm.Imm::Idx(idx.fuel_global), -1),
    mk(0x42, @wasm.Imm::I64(@cost.DYN_BASE.to_int64()), -1),
    mk(0x20, @wasm.Imm::Idx(2), -1),
    op(0xAD), // i64.extend_i32_u
    op(0x7C), // i64.add
    op(0x7D), // i64.sub
    mk(0x24, @wasm.Imm::Idx(idx.fuel_global), -1),
    mk(0x23, @wasm.Imm::Idx(idx.fuel_global), -1),
    mk(0x42, @wasm.Imm::I64(0L), -1),
    op(0x53),
    mk(0x04, @wasm.Imm::BlockType(b'\x40'), -1),
    mk(0x10, @wasm.Imm::Idx(idx.exhaust_func), -1),
    op(0x0B),
    mk(0x20, @wasm.Imm::Idx(0), -1),
    mk(0x20, @wasm.Imm::Idx(1), -1),
    mk(0x20, @wasm.Imm::Idx(2), -1),
    op(0x0B),
  ]
}
