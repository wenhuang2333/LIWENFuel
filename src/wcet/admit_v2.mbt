///|
/// 多维执行前准入契约 `admit-v2`（Doc 05 §5.2）。
///
/// 在宿主启动任何 Wasm 引擎之前，用 `bound-v2` 静态报告、实际参数与三维
/// 预算做整数域裁决；任一维度超限立即以 `exit 20`（0 指令执行）拒收。

///|
/// 宿主三维预算。
pub(all) struct AdmitV2Budget {
  fuel : Int64
  depth : Int32
  mem_pages : Int64
}

///|
/// 准入报告。
pub(all) struct AdmitV2Report {
  schema_version : String
  decision : String
  exit_code : Int32
  export_name : String
  orig_sha256 : String
  args : Array[Int64]
  req_fuel : Int64
  budget_fuel : Int64
  req_depth : Int32
  budget_depth : Int32
  req_mem_pages : Int64
  budget_mem_pages : Int64
  violations : Array[String]
}

///|
/// `admit-v2` schema 版本。
pub const ADMIT_V2_SCHEMA : String = "admit-v2"

///|
/// `admit-v2` 放行退出码。
pub const ADMIT_EXIT_OK : Int32 = 0

///|
/// `admit-v2` 拒收退出码（执行前 0 指令）。
pub const ADMIT_EXIT_REJECT : Int32 = 20

///|
fn format_deficit(req : Int64, budget : Int64) -> String {
  if req <= budget {
    "0"
  } else if budget < 0L && req > 9223372036854775807L + budget {
    "overflow"
  } else {
    (req - budget).to_string()
  }
}

///|
/// 按实际参数求值燃料上界。优先使用报告携带的 `fuel_poly`；解析失败时
/// 回落到报告中的最坏情况 `fuel_upper`。
fn required_fuel(
  report : BoundV2Report,
  args : Array[Int64],
  violations : Array[String],
) -> Int64 {
  let fallback = match report.fuel_upper {
    Some(v) => v
    None => 0L
  }
  if report.status != "bounded" {
    return fallback
  }
  match report.fuel_poly {
    None =>
      match report.fuel_upper {
        Some(v) => v
        None => {
          violations.push("fuel_bound_missing")
          0L
        }
      }
    Some(text) => {
      let poly = try parse_poly(text) catch {
        _ => {
          violations.push("fuel_poly_unparseable")
          return fallback
        }
      } noraise {
        p => p
      }
      let m : Map[Int32, Int64] = Map([])
      let mut i = 0
      while i < args.length() {
        m.set(i, args[i])
        i = i + 1
      }
      let v = try eval_upper(poly, m) catch {
        PolyError::MissingParam(_) => {
          violations.push("param_out_of_domain")
          fallback
        }
        PolyError::Overflow => {
          violations.push("fuel_bound_overflow")
          max_i64()
        }
        _ => {
          violations.push("fuel_bound_invalid")
          fallback
        }
      } noraise {
        x => x
      }
      v
    }
  }
}

///|
/// 执行前准入裁决。
pub fn admit_v2(
  report : BoundV2Report,
  orig_bytes : Bytes,
  args : Array[Int64],
  budget : AdmitV2Budget,
) -> AdmitV2Report {
  let violations : Array[String] = []
  let sha = @cert.sha256_hex(orig_bytes)
  if sha != report.orig_sha256 {
    violations.push("orig_sha256_mismatch")
  }
  if report.status != "bounded" {
    violations.push("unbounded_export")
  }
  // 参数域校验在代入求值之前完成。
  for c in report.param_constraints {
    if c.param_idx < 0 || c.param_idx >= args.length() {
      violations.push(
        "param_out_of_domain: p" + c.param_idx.to_string() + " is missing",
      )
    } else {
      let v = args[c.param_idx]
      if v < c.min || v > c.max {
        violations.push(
          "param_out_of_domain: p" +
          c.param_idx.to_string() +
          "=" +
          v.to_string() +
          " not in [" +
          c.min.to_string() +
          ", " +
          c.max.to_string() +
          "]",
        )
      }
    }
  }
  let mut ai = 0
  while ai < args.length() {
    if args[ai] < 0L {
      violations.push(
        "negative_argument: p" + ai.to_string() + "=" + args[ai].to_string(),
      )
    }
    ai = ai + 1
  }
  let req_fuel = required_fuel(report, args, violations)
  let req_depth = match report.max_depth {
    Some(d) => d
    None => {
      violations.push("depth_bound_unavailable")
      0
    }
  }
  let req_mem = match report.max_mem_pages {
    Some(v) => v
    None => {
      violations.push("mem_bound_unavailable")
      0L
    }
  }
  if req_fuel > budget.fuel {
    violations.push(
      "fuel_exceeded: required " +
      req_fuel.to_string() +
      " > budget " +
      budget.fuel.to_string() +
      " (deficit " +
      format_deficit(req_fuel, budget.fuel) +
      ")",
    )
  }
  if req_depth > budget.depth {
    violations.push(
      "depth_exceeded: required " +
      req_depth.to_string() +
      " > budget " +
      budget.depth.to_string() +
      " (deficit " +
      (req_depth - budget.depth).to_string() +
      ")",
    )
  }
  if req_mem > budget.mem_pages {
    violations.push(
      "mem_pages_exceeded: required " +
      req_mem.to_string() +
      " > budget " +
      budget.mem_pages.to_string() +
      " (deficit " +
      format_deficit(req_mem, budget.mem_pages) +
      ")",
    )
  }
  if budget.fuel < 0L || budget.depth < 0 || budget.mem_pages < 0L {
    violations.push("negative_budget")
  }
  let decision = if violations.length() == 0 { "admit" } else { "reject" }
  let exit_code = if violations.length() == 0 {
    ADMIT_EXIT_OK
  } else {
    ADMIT_EXIT_REJECT
  }
  {
    schema_version: ADMIT_V2_SCHEMA,
    decision,
    exit_code,
    export_name: report.export_name,
    orig_sha256: sha,
    args,
    req_fuel,
    budget_fuel: budget.fuel,
    req_depth,
    budget_depth: budget.depth,
    req_mem_pages: req_mem,
    budget_mem_pages: budget.mem_pages,
    violations,
  }
}

///|
/// 规范 JSON 编码。字段名与 `examples/reference_checker/receipt_check.py`
/// 的 `admit-v2` 校验完全一致（`export`、`req_*`、`budget_*`、`decision`）。
pub fn encode_admit_v2_json(r : AdmitV2Report) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + q(ADMIT_V2_SCHEMA) + ",\n")
  b.write_string("  \"export\": " + q(r.export_name) + ",\n")
  b.write_string("  \"orig_sha256\": " + q(r.orig_sha256) + ",\n")
  b.write_string("  \"args\": [")
  let mut i = 0
  for a in r.args {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(a.to_string())
    i = i + 1
  }
  b.write_string("],\n")
  b.write_string("  \"budget_fuel\": " + r.budget_fuel.to_string() + ",\n")
  b.write_string("  \"budget_depth\": " + r.budget_depth.to_string() + ",\n")
  b.write_string(
    "  \"budget_mem_pages\": " + r.budget_mem_pages.to_string() + ",\n",
  )
  b.write_string("  \"req_fuel\": " + r.req_fuel.to_string() + ",\n")
  b.write_string("  \"req_depth\": " + r.req_depth.to_string() + ",\n")
  b.write_string("  \"req_mem_pages\": " + r.req_mem_pages.to_string() + ",\n")
  b.write_string("  \"decision\": " + q(r.decision) + ",\n")
  b.write_string("  \"exit_code\": " + r.exit_code.to_string() + ",\n")
  b.write_string("  \"violations\": [")
  let mut j = 0
  for v in r.violations {
    if j > 0 {
      b.write_string(", ")
    }
    b.write_string(q(v))
    j = j + 1
  }
  b.write_string("]\n")
  b.write_string("}")
  b.to_string()
}

///|
fn q(s : String) -> String {
  "\"" + @cert.json_escape(s) + "\""
}
