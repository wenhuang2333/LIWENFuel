///|
/// GC 计量计划（远期规划 §3.2 第二、三条的静态层）。
///
/// 计划把 `gc-inventory` 观察到的每条 GC 指令与 `gc-cost-v0` 的规则绑定，
/// 标出计量点与检查点：静态规则和立即数计数规则可以在预扣费阶段结算，
/// 操作数长度规则必须留到运行期读取。报告不插桩、不执行、不签发收据；
/// `receipt_ready` 固定为 `false`，存在运行期站点时 `status` 为
/// `planned-incomplete`。
///
/// fail-closed：缺失成本规则、文件形如 `array.new_fixed` 却没有计数立即数、
/// 或静态预扣费汇总溢出 i64 时直接报错，不产生部分计划。

///|
pub const GC_METERING_PLAN_SCHEMA_VERSION : String = "gc-metering-plan-v1"

///|
/// 一个计量点。`checkpoint` 是 `precharge`（预扣）或 `runtime-charge`
/// （运行期读操作数后扣费）。
pub(all) struct GcMeteringSite {
  body_index : Int32
  offset : Int32
  subopcode : Int32
  name : String
  /// 成本来源：`static` / `operand-length` / `immediate-count`
  source : String
  /// `precharge` / `runtime-charge`
  checkpoint : String
  base : Int32
  per_unit : Int32
  unit : String
  /// 立即数规则的计数；其余为 `None`
  units : Int64?
  /// 静态可计算的成本；运行期规则为 `None`
  static_cost : Int64?
  /// 运行期规则的操作数名；其余为 `None`
  runtime_operand : String?
  /// 当前阶段固定为 `false`
  receipt_ready : Bool
}

///|
/// 一次 GC 计量计划报告。
pub(all) struct GcMeteringPlan {
  schema_version : String
  profile_version : String
  cost_model : String
  cost_model_sha256 : String
  module_sha256 : String
  status : String
  body_count : Int32
  instruction_count : Int32
  static_sites : Int32
  immediate_sites : Int32
  dynamic_sites : Int32
  static_precharge_total : Int64
  /// 是否所有站点都能静态结算
  static_complete : Bool
  /// 当前阶段固定为 `false`
  receipt_ready : Bool
  sites : Array[GcMeteringSite]
  plan_sha256 : String
}

///|
/// 构造默认 Profile 的 GC 计量计划。
pub fn gc_metering_plan(bytes : Bytes) -> GcMeteringPlan raise @wasm.LfError {
  gc_metering_plan_for(bytes, GC_PROFILE_VERSION)
}

///|
/// 构造 `gc-restricted-1` 的分析计量计划；Profile 外的指令直接拒绝，
/// 不产生部分站点。
pub fn gc_metering_plan_v1(bytes : Bytes) -> GcMeteringPlan raise @wasm.LfError {
  gc_metering_plan_for(bytes, GC_PROFILE_V1_VERSION)
}

///|
/// 按 Profile 构造 GC 计量计划，并绑定该 Profile 的成本身份。
pub fn gc_metering_plan_for(
  bytes : Bytes,
  profile_version : String,
) -> GcMeteringPlan raise @wasm.LfError {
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
  let module_sha = @cert.sha256_hex(bytes)
  let cost_model = match gc_cost_model_report_for_profile(profile_version) {
    Some(value) => value
    None =>
      raise @wasm.LfError::Unsupported(
        "no GC cost model for profile: " + profile_version,
        -1,
      )
  }
  let sites : Array[GcMeteringSite] = []
  let mut static_sites = 0
  let mut immediate_sites = 0
  let mut dynamic_sites = 0
  let mut total : Int64 = 0L
  for item in inventory.instructions {
    let rule = match cost_rule_from_model(cost_model.rules, item.subopcode) {
      Some(value) => value
      None =>
        raise @wasm.LfError::Unsupported(
          "GC instruction without a cost rule: " + item.name,
          item.offset,
        )
    }
    let (checkpoint, units, static_cost, runtime_operand) = match rule.source {
      GcCostSource::Static => {
        static_sites = static_sites + 1
        ("precharge", None, rule.cost_for(0L), None)
      }
      GcCostSource::ImmediateCount => {
        let count = immediate_count(item.immediates, item.offset)
        immediate_sites = immediate_sites + 1
        ("precharge", Some(count), rule.cost_for(count), None)
      }
      GcCostSource::OperandLength(operand) => {
        dynamic_sites = dynamic_sites + 1
        ("runtime-charge", None, None, Some(operand))
      }
    }
    match static_cost {
      Some(value) => {
        if value > 9223372036854775807L - total {
          raise @wasm.LfError::LimitExceeded("GC static precharge overflow")
        }
        total = total + value
      }
      None => ()
    }
    sites.push({
      body_index: item.body_index,
      offset: item.offset,
      subopcode: item.subopcode,
      name: item.name,
      source: rule.source.kind(),
      checkpoint,
      base: rule.base,
      per_unit: rule.per_unit,
      unit: rule.unit,
      units,
      static_cost,
      runtime_operand,
      receipt_ready: false,
    })
  }
  let status = if sites.length() == 0 {
    "no-gc-instructions"
  } else if dynamic_sites > 0 {
    "planned-incomplete"
  } else {
    "planned-static-complete"
  }
  let static_complete = dynamic_sites == 0
  let canonical = gc_metering_canonical(
    profile_version,
    cost_model.cost_model,
    module_sha,
    cost_model.model_sha256,
    status,
    inventory.body_count,
    static_sites,
    immediate_sites,
    dynamic_sites,
    total,
    static_complete,
    sites,
  )
  {
    schema_version: GC_METERING_PLAN_SCHEMA_VERSION,
    profile_version,
    cost_model: cost_model.cost_model,
    cost_model_sha256: cost_model.model_sha256,
    module_sha256: module_sha,
    status,
    body_count: inventory.body_count,
    instruction_count: sites.length(),
    static_sites,
    immediate_sites,
    dynamic_sites,
    static_precharge_total: total,
    static_complete,
    receipt_ready: false,
    sites,
    plan_sha256: @cert.sha256_hex(@utf8.encode(canonical)),
  }
}

///|
/// 在所选成本模型内查找子操作码对应的规则。
fn cost_rule_from_model(
  rules : Array[GcCostRule],
  subopcode : Int32,
) -> GcCostRule? {
  for rule in rules {
    if rule.subopcode == subopcode {
      return Some(rule)
    }
  }
  None
}

///|
/// 从 `array.new_fixed` 的立即数中取元素计数。
fn immediate_count(
  immediates : Array[@wasm.GcImmUse],
  offset : Int32,
) -> Int64 raise @wasm.LfError {
  for imm in immediates {
    if imm.kind == "u32" {
      match parse_units_decimal(imm.value) {
        Some(value) => return value
        None =>
          raise @wasm.LfError::Malformed(
            "GC immediate count is not a decimal u32", offset,
          )
      }
    }
  }
  raise @wasm.LfError::Malformed(
    "GC immediate-count instruction has no count immediate", offset,
  )
}

///|
/// 把清单中的十进制计数文本解析为非负 i64。
fn parse_units_decimal(text : String) -> Int64? {
  if text.length() == 0 {
    return None
  }
  let mut value : Int64 = 0L
  for i in 0..<text.length() {
    let c = text[i].to_int()
    if c < 0x30 || c > 0x39 {
      return None
    }
    let digit = (c - 0x30).to_int64()
    if value > (9223372036854775807L - digit) / 10L {
      return None
    }
    value = value * 10L + digit
  }
  Some(value)
}

///|
fn gc_metering_canonical(
  profile_version : String,
  cost_model : String,
  module_sha : String,
  cost_sha : String,
  status : String,
  body_count : Int32,
  static_sites : Int32,
  immediate_sites : Int32,
  dynamic_sites : Int32,
  total : Int64,
  static_complete : Bool,
  sites : Array[GcMeteringSite],
) -> String {
  let b = StringBuilder()
  b.write_string(GC_METERING_PLAN_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + profile_version + "\n")
  b.write_string("cost_model=" + cost_model + "\n")
  b.write_string("cost_model_sha256=" + cost_sha + "\n")
  b.write_string("module_sha256=" + module_sha + "\n")
  b.write_string("status=" + status + "\n")
  b.write_string("body_count=" + body_count.to_string() + "\n")
  b.write_string("instruction_count=" + sites.length().to_string() + "\n")
  b.write_string("static_sites=" + static_sites.to_string() + "\n")
  b.write_string("immediate_sites=" + immediate_sites.to_string() + "\n")
  b.write_string("dynamic_sites=" + dynamic_sites.to_string() + "\n")
  b.write_string("static_precharge_total=" + total.to_string() + "\n")
  let complete_text = if static_complete { "true" } else { "false" }
  b.write_string("static_complete=" + complete_text + "\n")
  b.write_string("receipt_ready=false\n")
  for site in sites {
    let units_text = match site.units {
      Some(value) => value.to_string()
      None => "-"
    }
    let cost_text = match site.static_cost {
      Some(value) => value.to_string()
      None => "-"
    }
    let operand_text = match site.runtime_operand {
      Some(value) => value
      None => "-"
    }
    let ready_text = if site.receipt_ready { "true" } else { "false" }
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
      site.source +
      "|" +
      site.checkpoint +
      "|" +
      site.base.to_string() +
      "|" +
      site.per_unit.to_string() +
      "|" +
      site.unit +
      "|" +
      units_text +
      "|" +
      cost_text +
      "|" +
      operand_text +
      "|" +
      ready_text +
      "\n",
    )
  }
  b.to_string()
}

///|
/// 计划的规范文本；摘要由它计算，测试从这个入口重算。
pub fn GcMeteringPlan::canonical(self : GcMeteringPlan) -> String {
  gc_metering_canonical(
    self.profile_version,
    self.cost_model,
    self.module_sha256,
    self.cost_model_sha256,
    self.status,
    self.body_count,
    self.static_sites,
    self.immediate_sites,
    self.dynamic_sites,
    self.static_precharge_total,
    self.static_complete,
    self.sites,
  )
}

///|
/// 计量计划的规范 JSON。
pub fn GcMeteringPlan::to_json(self : GcMeteringPlan) -> String {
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
  b.write_string("  \"module_sha256\": " + json_q(self.module_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string("  \"body_count\": " + self.body_count.to_string() + ",\n")
  b.write_string(
    "  \"instruction_count\": " + self.instruction_count.to_string() + ",\n",
  )
  b.write_string("  \"static_sites\": " + self.static_sites.to_string() + ",\n")
  b.write_string(
    "  \"immediate_sites\": " + self.immediate_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"dynamic_sites\": " + self.dynamic_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"static_precharge_total\": " +
    self.static_precharge_total.to_string() +
    ",\n",
  )
  let complete_text = if self.static_complete { "true" } else { "false" }
  b.write_string("  \"static_complete\": " + complete_text + ",\n")
  let receipt_text = if self.receipt_ready { "true" } else { "false" }
  b.write_string("  \"receipt_ready\": " + receipt_text + ",\n")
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
    b.write_string(", \"source\": " + json_q(site.source))
    b.write_string(", \"checkpoint\": " + json_q(site.checkpoint))
    b.write_string(", \"base\": " + site.base.to_string())
    b.write_string(", \"per_unit\": " + site.per_unit.to_string())
    b.write_string(", \"unit\": " + json_q(site.unit))
    b.write_string(", \"units\": " + int64_or_null(site.units))
    b.write_string(", \"static_cost\": " + int64_or_null(site.static_cost))
    b.write_string(
      ", \"runtime_operand\": " + string_or_null(site.runtime_operand),
    )
    let ready_text = if site.receipt_ready { "true" } else { "false" }
    b.write_string(", \"receipt_ready\": " + ready_text + " }")
    i = i + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"plan_sha256\": " + json_q(self.plan_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}

///|
fn int64_or_null(value : Int64?) -> String {
  match value {
    Some(value) => value.to_string()
    None => "null"
  }
}
