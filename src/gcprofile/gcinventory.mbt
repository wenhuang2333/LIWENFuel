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
/// 扫描并生成指令清单报告。
pub fn gc_instruction_inventory_report(
  bytes : Bytes,
) -> GcInstructionInventoryReport raise @wasm.LfError {
  let inventory = @wasm.scan_gc_instructions(bytes)
  let status = if inventory.instructions.length() == 0 {
    "no-gc-instructions"
  } else {
    "observed-unsupported"
  }
  let module_sha = @cert.sha256_hex(bytes)
  let canonical = gc_inventory_canonical(
    status,
    module_sha,
    inventory.body_count,
    inventory.instructions,
  )
  {
    schema_version: GC_INVENTORY_SCHEMA_VERSION,
    profile_version: GC_PROFILE_VERSION,
    status,
    module_sha256: module_sha,
    body_count: inventory.body_count,
    instruction_count: inventory.instructions.length(),
    instructions: inventory.instructions,
    inventory_sha256: @cert.sha256_hex(@utf8.encode(canonical)),
  }
}

///|
fn gc_inventory_canonical(
  status : String,
  module_sha : String,
  body_count : Int,
  instructions : Array[@wasm.GcInstrUse],
) -> String {
  let b = StringBuilder()
  b.write_string(GC_INVENTORY_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + GC_PROFILE_VERSION + "\n")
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
