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
  if opts.positional.length() != 0 {
    eprintln("usage: liwenfuel conform --vectors DIR")
    return 1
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
      let parsed = match json_parse_object(text) {
        Some(obj) => obj
        None => {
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
          continue
        }
      }
      let mod_name = json_obj_string(parsed, "module").unwrap_or("")
      let invoke = json_obj_string(parsed, "invoke").unwrap_or("run")
      let want_fuel = json_obj_i64(parsed, "expect_fuel")
      let want_status = json_obj_int(parsed, "expect_status")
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
      } else if !is_safe_vector_relpath(mod_name) {
        if opts.json {
          rows.push(
            "{ \"vector\": " +
            json_q(entry) +
            ", \"ok\": false, \"error\": \"unsafe module path\" }",
          )
        } else {
          println("  " + entry + ": unsafe module path")
        }
        failed = failed + 1
      } else {
        let module_path = dir + "/" + mod_name
        let obs = eng.invoke_classified(module_path, invoke, [])
        let fuel = eng.fuel_get(module_path)
        let status = eng.status(module_path)
        let want_class = json_obj_string(parsed, "expect_class")
        let want_trap = json_obj_bool(parsed, "expect_trap")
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
/// 校验向量 JSON 中 `module` 相对路径，阻止路径穿越与绝对路径。
fn is_safe_vector_relpath(name : String) -> Bool {
  if name == "" || name.has_prefix("/") || name.has_prefix("\\") {
    return false
  }
  let mut i = 0
  while i < name.length() {
    let c = name[i].to_int()
    if c == 0x5C || c == 0x3A || c == 0x00 { // '\\', ':', '\0'
      return false
    }
    i = i + 1
  }
  for part in name.split("/") {
    let seg = part.to_owned()
    if seg == "" || seg == ".." {
      return false
    }
  }
  true
}

///|
/// 使用标准库 `@json.parse` 严格解析 JSON 对象（拒绝重复键，保留数字原文）。
fn json_parse_object(s : String) -> Map[String, Json]? {
  let v = try
    @json.parse(s, reject_duplicate_keys=true, preserve_number_repr=true)
  catch {
    _ => return None
  } noraise {
    val => val
  }
  match v {
    Object(m) => Some(m)
    _ => None
  }
}

///|
/// 从已解析 JSON 对象读取字符串字段。
fn json_obj_string(m : Map[String, Json], key : String) -> String? {
  match m.get(key) {
    Some(String(val)) => Some(val)
    _ => None
  }
}

///|
/// 从已解析 JSON 对象读取布尔字段。
fn json_obj_bool(m : Map[String, Json], key : String) -> Bool? {
  match m.get(key) {
    Some(True) => Some(true)
    Some(False) => Some(false)
    _ => None
  }
}

///|
/// 从已解析 JSON 对象读取精确有符号 64 位整数字段（拒绝浮点/科学记数/溢出）。
fn json_obj_i64(m : Map[String, Json], key : String) -> Int64? {
  match m.get(key) {
    Some(Number(d, repr~)) =>
      match repr {
        Some(raw) => parse_i64_checked(raw)
        None =>
          if d.floor() == d &&
            d >= -9007199254740991.0 &&
            d <= 9007199254740991.0 {
            Some(d.to_int64())
          } else {
            None
          }
      }
    _ => None
  }
}

///|
/// 从已解析 JSON 对象读取精确有符号 32 位整数字段。
fn json_obj_int(m : Map[String, Json], key : String) -> Int32? {
  match json_obj_i64(m, key) {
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
/// 从 JSON 文本取字符串字段（严格 RFC 8259，拒绝重复键与非法转义）。
fn json_get_string(s : String, key : String) -> String? {
  match json_parse_object(s) {
    Some(m) => json_obj_string(m, key)
    None => None
  }
}

///|
/// 从 JSON 文本取有符号 32 位整数字段，拒绝溢出、浮点与尾随杂字符。
fn json_get_int(s : String, key : String) -> Int32? {
  match json_parse_object(s) {
    Some(m) => json_obj_int(m, key)
    None => None
  }
}

///|
/// 从 JSON 文本取布尔值字段（`"key": true` / `false`）。
fn json_get_bool(s : String, key : String) -> Bool? {
  match json_parse_object(s) {
    Some(m) => json_obj_bool(m, key)
    None => None
  }
}
