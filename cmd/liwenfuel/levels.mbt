///|
/// `conformance-levels` 子命令：C0–C4 分级一致性报告（I-04，决策 §四）。
///
/// 分级模型（Verdict / Level / LevelResult / LeveledReport）在 `src/lab`，
/// 有单测固定"SKIP 不算 PASS"。本文件只做 IO：
///
/// 1. 读 `--vectors DIR` 下的向量（每个 .json 带 `level` 与 `expect`）；
/// 2. 按适配器能力位（I-06）判断该级能否执行，不能则 `NOT_APPLICABLE`；
/// 3. 用 V8 同实例适配器执行可执行的向量，比对 `expect`；
/// 4. 每级独立给判定，绝不合并成一个总 pass。
///
/// 设计约束（决策原文）：C2/C3 是否可执行由**能力**决定，不由运行时名字决定。

///|
/// 一个向量的执行观测。
struct VecObs {
  /// 是否执行成功（引擎未报错）
  ok : Bool
  /// 返回值文本
  result : String
  /// 是否 trap
  trapped : Bool
  /// 四态分类
  class : String
  /// 预算前燃料
  fuel_before : String
  /// 预算后燃料
  fuel_after : String
  /// 已用燃料
  fuel_used : String
  /// 状态码
  status : String
  /// 失败原因
  error : String
}

///|
/// `conformance-levels` 子命令入口。
async fn cmd_conformance_levels(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 0 {
    eprintln(
      "usage: liwenfuel conformance-levels --vectors DIR [--json] [--report FILE]",
    )
    return 1
  }
  let dir = match opts.vectors {
    Some(d) => d
    None => {
      eprintln(
        "usage: liwenfuel conformance-levels --vectors DIR [--json] [--report FILE]",
      )
      return 1
    }
  }
  if !is_directory(dir) {
    eprintln("not a directory: " + dir)
    return 2
  }
  // 当前唯一 SameInstance 基准是 V8（决策 §3）。wasm5 进程级不具备账本能力。
  let caps = @engine.v8_capabilities()
  let engines : Array[String] = ["v8"]
  let files = list_files_with_suffix(dir, ".json")
  // 发布版 CLI 不带 script/ 目录：执行器从内嵌源码落到本次调用独占的目录。
  let stage = make_stage_dir("liwenfuel-levels")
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
  // 按等级分桶
  let mut c0_p = 0
  let mut c0_m = 0
  let mut c1_p = 0
  let mut c1_m = 0
  let mut c2_p = 0
  let mut c2_m = 0
  let mut c3_p = 0
  let mut c3_m = 0
  let mut c4_p = 0
  let mut c4_m = 0
  let mut has_c0 = false
  let mut has_c1 = false
  let mut has_c2 = false
  let mut has_c3 = false
  let mut has_c4 = false
  let mut fail_detail = ""
  let mut vector_index = 0
  for f in files {
    if f == "manifest.json" {
      continue
    }
    let path = dir + "/" + f
    let raw = match read_input_or_stdin(path) {
      Some(b) => b
      None => {
        drop_stage_dir(stage)
        return 2
      }
    }
    let text = try @utf8.decode(raw) catch {
      _ => {
        drop_stage_dir(stage)
        eprintln("invalid UTF-8 in vector: " + path)
        return 2
      }
    } noraise {
      t => t
    }
    let parsed = match json_parse_object(text) {
      Some(obj) => obj
      None => {
        drop_stage_dir(stage)
        eprintln("malformed vector JSON: " + path)
        return 2
      }
    }
    let level = json_obj_string(parsed, "level").unwrap_or("")
    let mod_name = json_obj_string(parsed, "module").unwrap_or("")
    let invoke = json_obj_string(parsed, "invoke").unwrap_or("run")
    if mod_name == "" {
      drop_stage_dir(stage)
      eprintln("vector missing module field: " + path)
      return 2
    }
    if !is_safe_vector_relpath(mod_name) {
      drop_stage_dir(stage)
      eprintln("unsafe module path in vector " + path + ": " + mod_name)
      return 2
    }
    let source_path = dir + "/" + mod_name
    let module_path = match
      stage_module(stage, "vector-" + vector_index.to_string(), source_path) {
      Some(path) => path
      None => {
        drop_stage_dir(stage)
        eprintln("cannot stage module snapshot: " + source_path)
        return 4
      }
    }
    vector_index = vector_index + 1
    let obs = run_vector(v8_script, module_path, invoke, text)
    let pass = match_vector(text, obs)
    match level {
      "C0" => {
        has_c0 = true
        c0_m = c0_m + 1
        if pass {
          c0_p = c0_p + 1
        }
      }
      "C1" => {
        has_c1 = true
        c1_m = c1_m + 1
        if pass {
          c1_p = c1_p + 1
        }
      }
      "C2" => {
        has_c2 = true
        c2_m = c2_m + 1
        if pass {
          c2_p = c2_p + 1
        }
      }
      "C3" => {
        has_c3 = true
        c3_m = c3_m + 1
        if pass {
          c3_p = c3_p + 1
        }
      }
      "C4" => {
        has_c4 = true
        c4_m = c4_m + 1
        if pass {
          c4_p = c4_p + 1
        }
      }
      _ => ()
    }
    if !pass && fail_detail == "" {
      fail_detail = f + ": expected vs observed mismatch"
      if obs.error != "" {
        fail_detail = fail_detail + " (" + obs.error + ")"
      }
    }
  }
  drop_file(stage + "/v8_exec.mjs")
  drop_stage_dir(stage)
  // 能力判据：C2 要后置账本，C3 要 trap 分类。
  let levels : Array[@lab.LevelResult] = [
    level_result(
      @lab.Level::C0,
      has_c0,
      c0_p,
      c0_m,
      caps,
      @engine.v8_capabilities(),
      "",
    ),
    level_result(
      @lab.Level::C1,
      has_c1,
      c1_p,
      c1_m,
      caps,
      @engine.v8_capabilities(),
      "",
    ),
    level_result(
      @lab.Level::C2,
      has_c2,
      c2_p,
      c2_m,
      caps,
      @engine.needs_same_instance_ledger(),
      "needs post-call same-instance ledger",
    ),
    level_result(
      @lab.Level::C3,
      has_c3,
      c3_p,
      c3_m,
      caps,
      @engine.needs_trap_classification(),
      "needs trap classification",
    ),
    level_result(
      @lab.Level::C4,
      has_c4,
      c4_p,
      c4_m,
      caps,
      @engine.v8_capabilities(),
      "",
    ),
  ]
  let report : @lab.LeveledReport = { engines, levels, }
  if opts.json {
    @asyncstdio.stdout.write(@utf8.encode(report.render_json()))
  } else {
    @asyncstdio.stdout.write(@utf8.encode(report.render()))
  }
  match opts.report {
    Some(rp) => {
      let _ = write_text_atomic(rp, report.render_json())
    }
    None => ()
  }
  if report.all_pass() {
    0
  } else if fail_detail != "" {
    3
  } else {
    // 有 SKIP / NOT_APPLICABLE / NOT_COMPARABLE：不是失败，但不是通过。
    // 用独立退出码 6 让 CI 能区分"没测"和"测了没过"；5 保留给配置错误
    // （LF-E003/LF-E004），避免同一个码在不同子系统里表示两件事。
    6
  }
}

///|
/// 构造一级结果：先看能力，再看向量。
fn level_result(
  level : @lab.Level,
  has_vectors : Bool,
  passed : Int32,
  measured : Int32,
  caps : @engine.AdapterCapabilities,
  need : @engine.AdapterCapabilities,
  need_desc : String,
) -> @lab.LevelResult {
  if !caps.meets(need) {
    @lab.LevelResult::{
      level,
      verdict: @lab.Verdict::NotApplicable,
      passed: 0,
      measured: 0,
      detail: "adapter lacks required capability: " + need_desc,
    }
  } else if !has_vectors {
    @lab.LevelResult::{
      level,
      verdict: @lab.Verdict::Skip,
      passed: 0,
      measured: 0,
      detail: "no vectors for this level",
    }
  } else {
    @lab.LevelResult::{
      level,
      verdict: @lab.verdict_of(passed, measured),
      passed,
      measured,
      detail: "",
    }
  }
}

///|
/// 用 V8 同实例适配器执行一个向量。
async fn run_vector(
  script : String,
  module_path : String,
  invoke : String,
  vec_text : String,
) -> VecObs {
  // 预算口径由向量声明：
  // - `"budget": {"mode": "instrument"}`：用插桩期 start_fuel，运行期**不**设预算
  //   （C3 耗尽语义靠的正是插桩期预算，不能再被 --fuel 覆盖）；
  // - 否则用 expect.fuel_before（C2 账本）或默认 100000。
  let instrument_budget = match json_parse_object(vec_text) {
    Some(root) =>
      match root.get("budget") {
        Some(Object(b)) => json_obj_string(b, "mode") == Some("instrument")
        _ => false
      }
    None => false
  }
  let budget = match expect_int(vec_text, "fuel_before") {
    Some(v) => v.to_string()
    None => "100000"
  }
  // 向量声明插桩期 start_fuel 时，执行器据此扣除 `start` 已消耗的燃料；
  // 未声明则保持旧口径，不扣 start。
  let start_fuel = match json_get_int(vec_text, "start_fuel") {
    Some(v) => v.to_string()
    None => ""
  }
  let env : Map[String, String] = {
    "NODE_OPTIONS": "",
    "LF_BUDGET": if instrument_budget {
      ""
    } else {
      budget
    },
    "LF_SET_BUDGET": "0",
    "LF_EXPECT_SHA256": "",
    "LF_START_FUEL": start_fuel,
  }
  let (code, out) = try
    @process.collect_stdout(
      "node",
      [script, module_path, invoke],
      extra_env=env,
    )
  catch {
    _ =>
      return {
        ok: false,
        result: "",
        trapped: false,
        class: "",
        fuel_before: "null",
        fuel_after: "null",
        fuel_used: "null",
        status: "null",
        error: "spawn failed",
      }
  } noraise {
    r => r
  }
  let text = out.text()
  if code != 0 {
    return {
      ok: false,
      result: "",
      trapped: false,
      class: "",
      fuel_before: "null",
      fuel_after: "null",
      fuel_used: "null",
      status: "null",
      error: "node exited " + code.to_string(),
    }
  }
  let ok = json_get_bool(text, "ok").unwrap_or(false)
  {
    ok,
    result: extract_scalar(text, "result"),
    trapped: json_get_bool(text, "trapped").unwrap_or(false),
    class: extract_scalar(text, "class"),
    fuel_before: extract_scalar(text, "fuelBefore"),
    fuel_after: extract_scalar(text, "fuel"),
    fuel_used: used_fuel_text(text),
    status: extract_scalar(text, "status"),
    error: if ok {
      ""
    } else {
      extract_scalar(text, "error")
    },
  }
}

///|
/// 计算 fuel_used（预算前 - 后）。
fn used_fuel_text(text : String) -> String {
  let b = extract_scalar(text, "fuelBefore")
  let a = extract_scalar(text, "fuel")
  if b == "null" || a == "null" || b == "" || a == "" {
    return "null"
  }
  match (parse_i64_text(b), parse_i64_text(a)) {
    (Some(x), Some(y)) => (x - y).to_string()
    _ => "null"
  }
}

///|
/// 从向量 JSON 的 `expect` 对象取出字段映射。
fn vector_expect_object(vec_text : String) -> Map[String, Json]? {
  match json_parse_object(vec_text) {
    Some(root) =>
      match root.get("expect") {
        Some(Object(exp)) => Some(exp)
        _ => None
      }
    None => None
  }
}

///|
/// 比对向量 `expect` 与观测。未给出某字段则不检查该字段。
fn match_vector(vec_text : String, obs : VecObs) -> Bool {
  if !obs.ok {
    return false
  }
  let exp = match vector_expect_object(vec_text) {
    Some(m) => m
    None => return true
  }
  // expect.result
  match json_obj_string(exp, "result") {
    Some(want) => if obs.result != want { return false }
    None => ()
  }
  // expect.trapped
  match json_obj_bool(exp, "trapped") {
    Some(want) => if obs.trapped != want { return false }
    None => ()
  }
  // expect.class
  match json_obj_string(exp, "class") {
    Some(want) => if obs.class != want { return false }
    None => ()
  }
  // expect.status
  match json_obj_int(exp, "status") {
    Some(want) => if obs.status != want.to_string() { return false }
    None => ()
  }
  // expect.fuel_after
  match json_obj_int(exp, "fuel_after") {
    Some(want) => if obs.fuel_after != want.to_string() { return false }
    None => ()
  }
  // expect.fuel_before —— 只校验预算确实写入
  match json_obj_int(exp, "fuel_before") {
    Some(want) => if obs.fuel_before != want.to_string() { return false }
    None => ()
  }
  // expect.fuel_used（C4 动态成本）
  match json_obj_int(exp, "fuel_used") {
    Some(want) => if obs.fuel_used != want.to_string() { return false }
    None => ()
  }
  // expect.loads：只要加载成功即通过
  match json_obj_bool(exp, "loads") {
    Some(_) => ()
    None => ()
  }
  true
}

///|
/// 从 `expect` 对象里取一个整数字段（严格 `@json.parse`）。
fn expect_int(vec_text : String, key : String) -> Int32? {
  match vector_expect_object(vec_text) {
    Some(exp) => json_obj_int(exp, key)
    None => None
  }
}
