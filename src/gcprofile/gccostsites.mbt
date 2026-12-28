///|
/// `gc-cost-sites`：把解码后的 GC 指令绑定到 `gc-cost-v2` 规则并求值。
///
/// 远期规划 §3.2 第二条要求为每类指令定义静态成本或动态成本来源，
/// 无法确定成本时继续拒绝。这里只做静态分析与推导：
///
/// - 静态规则直接取基价；
/// - `array.new_fixed` 的元素数来自立即数，解立即数即可求值；
/// - 其余数组批量规则的长度/计数是执行时栈顶操作数。若紧邻指令恰为
///   `i32.const n`，则长度静态可知并按公式求值；否则该站点标记为
///   `operand-length-not-literal`，整份报告不给出总成本。
///
/// 所有规则仍 `receipt_ready=false`：本命令不插桩、不计量、不签发收据。

///|
pub const GC_COST_SITES_SCHEMA_VERSION : String = "gc-cost-sites-v1"

///|
/// 一个 GC 指令站点的成本推导结果。
pub(all) struct GcCostSite {
  body_index : Int32
  offset : Int32
  subopcode : Int32
  name : String
  source : String
  operand : String
  units : Int64
  base : Int32
  per_unit : Int32
  cost : Int64?
  reason : String
}

///|
/// 成本站点报告。
pub(all) struct GcCostSitesReport {
  schema_version : String
  profile_version : String
  cost_model : String
  cost_model_sha256 : String
  module_sha256 : String
  status : String
  body_count : Int32
  gc_instruction_count : Int32
  resolved_sites : Int32
  unresolved_sites : Int32
  total_cost : Int64?
  sites : Array[GcCostSite]
  report_sha256 : String
}

///|
/// 在 `gc-cost-v2` 的规则中查找；目录外返回 `None`。
pub fn gc_cost_rule_v2(subopcode : Int32) -> GcCostRule? {
  for rule in gc_cost_rules_v2() {
    if rule.subopcode == subopcode {
      return Some(rule)
    }
  }
  None
}

///|
/// 解析 `gc-restricted-2` 模块并为其 GC 指令推导成本。
pub fn gc_cost_sites_v2(bytes : Bytes) -> GcCostSitesReport raise @wasm.LfError {
  let decoded = @wasm.decode_module_gc_v2(bytes)
  let report = gc_cost_model_report_v2()
  let sites : Array[GcCostSite] = []
  let mut resolved = 0
  let mut unresolved = 0
  let mut total : Int64 = 0L
  let mut body_index = 0
  for body in decoded.codes {
    let instrs = body.instrs
    let mut i = 0
    let mut prev : @wasm.Instr? = None
    while i < instrs.length() {
      let instr = instrs[i]
      if instr.opcode >= 0xFB00 {
        let site = gc_site_for(instr, prev, body_index)
        match site.cost {
          Some(value) => {
            resolved = resolved + 1
            if value > 9223372036854775807L - total {
              unresolved = unresolved + 1
            } else {
              total = total + value
            }
          }
          None => unresolved = unresolved + 1
        }
        sites.push(site)
      }
      prev = Some(instr)
      i = i + 1
    }
    body_index = body_index + 1
  }
  let status = if sites.length() == 0 {
    "no-gc-instructions"
  } else if unresolved > 0 {
    "cost-unresolved"
  } else {
    "cost-resolved"
  }
  let total_cost = if unresolved == 0 && sites.length() > 0 {
    Some(total)
  } else {
    None
  }
  let module_sha = @cert.sha256_hex(bytes)
  let canonical = gc_cost_sites_canonical(
    report.cost_model,
    report.model_sha256,
    module_sha,
    status,
    decoded.codes.length(),
    sites,
  )
  {
    schema_version: GC_COST_SITES_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: report.cost_model,
    cost_model_sha256: report.model_sha256,
    module_sha256: module_sha,
    status,
    body_count: decoded.codes.length(),
    gc_instruction_count: sites.length(),
    resolved_sites: resolved,
    unresolved_sites: unresolved,
    total_cost,
    sites,
    report_sha256: @cert.sha256_hex(@utf8.encode(canonical)),
  }
}

///|
/// 单站点推导：规则、单位与成本来源。
fn gc_site_for(
  instr : @wasm.Instr,
  prev : @wasm.Instr?,
  body_index : Int32,
) -> GcCostSite {
  let sub = instr.opcode - 0xFB00
  match gc_cost_rule_v2(sub) {
    None =>
      {
        body_index,
        offset: instr.offset,
        subopcode: sub,
        name: instr.name,
        source: "static",
        operand: "-",
        units: 0L,
        base: 0,
        per_unit: 0,
        cost: None,
        reason: "rule-absent",
      }
    Some(rule) => {
      let (units, reason) = gc_site_units(rule, instr, prev)
      let cost = if reason == "static" ||
        reason == "literal-length" ||
        reason == "immediate-count" {
        rule.cost_for(units)
      } else {
        None
      }
      let final_reason = match cost {
        Some(_) => reason
        None =>
          if reason == "negative-length" ||
            reason == "operand-length-not-literal" ||
            reason == "cost-overflow" {
            reason
          } else {
            "cost-overflow"
          }
      }
      {
        body_index,
        offset: instr.offset,
        subopcode: sub,
        name: instr.name,
        source: rule.source.kind(),
        operand: rule.source.operand(),
        units,
        base: rule.base,
        per_unit: rule.per_unit,
        cost,
        reason: final_reason,
      }
    }
  }
}

///|
/// 求一个站点的单位数；返回 `(units, reason)`。
///
/// `reason` 为 `static`、`immediate-count`、`literal-length`、
/// `operand-length-not-literal` 或 `negative-length`。
fn gc_site_units(
  rule : GcCostRule,
  instr : @wasm.Instr,
  prev : @wasm.Instr?,
) -> (Int64, String) {
  match rule.source {
    GcCostSource::Static => (0L, "static")
    GcCostSource::ImmediateCount =>
      match instr.imm {
        @wasm.Imm::Idx2(_, count) => (count.to_int64(), "immediate-count")
        _ => (0L, "operand-length-not-literal")
      }
    GcCostSource::OperandLength(_) =>
      match prev {
        Some(p) =>
          if p.opcode == 0x41 {
            match p.imm {
              @wasm.Imm::I32(value) =>
                if value < 0 {
                  (0L, "negative-length")
                } else {
                  (value.to_int64(), "literal-length")
                }
              _ => (0L, "operand-length-not-literal")
            }
          } else {
            (0L, "operand-length-not-literal")
          }
        None => (0L, "operand-length-not-literal")
      }
  }
}

///|
/// 报告的规范文本；摘要由它计算，测试从这里重算。
fn gc_cost_sites_canonical(
  cost_model : String,
  cost_model_sha256 : String,
  module_sha256 : String,
  status : String,
  body_count : Int32,
  sites : Array[GcCostSite],
) -> String {
  let b = StringBuilder()
  b.write_string(GC_COST_SITES_SCHEMA_VERSION + "\n")
  b.write_string("profile_version=" + GC_PROFILE_V2_VERSION + "\n")
  b.write_string("cost_model=" + cost_model + "\n")
  b.write_string("cost_model_sha256=" + cost_model_sha256 + "\n")
  b.write_string("module_sha256=" + module_sha256 + "\n")
  b.write_string("status=" + status + "\n")
  b.write_string("body_count=" + body_count.to_string() + "\n")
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
      site.source +
      "|" +
      site.operand +
      "|" +
      site.units.to_string() +
      "|" +
      site.base.to_string() +
      "|" +
      site.per_unit.to_string() +
      "|" +
      gc_cost_site_value_text(site.cost) +
      "|" +
      site.reason +
      "\n",
    )
  }
  b.to_string()
}

///|
/// 可选成本的打印文本：缺失时为 `-`。
fn gc_cost_site_value_text(cost : Int64?) -> String {
  match cost {
    Some(value) => value.to_string()
    None => "-"
  }
}

///|
/// 报告的 JSON 文本。
pub fn GcCostSitesReport::to_json(self : GcCostSitesReport) -> String {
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
    "  \"gc_instruction_count\": " +
    self.gc_instruction_count.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"resolved_sites\": " + self.resolved_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"unresolved_sites\": " + self.unresolved_sites.to_string() + ",\n",
  )
  b.write_string(
    "  \"total_cost\": " + gc_cost_site_total_text(self.total_cost) + ",\n",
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
    b.write_string("  \"source\": \"" + site.source + "\",")
    b.write_string("  \"operand\": \"" + site.operand + "\",")
    b.write_string("  \"units\": " + site.units.to_string() + ",")
    b.write_string("  \"base\": " + site.base.to_string() + ",")
    b.write_string("  \"per_unit\": " + site.per_unit.to_string() + ",")
    b.write_string("  \"cost\": " + gc_cost_site_json_text(site.cost) + ",")
    b.write_string("  \"reason\": \"" + site.reason + "\" }")
    i = i + 1
  }
  if self.sites.length() > 0 {
    b.write_string("\n  ")
  }
  b.write_string("],\n")
  b.write_string("  \"report_sha256\": \"" + self.report_sha256 + "\"\n")
  b.write_string("}")
  b.to_string()
}

///|
/// 站点成本的 JSON 值：缺失时为 `null`，否则为十进制整数。
fn gc_cost_site_json_text(cost : Int64?) -> String {
  match cost {
    Some(value) => value.to_string()
    None => "null"
  }
}

///|
/// 总成本 JSON 值：缺失时为 `null`，否则为十进制整数。
fn gc_cost_site_total_text(cost : Int64?) -> String {
  match cost {
    Some(value) => value.to_string()
    None => "null"
  }
}
