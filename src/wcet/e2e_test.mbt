///|
/// 端到端可靠性：静态 `bound-v2` 上界必须覆盖插桩模块在 Node/V8 上的真实扣费。
///
/// 只在 native 目标运行（需要 `node` 与临时文件）；缺少 node 时跳过并打印原因。

///|
fn e2e_tmp(name : String) -> String {
  let dir = @env.get_env_var("TMPDIR").unwrap_or(
    @env.get_env_var("TEMP").unwrap_or(
      @env.get_env_var("TMP").unwrap_or("/tmp"),
    ),
  )
  dir + "/" + name
}

///|
fn e2e_harness() -> String {
  "const fs = require('fs');\n" +
  "(async () => {\n" +
  "  const bytes = fs.readFileSync(process.argv[2]);\n" +
  "  const fuel = BigInt(process.argv[3]);\n" +
  "  const arg = Number(process.argv[4]);\n" +
  "  const { instance } = await WebAssembly.instantiate(bytes, {});\n" +
  "  const e = instance.exports;\n" +
  "  e.__lf_fuel_set(fuel);\n" +
  "  e.run(arg);\n" +
  "  const after = e.__lf_fuel_get();\n" +
  "  process.stdout.write(JSON.stringify({ after: after.toString() }));\n" +
  "})().catch((err) => { console.error(String(err)); process.exit(1); });\n"
}

///|
async fn e2e_node_available() -> Bool {
  let code = try @process.collect_stdout("node", ["--version"]) catch {
    _ => 1
  } noraise {
    pair => pair.0
  }
  code == 0
}

///|
/// 运行插桩模块，返回实际扣费（`start - after`）。
async fn e2e_measure(wasm_path : String, fuel : Int64, arg : Int64) -> Int64 {
  let js = e2e_tmp("liwenfuel_wcet_e2e.js")
  @fs.write_bytes_to_file(js, @utf8.encode(e2e_harness()))
  let (code, out) = try
    @process.collect_stdout("node", [
      js,
      wasm_path,
      fuel.to_string(),
      arg.to_string(),
    ])
  catch {
    _ => abort("node spawn failed")
  } noraise {
    r => r
  }
  let text = out.text()
  if code != 0 {
    abort("node harness failed: " + text)
  }
  let marker = "\"after\":\""
  let at = text.find(marker)
  let start = match at {
    Some(i) => i + marker.length()
    None => abort("unexpected harness output: " + text)
  }
  let mut end = start
  while end < text.length() && text[end].to_int() != 0x22 {
    end = end + 1
  }
  let digits = text[start:end].to_owned()
  let after = try @wcet.parse_poly(digits) catch {
    _ => abort("bad fuel output: " + digits)
  } noraise {
    p =>
      match @wcet.poly_const_value(p) {
        Some(v) => v
        None => abort("bad fuel output: " + digits)
      }
  }
  fuel - after
}

///|
async test "bound-v2 covers instrumented V8 fuel for a parameter loop" {
  if !e2e_node_available() {
    println("skipped: node not available")
    return
  }
  let body = wc_param_inc_loop_body(0, i32c(1), 0x49)
  let bytes = wc_module(
    [wc_func_type([0x7F], [])],
    [0],
    -1,
    [{ name: "run", kind: 0, index: 0, }],
    [body],
  )
  let report = @wcet.analyze_bound_v2(bytes, "run", [
    { param_idx: 0, min: 0L, max: 100L, },
  ])
  assert_eq(report.status, "bounded")
  let poly_text = match report.fuel_poly {
    Some(s) => s
    None => abort("missing fuel_poly")
  }
  let poly = @wcet.parse_poly(poly_text)
  let arg = 37L
  let mm : Map[Int32, Int64] = Map([])
  mm.set(0, arg)
  let bound = @wcet.eval_upper(poly, mm)
  let metered = @instrument.instrument(bytes, @instrument.Config::default())
  let wasm_path = e2e_tmp("liwenfuel_wcet_param.wasm")
  @fs.write_bytes_to_file(wasm_path, metered.bytes)
  let used = e2e_measure(wasm_path, 1000000000L, arg)
  assert_true(used > 0L)
  assert_true(used <= bound)
}

///|
async test "bound-v2 covers instrumented V8 fuel for a constant loop" {
  if !e2e_node_available() {
    println("skipped: node not available")
    return
  }
  let body = wc_inc_loop_body(i32c(1), 0, i32c(500), 0x49)
  let bytes = wc_single_function([], body)
  let report = @wcet.analyze_bound_v2(bytes, "run", [])
  assert_eq(report.status, "bounded")
  let bound = must_fuel(report)
  let metered = @instrument.instrument(bytes, @instrument.Config::default())
  let wasm_path = e2e_tmp("liwenfuel_wcet_const.wasm")
  @fs.write_bytes_to_file(wasm_path, metered.bytes)
  let used = e2e_measure(wasm_path, 1000000000L, 0L)
  assert_true(used > 0L)
  assert_true(used <= bound)
}

///|
/// 写出 `admit-v2` 收据，供 `examples/reference_checker/receipt_check.py`
/// 独立复算裁决。
test "admit-v2 receipt fixture for the reference checker" {
  let body = wc_inc_loop_body(i32c(1), 0, i32c(10), 0x49)
  let bytes = wc_single_function([], body)
  let report = @wcet.analyze_bound_v2(bytes, "run", [])
  let budget : @wcet.AdmitV2Budget = {
    fuel: must_fuel(report),
    depth: 1,
    mem_pages: 0L,
  }
  let receipt = @wcet.admit_v2(report, bytes, [], budget)
  assert_eq(receipt.decision, "admit")
  let path = e2e_tmp("liwenfuel_admit_v2_receipt.json")
  @fs.write_bytes_to_file(
    path,
    @utf8.encode(@wcet.encode_admit_v2_json(receipt)),
  )
}
