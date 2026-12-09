///|
/// `gc-metering-layout-v2`：把 `gc-cost-v2` 的 `precharge` 与
/// `runtime-precharge` 站点都变成模块内部的燃料扣减。
///
/// 静态、立即数与字面长度站点在指令前扣固定金额；运行期长度站点先用
/// 暂存全局保存栈顶长度，按 `checked-i64` 检查 `base + per_unit × length`
/// 不溢出，再扣费，最后把长度放回栈顶，指令本身看到的数据不变。
///
/// 追加块在 `gc-metering-layout-v1` 的基础上多一个暂存全局与一个溢出
/// 入口函数；原有索引前缀不变，擦除后与原模块逐字节相等。

///|
pub const GC_INSTRUMENT2_SCHEMA_VERSION : String = "gc-instrument-v2"

///|
pub const GC_INSTRUMENT2_CHECK_SCHEMA_VERSION : String = "gc-instrument-check-v2"

///|
pub const GC_METERING_LAYOUT_V2_ID : String = "gc-metering-layout-v2"

///|
pub const GC_INSTRUMENT2_STATUS_STATIC : String = "instrumented-static"

///|
pub const GC_INSTRUMENT2_STATUS_DYNAMIC : String = "instrumented-dynamic"

///|
pub const GC_INSTRUMENT2_CHECK_STATUS : String = "verified"

///|
pub const GC_INSTRUMENT2_MISMATCH_STATUS : String = "mismatch"

///|
pub const GC_INSTRUMENT2_RUNTIME_OPERAND : String = "length"

///|
/// `gc-metering-layout-v2` 的规范文本。
pub fn gc_metering_layout_v2_canonical() -> String {
  let b = StringBuilder()
  b.write_string("gc-metering-layout-v2\n")
  b.write_string("version|gc-restricted-2\n")
  b.write_string("order|append-only|types,funcs,globals,exports\n")
  b.write_string("type|0|()->()\n")
  b.write_string("type|1|()->i64\n")
  b.write_string("type|2|(i64)->()\n")
  b.write_string("type|3|()->i32\n")
  b.write_string("function|F_EXHAUST|0\n")
  b.write_string("function|F_OVERFLOW|0\n")
  b.write_string("function|fuel_get|1\n")
  b.write_string("function|fuel_set|2\n")
  b.write_string("function|status|3\n")
  b.write_string("global|G_FUEL|mut|i64\n")
  b.write_string("global|G_STATUS|mut|i32\n")
  b.write_string("global|G_LEN|mut|i32\n")
  b.write_string("export|fuel_get|function|2\n")
  b.write_string("export|fuel_set|function|3\n")
  b.write_string("export|status|function|4\n")
  b.write_string("indices|original-prefix-preserved\n")
  b.to_string()
}

///|
pub fn gc_metering_layout_v2_sha256() -> String {
  @cert.sha256_hex(@utf8.encode(gc_metering_layout_v2_canonical()))
}

///|
/// 一个被插桩的 GC 站点。
pub(all) struct GcInstrument2Site {
  body_index : Int
  offset : Int
  subopcode : Int
  name : String
  checkpoint : String
  units : Int64?
  cost : Int64?
  runtime_operand : String?
  zero_length : String
  overflow : String
  trap_order : String
}

///|
/// 一次 v2 GC 插桩报告。
pub(all) struct GcInstrument2Report {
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
  body_count : Int
  instruction_count : Int
  site_count : Int
  precharge_sites : Int
  runtime_sites : Int
  charge_points : Int
  static_cost_total : Int64?
  runtime_operand : String
  receipt_ready : Bool
  sites : Array[GcInstrument2Site]
  report_sha256 : String
}

///|
/// 一次 v2 插桩独立复核报告。
pub(all) struct GcInstrument2CheckReport {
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
  expected_sites : Int
  checked_sites : Int
  mismatches : Array[String]
  check_sha256 : String
}

///|
/// v2 追加布局使用的索引。
priv struct Gc5Indices {
  fuel_global : Int
  status_global : Int
  len_global : Int
  exhaust_func : Int
  overflow_func : Int
  fuel_get : Int
  fuel_set : Int
  status_fget : Int
}

///|
/// v2 索引转换出 v1 辅助函数体所需的字段。
fn gc5_as_v1(idx : Gc5Indices) -> Gc3Indices {
  {
    fuel_global: idx.fuel_global,
    status_global: idx.status_global,
    exhaust_func: idx.exhaust_func,
    fuel_get: idx.fuel_get,
    fuel_set: idx.fuel_set,
    status_fget: idx.status_fget,
  }
}

///|
fn gc5_indices(
  imported_funcs : Int,
  defined_funcs : Int,
  imported_globals : Int,
  defined_globals : Int,
) -> Gc5Indices {
  let g_fuel = imported_globals + defined_globals
  let f_base = imported_funcs + defined_funcs
  {
    fuel_global: g_fuel,
    status_global: g_fuel + 1,
    len_global: g_fuel + 2,
    exhaust_func: f_base,
    overflow_func: f_base + 1,
    fuel_get: f_base + 2,
    fuel_set: f_base + 3,
    status_fget: f_base + 4,
  }
}

///|
fn gc5_eager_fragment(
  fuel_global : Int,
  exhaust_func : Int,
  amount : Int64,
  offset : Int,
) -> Array[@wasm.Instr] {
  [
    gc3_mk(0x23, @wasm.Imm::Idx(fuel_global), offset),
    gc3_mk(0x42, @wasm.Imm::I64(amount), offset),
    gc3_op(0x7D),
    gc3_mk(0x24, @wasm.Imm::Idx(fuel_global), offset),
    gc3_mk(0x23, @wasm.Imm::Idx(fuel_global), offset),
    gc3_mk(0x42, @wasm.Imm::I64(0L), offset),
    gc3_op(0x53),
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), offset),
    gc3_mk(0x10, @wasm.Imm::Idx(exhaust_func), offset),
    gc3_op(0x0B),
  ]
}

///|
/// 运行期站点允许的最大长度；超过即按 `checked-i64` 溢出拒绝。
fn gc5_threshold(base : Int, per_unit : Int) -> Int64 {
  let max : Int64 = 9223372036854775807L
  let b = base.to_int64()
  if per_unit > 0 {
    (max - b) / per_unit.to_int64()
  } else {
    max - b
  }
}

///|
/// 运行期扣费片段：暂存长度、检查溢出、扣费、放回长度。
fn gc5_runtime_fragment(
  idx : Gc5Indices,
  base : Int,
  per_unit : Int,
  offset : Int,
) -> Array[@wasm.Instr] {
  let threshold = gc5_threshold(base, per_unit)
  [
    gc3_mk(0x24, @wasm.Imm::Idx(idx.len_global), offset), // 保存 length
    gc3_mk(0x23, @wasm.Imm::Idx(idx.len_global), offset),
    gc3_op(0xAD), // i64.extend_i32_u
    gc3_mk(0x42, @wasm.Imm::I64(threshold), offset),
    gc3_op(0x56), // i64.gt_u
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), offset),
    gc3_mk(0x10, @wasm.Imm::Idx(idx.overflow_func), offset),
    gc3_op(0x0B),
    gc3_mk(0x23, @wasm.Imm::Idx(idx.fuel_global), offset),
    gc3_mk(0x42, @wasm.Imm::I64(per_unit.to_int64()), offset),
    gc3_mk(0x23, @wasm.Imm::Idx(idx.len_global), offset),
    gc3_op(0xAD), // i64.extend_i32_u
    gc3_op(0x7E), // i64.mul
    gc3_mk(0x42, @wasm.Imm::I64(base.to_int64()), offset),
    gc3_op(0x7C), // i64.add
    gc3_op(0x7D), // i64.sub
    gc3_mk(0x24, @wasm.Imm::Idx(idx.fuel_global), offset),
    gc3_mk(0x23, @wasm.Imm::Idx(idx.fuel_global), offset),
    gc3_mk(0x42, @wasm.Imm::I64(0L), offset),
    gc3_op(0x53), // i64.lt_s
    gc3_mk(0x04, @wasm.Imm::BlockType(b'\x40'), offset),
    gc3_mk(0x10, @wasm.Imm::Idx(idx.exhaust_func), offset),
    gc3_op(0x0B),
    gc3_mk(0x23, @wasm.Imm::Idx(idx.len_global), offset), // 恢复 length
  ]
}

///|
fn gc5_overflow_body(idx : Gc5Indices) -> Array[@wasm.Instr] {
  [
    gc3_mk(0x41, @wasm.Imm::I32(2), -1),
    gc3_mk(0x24, @wasm.Imm::Idx(idx.status_global), -1),
    gc3_op(0x00),
    gc3_op(0x0B),
  ]
}

///|
fn gc5_append_layout(
  m : @wasm.Module,
  idx : Gc5Indices,
  new_codes : Array[@wasm.FuncBody],
) -> @wasm.Module {
  let types = []
  for t in m.types {
    types.push(t)
  }
  let t_base = m.types.length()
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
  globals.push(gc3_global_i32(0))
  let codes = []
  for c in new_codes {
    codes.push(c)
  }
  codes.push({ locals: [], instrs: gc3_exhaust_body(gc5_as_v1(idx)) })
  codes.push({ locals: [], instrs: gc5_overflow_body(idx) })
  codes.push({ locals: [], instrs: gc3_fuel_get_body(gc5_as_v1(idx)) })
  codes.push({ locals: [], instrs: gc3_fuel_set_body(gc5_as_v1(idx)) })
  codes.push({ locals: [], instrs: gc3_status_body(gc5_as_v1(idx)) })
  let exports = []
  for e in m.exports {
    exports.push(e)
  }
  exports.push({ name: "__lf_fuel_get", kind: 0x00, index: idx.fuel_get })
  exports.push({ name: "__lf_fuel_set", kind: 0x00, index: idx.fuel_set })
  exports.push({ name: "__lf_status", kind: 0x00, index: idx.status_fget })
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
/// 判定一个指令是否属于 `gc-cost-v2` 覆盖的 GC 指令。
fn gc5_is_gc(instr : @wasm.Instr) -> Bool {
  if instr.opcode < 0xFB00 {
    return false
  }
  let sub = instr.opcode - 0xFB00
  match gc_cost_rule_v2(sub) {
    Some(_) => true
    None => false
  }
}

///|
fn gc5_site_key(body_index : Int, offset : Int) -> String {
  body_index.to_string() + ":" + offset.to_string()
}

///|
/// 站点检查点、单位与成本由成本站点报告给出；负长度和溢出站点 fail-closed。
fn gc5_site_from_cost(site : GcCostSite) -> GcInstrument2Site raise @wasm.LfError {
  let rule = match gc_cost_rule_v2(site.subopcode) {
    Some(value) => value
    None =>
      raise @wasm.LfError::Unsupported(
        "GC instruction without a gc-cost-v2 rule: " + site.name,
        site.offset,
      )
  }
  match site.reason {
    "static" =>
      {
        body_index: site.body_index,
        offset: site.offset,
        subopcode: site.subopcode,
        name: site.name,
        checkpoint: "precharge",
        units: None,
        cost: Some(rule.base.to_int64()),
        runtime_operand: None,
        zero_length: rule.zero_length,
        overflow: rule.overflow,
        trap_order: rule.trap_order,
      }
    "immediate-count" | "literal-length" =>
      {
        body_index: site.body_index,
        offset: site.offset,
        subopcode: site.subopcode,
        name: site.name,
        checkpoint: "precharge",
        units: Some(site.units),
        cost: site.cost,
        runtime_operand: None,
        zero_length: rule.zero_length,
        overflow: rule.overflow,
        trap_order: rule.trap_order,
      }
    "operand-length-not-literal" =>
      {
        body_index: site.body_index,
        offset: site.offset,
        subopcode: site.subopcode,
        name: site.name,
        checkpoint: "runtime-precharge",
        units: None,
        cost: None,
        runtime_operand: Some(rule.source.operand()),
        zero_length: rule.zero_length,
        overflow: rule.overflow,
        trap_order: rule.trap_order,
      }
    reason =>
      raise @wasm.LfError::Unsupported(
        "GC site cannot be precharged (" + reason + "): " + site.name,
        site.offset,
      )
  }
}

///|
/// 插桩 `gc-restricted-2` 模块；输入必须是规范编码。
pub fn gc_instrument_v2(bytes : Bytes) -> (Bytes, GcInstrument2Report) raise @wasm.LfError {
  let m = @wasm.decode_module_gc_v2(bytes)
  let canonical = @wasm.encode_module(m)
  if canonical != bytes {
    raise @wasm.LfError::Unsupported(
      "module encoding is not canonical; erase equivalence cannot be proven",
      -1,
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
  let costs = gc_cost_sites_v2(bytes)
  if costs.sites.length() == 0 {
    raise @wasm.LfError::Unsupported(
      "module has no gc-restricted-2 cost sites",
      -1,
    )
  }
  let sites : Array[GcInstrument2Site] = []
  let site_index : Map[String, Int] = Map([])
  let mut static_total : Int64 = 0L
  let mut runtime_count = 0
  for item in costs.sites {
    let site = gc5_site_from_cost(item)
    let key = gc5_site_key(site.body_index, site.offset)
    if site_index.contains(key) {
      raise @wasm.LfError::Malformed("duplicate GC site", site.offset)
    }
    site_index.set(key, sites.length())
    match site.cost {
      Some(value) => static_total = static_total + value
      None => runtime_count = runtime_count + 1
    }
    sites.push(site)
  }
  let idx = gc5_indices(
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
      match site_index.get(gc5_site_key(fi, ins.offset)) {
        Some(index) => {
          let site = sites[index]
          if site.subopcode != ins.opcode - 0xFB00 || !gc5_is_gc(ins) {
            raise @wasm.LfError::Malformed(
              "GC site does not match the decoded instruction",
              ins.offset,
            )
          }
          match site.cost {
            Some(amount) =>
              for fragment in gc5_eager_fragment(
                idx.fuel_global, idx.exhaust_func, amount, ins.offset,
              ) {
                instrs.push(fragment)
              }
            None => {
              let rule = match gc_cost_rule_v2(site.subopcode) {
                Some(value) => value
                None =>
                  raise @wasm.LfError::Unsupported(
                    "GC instruction without a gc-cost-v2 rule: " + site.name,
                    site.offset,
                  )
              }
              for fragment in gc5_runtime_fragment(
                idx, rule.base, rule.per_unit, ins.offset,
              ) {
                instrs.push(fragment)
              }
            }
          }
          inserted = inserted + 1
        }
        None => ()
      }
      instrs.push(ins)
    }
    new_codes.push({ locals: body.locals, instrs })
    fi = fi + 1
  }
  if inserted != sites.length() {
    raise @wasm.LfError::Malformed(
      "scan and decoder disagree on GC sites",
      -1,
    )
  }
  let out = gc5_append_layout(m, idx, new_codes)
  let metered = @wasm.encode_module(out)
  let model = gc_cost_model_report_v2()
  let original_sha = @cert.sha256_hex(bytes)
  let instrumented_sha = @cert.sha256_hex(metered)
  let status = if runtime_count > 0 {
    GC_INSTRUMENT2_STATUS_DYNAMIC
  } else {
    GC_INSTRUMENT2_STATUS_STATIC
  }
  let static_cost_total = if runtime_count > 0 { None } else { Some(static_total) }
  let mut runtime_operand = GC_INSTRUMENT2_RUNTIME_OPERAND
  if runtime_count == 0 {
    runtime_operand = "-"
  } else {
    let mut found = false
    for site in sites {
      if !found {
        match site.runtime_operand {
          Some(name) => {
            runtime_operand = name
            found = true
          }
          None => ()
        }
      }
    }
  }
  let draft : GcInstrument2Report = {
    schema_version: GC_INSTRUMENT2_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: model.cost_model,
    cost_model_sha256: model.model_sha256,
    layout_id: GC_METERING_LAYOUT_V2_ID,
    layout_sha256: gc_metering_layout_v2_sha256(),
    status,
    original_sha256: original_sha,
    instrumented_sha256: instrumented_sha,
    erased_sha256: original_sha,
    start_fuel: GC_INSTRUMENT_START_FUEL,
    body_count: m.codes.length(),
    instruction_count,
    site_count: sites.length(),
    precharge_sites: sites.length() - runtime_count,
    runtime_sites: runtime_count,
    charge_points: sites.length(),
    static_cost_total,
    runtime_operand,
    receipt_ready: false,
    sites,
    report_sha256: "",
  }
  let report = { ..draft, report_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())) }
  (metered, report)
}

///|
/// 匹配运行期扣费片段；返回 `Some((base, per_unit, threshold))`。
fn gc5_match_runtime(
  instrs : Array[@wasm.Instr],
  i : Int,
  idx : Gc5Indices,
) -> (Int, Int, Int64)? {
  if i + 24 >= instrs.length() {
    return None
  }
  let len = idx.len_global
  let fuel = idx.fuel_global
  if instrs[i].opcode != 0x24 || gc3_imm_idx(instrs[i].imm) != Some(len) {
    return None
  }
  if instrs[i + 1].opcode != 0x23 || gc3_imm_idx(instrs[i + 1].imm) != Some(len) {
    return None
  }
  if instrs[i + 2].opcode != 0xAD {
    return None
  }
  let threshold = match gc3_imm_i64(instrs[i + 3].imm) {
    Some(value) => value
    None => return None
  }
  if instrs[i + 3].opcode != 0x42 || instrs[i + 4].opcode != 0x56 {
    return None
  }
  if !gc5_void_if(instrs[i + 5]) {
    return None
  }
  if instrs[i + 6].opcode != 0x10 ||
    gc3_imm_idx(instrs[i + 6].imm) != Some(idx.overflow_func) ||
    instrs[i + 7].opcode != 0x0B {
    return None
  }
  if instrs[i + 8].opcode != 0x23 || gc3_imm_idx(instrs[i + 8].imm) != Some(fuel) {
    return None
  }
  let per_unit = match gc3_imm_i64(instrs[i + 9].imm) {
    Some(value) => value
    None => return None
  }
  if instrs[i + 9].opcode != 0x42 {
    return None
  }
  if instrs[i + 10].opcode != 0x23 || gc3_imm_idx(instrs[i + 10].imm) != Some(len) {
    return None
  }
  if instrs[i + 11].opcode != 0xAD || instrs[i + 12].opcode != 0x7E {
    return None
  }
  let base = match gc3_imm_i64(instrs[i + 13].imm) {
    Some(value) => value
    None => return None
  }
  if instrs[i + 13].opcode != 0x42 || instrs[i + 14].opcode != 0x7C ||
    instrs[i + 15].opcode != 0x7D {
    return None
  }
  if instrs[i + 16].opcode != 0x24 || gc3_imm_idx(instrs[i + 16].imm) != Some(fuel) {
    return None
  }
  if instrs[i + 17].opcode != 0x23 || gc3_imm_idx(instrs[i + 17].imm) != Some(fuel) {
    return None
  }
  if instrs[i + 18].opcode != 0x42 || gc3_imm_i64(instrs[i + 18].imm) != Some(0L) ||
    instrs[i + 19].opcode != 0x53 {
    return None
  }
  if !gc5_void_if(instrs[i + 20]) {
    return None
  }
  if instrs[i + 21].opcode != 0x10 ||
    gc3_imm_idx(instrs[i + 21].imm) != Some(idx.exhaust_func) ||
    instrs[i + 22].opcode != 0x0B {
    return None
  }
  if instrs[i + 23].opcode != 0x23 || gc3_imm_idx(instrs[i + 23].imm) != Some(len) {
    return None
  }
  Some((base.to_int(), per_unit.to_int(), threshold))
}

///|
fn gc5_void_if(instr : @wasm.Instr) -> Bool {
  if instr.opcode != 0x04 {
    return false
  }
  match instr.imm {
    @wasm.Imm::BlockType(value) => value == b'\x40'
    _ => false
  }
}

///|
/// 擦除一个函数体中的全部 v2 片段。
fn gc5_strip_body(
  body : @wasm.FuncBody,
  body_index : Int,
  idx : Gc5Indices,
  sites : Array[GcInstrument2Site],
) -> Array[@wasm.Instr] raise @wasm.LfError {
  let out : Array[@wasm.Instr] = []
  let instrs = body.instrs
  let mut i = 0
  let mut stripped = false
  while i < instrs.length() {
    match gc3_match_fragment(instrs, i, idx.fuel_global, idx.exhaust_func) {
      Some(amount) => {
        let next = i + 10
        if next >= instrs.length() || !gc5_is_gc(instrs[next]) {
          raise @wasm.LfError::Malformed(
            "charge fragment is not followed by a GC instruction",
            instrs[i].offset,
          )
        }
        let sub = instrs[next].opcode - 0xFB00
        let rule = match gc_cost_rule_v2(sub) {
          Some(value) => value
          None =>
            raise @wasm.LfError::Unsupported(
              "GC instruction without a gc-cost-v2 rule",
              instrs[next].offset,
            )
        }
        let (expected, units) = match rule.source {
          GcCostSource::Static => (rule.cost_for(0L), None)
          GcCostSource::ImmediateCount =>
            match instrs[next].imm {
              @wasm.Imm::Idx2(_, count) => (rule.cost_for(count.to_int64()), Some(count.to_int64()))
              _ => (None, None)
            }
          GcCostSource::OperandLength(_) =>
            if i > 0 && instrs[i - 1].opcode == 0x41 {
              match instrs[i - 1].imm {
                @wasm.Imm::I32(value) =>
                  if value < 0 {
                    (None, None)
                  } else {
                    (rule.cost_for(value.to_int64()), Some(value.to_int64()))
                  }
                _ => (None, None)
              }
            } else {
              (None, None)
            }
        }
        match expected {
          Some(value) => {
            if amount != value {
              raise @wasm.LfError::Malformed(
                "charge fragment amount does not match gc-cost-v2",
                instrs[i].offset,
              )
            }
          }
          None =>
            raise @wasm.LfError::Malformed(
              "runtime site was instrumented as a static charge",
              instrs[i].offset,
            )
        }
        sites.push({
          body_index,
          offset: instrs[next].offset,
          subopcode: sub,
          name: instrs[next].name,
          checkpoint: "precharge",
          units,
          cost: Some(amount),
          runtime_operand: None,
          zero_length: rule.zero_length,
          overflow: rule.overflow,
          trap_order: rule.trap_order,
        })
        stripped = true
        i = next
      }
      None => {
        match gc5_match_runtime(instrs, i, idx) {
          Some((base, per_unit, threshold)) => {
            let next = i + 24
            if next >= instrs.length() || !gc5_is_gc(instrs[next]) {
              raise @wasm.LfError::Malformed(
                "runtime fragment is not followed by a GC instruction",
                instrs[i].offset,
              )
            }
            let sub = instrs[next].opcode - 0xFB00
            let rule = match gc_cost_rule_v2(sub) {
              Some(value) => value
              None =>
                raise @wasm.LfError::Unsupported(
                  "GC instruction without a gc-cost-v2 rule",
                  instrs[next].offset,
                )
            }
            let is_dynamic = match rule.source {
              GcCostSource::OperandLength(_) => true
              _ => false
            }
            if !is_dynamic || base != rule.base || per_unit != rule.per_unit ||
              threshold != gc5_threshold(rule.base, rule.per_unit) {
              raise @wasm.LfError::Malformed(
                "runtime fragment does not match gc-cost-v2",
                instrs[i].offset,
              )
            }
            sites.push({
              body_index,
              offset: instrs[next].offset,
              subopcode: sub,
              name: instrs[next].name,
              checkpoint: "runtime-precharge",
              units: None,
              cost: None,
              runtime_operand: Some(rule.source.operand()),
              zero_length: rule.zero_length,
              overflow: rule.overflow,
              trap_order: rule.trap_order,
            })
            stripped = true
            i = next
          }
          None => {
            if gc5_is_gc(instrs[i]) {
              if stripped {
                stripped = false
              } else {
                raise @wasm.LfError::Malformed(
                  "GC instruction without a charge fragment",
                  instrs[i].offset,
                )
              }
            } else if stripped {
              raise @wasm.LfError::Malformed(
                "charge fragment is not followed by a GC instruction",
                instrs[i].offset,
              )
            }
            out.push(instrs[i])
            i = i + 1
          }
        }
      }
    }
  }
  if stripped {
    raise @wasm.LfError::Malformed(
      "charge fragment is not followed by a GC instruction",
      -1,
    )
  }
  out
}

///|
/// 校验模块末尾的 `gc-metering-layout-v2`。
fn gc5_validate_layout(
  m : @wasm.Module,
  orig_types : Int,
  orig_funcs : Int,
  orig_globals : Int,
  orig_exports : Int,
  orig_codes : Int,
) -> Unit raise @wasm.LfError {
  if m.types.length() != orig_types + 4 ||
    m.funcs.length() != orig_funcs + 5 ||
    m.globals.length() != orig_globals + 3 ||
    m.exports.length() != orig_exports + 3 ||
    m.codes.length() != orig_codes + 5 {
    raise @wasm.LfError::Malformed(
      "module does not carry gc-metering-layout-v2 appends",
      -1,
    )
  }
  let mut k = 0
  while k < 4 {
    if m.types[orig_types + k] != gc3_layout_type_bytes(k) {
      raise @wasm.LfError::Malformed(
        "gc-metering-layout-v2 type entry mismatch",
        -1,
      )
    }
    k = k + 1
  }
  if m.funcs[orig_funcs] != orig_types ||
    m.funcs[orig_funcs + 1] != orig_types ||
    m.funcs[orig_funcs + 2] != orig_types + 1 ||
    m.funcs[orig_funcs + 3] != orig_types + 2 ||
    m.funcs[orig_funcs + 4] != orig_types + 3 {
    raise @wasm.LfError::Malformed(
      "gc-metering-layout-v2 function type index mismatch",
      -1,
    )
  }
  if m.globals[orig_globals] != gc3_global_i64(GC_INSTRUMENT_START_FUEL) ||
    m.globals[orig_globals + 1] != gc3_global_i32(0) ||
    m.globals[orig_globals + 2] != gc3_global_i32(0) {
    raise @wasm.LfError::Malformed(
      "gc-metering-layout-v2 global entry mismatch",
      -1,
    )
  }
  let idx = gc5_indices(
    m.imported_func_count(),
    orig_funcs,
    m.imported_global_count(),
    orig_globals,
  )
  let e0 = m.exports[orig_exports]
  let e1 = m.exports[orig_exports + 1]
  let e2 = m.exports[orig_exports + 2]
  if e0.name != "__lf_fuel_get" || e0.kind != b'\x00' || e0.index != idx.fuel_get ||
    e1.name != "__lf_fuel_set" || e1.kind != b'\x00' || e1.index != idx.fuel_set ||
    e2.name != "__lf_status" || e2.kind != b'\x00' || e2.index != idx.status_fget {
    raise @wasm.LfError::Malformed(
      "gc-metering-layout-v2 export entry mismatch",
      -1,
    )
  }
  gc3_compare_body(m.codes[orig_codes], gc3_exhaust_body(gc5_as_v1(idx)))
  gc3_compare_body(m.codes[orig_codes + 1], gc5_overflow_body(idx))
  gc3_compare_body(m.codes[orig_codes + 2], gc3_fuel_get_body(gc5_as_v1(idx)))
  gc3_compare_body(m.codes[orig_codes + 3], gc3_fuel_set_body(gc5_as_v1(idx)))
  gc3_compare_body(m.codes[orig_codes + 4], gc3_status_body(gc5_as_v1(idx)))
}

///|
fn gc5_erase_module(metered : @wasm.Module) -> (@wasm.Module, Array[GcInstrument2Site], Int) raise @wasm.LfError {
  if metered.types.length() < 4 ||
    metered.funcs.length() < 5 ||
    metered.globals.length() < 3 ||
    metered.exports.length() < 3 ||
    metered.codes.length() < 5 {
    raise @wasm.LfError::Malformed(
      "module does not carry gc-metering-layout-v2 appends",
      -1,
    )
  }
  let orig_types = metered.types.length() - 4
  let orig_funcs = metered.funcs.length() - 5
  let orig_globals = metered.globals.length() - 3
  let orig_exports = metered.exports.length() - 3
  let orig_codes = metered.codes.length() - 5
  gc5_validate_layout(
    metered, orig_types, orig_funcs, orig_globals, orig_exports, orig_codes,
  )
  let idx = gc5_indices(
    metered.imported_func_count(),
    orig_funcs,
    metered.imported_global_count(),
    orig_globals,
  )
  let sites : Array[GcInstrument2Site] = []
  let erased_codes : Array[@wasm.FuncBody] = []
  let mut fi = 0
  while fi < orig_codes {
    let body = metered.codes[fi]
    let instrs = gc5_strip_body(body, fi, idx, sites)
    erased_codes.push({ locals: body.locals, instrs })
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
pub fn gc_erase_v2(metered : Bytes) -> Bytes raise @wasm.LfError {
  let m = @wasm.decode_module_gc_v2(metered)
  let (erased, _sites, _count) = gc5_erase_module(m)
  @wasm.encode_module(erased)
}

///|
fn gc5_site_equal(a : GcInstrument2Site, b : GcInstrument2Site) -> Bool {
  a.body_index == b.body_index && a.subopcode == b.subopcode &&
  a.name == b.name && a.checkpoint == b.checkpoint &&
  a.units == b.units && a.cost == b.cost &&
  a.runtime_operand == b.runtime_operand &&
  a.zero_length == b.zero_length && a.overflow == b.overflow &&
  a.trap_order == b.trap_order
}

///|
fn gc5_sites_equal(
  a : Array[GcInstrument2Site],
  b : Array[GcInstrument2Site],
) -> Bool {
  if a.length() != b.length() {
    return false
  }
  let mut i = 0
  while i < a.length() {
    if !gc5_site_equal(a[i], b[i]) {
      return false
    }
    i = i + 1
  }
  true
}

///|
fn gc5_check_prefix(
  orig : @wasm.Module,
  met : @wasm.Module,
  mismatches : Array[String],
) -> Unit {
  if met.types.length() != orig.types.length() + 4 {
    mismatches.push("append layout: type count is not original + 4")
    return
  }
  if met.funcs.length() != orig.funcs.length() + 5 {
    mismatches.push("append layout: function count is not original + 5")
    return
  }
  if met.globals.length() != orig.globals.length() + 3 {
    mismatches.push("append layout: global count is not original + 3")
    return
  }
  if met.exports.length() != orig.exports.length() + 3 {
    mismatches.push("append layout: export count is not original + 3")
    return
  }
  if met.codes.length() != orig.codes.length() + 5 {
    mismatches.push("append layout: code count is not original + 5")
    return
  }
  let mut i = 0
  while i < orig.types.length() {
    if met.types[i] != orig.types[i] {
      mismatches.push("type entry changed at index " + i.to_string())
      break
    }
    i = i + 1
  }
  let mut i = 0
  while i < orig.funcs.length() {
    if met.funcs[i] != orig.funcs[i] {
      mismatches.push("function entry changed at index " + i.to_string())
      break
    }
    i = i + 1
  }
  let mut i = 0
  while i < orig.globals.length() {
    if met.globals[i] != orig.globals[i] {
      mismatches.push("global entry changed at index " + i.to_string())
      break
    }
    i = i + 1
  }
  let mut i = 0
  while i < orig.exports.length() {
    if !gc3_export_equal(met.exports[i], orig.exports[i]) {
      mismatches.push("export entry changed at index " + i.to_string())
      break
    }
    i = i + 1
  }
  if orig.imports.length() != met.imports.length() {
    mismatches.push("import count changed")
  } else {
    let mut i = 0
    while i < orig.imports.length() {
      if !gc3_import_equal(met.imports[i], orig.imports[i]) {
        mismatches.push("import entry changed at index " + i.to_string())
        break
      }
      i = i + 1
    }
  }
  if orig.start != met.start {
    mismatches.push("start entry changed")
  }
  if !gc3_passthrough_equal(orig.passthrough, met.passthrough) {
    mismatches.push("table/memory/element/data passthrough changed")
  }
  if orig.customs.length() != met.customs.length() {
    mismatches.push("custom section count changed")
  } else {
    let mut i = 0
    while i < orig.customs.length() {
      if !gc3_custom_equal(met.customs[i], orig.customs[i]) {
        mismatches.push("custom section changed at index " + i.to_string())
        break
      }
      i = i + 1
    }
  }
}

///|
/// 从第二实现的成本站点重建期望站点；不可插桩的站点直接拒绝。
fn gc5_expected_sites(bytes : Bytes) -> Array[GcInstrument2Site] raise @wasm.LfError {
  let costs = gc_cost_sites_second_v2(bytes)
  let sites : Array[GcInstrument2Site] = []
  for item in costs.sites {
    sites.push(gc5_site_from_cost(item))
  }
  sites
}

///|
/// 独立复核 v2 插桩制品：第二实现重建站点，擦除结果必须逐字节等于原模块。
pub fn gc_instrument_check_v2(
  original : Bytes,
  metered : Bytes,
) -> GcInstrument2CheckReport raise @wasm.LfError {
  let orig = @wasm.decode_module_gc_v2(original)
  let met = @wasm.decode_module_gc_v2(metered)
  let mismatches : Array[String] = []
  let expected = gc5_expected_sites(original)
  if expected.length() == 0 {
    mismatches.push("original module has no gc-restricted-2 cost sites")
  }
  let mut erased_bytes = b""
  let mut found : Array[GcInstrument2Site] = []
  let mut erased_body_count = 0
  let mut erase_ok = false
  try {
    let (erased, sites, count) = gc5_erase_module(met)
    erased_bytes = @wasm.encode_module(erased)
    found = sites
    erased_body_count = count
    erase_ok = true
  } catch {
    error => mismatches.push("erasure failed: " + error.describe())
  } noraise {
    _ => ()
  }
  let erased_equal = erase_ok && erased_bytes == original
  if erase_ok {
    if !erased_equal {
      mismatches.push("erased module is not byte-equal to the original")
    }
    if erased_body_count != orig.codes.length() {
      mismatches.push("erased function count does not match the original")
    }
    if !gc5_sites_equal(found, expected) {
      mismatches.push(
        "charge fragment sites do not match the sites rebuilt from the original",
      )
    }
    if erased_equal {
      found = expected
    }
  }
  gc5_check_prefix(orig, met, mismatches)
  let model = gc_cost_model_report_v2()
  let erased_sha = if erase_ok {
    @cert.sha256_hex(erased_bytes)
  } else {
    ""
  }
  let status = if mismatches.length() == 0 && erased_equal {
    GC_INSTRUMENT2_CHECK_STATUS
  } else {
    GC_INSTRUMENT2_MISMATCH_STATUS
  }
  let draft : GcInstrument2CheckReport = {
    schema_version: GC_INSTRUMENT2_CHECK_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: GC_COST_V2_MODEL_ID,
    cost_model_sha256: model.model_sha256,
    layout_id: GC_METERING_LAYOUT_V2_ID,
    layout_sha256: gc_metering_layout_v2_sha256(),
    status,
    original_sha256: @cert.sha256_hex(original),
    instrumented_sha256: @cert.sha256_hex(metered),
    erased_sha256: erased_sha,
    erased_bytes_equal: erased_equal,
    report_bound: false,
    expected_sites: expected.length(),
    checked_sites: found.length(),
    mismatches,
    check_sha256: "",
  }
  { ..draft, check_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())) }
}

///|
/// `gc-restricted-2` 运行差分的报告身份。
pub const GC_RUN_V2_SCHEMA_VERSION : String = "gc-run-report-v3"

///|
/// 构造 v2 运行差分报告；成本与布局身份来自 v2 插桩。
pub fn gc_run_report_build_v2(
  shape : GcRunShape,
  arguments : Array[String],
  budget : Int64,
  budget_explicit : Bool,
  original_sha256 : String,
  metered_sha256 : String,
  erased_sha256 : String,
  erased_bytes_equal : Bool,
  instrument_check : String,
  engines : Array[GcRunEngineReport],
  incomparable : Array[GcRunIncomparable],
) -> GcRunReport {
  let cost_model = gc_cost_model_report_v2()
  let draft : GcRunReport = {
    schema_version: GC_RUN_V2_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: cost_model.cost_model,
    cost_model_sha256: cost_model.model_sha256,
    layout_id: GC_METERING_LAYOUT_V2_ID,
    layout_sha256: gc_metering_layout_v2_sha256(),
    status: gc_run_overall_status(engines),
    export_name: shape.export_name,
    arguments,
    budget,
    budget_explicit,
    start_fuel: GC_INSTRUMENT_START_FUEL,
    shape: shape.shape,
    shape_reason: shape.shape_reason,
    body_count: shape.body_count,
    site_count: shape.site_count,
    static_cost_total: shape.static_cost_total,
    expected_charge: shape.expected_charge,
    bound_kind: shape.bound_kind,
    bound: shape.bound,
    reachable_body_count: shape.reachable_body_count,
    reachable_site_count: shape.reachable_site_count,
    call_edge_count: shape.call_edge_count,
    max_body_executions: shape.max_body_executions,
    original_sha256,
    metered_sha256,
    erased_sha256,
    erased_bytes_equal,
    instrument_check,
    engines,
    incomparable,
    run_sha256: "",
  }
  { ..draft, run_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())) }
}

///|
fn gc5_json_opt(value : Int64?) -> String {
  match value {
    Some(v) => v.to_string()
    None => "null"
  }
}

///|
fn gc5_json_str_opt(value : String?) -> String {
  match value {
    Some(v) => json_q(v)
    None => "null"
  }
}

///|
pub fn GcInstrument2Site::canonical(self : GcInstrument2Site) -> String {
  "site|" + self.body_index.to_string() + "|" + self.offset.to_string() + "|" +
  self.subopcode.to_string() + "|" + self.name + "|" + self.checkpoint + "|" +
  gc5_json_opt(self.units) + "|" + gc5_json_opt(self.cost) + "|" +
  gc5_json_str_opt(self.runtime_operand) + "|" + self.zero_length + "|" +
  self.overflow + "|" + self.trap_order
}

///|
pub fn GcInstrument2Report::canonical(self : GcInstrument2Report) -> String {
  let b = StringBuilder()
  b.write_string("gc-instrument-v2\n")
  b.write_string("profile|" + self.profile_version + "\n")
  b.write_string("cost_model|" + self.cost_model + "|" + self.cost_model_sha256 + "\n")
  b.write_string("layout|" + self.layout_id + "|" + self.layout_sha256 + "\n")
  b.write_string("status|" + self.status + "\n")
  b.write_string("original|" + self.original_sha256 + "\n")
  b.write_string("instrumented|" + self.instrumented_sha256 + "\n")
  b.write_string("erased|" + self.erased_sha256 + "\n")
  b.write_string("start_fuel|" + self.start_fuel.to_string() + "\n")
  b.write_string("bodies|" + self.body_count.to_string() + "\n")
  b.write_string("instructions|" + self.instruction_count.to_string() + "\n")
  b.write_string("sites|" + self.site_count.to_string() + "\n")
  b.write_string("precharge|" + self.precharge_sites.to_string() + "\n")
  b.write_string("runtime|" + self.runtime_sites.to_string() + "\n")
  b.write_string("charge_points|" + self.charge_points.to_string() + "\n")
  b.write_string("static_cost_total|" + gc5_json_opt(self.static_cost_total) + "\n")
  b.write_string("runtime_operand|" + self.runtime_operand + "\n")
  let ready = if self.receipt_ready { "true" } else { "false" }
  b.write_string("receipt_ready|" + ready + "\n")
  for site in self.sites {
    b.write_string(site.canonical() + "\n")
  }
  b.to_string()
}

///|
pub fn GcInstrument2Report::to_json(self : GcInstrument2Report) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string("  \"profile_version\": " + json_q(self.profile_version) + ",\n")
  b.write_string("  \"cost_model\": " + json_q(self.cost_model) + ",\n")
  b.write_string("  \"cost_model_sha256\": " + json_q(self.cost_model_sha256) + ",\n")
  b.write_string("  \"layout_id\": " + json_q(self.layout_id) + ",\n")
  b.write_string("  \"layout_sha256\": " + json_q(self.layout_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string("  \"original_sha256\": " + json_q(self.original_sha256) + ",\n")
  b.write_string("  \"instrumented_sha256\": " + json_q(self.instrumented_sha256) + ",\n")
  b.write_string("  \"erased_sha256\": " + json_q(self.erased_sha256) + ",\n")
  b.write_string("  \"start_fuel\": " + self.start_fuel.to_string() + ",\n")
  b.write_string("  \"body_count\": " + self.body_count.to_string() + ",\n")
  b.write_string("  \"instruction_count\": " + self.instruction_count.to_string() + ",\n")
  b.write_string("  \"site_count\": " + self.site_count.to_string() + ",\n")
  b.write_string("  \"precharge_sites\": " + self.precharge_sites.to_string() + ",\n")
  b.write_string("  \"runtime_sites\": " + self.runtime_sites.to_string() + ",\n")
  b.write_string("  \"charge_points\": " + self.charge_points.to_string() + ",\n")
  b.write_string("  \"static_cost_total\": " + gc5_json_opt(self.static_cost_total) + ",\n")
  b.write_string("  \"runtime_operand\": " + json_q(self.runtime_operand) + ",\n")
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
    b.write_string(", \"checkpoint\": " + json_q(site.checkpoint))
    b.write_string(", \"units\": " + gc5_json_opt(site.units))
    b.write_string(", \"cost\": " + gc5_json_opt(site.cost))
    b.write_string(", \"runtime_operand\": " + gc5_json_str_opt(site.runtime_operand))
    b.write_string(", \"zero_length\": " + json_q(site.zero_length))
    b.write_string(", \"overflow\": " + json_q(site.overflow))
    b.write_string(", \"trap_order\": " + json_q(site.trap_order))
    b.write_string(" }")
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"report_sha256\": " + json_q(self.report_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}

///|
pub fn GcInstrument2CheckReport::canonical(self : GcInstrument2CheckReport) -> String {
  let b = StringBuilder()
  b.write_string("gc-instrument-check-v2\n")
  b.write_string("profile|" + self.profile_version + "\n")
  b.write_string("cost_model|" + self.cost_model + "|" + self.cost_model_sha256 + "\n")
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
pub fn GcInstrument2CheckReport::to_json(self : GcInstrument2CheckReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string("  \"profile_version\": " + json_q(self.profile_version) + ",\n")
  b.write_string("  \"cost_model\": " + json_q(self.cost_model) + ",\n")
  b.write_string("  \"cost_model_sha256\": " + json_q(self.cost_model_sha256) + ",\n")
  b.write_string("  \"layout_id\": " + json_q(self.layout_id) + ",\n")
  b.write_string("  \"layout_sha256\": " + json_q(self.layout_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string("  \"original_sha256\": " + json_q(self.original_sha256) + ",\n")
  b.write_string("  \"instrumented_sha256\": " + json_q(self.instrumented_sha256) + ",\n")
  b.write_string("  \"erased_sha256\": " + json_q(self.erased_sha256) + ",\n")
  let equal = if self.erased_bytes_equal { "true" } else { "false" }
  b.write_string("  \"erased_bytes_equal\": " + equal + ",\n")
  let bound = if self.report_bound { "true" } else { "false" }
  b.write_string("  \"report_bound\": " + bound + ",\n")
  b.write_string("  \"expected_sites\": " + self.expected_sites.to_string() + ",\n")
  b.write_string("  \"checked_sites\": " + self.checked_sites.to_string() + ",\n")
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
