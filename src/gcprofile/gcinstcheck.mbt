///|
/// Phase C C3 的独立复核：从原模块与插桩模块重建站点、核对规则绑定、
/// 校验追加布局并擦除片段，最后把擦除结果与原模块逐字节比较。
///
/// 复核不读取插桩器内部的计划或片段列表；站点由插桩模块的字节重新扫描，
/// 期望值由原模块的 GC 指令清单重建。

///|
priv enum Gc3EraseOutcome {
  Ok(Bytes, Array[GcInstrumentSite], Int32)
  Fail(String)
}

///|
fn gc3_try_erase(metered : @wasm.Module) -> Gc3EraseOutcome {
  try {
    let (erased, sites, body_count) = gc3_erase_module(metered)
    Gc3EraseOutcome::Ok(@wasm.encode_module(erased), sites, body_count)
  } catch {
    error => Gc3EraseOutcome::Fail(error.describe())
  } noraise {
    value => value
  }
}

///|
fn gc3_site_equal(a : GcInstrumentSite, b : GcInstrumentSite) -> Bool {
  a.body_index == b.body_index &&
  a.offset == b.offset &&
  a.subopcode == b.subopcode &&
  a.name == b.name &&
  a.cost == b.cost
}

///|
fn gc3_sites_equal(
  expected : Array[GcInstrumentSite],
  found : Array[GcInstrumentSite],
) -> Bool {
  if expected.length() != found.length() {
    return false
  }
  let mut i = 0
  while i < expected.length() {
    if !gc3_site_equal(expected[i], found[i]) {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 片段扫描得到的是插桩模块的字节偏移；擦除后偏移回到原模块坐标。
/// 站点绑定先按函数体、子操作码、名称与成本比较，偏移由擦除结果给出。
fn gc3_sites_equal_offsets_ignored(
  a : Array[GcInstrumentSite],
  b : Array[GcInstrumentSite],
) -> Bool {
  if a.length() != b.length() {
    return false
  }
  let mut i = 0
  while i < a.length() {
    if a[i].body_index != b[i].body_index ||
      a[i].subopcode != b[i].subopcode ||
      a[i].name != b[i].name ||
      a[i].cost != b[i].cost {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 原模块中应当被插桩的站点；规则缺失或非静态直接拒绝。
fn gc3_expected_sites(
  bytes : Bytes,
) -> Array[GcInstrumentSite] raise @wasm.LfError {
  let inventory = @wasm.scan_gc_instructions(bytes)
  let sites : Array[GcInstrumentSite] = []
  for item in inventory.instructions {
    gc_v1_require_supported_use(item)
    let rule = match gc_cost_rule_v1(item.subopcode) {
      Some(value) => value
      None =>
        raise @wasm.LfError::Unsupported(
          "GC instruction without a gc-cost-v1 rule: " + item.name,
          item.offset,
        )
    }
    let is_static = match rule.source {
      GcCostSource::Static => true
      _ => false
    }
    if !is_static {
      raise @wasm.LfError::Unsupported(
        "gc-restricted-1 cast rule is not static: " + item.name,
        item.offset,
      )
    }
    sites.push({
      body_index: item.body_index,
      offset: item.offset,
      subopcode: item.subopcode,
      name: item.name,
      cost: rule.base,
    })
  }
  sites
}

///|
/// 检查插桩模块是否只追加了布局，原有各节保持不变。
fn gc3_check_prefix(
  orig : @wasm.Module,
  met : @wasm.Module,
  mismatches : Array[String],
) -> Unit {
  if met.types.length() != orig.types.length() + 4 {
    mismatches.push("append layout: type count is not original + 4")
    return
  }
  if met.funcs.length() != orig.funcs.length() + 4 {
    mismatches.push("append layout: function count is not original + 4")
    return
  }
  if met.globals.length() != orig.globals.length() + 2 {
    mismatches.push("append layout: global count is not original + 2")
    return
  }
  if met.exports.length() != orig.exports.length() + 3 {
    mismatches.push("append layout: export count is not original + 3")
    return
  }
  if met.codes.length() != orig.codes.length() + 4 {
    mismatches.push("append layout: code count is not original + 4")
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
/// 把已发布的插桩报告与本次重建结果逐项绑定。
fn gc3_bind_report(
  report : GcInstrumentReport,
  expected : Array[GcInstrumentSite],
  found : Array[GcInstrumentSite],
  original : Bytes,
  metered : Bytes,
  erased_sha : String,
  model_sha : String,
  body_count : Int32,
  instruction_count : Int32,
  static_total : Int64,
  mismatches : Array[String],
) -> Unit {
  let digest = @cert.sha256_hex(@utf8.encode(report.canonical()))
  if digest != report.report_sha256 {
    mismatches.push("report_sha256 does not match the report fields")
  }
  if report.schema_version != GC_INSTRUMENT_SCHEMA_VERSION {
    mismatches.push("report schema_version changed")
  }
  if report.profile_version != GC_PROFILE_V1_VERSION {
    mismatches.push("report profile_version changed")
  }
  if report.cost_model != GC_COST_V1_MODEL_ID {
    mismatches.push("report cost_model changed")
  }
  if report.cost_model_sha256 != model_sha {
    mismatches.push("report cost_model_sha256 changed")
  }
  if report.layout_id != GC_METERING_LAYOUT_V1_ID {
    mismatches.push("report layout_id changed")
  }
  if report.layout_sha256 != gc_metering_layout_v1_sha256() {
    mismatches.push("report layout_sha256 changed")
  }
  if report.status != GC_INSTRUMENT_STATUS {
    mismatches.push("report status changed")
  }
  if report.original_sha256 != @cert.sha256_hex(original) {
    mismatches.push("report original_sha256 does not match the original module")
  }
  if report.instrumented_sha256 != @cert.sha256_hex(metered) {
    mismatches.push(
      "report instrumented_sha256 does not match the metered module",
    )
  }
  if report.erased_sha256 != erased_sha {
    mismatches.push("report erased_sha256 does not match the erased module")
  }
  if report.start_fuel != GC_INSTRUMENT_START_FUEL {
    mismatches.push("report start_fuel changed")
  }
  if report.body_count != body_count {
    mismatches.push("report body_count changed")
  }
  if report.instruction_count != instruction_count {
    mismatches.push("report instruction_count changed")
  }
  if report.site_count != expected.length() {
    mismatches.push("report site_count changed")
  }
  if report.charge_points != expected.length() {
    mismatches.push("report charge_points changed")
  }
  if report.static_cost_total != static_total {
    mismatches.push("report static_cost_total changed")
  }
  if report.receipt_ready {
    mismatches.push("report receipt_ready must stay false")
  }
  if !gc3_sites_equal(expected, report.sites) ||
    !gc3_sites_equal(report.sites, found) {
    mismatches.push("report sites do not match the rebuilt sites")
  }
}

///|
/// 独立复核插桩制品。`report` 为已发布报告时同时绑定其字段与摘要。
pub fn gc_instrument_check_v1(
  original : Bytes,
  metered : Bytes,
  report : GcInstrumentReport?,
) -> GcInstrumentCheckReport raise @wasm.LfError {
  let orig = @wasm.decode_module_gc_casts(original)
  let met = @wasm.decode_module_gc_casts(metered)
  let mismatches : Array[String] = []
  let expected = gc3_expected_sites(original)
  if expected.length() == 0 {
    mismatches.push("original module has no gc-restricted-1 cast sites")
  }
  let outcome = gc3_try_erase(met)
  let mut erased_bytes = b""
  let mut found : Array[GcInstrumentSite] = []
  let mut erased_body_count = 0
  let mut erase_ok = false
  match outcome {
    Gc3EraseOutcome::Ok(bytes, sites, count) => {
      erased_bytes = bytes
      found = sites
      erased_body_count = count
      erase_ok = true
    }
    Gc3EraseOutcome::Fail(message) =>
      mismatches.push("erasure failed: " + message)
  }
  let erased_equal = erase_ok && erased_bytes == original
  if erase_ok {
    if !erased_equal {
      mismatches.push("erased module is not byte-equal to the original")
    }
    if erased_body_count != orig.codes.length() {
      mismatches.push("erased function count does not match the original")
    }
    if !gc3_sites_equal_offsets_ignored(found, expected) {
      mismatches.push(
        "charge fragment sites do not match the sites rebuilt from the original",
      )
    }
    // 擦除字节相等时，原模块的站点偏移就是擦除后坐标。
    // 片段扫描记录的是插桩模块偏移，不直接参与报告绑定。
    if erased_equal {
      found = expected
    }
  }
  gc3_check_prefix(orig, met, mismatches)
  let model = gc_cost_model_report_v1()
  let erased_sha = if erase_ok { @cert.sha256_hex(erased_bytes) } else { "" }
  let mut static_total : Int64 = 0L
  let mut instruction_count = 0
  for body in orig.codes {
    instruction_count = instruction_count + body.instrs.length()
  }
  for site in expected {
    static_total = static_total + site.cost.to_int64()
  }
  match report {
    Some(value) =>
      gc3_bind_report(
        value,
        expected,
        found,
        original,
        metered,
        erased_sha,
        model.model_sha256,
        orig.codes.length(),
        instruction_count,
        static_total,
        mismatches,
      )
    None => ()
  }
  let report_present = match report {
    Some(_) => true
    None => false
  }
  gc3_check_build(
    mismatches,
    erased_equal,
    report_present,
    expected.length(),
    found.length(),
    @cert.sha256_hex(original),
    @cert.sha256_hex(metered),
    erased_sha,
    model.model_sha256,
  )
}

///|
/// 构造复核报告并计算摘要。
fn gc3_check_build(
  mismatches : Array[String],
  erased_bytes_equal : Bool,
  report_bound : Bool,
  expected_sites : Int32,
  checked_sites : Int32,
  original_sha : String,
  instrumented_sha : String,
  erased_sha : String,
  model_sha : String,
) -> GcInstrumentCheckReport {
  let status = if mismatches.length() == 0 && erased_bytes_equal {
    GC_INSTRUMENT_CHECK_STATUS
  } else {
    GC_INSTRUMENT_MISMATCH_STATUS
  }
  let draft : GcInstrumentCheckReport = {
    schema_version: GC_INSTRUMENT_CHECK_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V1_VERSION,
    cost_model: GC_COST_V1_MODEL_ID,
    cost_model_sha256: model_sha,
    layout_id: GC_METERING_LAYOUT_V1_ID,
    layout_sha256: gc_metering_layout_v1_sha256(),
    status,
    original_sha256: original_sha,
    instrumented_sha256: instrumented_sha,
    erased_sha256: erased_sha,
    erased_bytes_equal,
    report_bound,
    expected_sites,
    checked_sites,
    mismatches,
    check_sha256: "",
  }
  { ..draft, check_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())), }
}
