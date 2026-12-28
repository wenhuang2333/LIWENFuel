///|
/// wasmoon 子进程适配器（ADR-011 的第二运行时，Doc 08 §2.1）。
///
/// `wasmoon run --no-jit` 每次调用新起进程，因此与 `ProcessEngine` 一样
/// 属于 `ProcessPerCall`。wasmoon CLI 不暴露燃料账本或 `__lf_status`，
/// 所以本适配器只提供语义执行；预算、后置账本与 Trap 分类能力位全部为
/// 假，分类结果只能是 `UnclassifiedTrap`。
///
/// 本文件修复 1213 报告 N-05 的三处缺陷：
/// 1. 同时捕获 stdout 与 stderr；
/// 2. 动态探测 `wasmoon --version`，不再硬编码版本；
/// 3. 诚实声明“不能分类 Trap”，不伪造能力。

///|
/// wasmoon 适配器。
pub struct WasmoonEngine {
  /// wasmoon 可执行文件路径
  wasmoon_path : String
}

///|
/// 新建适配器。
pub fn WasmoonEngine::new(wasmoon_path : String) -> WasmoonEngine {
  { wasmoon_path, }
}

///|
/// 同步能力声明。版本无法在同步上下文里探测，因此明确写 `"unknown"`；
/// 需要真实版本时用 [`WasmoonEngine::info_probed`]。
pub fn WasmoonEngine::info(self : WasmoonEngine) -> AdapterInfo {
  let _ = self
  {
    name: "wasmoon",
    capability: AdapterCapability::NoBudget,
    version: "unknown",
  }
}

///|
/// 可执行文件是否存在。空路径直接视为不可用。
pub async fn WasmoonEngine::is_available(self : WasmoonEngine) -> Bool {
  if self.wasmoon_path == "" {
    return false
  }
  try @fs.exists(self.wasmoon_path) catch {
    _ => false
  } noraise {
    v => v
  }
}

///|
/// 运行 `wasmoon --version` 并解析真实版本号。
///
/// 二进制不存在、无法执行或输出里找不到版本标记时返回 `None`，
/// 绝不回退到硬编码的 `"0.22.0"`。
pub async fn WasmoonEngine::probe_version(self : WasmoonEngine) -> String? {
  if !self.is_available() {
    return None
  }
  let (code, out, err) = @process.collect_output(self.wasmoon_path, [
    "--version",
  ])
  if code != 0 {
    return None
  }
  let text = if out.text() != "" { out.text() } else { err.text() }
  extract_version_token(text)
}

///|
/// 探测后的能力声明。探测失败时版本为 `"unknown"`。
pub async fn WasmoonEngine::info_probed(self : WasmoonEngine) -> AdapterInfo {
  let version = match self.probe_version() {
    Some(v) => v
    None => "unknown"
  }
  { name: "wasmoon", capability: AdapterCapability::NoBudget, version, }
}

///|
/// 执行 `wasmoon run --no-jit <module> --invoke <name> [--arg <value>]`
/// 并同时收集 stdout 与 stderr。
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
  { exit_code: code, stdout: out.text(), stderr: err.text(), }
}

///|
/// 执行一次调用并按能力位分类。
///
/// Trap 识别优先检查 stderr（与 `script/wasmoon_crosscheck_test.py` 一致），
/// 再兜底 stdout。wasmoon 无同实例执行、无预算、无后置账本，因此任何
/// 非零退出或 `Error:` 输出都记为 `UnclassifiedTrap`。
pub async fn WasmoonEngine::invoke_classified(
  self : WasmoonEngine,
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

///|
/// 文本是否包含 wasmoon 的错误标记。
fn error_marker(text : String) -> Bool {
  let t = text.trim()
  t.has_prefix("Error:") ||
  t.has_prefix("error:") ||
  t.contains("Error:") ||
  t.contains("error:")
}

///|
/// 取第一行非空文本。
fn first_nonempty_line(text : String) -> String {
  let t = text.trim()
  let mut end = 0
  while end < t.length() {
    let c = t[end].to_int()
    if c == 0x0A || c == 0x0D {
      break
    }
    end = end + 1
  }
  t[0:end].to_owned()
}

///|
/// 从版本输出中提取带数字的版本 token（去掉可选的前导 `v`）。
///
/// 例如 `wasmoon 0.22.0` → `"0.22.0"`，`wasmtime-cli v24.0.0` → `"24.0.0"`。
fn extract_version_token(text : String) -> String? {
  let line = first_nonempty_line(text)
  let n = line.length()
  let mut i = 0
  while i < n {
    while i < n && is_space_code(line[i].to_int()) {
      i = i + 1
    }
    let start = i
    while i < n && !is_space_code(line[i].to_int()) {
      i = i + 1
    }
    if i > start {
      let token = line[start:i].to_owned()
      if token_has_digit(token) {
        if token.length() > 1 {
          let c = token[0].to_int()
          let c1 = token[1].to_int()
          if (c == 0x76 || c == 0x56) && c1 >= 0x30 && c1 <= 0x39 { // v1 / V1
            return Some(token[1:].to_owned())
          }
        }
        if token.contains(".") {
          return Some(token)
        }
      }
    }
  }
  None
}

///|
/// 是否 ASCII 空白。
fn is_space_code(c : Int32) -> Bool {
  c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D
}

///|
/// token 是否含十进制数字。
fn token_has_digit(token : String) -> Bool {
  let mut i = 0
  while i < token.length() {
    let c = token[i].to_int()
    if c >= 0x30 && c <= 0x39 {
      return true
    }
    i = i + 1
  }
  false
}
