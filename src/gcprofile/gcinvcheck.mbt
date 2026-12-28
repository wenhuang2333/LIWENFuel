///|
/// GC 指令清单的独立检查（远期规划 §3.2 第三条）。
///
/// 第二实现重新扫描代码节，逐条重建子操作码、名称、立即数种类/文本值与
/// 绝对偏移，并与第一份 `gc-instruction-inventory-v1` 报告比对。第一实现
/// 的清单摘要只用于回显；判定完全来自第二扫描结果。
///
/// 该检查覆盖清单本身，不改变准入，也不验证插桩制品。

///|
pub const GC_INVENTORY_CHECK_SCHEMA_VERSION : String = "gc-inventory-check-v1"

///|
pub(all) struct GcInventoryCheck {
  schema_version : String
  profile_version : String
  module_sha256 : String
  inventory_sha256 : String
  second_sha256 : String
  status : String
  expected_bodies : Int32
  actual_bodies : Int32
  expected_instructions : Int32
  actual_instructions : Int32
  expected_immediates : Int32
  actual_immediates : Int32
  mismatches : Array[GcPlanMismatch]
}

///|
/// 从模块字节与第一份清单独立重建并比对默认 Profile。
pub fn gc_inventory_check(
  bytes : Bytes,
  report : GcInstructionInventoryReport,
) -> GcInventoryCheck raise @wasm.LfError {
  gc_inventory_check_for(bytes, report, GC_PROFILE_VERSION)
}

///|
/// 从模块字节与第一份清单独立重建并比对指定 Profile。
pub fn gc_inventory_check_for(
  bytes : Bytes,
  report : GcInstructionInventoryReport,
  profile_version : String,
) -> GcInventoryCheck raise @wasm.LfError {
  if profile_version != GC_PROFILE_VERSION &&
    profile_version != GC_PROFILE_V1_VERSION {
    raise @wasm.LfError::Unsupported(
      "unknown GC profile: " + profile_version,
      -1,
    )
  }
  let scan = gc2_scan(bytes)
  let actual_bodies = scan.bodies
  let uses = scan.uses
  let module_sha = @cert.sha256_hex(bytes)
  let expected_lines = gc_inventory_report_lines(report)
  let actual_lines = gc_inventory_use_lines(uses)
  let mut expected_imms = 0
  for item in report.instructions {
    expected_imms = expected_imms + item.immediates.length()
  }
  let mut actual_imms = 0
  for item in uses {
    actual_imms = actual_imms + item.immediates.length()
  }
  let mismatches : Array[GcPlanMismatch] = []
  if report.schema_version != GC_INVENTORY_SCHEMA_VERSION {
    mismatches.push({
      index: -1,
      field: "schema_version",
      expected: report.schema_version,
      actual: GC_INVENTORY_SCHEMA_VERSION,
    })
  }
  if report.profile_version != profile_version {
    mismatches.push({
      index: -1,
      field: "profile_version",
      expected: report.profile_version,
      actual: profile_version,
    })
  }
  if profile_version == GC_PROFILE_V1_VERSION {
    for item in uses {
      if !gc2_v1_supported_use(item) {
        mismatches.push({
          index: -1,
          field: "profile-instruction",
          expected: "GC instruction outside gc-restricted-1: " +
          gc2_use_name(item),
          actual: "",
        })
      }
    }
  }
  if report.module_sha256 != module_sha {
    mismatches.push({
      index: -1,
      field: "module_sha256",
      expected: report.module_sha256,
      actual: module_sha,
    })
  }
  if report.body_count != actual_bodies {
    mismatches.push({
      index: -1,
      field: "body_count",
      expected: report.body_count.to_string(),
      actual: actual_bodies.to_string(),
    })
  }
  if report.instruction_count != report.instructions.length() {
    mismatches.push({
      index: -1,
      field: "instruction_count",
      expected: report.instruction_count.to_string(),
      actual: report.instructions.length().to_string(),
    })
  }
  if report.instructions.length() != uses.length() {
    mismatches.push({
      index: -1,
      field: "instructions",
      expected: report.instructions.length().to_string(),
      actual: uses.length().to_string(),
    })
  }
  let status = if uses.length() == 0 {
    "no-gc-instructions"
  } else if profile_version == GC_PROFILE_V1_VERSION {
    "observed-analysis"
  } else {
    "observed-unsupported"
  }
  if report.status != status {
    mismatches.push({
      index: -1,
      field: "status",
      expected: report.status,
      actual: status,
    })
  }
  let limit = if expected_lines.length() < actual_lines.length() {
    expected_lines.length()
  } else {
    actual_lines.length()
  }
  for i in 0..<limit {
    if expected_lines[i] != actual_lines[i] {
      mismatches.push({
        index: i,
        field: "inventory-line",
        expected: expected_lines[i],
        actual: actual_lines[i],
      })
    }
  }
  for i in limit..<expected_lines.length() {
    mismatches.push({
      index: i,
      field: "inventory-line",
      expected: expected_lines[i],
      actual: "",
    })
  }
  for i in limit..<actual_lines.length() {
    mismatches.push({
      index: i,
      field: "inventory-line",
      expected: "",
      actual: actual_lines[i],
    })
  }
  let second_canonical = "gc-second-inventory-v1\n" +
    module_sha +
    "\n" +
    actual_lines.join("\n")
  let second_sha = @cert.sha256_hex(@utf8.encode(second_canonical))
  {
    schema_version: GC_INVENTORY_CHECK_SCHEMA_VERSION,
    profile_version,
    module_sha256: module_sha,
    inventory_sha256: report.inventory_sha256,
    second_sha256: second_sha,
    status: if mismatches.length() == 0 {
      "verified"
    } else {
      "mismatch"
    },
    expected_bodies: report.body_count,
    actual_bodies,
    expected_instructions: report.instructions.length(),
    actual_instructions: uses.length(),
    expected_immediates: expected_imms,
    actual_immediates: actual_imms,
    mismatches,
  }
}

///|
fn gc_inventory_report_lines(
  report : GcInstructionInventoryReport,
) -> Array[String] {
  let lines : Array[String] = []
  for item in report.instructions {
    lines.push(
      "instruction|" +
      item.body_index.to_string() +
      "|" +
      item.offset.to_string() +
      "|" +
      item.subopcode.to_string() +
      "|" +
      item.name,
    )
    for imm in item.immediates {
      lines.push(
        "imm|" + imm.kind + "|" + imm.value + "|" + imm.offset.to_string(),
      )
    }
    lines.push("end-instruction")
  }
  lines
}

///|
fn gc_inventory_use_lines(uses : Array[Gc2Use]) -> Array[String] {
  let lines : Array[String] = []
  for item in uses {
    let name = match gc2_name(item.subopcode) {
      Some(value) => value
      None => "unknown"
    }
    lines.push(
      "instruction|" +
      item.body_index.to_string() +
      "|" +
      item.offset.to_string() +
      "|" +
      item.subopcode.to_string() +
      "|" +
      name,
    )
    for imm in item.immediates {
      lines.push(
        "imm|" + imm.kind + "|" + imm.value + "|" + imm.offset.to_string(),
      )
    }
    lines.push("end-instruction")
  }
  lines
}

///|
fn gc2_use_name(item : Gc2Use) -> String {
  match gc2_name(item.subopcode) {
    Some(value) => value
    None => "unknown"
  }
}

///|
fn gc2_v1_supported_use(item : Gc2Use) -> Bool {
  if item.subopcode < 0x14 || item.subopcode > 0x17 {
    return false
  }
  for imm in item.immediates {
    if imm.kind == "heaptype" && imm.value != "func" && imm.value != "extern" {
      return false
    }
  }
  true
}

///|
/// 检查报告的规范 JSON。
pub fn GcInventoryCheck::to_json(self : GcInventoryCheck) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"module_sha256\": " + json_q(self.module_sha256) + ",\n")
  b.write_string(
    "  \"inventory_sha256\": " + json_q(self.inventory_sha256) + ",\n",
  )
  b.write_string("  \"second_sha256\": " + json_q(self.second_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string(
    "  \"expected_bodies\": " + self.expected_bodies.to_string() + ",\n",
  )
  b.write_string(
    "  \"actual_bodies\": " + self.actual_bodies.to_string() + ",\n",
  )
  b.write_string(
    "  \"expected_instructions\": " +
    self.expected_instructions.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"actual_instructions\": " + self.actual_instructions.to_string() + ",\n",
  )
  b.write_string(
    "  \"expected_immediates\": " + self.expected_immediates.to_string() + ",\n",
  )
  b.write_string(
    "  \"actual_immediates\": " + self.actual_immediates.to_string() + ",\n",
  )
  b.write_string("  \"mismatches\": [")
  let mut i = 0
  for item in self.mismatches {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"index\": " +
      item.index.to_string() +
      ", \"field\": " +
      json_q(item.field) +
      ", \"expected\": " +
      json_q(item.expected) +
      ", \"actual\": " +
      json_q(item.actual) +
      " }",
    )
    i = i + 1
  }
  b.write_string("\n  ]\n")
  b.write_string("}\n")
  b.to_string()
}
