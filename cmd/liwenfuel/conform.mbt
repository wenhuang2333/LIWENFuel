///|
/// `conform` 子命令（FR-20）：运行一致性向量。
///
/// 每个向量是一个 `.json` 文件，形如：
/// `{ "module": "x.metered.wasm", "invoke": "run", "expect_fuel": 997, "expect_status": 0 }`
/// 引擎由 `LIWENFUEL_WASM5` 指定。逐向量比较实际读数与期望值。
async fn cmd_conform(argv : Array[String]) -> Int {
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
  for entry in entries {
    if entry.has_suffix(".json") {
      total = total + 1
      let path = dir + "/" + entry
      let text = @fs.read_file_to_string(path) catch {
        _ => ""
      }
      let mod_name = json_get_string(text, "module").unwrap_or("")
      let invoke = json_get_string(text, "invoke").unwrap_or("run")
      let want_fuel = json_get_int(text, "expect_fuel")
      let want_status = json_get_int(text, "expect_status")
      if mod_name == "" {
        println("  " + entry + ": malformed vector")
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
          Some(w) => {
            if obs.class.name() != w {
              ok = false
            }
          }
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
            if got != Int64::from_int(w) {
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
          println("  " + entry + ": pass")
        } else {
          failed = failed + 1
          println("  " + entry + ": FAIL")
        }
      }
    }
  }
  println("conform: " + passed.to_string() + "/" + total.to_string() + " vectors pass")
  if failed == 0 {
    0
  } else {
    3
  }
}

///|
/// 从 JSON 文本取字符串字段。
fn json_get_string(s : String, key : String) -> String? {
  let needle = "\"" + key + "\":"
  match find_substr(s, needle) {
    Some(start) => {
      let mut from = start + needle.length()
      while from < s.length() && s[from].to_int() == 0x20 {
        from = from + 1
      }
      if from < s.length() && s[from].to_int() == 0x22 {
        from = from + 1
        match find_quote(s, from) {
          Some(end) => Some(s[from:end].to_owned())
          None => None
        }
      } else {
        None
      }
    }
    None => None
  }
}

///|
/// 从 JSON 文本取整数字段。
fn json_get_int(s : String, key : String) -> Int? {
  let needle = "\"" + key + "\":"
  match find_substr(s, needle) {
    Some(start) => {
      let mut from = start + needle.length()
      while from < s.length() && s[from].to_int() == 0x20 {
        from = from + 1
      }
      let mut v = 0
      let mut any = false
      while from < s.length() {
        let c = s[from].to_int()
        if c < 0x30 || c > 0x39 {
          break
        }
        v = v * 10 + (c - 0x30)
        from = from + 1
        any = true
      }
      if any {
        Some(v)
      } else {
        None
      }
    }
    None => None
  }
}

///|
/// 子串查找。
fn find_substr(s : String, needle : String) -> Int? {
  if needle.length() == 0 {
    return Some(0)
  }
  let mut i = 0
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
fn find_quote(s : String, from : Int) -> Int? {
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
  let needle = "\"" + key + "\":"
  match find_substr(s, needle) {
    Some(start) => {
      let mut from = start + needle.length()
      while from < s.length() && s[from].to_int() == 0x20 {
        from = from + 1
      }
      if from + 4 <= s.length() && s[from:from + 4].to_owned() == "true" {
        Some(true)
      } else if from + 5 <= s.length() && s[from:from + 5].to_owned() == "false" {
        Some(false)
      } else {
        None
      }
    }
    None => None
  }
}
