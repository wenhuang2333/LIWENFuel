///|
/// 跨引擎多维一致性对照（Doc 08 §2.2）。
///
/// 这是纯数据与比较逻辑，不启动进程、不依赖 `@process`，因此在
/// `native` / `wasm` / `wasm-gc` / `js` 四个后端都能编译与测试；真正的
/// 执行由 native 适配器（V8 / wasm5 / wasmoon / wasmtime）完成。
///
/// 五个维度：
/// 1. 业务返回值（含 NaN 原始比特）；
/// 2. Fuel 账本；
/// 3. Stack Depth 截断点（`G_STATUS == 2`）；
/// 4. Memory / Table 配额（`G_STATUS == 3` / `4`）；
/// 5. `G_TRACE_HASH`。

///|
/// 一次引擎观测。
pub(all) struct EngineObservation {
  /// 引擎名称（`v8` / `wasm5` / `wasmoon` / `wasmtime`）
  engine : String
  /// 业务返回值的原始比特（按返回值顺序）；空数组表示未采集
  return_bits : Array[Int64]
  /// 本调用消耗的燃料；`None` 表示该引擎不提供账本
  fuel_used : Int64?
  /// 栈深截断时读到的 `G_STATUS`（期望 2）
  stack_cutoff_status : Int32?
  /// 内存/表配额截断时读到的 `G_STATUS`（期望 3 或 4）
  quota_status : Int32?
  /// `__lf_trace_get()` 读到的 `G_TRACE_HASH`
  trace_hash : Int64?
}

///|
/// 单个维度的一致性检查结果。
pub(all) struct DimensionCheck {
  /// 维度名称
  dimension : String
  /// 是否有至少两台引擎提供了该维度数据
  comparable : Bool
  /// 所有可比观测是否一致
  agrees : Bool
  /// 可读说明
  detail : String
}

///|
/// 五维一致性报告。
pub(all) struct ConformanceReport {
  /// 各维度结果
  checks : Array[DimensionCheck]
  /// 至少两台引擎且所有可维度一致
  all_agree : Bool
}

///|
/// 比较两个 `Int64` 数组。
fn i64_arrays_equal(a : Array[Int64], b : Array[Int64]) -> Bool {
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
/// 建一条“数据不足”的维度结果。
fn insufficient(dimension : String, count : Int32) -> DimensionCheck {
  {
    dimension,
    comparable: false,
    agrees: true,
    detail: "not comparable: only " +
    count.to_string() +
    " observation(s) provide this dimension",
  }
}

///|
/// 建一条维度结果。
fn verdict(dimension : String, agrees : Bool, count : Int32) -> DimensionCheck {
  {
    dimension,
    comparable: true,
    agrees,
    detail: if agrees {
      "all " + count.to_string() + " comparable engines agree"
    } else {
      "disagreement across " + count.to_string() + " engines"
    },
  }
}

///|
/// 比较一组引擎观测的五维一致性。
///
/// 维度值缺失的引擎不参与该维度；少于两台可比时该维度标记为
/// `comparable = false` 且不判为分歧。
pub fn compare_observations(
  obs : Array[EngineObservation],
) -> ConformanceReport {
  let checks : Array[DimensionCheck] = []
  // 1. 返回值 / NaN 比特。
  let returns : Array[Array[Int64]] = []
  for o in obs {
    if o.return_bits.length() > 0 {
      returns.push(o.return_bits)
    }
  }
  if returns.length() < 2 {
    checks.push(insufficient("return_value", returns.length()))
  } else {
    let mut ok = true
    let mut i = 1
    while i < returns.length() {
      if !i64_arrays_equal(returns[0], returns[i]) {
        ok = false
      }
      i = i + 1
    }
    checks.push(verdict("return_value", ok, returns.length()))
  }
  // 2. Fuel 账本。
  let fuels : Array[Int64] = []
  for o in obs {
    match o.fuel_used {
      Some(v) => fuels.push(v)
      None => ()
    }
  }
  if fuels.length() < 2 {
    checks.push(insufficient("fuel_ledger", fuels.length()))
  } else {
    let mut ok = true
    let mut i = 1
    while i < fuels.length() {
      if fuels[i] != fuels[0] {
        ok = false
      }
      i = i + 1
    }
    checks.push(verdict("fuel_ledger", ok, fuels.length()))
  }
  // 3. Stack Depth 截断点。
  checks.push(
    compare_optional_int(
      "stack_depth_cutoff",
      obs.map(fn(o) { o.stack_cutoff_status }),
    ),
  )
  // 4. Memory / Table 配额。
  checks.push(
    compare_optional_int("quota_trap", obs.map(fn(o) { o.quota_status })),
  )
  // 5. Trace 摘要。
  checks.push(
    compare_optional_i64("trace_hash", obs.map(fn(o) { o.trace_hash })),
  )
  let mut comparable_count = 0
  let mut all_agree = obs.length() >= 2
  for c in checks {
    if c.comparable {
      comparable_count = comparable_count + 1
      if !c.agrees {
        all_agree = false
      }
    }
  }
  if comparable_count == 0 {
    all_agree = false
  }
  { checks, all_agree, }
}

///|
/// 比较一组可选整数观测。
fn compare_optional_int(
  dimension : String,
  values : Array[Int32?],
) -> DimensionCheck {
  let present : Array[Int32] = []
  for v in values {
    match v {
      Some(x) => present.push(x)
      None => ()
    }
  }
  if present.length() < 2 {
    insufficient(dimension, present.length())
  } else {
    let mut ok = true
    let mut i = 1
    while i < present.length() {
      if present[i] != present[0] {
        ok = false
      }
      i = i + 1
    }
    verdict(dimension, ok, present.length())
  }
}

///|
/// 比较一组可选 `Int64` 观测。
fn compare_optional_i64(
  dimension : String,
  values : Array[Int64?],
) -> DimensionCheck {
  let present : Array[Int64] = []
  for v in values {
    match v {
      Some(x) => present.push(x)
      None => ()
    }
  }
  if present.length() < 2 {
    insufficient(dimension, present.length())
  } else {
    let mut ok = true
    let mut i = 1
    while i < present.length() {
      if present[i] != present[0] {
        ok = false
      }
      i = i + 1
    }
    verdict(dimension, ok, present.length())
  }
}

///|
/// 只保留分歧维度（供 CLI 报告）。
pub fn disagreements(report : ConformanceReport) -> Array[DimensionCheck] {
  let out : Array[DimensionCheck] = []
  for c in report.checks {
    if c.comparable && !c.agrees {
      out.push(c)
    }
  }
  out
}
