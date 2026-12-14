///|
/// GC 成本规则目录与公式的单元测试（远期规划 §3.2）。

///|
test "gc cost: every catalogued instruction has one defined rule" {
  let table = @wasm.gc_opcode_table()
  let rules = @gcprofile_legacy.gc_cost_rules()
  assert_eq(rules.length(), 31)
  assert_eq(rules.length(), table.length())
  for info in table {
    match @gcprofile_legacy.gc_cost_rule(info.subopcode) {
      Some(value) => {
        assert_eq(value.name, info.name)
        assert_eq(value.subopcode, info.subopcode)
      }
      None => abort("missing rule")
    }
  }
}

///|
test "gc cost: static rules ignore units and keep their base" {
  let get = @gcprofile_legacy.gc_cost_rule(0x02).unwrap()
  assert_eq(get.source.kind(), "static")
  assert_eq(get.base, 1)
  assert_eq(get.cost_for(0L), Some(1L))
  assert_eq(get.cost_for(100L), Some(1L))
  let cast = @gcprofile_legacy.gc_cost_rule(0x16).unwrap()
  assert_eq(cast.cost_for(0L), Some(2L))
}

///|
test "gc cost: operand-length and immediate-count rules are linear" {
  let new = @gcprofile_legacy.gc_cost_rule(0x06).unwrap()
  assert_eq(new.source.kind(), "operand-length")
  assert_eq(new.source.operand(), "length")
  assert_eq(new.cost_for(0L), Some(3L))
  assert_eq(new.cost_for(5L), Some(8L))
  assert_eq(new.cost_for(100L), Some(103L))
  let fixed = @gcprofile_legacy.gc_cost_rule(0x08).unwrap()
  assert_eq(fixed.source.kind(), "immediate-count")
  assert_eq(fixed.cost_for(4L), Some(7L))
}

///|
test "gc cost: negative units and i64 overflow fail closed" {
  let new = @gcprofile_legacy.gc_cost_rule(0x06).unwrap()
  assert_eq(new.cost_for(-1L), None)
  assert_eq(new.cost_for(9223372036854775807L), None)
  let fill = @gcprofile_legacy.gc_cost_rule(0x10).unwrap()
  assert_eq(fill.cost_for(9223372036854775807L), None)
}

///|
test "gc cost: no rule is receipt-ready in the evaluating model" {
  let report = @gcprofile_legacy.gc_cost_model_report()
  assert_eq(report.status, "evaluating")
  assert_eq(report.cost_model, "gc-cost-v0")
  assert_eq(report.core_cost_model, "cost-v1")
  assert_eq(report.total_instructions, 31)
  assert_eq(report.defined_rules, 31)
  assert_eq(report.receipt_ready_rules, 0)
  for rule in report.rules {
    assert_false(rule.receipt_ready)
    assert_eq(rule.trap_order, "precharge-then-trap")
  }
  assert_eq(
    report.ledgers,
    ["allocation-failure", "cast-failure", "budget-exhaustion"],
  )
  assert_eq(report.host_recorded, ["collector-pause", "heap-peak"])
}

///|
test "gc cost: model digest is canonical and deterministic" {
  let report = @gcprofile_legacy.gc_cost_model_report()
  let digest = @cert.sha256_hex(@utf8.encode(@gcprofile_legacy.gc_cost_model_canonical()))
  assert_eq(report.model_sha256, digest)
  let again = @gcprofile_legacy.gc_cost_model_report()
  assert_eq(again.model_sha256, report.model_sha256)
  assert_eq(again.to_json(), report.to_json())
}

///|
test "gc cost: an unknown subopcode has no rule" {
  assert_true(@gcprofile_legacy.gc_cost_rule(0x1F) is None)
  assert_true(@gcprofile_legacy.gc_cost_rule(-1) is None)
}

///|
test "gc cost: the analysis model covers only the four admitted casts" {
  let report = @gcprofile_legacy.gc_cost_model_report_v1()
  assert_eq(report.profile_version, "gc-restricted-1")
  assert_eq(report.cost_model, "gc-cost-v1")
  assert_eq(report.status, "defined-analysis")
  assert_eq(report.core_cost_model, "cost-v1")
  assert_eq(report.total_instructions, 31)
  assert_eq(report.defined_rules, 4)
  assert_eq(report.receipt_ready_rules, 0)
  let names : Array[String] = []
  for rule in report.rules {
    names.push(rule.name)
  }
  assert_eq(names, ["ref.test", "ref.test null", "ref.cast", "ref.cast null"])
  for rule in report.rules {
    assert_eq(rule.source.kind(), "static")
    assert_eq(rule.base, 2)
    assert_false(rule.receipt_ready)
  }
  assert_true(@gcprofile_legacy.gc_cost_rule_v1(0x00) is None)
  assert_eq(@gcprofile_legacy.gc_cost_rule_v1(0x16).unwrap().base, 2)
}

///|
test "gc cost: the analysis model keeps its own digest" {
  let report = @gcprofile_legacy.gc_cost_model_report_v1()
  let again = @gcprofile_legacy.gc_cost_model_report_v1()
  assert_eq(again.model_sha256, report.model_sha256)
  assert_eq(again.to_json(), report.to_json())
  assert_true(report.model_sha256 != @gcprofile_legacy.gc_cost_model_report().model_sha256)
  assert_eq(
    @gcprofile_legacy.gc_cost_model_report_for_profile("gc-restricted-1")
      .unwrap()
      .model_sha256,
    report.model_sha256,
  )
  assert_true(@gcprofile_legacy.gc_cost_model_report_for_profile("gc-restricted-9") is None)
}
