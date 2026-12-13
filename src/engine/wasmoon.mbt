///|
/// wasmoon 子进程适配器（ADR-011 的第二运行时）。
///
/// `wasmoon run --no-jit` 每次调用新起进程，因此与 `ProcessEngine` 一样
/// 属于 `ProcessPerCall`。wasmoon CLI 不暴露燃料账本或 `__lf_status`，
/// 所以本适配器只提供语义执行；预算、后置账本与 Trap 分类能力位全部为
/// 假，分类结果只能是 `UnclassifiedTrap`。
pub struct WasmoonEngine {
  /// wasmoon 可执行文件路径
  wasmoon_path : String
}

///|
/// 本适配器的能力声明。
pub fn WasmoonEngine::info(self : WasmoonEngine) -> AdapterInfo {
  let _ = self
  {
    name: "wasmoon",
    capability: AdapterCapability::NoBudget,
    version: "0.22.0",
  }
}

///|
/// 新建适配器。
pub fn WasmoonEngine::new(wasmoon_path : String) -> WasmoonEngine {
  { wasmoon_path, }
}

///|
/// 执行 `wasmoon run --no-jit <module> --invoke <name> [--arg <value>]` 并同时收集 stdout 与 stderr。
pub async fn WasmoonEngine::invoke(
  self : WasmoonEngine,
  module_path : String,
  func : String,
  args : Array[String],
) -> InvokeResult {
  let argv : Array[String] = ["run", "--no-jit", module_path, "--invoke", func]
  for a in args {
    argv.push("--arg")
    argv.push(a)
  }
  let (code, out, err) = @process.collect_output(self.wasmoon_path, argv)
  { exit_code: code, stdout: out.text(), stderr: err.text() }
}

///|
/// 执行一次调用并按能力位分类。wasmoon 无同实例执行、无预算、无后置
/// 账本，因此任何非零退出或 `Error:` 输出（stdout/stderr）都记为 `UnclassifiedTrap`。
pub async fn WasmoonEngine::invoke_classified(
  self : WasmoonEngine,
  module_path : String,
  func : String,
  args : Array[String],
) -> BudgetOutcome {
  let r = self.invoke(module_path, func, args)
  let trapped = r.exit_code != 0 ||
    r.stdout.trim().has_prefix("Error:") ||
    r.stderr.trim().has_prefix("Error:")
  {
    class: classify_for(self.info().capability, trapped, None),
    exit_code: r.exit_code,
    stdout: r.stdout,
    status: None,
  }
}
