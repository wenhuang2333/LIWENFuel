///|
/// I-04 跨 Runtime Conformance Lab 的 CLI 包装（路线图 §6 I-04；
/// 第二轮基线 R-02、R-03、§4）。
///
/// 可比较性模型在 `src/lab`（纯函数、有单测）；本文件只做 IO：
/// 逐个向量在两个运行时上取观测，交给 `@lab` 判定，再渲染报告。
///
/// 关键约束（都在 `@lab` 里被测试固定）：
/// - 进程级适配器的二次读取标为 `FreshInstance`，永不进入账本比较；
/// - `not_comparable` 不计入通过率分母，也绝不算作一致。
///
/// 参与运行时：
/// - `wasm5`：`LIWENFUEL_WASM5` 指向的 wasm5 CLI（进程级）；
/// - `v8`：Node/V8 进程内（`script/v8_exec.mjs`），同一实例 set→call→get。

///|
/// `conformance` 子命令。
async fn cmd_conformance(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  let dir = match opts.vectors {
    Some(d) => d
    None => {
      eprintln(
        "usage: liwenfuel conformance --vectors DIR [--json] [--report FILE]",
      )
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
    eprintln(
      "conformance lab needs at least two runtimes: set LIWENFUEL_WASM5 and install node",
    )
    return 4
  }
  let files = list_files_with_suffix(dir, ".json")
  if files.length() == 0 {
    eprintln("no .json vectors in " + dir)
    return 2
  }
  // 发布版 CLI 不带 script/ 目录：执行器从内嵌源码落到本次调用独占的目录。
  let stage = make_stage_dir("liwenfuel-lab")
  if stage == "" {
    eprintln("cannot create a staging directory for the V8 executor")
    return 4
  }
  let v8_script = match v8_exec_script(stage) {
    Some(path) => path
    None => {
      drop_stage_dir(stage)
      eprintln("cannot stage a verified V8 executor")
      return 4
    }
  }
  let rows : Array[@lab.LabRow] = []
  let mut vector_index = 0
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
    let source_path = dir + "/" + mod_name
    let module_path = match stage_module(
      stage,
      "vector-" + vector_index.to_string(),
      source_path,
    ) {
      Some(path) => path
      None => {
        drop_stage_dir(stage)
        eprintln("cannot stage module snapshot: " + source_path)
        return 4
      }
    }
    vector_index = vector_index + 1
    let obs : Array[@lab.LabObservation] = []
    for eng in engines {
      let o = if eng == "wasm5" {
        observe_wasm5(wasm5_exe.unwrap_or(""), module_path, invoke)
      } else {
        observe_v8(v8_script, module_path, invoke)
      }
      obs.push(o)
    }
    rows.push(@lab.make_row(f, obs))
  }
  let report = @lab.summarize(rows, engines)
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
  drop_file(stage + "/v8_exec.mjs")
  drop_stage_dir(stage)
  @lab.exit_code_of(report)
}

///|
/// 在 wasm5 CLI 上执行一个向量（进程级）。
async fn observe_wasm5(
  exe : String,
  module_path : String,
  invoke : String,
) -> @lab.LabObservation {
  let (code, out) = @process.collect_stdout(exe, [
    module_path, "--invoke", invoke,
  ])
  let text = trim_ws(out.text())
  let trapped = code != 0 || text.contains("Unreachable")
  // 进程级：调用后再起进程读到的 fuel/status 属于**新实例**。标 FreshInstance，
  // 送进报告便于诊断，但 @lab 的账本比较会直接把它判为 not_comparable（R-03）。
  let fuel = read_wasm5_i64(exe, module_path, "__lf_fuel_get")
  let status = match read_wasm5_i64(exe, module_path, "__lf_status") {
    Some(v) => Some(v.to_int())
    None => None
  }
  {
    engine: "wasm5",
    engine_version: "0.1.1",
    capability: "process_per_call",
    ok: code == 0,
    result: if trapped {
      ""
    } else {
      text
    },
    trapped,
    fuel,
    fuel_phase: @lab.ObservationPhase::FreshInstance,
    status,
    status_phase: @lab.ObservationPhase::FreshInstance,
    class: if trapped {
      "unclassified_trap"
    } else {
      "completed"
    },
    error: if code == 0 {
      ""
    } else {
      "exit " + code.to_string()
    },
  }
}

///|
/// 在 wasm5 CLI 上调用一个 i64 导出，解析其十进制输出。
async fn read_wasm5_i64(
  exe : String,
  module_path : String,
  name : String,
) -> Int64? {
  let (code, out) = @process.collect_stdout(exe, [module_path, "--invoke", name])
  if code != 0 {
    return None
  }
  parse_i64_text(trim_ws(out.text()))
}

///|
/// 在 V8 进程内执行一个向量（复用 `script/v8_exec.mjs`）。
///
/// V8 在同一实例上 set → call → get，因此 fuel/status 是真正可比较的
/// 后置账本，标为 `PostCallSameInstance`。
async fn observe_v8(
  script : String,
  module_path : String,
  invoke : String,
) -> @lab.LabObservation {
  let (code, out) = @process.collect_stdout("node", [
    script, module_path, invoke,
  ])
  if code != 0 {
    return {
      engine: "v8",
      engine_version: "",
      capability: "same_instance",
      ok: false,
      result: "",
      trapped: false,
      fuel: None,
      fuel_phase: @lab.ObservationPhase::PostCallSameInstance,
      status: None,
      status_phase: @lab.ObservationPhase::PostCallSameInstance,
      class: "",
      error: "node exited " + code.to_string(),
    }
  }
  let text = out.text()
  let ok = json_get_bool(text, "ok").unwrap_or(false)
  if !ok {
    return {
      engine: "v8",
      engine_version: "",
      capability: "same_instance",
      ok: false,
      result: "",
      trapped: false,
      fuel: None,
      fuel_phase: @lab.ObservationPhase::PostCallSameInstance,
      status: None,
      status_phase: @lab.ObservationPhase::PostCallSameInstance,
      class: "",
      error: json_get_string(text, "error").unwrap_or("v8 error"),
    }
  }
  let trapped = json_get_bool(text, "trapped").unwrap_or(false)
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
    engine_version: json_get_string(text, "engineVersion").unwrap_or(""),
    capability: "same_instance",
    ok: true,
    result,
    trapped,
    fuel,
    fuel_phase: @lab.ObservationPhase::PostCallSameInstance,
    status,
    status_phase: @lab.ObservationPhase::PostCallSameInstance,
    class: classify_lab(trapped, status),
    error: "",
  }
}

///|
/// 四态分类（与引擎侧 `classify` 同口径）。
fn classify_lab(trapped : Bool, status : Int32?) -> String {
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
fn print_conformance_matrix(r : @lab.LabReport) -> Unit {
  println(
    "conformance lab: " +
    r.total.to_string() +
    " vectors, engines: " +
    join(r.engines, ", "),
  )
  println("")
  let b = StringBuilder()
  b.write_string("| vector |")
  for e in r.engines {
    b.write_string(
      " " +
      e +
      " result | " +
      e +
      " fuel | " +
      e +
      " status | " +
      e +
      " class |",
    )
  }
  b.write_string(" result | trap | ledger |")
  println(b.to_string())
  let sep = StringBuilder()
  sep.write_string("| --- |")
  for _ in r.engines {
    sep.write_string(" --- | --- | --- | --- |")
  }
  sep.write_string(" --- | --- | --- |")
  println(sep.to_string())
  for row in r.rows {
    let line = StringBuilder()
    line.write_string("| " + row.vector + " |")
    for o in row.obs {
      line.write_string(
        " " +
        disp(o.result) +
        " | " +
        (match o.fuel {
          Some(f) => f.to_string()
          None => "?"
        }) +
        " | " +
        (match o.status {
          Some(s) => s.to_string()
          None => "?"
        }) +
        " | " +
        disp(o.class) +
        " |",
      )
    }
    line.write_string(
      " " +
      row.result_cmp.name() +
      " | " +
      row.trap_cmp.name() +
      " | " +
      row.ledger_cmp.name() +
      " |",
    )
    println(line.to_string())
  }
  println("")
  println(
    "result: " +
    r.result_pass.to_string() +
    "/" +
    r.result_measured.to_string() +
    "   trap: " +
    r.trap_pass.to_string() +
    "/" +
    r.trap_measured.to_string() +
    "   ledger: " +
    r.ledger_pass.to_string() +
    "/" +
    r.ledger_measured.to_string(),
  )
  if r.ledger_measured < r.total || r.trap_measured < r.total {
    println(
      "note: not_comparable is excluded from both numerator and denominator.",
    )
    println(
      "      It reflects adapter capability (process_per_call vs same_instance),",
    )
    println(
      "      not a metering mismatch, and is never counted as agreement (R-02).",
    )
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
fn conformance_json(r : @lab.LabReport) -> String {
  let w = StringBuilder()
  w.write_string("{\n")
  w.write_string("  \"schema_version\": \"report-v1\",\n")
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
  w.write_string(
    "  \"result\": { \"pass\": " +
    r.result_pass.to_string() +
    ", \"measured\": " +
    r.result_measured.to_string() +
    " },\n",
  )
  w.write_string(
    "  \"trap\": { \"pass\": " +
    r.trap_pass.to_string() +
    ", \"measured\": " +
    r.trap_measured.to_string() +
    " },\n",
  )
  w.write_string(
    "  \"ledger\": { \"pass\": " +
    r.ledger_pass.to_string() +
    ", \"measured\": " +
    r.ledger_measured.to_string() +
    " },\n",
  )
  w.write_string(
    "  \"execution_errors\": " + r.execution_errors.to_string() + ",\n",
  )
  w.write_string("  \"vectors\": [\n")
  let mut k = 0
  for row in r.rows {
    w.write_string(
      "    { \"vector\": " +
      json_q(row.vector) +
      ", \"result\": " +
      json_q(row.result_cmp.name()) +
      ", \"trap\": " +
      json_q(row.trap_cmp.name()) +
      ", \"ledger\": " +
      json_q(row.ledger_cmp.name()) +
      ", \"observations\": [",
    )
    let mut j = 0
    for o in row.obs {
      if j > 0 {
        w.write_string(", ")
      }
      w.write_string(
        "{ \"engine\": " +
        json_q(o.engine) +
        ", \"capability\": " +
        json_q(o.capability) +
        ", \"ok\": " +
        o.ok.to_string() +
        ", \"result\": " +
        json_q(o.result) +
        ", \"trapped\": " +
        o.trapped.to_string() +
        ", \"fuel\": " +
        (match o.fuel {
          Some(f) => f.to_string()
          None => "null"
        }) +
        ", \"fuel_phase\": " +
        json_q(o.fuel_phase.name()) +
        ", \"status\": " +
        (match o.status {
          Some(s) => s.to_string()
          None => "null"
        }) +
        ", \"status_phase\": " +
        json_q(o.status_phase.name()) +
        ", \"class\": " +
        json_q(o.class) +
        ", \"error\": " +
        json_q(o.error) +
        " }",
      )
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
      while from < s.length() && s[from].to_int() == 0x20 {
        from = from + 1
      }
      if from >= s.length() {
        return "null"
      }
      let c = s[from].to_int()
      if c == 0x22 {
        match find_char_str(s, from + 1, 0x22) {
          Some(end) => s[from + 1:end].to_owned()
          None => "null"
        }
      } else {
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
fn find_sub_str(s : String, needle : String) -> Int32? {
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
fn find_char_str(s : String, from : Int32, ch : Int32) -> Int32? {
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
    v = v * 10L + (c - 0x30).to_int64()
    i = i + 1
  }
  Some(if neg { -v } else { v })
}
