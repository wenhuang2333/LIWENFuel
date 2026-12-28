///|
/// 成本站点的第二实现与独立比对（远期规划 §3.2 第三条）。
///
/// 第二实现不调用 `gc_cost_sites_v2`、`gc_site_for` 或 `gc_site_units`。
/// 它自行遍历解码后的函数体，用“上一条指令是否为字面 `i32.const`”重新
/// 判定长度来源，用自己的溢出检查求值，并用自己的规范文本计算摘要。
/// 指令解码仍是共享的 `decode_module_gc_v2`；本检查的对象是成本推导，
/// 不是 Wasm 解码。
///
/// 两份报告在状态、计数、总成本、逐站点字段与摘要上必须完全一致，
/// 否则比对给出差异并 fail-closed。

///|
pub const GC_COST_SITES_CHECK_SCHEMA_VERSION : String = "gc-cost-sites-check-v1"

///|
/// 一个字段差异。
pub(all) struct GcCostSiteMismatch {
  field : String
  expected : String
  actual : String
}

///|
/// 独立检查结果。
pub(all) struct GcCostSitesCheck {
  schema_version : String
  status : String
  module_sha256 : String
  expected_report_sha256 : String
  actual_report_sha256 : String
  expected_sites : Int32
  actual_sites : Int32
  mismatches : Array[GcCostSiteMismatch]
}

///|
/// 第二实现：从模块字节重建成本站点报告。
pub fn gc_cost_sites_second_v2(
  bytes : Bytes,
) -> GcCostSitesReport raise @wasm.LfError {
  let decoded = @wasm.decode_module_gc_v2(bytes)
  let sites : Array[GcCostSite] = []
  let mut resolved = 0
  let mut unresolved = 0
  let mut total : Int64 = 0L
  let mut body_counter = 0
  for body in decoded.codes {
    let mut previous_literal : Int32? = None
    for instr in body.instrs {
      if instr.opcode >= 0xFB00 {
        let sub = instr.opcode - 0xFB00
        let rule = second_rule(sub)
        let (units, reason) = second_units(rule, instr, previous_literal)
        let cost = second_cost(rule, units, reason)
        let final_reason = second_reason(cost, reason)
        let site = {
          body_index: body_counter,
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
        match cost {
          Some(value) =>
            if value > 9223372036854775807L - total {
              unresolved = unresolved + 1
            } else {
              resolved = resolved + 1
              total = total + value
            }
          None => unresolved = unresolved + 1
        }
        sites.push(site)
      }
      previous_literal = second_literal(instr)
    }
    body_counter = body_counter + 1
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
  let model = gc_cost_model_report_v2()
  let canonical = second_canonical(
    model.cost_model,
    model.model_sha256,
    module_sha,
    status,
    decoded.codes.length(),
    sites,
  )
  {
    schema_version: GC_COST_SITES_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V2_VERSION,
    cost_model: model.cost_model,
    cost_model_sha256: model.model_sha256,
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
/// 第二规则查找：在 `gc-cost-v2` 的 31 条规则（0x00–0x1E）中线性扫描。
fn second_rule(subopcode : Int32) -> GcCostRule {
  for rule in gc_cost_rules_v2() {
    if rule.subopcode == subopcode {
      return rule
    }
  }
  // 解码只产生 0x00–0x1E，目录外站点不应出现；返回零规则让成本为空。
  {
    subopcode,
    name: "unknown",
    source: GcCostSource::Static,
    base: 0,
    per_unit: 0,
    unit: "none",
    zero_length: "not-applicable",
    overflow: "not-applicable",
    trap_order: "precharge-then-trap",
    receipt_ready: false,
  }
}

///|
/// 第二单位判定：只看上一条指令的字面 i32。
fn second_units(
  rule : GcCostRule,
  instr : @wasm.Instr,
  previous_literal : Int32?,
) -> (Int64, String) {
  match rule.source {
    GcCostSource::Static => (0L, "static")
    GcCostSource::ImmediateCount =>
      match instr.imm {
        @wasm.Imm::Idx2(_, count) => (count.to_int64(), "immediate-count")
        _ => (0L, "operand-length-not-literal")
      }
    GcCostSource::OperandLength(_) =>
      match previous_literal {
        Some(value) =>
          if value < 0 {
            (0L, "negative-length")
          } else {
            (value.to_int64(), "literal-length")
          }
        None => (0L, "operand-length-not-literal")
      }
  }
}

///|
/// 第二求值：显式检查负数与 i64 溢出。
fn second_cost(rule : GcCostRule, units : Int64, reason : String) -> Int64? {
  if units < 0L {
    return None
  }
  if reason != "static" &&
    reason != "literal-length" &&
    reason != "immediate-count" {
    return None
  }
  let base = rule.base.to_int64()
  match rule.source {
    GcCostSource::Static => Some(base)
    GcCostSource::OperandLength(_) | GcCostSource::ImmediateCount => {
      let per = rule.per_unit.to_int64()
      if per > 0L && units > (9223372036854775807L - base) / per {
        return None
      }
      Some(base + per * units)
    }
  }
}

///|
/// 第二原因归类。
fn second_reason(cost : Int64?, reason : String) -> String {
  match cost {
    Some(_) => reason
    None =>
      if reason == "operand-length-not-literal" {
        "operand-length-not-literal"
      } else if reason == "literal-length" ||
        reason == "immediate-count" ||
        reason == "static" {
        "cost-overflow"
      } else {
        reason
      }
  }
}

///|
/// 第二字面值判定：本条指令是 `i32.const` 时给出其值（含负数）。
fn second_literal(instr : @wasm.Instr) -> Int32? {
  if instr.opcode == 0x41 {
    match instr.imm {
      @wasm.Imm::I32(value) => Some(value)
      _ => None
    }
  } else {
    None
  }
}

///|
/// 第二规范文本。必须与第一实现逐字节相同，否则摘要不同即判差异。
fn second_canonical(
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
    b.write_string("site|")
    b.write_string(site.body_index.to_string())
    b.write_string("|")
    b.write_string(site.offset.to_string())
    b.write_string("|")
    b.write_string(site.subopcode.to_string())
    b.write_string("|")
    b.write_string(site.name)
    b.write_string("|")
    b.write_string(site.source)
    b.write_string("|")
    b.write_string(site.operand)
    b.write_string("|")
    b.write_string(site.units.to_string())
    b.write_string("|")
    b.write_string(site.base.to_string())
    b.write_string("|")
    b.write_string(site.per_unit.to_string())
    b.write_string("|")
    match site.cost {
      Some(value) => b.write_string(value.to_string())
      None => b.write_string("-")
    }
    b.write_string("|")
    b.write_string(site.reason)
    b.write_string("\n")
  }
  b.to_string()
}

///|
/// 比对两份报告；任何字段不同都记录为差异。
pub fn gc_cost_sites_compare(
  expected : GcCostSitesReport,
  actual : GcCostSitesReport,
) -> GcCostSitesCheck {
  let mismatches : Array[GcCostSiteMismatch] = []
  gc_compare_text(
    mismatches,
    "module_sha256",
    expected.module_sha256,
    actual.module_sha256,
  )
  gc_compare_text(mismatches, "status", expected.status, actual.status)
  gc_compare_int(
    mismatches,
    "body_count",
    expected.body_count,
    actual.body_count,
  )
  gc_compare_int(
    mismatches,
    "gc_instruction_count",
    expected.gc_instruction_count,
    actual.gc_instruction_count,
  )
  gc_compare_int(
    mismatches,
    "resolved_sites",
    expected.resolved_sites,
    actual.resolved_sites,
  )
  gc_compare_int(
    mismatches,
    "unresolved_sites",
    expected.unresolved_sites,
    actual.unresolved_sites,
  )
  gc_compare_opt(
    mismatches,
    "total_cost",
    expected.total_cost,
    actual.total_cost,
  )
  gc_compare_text(
    mismatches,
    "report_sha256",
    expected.report_sha256,
    actual.report_sha256,
  )
  if expected.sites.length() != actual.sites.length() {
    mismatches.push({
      field: "sites.length",
      expected: expected.sites.length().to_string(),
      actual: actual.sites.length().to_string(),
    })
  } else {
    let mut i = 0
    for site in expected.sites {
      let other = actual.sites[i]
      let prefix = "sites[" + i.to_string() + "]"
      gc_compare_int(
        mismatches,
        prefix + ".body_index",
        site.body_index,
        other.body_index,
      )
      gc_compare_int(mismatches, prefix + ".offset", site.offset, other.offset)
      gc_compare_int(
        mismatches,
        prefix + ".subopcode",
        site.subopcode,
        other.subopcode,
      )
      gc_compare_text(mismatches, prefix + ".name", site.name, other.name)
      gc_compare_text(mismatches, prefix + ".source", site.source, other.source)
      gc_compare_text(
        mismatches,
        prefix + ".operand",
        site.operand,
        other.operand,
      )
      gc_compare_opt(
        mismatches,
        prefix + ".units",
        Some(site.units),
        Some(other.units),
      )
      gc_compare_int(mismatches, prefix + ".base", site.base, other.base)
      gc_compare_int(
        mismatches,
        prefix + ".per_unit",
        site.per_unit,
        other.per_unit,
      )
      gc_compare_opt(mismatches, prefix + ".cost", site.cost, other.cost)
      gc_compare_text(mismatches, prefix + ".reason", site.reason, other.reason)
      i = i + 1
    }
  }
  let status = if mismatches.length() == 0 { "verified" } else { "mismatch" }
  {
    schema_version: GC_COST_SITES_CHECK_SCHEMA_VERSION,
    status,
    module_sha256: expected.module_sha256,
    expected_report_sha256: expected.report_sha256,
    actual_report_sha256: actual.report_sha256,
    expected_sites: expected.sites.length(),
    actual_sites: actual.sites.length(),
    mismatches,
  }
}

///|
fn gc_compare_text(
  out : Array[GcCostSiteMismatch],
  field : String,
  expected : String,
  actual : String,
) -> Unit {
  if expected != actual {
    out.push({ field, expected, actual, })
  }
}

///|
fn gc_compare_int(
  out : Array[GcCostSiteMismatch],
  field : String,
  expected : Int32,
  actual : Int32,
) -> Unit {
  if expected != actual {
    out.push({
      field,
      expected: expected.to_string(),
      actual: actual.to_string(),
    })
  }
}

///|
fn gc_compare_opt(
  out : Array[GcCostSiteMismatch],
  field : String,
  expected : Int64?,
  actual : Int64?,
) -> Unit {
  match (expected, actual) {
    (Some(a), Some(b)) =>
      if a != b {
        out.push({ field, expected: a.to_string(), actual: b.to_string(), })
      }
    (None, None) => ()
    (Some(a), None) =>
      out.push({ field, expected: a.to_string(), actual: "-", })
    (None, Some(b)) =>
      out.push({ field, expected: "-", actual: b.to_string(), })
  }
}

///|
/// 报告的 JSON 文本。
pub fn GcCostSitesCheck::to_json(self : GcCostSitesCheck) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": \"" +
    @cert.json_escape(self.schema_version) +
    "\",\n",
  )
  b.write_string("  \"status\": \"" + @cert.json_escape(self.status) + "\",\n")
  b.write_string(
    "  \"module_sha256\": \"" + @cert.json_escape(self.module_sha256) + "\",\n",
  )
  b.write_string(
    "  \"expected_report_sha256\": \"" +
    @cert.json_escape(self.expected_report_sha256) +
    "\",\n",
  )
  b.write_string(
    "  \"actual_report_sha256\": \"" +
    @cert.json_escape(self.actual_report_sha256) +
    "\",\n",
  )
  b.write_string(
    "  \"expected_sites\": " + self.expected_sites.to_string() + ",\n",
  )
  b.write_string("  \"actual_sites\": " + self.actual_sites.to_string() + ",\n")
  b.write_string("  \"mismatches\": [")
  let mut i = 0
  for item in self.mismatches {
    if i > 0 {
      b.write_string(",")
    }
    b.write_string(
      "\n    { \"field\": \"" + @cert.json_escape(item.field) + "\", ",
    )
    b.write_string(
      "\"expected\": \"" + @cert.json_escape(item.expected) + "\", ",
    )
    b.write_string("\"actual\": \"" + @cert.json_escape(item.actual) + "\" }")
    i = i + 1
  }
  if self.mismatches.length() > 0 {
    b.write_string("\n  ")
  }
  b.write_string("]\n")
  b.write_string("}")
  b.to_string()
}
