///|
/// `conform` 的进程级读数必须标明 fresh_instance，不能看起来像调用后账本。
async test "conform labels process-per-call fuel and status observations" {
  if !file_exists(sym_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  match @env.get_env_var("LIWENFUEL_WASM5") {
    None => {
      println("skipped: LIWENFUEL_WASM5 not configured")
      return
    }
    Some(_) => ()
  }
  let (code, out) = @process.collect_stdout(sym_cli(), [
    "conform", "--vectors", "tests/conform", "--json",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  let text = out.text()
  assert_eq(code, 0)
  assert_true(text.contains("\"total\": 3"))
  assert_true(text.contains("\"passed\": 3"))
  assert_true(text.contains("\"adapter_capability\": \"process_per_call\""))
  assert_true(text.contains("\"instance_lifecycle\": \"new_instance_per_call\""))
  assert_true(text.contains("\"fuel_phase\": \"fresh_instance\""))
  assert_true(text.contains("\"status_phase\": \"fresh_instance\""))
}
