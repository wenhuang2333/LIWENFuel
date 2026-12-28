///|
/// Phase C C3：`gc-restricted-1` 的静态预扣插桩、擦除与独立复核。
///
/// 与 Core 的 `instrument` 分开实现：GC 插桩只处理 `0xFB 0x14`–`0x17` 四条
/// 转换指令，追加独立的 `gc-metering-layout-v1`（四个函数与两个全局），
/// 在每个站点前插入静态预扣片段。制品身份绑定 `gc-restricted-1`、
/// `gc-cost-v1` 与布局摘要；`receipt_ready` 保持 `false`。
///
/// fail-closed：非规范编码、Profile 外指令、无站点模块、布局缺失或站点与
/// 片段不匹配都直接报错，不产生部分制品。

///|
pub const GC_INSTRUMENT_SCHEMA_VERSION : String = "gc-instrument-v1"

///|
pub const GC_INSTRUMENT_CHECK_SCHEMA_VERSION : String = "gc-instrument-check-v1"

///|
pub const GC_METERING_LAYOUT_V1_ID : String = "gc-metering-layout-v1"

///|
pub const GC_INSTRUMENT_STATUS : String = "instrumented-static"

///|
pub const GC_INSTRUMENT_CHECK_STATUS : String = "verified"

///|
pub const GC_INSTRUMENT_MISMATCH_STATUS : String = "mismatch"

///|
/// 插桩模块的初始燃料，与 Core 默认值一致。
pub const GC_INSTRUMENT_START_FUEL : Int64 = 100000000L

///|
/// 一条被插桩的转换指令站点。
pub(all) struct GcInstrumentSite {
  body_index : Int32
  offset : Int32
  subopcode : Int32
  name : String
  cost : Int32
}

///|
/// `gc-metering-layout-v1` 的规范文本。
///
/// 布局只覆盖追加块的签名、索引顺序、全局类型/可变性与导出映射，
/// 不覆盖辅助函数的指令体；函数体语义由成本规则与验证层分别绑定。
pub fn gc_metering_layout_v1_canonical() -> String {
  let b = StringBuilder()
  b.write_string("gc-metering-layout-v1\n")
  b.write_string("version|gc-restricted-1\n")
  b.write_string("order|append-only|types,funcs,globals,exports\n")
  b.write_string("type|0|()->()\n")
  b.write_string("type|1|()->i64\n")
  b.write_string("type|2|(i64)->()\n")
  b.write_string("type|3|()->i32\n")
  b.write_string("function|F_EXHAUST|0\n")
  b.write_string("function|fuel_get|1\n")
  b.write_string("function|fuel_set|2\n")
  b.write_string("function|status|3\n")
  b.write_string("global|G_FUEL|mut|i64\n")
  b.write_string("global|G_STATUS|mut|i32\n")
  b.write_string("export|fuel_get|function|1\n")
  b.write_string("export|fuel_set|function|2\n")
  b.write_string("export|status|function|3\n")
  b.write_string("indices|original-prefix-preserved\n")
  b.to_string()
}

///|
/// `gc-metering-layout-v1` 的布局摘要。
pub fn gc_metering_layout_v1_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(gc_metering_layout_v1_canonical()))
}

///|
/// 一次 GC 插桩报告。
pub(all) struct GcInstrumentReport {
  schema_version : String
  profile_version : String
  cost_model : String
  cost_model_sha256 : String
  layout_id : String
  layout_sha256 : String
  status : String
  original_sha256 : String
  instrumented_sha256 : String
  erased_sha256 : String
  start_fuel : Int64
  body_count : Int32
  instruction_count : Int32
  site_count : Int32
  charge_points : Int32
  static_cost_total : Int64
  receipt_ready : Bool
  sites : Array[GcInstrumentSite]
  report_sha256 : String
}

///|
/// 一次 GC 插桩独立复核报告。
pub(all) struct GcInstrumentCheckReport {
  schema_version : String
  profile_version : String
  cost_model : String
  cost_model_sha256 : String
  layout_id : String
  layout_sha256 : String
  status : String
  original_sha256 : String
  instrumented_sha256 : String
  erased_sha256 : String
  erased_bytes_equal : Bool
  report_bound : Bool
  expected_sites : Int32
  checked_sites : Int32
  mismatches : Array[String]
  check_sha256 : String
}

///|
/// 追加布局使用的索引。
priv struct Gc3Indices {
  fuel_global : Int32
  status_global : Int32
  exhaust_func : Int32
  fuel_get : Int32
  fuel_set : Int32
  status_fget : Int32
}

///|
fn gc3_mk(opcode : Int32, imm : @wasm.Imm, offset : Int32) -> @wasm.Instr {
  { opcode, name: @wasm.opcode_name(opcode), imm, offset, }
}

///|
fn gc3_op(code : Int32) -> @wasm.Instr {
  gc3_mk(code, @wasm.Imm::None, -1)
}

///|
/// 静态预扣片段（S-EAGER）：先扣费，再在余额为负时进入耗尽函数。
/// 片段栈中性，插入在转换指令之前。
fn gc3_eager_fragment(
  fuel_global : Int32,
  exhaust_func : Int32,
  cost : Int32,
  offset : Int32,
) -> Array[@wasm.Instr] {
  [
    gc3_mk(0x23, @wasm.Imm::Idx(fuel_global), offset),
    gc3_mk(0x42, @wasm.Imm::I64(cost.to_int64()), offset),
    gc3_op(0x7D), // i64.sub
    gc3_mk(0x24, @wasm.Imm::Idx(fuel_global), offset),
    gc3_mk(0x23, @wasm.Imm::Idx(fuel_global), offset),
    gc3_mk(0x42, @wasm.Imm::I64(0L), offset),
    gc3_op(0x53), // i64.lt_s
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), offset), // if void
    gc3_mk(0x10, @wasm.Imm::Idx(exhaust_func), offset),
    gc3_op(0x0B), // end
  ]
}

///|
/// 追加布局的四个类型条目。
fn gc3_layout_type_bytes(index : Int32) -> Bytes {
  match index {
    0 => b"\x60\x00\x00"
    1 => b"\x60\x00\x01\x7e"
    2 => b"\x60\x01\x7e\x00"
    _ => b"\x60\x00\x01\x7f"
  }
}

///|
fn gc3_global_i64(init : Int64) -> Bytes {
  let out = []
  out.push(b'\x7e')
  out.push(b'\x01')
  out.push(b'\x42') // i64.const
  for b in @wasm.encode_sleb64(init).to_array() {
    out.push(b)
  }
  out.push(b'\x0b')
  Bytes::from_array(out)
}

///|
fn gc3_global_i32(init : Int32) -> Bytes {
  let out = []
  out.push(b'\x7f')
  out.push(b'\x01')
  out.push(b'\x41') // i32.const
  for b in @wasm.encode_sleb32(init).to_array() {
    out.push(b)
  }
  out.push(b'\x0b')
  Bytes::from_array(out)
}

///|
fn gc3_exhaust_body(idx : Gc3Indices) -> Array[@wasm.Instr] {
  [
    gc3_mk(0x41, @wasm.Imm::I32(1), -1),
    gc3_mk(0x24, @wasm.Imm::Idx(idx.status_global), -1),
    gc3_op(0x00), // unreachable
    gc3_op(0x0B),
  ]
}

///|
fn gc3_fuel_get_body(idx : Gc3Indices) -> Array[@wasm.Instr] {
  [gc3_mk(0x23, @wasm.Imm::Idx(idx.fuel_global), -1), gc3_op(0x0B)]
}

///|
fn gc3_fuel_set_body(idx : Gc3Indices) -> Array[@wasm.Instr] {
  let fuel_max = 4611686018427387903L
  [
    gc3_mk(0x42, @wasm.Imm::I64(0L), -1),
    gc3_mk(0x42, @wasm.Imm::I64(fuel_max), -1),
    gc3_mk(0x20, @wasm.Imm::Idx(0), -1),
    gc3_mk(0x20, @wasm.Imm::Idx(0), -1),
    gc3_mk(0x42, @wasm.Imm::I64(fuel_max), -1),
    gc3_op(0x55), // i64.gt_s
    gc3_op(0x1B), // select
    gc3_mk(0x20, @wasm.Imm::Idx(0), -1),
    gc3_mk(0x42, @wasm.Imm::I64(0L), -1),
    gc3_op(0x53), // i64.lt_s
    gc3_op(0x1B), // select
    gc3_mk(0x24, @wasm.Imm::Idx(idx.fuel_global), -1),
    gc3_mk(0x41, @wasm.Imm::I32(0), -1),
    gc3_mk(0x24, @wasm.Imm::Idx(idx.status_global), -1),
    gc3_op(0x0B),
  ]
}

///|
fn gc3_status_body(idx : Gc3Indices) -> Array[@wasm.Instr] {
  [gc3_mk(0x23, @wasm.Imm::Idx(idx.status_global), -1), gc3_op(0x0B)]
}

///|
/// 计算追加布局的索引。
fn gc3_indices(
  imported_funcs : Int32,
  defined_funcs : Int32,
  imported_globals : Int32,
  defined_globals : Int32,
) -> Gc3Indices {
  let g_fuel = imported_globals + defined_globals
  let g_status = g_fuel + 1
  let f_base = imported_funcs + defined_funcs
  {
    fuel_global: g_fuel,
    status_global: g_status,
    exhaust_func: f_base,
    fuel_get: f_base + 1,
    fuel_set: f_base + 2,
    status_fget: f_base + 3,
  }
}

///|
/// 在模块末尾追加 `gc-metering-layout-v1`，保留原有索引前缀。
fn gc3_append_layout(
  m : @wasm.Module,
  idx : Gc3Indices,
  new_codes : Array[@wasm.FuncBody],
) -> @wasm.Module {
  let types = []
  for t in m.types {
    types.push(t)
  }
  let t_base = @wasm.type_index_count(m.types)
  let mut k = 0
  while k < 4 {
    types.push(gc3_layout_type_bytes(k))
    k = k + 1
  }
  let funcs = []
  for t in m.funcs {
    funcs.push(t)
  }
  funcs.push(t_base)
  funcs.push(t_base + 1)
  funcs.push(t_base + 2)
  funcs.push(t_base + 3)
  let globals = []
  for g in m.globals {
    globals.push(g)
  }
  globals.push(gc3_global_i64(GC_INSTRUMENT_START_FUEL))
  globals.push(gc3_global_i32(0))
  let codes = []
  for c in new_codes {
    codes.push(c)
  }
  codes.push({ locals: [], instrs: gc3_exhaust_body(idx), })
  codes.push({ locals: [], instrs: gc3_fuel_get_body(idx), })
  codes.push({ locals: [], instrs: gc3_fuel_set_body(idx), })
  codes.push({ locals: [], instrs: gc3_status_body(idx), })
  let exports = []
  for e in m.exports {
    exports.push(e)
  }
  exports.push({ name: "__lf_fuel_get", kind: 0x00, index: idx.fuel_get, })
  exports.push({ name: "__lf_fuel_set", kind: 0x00, index: idx.fuel_set, })
  exports.push({ name: "__lf_status", kind: 0x00, index: idx.status_fget, })
  {
    types,
    imports: m.imports,
    funcs,
    globals,
    exports,
    start: m.start,
    codes,
    passthrough: m.passthrough,
    customs: m.customs,
  }
}

///|
/// 子操作码对应的规范名称。
fn gc3_name(subopcode : Int32) -> String {
  match subopcode {
    0x14 => "ref.test"
    0x15 => "ref.test null"
    0x16 => "ref.cast"
    0x17 => "ref.cast null"
    _ => "unknown"
  }
}

///|
/// 指令是否为 `gc-restricted-1` 支持的转换指令。
fn gc3_is_cast(instr : @wasm.Instr) -> Bool {
  if instr.opcode < 0xFB14 || instr.opcode > 0xFB17 {
    return false
  }
  match instr.imm {
    @wasm.Imm::RefType(value) => value == b'\x70' || value == b'\x6F'
    _ => false
  }
}

///|
fn gc3_imm_idx(imm : @wasm.Imm) -> Int32? {
  match imm {
    @wasm.Imm::Idx(value) => Some(value)
    _ => None
  }
}

///|
fn gc3_imm_i64(imm : @wasm.Imm) -> Int64? {
  match imm {
    @wasm.Imm::I64(value) => Some(value)
    _ => None
  }
}

///|
/// 在 `instrs[i]` 处匹配完整的静态预扣片段；不匹配返回 `None`。
///
/// 只按指令形态与索引匹配，金额由调用方按成本规则核对。
fn gc3_match_fragment(
  instrs : Array[@wasm.Instr],
  i : Int32,
  fuel_global : Int32,
  exhaust_func : Int32,
) -> Int64? {
  if i + 9 >= instrs.length() {
    return None
  }
  if instrs[i].opcode != 0x23 || gc3_imm_idx(instrs[i].imm) != Some(fuel_global) {
    return None
  }
  let amount = match gc3_imm_i64(instrs[i + 1].imm) {
    Some(value) => value
    None => return None
  }
  if instrs[i + 1].opcode != 0x42 {
    return None
  }
  if instrs[i + 2].opcode != 0x7D {
    return None
  }
  if instrs[i + 3].opcode != 0x24 ||
    gc3_imm_idx(instrs[i + 3].imm) != Some(fuel_global) {
    return None
  }
  if instrs[i + 4].opcode != 0x23 ||
    gc3_imm_idx(instrs[i + 4].imm) != Some(fuel_global) {
    return None
  }
  if instrs[i + 5].opcode != 0x42 || gc3_imm_i64(instrs[i + 5].imm) != Some(0L) {
    return None
  }
  if instrs[i + 6].opcode != 0x53 {
    return None
  }
  if instrs[i + 7].opcode != 0x04 {
    return None
  }
  match instrs[i + 7].imm {
    @wasm.Imm::BlockType(value) => if value != b'\x40' { return None }
    _ => return None
  }
  if instrs[i + 8].opcode != 0x10 ||
    gc3_imm_idx(instrs[i + 8].imm) != Some(exhaust_func) {
    return None
  }
  if instrs[i + 9].opcode != 0x0B {
    return None
  }
  Some(amount)
}

///|
/// 擦除一个函数体中的全部片段；站点按出现顺序返回。
///
/// 片段未跟转换指令、转换指令前无片段、或片段金额不是该规则的静态成本
/// 都按失败处理，不产生“看起来擦干净”的部分结果。
fn gc3_strip_body(
  body : @wasm.FuncBody,
  body_index : Int32,
  idx : Gc3Indices,
  sites : Array[GcInstrumentSite],
) -> Array[@wasm.Instr] raise @wasm.LfError {
  let out : Array[@wasm.Instr] = []
  let instrs = body.instrs
  let mut i = 0
  let mut just_stripped = false
  while i < instrs.length() {
    match gc3_match_fragment(instrs, i, idx.fuel_global, idx.exhaust_func) {
      Some(amount) => {
        let next = i + 10
        if next >= instrs.length() || !gc3_is_cast(instrs[next]) {
          raise @wasm.LfError::Malformed(
            "charge fragment is not followed by a supported cast",
            instrs[i].offset,
          )
        }
        let subopcode = instrs[next].opcode - 0xFB00
        let found = match gc_cost_rule_v1(subopcode) {
          Some(value) => value
          None =>
            raise @wasm.LfError::Unsupported(
              "GC instruction without a gc-cost-v1 rule: " + gc3_name(subopcode),
              instrs[next].offset,
            )
        }
        if amount != found.base.to_int64() {
          raise @wasm.LfError::Malformed(
            "charge fragment amount does not match gc-cost-v1",
            instrs[i].offset,
          )
        }
        sites.push({
          body_index,
          offset: instrs[next].offset,
          subopcode,
          name: gc3_name(subopcode),
          cost: found.base,
        })
        just_stripped = true
        i = next
      }
      None => {
        if gc3_is_cast(instrs[i]) {
          if just_stripped {
            just_stripped = false
          } else {
            raise @wasm.LfError::Malformed(
              "supported cast without a charge fragment",
              instrs[i].offset,
            )
          }
        } else if just_stripped {
          raise @wasm.LfError::Malformed(
            "charge fragment is not followed by a supported cast",
            instrs[i].offset,
          )
        }
        out.push(instrs[i])
        i = i + 1
      }
    }
  }
  if just_stripped {
    raise @wasm.LfError::Malformed(
      "charge fragment is not followed by a supported cast", -1,
    )
  }
  out
}

///|
/// 校验模块末尾的 `gc-metering-layout-v1`；前缀计数来自擦除目标。
fn gc3_validate_layout(
  m : @wasm.Module,
  orig_types : Int32,
  orig_funcs : Int32,
  orig_globals : Int32,
  orig_exports : Int32,
  orig_codes : Int32,
) -> Unit raise @wasm.LfError {
  if m.types.length() != orig_types + 4 ||
    m.funcs.length() != orig_funcs + 4 ||
    m.globals.length() != orig_globals + 2 ||
    m.exports.length() != orig_exports + 3 ||
    m.codes.length() != orig_codes + 4 {
    raise @wasm.LfError::Malformed(
      "module does not carry gc-metering-layout-v1 appends", -1,
    )
  }
  let prefix : Array[Bytes] = []
  let mut ti = 0
  while ti < orig_types {
    prefix.push(m.types[ti])
    ti = ti + 1
  }
  let t_base = @wasm.type_index_count(prefix)
  let mut k = 0
  while k < 4 {
    if m.types[orig_types + k] != gc3_layout_type_bytes(k) {
      raise @wasm.LfError::Malformed(
        "gc-metering-layout-v1 type entry mismatch", -1,
      )
    }
    if m.funcs[orig_funcs + k] != t_base + k {
      raise @wasm.LfError::Malformed(
        "gc-metering-layout-v1 function type index mismatch", -1,
      )
    }
    k = k + 1
  }
  if m.globals[orig_globals] != gc3_global_i64(GC_INSTRUMENT_START_FUEL) ||
    m.globals[orig_globals + 1] != gc3_global_i32(0) {
    raise @wasm.LfError::Malformed(
      "gc-metering-layout-v1 global entry mismatch", -1,
    )
  }
  let idx = gc3_indices(
    m.imported_func_count(),
    orig_funcs,
    m.imported_global_count(),
    orig_globals,
  )
  let e0 = m.exports[orig_exports]
  let e1 = m.exports[orig_exports + 1]
  let e2 = m.exports[orig_exports + 2]
  if e0.name != "__lf_fuel_get" ||
    e0.kind != b'\x00' ||
    e0.index != idx.fuel_get ||
    e1.name != "__lf_fuel_set" ||
    e1.kind != b'\x00' ||
    e1.index != idx.fuel_set ||
    e2.name != "__lf_status" ||
    e2.kind != b'\x00' ||
    e2.index != idx.status_fget {
    raise @wasm.LfError::Malformed(
      "gc-metering-layout-v1 export entry mismatch", -1,
    )
  }
  // 追加函数体必须与规范体逐指令一致。
  gc3_compare_body(m.codes[orig_codes], gc3_exhaust_body(idx))
  gc3_compare_body(m.codes[orig_codes + 1], gc3_fuel_get_body(idx))
  gc3_compare_body(m.codes[orig_codes + 2], gc3_fuel_set_body(idx))
  gc3_compare_body(m.codes[orig_codes + 3], gc3_status_body(idx))
}

///|
fn gc3_imm_eq(a : @wasm.Imm, b : @wasm.Imm) -> Bool {
  match (a, b) {
    (@wasm.Imm::None, @wasm.Imm::None) => true
    (@wasm.Imm::U32(x), @wasm.Imm::U32(y)) => x == y
    (@wasm.Imm::Idx(x), @wasm.Imm::Idx(y)) => x == y
    (@wasm.Imm::Idx2(x1, x2), @wasm.Imm::Idx2(y1, y2)) => x1 == y1 && x2 == y2
    (@wasm.Imm::BrTable(xs, xd), @wasm.Imm::BrTable(ys, yd)) =>
      if xd != yd || xs.length() != ys.length() {
        false
      } else {
        let mut ok = true
        let mut i = 0
        while i < xs.length() {
          if xs[i] != ys[i] {
            ok = false
          }
          i = i + 1
        }
        ok
      }
    (@wasm.Imm::I32(x), @wasm.Imm::I32(y)) => x == y
    (@wasm.Imm::I64(x), @wasm.Imm::I64(y)) => x == y
    (@wasm.Imm::F32Bits(x), @wasm.Imm::F32Bits(y)) => x == y
    (@wasm.Imm::F64Bits(x), @wasm.Imm::F64Bits(y)) => x == y
    (@wasm.Imm::MemArg(xa, xo), @wasm.Imm::MemArg(ya, yo)) =>
      xa == ya && xo == yo
    (@wasm.Imm::BlockType(x), @wasm.Imm::BlockType(y)) => x == y
    (@wasm.Imm::BlockTypeIdx(x), @wasm.Imm::BlockTypeIdx(y)) => x == y
    (@wasm.Imm::CallIndirect(x, xt), @wasm.Imm::CallIndirect(y, yt)) =>
      x == y && xt == yt
    (@wasm.Imm::RefType(x), @wasm.Imm::RefType(y)) => x == y
    (@wasm.Imm::SelectTypeBytes(xs), @wasm.Imm::SelectTypeBytes(ys)) => xs == ys
    (@wasm.Imm::ValTypes(xs), @wasm.Imm::ValTypes(ys)) =>
      if xs.length() != ys.length() {
        false
      } else {
        let mut ok = true
        let mut i = 0
        while i < xs.length() {
          if xs[i] != ys[i] {
            ok = false
          }
          i = i + 1
        }
        ok
      }
    _ => false
  }
}

///|
fn gc3_compare_body(
  actual : @wasm.FuncBody,
  expected : Array[@wasm.Instr],
) -> Unit raise @wasm.LfError {
  if actual.locals.length() != 0 || actual.instrs.length() != expected.length() {
    raise @wasm.LfError::Malformed(
      "gc-metering-layout-v1 function body shape mismatch", -1,
    )
  }
  let mut i = 0
  while i < expected.length() {
    if actual.instrs[i].opcode != expected[i].opcode ||
      !gc3_imm_eq(actual.instrs[i].imm, expected[i].imm) {
      raise @wasm.LfError::Malformed(
        "gc-metering-layout-v1 function body mismatch", -1,
      )
    }
    i = i + 1
  }
}

///|
/// 校验插桩模块的追加布局，并擦除全部站点片段；返回擦除后的模块。
///
/// 两次独立调用（`gc-erase` 与 `gc-check-instrument`）使用同一擦除规则，
/// 但站点重建在复核实现中另行完成并逐项比对。
fn gc3_erase_module(
  metered : @wasm.Module,
) -> (@wasm.Module, Array[GcInstrumentSite], Int32) raise @wasm.LfError {
  if metered.types.length() < 4 ||
    metered.funcs.length() < 4 ||
    metered.globals.length() < 2 ||
    metered.exports.length() < 3 ||
    metered.codes.length() < 4 {
    raise @wasm.LfError::Malformed(
      "module does not carry gc-metering-layout-v1 appends", -1,
    )
  }
  let orig_types = metered.types.length() - 4
  let orig_funcs = metered.funcs.length() - 4
  let orig_globals = metered.globals.length() - 2
  let orig_exports = metered.exports.length() - 3
  let orig_codes = metered.codes.length() - 4
  gc3_validate_layout(
    metered, orig_types, orig_funcs, orig_globals, orig_exports, orig_codes,
  )
  let idx = gc3_indices(
    metered.imported_func_count(),
    orig_funcs,
    metered.imported_global_count(),
    orig_globals,
  )
  let sites : Array[GcInstrumentSite] = []
  let erased_codes : Array[@wasm.FuncBody] = []
  let mut fi = 0
  while fi < orig_codes {
    let body = metered.codes[fi]
    let instrs = gc3_strip_body(body, fi, idx, sites)
    erased_codes.push({ locals: body.locals, instrs, })
    fi = fi + 1
  }
  let types = []
  let mut i = 0
  while i < orig_types {
    types.push(metered.types[i])
    i = i + 1
  }
  let funcs = []
  let mut i = 0
  while i < orig_funcs {
    funcs.push(metered.funcs[i])
    i = i + 1
  }
  let globals = []
  let mut i = 0
  while i < orig_globals {
    globals.push(metered.globals[i])
    i = i + 1
  }
  let exports = []
  let mut i = 0
  while i < orig_exports {
    exports.push(metered.exports[i])
    i = i + 1
  }
  let erased : @wasm.Module = {
    types,
    imports: metered.imports,
    funcs,
    globals,
    exports,
    start: metered.start,
    codes: erased_codes,
    passthrough: metered.passthrough,
    customs: metered.customs,
  }
  (erased, sites, orig_codes)
}

///|
/// 擦除插桩模块，返回原模块的编码字节。
pub fn gc_erase_v1(metered : Bytes) -> Bytes raise @wasm.LfError {
  let m = @wasm.decode_module_gc_casts(metered)
  let (erased, _sites, _count) = gc3_erase_module(m)
  @wasm.encode_module(erased)
}

///|
/// 插桩 `gc-restricted-1` 模块。
///
/// 输入必须是规范编码：解码后重编码必须逐字节等于输入，否则擦除等价无法
/// 证明，直接拒绝。Profile 外指令、无站点、导出名冲突同样拒绝。
pub fn gc_instrument_v1(
  bytes : Bytes,
) -> (Bytes, GcInstrumentReport) raise @wasm.LfError {
  let m = @wasm.decode_module_gc_casts(bytes)
  let canonical = @wasm.encode_module(m)
  if canonical != bytes {
    raise @wasm.LfError::Unsupported(
      "module encoding is not canonical; erase equivalence cannot be proven", -1,
    )
  }
  let reserved = ["__lf_fuel_get", "__lf_fuel_set", "__lf_status"]
  for name in reserved {
    for e in m.exports {
      if e.name == name {
        raise @wasm.LfError::ExportCollision(name)
      }
    }
  }
  let inventory = @wasm.scan_gc_instructions(bytes)
  if inventory.instructions.length() == 0 {
    raise @wasm.LfError::Unsupported(
      "module has no gc-restricted-1 cast sites", -1,
    )
  }
  let sites : Array[GcInstrumentSite] = []
  let site_index : Map[Int32, Int32] = Map([])
  let mut static_total : Int64 = 0L
  for item in inventory.instructions {
    gc_v1_require_supported_use(item)
    let found = match gc_cost_rule_v1(item.subopcode) {
      Some(value) => value
      None =>
        raise @wasm.LfError::Unsupported(
          "GC instruction without a gc-cost-v1 rule: " + item.name,
          item.offset,
        )
    }
    let is_static = match found.source {
      GcCostSource::Static => true
      _ => false
    }
    if !is_static {
      raise @wasm.LfError::Unsupported(
        "gc-restricted-1 cast rule is not static: " + item.name,
        item.offset,
      )
    }
    if site_index.contains(item.offset) {
      raise @wasm.LfError::Malformed("duplicate GC site offset", item.offset)
    }
    site_index.set(item.offset, sites.length())
    sites.push({
      body_index: item.body_index,
      offset: item.offset,
      subopcode: item.subopcode,
      name: item.name,
      cost: found.base,
    })
    static_total = static_total + found.base.to_int64()
  }
  let idx = gc3_indices(
    m.imported_func_count(),
    m.func_count(),
    m.imported_global_count(),
    m.global_count(),
  )
  let new_codes : Array[@wasm.FuncBody] = []
  let mut inserted = 0
  let mut instruction_count = 0
  let mut fi = 0
  while fi < m.codes.length() {
    let body = m.codes[fi]
    let instrs : Array[@wasm.Instr] = []
    for ins in body.instrs {
      instruction_count = instruction_count + 1
      match site_index.get(ins.offset) {
        Some(index) => {
          let site = sites[index]
          if site.body_index != fi ||
            ins.opcode != 0xFB00 + site.subopcode ||
            !gc3_is_cast(ins) {
            raise @wasm.LfError::Malformed(
              "GC site does not match the decoded instruction",
              ins.offset,
            )
          }
          for
            fragment in gc3_eager_fragment(
              idx.fuel_global,
              idx.exhaust_func,
              site.cost,
              ins.offset,
            ) {
            instrs.push(fragment)
          }
          inserted = inserted + 1
        }
        None => ()
      }
      instrs.push(ins)
    }
    new_codes.push({ locals: body.locals, instrs, })
    fi = fi + 1
  }
  if inserted != sites.length() {
    raise @wasm.LfError::Malformed("scan and decoder disagree on GC sites", -1)
  }
  let out = gc3_append_layout(m, idx, new_codes)
  let metered = @wasm.encode_module(out)
  let model = gc_cost_model_report_v1()
  let original_sha = @cert.sha256_hex(bytes)
  let instrumented_sha = @cert.sha256_hex(metered)
  let report = gc3_report_build(
    GC_PROFILE_V1_VERSION,
    model.cost_model,
    model.model_sha256,
    GC_INSTRUMENT_STATUS,
    original_sha,
    instrumented_sha,
    original_sha,
    GC_INSTRUMENT_START_FUEL,
    m.codes.length(),
    instruction_count,
    sites,
    static_total,
    false,
  )
  (metered, report)
}

///|
/// 构造报告并计算摘要。
fn gc3_report_build(
  profile_version : String,
  cost_model : String,
  cost_model_sha256 : String,
  status : String,
  original_sha256 : String,
  instrumented_sha256 : String,
  erased_sha256 : String,
  start_fuel : Int64,
  body_count : Int32,
  instruction_count : Int32,
  sites : Array[GcInstrumentSite],
  static_cost_total : Int64,
  receipt_ready : Bool,
) -> GcInstrumentReport {
  let draft : GcInstrumentReport = {
    schema_version: GC_INSTRUMENT_SCHEMA_VERSION,
    profile_version,
    cost_model,
    cost_model_sha256,
    layout_id: GC_METERING_LAYOUT_V1_ID,
    layout_sha256: gc_metering_layout_v1_sha256(),
    status,
    original_sha256,
    instrumented_sha256,
    erased_sha256,
    start_fuel,
    body_count,
    instruction_count,
    site_count: sites.length(),
    charge_points: sites.length(),
    static_cost_total,
    receipt_ready,
    sites,
    report_sha256: "",
  }
  { ..draft, report_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())), }
}

///|
/// 报告的规范文本。
pub fn GcInstrumentReport::canonical(self : GcInstrumentReport) -> String {
  let b = StringBuilder()
  b.write_string("gc-instrument-v1\n")
  b.write_string("profile|" + self.profile_version + "\n")
  b.write_string(
    "cost_model|" + self.cost_model + "|" + self.cost_model_sha256 + "\n",
  )
  b.write_string("layout|" + self.layout_id + "|" + self.layout_sha256 + "\n")
  b.write_string("status|" + self.status + "\n")
  b.write_string("original|" + self.original_sha256 + "\n")
  b.write_string("instrumented|" + self.instrumented_sha256 + "\n")
  b.write_string("erased|" + self.erased_sha256 + "\n")
  b.write_string("start_fuel|" + self.start_fuel.to_string() + "\n")
  b.write_string("bodies|" + self.body_count.to_string() + "\n")
  b.write_string("instructions|" + self.instruction_count.to_string() + "\n")
  b.write_string("sites|" + self.site_count.to_string() + "\n")
  b.write_string(
    "static_cost_total|" + self.static_cost_total.to_string() + "\n",
  )
  let ready = if self.receipt_ready { "true" } else { "false" }
  b.write_string("receipt_ready|" + ready + "\n")
  for site in self.sites {
    b.write_string(
      "site|" +
      site.body_index.to_string() +
      "|" +
      site.offset.to_string() +
      "|" +
      site.subopcode.to_string() +
      "|" +
      site.name +
      "|" +
      site.cost.to_string() +
      "\n",
    )
  }
  b.to_string()
}

///|
/// 报告的规范 JSON。
pub fn GcInstrumentReport::to_json(self : GcInstrumentReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"cost_model\": " + json_q(self.cost_model) + ",\n")
  b.write_string(
    "  \"cost_model_sha256\": " + json_q(self.cost_model_sha256) + ",\n",
  )
  b.write_string("  \"layout_id\": " + json_q(self.layout_id) + ",\n")
  b.write_string("  \"layout_sha256\": " + json_q(self.layout_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string(
    "  \"original_sha256\": " + json_q(self.original_sha256) + ",\n",
  )
  b.write_string(
    "  \"instrumented_sha256\": " + json_q(self.instrumented_sha256) + ",\n",
  )
  b.write_string("  \"erased_sha256\": " + json_q(self.erased_sha256) + ",\n")
  b.write_string("  \"start_fuel\": " + self.start_fuel.to_string() + ",\n")
  b.write_string("  \"body_count\": " + self.body_count.to_string() + ",\n")
  b.write_string(
    "  \"instruction_count\": " + self.instruction_count.to_string() + ",\n",
  )
  b.write_string("  \"site_count\": " + self.site_count.to_string() + ",\n")
  b.write_string(
    "  \"charge_points\": " + self.charge_points.to_string() + ",\n",
  )
  b.write_string(
    "  \"static_cost_total\": " + self.static_cost_total.to_string() + ",\n",
  )
  let ready = if self.receipt_ready { "true" } else { "false" }
  b.write_string("  \"receipt_ready\": " + ready + ",\n")
  b.write_string("  \"sites\": [")
  let mut i = 0
  for site in self.sites {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    {")
    b.write_string(" \"body_index\": " + site.body_index.to_string())
    b.write_string(", \"offset\": " + site.offset.to_string())
    b.write_string(", \"subopcode\": " + site.subopcode.to_string())
    b.write_string(", \"name\": " + json_q(site.name))
    b.write_string(", \"cost\": " + site.cost.to_string())
    b.write_string(" }")
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"report_sha256\": " + json_q(self.report_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}

///|
/// 复核报告的规范文本。
pub fn GcInstrumentCheckReport::canonical(
  self : GcInstrumentCheckReport,
) -> String {
  let b = StringBuilder()
  b.write_string("gc-instrument-check-v1\n")
  b.write_string("profile|" + self.profile_version + "\n")
  b.write_string(
    "cost_model|" + self.cost_model + "|" + self.cost_model_sha256 + "\n",
  )
  b.write_string("layout|" + self.layout_id + "|" + self.layout_sha256 + "\n")
  b.write_string("status|" + self.status + "\n")
  b.write_string("original|" + self.original_sha256 + "\n")
  b.write_string("instrumented|" + self.instrumented_sha256 + "\n")
  b.write_string("erased|" + self.erased_sha256 + "\n")
  let equal = if self.erased_bytes_equal { "true" } else { "false" }
  b.write_string("erased_bytes_equal|" + equal + "\n")
  let bound = if self.report_bound { "true" } else { "false" }
  b.write_string("report_bound|" + bound + "\n")
  b.write_string("expected_sites|" + self.expected_sites.to_string() + "\n")
  b.write_string("checked_sites|" + self.checked_sites.to_string() + "\n")
  for m in self.mismatches {
    b.write_string("mismatch|" + m + "\n")
  }
  b.to_string()
}

///|
/// 复核报告的规范 JSON。
pub fn GcInstrumentCheckReport::to_json(
  self : GcInstrumentCheckReport,
) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"cost_model\": " + json_q(self.cost_model) + ",\n")
  b.write_string(
    "  \"cost_model_sha256\": " + json_q(self.cost_model_sha256) + ",\n",
  )
  b.write_string("  \"layout_id\": " + json_q(self.layout_id) + ",\n")
  b.write_string("  \"layout_sha256\": " + json_q(self.layout_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string(
    "  \"original_sha256\": " + json_q(self.original_sha256) + ",\n",
  )
  b.write_string(
    "  \"instrumented_sha256\": " + json_q(self.instrumented_sha256) + ",\n",
  )
  b.write_string("  \"erased_sha256\": " + json_q(self.erased_sha256) + ",\n")
  let equal = if self.erased_bytes_equal { "true" } else { "false" }
  b.write_string("  \"erased_bytes_equal\": " + equal + ",\n")
  let bound = if self.report_bound { "true" } else { "false" }
  b.write_string("  \"report_bound\": " + bound + ",\n")
  b.write_string(
    "  \"expected_sites\": " + self.expected_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"checked_sites\": " + self.checked_sites.to_string() + ",\n",
  )
  b.write_string("  \"mismatches\": [")
  let mut i = 0
  for m in self.mismatches {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    " + json_q(m))
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"check_sha256\": " + json_q(self.check_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}

///|
/// 导入条目逐字段相等（`gc-restricted-2` 独立复核复用）。
fn gc3_import_equal(a : @wasm.Import, b : @wasm.Import) -> Bool {
  a.module_name == b.module_name &&
  a.field_name == b.field_name &&
  a.kind == b.kind &&
  a.desc == b.desc
}

///|
/// 导出条目逐字段相等。
fn gc3_export_equal(a : @wasm.Export, b : @wasm.Export) -> Bool {
  a.name == b.name && a.kind == b.kind && a.index == b.index
}

///|
/// 自定义节逐字段相等。
fn gc3_custom_equal(a : @wasm.Custom, b : @wasm.Custom) -> Bool {
  a.name == b.name && a.payload == b.payload
}

///|
/// 透传节（内存/表/元素/数据）逐条相等。
fn gc3_passthrough_equal(
  a : Array[(Int32, Bytes)],
  b : Array[(Int32, Bytes)],
) -> Bool {
  if a.length() != b.length() {
    return false
  }
  let mut i = 0
  while i < a.length() {
    let (aid, apayload) = a[i]
    let (bid, bpayload) = b[i]
    if aid != bid || apayload != bpayload {
      return false
    }
    i = i + 1
  }
  true
}
