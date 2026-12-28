///|
/// conformance 子命令的端到端契约（R-02 / R-03）。
///
/// 真跑 CLI 二进制，断言报告语义：
/// - 返回值一致 → `"result": "comparable"`；
/// - 账本因进程级/同实例能力差异 → `"ledger": "not_comparable"`，
///   而不是被判成 “comparable”（把看不到算成一致）或 “mismatch”。
///
/// 缺少 wasm5 可执行文件或 node 时跳过并明确写出。
async test "R-02 conformance reports incomparable ledger as not_comparable" {
  let exe = "tests/lab_vectors/add.json"
  if !file_exists(exe) {
    println("skipped: lab vectors missing")
    return
  }
  let wasm5 = @env.get_env_var("LIWENFUEL_WASM5")
  if wasm5 is None {
    println("skipped: LIWENFUEL_WASM5 not set")
    return
  }
  let cli = "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
  if !file_exists(cli) {
    println(
      "skipped: CLI binary not built (run `moon build --target native cmd/liwenfuel`)",
    )
    return
  }
  let (code, out) = @process.collect_stdout(cli, [
    "conformance", "--vectors", "tests/lab_vectors", "--json",
  ])
  let text = out.text()
  assert_eq(code, 0)
  // 返回值一致
  assert_true(text.contains("\"result\": \"comparable\""))
  // 账本与 trap 不可比较——这正是能力差异的正确表达
  assert_true(text.contains("\"ledger\": \"not_comparable\""))
  assert_true(text.contains("\"trap\": \"not_comparable\""))
  // 进程级观测的阶段必须如实标注
  assert_true(text.contains("\"fuel_phase\": \"fresh_instance\""))
  assert_true(text.contains("\"fuel_phase\": \"post_call_same_instance\""))
  // 分母为零：不可比较不进入通过率
  assert_true(text.contains("\"ledger\": { \"pass\": 0, \"measured\": 0 }"))
}

///|
/// 文件是否存在（用 read_dir 探测，避免依赖 fs 包的具体谓词名）。
fn file_exists(path : String) -> Bool {
  try @fs.read_file_to_bytes(path) catch {
    _ => false
  } noraise {
    _ => true
  }
}
