///|
/// 跨 Runtime 观测与可比较性模型（第二轮基线 R-02、R-03、§4）。
///
/// 这一层刻意不含 IO：观测值怎么来是 CLI 的事，**能不能比**是协议的事。
/// 把它放进库包，才能对“不可比较绝不等于一致”这条规则写单测。
///
/// 三个维度分开判定：
/// - **result**：Wasm 语义返回值 + 是否 trap。双方都能读，通常可比较。
/// - **trap**：四态分类。只有同实例适配器能区分耗尽与业务 trap。
/// - **ledger**：调用后的 `fuel` / `status`。只有双方都在**同一实例**上
///   `post_call` 读取才有意义。
///
/// 观测值带 `phase`：进程级适配器的二次读取是 `FreshInstance`，代表一个新
/// 实例的初始状态，不是刚才那次调用的后置账本。它进入报告（便于诊断），
/// 但**永远不进入账本比较**。

///|
/// 观测发生在哪个阶段。
pub(all) enum ObservationPhase {
  /// 调用前（同实例）
  PreCall
  /// 调用后，同一实例
  PostCallSameInstance
  /// 新起的实例（进程级适配器的二次读取）
  FreshInstance
}

///|
/// 阶段的可读名称（写入报告，必须稳定）。
pub fn ObservationPhase::name(self : ObservationPhase) -> String {
  match self {
    ObservationPhase::PreCall => "pre_call"
    ObservationPhase::PostCallSameInstance => "post_call_same_instance"
    ObservationPhase::FreshInstance => "fresh_instance"
  }
}

///|
/// 一个维度的比较结论。
pub(all) enum Comparison {
  /// 双方都有同一语义下的有效观测，且相同
  Comparable
  /// 双方都有同一语义下的有效观测，但不同
  Mismatch
  /// 至少一侧没有该观测能力（**不计入通过率**）
  NotComparable
  /// 测试本身没跑成功
  ExecutionError
}

///|
pub fn Comparison::name(self : Comparison) -> String {
  match self {
    Comparison::Comparable => "comparable"
    Comparison::Mismatch => "mismatch"
    Comparison::NotComparable => "not_comparable"
    Comparison::ExecutionError => "execution_error"
  }
}

///|
/// 结论是否算作“通过”。只有 `Comparable` 算；`NotComparable` 与
/// `ExecutionError` 都不进入通过率的分母（R-02）。
pub fn Comparison::is_pass(self : Comparison) -> Bool {
  match self {
    Comparison::Comparable => true
    _ => false
  }
}

///|
/// 结论是否进入分母（可比较或有确定结论）。
pub fn Comparison::is_measured(self : Comparison) -> Bool {
  match self {
    Comparison::Comparable => true
    Comparison::Mismatch => true
    _ => false
  }
}

///|
/// 一个运行时对某向量的观测。
pub(all) struct LabObservation {
  /// 运行时名
  engine : String
  /// 引擎版本（未知为空）
  engine_version : String
  /// 适配器能力：`same_instance` / `process_per_call`
  capability : String
  /// 是否成功取得观测
  ok : Bool
  /// 返回值文本（不可得为空）
  result : String
  /// 是否 trap
  trapped : Bool
  /// 剩余燃料
  fuel : Int64?
  /// 剩余燃料的观测阶段
  fuel_phase : ObservationPhase
  /// 状态码
  status : Int?
  /// 状态码的观测阶段
  status_phase : ObservationPhase
  /// 四态分类
  class : String
  /// 失败原因
  error : String
}

///|
/// 适配器是否具备同实例语义。
pub fn LabObservation::is_same_instance(self : LabObservation) -> Bool {
  self.capability == "same_instance"
}

///|
/// 返回值比较。
///
/// 任一侧执行失败即 `ExecutionError`（这是测试失败，不是语义差异）；
/// 否则比 `result|trapped`。
pub fn compare_result(obs : Array[LabObservation]) -> Comparison {
  if obs.length() < 2 {
    return Comparison::NotComparable
  }
  for o in obs {
    if !o.ok {
      return Comparison::ExecutionError
    }
  }
  let mut first = true
  let mut sig = ""
  for o in obs {
    let s = o.result + "|" + o.trapped.to_string()
    if first {
      sig = s
      first = false
    } else if s != sig {
      return Comparison::Mismatch
    }
  }
  Comparison::Comparable
}

///|
/// trap 分类比较。
///
/// 只有**全部**参与方都是同实例适配器时才可比较。进程级适配器的 trap 恒为
/// `unclassified_trap`——两个 `unclassified_trap` 不是“一致”，而是“都没看见”。
pub fn compare_trap(obs : Array[LabObservation]) -> Comparison {
  if obs.length() < 2 {
    return Comparison::NotComparable
  }
  for o in obs {
    if !o.ok {
      return Comparison::ExecutionError
    }
    if !o.is_same_instance() {
      return Comparison::NotComparable
    }
  }
  let mut first = true
  let mut sig = ""
  for o in obs {
    if first {
      sig = o.class
      first = false
    } else if o.class != sig {
      return Comparison::Mismatch
    }
  }
  Comparison::Comparable
}

///|
/// 账本（fuel / status）比较。
///
/// 三个前置条件缺一不可，否则一律 `NotComparable`：
/// 1. 双方执行成功；
/// 2. 双方都是同实例适配器；
/// 3. 双方 fuel 与 status 都在 `post_call_same_instance` 阶段读取且非空。
///
/// 绝不把 `None` 映射成占位符再比——那会把“两边都看不到”判成一致。
pub fn compare_ledger(obs : Array[LabObservation]) -> Comparison {
  if obs.length() < 2 {
    return Comparison::NotComparable
  }
  for o in obs {
    if !o.ok {
      return Comparison::ExecutionError
    }
    if !o.is_same_instance() {
      return Comparison::NotComparable
    }
    if !phase_is_post_call(o.fuel_phase) || !phase_is_post_call(o.status_phase) {
      return Comparison::NotComparable
    }
    if o.fuel is None || o.status is None {
      return Comparison::NotComparable
    }
  }
  let mut first = true
  let mut sig = ""
  for o in obs {
    let f = match o.fuel {
      Some(x) => x.to_string()
      None => "?"
    }
    let s = match o.status {
      Some(x) => x.to_string()
      None => "?"
    }
    let cur = f + "|" + s
    if first {
      sig = cur
      first = false
    } else if cur != sig {
      return Comparison::Mismatch
    }
  }
  Comparison::Comparable
}

///|
/// 阶段是否为“同实例调用后”。
fn phase_is_post_call(p : ObservationPhase) -> Bool {
  match p {
    ObservationPhase::PostCallSameInstance => true
    _ => false
  }
}

///|
/// 一个向量在实验室中的结果。
pub(all) struct LabRow {
  /// 向量文件名
  vector : String
  /// 观察结果
  obs : Array[LabObservation]
  /// 返回值比较
  result_cmp : Comparison
  /// trap 分类比较
  trap_cmp : Comparison
  /// 账本比较
  ledger_cmp : Comparison
}

///|
/// 由观测构造一行（三个维度各自判定）。
pub fn make_row(vector : String, obs : Array[LabObservation]) -> LabRow {
  {
    vector,
    obs,
    result_cmp: compare_result(obs),
    trap_cmp: compare_trap(obs),
    ledger_cmp: compare_ledger(obs),
  }
}

///|
/// 实验室报告。
pub(all) struct LabReport {
  /// 每个向量的结果
  rows : Array[LabRow]
  /// 参与运行时
  engines : Array[String]
  /// 总向量数
  total : Int
  /// 返回值：通过数 / 可比较数
  result_pass : Int
  result_measured : Int
  /// trap：通过数 / 可比较数
  trap_pass : Int
  trap_measured : Int
  /// 账本：通过数 / 可比较数
  ledger_pass : Int
  ledger_measured : Int
  /// 执行错误数
  execution_errors : Int
}

///|
/// 汇总一个实验室结果。
pub fn summarize(rows : Array[LabRow], engines : Array[String]) -> LabReport {
  let mut rp = 0
  let mut rm = 0
  let mut tp = 0
  let mut tm = 0
  let mut lp = 0
  let mut lm = 0
  let mut ee = 0
  for row in rows {
    if row.result_cmp.is_pass() {
      rp = rp + 1
    }
    if row.result_cmp.is_measured() {
      rm = rm + 1
    }
    if row.result_cmp.is_error() {
      ee = ee + 1
    }
    if row.trap_cmp.is_pass() {
      tp = tp + 1
    }
    if row.trap_cmp.is_measured() {
      tm = tm + 1
    }
    if row.ledger_cmp.is_pass() {
      lp = lp + 1
    }
    if row.ledger_cmp.is_measured() {
      lm = lm + 1
    }
  }
  {
    rows,
    engines,
    total: rows.length(),
    result_pass: rp,
    result_measured: rm,
    trap_pass: tp,
    trap_measured: tm,
    ledger_pass: lp,
    ledger_measured: lm,
    execution_errors: ee,
  }
}

///|
/// 结论是否为执行错误。
pub fn Comparison::is_error(self : Comparison) -> Bool {
  match self {
    Comparison::ExecutionError => true
    _ => false
  }
}

///|
/// 退出码：执行错误 4；返回值、Trap 分类或账本任一不一致 3；其余 0。
///
/// **不可比较不算失败**：它是能力差异，不是计量不一致。
pub fn exit_code_of(r : LabReport) -> Int {
  if r.execution_errors > 0 {
    return 4
  }
  for row in r.rows {
    if row.result_cmp is Comparison::Mismatch ||
      row.trap_cmp is Comparison::Mismatch ||
      row.ledger_cmp is Comparison::Mismatch {
      return 3
    }
  }
  0
}
