///|
/// 检查器记录的解析器、整数运算与宿主假设。
///
/// 远期规划 §4.3 要求证明封装记录解析器、整数运算与宿主假设。这里把三类
/// 假设做成固定的标识集合：生成端写入证明对象的 `checker.assumptions`，
/// 检查端只接受与自身常量逐项相等的声明，结果报告同时回显检查器本次使用
/// 的假设集合。标识的含义与适用范围记录在 `docs/PROOF-CARRYING.md` §6。
pub(all) struct ProofAssumptions {
  /// 解析器假设
  parser : Array[String]
  /// 整数运算假设
  integer_arithmetic : Array[String]
  /// 宿主假设
  host : Array[String]
}

///|
/// Coverage Proof 检查器的固定假设集合。
pub fn coverage_assumptions() -> ProofAssumptions {
  {
    parser: [
      "core-binary-decoder-v1",
      "strict-uleb128-width",
      "cert-custom-section-only",
      "no-signature-verification",
    ],
    integer_arithmetic: ["u32-count-domain", "machine-integer-witness"],
    host: [
      "budget-set-before-invoke",
      "no-fuel-reset-mid-invocation",
      "discard-instance-after-trap",
    ],
  }
}

///|
/// Bound Proof 检查器的固定假设集合。
pub fn bound_assumptions() -> ProofAssumptions {
  {
    parser: [
      "core-binary-decoder-v1",
      "strict-uleb128-width",
      "cert-custom-section-only",
      "no-signature-verification",
    ],
    integer_arithmetic: [
      "u32-count-domain",
      "i64-expression-evaluation",
      "overflow-rejected",
    ],
    host: [
      "budget-set-before-invoke",
      "no-fuel-reset-mid-invocation",
      "parameter-domain-enforced",
    ],
  }
}

///|
/// 逐项比较两个字符串数组。
fn same_string_list(a : Array[String], b : Array[String]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  let mut i = 0
  while i < a.length() {
    if a[i] != b[i] {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 逐项比较两组假设。
fn same_assumptions(a : ProofAssumptions, b : ProofAssumptions) -> Bool {
  same_string_list(a.parser, b.parser) &&
  same_string_list(a.integer_arithmetic, b.integer_arithmetic) &&
  same_string_list(a.host, b.host)
}

///|
/// 解析一组固定长度的字符串列表：1–16 项，每项 1–64 字符。
fn parse_assumption_list(
  fields : Map[String, Json],
  key : String,
) -> Array[String] raise ProofError {
  let items = require_array(fields, key, "checker.assumptions")
  if items.length() == 0 || items.length() > 16 {
    raise ProofError::ProofMalformed(
      "checker.assumptions." + key + " must have 1 to 16 entries",
    )
  }
  let out : Array[String] = []
  for item in items {
    match item {
      String(s) =>
        if s == "" || s.length() > 64 {
          raise ProofError::ProofMalformed(
            "checker.assumptions." + key + " contains an invalid entry",
          )
        } else {
          out.push(s)
        }
      _ => raise ProofError::ProofMalformed(
        "checker.assumptions." + key + " must contain strings",
      )
    }
  }
  out
}

///|
/// 解析 `checker.assumptions`，并要求它逐项等于检查器的固定集合。
fn parse_proof_assumptions(
  checker : Map[String, Json],
  expected : ProofAssumptions,
) -> ProofAssumptions raise ProofError {
  let fields = require_object(checker, "assumptions", "checker")
  require_keys(
    fields,
    ["parser", "integer_arithmetic", "host"],
    "checker.assumptions",
  )
  let parsed : ProofAssumptions = {
    parser: parse_assumption_list(fields, "parser"),
    integer_arithmetic: parse_assumption_list(fields, "integer_arithmetic"),
    host: parse_assumption_list(fields, "host"),
  }
  if !same_assumptions(parsed, expected) {
    raise ProofError::ProofUnsupported(
      "unsupported checker assumptions for this proposition",
    )
  }
  parsed
}

///|
/// 规范编码中的假设块（缩进与 `checker` 对象对齐）。
fn write_assumptions_block(
  b : StringBuilder,
  a : ProofAssumptions,
) -> Unit {
  b.write_string(",\n")
  b.write_string("    \"assumptions\": {\n")
  b.write_string("      \"parser\": [")
  let mut i = 0
  for s in a.parser {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(s))
    i = i + 1
  }
  b.write_string("],\n")
  b.write_string("      \"integer_arithmetic\": [")
  i = 0
  for s in a.integer_arithmetic {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(s))
    i = i + 1
  }
  b.write_string("],\n")
  b.write_string("      \"host\": [")
  i = 0
  for s in a.host {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(s))
    i = i + 1
  }
  b.write_string("]\n")
  b.write_string("    }")
}

///|
/// 检查结果中的单行假设对象。
pub fn ProofAssumptions::to_json(self : ProofAssumptions) -> String {
  let b = StringBuilder()
  b.write_string("{\"parser\": [")
  let mut i = 0
  for s in self.parser {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(s))
    i = i + 1
  }
  b.write_string("], \"integer_arithmetic\": [")
  i = 0
  for s in self.integer_arithmetic {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(s))
    i = i + 1
  }
  b.write_string("], \"host\": [")
  i = 0
  for s in self.host {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(s))
    i = i + 1
  }
  b.write_string("]}")
  b.to_string()
}
