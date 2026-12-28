///|
/// 运行期预扣计划（远期规划 §3.2 第二条的预扣次序层）。
///
/// `gc-precharge-plan` 把 `gc-cost-v2` 的规则口径展开到每个 GC 站点：
/// 静态、立即数与字面长度站点在 `precharge` 检查点结算；长度不是紧邻
/// 字面量的数组族站点在 `runtime-precharge` 检查点读取栈顶长度、按
/// `base + per_unit × length` 做 `checked-i64` 求值，并按规则给出的
/// `zero_length` / `overflow` / `trap_order` 执行"先扣费后 Trap"。
///
/// 计划不插桩、不执行、不签发收据；存在 `runtime-precharge` 站点时
/// `precharge_total` 为 `None`、状态为 `precharge-deferred`。

///|
pub const GC_PRECHARGE_PLAN_SCHEMA_VERSION : String = "gc-precharge-plan-v1"

///|
/// 一个预扣站点。
pub(all) struct GcPrechargeSite {
  body_index : Int32
  offset : Int32
  subopcode : Int32
  name : String
  /// `precharge` 或 `runtime-precharge`
  checkpoint : String
  /// 规则成本来源：`static` / `operand-length` / `immediate-count`
  source : String
  /// 规则的操作数名；静态规则为 `-`
  operand : String
  base : Int32
  per_unit : Int32
  unit : String
  /// 静态可知的计数；`static` 与运行期站点为 `None`
  units : Int64?
  /// 预扣金额；运行期站点为 `None`
  cost : Int64?
  /// 运行期读取的操作数名；预扣站点为 `None`
  runtime_operand : String?
  /// 零长度口径：`charge-base` 或 `not-applicable`
  zero_length : String
  /// 求值溢出口径：`checked-i64` 或 `not-applicable`
  overflow : String
  /// 扣费与 Trap 的先后
  trap_order : String
  /// 站点判定原因（`static`、`literal-length`、`operand-length-not-literal` 等）
  reason : String
}

///|
/// 预扣计划报告。
pub(all) struct GcPrechargePlan {
  schema_version : String
  profile_version : String
  cost_model : String
  cost_model_sha256 : String
  module_sha256 : String
  status : String
  body_count : Int32
  instruction_count : Int32
  precharge_sites : Int32
  runtime_sites : Int32
  /// 全部站点可预扣时为其和；存在运行期站点时为 `None`
  precharge_total : Int64?
  sites : Array[GcPrechargeSite]
  plan_sha256 : String
}

///|
/// 构造 `gc-restricted-2` 的运行期预扣计划。
///
/// 无成本规则的指令直接拒绝：计划不能给未知指令编造检查点。
pub fn gc_precharge_plan_v2(
  bytes : Bytes,
) -> GcPrechargePlan raise @wasm.LfError {
  let sites_report = gc_cost_sites_v2(bytes)
  let sites : Array[GcPrechargeSite] = []
  let mut precharge = 0
  let mut runtime = 0
  let mut total : Int64 = 0L
  for site in sites_report.sites {
    let rule = match gc_cost_rule_v2(site.subopcode) {
      Some(value) => value
      None =>
        raise @wasm.LfError::Unsupported(
          "GC instruction without a cost rule: " + site.name,
          site.offset,
        )
    }
    let is_precharge = site.cost is Some(_)
    let units = if is_precharge {
      match site.reason {
        "static" => None
        _ => Some(site.units)
      }
    } else {
      None
    }
    let runtime_operand = if is_precharge { None } else { Some(site.operand) }
    match site.cost {
      Some(value) => {
        precharge = precharge + 1
        if value > 9223372036854775807L - total {
          raise @wasm.LfError::LimitExceeded("GC precharge total overflow")
        }
        total = total + value
      }
      None => runtime = runtime + 1
    }
    sites.push({
      body_index: site.body_index,
      offset: site.offset,
      subopcode: site.subopcode,
      name: site.name,
      checkpoint: if is_precharge {
        "precharge"
      } else {
        "runtime-precharge"
      },
      source: site.source,
      operand: site.operand,
      base: site.base,
      per_unit: site.per_unit,
      unit: rule.unit,
      units,
      cost: site.cost,
      runtime_operand,
      zero_length: rule.zero_length,
      overflow: rule.overflow,
      trap_order: rule.trap_order,
      reason: site.reason,
    })
  }
  let status = if sites.length() == 0 {
    "no-gc-instructions"
  } else if runtime > 0 {
    "precharge-deferred"
  } else {
    "precharge-complete"
  }
  let precharge_total = if runtime == 0 && sites.length() > 0 {
    Some(total)
  } else {
    None
  }
  let canonical = gc_precharge_canonical(
    sites_report.profile_version,
    sites_report.cost_model,
    sites_report.cost_model_sha256,
    sites_report.module_sha256,
    status,
    sites_report.body_count,
    sites.length(),
    precharge,
    runtime,
    precharge_total,
    sites,
  )
  {
    schema_version: GC_PRECHARGE_PLAN_SCHEMA_VERSION,
    profile_version: sites_report.profile_version,
    cost_model: sites_report.cost_model,
    cost_model_sha256: sites_report.cost_model_sha256,
    module_sha256: sites_report.module_sha256,
    status,
    body_count: sites_report.body_count,
    instruction_count: sites.length(),
    precharge_sites: precharge,
    runtime_sites: runtime,
    precharge_total,
    sites,
    plan_sha256: @cert.sha256_hex(@utf8.encode(canonical)),
  }
}

///|
/// 计划的规范文本；摘要由它计算，测试从这里重算。
fn gc_precharge_canonical(
  profile_version : String,
  cost_model : String,
  cost_model_sha256 : String,
  module_sha256 : String,
  status : String,
  body_count : Int32,
  instruction_count : Int32,
  precharge_sites : Int32,
  runtime_sites : Int32,
  precharge_total : Int64?,
  sites : Array[GcPrechargeSite],
) -> String {
  let b = StringBuilder()
  b.write_string(GC_PRECHARGE_PLAN_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + profile_version + "\n")
  b.write_string("cost_model=" + cost_model + "\n")
  b.write_string("cost_model_sha256=" + cost_model_sha256 + "\n")
  b.write_string("module_sha256=" + module_sha256 + "\n")
  b.write_string("status=" + status + "\n")
  b.write_string("body_count=" + body_count.to_string() + "\n")
  b.write_string("instruction_count=" + instruction_count.to_string() + "\n")
  b.write_string("precharge_sites=" + precharge_sites.to_string() + "\n")
  b.write_string("runtime_sites=" + runtime_sites.to_string() + "\n")
  b.write_string(
    "precharge_total=" + gc_precharge_opt_text(precharge_total) + "\n",
  )
  for site in sites {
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
      site.checkpoint +
      "|" +
      site.source +
      "|" +
      site.operand +
      "|" +
      site.base.to_string() +
      "|" +
      site.per_unit.to_string() +
      "|" +
      site.unit +
      "|" +
      gc_precharge_opt_text(site.units) +
      "|" +
      gc_precharge_opt_text(site.cost) +
      "|" +
      gc_precharge_opt_string(site.runtime_operand) +
      "|" +
      site.zero_length +
      "|" +
      site.overflow +
      "|" +
      site.trap_order +
      "|" +
      site.reason +
      "\n",
    )
  }
  b.to_string()
}

///|
/// 可选整数的规范文本：缺失时为 `-`。
fn gc_precharge_opt_text(value : Int64?) -> String {
  match value {
    Some(number) => number.to_string()
    None => "-"
  }
}

///|
/// 可选字符串的规范文本：缺失时为 `-`。
fn gc_precharge_opt_string(value : String?) -> String {
  match value {
    Some(text) => text
    None => "-"
  }
}

///|
/// JSON 值：缺失时为 `null`。
fn gc_precharge_json_text(value : Int64?) -> String {
  match value {
    Some(number) => number.to_string()
    None => "null"
  }
}

///|
/// JSON 值：缺失时为 `null`。
fn gc_precharge_json_string(value : String?) -> String {
  match value {
    Some(text) => "\"" + text + "\""
    None => "null"
  }
}

///|
/// 计划的 JSON 文本。
pub fn GcPrechargePlan::to_json(self : GcPrechargePlan) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"" + self.schema_version + "\",\n")
  b.write_string("  \"profile_version\": \"" + self.profile_version + "\",\n")
  b.write_string("  \"cost_model\": \"" + self.cost_model + "\",\n")
  b.write_string(
    "  \"cost_model_sha256\": \"" + self.cost_model_sha256 + "\",\n",
  )
  b.write_string("  \"module_sha256\": \"" + self.module_sha256 + "\",\n")
  b.write_string("  \"status\": \"" + self.status + "\",\n")
  b.write_string("  \"body_count\": " + self.body_count.to_string() + ",\n")
  b.write_string(
    "  \"instruction_count\": " + self.instruction_count.to_string() + ",\n",
  )
  b.write_string(
    "  \"precharge_sites\": " + self.precharge_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"runtime_sites\": " + self.runtime_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"precharge_total\": " +
    gc_precharge_json_text(self.precharge_total) +
    ",\n",
  )
  b.write_string("  \"sites\": [")
  let mut i = 0
  for site in self.sites {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string("\n    {")
    b.write_string("  \"body_index\": " + site.body_index.to_string() + ",")
    b.write_string("  \"offset\": " + site.offset.to_string() + ",")
    b.write_string("  \"subopcode\": " + site.subopcode.to_string() + ",")
    b.write_string("  \"name\": \"" + site.name + "\",")
    b.write_string("  \"checkpoint\": \"" + site.checkpoint + "\",")
    b.write_string("  \"source\": \"" + site.source + "\",")
    b.write_string("  \"operand\": \"" + site.operand + "\",")
    b.write_string("  \"base\": " + site.base.to_string() + ",")
    b.write_string("  \"per_unit\": " + site.per_unit.to_string() + ",")
    b.write_string("  \"unit\": \"" + site.unit + "\",")
    b.write_string("  \"units\": " + gc_precharge_json_text(site.units) + ",")
    b.write_string("  \"cost\": " + gc_precharge_json_text(site.cost) + ",")
    b.write_string(
      "  \"runtime_operand\": " +
      gc_precharge_json_string(site.runtime_operand) +
      ",",
    )
    b.write_string("  \"zero_length\": \"" + site.zero_length + "\",")
    b.write_string("  \"overflow\": \"" + site.overflow + "\",")
    b.write_string("  \"trap_order\": \"" + site.trap_order + "\",")
    b.write_string("  \"reason\": \"" + site.reason + "\" }")
    i = i + 1
  }
  if self.sites.length() > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"plan_sha256\": \"" + self.plan_sha256 + "\"\n")
  b.write_string("}")
  b.to_string()
}
