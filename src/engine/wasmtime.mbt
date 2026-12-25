///|
/// wasmtime 子进程适配器（Doc 08 §2.2 的可选第四引擎）。
///
/// `wasmtime run --invoke <func> <module> [args]` 每次调用新起进程，
/// 因此与 wasm5 / wasmoon 一样属于 `ProcessPerCall`。它只用于跨引擎
/// 一致性对照：不暴露同实例燃料账本或 `__lf_status`，分类结果只能是
/// `UnclassifiedTrap`。
///
/// 版本通过 `wasmtime --version` 动态探测；二进制不可用时明确不可用，
/// 不伪造版本号。

///|
/// wasmtime 适配器。
pub struct WasmtimeEngine {
  /// wasmtime 可执行文件路径
  wasmtime_path : String
}

///|
/// 新建适配器。
pub fn WasmtimeEngine::new(wasmtime_path : String) -> WasmtimeEngine {
  { wasmtime_path, }
}

///|
/// 同步能力声明。真实版本用 [`WasmtimeEngine::info_probed`]。
pub fn WasmtimeEngine::info(self : WasmtimeEngine) -> AdapterInfo {
  let _ = self
  {
    name: "wasmtime",
    capability: AdapterCapability::ProcessPerCall,
    version: "unknown",
  }
}

///|
/// 可执行文件是否存在。
pub async fn WasmtimeEngine::is_available(self : WasmtimeEngine) -> Bool {
  if self.wasmtime_path == "" {
    return false
  }
  try @fs.exists(self.wasmtime_path) catch {
    _ => false
  } noraise {
    v => v
  }
}

///|
/// 运行 `wasmtime --version` 并解析真实版本号；不可用时返回 `None`。
pub async fn WasmtimeEngine::probe_version(self : WasmtimeEngine) -> String? {
  if !self.is_available() {
    return None
  }
  let (code, out, err) = @process.collect_output(self.wasmtime_path, ["--version"])
  if code != 0 {
    return None
  }
  let text = if out.text() != "" { out.text() } else { err.text() }
  extract_version_token(text)
}

///|
/// 探测后的能力声明。
pub async fn WasmtimeEngine::info_probed(self : WasmtimeEngine) -> AdapterInfo {
  let version = match self.probe_version() {
    Some(v) => v
    None => "unknown"
  }
  {
    name: "wasmtime",
    capability: AdapterCapability::ProcessPerCall,
    version,
  }
}

///|
/// 执行 `wasmtime run --invoke <func> <module> [args]`，同时捕获 stdout/stderr。
pub async fn WasmtimeEngine::invoke(
  self : WasmtimeEngine,
  module_path : String,
  func : String,
  args : Array[String],
) -> InvokeResult {
  let argv : Array[String] = ["run", "--invoke", func, module_path]
  for a in args {
    argv.push(a)
  }
  let (code, out, err) = @process.collect_output(self.wasmtime_path, argv)
  { exit_code: code, stdout: out.text(), stderr: err.text() }
}

///|
/// 执行一次调用并按能力位分类。进程级适配器无法观测 trap 实例状态，
/// 因此任何 trap 都是 `UnclassifiedTrap`。
pub async fn WasmtimeEngine::invoke_classified(
  self : WasmtimeEngine,
  module_path : String,
  func : String,
  args : Array[String],
) -> BudgetOutcome {
  let r = self.invoke(module_path, func, args)
  let trapped = r.exit_code != 0 ||
    error_marker(r.stderr) ||
    error_marker(r.stdout)
  {
    class: classify_for(self.info().capability, trapped, None),
    exit_code: r.exit_code,
    stdout: r.stdout,
    status: None,
  }
}
