///|
/// `conform` 子命令（FR-20）：运行一致性向量。
///
/// 每个向量是一个 `.json` 文件，形如：
/// `{ "module": "x.metered.wasm", "invoke": "run", "expect_fuel": 997, "expect_status": 0 }`
/// 引擎由 `LIWENFUEL_WASM5` 指定。逐向量比较实际读数与期望值。
/// 进程级适配器的 fuel/status 二次读取来自新实例，只校验模块初始状态；
/// 报告必须显式标记 `fresh_instance`，不能冒充调用后账本。
async fn cmd_conform(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  let dir = match opts.vectors {
    Some(d) => d
    None => {
      eprintln("usage: liwenfuel conform --vectors DIR")
      return 1
    }
  }
  let exe = match @env.get_env_var("LIWENFUEL_WASM5") {
    Some(p) => p
    None => {
      eprintln("engine not configured: set LIWENFUEL_WASM5")
      return 4
    }
  }
  let entries = @fs.read_dir(dir) catch {
    _ => {
      eprintln("cannot read vectors directory: " + dir)
      return 2
    }
  }
  let eng = @engine.ProcessEngine::new(exe)
  let mut total = 0
  let mut passed = 0
  let mut failed = 0
  let rows : Array[String] = []
  for entry in entries {
    if entry.has_suffix(".json") {
      total = total + 1
      let path = dir + "/" + entry
      let text = try @fs.read_file_to_string(path) catch {
        _ => {
          if opts.json {
            rows.push(
              "{ \"vector\": " +
              json_q(entry) +
              ", \"ok\": false, \"error\": \"cannot read vector\" }",
            )
          } else {
            println("  " + entry + ": cannot read vector")
          }
          failed = failed + 1
          continue
        }
      } noraise {
        t => t
      }
      let mod_name = json_get_string(text, "module").unwrap_or("")
      let invoke = json_get_string(text, "invoke").unwrap_or("run")
      let want_fuel = json_get_i64(text, "expect_fuel")
      let want_status = json_get_int(text, "expect_status")
      if mod_name == "" {
        if opts.json {
          rows.push(
            "{ \"vector\": " +
            json_q(entry) +
            ", \"ok\": false, \"error\": \"malformed vector\" }",
          )
        } else {
          println("  " + entry + ": malformed vector")
        }
        failed = failed + 1
      } else {
        let module_path = dir + "/" + mod_name
        let obs = eng.invoke_classified(module_path, invoke, [])
        let fuel = eng.fuel_get(module_path)
        let status = eng.status(module_path)
        let want_class = json_get_string(text, "expect_class")
        let want_trap = json_get_bool(text, "expect_trap")
        let mut ok = true
        match want_class {
          Some(w) => if obs.class.name() != w { ok = false }
          None => ()
        }
        match want_trap {
          Some(w) => {
            let trapped = match obs.class {
              @engine.CallClass::Completed => false
              _ => true
            }
            if trapped != w {
              ok = false
            }
          }
          None => ()
        }
        match want_fuel {
          Some(w) => {
            let got = match fuel {
              Some(f) => f
              None => -1L
            }
            if got != w {
              ok = false
            }
          }
          None => ()
        }
        match want_status {
          Some(w) => {
            let got = match status {
              Some(s) => s
              None => -1
            }
            if got != w {
              ok = false
            }
          }
          None => ()
        }
        if ok {
          passed = passed + 1
          if opts.json {
            rows.push(
              conform_row_json(entry, true, obs.class.name(), fuel, status, ""),
            )
          } else {
            println("  " + entry + ": pass")
          }
        } else {
          failed = failed + 1
          if opts.json {
            rows.push(
              conform_row_json(
                entry,
                false,
                obs.class.name(),
                fuel,
                status,
                "expectation mismatch",
              ),
            )
          } else {
            println("  " + entry + ": FAIL")
          }
        }
      }
    }
  }
  if opts.json {
    let w = StringBuilder()
    w.write_string("{\n")
    w.write_string("  \"schema_version\": \"report-v1\",\n")
    w.write_string("  \"spec\": \"LFS-1\",\n")
    w.write_string("  \"engine\": \"wasm5-process-per-call\",\n")
    w.write_string("  \"adapter_capability\": \"process_per_call\",\n")
    w.write_string("  \"instance_lifecycle\": \"new_instance_per_call\",\n")
    w.write_string("  \"total\": " + total.to_string() + ",\n")
    w.write_string("  \"passed\": " + passed.to_string() + ",\n")
    w.write_string("  \"failed\": " + failed.to_string() + ",\n")
    w.write_string("  \"vectors\": [\n")
    let mut i = 0
    for r in rows {
      w.write_string("    " + r)
      if i < rows.length() - 1 {
        w.write_string(",")
      }
      w.write_string("\n")
      i = i + 1
    }
    w.write_string("  ]\n")
    w.write_string("}\n")
    println(w.to_string())
  } else {
    println(
      "conform: " +
      passed.to_string() +
      "/" +
      total.to_string() +
      " vectors pass",
    )
  }
  if failed == 0 {
    0
  } else {
    3
  }
}

///|
/// 单个一致性向量的 JSON 行。燃料/状态为 `null` 表示该适配器读不到；
/// 非空读数均来自 `fresh_instance`，不是刚执行完调用的实例。
fn conform_row_json(
  vector : String,
  ok : Bool,
  class_name : String,
  fuel : Int64?,
  status : Int32?,
  error : String,
) -> String {
  let f = match fuel {
    Some(v) => v.to_string()
    None => "null"
  }
  let s = match status {
    Some(v) => v.to_string()
    None => "null"
  }
  "{" +
  " \"vector\": " +
  json_q(vector) +
  ", \"ok\": " +
  (if ok { "true" } else { "false" }) +
  ", \"class\": " +
  json_q(class_name) +
  ", \"fuel\": " +
  f +
  ", \"fuel_phase\": \"fresh_instance\"" +
  ", \"status\": " +
  s +
  ", \"status_phase\": \"fresh_instance\"" +
  ", \"error\": " +
  json_q(error) +
  " }"
}

///|
/// 跳过 JSON 空白字符（空格、制表、换行、回车）。
fn json_skip_ws(s : String, start : Int32) -> Int32 {
  let mut i = start
  while i < s.length() {
    let c = s[i].to_int()
    if c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D {
      i = i + 1
    } else {
      break
    }
  }
  i
}

///|
/// 判断字符是否为 JSON 标量值结束分隔符。
fn is_json_value_delim(c : Int32) -> Bool {
  c == 0x20 ||
  c == 0x09 ||
  c == 0x0A ||
  c == 0x0D ||
  c == 0x2C || // ','
  c == 0x7D || // '}'
  c == 0x5D // ']'
}

///|
/// 定位 JSON 对象字段 `"key" : <value>` 的值起始位置（允许冒号前后空白）。
/// 跳过字符串字面量中转义的双引号前缀（如 `\"key\"`）。
fn json_find_value_start(s : String, key : String) -> Int32? {
  let quoted = "\"" + key + "\""
  let mut search_from = 0
  while search_from < s.length() {
    match find_substr_from(s, quoted, search_from) {
      Some(pos) => {
        if pos > 0 && s[pos - 1].to_int() == 0x5C {
          search_from = pos + 1
          continue
        }
        let after_key = json_skip_ws(s, pos + quoted.length())
        if after_key < s.length() && s[after_key].to_int() == 0x3A {
          return Some(json_skip_ws(s, after_key + 1))
        }
        search_from = pos + 1
      }
      None => return None
    }
  }
  None
}

///|
/// 从 JSON 文本取字符串字段。
fn json_get_string(s : String, key : String) -> String? {
  match json_find_value_start(s, key) {
    Some(from) =>
      if from < s.length() && s[from].to_int() == 0x22 {
        let start = from + 1
        match find_quote(s, start) {
          Some(end) => Some(s[start:end].to_owned())
          None => None
        }
      } else {
        None
      }
    None => None
  }
}

///|
/// 从 JSON 文本取有符号 64 位整数字段，拒绝溢出、浮点与尾随杂字符。
fn json_get_i64(s : String, key : String) -> Int64? {
  match json_find_value_start(s, key) {
    Some(start) => {
      let mut from = start
      let mut neg = false
      if from < s.length() && s[from].to_int() == 0x2D {
        neg = true
        from = from + 1
      }
      let mut v : Int64 = 0L
      let mut any = false
      while from < s.length() {
        let c = s[from].to_int()
        if c < 0x30 || c > 0x39 {
          break
        }
        let d = (c - 0x30).to_int64()
        if v < -922337203685477580L || (v == -922337203685477580L && d > 8L) {
          return None
        }
        v = v * 10L - d
        from = from + 1
        any = true
      }
      if !any {
        return None
      }
      if from < s.length() && !is_json_value_delim(s[from].to_int()) {
        return None
      }
      if neg {
        Some(v)
      } else if v == -9223372036854775808L {
        None
      } else {
        Some(-v)
      }
    }
    None => None
  }
}

///|
/// 从 JSON 文本取有符号 32 位整数字段，拒绝溢出、浮点与尾随杂字符。
fn json_get_int(s : String, key : String) -> Int32? {
  match json_get_i64(s, key) {
    Some(v) =>
      if v < -2147483648L || v > 2147483647L {
        None
      } else {
        Some(v.to_int())
      }
    None => None
  }
}

///|
/// 从指定偏移起查找子串。
fn find_substr_from(s : String, needle : String, start : Int32) -> Int32? {
  if start < 0 {
    return None
  }
  if needle.length() == 0 {
    return if start <= s.length() { Some(start) } else { None }
  }
  let mut i = start
  let limit = s.length() - needle.length()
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
/// 从 `from` 起找双引号。
fn find_quote(s : String, from : Int32) -> Int32? {
  let want = '"'.to_int().to_uint16()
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
/// 从 JSON 文本取布尔值字段（`"key": true` / `false`）。
fn json_get_bool(s : String, key : String) -> Bool? {
  match json_find_value_start(s, key) {
    Some(from) =>
      if from + 4 <= s.length() &&
        s[from:from + 4].to_owned() == "true" &&
        (from + 4 == s.length() || is_json_value_delim(s[from + 4].to_int())) {
        Some(true)
      } else if from + 5 <= s.length() &&
        s[from:from + 5].to_owned() == "false" &&
        (from + 5 == s.length() || is_json_value_delim(s[from + 5].to_int())) {
        Some(false)
      } else {
        None
      }
    None => None
  }
}
