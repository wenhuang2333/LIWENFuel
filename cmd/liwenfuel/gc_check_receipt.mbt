///|
/// `gc-check-receipt <receipt.json> <original.wasm> <metered.wasm>`：
/// 独立检查 `gc-receipt-v1`。
///
/// 检查器不信任收据：它重算规范摘要与余额算术，核对 Profile、成本模型、
/// 布局与三个模块摘要，重跑同一次 V8 调用并逐字段比较观测。
///
/// 退出码：0 verified，3 rejected，2 输入畸形，1 用法错误。
async fn cmd_gc_check_receipt(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 3 {
    eprintln(
      "usage: liwenfuel gc-check-receipt <receipt.json> <original.wasm> <metered.wasm> [--json] [-o FILE]",
    )
    return 1
  }
  let receipt_text = match read_input(opts.positional[0]) {
    Some(bytes) => @utf8.decode_lossy(bytes)
    None => return 2
  }
  let receipt = try @gcprofile.parse_gc_receipt(receipt_text) catch {
    error => {
      eprintln("gc-check-receipt: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let original = match read_input(opts.positional[1]) {
    Some(bytes) => bytes
    None => return 2
  }
  let metered = match read_input(opts.positional[2]) {
    Some(bytes) => bytes
    None => return 2
  }

  let identity : Array[String] = []
  let modules : Array[String] = []
  let ledger : Array[String] = []
  if receipt.profile_version != @gcprofile.GC_PROFILE_V2_VERSION {
    identity.push("profile_version is not " + @gcprofile.GC_PROFILE_V2_VERSION)
  }
  let cost = @gcprofile.gc_cost_model_report_v2()
  if receipt.cost_model != cost.cost_model {
    identity.push("cost_model does not match the current model")
  }
  if receipt.cost_model_sha256 != cost.model_sha256 {
    identity.push("cost_model_sha256 does not match the current model")
  }
  if receipt.layout_id != @gcprofile.GC_METERING_LAYOUT_V2_ID {
    identity.push("layout_id is not " + @gcprofile.GC_METERING_LAYOUT_V2_ID)
  }
  if receipt.layout_sha256 != @gcprofile.gc_metering_layout_v2_sha256() {
    identity.push("layout_sha256 does not match the current layout")
  }
  if receipt.engine != @gcprofile.GC_RUN_ENGINE_V8 {
    identity.push("engine is not v8")
  }
  if receipt.start_fuel != @gcprofile.GC_INSTRUMENT_START_FUEL {
    identity.push(
      "start_fuel is not " + @gcprofile.GC_INSTRUMENT_START_FUEL.to_string(),
    )
  }
  if !gc_check_receipt_is_hex64(receipt.receipt_sha256) {
    identity.push("receipt_sha256 is not a lowercase 64-character hex digest")
  }
  for item in gc_check_receipt_run_status(receipt) {
    identity.push(item)
  }

  let check = try @gcprofile.gc_instrument_check_v2(original, metered) catch {
    error => {
      eprintln("gc-check-receipt: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  if @cert.sha256_hex(original) != receipt.original_sha256 {
    modules.push("original module digest does not match the receipt")
  }
  if @cert.sha256_hex(metered) != receipt.metered_sha256 {
    modules.push("metered module digest does not match the receipt")
  }
  if check.status != receipt.instrument_check {
    modules.push("instrument_check does not match the current verification")
  }
  if check.erased_sha256 != receipt.erased_sha256 {
    modules.push("erased_sha256 does not match the current verification")
  }
  if check.erased_bytes_equal != receipt.erased_bytes_equal {
    modules.push("erased_bytes_equal does not match the current verification")
  }
  if check.status != "verified" || !check.erased_bytes_equal {
    modules.push("the metered module is not the verified instrumented form")
  }

  if receipt.fuel_before - receipt.fuel_after != receipt.charged {
    ledger.push("charged is not fuel_before - fuel_after")
  }
  if receipt.budget_explicit && receipt.fuel_before != receipt.budget {
    ledger.push("fuel_before does not equal the explicit budget")
  }
  if !receipt.budget_explicit && receipt.fuel_before != receipt.start_fuel {
    ledger.push("fuel_before does not equal the instrumented start fuel")
  }

  // fail-closed：身份或模块校验任一失败时，不得把未验证的 Wasm 交给 V8。
  let mut side : @gcprofile.GcRunSide? = None
  let mut engine_version = ""
  let mut replay : Array[String] = []
  if identity.length() == 0 && modules.length() == 0 {
    let (observed, version) = gc_run_v8_side(
      metered,
      receipt.export_name,
      receipt.arguments,
      if receipt.budget_explicit {
        receipt.budget
      } else {
        -1L
      },
      receipt.budget_explicit,
    )
    side = Some(observed)
    engine_version = version
    replay = @gcprofile.gc_receipt_check(receipt, observed, version)
  } else if receipt.seal().receipt_sha256 != receipt.receipt_sha256 {
    ledger.push("receipt_sha256 does not match the canonical body")
  }
  let mismatches : Array[String] = []
  for item in identity {
    mismatches.push("identity: " + item)
  }
  for item in modules {
    mismatches.push("modules: " + item)
  }
  for item in ledger {
    mismatches.push("ledger: " + item)
  }
  for item in replay {
    mismatches.push("replay: " + item)
  }
  let verified = mismatches.length() == 0
  let report = gc_receipt_check_json(
    verified,
    receipt,
    identity.length() == 0,
    modules.length() == 0,
    ledger.length() == 0,
    replay.length() == 0,
    mismatches,
    side,
    engine_version,
  )
  match opts.output {
    Some(path) if path != "-" =>
      if !write_text_atomic(path, report) {
        eprintln("cannot write the GC receipt check report")
        return 2
      }
    _ => @asyncstdio.stdout.write(@utf8.encode(report))
  }
  if verified {
    0
  } else {
    3
  }
}

///|
fn gc_receipt_check_json(
  verified : Bool,
  receipt : @gcprofile.GcReceipt,
  identity_ok : Bool,
  modules_ok : Bool,
  ledger_ok : Bool,
  replay_ok : Bool,
  mismatches : Array[String],
  side : @gcprofile.GcRunSide?,
  engine_version : String,
) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string(
    "  \"schema_version\": \"" +
    @gcprofile.GC_RECEIPT_CHECK_SCHEMA_VERSION +
    "\",\n",
  )
  b.write_string(
    "  \"status\": \"" +
    (if verified { "verified" } else { "rejected" }) +
    "\",\n",
  )
  b.write_string(
    "  \"receipt_sha256\": \"" +
    @cert.json_escape(receipt.receipt_sha256) +
    "\",\n",
  )
  b.write_string(
    "  \"receipt_verified\": " +
    (if verified { "true" } else { "false" }) +
    ",\n",
  )
  b.write_string("  \"checks\": {\n")
  b.write_string(
    "    \"identity\": " + (if identity_ok { "true" } else { "false" }) + ",\n",
  )
  b.write_string(
    "    \"modules\": " + (if modules_ok { "true" } else { "false" }) + ",\n",
  )
  b.write_string(
    "    \"ledger\": " + (if ledger_ok { "true" } else { "false" }) + ",\n",
  )
  b.write_string(
    "    \"replay\": " + (if replay_ok { "true" } else { "false" }) + "\n",
  )
  b.write_string("  },\n")
  b.write_string("  \"mismatches\": [")
  let mut first = true
  for item in mismatches {
    if !first {
      b.write_string(", ")
    }
    b.write_string("\"" + @cert.json_escape(item) + "\"")
    first = false
  }
  b.write_string("],\n")
  match side {
    Some(observed) => {
      b.write_string("  \"observed\": {\n")
      b.write_string("    \"engine\": \"v8\",\n")
      b.write_string(
        "    \"engine_version\": \"" +
        @cert.json_escape(engine_version) +
        "\",\n",
      )
      b.write_string(
        "    \"class\": \"" + @cert.json_escape(observed.class_name) + "\",\n",
      )
      b.write_string(
        "    \"result\": \"" + @cert.json_escape(observed.result) + "\",\n",
      )
      b.write_string(
        "    \"printed\": \"" + @cert.json_escape(observed.printed) + "\",\n",
      )
      b.write_string(
        "    \"fuel_before\": \"" +
        @cert.json_escape(observed.fuel_before) +
        "\",\n",
      )
      b.write_string(
        "    \"fuel_after\": \"" +
        @cert.json_escape(observed.fuel_after) +
        "\"\n",
      )
      b.write_string("  }\n")
    }
    None => b.write_string("  \"observed\": null\n")
  }
  b.write_string("}\n")
  b.to_string()
}

///|
/// 64 位小写十六进制摘要。
fn gc_check_receipt_is_hex64(value : String) -> Bool {
  if value.length() != 64 {
    return false
  }
  for i in 0..<64 {
    let c = value[i]
    let code = c.to_int()
    let lower = code >= 0x30 && code <= 0x39
    let hex = code >= 0x61 && code <= 0x66
    if !lower && !hex {
      return false
    }
  }
  true
}

///|
/// `run_status` 与 `class` / `trapped` / `status` 的语义联动。
fn gc_check_receipt_run_status(receipt : @gcprofile.GcReceipt) -> Array[String] {
  let problems : Array[String] = []
  let known = receipt.run_status == @gcprofile.GC_RUN_STATUS_PASSED ||
    receipt.run_status == @gcprofile.GC_RUN_STATUS_FAILED ||
    receipt.run_status == @gcprofile.GC_RUN_STATUS_EXPECTED ||
    receipt.run_status == @gcprofile.GC_RUN_STATUS_NOT_EXECUTED
  if !known {
    problems.push("run_status is not a known gc-run status")
  }
  if receipt.class_name == @gcprofile.GC_RUN_CLASS_COMPLETED && receipt.trapped {
    problems.push("class is completed but trapped is true")
  }
  if receipt.class_name == @gcprofile.GC_RUN_CLASS_FUEL_EXHAUSTED &&
    !receipt.trapped {
    problems.push("class is fuel_exhausted but trapped is false")
  }
  if receipt.class_name == @gcprofile.GC_RUN_CLASS_GUEST_TRAP &&
    !receipt.trapped {
    problems.push("class is guest_trap but trapped is false")
  }
  if receipt.class_name == @gcprofile.GC_RUN_CLASS_UNCLASSIFIED &&
    !receipt.trapped {
    problems.push("class is unclassified_trap but trapped is false")
  }
  if receipt.run_status == @gcprofile.GC_RUN_STATUS_PASSED {
    if receipt.class_name != @gcprofile.GC_RUN_CLASS_COMPLETED ||
      receipt.trapped {
      problems.push(
        "run_status passed requires a completed, untrapped metered run",
      )
    }
    if receipt.status != "0" && receipt.status != "null" {
      problems.push("run_status passed requires status 0")
    }
  }
  if receipt.run_status == @gcprofile.GC_RUN_STATUS_EXPECTED {
    if receipt.class_name != @gcprofile.GC_RUN_CLASS_FUEL_EXHAUSTED &&
      !receipt.trapped {
      problems.push("expected-difference requires an exhausted or trapped run")
    }
  }
  problems
}
