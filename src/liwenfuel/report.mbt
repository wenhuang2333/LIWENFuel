///|
/// JSON 报告（DOC-07 §7.3）。
///
/// 所有数值为整数，保证跨后端逐字节一致（NFR-02）。
/// 手工拼装而不是用序列化库，因为报告结构与键序是规格的一部分。

///|
/// 把字符串转义为 JSON 字符串字面量（含首尾引号）。
fn json_str(s : String) -> String {
  let out = StringBuilder()
  out.write_char('"')
  for i in 0..<s.length() {
    let cu = s[i]
    match cu {
      0x22 => out.write_string("\\\"")
      0x5C => out.write_string("\\\\")
      0x0A => out.write_string("\\n")
      0x0D => out.write_string("\\r")
      0x09 => out.write_string("\\t")
      _ => out.write_char(cu.to_int().unsafe_to_char())
    }
  }
  out.write_char('"')
  out.to_string()
}

///|
/// 插桩报告（DOC-07 §7.3 第一段）。
pub fn instrument_report_json(
  rule_id : String,
  rule_sha256 : String,
  policy : String,
  enforcement : String,
  emit : String,
  start_fuel : Int64,
  input_bytes : Int,
  input_functions : Int,
  input_sha256 : String,
  output_bytes : Int,
  charge_points : Int,
  max_segment_cost : Int,
  max_overrun_fuel : Int,
  dyn_grow : Int,
  dyn_bulk8 : Int,
  dyn_bulk1 : Int,
  flat_table_ops : Int,
  warnings : Array[String],
) -> String {
  let growth_permille = if input_bytes > 0 {
    output_bytes * 1000 / input_bytes
  } else {
    0
  }
  let w = StringBuilder()
  w.write_string("{\n")
  w.write_string("  \"schema_version\": \"report-v1\",\n")
  w.write_string("  \"spec\": \"LFS-1\",\n")
  w.write_string("  \"tool\": \"liwenfuel@0.2.0\",\n")
  w.write_string("  \"rule_id\": " + json_str(rule_id) + ",\n")
  w.write_string("  \"rule_sha256\": " + json_str(rule_sha256) + ",\n")
  w.write_string("  \"policy\": " + json_str(policy) + ",\n")
  w.write_string("  \"enforcement\": " + json_str(enforcement) + ",\n")
  w.write_string("  \"emit\": " + json_str(emit) + ",\n")
  w.write_string("  \"start_fuel\": " + start_fuel.to_string() + ",\n")
  w.write_string("  \"input\": {\n")
  w.write_string("    \"bytes\": " + input_bytes.to_string() + ",\n")
  w.write_string("    \"functions\": " + input_functions.to_string() + ",\n")
  w.write_string("    \"sha256\": " + json_str(input_sha256) + "\n")
  w.write_string("  },\n")
  w.write_string("  \"output\": {\n")
  w.write_string("    \"bytes\": " + output_bytes.to_string() + ",\n")
  w.write_string("    \"growth_permille\": " + growth_permille.to_string() + "\n")
  w.write_string("  },\n")
  w.write_string("  \"plan\": {\n")
  w.write_string("    \"charge_points\": " + charge_points.to_string() + ",\n")
  w.write_string("    \"max_segment_cost\": " + max_segment_cost.to_string() + ",\n")
  w.write_string("    \"max_overrun_fuel\": " + max_overrun_fuel.to_string() + ",\n")
  w.write_string("    \"dynamic_sites\": {\n")
  w.write_string("      \"grow\": " + dyn_grow.to_string() + ",\n")
  w.write_string("      \"bulk8\": " + dyn_bulk8.to_string() + ",\n")
  w.write_string("      \"bulk1\": " + dyn_bulk1.to_string() + "\n")
  w.write_string("    },\n")
  w.write_string("    \"flat_table_ops\": " + flat_table_ops.to_string() + "\n")
  w.write_string("  },\n")
  w.write_string("  \"warnings\": [")
  let mut first = true
  for x in warnings {
    if !first {
      w.write_string(", ")
    }
    w.write_string(json_str(x))
    first = false
  }
  w.write_string("]\n")
  w.write_string("}\n")
  w.to_string()
}

///|
/// 验证报告中的一条违规。缺少局部位置时序列化为 null。
pub fn violation_json(code : String, func : Int, offset : Int, message : String) -> String {
  let w = StringBuilder()
  w.write_string("    { \"code\": " + json_str(code))
  w.write_string(", \"func\": " + (if func < 0 { "null" } else { func.to_string() }))
  w.write_string(", \"offset\": " + (if offset < 0 { "null" } else { offset.to_string() }))
  w.write_string(", \"message\": " + json_str(message) + " }")
  w.to_string()
}

///|
/// 验证报告（DOC-07 §7.3 第二段）。
pub fn verify_report_json(
  ok : Bool,
  verification_level : String,
  violations : Array[String],
  functions_checked : Int,
  charge_points : Int,
  max_segment_cost : Int,
  erased_sha256 : String,
) -> String {
  let w = StringBuilder()
  w.write_string("{\n")
  w.write_string("  \"schema_version\": \"report-v1\",\n")
  w.write_string("  \"ok\": " + (if ok { "true" } else { "false" }) + ",\n")
  w.write_string("  \"verification_level\": " + json_str(verification_level) + ",\n")
  w.write_string("  \"erased_sha256\": " + json_str(erased_sha256) + ",\n")
  w.write_string("  \"violations\": [")
  if violations.length() > 0 {
    w.write_string("\n")
    let mut first = true
    for v in violations {
      if !first {
        w.write_string(",\n")
      }
      w.write_string(v)
      first = false
    }
    w.write_string("\n  ")
  }
  w.write_string("],\n")
  w.write_string("  \"stats\": {\n")
  w.write_string("    \"functions_checked\": " + functions_checked.to_string() + ",\n")
  w.write_string("    \"charge_points\": " + charge_points.to_string() + ",\n")
  w.write_string("    \"max_segment_cost\": " + max_segment_cost.to_string() + "\n")
  w.write_string("  }\n")
  w.write_string("}\n")
  w.to_string()
}

///|
/// `bound` 报告：有上界。
///
/// `import_call_cost` 单列，说明该上界中导入调用折算的部分（路线图 §3.5：
/// 导入函数按固定权重计费，Host 内部工作量不计入）。
pub fn bound_bounded_json(
  export_name : String,
  bound : Int64,
  import_call_cost : Int64,
) -> String {
  "{ \"schema_version\": \"report-v1\", \"export\": " + json_str(export_name) +
  ", \"result\": \"Bounded\", \"bound\": " +
  bound.to_string() + ", \"import_call_cost\": " + import_call_cost.to_string() +
  ", \"host_work\": \"excluded\" }\n"
}

///|
/// `bound` 报告：无上界。
///
/// 除原因外给出拒绝点（`func` + 模块绝对字节偏移 `offset`）与依赖链
/// （`chain`，形如 `0>3>7`），便于定位是哪个被调函数导致无界（路线图 §4.3）。
pub fn bound_unbounded_json(
  export_name : String,
  reason : String,
  func : Int,
  offset : Int,
  chain : Array[Int],
) -> String {
  let ch = StringBuilder()
  ch.write_string("[")
  let mut i = 0
  for c in chain {
    if i > 0 {
      ch.write_string(",")
    }
    ch.write_string(c.to_string())
    i = i + 1
  }
  ch.write_string("]")
  "{ \"schema_version\": \"report-v1\", \"export\": " + json_str(export_name) +
  ", \"result\": \"Unbounded\", \"reason\": " +
  json_str(reason) + ", \"func\": " + func.to_string() + ", \"offset\": " +
  offset.to_string() + ", \"chain\": " + ch.to_string() +
  ", \"host_work\": \"excluded\" }\n"
}
