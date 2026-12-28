///|
/// GC 成本规则（远期规划 §3.2 第二、六条）。
///
/// 本文件为 31 条标准 GC 指令登记一份**评估中**的成本规则：每条规则给出
/// 静态基价或由操作数/立即数决定的动态公式、单位、零长度口径、溢出检查与
/// Trap 先后。模型使用独立身份 `gc-cost-v0`，不修改 `cost-v1` 的
/// `rule_sha256`，也不签发任何收据。
///
/// 所有规则的 `receipt_ready` 都是 `false`：在插桩、独立验证与擦除等价
/// 落地前，成本公式只能用于分析，不能用于计量或证明。`gc-admit` 仍然对
/// 任何 GC 构造返回 `LF-E002`。

///|
pub const GC_COST_MODEL_SCHEMA_VERSION : String = "gc-cost-model-v1"

///|
/// 独立于 Core `cost-v1` 的 GC 成本模型身份。
pub const GC_COST_MODEL_ID : String = "gc-cost-v0"

///|
pub const GC_COST_MODEL_STATUS : String = "evaluating"

///|
/// Phase C 分析成本身份：只登记 `gc-restricted-1` 放行的四条转换指令。
/// 与 `gc-cost-v0` 分开发布，前者 31 条评估规则的文本与摘要保持不变。
pub const GC_COST_V1_MODEL_ID : String = "gc-cost-v1"

///|
pub const GC_COST_V1_MODEL_STATUS : String = "defined-analysis"

///|
/// Phase B 解码阶段的成本身份：覆盖 `gc-restricted-2` 解码的全部指令，
/// 数值沿用候选量级；`receipt_ready` 仍为 `false`。
pub const GC_COST_V2_MODEL_ID : String = "gc-cost-v2"

///|
pub const GC_COST_V2_MODEL_STATUS : String = "defined-decode"

///|
/// 本模型继承的 Core 成本模型；GC 规则不进入它的摘要。
pub const GC_COST_CORE_MODEL : String = "cost-v1"

///|
/// 成本来源。静态规则只取 `base`；动态规则取 `base + per_unit × units`。
pub(all) enum GcCostSource {
  /// 成本由操作码决定，与操作数无关
  Static
  /// 成本由栈上长度/计数操作数决定
  OperandLength(String)
  /// 成本由立即数中的元素个数决定
  ImmediateCount
}

///|
/// 成本来源的稳定名称。
pub fn GcCostSource::kind(self : GcCostSource) -> String {
  match self {
    GcCostSource::Static => "static"
    GcCostSource::OperandLength(_) => "operand-length"
    GcCostSource::ImmediateCount => "immediate-count"
  }
}

///|
/// 动态规则使用的操作数名；静态与立即数规则为 `-`。
pub fn GcCostSource::operand(self : GcCostSource) -> String {
  match self {
    GcCostSource::Static => "-"
    GcCostSource::OperandLength(name) => name
    GcCostSource::ImmediateCount => "-"
  }
}

///|
/// 一条 GC 成本规则。
pub(all) struct GcCostRule {
  /// 0xFB 之后的子操作码
  subopcode : Int32
  /// 规范助记符，与 `@wasm.gc_opcode_table()` 一致
  name : String
  /// 成本来源
  source : GcCostSource
  /// 静态基价，或动态公式的固定部分
  base : Int32
  /// 每个计价单位的增量
  per_unit : Int32
  /// 计价单位：`none`、`element`、`field`
  unit : String
  /// 零长度口径：`charge-base` 或 `not-applicable`
  zero_length : String
  /// 乘法/加法的溢出口径：`checked-i64` 或 `not-applicable`
  overflow : String
  /// 预算扣减与 Trap 的先后：`precharge-then-trap`
  trap_order : String
  /// 是否可用于签发收据；在当前阶段全部为 `false`
  receipt_ready : Bool
}

///|
/// 按规则计算成本。`units` 是动态规则的操作数或立即数计数。
///
/// 静态规则返回 `base` 并忽略 `units`；动态规则在 `units < 0` 或
/// `base + per_unit × units` 超出 i64 时返回 `None`，由调用方 fail-closed。
pub fn GcCostRule::cost_for(self : GcCostRule, units : Int64) -> Int64? {
  if units < 0L {
    return None
  }
  let base = self.base.to_int64()
  match self.source {
    GcCostSource::Static => Some(base)
    GcCostSource::OperandLength(_) | GcCostSource::ImmediateCount => {
      let per = self.per_unit.to_int64()
      if per > 0L {
        if units > (9223372036854775807L - base) / per {
          return None
        }
      }
      Some(base + per * units)
    }
  }
}

///|
/// 构造一条静态规则。
fn gc_static_rule(subopcode : Int32, name : String, cost : Int32) -> GcCostRule {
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
/// 构造一条动态规则。
fn gc_dynamic_rule(
  subopcode : Int32,
  name : String,
  source : GcCostSource,
  base : Int32,
  per_unit : Int32,
) -> GcCostRule {
  {
    subopcode,
    name,
    source,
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
/// 全部 31 条 GC 指令的评估成本规则。
///
/// 静态项沿用 Core 成本类别的量级：字段读写与引用转换按 K1，类型测试/转换
/// 按 K2，分配与数组批量操作按固定基价加元素增量。数值是候选值，不是
/// 实测值；收据不可用，等待实验校准。
pub fn gc_cost_rules() -> Array[GcCostRule] {
  [
    gc_static_rule(0x00, "struct.new", 3),
    gc_static_rule(0x01, "struct.new_default", 3),
    gc_static_rule(0x02, "struct.get", 1),
    gc_static_rule(0x03, "struct.get_s", 1),
    gc_static_rule(0x04, "struct.get_u", 1),
    gc_static_rule(0x05, "struct.set", 1),
    gc_dynamic_rule(
      0x06,
      "array.new",
      GcCostSource::OperandLength("length"),
      3,
      1,
    ),
    gc_dynamic_rule(
      0x07,
      "array.new_default",
      GcCostSource::OperandLength("length"),
      3,
      1,
    ),
    gc_dynamic_rule(0x08, "array.new_fixed", GcCostSource::ImmediateCount, 3, 1),
    gc_dynamic_rule(
      0x09,
      "array.new_data",
      GcCostSource::OperandLength("length"),
      3,
      1,
    ),
    gc_dynamic_rule(
      0x0A,
      "array.new_elem",
      GcCostSource::OperandLength("length"),
      3,
      1,
    ),
    gc_static_rule(0x0B, "array.get", 1),
    gc_static_rule(0x0C, "array.get_s", 1),
    gc_static_rule(0x0D, "array.get_u", 1),
    gc_static_rule(0x0E, "array.set", 1),
    gc_static_rule(0x0F, "array.len", 1),
    gc_dynamic_rule(
      0x10,
      "array.fill",
      GcCostSource::OperandLength("count"),
      3,
      1,
    ),
    gc_dynamic_rule(
      0x11,
      "array.copy",
      GcCostSource::OperandLength("length"),
      3,
      1,
    ),
    gc_dynamic_rule(
      0x12,
      "array.init_data",
      GcCostSource::OperandLength("length"),
      3,
      1,
    ),
    gc_dynamic_rule(
      0x13,
      "array.init_elem",
      GcCostSource::OperandLength("length"),
      3,
      1,
    ),
    gc_static_rule(0x14, "ref.test", 2),
    gc_static_rule(0x15, "ref.test null", 2),
    gc_static_rule(0x16, "ref.cast", 2),
    gc_static_rule(0x17, "ref.cast null", 2),
    gc_static_rule(0x18, "br_on_cast", 2),
    gc_static_rule(0x19, "br_on_cast_fail", 2),
    gc_static_rule(0x1A, "any.convert_extern", 1),
    gc_static_rule(0x1B, "extern.convert_any", 1),
    gc_static_rule(0x1C, "ref.i31", 1),
    gc_static_rule(0x1D, "i31.get_s", 1),
    gc_static_rule(0x1E, "i31.get_u", 1),
  ]
}

///|
/// `gc-restricted-1` 的四条静态转换规则。数值沿用候选量级 K2，不因
/// 准入而升级为实测值；`receipt_ready` 仍为 `false`。
pub fn gc_cost_rules_v1() -> Array[GcCostRule] {
  [
    gc_static_rule(0x14, "ref.test", 2),
    gc_static_rule(0x15, "ref.test null", 2),
    gc_static_rule(0x16, "ref.cast", 2),
    gc_static_rule(0x17, "ref.cast null", 2),
  ]
}

///|
/// `gc-restricted-2` 解码范围（0x00–0x1E）的成本规则。
pub fn gc_cost_rules_v2() -> Array[GcCostRule] {
  gc_cost_rules()
}

///|
/// 按子操作码查找规则；目录外返回 `None`。
pub fn gc_cost_rule(subopcode : Int32) -> GcCostRule? {
  for rule in gc_cost_rules() {
    if rule.subopcode == subopcode {
      return Some(rule)
    }
  }
  None
}

///|
/// 按 Profile 查找规则；未知 Profile 返回 `None`。
pub fn gc_cost_rules_for_profile(
  profile_version : String,
) -> Array[GcCostRule]? {
  if profile_version == GC_PROFILE_VERSION {
    Some(gc_cost_rules())
  } else if profile_version == GC_PROFILE_V1_VERSION {
    Some(gc_cost_rules_v1())
  } else if profile_version == GC_PROFILE_V2_VERSION {
    Some(gc_cost_rules_v2())
  } else {
    None
  }
}

///|
/// 在 `gc-cost-v1` 的四条规则中查找；目录外返回 `None`。
pub fn gc_cost_rule_v1(subopcode : Int32) -> GcCostRule? {
  for rule in gc_cost_rules_v1() {
    if rule.subopcode == subopcode {
      return Some(rule)
    }
  }
  None
}

///|
/// 失败与耗尽的独立账本。分配失败、类型转换失败与预算耗尽分别记账，
/// 不从指令成本中推断余额。
pub fn gc_cost_ledgers() -> Array[String] {
  ["allocation-failure", "cast-failure", "budget-exhaustion"]
}

///|
/// 由宿主记录的观测项；不进入指令成本公式。
pub fn gc_cost_host_recorded() -> Array[String] {
  ["collector-pause", "heap-peak"]
}

///|
/// GC 成本模型报告。
pub(all) struct GcCostModelReport {
  schema_version : String
  profile_version : String
  cost_model : String
  status : String
  core_cost_model : String
  total_instructions : Int32
  defined_rules : Int32
  receipt_ready_rules : Int32
  ledgers : Array[String]
  host_recorded : Array[String]
  rules : Array[GcCostRule]
  model_sha256 : String
}

///|
/// 成本模型的规范文本；摘要由它计算，测试从这个入口重算。
pub fn gc_cost_model_canonical() -> String {
  gc_cost_canonical(
    GC_PROFILE_VERSION,
    GC_COST_MODEL_ID,
    GC_COST_MODEL_STATUS,
    gc_cost_rules(),
    gc_cost_ledgers(),
    gc_cost_host_recorded(),
    gc_cost_rules().length(),
    gc_cost_ready_count(gc_cost_rules()),
  )
}

///|
/// 生成 GC 成本模型报告并计算独立摘要。
pub fn gc_cost_model_report() -> GcCostModelReport {
  gc_cost_model_report_for(
    GC_PROFILE_VERSION,
    GC_COST_MODEL_ID,
    GC_COST_MODEL_STATUS,
    gc_cost_rules(),
    gc_cost_rules().length(),
  )
}

///|
/// 生成 `gc-restricted-1` 的分析成本模型报告。
pub fn gc_cost_model_report_v1() -> GcCostModelReport {
  gc_cost_model_report_for(
    GC_PROFILE_V1_VERSION,
    GC_COST_V1_MODEL_ID,
    GC_COST_V1_MODEL_STATUS,
    gc_cost_rules_v1(),
    gc_cost_rules().length(),
  )
}

///|
/// 生成 Phase B 解码阶段的成本模型报告。
pub fn gc_cost_model_report_v2() -> GcCostModelReport {
  gc_cost_model_report_for(
    GC_PROFILE_V2_VERSION,
    GC_COST_V2_MODEL_ID,
    GC_COST_V2_MODEL_STATUS,
    gc_cost_rules_v2(),
    gc_cost_rules().length(),
  )
}

///|
/// 按 Profile 生成成本模型；未知 Profile 返回 `None`。
pub fn gc_cost_model_report_for_profile(
  profile_version : String,
) -> GcCostModelReport? {
  if profile_version == GC_PROFILE_VERSION {
    Some(gc_cost_model_report())
  } else if profile_version == GC_PROFILE_V1_VERSION {
    Some(gc_cost_model_report_v1())
  } else if profile_version == GC_PROFILE_V2_VERSION {
    Some(gc_cost_model_report_v2())
  } else {
    None
  }
}

///|
fn gc_cost_ready_count(rules : Array[GcCostRule]) -> Int32 {
  let mut ready = 0
  for rule in rules {
    if rule.receipt_ready {
      ready = ready + 1
    }
  }
  ready
}

///|
fn gc_cost_model_report_for(
  profile_version : String,
  cost_model : String,
  status : String,
  rules : Array[GcCostRule],
  total_instructions : Int32,
) -> GcCostModelReport {
  let ledgers = gc_cost_ledgers()
  let host_recorded = gc_cost_host_recorded()
  let ready = gc_cost_ready_count(rules)
  let canonical = gc_cost_canonical(
    profile_version, cost_model, status, rules, ledgers, host_recorded, total_instructions,
    ready,
  )
  {
    schema_version: GC_COST_MODEL_SCHEMA_VERSION,
    profile_version,
    cost_model,
    status,
    core_cost_model: GC_COST_CORE_MODEL,
    total_instructions,
    defined_rules: rules.length(),
    receipt_ready_rules: ready,
    ledgers,
    host_recorded,
    rules,
    model_sha256: @cert.sha256_hex(@utf8.encode(canonical)),
  }
}

///|
fn gc_cost_canonical(
  profile_version : String,
  cost_model : String,
  status : String,
  rules : Array[GcCostRule],
  ledgers : Array[String],
  host_recorded : Array[String],
  total_instructions : Int32,
  ready : Int32,
) -> String {
  let b = StringBuilder()
  b.write_string(GC_COST_MODEL_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + profile_version + "\n")
  b.write_string("cost_model=" + cost_model + "\n")
  b.write_string("status=" + status + "\n")
  b.write_string("core_cost_model=" + GC_COST_CORE_MODEL + "\n")
  b.write_string("total_instructions=" + total_instructions.to_string() + "\n")
  b.write_string("defined_rules=" + rules.length().to_string() + "\n")
  b.write_string("receipt_ready_rules=" + ready.to_string() + "\n")
  for rule in rules {
    let ready_text = if rule.receipt_ready { "true" } else { "false" }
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
      ready_text +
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
/// 成本模型的规范 JSON。
pub fn GcCostModelReport::to_json(self : GcCostModelReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string(
    "  \"profile_version\": " + json_q(self.profile_version) + ",\n",
  )
  b.write_string("  \"cost_model\": " + json_q(self.cost_model) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string(
    "  \"core_cost_model\": " + json_q(self.core_cost_model) + ",\n",
  )
  b.write_string(
    "  \"total_instructions\": " + self.total_instructions.to_string() + ",\n",
  )
  b.write_string(
    "  \"defined_rules\": " + self.defined_rules.to_string() + ",\n",
  )
  b.write_string(
    "  \"receipt_ready_rules\": " + self.receipt_ready_rules.to_string() + ",\n",
  )
  b.write_string("  \"ledgers\": [")
  let mut i = 0
  for ledger in self.ledgers {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(ledger))
    i = i + 1
  }
  b.write_string("],\n")
  b.write_string("  \"host_recorded\": [")
  i = 0
  for item in self.host_recorded {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(item))
    i = i + 1
  }
  b.write_string("],\n")
  b.write_string("  \"rules\": [")
  i = 0
  for rule in self.rules {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    {")
    b.write_string(" \"subopcode\": " + rule.subopcode.to_string())
    b.write_string(", \"name\": " + json_q(rule.name))
    b.write_string(", \"source\": " + json_q(rule.source.kind()))
    b.write_string(", \"operand\": " + json_q(rule.source.operand()))
    b.write_string(", \"base\": " + rule.base.to_string())
    b.write_string(", \"per_unit\": " + rule.per_unit.to_string())
    b.write_string(", \"unit\": " + json_q(rule.unit))
    b.write_string(", \"zero_length\": " + json_q(rule.zero_length))
    b.write_string(", \"overflow\": " + json_q(rule.overflow))
    b.write_string(", \"trap_order\": " + json_q(rule.trap_order))
    let ready_text = if rule.receipt_ready { "true" } else { "false" }
    b.write_string(", \"receipt_ready\": " + ready_text + " }")
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"model_sha256\": " + json_q(self.model_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}
