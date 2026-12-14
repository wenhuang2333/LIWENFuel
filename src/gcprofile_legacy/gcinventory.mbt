///|
/// GC 指令清单报告（远期规划 §3.2 第一条）。
///
/// 清单只记录代码节中的 `0xFB` 指令与立即数，不改变准入结论。

///|
pub const GC_INVENTORY_SCHEMA_VERSION : String = "gc-instruction-inventory-v1"

///|
pub(all) struct GcInstructionInventoryReport {
  schema_version : String
  profile_version : String
  status : String
  module_sha256 : String
  body_count : Int
  instruction_count : Int
  instructions : Array[@wasm.GcInstrUse]
  inventory_sha256 : String
}

///|
/// 扫描并生成默认 Profile 的指令清单报告。
pub fn gc_instruction_inventory_report(
  bytes : Bytes,
) -> GcInstructionInventoryReport raise @wasm.LfError {
  gc_instruction_inventory_report_for(bytes, GC_PROFILE_VERSION)
}

///|
/// 扫描并生成 `gc-restricted-1` 的分析指令清单；Profile 外的指令直接
/// 按 `LF-E002` 拒绝，不产生部分清单。
pub fn gc_instruction_inventory_report_v1(
  bytes : Bytes,
) -> GcInstructionInventoryReport raise @wasm.LfError {
  gc_instruction_inventory_report_for(bytes, GC_PROFILE_V1_VERSION)
}

///|
/// 按 Profile 扫描并生成指令清单报告；未知 Profile 按不支持拒绝。
pub fn gc_instruction_inventory_report_for(
  bytes : Bytes,
  profile_version : String,
) -> GcInstructionInventoryReport raise @wasm.LfError {
  if profile_version != GC_PROFILE_VERSION &&
      profile_version != GC_PROFILE_V1_VERSION {
    raise @wasm.LfError::Unsupported(
      "unknown GC profile: " + profile_version,
      -1,
    )
  }
  let inventory = @wasm.scan_gc_instructions(bytes)
  if profile_version == GC_PROFILE_V1_VERSION {
    for item in inventory.instructions {
      gc_v1_require_supported_use(item)
    }
  }
  let status = if inventory.instructions.length() == 0 {
    "no-gc-instructions"
  } else if profile_version == GC_PROFILE_V1_VERSION {
    "observed-analysis"
  } else {
    "observed-unsupported"
  }
  let module_sha = @cert.sha256_hex(bytes)
  let canonical = gc_inventory_canonical(
    profile_version,
    status,
    module_sha,
    inventory.body_count,
    inventory.instructions,
  )
  {
    schema_version: GC_INVENTORY_SCHEMA_VERSION,
    profile_version,
    status,
    module_sha256: module_sha,
    body_count: inventory.body_count,
    instruction_count: inventory.instructions.length(),
    instructions: inventory.instructions,
    inventory_sha256: @cert.sha256_hex(@utf8.encode(canonical)),
  }
}

///|
/// `gc-restricted-1` 允许的指令与堆类型；其它构造 fail-closed。
pub fn gc_v1_supported_use(item : @wasm.GcInstrUse) -> Bool {
  if item.subopcode < 0x14 || item.subopcode > 0x17 {
    return false
  }
  for imm in item.immediates {
    if imm.kind == "heaptype" &&
        imm.value != "func" &&
        imm.value != "extern" {
      return false
    }
  }
  true
}

///|
fn gc_v1_require_supported_use(
  item : @wasm.GcInstrUse,
) -> Unit raise @wasm.LfError {
  if item.subopcode < 0x14 || item.subopcode > 0x17 {
    raise @wasm.LfError::Unsupported(
      "GC instruction outside gc-restricted-1: " + item.name,
      item.offset,
    )
  }
  for imm in item.immediates {
    if imm.kind == "heaptype" &&
        imm.value != "func" &&
        imm.value != "extern" {
      raise @wasm.LfError::Unsupported(
        "GC heap type outside gc-restricted-1: " + imm.value,
        imm.offset,
      )
    }
  }
}

///|
fn gc_inventory_canonical(
  profile_version : String,
  status : String,
  module_sha : String,
  body_count : Int,
  instructions : Array[@wasm.GcInstrUse],
) -> String {
  let b = StringBuilder()
  b.write_string(GC_INVENTORY_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + profile_version + "\n")
  b.write_string("status=" + status + "\n")
  b.write_string("module_sha256=" + module_sha + "\n")
  b.write_string("body_count=" + body_count.to_string() + "\n")
  for item in instructions {
    b.write_string(
      "instruction|" +
      item.body_index.to_string() +
      "|" +
      item.offset.to_string() +
      "|" +
      item.subopcode.to_string() +
      "|" +
      item.name +
      "\n",
    )
    for imm in item.immediates {
      b.write_string(
        "imm|" +
        imm.kind +
        "|" +
        imm.value +
        "|" +
        imm.offset.to_string() +
        "\n",
      )
    }
    b.write_string("end-instruction\n")
  }
  b.to_string()
}

///|
/// 清单的规范文本；摘要由它计算，第三方可从这个入口重算。
pub fn GcInstructionInventoryReport::canonical(
  self : GcInstructionInventoryReport,
) -> String {
  gc_inventory_canonical(
    self.profile_version,
    self.status,
    self.module_sha256,
    self.body_count,
    self.instructions,
  )
}

///|
/// 指令清单的规范 JSON。
pub fn GcInstructionInventoryReport::to_json(
  self : GcInstructionInventoryReport,
) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string("  \"profile_version\": " + json_q(self.profile_version) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string("  \"module_sha256\": " + json_q(self.module_sha256) + ",\n")
  b.write_string("  \"body_count\": " + self.body_count.to_string() + ",\n")
  b.write_string(
    "  \"instruction_count\": " + self.instruction_count.to_string() + ",\n",
  )
  b.write_string("  \"instructions\": [")
  let mut i = 0
  for item in self.instructions {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"body_index\": " +
      item.body_index.to_string() +
      ", \"offset\": " +
      item.offset.to_string() +
      ", \"subopcode\": " +
      item.subopcode.to_string() +
      ", \"name\": " +
      json_q(item.name) +
      ", \"immediates\": [",
    )
    let mut j = 0
    for imm in item.immediates {
      if j > 0 {
        b.write_string(", ")
      }
      b.write_string(
        "{ \"kind\": " +
        json_q(imm.kind) +
        ", \"value\": " +
        json_q(imm.value) +
        ", \"offset\": " +
        imm.offset.to_string() +
        " }",
      )
      j = j + 1
    }
    b.write_string("] }")
    i = i + 1
  }
  if i > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string(
    "  \"inventory_sha256\": " + json_q(self.inventory_sha256) + "\n",
  )
  b.write_string("}")
  b.to_string()
}
