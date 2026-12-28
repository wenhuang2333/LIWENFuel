///|
/// LIWENFuel 核心不变量的形式化规格（供 `moon prove` / Why3 + Z3/CVC5/Alt-Ergo 验证）。
///
/// 覆盖三类关键安全边界：
/// 1. 内存 / 表配额 64 位无回绕检查（`u32 + u32 <= u32_cap`）；
/// 2. `cost_v2_table_cost` / `PolyExpr` 线性成本上界无溢出检查；
/// 3. `OptWitness` 合并区域松弛与预扣上界不变式。

///|
/// `u32` 上界 `2^32 - 1`。
pub const U32_MAX_I64 : Int64 = 4294967295L

///|
/// `i64` 最大有符号整数 `2^63 - 1`。
pub const I64_MAX : Int64 = 9223372036854775807L

///|
/// 配额检查无回绕引理：当 `cur`, `delta`, `cap ∈ [0, 2^32 - 1]` 时，
/// `cur + delta` 在 64 位有符号整数域内严格非负且不溢出（最大 `2^33 - 2`）。
pub fn quota_sum_wrap_free(
  cur : Int64,
  delta : Int64,
  cap : Int64,
) -> Bool where {
  proof_require: cur >= 0L && cur <= 4294967295L,
  proof_require: delta >= 0L && delta <= 4294967295L,
  proof_require: cap >= 0L && cap <= 4294967295L,
  proof_ensure: result => result == (cur + delta <= cap),
} {
  let total = cur + delta
  total <= cap
}

///|
/// 线性成本公式 `base + per_element * n` 溢出保护：
/// 当返回 `Some(total)` 时保证 `total >= base` 且未越过 `I64_MAX`。
pub fn checked_linear_cost(
  base : Int64,
  per_element : Int64,
  n : Int64,
) -> Int64? where {
  proof_require: base >= 0L &&
  base <= 9223372036854775807L &&
  per_element >= 0L &&
  per_element <= 9223372036854775807L &&
  n >= 0L &&
  n <= 9223372036854775807L,
  proof_ensure: result => {
    match result {
      Some(total) => total >= base && total <= 9223372036854775807L
      None => true
    }
  },
} {
  if per_element > 0L && n > (I64_MAX - base) / per_element {
    None
  } else {
    Some(base + per_element * n)
  }
}

///|
/// `OptWitness` 合并区域不变式：检查 `0 <= min_cost <= max_cost <= hoisted_cost <= max_segment_cost`
/// 且 `max_cost - min_cost <= max_coalesce_slack`。
pub fn witness_slack_sound(
  min_cost : Int64,
  max_cost : Int64,
  hoisted_cost : Int64,
  max_segment_cost : Int64,
  max_coalesce_slack : Int64,
) -> Bool where {
  proof_require: min_cost >= 0L &&
  max_segment_cost >= 0L &&
  max_coalesce_slack >= 0L,
  proof_ensure: result => {
    !result ||
    (
      min_cost <= max_cost &&
      max_cost <= hoisted_cost &&
      hoisted_cost <= max_segment_cost &&
      max_cost - min_cost <= max_coalesce_slack
    )
  },
} {
  if max_cost < min_cost {
    false
  } else if hoisted_cost < max_cost || hoisted_cost > max_segment_cost {
    false
  } else {
    max_cost - min_cost <= max_coalesce_slack
  }
}
