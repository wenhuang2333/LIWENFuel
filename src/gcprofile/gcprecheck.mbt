///|
/// 预扣计划的第二实现与独立比对（远期规划 §3.2 第三条）。
///
/// 第二实现不调用 `gc_precharge_plan_v2`：它从独立重建的成本站点
/// （`gc_cost_sites_second_v2`）出发，自行判定检查点、单位、规则口径与
/// 总额，并自行序列化规范文本。两份计划必须在状态、计数、总额、摘要与
/// 每个站点字段上一致，否则返回 `mismatch`。

///|
pub const GC_PRECHARGE_CHECK_SCHEMA_VERSION : String = "gc-precharge-check-v1"

///|
/// 一处计划差异。
pub(all) struct GcPrechargeMismatch {
  field : String
  expected : String
  actual : String
}

///|
/// 预扣计划复核报告。
pub(all) struct GcPrechargeCheck {
  schema_version : String
  status : String
  module_sha256 : String
  expected_plan_sha256 : String
  actual_plan_sha256 : String
  expected_sites : Int32
  actual_sites : Int32
  mismatches : Array[GcPrechargeMismatch]
}

///|
/// 第二实现：从独立站点推导重建预扣计划。
pub fn gc_precharge_plan_second_v2(
  bytes : Bytes,
) -> GcPrechargePlan raise @wasm.LfError {
  let sites_report = gc_cost_sites_second_v2(bytes)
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
    let checkpoint = match site.cost {
      Some(_) => "precharge"
      None => "runtime-precharge"
    }
    let is_precharge = checkpoint == "precharge"
    match site.cost {
      Some(value) => {
        if value > 9223372036854775807L - total {
          raise @wasm.LfError::LimitExceeded("GC precharge total overflow")
        }
        precharge = precharge + 1
        total = total + value
      }
      None => runtime = runtime + 1
    }
    sites.push({
      body_index: site.body_index,
      offset: site.offset,
      subopcode: site.subopcode,
      name: site.name,
      checkpoint,
      source: site.source,
      operand: site.operand,
      base: site.base,
      per_unit: site.per_unit,
      unit: rule.unit,
      units: if !is_precharge {
        None
      } else if site.reason == "static" {
        None
      } else {
        Some(site.units)
      },
      cost: site.cost,
      runtime_operand: if is_precharge {
        None
      } else {
        Some(site.operand)
      },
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
  let canonical = pc_second_canonical(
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
/// 第二实现自己的规范文本。
fn pc_second_canonical(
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
  b.write_string("precharge_total=" + pc_opt_text(precharge_total) + "\n")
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
      pc_opt_text(site.units) +
      "|" +
      pc_opt_text(site.cost) +
      "|" +
      pc_opt_string(site.runtime_operand) +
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
fn pc_opt_text(value : Int64?) -> String {
  match value {
    Some(number) => number.to_string()
    None => "-"
  }
}

///|
fn pc_opt_string(value : String?) -> String {
  match value {
    Some(text) => text
    None => "-"
  }
}

///|
fn pc_compare_text(
  mismatches : Array[GcPrechargeMismatch],
  field : String,
  expected : String,
  actual : String,
) -> Unit {
  if expected != actual {
    mismatches.push({ field, expected, actual, })
  }
}

///|
fn pc_compare_int(
  mismatches : Array[GcPrechargeMismatch],
  field : String,
  expected : Int32,
  actual : Int32,
) -> Unit {
  if expected != actual {
    mismatches.push({
      field,
      expected: expected.to_string(),
      actual: actual.to_string(),
    })
  }
}

///|
fn pc_compare_opt(
  mismatches : Array[GcPrechargeMismatch],
  field : String,
  expected : Int64?,
  actual : Int64?,
) -> Unit {
  if expected != actual {
    mismatches.push({
      field,
      expected: pc_opt_text(expected),
      actual: pc_opt_text(actual),
    })
  }
}

///|
/// 比对两份预扣计划；任何字段不同都记录为差异。
pub fn gc_precharge_compare(
  expected : GcPrechargePlan,
  actual : GcPrechargePlan,
) -> GcPrechargeCheck {
  let mismatches : Array[GcPrechargeMismatch] = []
  pc_compare_text(
    mismatches,
    "module_sha256",
    expected.module_sha256,
    actual.module_sha256,
  )
  pc_compare_text(mismatches, "status", expected.status, actual.status)
  pc_compare_int(
    mismatches,
    "body_count",
    expected.body_count,
    actual.body_count,
  )
  pc_compare_int(
    mismatches,
    "instruction_count",
    expected.instruction_count,
    actual.instruction_count,
  )
  pc_compare_int(
    mismatches,
    "precharge_sites",
    expected.precharge_sites,
    actual.precharge_sites,
  )
  pc_compare_int(
    mismatches,
    "runtime_sites",
    expected.runtime_sites,
    actual.runtime_sites,
  )
  pc_compare_opt(
    mismatches,
    "precharge_total",
    expected.precharge_total,
    actual.precharge_total,
  )
  pc_compare_text(
    mismatches,
    "plan_sha256",
    expected.plan_sha256,
    actual.plan_sha256,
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
      pc_compare_int(
        mismatches,
        prefix + ".body_index",
        site.body_index,
        other.body_index,
      )
      pc_compare_int(mismatches, prefix + ".offset", site.offset, other.offset)
      pc_compare_int(
        mismatches,
        prefix + ".subopcode",
        site.subopcode,
        other.subopcode,
      )
      pc_compare_text(mismatches, prefix + ".name", site.name, other.name)
      pc_compare_text(
        mismatches,
        prefix + ".checkpoint",
        site.checkpoint,
        other.checkpoint,
      )
      pc_compare_text(mismatches, prefix + ".source", site.source, other.source)
      pc_compare_text(
        mismatches,
        prefix + ".operand",
        site.operand,
        other.operand,
      )
      pc_compare_int(mismatches, prefix + ".base", site.base, other.base)
      pc_compare_int(
        mismatches,
        prefix + ".per_unit",
        site.per_unit,
        other.per_unit,
      )
      pc_compare_text(mismatches, prefix + ".unit", site.unit, other.unit)
      pc_compare_opt(mismatches, prefix + ".units", site.units, other.units)
      pc_compare_opt(mismatches, prefix + ".cost", site.cost, other.cost)
      let left = pc_opt_string(site.runtime_operand)
      let right = pc_opt_string(other.runtime_operand)
      pc_compare_text(mismatches, prefix + ".runtime_operand", left, right)
      pc_compare_text(
        mismatches,
        prefix + ".zero_length",
        site.zero_length,
        other.zero_length,
      )
      pc_compare_text(
        mismatches,
        prefix + ".overflow",
        site.overflow,
        other.overflow,
      )
      pc_compare_text(
        mismatches,
        prefix + ".trap_order",
        site.trap_order,
        other.trap_order,
      )
      pc_compare_text(mismatches, prefix + ".reason", site.reason, other.reason)
      i = i + 1
    }
  }
  let status = if mismatches.length() == 0 { "verified" } else { "mismatch" }
  {
    schema_version: GC_PRECHARGE_CHECK_SCHEMA_VERSION,
    status,
    module_sha256: expected.module_sha256,
    expected_plan_sha256: expected.plan_sha256,
    actual_plan_sha256: actual.plan_sha256,
    expected_sites: expected.sites.length(),
    actual_sites: actual.sites.length(),
    mismatches,
  }
}

///|
/// 复核报告的 JSON 文本。
pub fn GcPrechargeCheck::to_json(self : GcPrechargeCheck) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"" + self.schema_version + "\",\n")
  b.write_string("  \"status\": \"" + self.status + "\",\n")
  b.write_string("  \"module_sha256\": \"" + self.module_sha256 + "\",\n")
  b.write_string(
    "  \"expected_plan_sha256\": \"" + self.expected_plan_sha256 + "\",\n",
  )
  b.write_string(
    "  \"actual_plan_sha256\": \"" + self.actual_plan_sha256 + "\",\n",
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
      "\n    { \"field\": \"" +
      item.field +
      "\", \"expected\": \"" +
      item.expected +
      "\", \"actual\": \"" +
      item.actual +
      "\" }",
    )
    i = i + 1
  }
  if self.mismatches.length() > 0 {
    b.write_string("\n  ")
  }
  b.write_string("]\n}")
  b.to_string()
}
