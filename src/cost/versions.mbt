///|
/// 成本模型的版本生命周期（LIM-3、I-07，第二轮基线决策 §5）。
///
/// 两条不可动摇的规则：
///
/// 1. **cost-v1 永久保留原有语义。** `table.grow` / `table.fill` 固定 100 是
///    cost-v1 的定义，不因后来认为"不精确"就原地修改——已签发的收据依赖它。
/// 2. **旧证书永远不因新规则发布被静默解释为新规则。** cost-v1 的收据按
///    cost-v1 验证；cost-v2 的收据按 cost-v2 验证；验证器不认识某个历史版本时
///    必须**明确报告"版本不支持"**，绝不能当成验证通过（I-07）。
///
/// `cost-v2` 在这里只是**评估骨架**：给出按元素计费的候选公式与它自己的
/// 规则身份，但不启用为默认，也不改变 `default_cost_model()`。

///|
/// 一个成本模型的发布状态。
pub(all) enum CostModelStatus {
  /// 已冻结：语义不可再改，收据永久按此规则验证
  Frozen
  /// 评估中：可以改公式，但还不能签发正式收据
  Evaluating
}

///|
/// 成本模型版本登记项。
pub(all) struct CostModelVersion {
  /// 模型 ID（如 `cost-v1`）
  id : String
  /// 状态
  status : CostModelStatus
  /// `table.grow` / `table.fill` 的计费口径说明
  table_fee : String
}

///|
/// cost-v1：已冻结。
pub const COST_V1_ID : String = "cost-v1"

///|
/// cost-v2：评估中。
pub const COST_V2_ID : String = "cost-v2"

///|
/// cost-v1 的唯一规则身份（冻结值）。
///
/// 这个值一旦发布就不应再变。测试会断言它等于当前 `default_cost_model()`
/// 的摘要，从而在代码层面守住"cost-v1 没有被悄悄改动"。
pub const COST_V1_RULE_SHA256 : String = "29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055"

///|
/// 当前登记的成本模型版本。
pub fn cost_model_versions() -> Array[CostModelVersion] {
  [
    {
      id: COST_V1_ID,
      status: CostModelStatus::Frozen,
      table_fee: "table.grow/fill: fixed 100 (logical rate, not CPU work)",
    },
    {
      id: COST_V2_ID,
      status: CostModelStatus::Evaluating,
      table_fee: "table.grow/fill: base + per_element * n (candidate, not yet released)",
    },
  ]
}

///|
/// 验证器是否支持某个成本模型 ID。
///
/// 这是 I-07 的核心判定：**不认识的版本必须被明确拒绝**，而不是按当前版本
/// 解释。返回 `false` 时调用方必须报"版本不支持"。
pub fn verifier_supports(id : String) -> Bool {
  // 当前验证器完整支持 cost-v1；cost-v2 处于评估期，尚不能签发收据。
  id == COST_V1_ID
}

///|
/// 版本支持情况的可读名称（写入报告）。
pub fn support_status(id : String) -> String {
  if verifier_supports(id) {
    "supported"
  } else {
    match id {
      COST_V2_ID => "evaluating (receipts not yet issued under this id)"
      _ =>
        "unsupported (verifier cannot validate receipts under this cost model)"
    }
  }
}

///|
/// LFS-2 `table.fill`（`0xFC11`）每元素动态成本（由插桩器与验证器共享，不改变已冻结的 cost-v1）。
pub const TABLE_FILL_PER_ELEMENT : Int32 = 1

///|
/// cost-v2 的候选动态成本（评估用，不启用）。
///
/// 决策 §5 要求区分成功、失败与零长度；这里的候选形式是
/// `base + per_element * n`，但**具体数值待实验确定**，因此本函数只提供
/// 公式形状与溢出检查，不签发正式收据。
///
/// 返回 `None` 表示该操作在候选模型下没有定义（例如尚未决定的失败口径）。
pub fn cost_v2_table_cost(op : Int32, n : Int64, success : Bool) -> Int64? {
  // 尚未发布：成功/失败口径要等实验。目前只对"成功"给出形状。
  if !success {
    return None
  }
  let base = 100L
  let per_element = TABLE_FILL_PER_ELEMENT.to_int64()
  match op {
    // table.grow / table.fill
    0xFC0F | 0xFC11 => {
      if n < 0L {
        return None
      }
      // 溢出检查：base + per_element * n
      if n > (9223372036854775807L - base) / per_element {
        return None
      }
      Some(base + per_element * n)
    }
    _ => None
  }
}

///|
/// 判断一个收据应该按哪个规则验证。
///
/// 决策 I-07：**不让新旧规则混用**。这里返回三态：
/// - `Some(id)`：按该 id 验证；
/// - `None`：收据没有声明 id（畸形）；
/// 以及另一个查询 [`verifier_supports`] 判断能否验证。
pub fn receipt_cost_model(cert_cost_model_id : String) -> String? {
  if cert_cost_model_id == "" {
    None
  } else {
    Some(cert_cost_model_id)
  }
}
