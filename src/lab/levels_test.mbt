///|
/// I-04 分级判定的反例测试。
///
/// 决策 §四明确要求"**SKIP 不能算作 Passed**"。这条规则容易在实现里被
/// 悄悄破坏（例如 `passed == measured` 在 measured 为 0 时也成立），
/// 所以每个"非通过"态都要单独固定。

///|
/// 构造一个等级结果。
fn lr(
  l : @lab.Level,
  v : @lab.Verdict,
  p : Int32,
  m : Int32,
  d : String,
) -> @lab.LevelResult {
  { level: l, verdict: v, passed: p, measured: m, detail: d, }
}

///|
test "I-04 zero measured is never a pass" {
  // 没有向量可测时，verdict_of(0,0) 必须是 Skip，不是 Pass。
  assert_true(@lab.verdict_of(0, 0) is @lab.Verdict::Skip)
  assert_false(@lab.verdict_of(0, 0).is_pass())
}

///|
test "I-04 skip is not a pass and not measured" {
  assert_false(@lab.Verdict::Skip.is_pass())
  assert_false(@lab.Verdict::Skip.is_measured())
  assert_false(@lab.Verdict::NotApplicable.is_pass())
  assert_false(@lab.Verdict::NotApplicable.is_measured())
  assert_false(@lab.Verdict::NotComparable.is_pass())
  assert_false(@lab.Verdict::NotComparable.is_measured())
}

///|
test "I-04 only pass counts as pass" {
  assert_true(@lab.Verdict::Pass.is_pass())
  for
    v in [
      @lab.Verdict::Fail,
      @lab.Verdict::Skip,
      @lab.Verdict::NotApplicable,
      @lab.Verdict::NotComparable,
    ] {
    assert_false(v.is_pass())
  }
}

///|
test "I-04 one skipped level means overall not pass" {
  // 决策要求：C0 PASS 但 C3 SKIP 时，整体不能报通过。
  let results : Array[@lab.LevelResult] = [
    lr(@lab.Level::C0, @lab.Verdict::Pass, 4, 4, ""),
    lr(@lab.Level::C1, @lab.Verdict::Pass, 3, 3, ""),
    lr(@lab.Level::C2, @lab.Verdict::NotComparable, 0, 0, "process-per-call"),
    lr(@lab.Level::C3, @lab.Verdict::Skip, 0, 0, "no vectors"),
    lr(@lab.Level::C4, @lab.Verdict::Skip, 0, 0, "no vectors"),
  ]
  let report : @lab.LeveledReport = { engines: ["v8"], levels: results, }
  assert_false(report.all_pass())
}

///|
test "I-04 all five levels pass means overall pass" {
  let results : Array[@lab.LevelResult] = [
    lr(@lab.Level::C0, @lab.Verdict::Pass, 4, 4, ""),
    lr(@lab.Level::C1, @lab.Verdict::Pass, 3, 3, ""),
    lr(@lab.Level::C2, @lab.Verdict::Pass, 2, 2, ""),
    lr(@lab.Level::C3, @lab.Verdict::Pass, 4, 4, ""),
    lr(@lab.Level::C4, @lab.Verdict::Pass, 6, 6, ""),
  ]
  let report : @lab.LeveledReport = { engines: ["v8"], levels: results, }
  assert_true(report.all_pass())
}

///|
test "I-04 report renders each level separately, never one boolean" {
  let results : Array[@lab.LevelResult] = [
    lr(@lab.Level::C0, @lab.Verdict::Pass, 4, 4, ""),
    lr(@lab.Level::C1, @lab.Verdict::Pass, 3, 3, ""),
    lr(
      @lab.Level::C2,
      @lab.Verdict::NotComparable,
      0,
      0,
      "adapter lacks same-instance ledger",
    ),
    lr(@lab.Level::C3, @lab.Verdict::Skip, 0, 0, "no exhaustion vectors"),
  ]
  let report : @lab.LeveledReport = {
    engines: ["wasm5", "v8"],
    levels: results,
  }
  let text = report.render()
  // 五级都要出现，缺的补 Skip
  assert_true(text.contains("C0: PASS"))
  assert_true(text.contains("C1: PASS"))
  assert_true(text.contains("C2: NOT_COMPARABLE"))
  assert_true(text.contains("C3: SKIP"))
  assert_true(text.contains("C4: SKIP"))
  assert_true(text.contains("not a pass"))
}

///|
test "I-04 verdict_of distinguishes all-fail from partial" {
  assert_true(@lab.verdict_of(0, 3) is @lab.Verdict::Fail)
  assert_true(@lab.verdict_of(2, 3) is @lab.Verdict::Fail)
  assert_true(@lab.verdict_of(3, 3) is @lab.Verdict::Pass)
}
