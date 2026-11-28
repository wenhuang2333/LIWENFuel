///|
/// LIM-3 / I-07：成本模型版本冻结与历史验证的测试。
///
/// 这些测试的作用是把"两条决策"变成会失败的断言：
/// 1. cost-v1 的规则摘要不能变（否则说明有人原地改了已冻结的规则）；
/// 2. 验证器不认识的成本模型必须被明确判定为不支持（不能被当成通过）。

///|
test "LIM-3 cost-v1 rule digest is frozen" {
  // 若有人改了 cost-v1 的任何一条成本，这个断言会失败。
  let cm = @cost.default_cost_model()
  assert_eq(@cost.rule_sha256(cm), @cost.COST_V1_RULE_SHA256)
}

///|
test "LIM-3 cost-v1 is registered as frozen" {
  let vs = @cost.cost_model_versions()
  let mut found = false
  for v in vs {
    if v.id == @cost.COST_V1_ID {
      found = true
      match v.status {
        @cost.CostModelStatus::Frozen => ()
        _ => abort("cost-v1 must be frozen")
      }
    }
  }
  assert_true(found)
}

///|
test "LIM-3 cost-v2 exists but is only evaluating" {
  let vs = @cost.cost_model_versions()
  let mut found = false
  for v in vs {
    if v.id == @cost.COST_V2_ID {
      found = true
      match v.status {
        @cost.CostModelStatus::Evaluating => ()
        _ => abort("cost-v2 must not be released yet")
      }
    }
  }
  assert_true(found)
}

///|
test "LIM-3 cost-v2 candidate scales with n, unlike cost-v1" {
  // cost-v1：固定 100
  let v1_small = @cost.dynamic_cost(0xFC11, 1L)
  let v1_big = @cost.dynamic_cost(0xFC11, 1024L)
  assert_eq(v1_small, v1_big)
  assert_eq(v1_small, 100L)
  // cost-v2 候选：随 n 增长（评估用，未发布）
  let v2_small = @cost.cost_v2_table_cost(0xFC11, 1L, true)
  let v2_big = @cost.cost_v2_table_cost(0xFC11, 1024L, true)
  match (v2_small, v2_big) {
    (Some(a), Some(b)) => {
      assert_true(b > a)
      assert_eq(a, 101L)
      assert_eq(b, 1124L)
    }
    _ => abort("cost-v2 candidate should be defined for success")
  }
}

///|
test "LIM-3 cost-v2 failure semantics is not yet defined" {
  // 决策 §5 要求区分成功/失败；失败口径未定，因此返回 None 而不是猜一个值。
  assert_true(@cost.cost_v2_table_cost(0xFC0F, 10L, false) is None)
}

///|
test "I-07 verifier supports cost-v1 and refuses unknown ids" {
  assert_true(@cost.verifier_supports("cost-v1"))
  // cost-v2 尚未签发收据
  assert_false(@cost.verifier_supports("cost-v2"))
  // 完全未知的版本
  assert_false(@cost.verifier_supports("cost-v99"))
  assert_true(@cost.support_status("cost-v99").contains("unsupported"))
}

///|
test "I-07 receipt without a cost model id is malformed" {
  assert_true(@cost.receipt_cost_model("") is None)
  assert_true(@cost.receipt_cost_model("cost-v1") is Some(_))
}
