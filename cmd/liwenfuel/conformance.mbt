///|
/// I-04 跨 Runtime Conformance Lab（路线图 §6 I-04）。
///
/// 把"engine-agnostic"从架构声明变成可持续验证的事实：
/// - **同一组向量**在多个运行时上执行；
/// - 比较**返回值**（Wasm 语义）与**可观测的 LIWENFuel 账本**（`__lf_fuel_get` / `__lf_status`）；
/// - 生成可追踪的**兼容性矩阵**，并显式标注账本差异（不静默忽略）。
///
/// 参与运行时：
/// - `wasm5`：通过 `LIWENFUEL_WASM5` 指向的 wasm5 CLI 执行（进程级）；
/// - `v8`：Node/V8 进程内执行（`script/v8_exec.mjs`），可在 trap 后读状态。
///
/// 能力差异是**明示**的：进程级 wasm5 在 trap 后读不到原实例的 status，
/// 因此其 `class` 可能是 `unclassified_trap`；V8 能给出真实分类。矩阵会如实
/// 呈现这一点，而不是假装两个运行时等价（与 R-02 契约一致）。
///
/// 向量格式与 `conform` 一致：`{ "module": "...", "invoke": "..." }`。

///|
/// 一个运行时对某向量的观测结果。
pub(all) struct LabObservation {
  /// 运行时名
  engine : String
  /// 是否成功取得观测
  ok : Bool
  /// 返回值文本
  result : String
  /// 是否 trap
  trapped : Bool
  /// 剩余燃料（`__lf_fuel_get`），`None` 表示不可得
  fuel : Int64?
  /// 状态码（`__lf_status`），`None` 表示不可得
  status : Int?
  /// 四态分类
  class : String
  /// 失败原因
  error : String
}

///|
/// 一个向量在实验室中的结果。
pub(all) struct LabRow {
  /// 向量文件名
  vector : String
  /// 观察结果
  obs : Array[LabObservation]
  /// 各运行时返回值是否一致（忽略账本）
  result_agree : Bool
  /// 各运行时账本（fuel/status/class）是否一致
  ledger_agree : Bool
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
  /// 返回值一致数
  result_agree : Int
  /// 账本一致数
  ledger_agree : Int
}

///|
/// `conformance` 子命令：跨运行时一致性实验室。
async fn cmd_conformance(argv : Array[String]) -> Int {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  let dir = match opts.vectors {
    Some(d) => d
    None => {
      eprintln("usage: liwenfuel conformance --vectors DIR [--json] [--report FILE]")
      return 1
    }
  }
  if !is_directory(dir) {
    eprintln("not a directory: " + dir)
    return 2
  }
  let wasm5_exe = @env.get_env_var("LIWENFUEL_WASM5")
  let engines : Array[String] = []
  if wasm5_exe is Some(_) {
    engines.push("wasm5")
  }
  let v8_ok = try {
    let _ = @process.collect_stdout("node", ["--version"])
    true
  } catch {
    _ => false
  }
  if v8_ok {
    engines.push("v8")
  }
  if engines.length() < 2 {
    eprintln("conformance lab needs at least two runtimes: set LIWENFUEL_WASM5 and install node")
    return 4
  }
  let files = list_files_with_suffix(dir, ".json")
  if files.length() == 0 {
    eprintln("no .json vectors in " + dir)
    return 2
  }
  let rows : Array[LabRow] = []
  let mut result_agree = 0
  let mut ledger_agree = 0
  for f in files {
    let path = dir + "/" + f
    let text = match read_input_or_stdin(path) {
      Some(b) => @utf8.decode_lossy(b)
      None => continue
    }
    let mod_name = json_get_string(text, "module").unwrap_or("")
    let invoke = json_get_string(text, "invoke").unwrap_or("run")
    if mod_name == "" {
      continue
    }
    let module_path = dir + "/" + mod_name
    let obs : Array[LabObservation] = []
    for eng in engines {
      let o = if eng == "wasm5" {
        observe_wasm5(wasm5_exe.unwrap_or(""), module_path, invoke)
      } else {
        observe_v8(module_path, invoke)
      }
      obs.push(o)
    }
    let ra = observations_agree(obs, true)
    let la = observations_agree(obs, false)
    if ra {
      result_agree = result_agree + 1
    }
    if la {
      ledger_agree = ledger_agree + 1
    }
    rows.push({ vector: f, obs, result_agree: ra, ledger_agree: la })
  }
  let report : LabReport = {
    rows,
    engines,
    total: rows.length(),
    result_agree,
    ledger_agree,
  }
  if opts.json {
    println(conformance_json(report))
  } else {
    print_conformance_matrix(report)
  }
  match opts.report {
    Some(rp) => {
      let _ = write_text_atomic(rp, conformance_json(report))
    }
    None => ()
  }
  // 退出码：任一向量返回值不一致即 3。
  if report.result_agree == report.total {
    0
  } else {
    3
  }
}

///|
/// 在 wasm5 CLI 上执行一个向量（进程级）。
async fn observe_wasm5(exe : String, module_path : String, invoke : String) -> LabObservation {
  let (code, out) = @process.collect_stdout(exe, [module_path, "--invoke", invoke])
  let text = trim_ws(out.text())
  let trapped = code != 0 || text.contains("Unreachable")
  // 进程级：trap 后无法在原实例上读状态（新进程 = 新实例），分类一律
  // unclassified（与 R-02 一致）。但剩余燃料可以另起进程读导出，
  // 它反映的是该模块**调用后**的账本（若模块自带预算），可供对照。
  let fuel = read_wasm5_i64(exe, module_path, "__lf_fuel_get")
  let status = match read_wasm5_i64(exe, module_path, "__lf_status") {
    Some(v) => Some(v.to_int())
    None => None
  }
  let class = if trapped {
    "unclassified_trap"
  } else {
    "completed"
  }
  {
    engine: "wasm5",
    ok: code == 0,
    result: if trapped { "" } else { text },
    trapped,
    fuel,
    status,
    class,
    error: if code == 0 { "" } else { "exit " + code.to_string() },
  }
}

///|
/// 在 wasm5 CLI 上调用一个 i64 导出，解析其十进制输出。
async fn read_wasm5_i64(exe : String, module_path : String, name : String) -> Int64? {
  let (code, out) = @process.collect_stdout(exe, [module_path, "--invoke", name])
  if code != 0 {
    return None
  }
  parse_i64_text(trim_ws(out.text()))
}

///|
/// 在 V8 进程内执行一个向量（复用 `script/v8_exec.mjs`）。
async fn observe_v8(module_path : String, invoke : String) -> LabObservation {
  // 预算口径：沿用环境变量 LF_BUDGET（默认与模块无关的固定大值）。
  // 与 wasm5 侧"模块自带 start-fuel"不是同一口径，矩阵会如实显示差异。
  let (code, out) = @process.collect_stdout("node", [
    "script/v8_exec.mjs", module_path, invoke,
  ])
  if code != 0 {
    return {
      engine: "v8", ok: false, result: "", trapped: false,
      fuel: None, status: None, class: "", error: "node exited " + code.to_string(),
    }
  }
  let text = out.text()
  let ok = json_get_bool(text, "ok").unwrap_or(false)
  if !ok {
    return {
      engine: "v8", ok: false, result: "", trapped: false,
      fuel: None, status: None, class: "",
      error: json_get_string(text, "error").unwrap_or("v8 error"),
    }
  }
  let trapped = json_get_bool(text, "trapped").unwrap_or(false)
  // `result` 可能是数字、字符串 "n/a" 或 null；统一成文本。
  let result = extract_scalar(text, "result")
  let fuel = match extract_scalar(text, "fuel") {
    "null" | "" => None
    v => parse_i64_text(v)
  }
  let status = match extract_scalar(text, "status") {
    "null" | "" => None
    v => parse_i64_text(v).map(fn(x) { x.to_int() })
  }
  {
    engine: "v8",
    ok: true,
    result,
    trapped,
    fuel,
    status,
    class: classify_lab(trapped, status),
    error: "",
  }
}

///|
/// 四态分类（与引擎侧 `classify` 同口径）。
fn classify_lab(trapped : Bool, status : Int?) -> String {
  if !trapped {
    return "completed"
  }
  match status {
    Some(1) => "fuel_exhausted"
    Some(0) => "guest_trap"
    _ => "unclassified_trap"
  }
}

///|
/// 观测结果是否一致；`by_result` 为真时比返回值，否则比账本。
fn observations_agree(obs : Array[LabObservation], by_result : Bool) -> Bool {
  if obs.length() < 2 {
    return true
  }
  let mut first = true
  let mut sig_result = ""
  let mut sig_ledger = ""
  for o in obs {
    if !o.ok && !by_result {
      // 账本比较时允许某侧不可得（如进程级 wasm5），记为占位。
      ()
    }
    let sr = o.result + "|" + o.trapped.to_string()
    let sl = o.class + "|" + (match o.fuel {
      Some(f) => f.to_string()
      None => "?"
    }) + "|" + (match o.status {
      Some(s) => s.to_string()
      None => "?"
    })
    if first {
      sig_result = sr
      sig_ledger = sl
      first = false
    } else {
      let hit = if by_result { sr == sig_result } else { sl == sig_ledger }
      if !hit {
        return false
      }
    }
  }
  true
}

///|
/// 去掉首尾空白。
fn trim_ws(s : String) -> String {
  let mut start = 0
  let mut end = s.length()
  while start < end {
    let c = s[start].to_int()
    if c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D {
      start = start + 1
    } else {
      break
    }
  }
  while end > start {
    let c = s[end - 1].to_int()
    if c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D {
      end = end - 1
    } else {
      break
    }
  }
  s[start:end].to_owned()
}

///|
/// 打印兼容性矩阵（人读）。
fn print_conformance_matrix(r : LabReport) -> Unit {
  println("conformance lab: " + r.total.to_string() + " vectors, engines: " + join(r.engines, ", "))
  println("")
  let b = StringBuilder()
  b.write_string("| vector |")
  for e in r.engines {
    b.write_string(" " + e + " result | " + e + " fuel | " + e + " status | " + e + " class |")
  }
  b.write_string(" result-agree | ledger-agree |")
  println(b.to_string())
  let sep = StringBuilder()
  sep.write_string("| --- |")
  for _ in r.engines {
    sep.write_string(" --- | --- | --- | --- |")
  }
  sep.write_string(" --- | --- |")
  println(sep.to_string())
  for row in r.rows {
    let line = StringBuilder()
    line.write_string("| " + row.vector + " |")
    for o in row.obs {
      line.write_string(" " + disp(o.result) + " | " +
        (match o.fuel {
          Some(f) => f.to_string()
          None => "?"
        }) + " | " +
        (match o.status {
          Some(s) => s.to_string()
          None => "?"
        }) + " | " + disp(o.class) + " |")
    }
    line.write_string(" " + (if row.result_agree { "yes" } else { "NO" }) + " | " +
      (if row.ledger_agree { "yes" } else { "NO" }) + " |")
    println(line.to_string())
  }
  println("")
  println("result agreement: " + r.result_agree.to_string() + "/" + r.total.to_string() +
    "  ledger agreement: " + r.ledger_agree.to_string() + "/" + r.total.to_string())
  if r.ledger_agree < r.total {
    println("note: ledger disagreement reflects runtime/adapter capability differences (see R-02), not silently ignored.")
  }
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
/// 空值占位。
fn disp(s : String) -> String {
  if s == "" {
    "n/a"
  } else {
    s
  }
}

///|
/// 兼容性矩阵的 JSON 形式（机器可读、确定性键序）。
fn conformance_json(r : LabReport) -> String {
  let w = StringBuilder()
  w.write_string("{\n")
  w.write_string("  \"spec\": \"LFS-1\",\n")
  w.write_string("  \"engines\": [")
  let mut i = 0
  for e in r.engines {
    if i > 0 {
      w.write_string(", ")
    }
    w.write_string(json_q(e))
    i = i + 1
  }
  w.write_string("],\n")
  w.write_string("  \"total\": " + r.total.to_string() + ",\n")
  w.write_string("  \"result_agree\": " + r.result_agree.to_string() + ",\n")
  w.write_string("  \"ledger_agree\": " + r.ledger_agree.to_string() + ",\n")
  w.write_string("  \"vectors\": [\n")
  let mut k = 0
  for row in r.rows {
    w.write_string("    { \"vector\": " + json_q(row.vector) + ", \"result_agree\": " +
      row.result_agree.to_string() + ", \"ledger_agree\": " + row.ledger_agree.to_string() +
      ", \"observations\": [")
    let mut j = 0
    for o in row.obs {
      if j > 0 {
        w.write_string(", ")
      }
      w.write_string("{ \"engine\": " + json_q(o.engine) + ", \"ok\": " + o.ok.to_string() +
        ", \"result\": " + json_q(o.result) + ", \"trapped\": " + o.trapped.to_string() +
        ", \"fuel\": " + (match o.fuel {
          Some(f) => f.to_string()
          None => "null"
        }) + ", \"status\": " + (match o.status {
          Some(s) => s.to_string()
          None => "null"
        }) + ", \"class\": " + json_q(o.class) + ", \"error\": " + json_q(o.error) + " }")
      j = j + 1
    }
    w.write_string("] }")
    if k < r.rows.length() - 1 {
      w.write_string(",")
    }
    w.write_string("\n")
    k = k + 1
  }
  w.write_string("  ]\n")
  w.write_string("}\n")
  w.to_string()
}

///|
/// 从扁平 JSON 中抽取某键的标量文本（数字原样、字符串去引号、null → "null"）。
fn extract_scalar(s : String, key : String) -> String {
  let needle = "\"" + key + "\":"
  match find_sub_str(s, needle) {
    Some(start) => {
      let mut from = start + needle.length()
      // 跳过空白
      while from < s.length() && (s[from].to_int() == 0x20) {
        from = from + 1
      }
      if from >= s.length() {
        return "null"
      }
      let c = s[from].to_int()
      if c == 0x22 {
        // 字符串
        match find_char_str(s, from + 1, 0x22) {
          Some(end) => s[from + 1:end].to_owned()
          None => "null"
        }
      } else {
        // 数字 / null / true / false
        let mut end = from
        while end < s.length() {
          let d = s[end].to_int()
          if d == 0x2C || d == 0x7D || d == 0x20 {
            break
          }
          end = end + 1
        }
        s[from:end].to_owned()
      }
    }
    None => "null"
  }
}

///|
/// 子串查找。
fn find_sub_str(s : String, needle : String) -> Int? {
  if needle.length() == 0 {
    return Some(0)
  }
  let limit = s.length() - needle.length()
  let mut i = 0
  while i <= limit {
    let mut k = 0
    let mut ok = true
    while k < needle.length() {
      if s[i + k] != needle[k] {
        ok = false
        break
      }
      k = k + 1
    }
    if ok {
      return Some(i)
    }
    i = i + 1
  }
  None
}

///|
/// 从 `from` 起查找给定码元的字符。
fn find_char_str(s : String, from : Int, ch : Int) -> Int? {
  let want = ch.to_uint16()
  let mut i = from
  while i < s.length() {
    if s[i] == want {
      return Some(i)
    }
    i = i + 1
  }
  None
}

///|
/// 解析十进制 i64。
fn parse_i64_text(s : String) -> Int64? {
  if s.length() == 0 {
    return None
  }
  let mut i = 0
  let mut neg = false
  if s[0].to_int() == 0x2D {
    neg = true
    i = 1
  }
  if i >= s.length() {
    return None
  }
  let mut v : Int64 = 0L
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
