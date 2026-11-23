///|
/// 子进程引擎适配器（ADR-011：S1 未确认 wasm5 可作库使用，故走子进程）。
///
/// 只处理 native：要求本机存在 wasm5 CLI。引擎不可用时调用方应把相关
/// 测试标记为 skipped。
///
/// 能力声明：每次调用新起进程 ⇒ `ProcessPerCall` ⇒ **不能**可靠分类 trap
/// （路线图 R-02 / Phase 4）。
pub struct ProcessEngine {
  /// wasm5 可执行文件路径
  wasm5_path : String
}

///|
/// 本适配器的能力声明。
pub fn ProcessEngine::info(self : ProcessEngine) -> AdapterInfo {
  let _ = self
  {
    name: "wasm5",
    capability: AdapterCapability::ProcessPerCall,
    version: "0.1.1",
  }
}

///|
/// 新建适配器。
pub fn ProcessEngine::new(wasm5_path : String) -> ProcessEngine {
  { wasm5_path, }
}

///|
/// 一次调用的文本结果。
pub(all) struct InvokeResult {
  /// 进程退出码
  exit_code : Int
  /// 标准输出
  stdout : String
  /// 标准错误
  stderr : String
}

///|
/// 执行 `wasm5 <module> --invoke <name> [args]` 并收集输出。
pub async fn ProcessEngine::invoke(
  self : ProcessEngine,
  module_path : String,
  func : String,
  args : Array[String],
) -> InvokeResult {
  let argv : Array[String] = []
  argv.push(module_path)
  argv.push("--invoke")
  argv.push(func)
  for a in args {
    argv.push(a)
  }
  let (code, out) = @process.collect_stdout(self.wasm5_path, argv)
  { exit_code: code, stdout: out.text(), stderr: "" }
}

///|
/// 调用 `__lf_fuel_get`，解析返回的十进制 i64。
pub async fn ProcessEngine::fuel_get(self : ProcessEngine, module_path : String) -> Int64? {
  let r = self.invoke(module_path, "__lf_fuel_get", [])
  if r.exit_code != 0 {
    return None
  }
  parse_decimal_i64(trim_ws(r.stdout))
}

///|
/// 调用 `__lf_status`，解析返回的十进制 i32。
pub async fn ProcessEngine::status(self : ProcessEngine, module_path : String) -> Int? {
  let r = self.invoke(module_path, "__lf_status", [])
  if r.exit_code != 0 {
    return None
  }
  match parse_decimal_i64(trim_ws(r.stdout)) {
    Some(v) => Some(v.to_int())
    None => None
  }
}

///|
/// 去掉首尾空白。
fn trim_ws(s : String) -> String {
  let mut start = 0
  let mut end = s.length()
  while start < end && is_ws(s[start]) {
    start = start + 1
  }
  while end > start && is_ws(s[end - 1]) {
    end = end - 1
  }
  s[start:end].to_owned()
}

///|
/// 是否空白字符（UTF-16 码元）。
fn is_ws(cu : UInt16) -> Bool {
  match cu.to_int() {
    0x20 | 0x09 | 0x0A | 0x0D => true
    _ => false
  }
}

///|
/// 解析十进制 i64。
pub fn parse_decimal_i64(s : String) -> Int64? {
  let mut v : Int64 = 0L
  let mut i = 0
  let mut neg = false
  if s.length() > 0 && s[0].to_int() == 0x2D {
    neg = true
    i = 1
  }
  if i >= s.length() {
    return None
  }
  while i < s.length() {
    let c = s[i].to_int()
    if c < 0x30 || c > 0x39 {
      return None
    }
    v = v * 10L + Int64::from_int(c - 0x30)
    i = i + 1
  }
  Some(if neg { -v } else { v })
}

///|
/// 执行一次预算调用并分类（路线图 R-02）。
///
/// **进程级适配器的分类边界**：本适配器每次调用都新起进程、新实例。trap 之后
/// 能读到的 `__lf_status` 属于一个**全新实例**（其 `G_STATUS` 初值为 0），而不是
/// 发生 trap 的那个实例。把它当成 0 会把燃料耗尽误分类为业务 trap——这正是
/// R-02 禁止的猜测。因此这里对任何 trap 都返回 `UnclassifiedTrap`：诚实地说
/// “当前适配器无法可靠分类”。要区分耗尽与业务 trap，需要能在**同一实例**上
/// trap 后读状态的适配器（库内嵌），见 `classify` 的四态定义。
pub async fn ProcessEngine::invoke_classified(
  self : ProcessEngine,
  module_path : String,
  func : String,
  args : Array[String],
) -> BudgetOutcome {
  let r = self.invoke(module_path, func, args)
  let trapped = r.exit_code != 0 || r.stdout.contains("Unreachable")
  // 进程级适配器无法观测 trap 实例的状态：一律 None ⇒ UnclassifiedTrap。
  let status : Int? = None
  {
    class: classify_for(self.info().capability, trapped, status),
    exit_code: r.exit_code,
    stdout: r.stdout,
    status,
  }
}
