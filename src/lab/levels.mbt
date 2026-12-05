///|
/// C0–C4 一致性分级（I-04，第二轮基线决策 §四）。
///
/// 五个等级各自回答一个不同的问题，**不合并成一个总的 pass**：
///
/// | 等级 | 问题 |
/// | --- | --- |
/// | C0 Binary acceptance | 两个引擎都能加载原模块与插桩模块吗？不支持的特性是否按规范拒绝？ |
/// | C1 Guest semantics | 返回值、是否 trap、trap 分类、guest 可观察状态一致吗？ |
/// | C2 Fuel ledger | 同一实例上的初始/消耗/剩余 Fuel 与最终状态一致吗？ |
/// | C3 Exhaustion semantics | 刚好够 / 少 1 / 为 0 / 分支后耗尽 / lazy 检查点前后耗尽的行为符合规范吗？ |
/// | C4 Dynamic-cost vectors | 0/1/小/中/大/边界规模下，动态成本是否等于 cost model 的确定性公式？ |
///
/// 判定是五态，而不是布尔。关键规则（决策 §四"必须落实"）：
/// **SKIP 不能算作 PASSED。** `NOT_APPLICABLE`（适配器没有该能力）与
/// `NOT_COMPARABLE`（有观测但不在同一语义下）同样不算通过，且都不进入
/// 通过率分母。
///
/// 每一级的可执行性由**适配器能力位**决定（I-06），不由运行时名字推断。

///|
/// 一个等级的判定结果。
pub(all) enum Verdict {
  /// 执行且通过
  Pass
  /// 执行且失败
  Fail
  /// 因缺少向量/环境而未执行（**不算通过**）
  Skip
  /// 适配器不具备该级所需能力（**不算通过**）
  NotApplicable
  /// 有观测，但双方不在同一语义下，无法比较（**不算通过**）
  NotComparable
}

///|
/// 判定名（写入报告，必须稳定）。
pub fn Verdict::name(self : Verdict) -> String {
  match self {
    Verdict::Pass => "PASS"
    Verdict::Fail => "FAIL"
    Verdict::Skip => "SKIP"
    Verdict::NotApplicable => "NOT_APPLICABLE"
    Verdict::NotComparable => "NOT_COMPARABLE"
  }
}

///|
/// 判定是否算通过。只有 `Pass` 算——这条规则要显式可查，不能靠调用方自觉。
pub fn Verdict::is_pass(self : Verdict) -> Bool {
  match self {
    Verdict::Pass => true
    _ => false
  }
}

///|
/// 判定是否进入分母（有确定结论）。
pub fn Verdict::is_measured(self : Verdict) -> Bool {
  match self {
    Verdict::Pass => true
    Verdict::Fail => true
    _ => false
  }
}

///|
/// 五个等级。
pub(all) enum Level {
  /// 二进制接受
  C0
  /// Guest 语义
  C1
  /// Fuel 账本
  C2
  /// 耗尽语义
  C3
  /// 动态成本向量
  C4
}

///|
/// 等级名。
pub fn Level::name(self : Level) -> String {
  match self {
    Level::C0 => "C0"
    Level::C1 => "C1"
    Level::C2 => "C2"
    Level::C3 => "C3"
    Level::C4 => "C4"
  }
}

///|
/// 等级标题（报告用）。
pub fn Level::title(self : Level) -> String {
  match self {
    Level::C0 => "binary acceptance"
    Level::C1 => "guest semantics"
    Level::C2 => "fuel ledger"
    Level::C3 => "exhaustion semantics"
    Level::C4 => "dynamic-cost vectors"
  }
}

///|
/// 一个等级的结果。
pub(all) struct LevelResult {
  /// 等级
  level : Level
  /// 判定
  verdict : Verdict
  /// 通过的向量数
  passed : Int
  /// 有确定结论的向量数（分母）
  measured : Int
  /// 说明（为什么 skip/not_applicable/not_comparable，或失败细节）
  detail : String
}

///|
/// 分级报告。
pub(all) struct LeveledReport {
  /// 参与运行时
  engines : Array[String]
  /// 每级结果（按 C0..C4 顺序）
  levels : Array[LevelResult]
}

///|
/// 由"通过数 / 有结论数"得到判定。
///
/// 分母为 0 时不能返回 Pass——那是"没测"，必须由调用方给出 Skip 或
/// NotApplicable 并说明原因。这里返回 Skip 作为安全默认。
pub fn verdict_of(passed : Int, measured : Int) -> Verdict {
  if measured == 0 {
    Verdict::Skip
  } else if passed == measured {
    Verdict::Pass
  } else {
    Verdict::Fail
  }
}

///|
/// 汇总所有等级：整体是否通过。任一级不是 Pass 即不通过（SKIP 也不算）。
pub fn LeveledReport::all_pass(self : LeveledReport) -> Bool {
  for r in normalize_levels(self.levels) {
    if !r.verdict.is_pass() {
      return false
    }
  }
  true
}

///|
/// 按 C0..C4 顺序整理（缺的级补 `Skip` 并注明未运行）。
pub fn normalize_levels(results : Array[LevelResult]) -> Array[LevelResult] {
  let order = [Level::C0, Level::C1, Level::C2, Level::C3, Level::C4]
  let out : Array[LevelResult] = []
  for want in order {
    let mut hit : LevelResult? = None
    for r in results {
      if same_level(r.level, want) {
        hit = Some(r)
      }
    }
    match hit {
      Some(r) => out.push(r)
      None =>
        out.push({
          level: want,
          verdict: Verdict::Skip,
          passed: 0,
          measured: 0,
          detail: "not run",
        })
    }
  }
  out
}

///|
/// 两个等级是否相同（枚举按结构比较）。
fn same_level(a : Level, b : Level) -> Bool {
  match (a, b) {
    (Level::C0, Level::C0) => true
    (Level::C1, Level::C1) => true
    (Level::C2, Level::C2) => true
    (Level::C3, Level::C3) => true
    (Level::C4, Level::C4) => true
    _ => false
  }
}

///|
/// 渲染分级报告（人读）：每级一行，末尾给出总结论。
///
/// 这是决策 §四要求的输出形态：`C0: PASS`、`C2: NOT_COMPARABLE` 等，
/// 而不是一个笼统的 `conformance: true`。
pub fn LeveledReport::render(self : LeveledReport) -> String {
  let levels = normalize_levels(self.levels)
  let b = StringBuilder()
  b.write_string("conformance levels: " + self.engines.length().to_string() +
    " runtime(s): " + join(self.engines, ", ") + "\n")
  b.write_string("\n")
  for r in levels {
    let counts = if r.measured > 0 {
      " (" + r.passed.to_string() + "/" + r.measured.to_string() + ")"
    } else {
      ""
    }
    b.write_string(r.level.name() + ": " + r.verdict.name() + counts + "  " +
      r.level.title())
    if r.detail != "" {
      b.write_string(" — " + r.detail)
    }
    b.write_string("\n")
  }
  b.write_string("\n")
  if self.all_pass() {
    b.write_string("overall: PASS (all five levels passed)\n")
  } else {
    b.write_string("overall: NOT PASS — a level that is FAIL, SKIP, NOT_APPLICABLE or\n")
    b.write_string("         NOT_COMPARABLE is not a pass. SKIP never counts as PASS.\n")
  }
  b.to_string()
}

///|
/// 渲染分级报告的 JSON 形式。
pub fn LeveledReport::render_json(self : LeveledReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": \"report-v1\",\n")
  b.write_string("  \"spec\": \"LFS-1\",\n")
  b.write_string("  \"engines\": [")
  let mut i = 0
  for e in self.engines {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(e))
    i = i + 1
  }
  b.write_string("],\n")
  b.write_string("  \"all_pass\": " + (if self.all_pass() { "true" } else { "false" }) + ",\n")
  b.write_string("  \"levels\": [\n")
  let levels = normalize_levels(self.levels)
  let mut k = 0
  for r in levels {
    b.write_string("    { \"level\": " + json_q(r.level.name()) +
      ", \"title\": " + json_q(r.level.title()) +
      ", \"verdict\": " + json_q(r.verdict.name()) +
      ", \"passed\": " + r.passed.to_string() +
      ", \"measured\": " + r.measured.to_string() +
      ", \"detail\": " + json_q(r.detail) + " }")
    if k < levels.length() - 1 {
      b.write_string(",")
    }
    b.write_string("\n")
    k = k + 1
  }
  b.write_string("  ]\n")
  b.write_string("}\n")
  b.to_string()
}

///|
/// 拼接字符串数组。
fn join(xs : Array[String], sep : String) -> String {
  let b = StringBuilder()
  let mut i = 0
  for x in xs {
    if i > 0 {
      b.write_string(sep)
    }
    b.write_string(x)
    i = i + 1
  }
  b.to_string()
}

///|
/// 最小 JSON 字符串转义。
fn json_q(s : String) -> String {
  let b = StringBuilder()
  b.write_char('"')
  for i in 0..<s.length() {
    let cu = s[i]
    match cu.to_int() {
      0x22 => b.write_string("\\\"")
      0x5C => b.write_string("\\\\")
      0x0A => b.write_string("\\n")
      0x0D => b.write_string("\\r")
      0x09 => b.write_string("\\t")
      _ => b.write_char(cu.to_int().unsafe_to_char())
    }
  }
  b.write_char('"')
  b.to_string()
}
