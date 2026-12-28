///|
/// V1：ABI v2 尾部布局、能力/导入、静态配额与辅助函数模板的独立校验。
///
/// 识别过程不信任生产者：从受检模块尾部按固定顺序枚举
/// `need_canon ∈ {0,2}`、`need_mem_guard ∈ {0,1}`、`table_guards ∈ {0,1}`，
/// 只有完整匹配类型、函数、全局、导出与每个辅助函数逐指令模板的候选才被接受。

///|
/// 识别出的 ABI v2 布局。所有索引都是绝对索引。
pub(all) struct AbiV2 {
  /// 导入函数数
  n_imp_f : Int32
  /// 导入全局数
  n_imp_g : Int32
  /// 原始定义函数数
  orig_def_funcs : Int32
  /// 原始定义全局数
  orig_globals : Int32
  /// 原始导出数
  orig_exports : Int32
  /// 原始类型索引数
  orig_types : Int32
  /// 追加函数基址
  f_base : Int32
  /// 是否追加 NaN 规范化辅助函数
  need_canon : Bool
  /// `$__lf_canon_f32`
  f_canon_f32 : Int32
  /// `$__lf_canon_f64`
  f_canon_f64 : Int32
  /// 是否有内存守卫
  need_mem_guard : Bool
  /// `$__lf_mem_grow_guard`
  f_mem_guard : Int32
  /// 表守卫覆盖的表索引
  tbl_indices : Array[Int32]
  /// 表守卫函数索引（与 `tbl_indices` 同序）
  f_tbl_guards : Array[Int32]
  /// `$__lf_status_reset`
  f_status_reset : Int32
  /// `$__lf_depth_get`
  f_depth_get : Int32
  /// `$__lf_depth_limit_set`
  f_depth_limit_set : Int32
  /// `$__lf_mem_cap_set`
  f_mem_cap_set : Int32
  /// `$__lf_tbl_cap_set`
  f_tbl_cap_set : Int32
  /// `$__lf_dyn_grow`
  f_dyn_grow : Int32
  /// `$__lf_dyn_bulk8`
  f_dyn_bulk8 : Int32
  /// `$__lf_dyn_bulk1`
  f_dyn_bulk1 : Int32
  /// `$__lf_dyn_table`
  f_dyn_table : Int32
  /// `$__lf_dyn_table_fill`
  f_dyn_table_fill : Int32
  /// `$__lf_exhaust`
  f_exhaust : Int32
  /// `$__lf_fuel_get`
  f_fuel_get : Int32
  /// `$__lf_fuel_set`
  f_fuel_set : Int32
  /// `$__lf_status`
  f_status : Int32
  /// `$__lf_trace_get`
  f_trace_get : Int32
  /// `$__lf_trace_edges_get`
  f_trace_edges_get : Int32
  /// `$__lf_trace_reset`
  f_trace_reset : Int32
  /// `G_FUEL`
  g_fuel : Int32
  /// `G_STATUS`
  g_status : Int32
  /// `G_DEPTH`
  g_depth : Int32
  /// `G_DEPTH_MAX`
  g_depth_max : Int32
  /// `G_MEM_CAP`
  g_mem_cap : Int32
  /// `G_TBL_CAP`
  g_tbl_cap : Int32
  /// `G_TRACE_HASH`
  g_trace_hash : Int32
  /// `G_TRACE_EDGES`
  g_trace_edges : Int32
}

///|
/// 从策略推导的启用标志。
pub(all) struct PolicyFlags {
  /// Fuel 启用
  has_fuel : Bool
  /// 需要 `G_STATUS`
  needs_status : Bool
  /// 栈深启用
  has_stack : Bool
  /// 内存配额启用
  has_mem : Bool
  /// 表配额启用
  has_tbl : Bool
  /// NaN 规范化启用
  has_nan : Bool
  /// Digest 追踪启用
  has_trace_digest : Bool
  /// Bitmap 追踪启用
  has_trace_bitmap : Bool
  /// bounded_lazy
  is_lazy : Bool
  /// 允许叶函数栈消除
  elide_leaf : Bool
  /// 禁止浮点
  forbid_floats : Bool
}

///|
/// 提取策略中与 ABI 相关的标志。
pub fn policy_flags(policy : @cost.PolicyIdentity) -> PolicyFlags {
  let has_fuel = match policy.fuel {
    Some(_) => true
    None => false
  }
  let has_stack = match policy.stack_depth {
    Some(_) => true
    None => false
  }
  let has_mem = match policy.memory_quota {
    Some(_) => true
    None => false
  }
  let has_tbl = match policy.table_quota {
    Some(_) => true
    None => false
  }
  let has_nan = match policy.determinism {
    Some(d) => d.canonicalize_nan
    None => false
  }
  let forbid_floats = match policy.determinism {
    Some(d) => d.forbid_floats
    None => false
  }
  let trace_mode = match policy.trace {
    Some(t) => t.mode
    None => ""
  }
  let trace_enabled = match policy.trace {
    Some(t) => t.enabled
    None => false
  }
  let elide_leaf = match policy.stack_depth {
    Some(s) => s.elide_leaf
    None => false
  }
  let opt_leaf = match policy.opt {
    Some(o) => o.leaf_stack_elision
    None => false
  }
  let is_lazy = match policy.fuel {
    Some(f) => f.enforcement == "bounded_lazy"
    None => false
  }
  {
    has_fuel,
    needs_status: has_fuel || has_mem || has_tbl || has_stack,
    has_stack,
    has_mem,
    has_tbl,
    has_nan,
    has_trace_digest: trace_enabled && trace_mode == "digest",
    has_trace_bitmap: trace_enabled && trace_mode == "bitmap",
    is_lazy,
    elide_leaf: has_stack && elide_leaf && opt_leaf,
    forbid_floats,
  }
}

///|
/// 构造一条无立即数指令。
pub fn a_op(opcode : Int32) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm: @wasm.Imm::None, offset: -1, }
}

///|
/// 构造一条带索引立即数的指令。
pub fn a_idx(opcode : Int32, i : Int32) -> @wasm.Instr {
  {
    opcode,
    name: @wasm.opcode_name(opcode),
    imm: @wasm.Imm::Idx(i),
    offset: -1,
  }
}

///|
/// 构造一条 `i32.const`。
pub fn a_i32(v : Int32) -> @wasm.Instr {
  { opcode: 0x41, name: "i32.const", imm: @wasm.Imm::I32(v), offset: -1, }
}

///|
/// 构造一条 `i64.const`。
pub fn a_i64(v : Int64) -> @wasm.Instr {
  { opcode: 0x42, name: "i64.const", imm: @wasm.Imm::I64(v), offset: -1, }
}

///|
/// 构造 `if (void)`。
pub fn a_if_void() -> @wasm.Instr {
  { opcode: 0x04, name: "if", imm: @wasm.Imm::BlockType(b'\x40'), offset: -1, }
}

///|
/// 构造 `end`。
pub fn a_end() -> @wasm.Instr {
  a_op(0x0B)
}

///|
/// 比较两个立即数是否编码等价。
pub fn imm_equal(a : @wasm.Imm, b : @wasm.Imm) -> Bool {
  match (a, b) {
    (@wasm.Imm::None, @wasm.Imm::None) => true
    (@wasm.Imm::U32(x), @wasm.Imm::U32(y)) => x == y
    (@wasm.Imm::Idx(x), @wasm.Imm::Idx(y)) => x == y
    (@wasm.Imm::Idx2(x1, x2), @wasm.Imm::Idx2(y1, y2)) => x1 == y1 && x2 == y2
    (@wasm.Imm::I32(x), @wasm.Imm::I32(y)) => x == y
    (@wasm.Imm::I64(x), @wasm.Imm::I64(y)) => x == y
    (@wasm.Imm::BlockType(x), @wasm.Imm::BlockType(y)) => x == y
    (@wasm.Imm::BlockTypeIdx(x), @wasm.Imm::BlockTypeIdx(y)) => x == y
    _ => false
  }
}

///|
/// 比较两个字节串。
pub fn bytes_eq(a : Bytes, b : Bytes) -> Bool {
  if a.length() != b.length() {
    return false
  }
  let mut i = 0
  while i < a.length() {
    if a[i] != b[i] {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 比较一条指令序列与期望模板。
pub fn instrs_equal(
  got : Array[@wasm.Instr],
  want : Array[@wasm.Instr],
) -> Bool {
  if got.length() != want.length() {
    return false
  }
  let mut i = 0
  while i < got.length() {
    if got[i].opcode != want[i].opcode || !imm_equal(got[i].imm, want[i].imm) {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 比较局部变量声明与期望。
pub fn locals_equal(
  got : Array[@wasm.LocalDecl],
  want : Array[@wasm.LocalDecl],
) -> Bool {
  if got.length() != want.length() {
    return false
  }
  let mut i = 0
  while i < got.length() {
    if got[i].count != want[i].count ||
      !bytes_eq(got[i].valtype, want[i].valtype) {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 构造类型条目。
pub fn func_type_v2(params : Array[Byte], results : Array[Byte]) -> Bytes {
  let out : Array[Byte] = [0x60]
  append_uleb(out, params.length())
  for p in params {
    out.push(p)
  }
  append_uleb(out, results.length())
  for r in results {
    out.push(r)
  }
  Bytes::from_array(out)
}

///|
/// 追加 uleb32。
pub fn append_uleb(out : Array[Byte], v : Int32) -> Unit {
  for b in @wasm.encode_uleb32(v.reinterpret_as_uint()).to_array() {
    out.push(b)
  }
}

///|
/// 构造 i32 全局条目。
pub fn i32_global_v2(init : Int32) -> Bytes {
  let out : Array[Byte] = [0x7F, 0x01, 0x41]
  for b in @wasm.encode_sleb32(init).to_array() {
    out.push(b)
  }
  out.push(0x0B)
  Bytes::from_array(out)
}

///|
/// 构造 i64 全局条目。
pub fn i64_global_v2(init : Int64) -> Bytes {
  let out : Array[Byte] = [0x7E, 0x01, 0x42]
  for b in @wasm.encode_sleb64(init).to_array() {
    out.push(b)
  }
  out.push(0x0B)
  Bytes::from_array(out)
}

///|
/// `$__lf_canon_f32` 模板。
pub fn canon_f32_v2() -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [
      a_idx(0x20, 0),
      a_i32(0x7FC00000),
      a_op(0xBE),
      a_idx(0x20, 0),
      a_idx(0x20, 0),
      a_op(0x5B),
      a_op(0x1B),
      a_end(),
    ],
  }
}

///|
/// `$__lf_canon_f64` 模板。
pub fn canon_f64_v2() -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [
      a_idx(0x20, 0),
      a_i64(0x7FF8000000000000L),
      a_op(0xBF),
      a_idx(0x20, 0),
      a_idx(0x20, 0),
      a_op(0x61),
      a_op(0x1B),
      a_end(),
    ],
  }
}

///|
/// `$__lf_mem_grow_guard` 模板。
pub fn mem_guard_v2(
  g_mem_cap : Int32,
  g_status : Int32,
  action : @cost.QuotaExceedAction,
  dyn_grow : Int32,
) -> @wasm.FuncBody {
  let instrs : Array[@wasm.Instr] = []
  if dyn_grow >= 0 {
    instrs.push(a_idx(0x20, 0))
    instrs.push(a_idx(0x10, dyn_grow))
    instrs.push(a_op(0x1A))
  }
  instrs.push({
    opcode: 0x3F,
    name: "memory.size",
    imm: @wasm.Imm::U32(0),
    offset: -1,
  })
  instrs.push(a_op(0xAD))
  instrs.push(a_idx(0x20, 0))
  instrs.push(a_op(0xAD))
  instrs.push(a_op(0x7C))
  instrs.push(a_idx(0x23, g_mem_cap))
  instrs.push(a_op(0xAD))
  instrs.push(a_op(0x56))
  instrs.push(a_if_void())
  match action {
    @cost.QuotaExceedAction::TrapStatus => {
      instrs.push(a_i32(3))
      instrs.push(a_idx(0x24, g_status))
      instrs.push(a_op(0x00))
    }
    @cost.QuotaExceedAction::ReturnNegOne => {
      instrs.push(a_i32(-1))
      instrs.push(a_op(0x0F))
    }
  }
  instrs.push(a_end())
  instrs.push(a_idx(0x20, 0))
  instrs.push({
    opcode: 0x40,
    name: "memory.grow",
    imm: @wasm.Imm::U32(0),
    offset: -1,
  })
  instrs.push(a_end())
  { locals: [], instrs, }
}

///|
/// `$__lf_tbl_grow_guard` 模板。
pub fn tbl_guard_v2(
  table_idx : Int32,
  g_tbl_cap : Int32,
  g_status : Int32,
  action : @cost.QuotaExceedAction,
  dyn_table : Int32,
) -> @wasm.FuncBody {
  let instrs : Array[@wasm.Instr] = []
  if dyn_table >= 0 {
    instrs.push(a_idx(0x10, dyn_table))
  }
  instrs.push({
    opcode: 0xFC10,
    name: "table.size",
    imm: @wasm.Imm::Idx(table_idx),
    offset: -1,
  })
  instrs.push(a_op(0xAD))
  instrs.push(a_idx(0x20, 1))
  instrs.push(a_op(0xAD))
  instrs.push(a_op(0x7C))
  instrs.push(a_idx(0x23, g_tbl_cap))
  instrs.push(a_op(0xAD))
  instrs.push(a_op(0x56))
  instrs.push(a_if_void())
  match action {
    @cost.QuotaExceedAction::TrapStatus => {
      instrs.push(a_i32(4))
      instrs.push(a_idx(0x24, g_status))
      instrs.push(a_op(0x00))
    }
    @cost.QuotaExceedAction::ReturnNegOne => {
      instrs.push(a_i32(-1))
      instrs.push(a_op(0x0F))
    }
  }
  instrs.push(a_end())
  instrs.push(a_idx(0x20, 0))
  instrs.push(a_idx(0x20, 1))
  instrs.push({
    opcode: 0xFC0F,
    name: "table.grow",
    imm: @wasm.Imm::Idx(table_idx),
    offset: -1,
  })
  instrs.push(a_end())
  { locals: [], instrs, }
}

///|
/// `$__lf_status_reset` 模板。
pub fn status_reset_v2(g_status : Int32, g_depth : Int32) -> @wasm.FuncBody {
  let instrs : Array[@wasm.Instr] = [a_i32(0), a_idx(0x24, g_status)]
  if g_depth >= 0 {
    instrs.push(a_i32(0))
    instrs.push(a_idx(0x24, g_depth))
  }
  instrs.push(a_end())
  { locals: [], instrs, }
}

///|
/// `$__lf_depth_get` 模板。
pub fn depth_get_v2(g_depth : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [a_idx(0x23, g_depth), a_end()], }
}

///|
/// `$__lf_depth_limit_set` 模板。
pub fn depth_set_v2(g_depth_max : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [a_idx(0x20, 0), a_idx(0x24, g_depth_max), a_end()], }
}

///|
/// `$__lf_mem_cap_set` 模板。
pub fn mem_cap_set_v2(g_mem_cap : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [a_idx(0x20, 0), a_idx(0x24, g_mem_cap), a_end()], }
}

///|
/// `$__lf_tbl_cap_set` 模板。
pub fn tbl_cap_set_v2(g_tbl_cap : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [a_idx(0x20, 0), a_idx(0x24, g_tbl_cap), a_end()], }
}

///|
/// `$__lf_dyn_table` 模板。
pub fn dyn_table_v2(g_fuel : Int32, f_exhaust : Int32) -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [
      a_idx(0x23, g_fuel),
      a_i64(@cost.TABLE_FIXED_COST.to_int64()),
      a_op(0x7D),
      a_idx(0x24, g_fuel),
      a_idx(0x23, g_fuel),
      a_i64(0L),
      a_op(0x53),
      a_if_void(),
      a_idx(0x10, f_exhaust),
      a_end(),
      a_end(),
    ],
  }
}

///|
/// `$__lf_dyn_table_fill` 模板：`(n : i32) -> (n : i32)`，按元素数动态扣费。
pub fn dyn_table_fill_v2(g_fuel : Int32, f_exhaust : Int32) -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [
      a_idx(0x23, g_fuel),
      a_idx(0x20, 0),
      a_op(0xAD),
      a_i64(@cost.TABLE_FILL_PER_ELEMENT.to_int64()),
      a_op(0x7E),
      a_op(0x7D),
      a_idx(0x24, g_fuel),
      a_idx(0x23, g_fuel),
      a_i64(0L),
      a_op(0x53),
      a_if_void(),
      a_idx(0x10, f_exhaust),
      a_end(),
      a_idx(0x20, 0),
      a_end(),
    ],
  }
}

///|
/// `$__lf_exhaust` 模板。
pub fn exhaust_v2(g_status : Int32) -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [a_i32(1), a_idx(0x24, g_status), a_op(0x00), a_end()],
  }
}

///|
/// `$__lf_fuel_get` 模板。
pub fn fuel_get_v2(g_fuel : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [a_idx(0x23, g_fuel), a_end()], }
}

///|
/// `$__lf_fuel_set` 模板。
pub fn fuel_set_v2(g_fuel : Int32, g_status : Int32) -> @wasm.FuncBody {
  let fuel_max = 4611686018427387903L
  {
    locals: [{ count: 1, valtype: b"\x7e", }],
    instrs: [
      a_i64(0L),
      a_i64(fuel_max),
      a_idx(0x20, 0),
      a_idx(0x20, 0),
      a_i64(fuel_max),
      a_op(0x55),
      a_op(0x1B),
      a_idx(0x20, 0),
      a_i64(0L),
      a_op(0x53),
      a_op(0x1B),
      a_idx(0x24, g_fuel),
      a_i32(0),
      a_idx(0x24, g_status),
      a_end(),
    ],
  }
}

///|
/// `$__lf_status` 模板。
pub fn status_v2(g_status : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [a_idx(0x23, g_status), a_end()], }
}

///|
/// `$__lf_dyn_grow` 模板。
pub fn dyn_grow_v2(g_fuel : Int32, f_exhaust : Int32) -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [
      a_idx(0x23, g_fuel),
      a_i64(@cost.GROW_BASE.to_int64()),
      a_idx(0x20, 0),
      a_op(0xAD),
      a_i64(@cost.GROW_PER_PAGE.to_int64()),
      a_op(0x7E),
      a_op(0x7C),
      a_op(0x7D),
      a_idx(0x24, g_fuel),
      a_idx(0x23, g_fuel),
      a_i64(0L),
      a_op(0x53),
      a_if_void(),
      a_idx(0x10, f_exhaust),
      a_end(),
      a_idx(0x20, 0),
      a_end(),
    ],
  }
}

///|
/// `$__lf_dyn_bulk8` 模板。
pub fn dyn_bulk8_v2(g_fuel : Int32, f_exhaust : Int32) -> @wasm.FuncBody {
  {
    locals: [
      { count: 1, valtype: b"\x7f", },
      { count: 1, valtype: b"\x7f", },
      { count: 1, valtype: b"\x7f", },
    ],
    instrs: [
      a_idx(0x23, g_fuel),
      a_i64(@cost.DYN_BASE.to_int64()),
      a_idx(0x20, 2),
      a_op(0xAD),
      a_i64(7L),
      a_op(0x7C),
      a_i64(3L),
      a_op(0x88),
      a_op(0x7C),
      a_op(0x7D),
      a_idx(0x24, g_fuel),
      a_idx(0x23, g_fuel),
      a_i64(0L),
      a_op(0x53),
      a_if_void(),
      a_idx(0x10, f_exhaust),
      a_end(),
      a_idx(0x20, 0),
      a_idx(0x20, 1),
      a_idx(0x20, 2),
      a_end(),
    ],
  }
}

///|
/// `$__lf_dyn_bulk1` 模板。
pub fn dyn_bulk1_v2(g_fuel : Int32, f_exhaust : Int32) -> @wasm.FuncBody {
  {
    locals: [
      { count: 1, valtype: b"\x7f", },
      { count: 1, valtype: b"\x7f", },
      { count: 1, valtype: b"\x7f", },
    ],
    instrs: [
      a_idx(0x23, g_fuel),
      a_i64(@cost.DYN_BASE.to_int64()),
      a_idx(0x20, 2),
      a_op(0xAD),
      a_op(0x7C),
      a_op(0x7D),
      a_idx(0x24, g_fuel),
      a_idx(0x23, g_fuel),
      a_i64(0L),
      a_op(0x53),
      a_if_void(),
      a_idx(0x10, f_exhaust),
      a_end(),
      a_idx(0x20, 0),
      a_idx(0x20, 1),
      a_idx(0x20, 2),
      a_end(),
    ],
  }
}

///|
/// `$__lf_trace_get` 模板。
pub fn trace_get_v2(g_hash : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [a_idx(0x23, g_hash), a_end()], }
}

///|
/// `$__lf_trace_edges_get` 模板。
pub fn trace_edges_get_v2(g_edges : Int32) -> @wasm.FuncBody {
  { locals: [], instrs: [a_idx(0x23, g_edges), a_end()], }
}

///|
/// `$__lf_trace_reset` 模板。
pub fn trace_reset_v2(g_hash : Int32, g_edges : Int32) -> @wasm.FuncBody {
  {
    locals: [],
    instrs: [
      a_i64(-7046029288634856825L),
      a_idx(0x24, g_hash),
      a_i64(0L),
      a_idx(0x24, g_edges),
      a_end(),
    ],
  }
}

///|
/// 候选布局。
priv struct Candidate {
  need_canon : Bool
  need_mem : Bool
  tbl_count : Int32
  need_table_fill : Bool
  orig_def_funcs : Int32
  orig_globals : Int32
  orig_exports : Int32
  f_base : Int32
  g_fuel : Int32
  g_status : Int32
  g_depth : Int32
  g_depth_max : Int32
  g_mem_cap : Int32
  g_tbl_cap : Int32
  g_trace_hash : Int32
  g_trace_edges : Int32
}

///|
/// 候选下的辅助函数索引。
priv struct HelperIdx {
  count : Int32
  canon_f32 : Int32
  canon_f64 : Int32
  mem_guard : Int32
  tbl_guards : Array[Int32]
  status_reset : Int32
  depth_get : Int32
  depth_limit_set : Int32
  mem_cap_set : Int32
  tbl_cap_set : Int32
  dyn_grow : Int32
  dyn_bulk8 : Int32
  dyn_bulk1 : Int32
  dyn_table : Int32
  dyn_table_fill : Int32
  exhaust : Int32
  fuel_get : Int32
  fuel_set : Int32
  status : Int32
  trace_get : Int32
  trace_edges_get : Int32
  trace_reset : Int32
}

///|
/// 按规范顺序分配辅助函数索引。
fn compute_helper_indices(c : Candidate, flags : PolicyFlags) -> HelperIdx {
  let mut fp = c.f_base
  let canon_f32 = if c.need_canon {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let canon_f64 = if c.need_canon {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let mem_guard = if c.need_mem {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let tbl_guards : Array[Int32] = []
  let mut ti = 0
  while ti < c.tbl_count {
    tbl_guards.push(fp)
    fp = fp + 1
    ti = ti + 1
  }
  let status_reset = if flags.needs_status {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let depth_get = if flags.has_stack {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let depth_limit_set = if flags.has_stack {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let mem_cap_set = if flags.has_mem {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let tbl_cap_set = if flags.has_tbl {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let dyn_grow = if flags.has_fuel {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let dyn_bulk8 = if flags.has_fuel {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let dyn_bulk1 = if flags.has_fuel {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let dyn_table = if flags.has_fuel && c.tbl_count > 0 {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let dyn_table_fill = if flags.has_fuel && c.need_table_fill {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let exhaust = if flags.has_fuel {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let fuel_get = if flags.has_fuel {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let fuel_set = if flags.has_fuel {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let status = if flags.has_fuel {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let trace_get = if flags.has_trace_digest {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let trace_edges_get = if flags.has_trace_digest {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  let trace_reset = if flags.has_trace_digest {
    let v = fp
    fp = fp + 1
    v
  } else {
    -1
  }
  {
    count: fp - c.f_base,
    canon_f32,
    canon_f64,
    mem_guard,
    tbl_guards,
    status_reset,
    depth_get,
    depth_limit_set,
    mem_cap_set,
    tbl_cap_set,
    dyn_grow,
    dyn_bulk8,
    dyn_bulk1,
    dyn_table,
    dyn_table_fill,
    exhaust,
    fuel_get,
    fuel_set,
    status,
    trace_get,
    trace_edges_get,
    trace_reset,
  }
}

///|
/// 取表元素引用类型（与生产端同口径）；解析失败返回 `None`（fail-closed）。
fn table_reftype_v2(m : @wasm.Module, table_idx : Int32) -> Bytes? {
  let try_impl = fn() -> Bytes? raise {
    let mut pos = 0
    for imp in m.imports {
      if imp.kind == 0x01 {
        if pos == table_idx {
          let r = @wasm.Reader::new(imp.desc)
          let start = r.offset()
          let b = r.read_byte()
          if b.to_int() == 0x63 || b.to_int() == 0x64 {
            let _ = @wasm.read_heaptype_imm(r)
          }
          return Some(r.slice(start, r.offset()))
        }
        pos = pos + 1
      }
    }
    let def_idx = table_idx - pos
    if def_idx != 0 {
      return None
    }
    let mut payload : Bytes? = None
    for (id, p) in m.passthrough {
      if id == @wasm.SEC_TABLE {
        payload = Some(p)
      }
    }
    let sec = match payload {
      Some(p) => p
      None => return None
    }
    let r = @wasm.Reader::new(sec)
    let n = @wasm.u32_index(@wasm.read_uleb32(r))
    if n == 0 {
      return None
    }
    let first = r.read_byte()
    if first.to_int() == 0x40 {
      let _ = r.read_byte()
      let start = r.offset()
      let b = r.read_byte()
      if b.to_int() == 0x63 || b.to_int() == 0x64 {
        let _ = @wasm.read_heaptype_imm(r)
      }
      return Some(r.slice(start, r.offset()))
    }
    if first.to_int() == 0x63 || first.to_int() == 0x64 {
      let start = r.offset() - 1
      let _ = @wasm.read_heaptype_imm(r)
      return Some(r.slice(start, r.offset()))
    }
    Some(Bytes::from_array([first]))
  }
  try try_impl() catch {
    _ => None
  } noraise {
    v => v
  }
}

///|
/// 计算某个候选下的尾部条目数。
fn candidate_helpers(
  m : @wasm.Module,
  flags : PolicyFlags,
  c : Candidate,
  h : HelperIdx,
  policy : @cost.PolicyIdentity,
) -> Array[(@wasm.FuncBody, Array[Byte], Array[Byte])]? {
  let out : Array[(@wasm.FuncBody, Array[Byte], Array[Byte])] = []
  if c.need_canon {
    out.push((canon_f32_v2(), [0x7D], [0x7D]))
    out.push((canon_f64_v2(), [0x7C], [0x7C]))
  }
  if c.need_mem {
    let action = match policy.memory_quota {
      Some(q) => q.on_exceed
      None => @cost.QuotaExceedAction::TrapStatus
    }
    out.push(
      (
        mem_guard_v2(c.g_mem_cap, c.g_status, action, h.dyn_grow),
        [0x7F],
        [0x7F],
      ),
    )
  }
  let mut ti = 0
  while ti < c.tbl_count {
    let action = match policy.table_quota {
      Some(q) => q.on_exceed
      None => @cost.QuotaExceedAction::TrapStatus
    }
    let rt = match table_reftype_v2(m, 0) {
      Some(r) => r
      None => return None
    }
    let params : Array[Byte] = []
    for b in rt.to_array() {
      params.push(b)
    }
    params.push(0x7F)
    out.push(
      (
        tbl_guard_v2(0, c.g_tbl_cap, c.g_status, action, h.dyn_table),
        params,
        [0x7F],
      ),
    )
    ti = ti + 1
  }
  if flags.needs_status {
    out.push((status_reset_v2(c.g_status, c.g_depth), [], []))
  }
  if flags.has_stack {
    out.push((depth_get_v2(c.g_depth), [], [0x7F]))
    out.push((depth_set_v2(c.g_depth_max), [0x7F], []))
  }
  if flags.has_mem {
    out.push((mem_cap_set_v2(c.g_mem_cap), [0x7F], []))
  }
  if flags.has_tbl {
    out.push((tbl_cap_set_v2(c.g_tbl_cap), [0x7F], []))
  }
  if flags.has_fuel {
    out.push((dyn_grow_v2(c.g_fuel, h.exhaust), [0x7F], [0x7F]))
    out.push(
      (
        dyn_bulk8_v2(c.g_fuel, h.exhaust),
        [0x7F, 0x7F, 0x7F],
        [0x7F, 0x7F, 0x7F],
      ),
    )
    out.push(
      (
        dyn_bulk1_v2(c.g_fuel, h.exhaust),
        [0x7F, 0x7F, 0x7F],
        [0x7F, 0x7F, 0x7F],
      ),
    )
    if c.tbl_count > 0 {
      out.push((dyn_table_v2(c.g_fuel, h.exhaust), [], []))
    }
    if c.need_table_fill {
      out.push((dyn_table_fill_v2(c.g_fuel, h.exhaust), [0x7F], [0x7F]))
    }
    out.push((exhaust_v2(c.g_status), [], []))
    out.push((fuel_get_v2(c.g_fuel), [], [0x7E]))
    out.push((fuel_set_v2(c.g_fuel, c.g_status), [0x7E], []))
    out.push((status_v2(c.g_status), [], [0x7F]))
  }
  if flags.has_trace_digest {
    out.push((trace_get_v2(c.g_trace_hash), [], [0x7E]))
    out.push((trace_edges_get_v2(c.g_trace_edges), [], [0x7E]))
    out.push((trace_reset_v2(c.g_trace_hash, c.g_trace_edges), [], []))
  }
  Some(out)
}

///|
fn has_table_fill_v2(m : @wasm.Module, orig_def_funcs : Int32) -> Bool {
  let mut gi = 0
  while gi < orig_def_funcs && gi < m.codes.length() {
    for ins in m.codes[gi].instrs {
      if ins.opcode == 0xFC11 {
        return true
      }
    }
    gi = gi + 1
  }
  false
}

///|
/// 尝试一个候选。
fn try_candidate(
  m : @wasm.Module,
  policy : @cost.PolicyIdentity,
  flags : PolicyFlags,
  c : Candidate,
) -> AbiV2? {
  let n_imp_f = m.imported_func_count()
  let n_def = m.funcs.length()
  if m.codes.length() != n_def {
    return None
  }
  if c.orig_def_funcs < 0 || c.orig_globals < 0 || c.orig_exports < 0 {
    return None
  }
  let mut next_g = c.orig_globals
  let cg_fuel = if flags.has_fuel {
    let v = next_g
    next_g = next_g + 1
    v
  } else {
    -1
  }
  let cg_status = if flags.needs_status {
    let v = next_g
    next_g = next_g + 1
    v
  } else {
    -1
  }
  let cg_depth = if flags.has_stack {
    let v = next_g
    next_g = next_g + 1
    v
  } else {
    -1
  }
  let cg_depth_max = if flags.has_stack {
    let v = next_g
    next_g = next_g + 1
    v
  } else {
    -1
  }
  let cg_mem_cap = if flags.has_mem {
    let v = next_g
    next_g = next_g + 1
    v
  } else {
    -1
  }
  let cg_tbl_cap = if flags.has_tbl {
    let v = next_g
    next_g = next_g + 1
    v
  } else {
    -1
  }
  let cg_trace_hash = if flags.has_trace_digest {
    let v = next_g
    next_g = next_g + 1
    v
  } else {
    -1
  }
  let cg_trace_edges = if flags.has_trace_digest {
    let v = next_g
    next_g = next_g + 1
    v
  } else {
    -1
  }
  let c : Candidate = {
    ..c,
    g_fuel: cg_fuel,
    g_status: cg_status,
    g_depth: cg_depth,
    g_depth_max: cg_depth_max,
    g_mem_cap: cg_mem_cap,
    g_tbl_cap: cg_tbl_cap,
    g_trace_hash: cg_trace_hash,
    g_trace_edges: cg_trace_edges,
  }
  let h = compute_helper_indices(c, flags)
  if c.f_base + h.count != n_imp_f + n_def {
    return None
  }
  // 配额/规范化启用但候选声称没有守卫/规范化辅助函数时，客体函数体不得含对应敏感指令。
  if flags.has_nan && !c.need_canon {
    let mut gi = 0
    while gi < c.orig_def_funcs {
      for ins in m.codes[gi].instrs {
        if @wasm.needs_nan_canon_f32(ins.opcode) ||
          @wasm.needs_nan_canon_f64(ins.opcode) {
          return None
        }
      }
      gi = gi + 1
    }
  }
  if flags.has_mem && !c.need_mem {
    let mut gi = 0
    while gi < c.orig_def_funcs {
      for ins in m.codes[gi].instrs {
        if ins.opcode == 0x40 {
          return None
        }
      }
      gi = gi + 1
    }
  }
  if flags.has_tbl && c.tbl_count == 0 {
    let mut gi = 0
    while gi < c.orig_def_funcs {
      for ins in m.codes[gi].instrs {
        if ins.opcode == 0xFC0F {
          return None
        }
      }
      gi = gi + 1
    }
  }
  if flags.has_fuel &&
    has_table_fill_v2(m, c.orig_def_funcs) != c.need_table_fill {
    return None
  }
  // 多值返回 block 类型：按 guest 函数首现顺序去重。
  let block_types : Array[Array[Byte]] = []
  let mut gi = 0
  while gi < c.orig_def_funcs {
    let ft = try @wasm.func_type_of(m, n_imp_f + gi) catch {
      _ => return None
    } noraise {
      v => v
    }
    match ft {
      Some(f) =>
        if f.results.length() > 1 {
          let dup = block_types.any(fn(r) {
            r.length() == f.results.length() &&
            ({
              let mut k = 0
              let mut same = true
              while k < r.length() {
                if r[k] != f.results[k] {
                  same = false
                }
                k = k + 1
              }
              same
            })
          })
          if !dup {
            block_types.push(f.results)
          }
        }
      None => return None
    }
    gi = gi + 1
  }
  let helper_specs = match candidate_helpers(m, flags, c, h, policy) {
    Some(hs) => hs
    None => return None
  }
  let tail_entries = block_types.length() + helper_specs.length()
  if m.types.length() < tail_entries {
    return None
  }
  let orig_entries = m.types.length() - tail_entries
  let orig_types = @wasm.type_index_count(m.types[0:orig_entries].to_owned())
  // 逐步填充期望类型条目。
  let expected_types : Array[Bytes] = []
  for r in block_types {
    expected_types.push(func_type_v2([], r))
  }
  for (_, params, results) in helper_specs {
    expected_types.push(func_type_v2(params, results))
  }
  let mut ti = 0
  while ti < expected_types.length() {
    if !bytes_eq(m.types[orig_entries + ti], expected_types[ti]) {
      return None
    }
    ti = ti + 1
  }
  // 函数节尾部类型索引。
  let mut hi = 0
  while hi < helper_specs.length() {
    let want_type = orig_types + block_types.length() + hi
    if m.funcs[c.orig_def_funcs + hi] != want_type {
      return None
    }
    hi = hi + 1
  }
  // 尾部函数体逐个模板比对。
  let mut fi = 0
  while fi < helper_specs.length() {
    let (body, _, _) = helper_specs[fi]
    let got = m.codes[c.orig_def_funcs + fi]
    if !locals_equal(got.locals, body.locals) ||
      !instrs_equal(got.instrs, body.instrs) {
      return None
    }
    fi = fi + 1
  }
  // 尾部全局。
  let expected_globals : Array[Bytes] = []
  if flags.has_fuel {
    expected_globals.push(
      i64_global_v2(
        match policy.fuel {
          Some(f) => f.start_fuel
          None => 0L
        },
      ),
    )
  }
  if flags.needs_status {
    expected_globals.push(i32_global_v2(0))
  }
  if flags.has_stack {
    expected_globals.push(i32_global_v2(0))
    expected_globals.push(
      i32_global_v2(
        match policy.stack_depth {
          Some(s) => s.max_limit
          None => 0
        },
      ),
    )
  }
  if flags.has_mem {
    expected_globals.push(
      i32_global_v2(
        match policy.memory_quota {
          Some(q) => q.max_pages
          None => 0
        },
      ),
    )
  }
  if flags.has_tbl {
    expected_globals.push(
      i32_global_v2(
        match policy.table_quota {
          Some(q) => q.max_elems
          None => 0
        },
      ),
    )
  }
  if flags.has_trace_digest {
    expected_globals.push(i64_global_v2(-7046029288634856825L))
    expected_globals.push(i64_global_v2(0L))
  }
  let mut g = 0
  while g < expected_globals.length() {
    if !bytes_eq(m.globals[c.orig_globals + g], expected_globals[g]) {
      return None
    }
    g = g + 1
  }
  // 尾部导出。
  let expected_export_count = (if flags.has_fuel { 3 } else { 0 }) +
    (if flags.needs_status { 1 } else { 0 }) +
    (if flags.has_stack { 2 } else { 0 }) +
    (if flags.has_mem { 1 } else { 0 }) +
    (if flags.has_tbl { 1 } else { 0 }) +
    (if flags.has_trace_digest { 3 } else { 0 })
  if c.orig_exports + expected_export_count != m.exports.length() {
    return None
  }
  // 期望导出逐项比较。
  let want_exports : Array[(String, Int32)] = []
  if flags.has_fuel {
    want_exports.push(("__lf_fuel_get", h.fuel_get))
    want_exports.push(("__lf_fuel_set", h.fuel_set))
    want_exports.push(("__lf_status", h.status))
  }
  if flags.needs_status {
    want_exports.push(("__lf_status_reset", h.status_reset))
  }
  if flags.has_stack {
    want_exports.push(("__lf_depth_get", h.depth_get))
    want_exports.push(("__lf_depth_limit_set", h.depth_limit_set))
  }
  if flags.has_mem {
    want_exports.push(("__lf_mem_cap_set", h.mem_cap_set))
  }
  if flags.has_tbl {
    want_exports.push(("__lf_tbl_cap_set", h.tbl_cap_set))
  }
  if flags.has_trace_digest {
    want_exports.push(("__lf_trace_get", h.trace_get))
    want_exports.push(("__lf_trace_edges_get", h.trace_edges_get))
    want_exports.push(("__lf_trace_reset", h.trace_reset))
  }
  let mut ei = 0
  while ei < want_exports.length() {
    let e = m.exports[c.orig_exports + ei]
    let (name, idx) = want_exports[ei]
    if e.name != name || e.kind != 0x00 || e.index != idx {
      return None
    }
    ei = ei + 1
  }
  let abi : AbiV2 = {
    n_imp_f,
    n_imp_g: m.imported_global_count(),
    orig_def_funcs: c.orig_def_funcs,
    orig_globals: c.orig_globals,
    orig_exports: c.orig_exports,
    orig_types,
    f_base: c.f_base,
    need_canon: c.need_canon,
    f_canon_f32: h.canon_f32,
    f_canon_f64: h.canon_f64,
    need_mem_guard: c.need_mem,
    f_mem_guard: h.mem_guard,
    tbl_indices: if c.tbl_count > 0 {
      [0]
    } else {
      []
    },
    f_tbl_guards: h.tbl_guards,
    f_status_reset: h.status_reset,
    f_depth_get: h.depth_get,
    f_depth_limit_set: h.depth_limit_set,
    f_mem_cap_set: h.mem_cap_set,
    f_tbl_cap_set: h.tbl_cap_set,
    f_dyn_grow: h.dyn_grow,
    f_dyn_bulk8: h.dyn_bulk8,
    f_dyn_bulk1: h.dyn_bulk1,
    f_dyn_table: h.dyn_table,
    f_dyn_table_fill: h.dyn_table_fill,
    f_exhaust: h.exhaust,
    f_fuel_get: h.fuel_get,
    f_fuel_set: h.fuel_set,
    f_status: h.status,
    f_trace_get: h.trace_get,
    f_trace_edges_get: h.trace_edges_get,
    f_trace_reset: h.trace_reset,
    g_fuel: c.g_fuel,
    g_status: c.g_status,
    g_depth: c.g_depth,
    g_depth_max: c.g_depth_max,
    g_mem_cap: c.g_mem_cap,
    g_tbl_cap: c.g_tbl_cap,
    g_trace_hash: c.g_trace_hash,
    g_trace_edges: c.g_trace_edges,
  }
  Some(abi)
}

///|
/// 识别 ABI v2。失败时追加 `VF-101` 并返回 `None`。
pub fn identify_abi_v2(
  m : @wasm.Module,
  policy : @cost.PolicyIdentity,
  violations : Array[ViolationV2],
) -> AbiV2? {
  let flags = policy_flags(policy)
  if flags.has_trace_bitmap {
    push_violation(
      violations,
      VF_101,
      -1,
      -1,
      "ABI v2：bitmap trace 不在 V1 支持范围内（仅 digest）",
    )
    return None
  }
  let n_imp_f = m.imported_func_count()
  let n_def = m.funcs.length()
  let n_g = m.globals.length()
  let n_e = m.exports.length()
  if m.codes.length() != n_def {
    push_violation(
      violations,
      VF_101,
      -1,
      -1,
      "函数节与代码节数量不一致",
    )
    return None
  }
  let canon_choices : Array[Bool] = if flags.has_nan {
    [true, false]
  } else {
    [false]
  }
  let mem_choices : Array[Bool] = if flags.has_mem {
    [true, false]
  } else {
    [false]
  }
  let tbl_choices : Array[Int32] = if flags.has_tbl { [1, 0] } else { [0] }
  let fill_choices : Array[Bool] = if flags.has_fuel {
    [true, false]
  } else {
    [false]
  }
  // 先算辅助项数量下界，快速排除明显不匹配的候选。
  let base_helpers = (if flags.needs_status { 1 } else { 0 }) +
    (if flags.has_stack { 2 } else { 0 }) +
    (if flags.has_mem { 1 } else { 0 }) +
    (if flags.has_tbl { 1 } else { 0 }) +
    (if flags.has_fuel { 7 } else { 0 }) +
    (if flags.has_trace_digest { 3 } else { 0 })
  let base_globals = (if flags.has_fuel { 1 } else { 0 }) +
    (if flags.needs_status { 1 } else { 0 }) +
    (if flags.has_stack { 2 } else { 0 }) +
    (if flags.has_mem { 1 } else { 0 }) +
    (if flags.has_tbl { 1 } else { 0 }) +
    (if flags.has_trace_digest { 2 } else { 0 })
  let base_exports = (if flags.has_fuel { 3 } else { 0 }) +
    (if flags.needs_status { 1 } else { 0 }) +
    (if flags.has_stack { 2 } else { 0 }) +
    (if flags.has_mem { 1 } else { 0 }) +
    (if flags.has_tbl { 1 } else { 0 }) +
    (if flags.has_trace_digest { 3 } else { 0 })
  for need_canon in canon_choices {
    for need_mem in mem_choices {
      for tbl_count in tbl_choices {
        for need_table_fill in fill_choices {
          let helpers = base_helpers +
            (if need_canon { 2 } else { 0 }) +
            (if need_mem { 1 } else { 0 }) +
            tbl_count +
            (if flags.has_fuel && tbl_count > 0 { 1 } else { 0 }) +
            (if need_table_fill { 1 } else { 0 })
          let orig_def_funcs = n_def - helpers
          let orig_globals = n_g - base_globals
          if orig_def_funcs < 0 || orig_globals < 0 || n_e < base_exports {
            continue
          }
          let orig_exports = n_e - base_exports
          let c : Candidate = {
            need_canon,
            need_mem,
            tbl_count,
            need_table_fill,
            orig_def_funcs,
            orig_globals,
            orig_exports,
            f_base: n_imp_f + orig_def_funcs,
            g_fuel: -1,
            g_status: -1,
            g_depth: -1,
            g_depth_max: -1,
            g_mem_cap: -1,
            g_tbl_cap: -1,
            g_trace_hash: -1,
            g_trace_edges: -1,
          }
          match try_candidate(m, policy, flags, c) {
            Some(abi) => return Some(abi)
            None => ()
          }
        }
      }
    }
  }
  push_violation(
    violations,
    VF_101,
    -1,
    -1,
    "找不到完整的 ABI v2 尾部布局（类型/函数/全局/导出/辅助函数模板不匹配）",
  )
  None
}
