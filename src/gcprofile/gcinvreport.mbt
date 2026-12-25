///|
/// 已发布 GC 指令清单的严格读取与制品绑定（远期规划 §3.2 / §4.2）。
///
/// `gc-check-inventory --inventory FILE` 读取一份外部
/// `gc-instruction-inventory-v1` 报告，从报告字段重建规范文本并重算
/// `inventory_sha256`，再交给第二实现逐行重建并比对。字段不可解释时为
/// 畸形输入；摘要、模块或站点不一致时返回 `mismatch`，不返回 `verified`。

///|
pub const GC_INVENTORY_REPORT_MAX_INSTRUCTIONS : Int = 1048576

///|
fn invr_immediate(
  item : Json,
  index : Int,
  what : String,
) -> @wasm.GcImmUse raise @wasm.LfError {
  let label = what + ".immediates[" + index.to_string() + "]"
  let fields = match item {
    Object(inner) => inner
    _ => raise @wasm.LfError::Malformed(label + " is not an object", -1)
  }
  planr_require_keys(fields, ["kind", "value", "offset"], label)
  {
    kind: planr_string(fields, "kind", label),
    value: planr_string(fields, "value", label),
    offset: planr_int(fields, "offset", label, 2147483647.0),
  }
}

///|
fn invr_instruction(
  item : Json,
  index : Int,
) -> @wasm.GcInstrUse raise @wasm.LfError {
  let what = "instructions[" + index.to_string() + "]"
  let fields = match item {
    Object(inner) => inner
    _ => raise @wasm.LfError::Malformed(what + " is not an object", -1)
  }
  planr_require_keys(
    fields,
    ["body_index", "offset", "subopcode", "name", "immediates"],
    what,
  )
  let raw_imms = match planr_field(fields, "immediates", what) {
    Array(list) => list
    _ => raise @wasm.LfError::Malformed(what + ".immediates must be an array", -1)
  }
  if raw_imms.length() > GC_INVENTORY_REPORT_MAX_INSTRUCTIONS {
    raise @wasm.LfError::LimitExceeded(
      what + " has too many immediates: " + raw_imms.length().to_string(),
    )
  }
  let immediates : Array[@wasm.GcImmUse] = []
  let mut j = 0
  for imm in raw_imms {
    immediates.push(invr_immediate(imm, j, what))
    j = j + 1
  }
  {
    body_index: planr_int(fields, "body_index", what, 2147483647.0),
    offset: planr_int(fields, "offset", what, 2147483647.0),
    subopcode: planr_int(fields, "subopcode", what, 30.0),
    name: planr_string(fields, "name", what),
    immediates,
  }
}

///|
/// 严格读取一份 `gc-instruction-inventory-v1` JSON。
pub fn parse_gc_instruction_inventory(
  text : String,
) -> GcInstructionInventoryReport raise @wasm.LfError {
  if @utf8.encode(text).length() > GC_PLAN_REPORT_MAX_BYTES {
    raise @wasm.LfError::LimitExceeded(
      "GC instruction inventory exceeds " +
      GC_PLAN_REPORT_MAX_BYTES.to_string() +
      " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise @wasm.LfError::Malformed(
      "GC instruction inventory is not valid JSON",
      -1,
    )
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ => raise @wasm.LfError::Malformed(
      "GC instruction inventory must be a JSON object",
      -1,
    )
  }
  planr_require_keys(
    top,
    [
      "schema_version", "profile_version", "status", "module_sha256",
      "body_count", "instruction_count", "instructions", "inventory_sha256",
    ],
    "GC instruction inventory",
  )
  let schema = planr_string(top, "schema_version", "GC instruction inventory")
  if schema != GC_INVENTORY_SCHEMA_VERSION {
    raise @wasm.LfError::Unsupported(
      "unsupported GC instruction inventory schema: " + schema,
      -1,
    )
  }
  let raw = match planr_field(top, "instructions", "GC instruction inventory") {
    Array(list) => list
    _ => raise @wasm.LfError::Malformed(
      "GC instruction inventory.instructions must be an array",
      -1,
    )
  }
  if raw.length() > GC_INVENTORY_REPORT_MAX_INSTRUCTIONS {
    raise @wasm.LfError::LimitExceeded(
      "GC instruction inventory has too many instructions: " +
      raw.length().to_string(),
    )
  }
  let instructions : Array[@wasm.GcInstrUse] = []
  let mut i = 0
  for item in raw {
    instructions.push(invr_instruction(item, i))
    i = i + 1
  }
  {
    schema_version: schema,
    profile_version: planr_string(
      top,
      "profile_version",
      "GC instruction inventory",
    ),
    status: planr_string(top, "status", "GC instruction inventory"),
    module_sha256: planr_hex64(
      top,
      "module_sha256",
      "GC instruction inventory",
    ),
    body_count: planr_int(
      top,
      "body_count",
      "GC instruction inventory",
      2147483647.0,
    ),
    instruction_count: planr_int(
      top,
      "instruction_count",
      "GC instruction inventory",
      GC_INVENTORY_REPORT_MAX_INSTRUCTIONS.to_double(),
    ),
    instructions,
    inventory_sha256: planr_hex64(
      top,
      "inventory_sha256",
      "GC instruction inventory",
    ),
  }
}

///|
/// 用第二实现核对一份已发布清单，并检查摘要与模块绑定。
pub fn gc_inventory_report_check(
  bytes : Bytes,
  text : String,
) -> GcInventoryCheck raise @wasm.LfError {
  gc_inventory_report_check_for(bytes, text, GC_PROFILE_VERSION)
}

///|
/// 用第二实现核对一份已发布清单，并绑定指定 Profile。
pub fn gc_inventory_report_check_for(
  bytes : Bytes,
  text : String,
  profile_version : String,
) -> GcInventoryCheck raise @wasm.LfError {
  let report = parse_gc_instruction_inventory(text)
  let digest = @cert.sha256_hex(@utf8.encode(report.canonical()))
  let binding : Array[GcPlanMismatch] = []
  if report.inventory_sha256 != digest {
    binding.push({
      index: -1,
      field: "inventory_sha256",
      expected: report.inventory_sha256,
      actual: digest,
    })
  }
  let rebuilt = gc_inventory_check_for(bytes, report, profile_version)
  let mismatches : Array[GcPlanMismatch] = []
  for item in binding {
    mismatches.push(item)
  }
  for item in rebuilt.mismatches {
    mismatches.push(item)
  }
  {
    ..rebuilt,
    inventory_sha256: digest,
    status: if mismatches.length() == 0 { "verified" } else { "mismatch" },
    mismatches,
  }
}
