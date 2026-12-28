///|
/// GC 成本规则的独立复查（远期规划 §3.2 第二、三条）。
///
/// 本文件是 `gccost.mbt` 之外的第二份成本规则表：31 条规则的子操作码、
/// 助记符、成本来源、基价、单位与口径逐项重新登记，不调用第一实现的
/// `gc_cost_rules()` / `gc_cost_model_canonical()`。`gc-check-cost` 用它
/// 重建规范文本与摘要，并逐字段核对一份 `gc-cost-model-v1` 报告；差异
/// 即 fail-closed，不把“第一实现自洽”当成已验证。
///
/// 成本数值仍是评估值（`gc-cost-v0`、`receipt_ready=false`）。本检查只
/// 验证两份规则表一致和报告绑定，不校准数值，也不签发收据。

///|
pub const GC_COST_RECHECK_SCHEMA_VERSION : String = "gc-cost-recheck-v1"

///|
pub const GC_COST_MODEL_MAX_BYTES : Int32 = 1048576

///|
pub const GC_COST_MODEL_MAX_RULES : Int32 = 64

///|
/// 第二实现的静态规则构造器。字段口径与 `gccost.mbt` 相同，但由本文件
/// 独立填写，不复用第一实现的构造器。
fn gcc2_static_rule(
  subopcode : Int32,
  name : String,
  cost : Int32,
) -> GcCostRule {
  {
    subopcode,
    name,
    source: GcCostSource::Static,
    base: cost,
    per_unit: 0,
    unit: "none",
    zero_length: "not-applicable",
    overflow: "not-applicable",
    trap_order: "precharge-then-trap",
    receipt_ready: false,
  }
}

///|
/// 第二实现的动态规则构造器。
fn gcc2_dynamic_rule(
  subopcode : Int32,
  name : String,
  operand : String,
  base : Int32,
  per_unit : Int32,
) -> GcCostRule {
  {
    subopcode,
    name,
    source: GcCostSource::OperandLength(operand),
    base,
    per_unit,
    unit: "element",
    zero_length: "charge-base",
    overflow: "checked-i64",
    trap_order: "precharge-then-trap",
    receipt_ready: false,
  }
}

///|
/// 第二实现的立即数计数规则构造器；操作数文本固定为 `-`。
fn gcc2_immediate_rule(
  subopcode : Int32,
  name : String,
  base : Int32,
  per_unit : Int32,
) -> GcCostRule {
  {
    subopcode,
    name,
    source: GcCostSource::ImmediateCount,
    base,
    per_unit,
    unit: "element",
    zero_length: "charge-base",
    overflow: "checked-i64",
    trap_order: "precharge-then-trap",
    receipt_ready: false,
  }
}

///|
/// 第二实现登记的 31 条 GC 成本规则。
pub fn gc2_cost_rules() -> Array[GcCostRule] {
  [
    gcc2_static_rule(0x00, "struct.new", 3),
    gcc2_static_rule(0x01, "struct.new_default", 3),
    gcc2_static_rule(0x02, "struct.get", 1),
    gcc2_static_rule(0x03, "struct.get_s", 1),
    gcc2_static_rule(0x04, "struct.get_u", 1),
    gcc2_static_rule(0x05, "struct.set", 1),
    gcc2_dynamic_rule(0x06, "array.new", "length", 3, 1),
    gcc2_dynamic_rule(0x07, "array.new_default", "length", 3, 1),
    gcc2_immediate_rule(0x08, "array.new_fixed", 3, 1),
    gcc2_dynamic_rule(0x09, "array.new_data", "length", 3, 1),
    gcc2_dynamic_rule(0x0A, "array.new_elem", "length", 3, 1),
    gcc2_static_rule(0x0B, "array.get", 1),
    gcc2_static_rule(0x0C, "array.get_s", 1),
    gcc2_static_rule(0x0D, "array.get_u", 1),
    gcc2_static_rule(0x0E, "array.set", 1),
    gcc2_static_rule(0x0F, "array.len", 1),
    gcc2_dynamic_rule(0x10, "array.fill", "count", 3, 1),
    gcc2_dynamic_rule(0x11, "array.copy", "length", 3, 1),
    gcc2_dynamic_rule(0x12, "array.init_data", "length", 3, 1),
    gcc2_dynamic_rule(0x13, "array.init_elem", "length", 3, 1),
    gcc2_static_rule(0x14, "ref.test", 2),
    gcc2_static_rule(0x15, "ref.test null", 2),
    gcc2_static_rule(0x16, "ref.cast", 2),
    gcc2_static_rule(0x17, "ref.cast null", 2),
    gcc2_static_rule(0x18, "br_on_cast", 2),
    gcc2_static_rule(0x19, "br_on_cast_fail", 2),
    gcc2_static_rule(0x1A, "any.convert_extern", 1),
    gcc2_static_rule(0x1B, "extern.convert_any", 1),
    gcc2_static_rule(0x1C, "ref.i31", 1),
    gcc2_static_rule(0x1D, "i31.get_s", 1),
    gcc2_static_rule(0x1E, "i31.get_u", 1),
  ]
}

///|
/// 第二实现为 `gc-restricted-1` 独立登记的 4 条静态规则。
pub fn gc2_cost_rules_v1() -> Array[GcCostRule] {
  [
    gcc2_static_rule(0x14, "ref.test", 2),
    gcc2_static_rule(0x15, "ref.test null", 2),
    gcc2_static_rule(0x16, "ref.cast", 2),
    gcc2_static_rule(0x17, "ref.cast null", 2),
  ]
}

///|
fn gcc2_profile_rules(profile_version : String) -> Array[GcCostRule]? {
  if profile_version == GC_PROFILE_VERSION {
    Some(gc2_cost_rules())
  } else if profile_version == GC_PROFILE_V1_VERSION {
    Some(gc2_cost_rules_v1())
  } else {
    None
  }
}

///|
fn gcc2_model_header(profile_version : String) -> (String, String)? {
  if profile_version == GC_PROFILE_VERSION {
    Some((GC_COST_MODEL_ID, GC_COST_MODEL_STATUS))
  } else if profile_version == GC_PROFILE_V1_VERSION {
    Some((GC_COST_V1_MODEL_ID, GC_COST_V1_MODEL_STATUS))
  } else {
    None
  }
}

///|
fn gcc2_ledgers() -> Array[String] {
  ["allocation-failure", "cast-failure", "budget-exhaustion"]
}

///|
fn gcc2_host_recorded() -> Array[String] {
  ["collector-pause", "heap-peak"]
}

///|
fn gcc2_ready_count(rules : Array[GcCostRule]) -> Int32 {
  let mut count = 0
  for rule in rules {
    if rule.receipt_ready {
      count = count + 1
    }
  }
  count
}

///|
fn gcc2_ready_text(rule : GcCostRule) -> String {
  if rule.receipt_ready {
    "true"
  } else {
    "false"
  }
}

///|
/// 第二实现的规范文本构造器。格式与 `gc-cost-model-v1` 的规范文本相同，
/// 但逐行由本文件独立拼装；`ready` 由规则自身的 `receipt_ready` 计数。
fn gcc2_cost_canonical(
  schema_version : String,
  profile_version : String,
  cost_model : String,
  status : String,
  core_cost_model : String,
  total_instructions : Int32,
  rules : Array[GcCostRule],
  ledgers : Array[String],
  host_recorded : Array[String],
) -> String {
  let ready = gcc2_ready_count(rules)
  let b = StringBuilder()
  b.write_string(schema_version + "\n")
  b.write_string("profile_version=" + profile_version + "\n")
  b.write_string("cost_model=" + cost_model + "\n")
  b.write_string("status=" + status + "\n")
  b.write_string("core_cost_model=" + core_cost_model + "\n")
  b.write_string("total_instructions=" + total_instructions.to_string() + "\n")
  b.write_string("defined_rules=" + rules.length().to_string() + "\n")
  b.write_string("receipt_ready_rules=" + ready.to_string() + "\n")
  for rule in rules {
    b.write_string(
      "rule|" +
      rule.subopcode.to_string() +
      "|" +
      rule.name +
      "|" +
      rule.source.kind() +
      "|" +
      rule.source.operand() +
      "|" +
      rule.base.to_string() +
      "|" +
      rule.per_unit.to_string() +
      "|" +
      rule.unit +
      "|" +
      rule.zero_length +
      "|" +
      rule.overflow +
      "|" +
      rule.trap_order +
      "|" +
      gcc2_ready_text(rule) +
      "\n",
    )
  }
  for ledger in ledgers {
    b.write_string("ledger|" + ledger + "\n")
  }
  for item in host_recorded {
    b.write_string("host|" + item + "\n")
  }
  b.to_string()
}

///|
/// 第二实现自己的默认模型摘要；用于报告里的 `actual_model_sha256`。
pub fn gc2_cost_model_sha256() -> String {
  match gc2_cost_model_sha256_for(GC_PROFILE_VERSION) {
    Some(value) => value
    None => ""
  }
}

///|
/// 第二实现按 Profile 重算的模型摘要；未知 Profile 返回 `None`。
pub fn gc2_cost_model_sha256_for(profile_version : String) -> String? {
  let rules = match gcc2_profile_rules(profile_version) {
    Some(value) => value
    None => return None
  }
  let header = match gcc2_model_header(profile_version) {
    Some(value) => value
    None => return None
  }
  let (model, status) = header
  let canonical = gcc2_cost_canonical(
    "gc-cost-model-v1",
    profile_version,
    model,
    status,
    "cost-v1",
    gc2_cost_rules().length(),
    rules,
    gcc2_ledgers(),
    gcc2_host_recorded(),
  )
  Some(@cert.sha256_hex(@utf8.encode(canonical)))
}

///|
/// 一条成本模型差异。`index` 对规则差异是规则序号，对报告级差异是 -1。
pub(all) struct GcCostMismatch {
  index : Int32
  field : String
  expected : String
  actual : String
}

///|
/// `gc-check-cost` 的报告。
pub(all) struct GcCostCheckReport {
  schema_version : String
  profile_version : String
  cost_model : String
  status : String
  expected_model_sha256 : String
  actual_model_sha256 : String
  expected_rules : Int32
  actual_rules : Int32
  expected_receipt_ready_rules : Int32
  actual_receipt_ready_rules : Int32
  mismatches : Array[GcCostMismatch]
  recheck_sha256 : String
}

///|
/// 复查报告的规范文本；摘要由它计算。
pub fn GcCostCheckReport::canonical(self : GcCostCheckReport) -> String {
  let b = StringBuilder()
  b.write_string(self.schema_version + "\n")
  b.write_string("profile_version=" + self.profile_version + "\n")
  b.write_string("cost_model=" + self.cost_model + "\n")
  b.write_string("status=" + self.status + "\n")
  b.write_string("expected_model_sha256=" + self.expected_model_sha256 + "\n")
  b.write_string("actual_model_sha256=" + self.actual_model_sha256 + "\n")
  b.write_string("expected_rules=" + self.expected_rules.to_string() + "\n")
  b.write_string("actual_rules=" + self.actual_rules.to_string() + "\n")
  b.write_string(
    "expected_receipt_ready_rules=" +
    self.expected_receipt_ready_rules.to_string() +
    "\n",
  )
  b.write_string(
    "actual_receipt_ready_rules=" +
    self.actual_receipt_ready_rules.to_string() +
    "\n",
  )
  for item in self.mismatches {
    b.write_string(
      "mismatch|" +
      item.index.to_string() +
      "|" +
      item.field +
      "|" +
      item.expected +
      "|" +
      item.actual +
      "\n",
    )
  }
  b.to_string()
}

///|
/// 报告的规范 JSON。
pub fn GcCostCheckReport::to_json(self : GcCostCheckReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"cost_model\": " + json_q(self.cost_model) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string(
    "  \"expected_model_sha256\": " + json_q(self.expected_model_sha256) + ",\n",
  )
  b.write_string(
    "  \"actual_model_sha256\": " + json_q(self.actual_model_sha256) + ",\n",
  )
  b.write_string(
    "  \"expected_rules\": " + self.expected_rules.to_string() + ",\n",
  )
  b.write_string("  \"actual_rules\": " + self.actual_rules.to_string() + ",\n")
  b.write_string(
    "  \"expected_receipt_ready_rules\": " +
    self.expected_receipt_ready_rules.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"actual_receipt_ready_rules\": " +
    self.actual_receipt_ready_rules.to_string() +
    ",\n",
  )
  b.write_string("  \"mismatches\": [")
  let mut i = 0
  for item in self.mismatches {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    {")
    b.write_string(" \"index\": " + item.index.to_string())
    b.write_string(", \"field\": " + json_q(item.field))
    b.write_string(", \"expected\": " + json_q(item.expected))
    b.write_string(", \"actual\": " + json_q(item.actual) + " }")
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"recheck_sha256\": " + json_q(self.recheck_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}

///|
fn gcc2_cmp(
  out : Array[GcCostMismatch],
  index : Int32,
  field : String,
  expected : String,
  actual : String,
) -> Unit {
  if expected != actual {
    out.push({ index, field, expected, actual, })
  }
}

///|
fn gcc2_cmp_int(
  out : Array[GcCostMismatch],
  index : Int32,
  field : String,
  expected : Int32,
  actual : Int32,
) -> Unit {
  gcc2_cmp(out, index, field, expected.to_string(), actual.to_string())
}

///|
fn gcc2_min(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
/// 用第二实现核对一份成本模型报告。
///
/// 先按报告自身字段重建规范文本并重算 `model_sha256`，再逐项比较头部
/// 计数、账本与 31 条规则。报告字段可解释但与本实现不一致时返回
/// `mismatch`；不可解释的输入由 `parse_gc_cost_model` 拒绝。
pub fn gc_cost_check(model : GcCostModelReport) -> GcCostCheckReport {
  gc_cost_check_for(model, GC_PROFILE_VERSION)
}

///|
/// 用第二实现核对指定 Profile 的成本模型。
pub fn gc_cost_check_for(
  model : GcCostModelReport,
  profile_version : String,
) -> GcCostCheckReport {
  let rules = match gcc2_profile_rules(profile_version) {
    Some(value) => value
    None => gc2_cost_rules()
  }
  let (expected_model, expected_status) = match
    gcc2_model_header(profile_version) {
    Some(value) => value
    None => ("", "")
  }
  let ledgers = gcc2_ledgers()
  let host_recorded = gcc2_host_recorded()
  let ready = gcc2_ready_count(rules)
  let actual_sha = match gc2_cost_model_sha256_for(profile_version) {
    Some(value) => value
    None => ""
  }
  let declared_sha = @cert.sha256_hex(
    @utf8.encode(
      gcc2_cost_canonical(
        model.schema_version,
        model.profile_version,
        model.cost_model,
        model.status,
        model.core_cost_model,
        model.total_instructions,
        model.rules,
        model.ledgers,
        model.host_recorded,
      ),
    ),
  )
  let mismatches : Array[GcCostMismatch] = []
  gcc2_cmp(mismatches, -1, "model_sha256", model.model_sha256, declared_sha)
  gcc2_cmp(
    mismatches,
    -1,
    "profile_version",
    model.profile_version,
    profile_version,
  )
  gcc2_cmp(mismatches, -1, "cost_model", model.cost_model, expected_model)
  gcc2_cmp(mismatches, -1, "status", model.status, expected_status)
  gcc2_cmp(mismatches, -1, "core_cost_model", model.core_cost_model, "cost-v1")
  gcc2_cmp_int(
    mismatches,
    -1,
    "total_instructions",
    model.total_instructions,
    gc2_cost_rules().length(),
  )
  gcc2_cmp_int(
    mismatches,
    -1,
    "defined_rules",
    model.defined_rules,
    rules.length(),
  )
  gcc2_cmp_int(
    mismatches,
    -1,
    "receipt_ready_rules",
    model.receipt_ready_rules,
    ready,
  )
  gcc2_cmp_int(
    mismatches,
    -1,
    "ledgers.length",
    model.ledgers.length(),
    ledgers.length(),
  )
  let ledger_count = gcc2_min(model.ledgers.length(), ledgers.length())
  let mut li = 0
  while li < ledger_count {
    gcc2_cmp(
      mismatches,
      li,
      "ledgers[" + li.to_string() + "]",
      model.ledgers[li],
      ledgers[li],
    )
    li = li + 1
  }
  gcc2_cmp_int(
    mismatches,
    -1,
    "host_recorded.length",
    model.host_recorded.length(),
    host_recorded.length(),
  )
  let host_count = gcc2_min(
    model.host_recorded.length(),
    host_recorded.length(),
  )
  let mut hi = 0
  while hi < host_count {
    gcc2_cmp(
      mismatches,
      hi,
      "host_recorded[" + hi.to_string() + "]",
      model.host_recorded[hi],
      host_recorded[hi],
    )
    hi = hi + 1
  }
  gcc2_cmp_int(
    mismatches,
    -1,
    "rules.length",
    model.rules.length(),
    rules.length(),
  )
  let rule_count = gcc2_min(model.rules.length(), rules.length())
  let mut i = 0
  while i < rule_count {
    let expected = model.rules[i]
    let actual = rules[i]
    let prefix = "rules[" + i.to_string() + "]."
    gcc2_cmp_int(
      mismatches,
      i,
      prefix + "subopcode",
      expected.subopcode,
      actual.subopcode,
    )
    gcc2_cmp(mismatches, i, prefix + "name", expected.name, actual.name)
    gcc2_cmp(
      mismatches,
      i,
      prefix + "source",
      expected.source.kind(),
      actual.source.kind(),
    )
    gcc2_cmp(
      mismatches,
      i,
      prefix + "operand",
      expected.source.operand(),
      actual.source.operand(),
    )
    gcc2_cmp_int(mismatches, i, prefix + "base", expected.base, actual.base)
    gcc2_cmp_int(
      mismatches,
      i,
      prefix + "per_unit",
      expected.per_unit,
      actual.per_unit,
    )
    gcc2_cmp(mismatches, i, prefix + "unit", expected.unit, actual.unit)
    gcc2_cmp(
      mismatches,
      i,
      prefix + "zero_length",
      expected.zero_length,
      actual.zero_length,
    )
    gcc2_cmp(
      mismatches,
      i,
      prefix + "overflow",
      expected.overflow,
      actual.overflow,
    )
    gcc2_cmp(
      mismatches,
      i,
      prefix + "trap_order",
      expected.trap_order,
      actual.trap_order,
    )
    gcc2_cmp(
      mismatches,
      i,
      prefix + "receipt_ready",
      gcc2_ready_text(expected),
      gcc2_ready_text(actual),
    )
    i = i + 1
  }
  let status = if mismatches.length() == 0 { "verified" } else { "mismatch" }
  let report : GcCostCheckReport = {
    schema_version: GC_COST_RECHECK_SCHEMA_VERSION,
    profile_version,
    cost_model: expected_model,
    status,
    expected_model_sha256: model.model_sha256,
    actual_model_sha256: actual_sha,
    expected_rules: model.rules.length(),
    actual_rules: rules.length(),
    expected_receipt_ready_rules: model.receipt_ready_rules,
    actual_receipt_ready_rules: ready,
    mismatches,
    recheck_sha256: "",
  }
  let digest = @cert.sha256_hex(@utf8.encode(report.canonical()))
  { ..report, recheck_sha256: digest, }
}

///|
/// 严格读取一份 `gc-cost-model-v1` JSON。
///
/// 只校验字段集合与类型；声明值是否与第二实现一致由 `gc_cost_check`
/// 逐项比对。未知 `schema_version` 按不支持的格式拒绝，不按当前格式猜测。
pub fn parse_gc_cost_model(
  text : String,
) -> GcCostModelReport raise @wasm.LfError {
  if @utf8.encode(text).length() > GC_COST_MODEL_MAX_BYTES {
    raise @wasm.LfError::LimitExceeded(
      "GC cost model exceeds " + GC_COST_MODEL_MAX_BYTES.to_string() + " bytes",
    )
  }
  let value = try @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise @wasm.LfError::Malformed("GC cost model is not valid JSON", -1)
  } noraise {
    v => v
  }
  let top = match value {
    Object(fields) => fields
    _ =>
      raise @wasm.LfError::Malformed("GC cost model must be a JSON object", -1)
  }
  planr_require_keys(
    top,
    [
      "schema_version", "profile_version", "cost_model", "status", "core_cost_model",
      "total_instructions", "defined_rules", "receipt_ready_rules", "ledgers", "host_recorded",
      "rules", "model_sha256",
    ],
    "GC cost model",
  )
  let schema = planr_string(top, "schema_version", "GC cost model")
  if schema != "gc-cost-model-v1" {
    raise @wasm.LfError::Unsupported(
      "unsupported GC cost model schema: " + schema,
      -1,
    )
  }
  let items = match planr_field(top, "rules", "GC cost model") {
    Array(list) => list
    _ =>
      raise @wasm.LfError::Malformed("GC cost model.rules must be an array", -1)
  }
  if items.length() > GC_COST_MODEL_MAX_RULES {
    raise @wasm.LfError::LimitExceeded(
      "GC cost model has too many rules: " + items.length().to_string(),
    )
  }
  let rules : Array[GcCostRule] = []
  let mut i = 0
  for item in items {
    rules.push(costr_rule(item, i))
    i = i + 1
  }
  {
    schema_version: schema,
    profile_version: planr_string(top, "profile_version", "GC cost model"),
    cost_model: planr_string(top, "cost_model", "GC cost model"),
    status: planr_string(top, "status", "GC cost model"),
    core_cost_model: planr_string(top, "core_cost_model", "GC cost model"),
    total_instructions: planr_int(
      top, "total_instructions", "GC cost model", 2147483647.0,
    ),
    defined_rules: planr_int(
      top, "defined_rules", "GC cost model", 2147483647.0,
    ),
    receipt_ready_rules: planr_int(
      top, "receipt_ready_rules", "GC cost model", 2147483647.0,
    ),
    ledgers: costr_strings(top, "ledgers", "GC cost model"),
    host_recorded: costr_strings(top, "host_recorded", "GC cost model"),
    rules,
    model_sha256: planr_hex64(top, "model_sha256", "GC cost model"),
  }
}

///|
fn costr_rule(item : Json, index : Int32) -> GcCostRule raise @wasm.LfError {
  let what = "GC cost model.rules[" + index.to_string() + "]"
  let fields = match item {
    Object(inner) => inner
    _ => raise @wasm.LfError::Malformed(what + " is not an object", -1)
  }
  planr_require_keys(
    fields,
    [
      "subopcode", "name", "source", "operand", "base", "per_unit", "unit", "zero_length",
      "overflow", "trap_order", "receipt_ready",
    ],
    what,
  )
  let source_text = planr_string(fields, "source", what)
  let operand = planr_string(fields, "operand", what)
  let source = match source_text {
    "static" => GcCostSource::Static
    "operand-length" => GcCostSource::OperandLength(operand)
    "immediate-count" => GcCostSource::ImmediateCount
    _ =>
      raise @wasm.LfError::Malformed(
        what + ".source is unknown: " + source_text,
        -1,
      )
  }
  {
    subopcode: planr_int(fields, "subopcode", what, 30.0),
    name: planr_string(fields, "name", what),
    source,
    base: planr_int(fields, "base", what, 2147483647.0),
    per_unit: planr_int(fields, "per_unit", what, 2147483647.0),
    unit: planr_string(fields, "unit", what),
    zero_length: planr_string(fields, "zero_length", what),
    overflow: planr_string(fields, "overflow", what),
    trap_order: planr_string(fields, "trap_order", what),
    receipt_ready: planr_bool(fields, "receipt_ready", what),
  }
}

///|
fn costr_strings(
  fields : Map[String, Json],
  key : String,
  what : String,
) -> Array[String] raise @wasm.LfError {
  let items = match planr_field(fields, key, what) {
    Array(list) => list
    _ =>
      raise @wasm.LfError::Malformed(what + "." + key + " must be an array", -1)
  }
  let out : Array[String] = []
  for item in items {
    match item {
      String(value) =>
        if value.length() == 0 {
          raise @wasm.LfError::Malformed(
            what + "." + key + " contains an empty string",
            -1,
          )
        } else if value.length() > 256 {
          raise @wasm.LfError::LimitExceeded(
            what + "." + key + " contains an overlong string",
          )
        } else {
          planr_reject_control(value, what + "." + key)
          out.push(value)
        }
      _ =>
        raise @wasm.LfError::Malformed(
          what + "." + key + " must contain strings",
          -1,
        )
    }
  }
  out
}

///|
/// 读取一份已发布成本模型并交给第二实现复查。
pub fn gc_cost_report_check(
  text : String,
) -> GcCostCheckReport raise @wasm.LfError {
  gc_cost_report_check_for(text, GC_PROFILE_VERSION)
}

///|
/// 读取一份已发布成本模型并交给指定 Profile 的第二实现复查。
pub fn gc_cost_report_check_for(
  text : String,
  profile_version : String,
) -> GcCostCheckReport raise @wasm.LfError {
  gc_cost_check_for(parse_gc_cost_model(text), profile_version)
}
