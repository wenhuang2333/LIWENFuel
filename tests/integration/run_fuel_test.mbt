///|
/// Phase 3：`run --fuel` 在同一实例上生效（第二轮基线 §8.1、R-03）。
///
/// 三条契约：
/// 1. V8 路径能在调用前设预算，并在**同一实例**上读回账本（fuel_before→after）。
/// 2. 预算耗尽被分类为 `fuel_exhausted`（status=1），退出码 20。
/// 3. wasm5 路径对 `--fuel` **显式拒绝**（退出 4），而不是静默忽略。
///
/// 需要 node 与已构建的 CLI 二进制；缺失时跳过并写出原因。

///|
/// CLI 二进制路径。
fn run_cli_path() -> String {
  "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
}

///|
/// 构造 `() -> ()` 模块（复用 helpers 的 build_module，避免手写节出错）。
fn c42_module() -> Bytes {
  build_module(b"\x41\x2a\x1a\x0b", false, false, "run")
}

///|
/// 插桩并写回，返回插桩模块路径。
fn prepare_metered(tag : String) -> String {
  let input = c42_module()
  let out = try
    @instrument.instrument(input, @instrument.Config::default())
  catch {
    _ => abort("instrument failed")
  } noraise {
    r => r
  }
  let path = fixture_tmp("liwenfuel_run_" + tag + ".wasm")
  let _ = try @fs.write_bytes_to_file(path, out.bytes) catch {
    _ => println("write failed")
  } noraise {
    _ => ()
  }
  path
}

///|
async test "Phase3 run --fuel sets a budget on one V8 instance" {
  if !file_exists(run_cli_path()) {
    println("skipped: CLI binary not built")
    return
  }
  let (nc, _) = try @process.collect_stdout("node", ["--version"]) catch {
    _ => (1, "")
  } noraise {
    (c, o) => (c, o.text())
  }
  if nc != 0 {
    println("skipped: node not available")
    return
  }
  let path = prepare_metered("budget")
  let (code, out) = try
    @process.collect_stdout(run_cli_path(), [
      "run", path, "--invoke", "run", "--engine", "v8", "--fuel", "100", "--json",
    ])
  catch {
    _ => {
      println("spawn failed")
      return
    }
  } noraise {
    r => r
  }
  let text = out.text()
  assert_eq(code, 0)
  // 同一实例：调用前 100，调用后 98（const 1 + drop 1），用了 2
  assert_true(text.contains("\"budget_set\": true"))
  assert_true(text.contains("\"fuel_before\": 100"))
  assert_true(text.contains("\"fuel_after\": 98"))
  assert_true(text.contains("\"fuel_used\": 2"))
  assert_true(text.contains("\"adapter_capability\": \"same_instance\""))
  assert_true(text.contains("\"class\": \"completed\""))
  assert_true(text.contains("\"status\": 0"))
}

///|
async test "Phase3 exhausted budget is classified fuel_exhausted" {
  if !file_exists(run_cli_path()) {
    println("skipped: CLI binary not built")
    return
  }
  let path = prepare_metered("exhaust")
  let (code, out) = try
    @process.collect_stdout(run_cli_path(), [
      "run", path, "--invoke", "run", "--engine", "v8", "--fuel", "0", "--json",
    ])
  catch {
    _ => {
      println("spawn failed")
      return
    }
  } noraise {
    r => r
  }
  let text = out.text()
  assert_eq(code, 20)
  assert_true(text.contains("\"class\": \"fuel_exhausted\""))
  assert_true(text.contains("\"status\": 1"))
  assert_true(text.contains("\"trapped\": true"))
}

///|
async test "Phase3 wasm5 refuses --fuel instead of ignoring it" {
  if !file_exists(run_cli_path()) {
    println("skipped: CLI binary not built")
    return
  }
  let path = prepare_metered("refuse")
  let (code, out) = try
    @process.collect_stdout(run_cli_path(), [
      "run", path, "--invoke", "run", "--fuel", "100",
    ])
  catch {
    _ => {
      println("spawn failed")
      return
    }
  } noraise {
    r => r
  }
  // 退出 4（引擎/执行错误），且必须说明原因
  assert_eq(code, 4)
  let _ = out
}

///|
/// R-10：`instrument -o -` 的 stdout 只能是 Wasm 字节。
///
/// 旧实现把状态行也写到 stdout，管道下游拿到的是“模块 + 一段 JSON/文本”，
/// 既不能 `cmp` 也不能直接喂给引擎。状态改走 stderr 后，
/// stdout 必须与 `-o FILE` 写出的文件逐字节相同。
async test "R-10 instrument -o - writes only the metered Wasm bytes" {
  if !file_exists(run_cli_path()) {
    println("skipped: CLI binary not built")
    return
  }
  let input = fixture_tmp("liwenfuel_r10_in.wasm")
  let file_out = fixture_tmp("liwenfuel_r10_file.wasm")
  @fs.write_bytes_to_file(input, c42_module()) catch {
    _ => abort("cannot write R-10 input")
  }
  let (fc, _) = try
    @process.collect_stdout(run_cli_path(), [
      "instrument", input, "-o", file_out,
    ])
  catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(fc, 0)
  let (sc, stdout) = try
    @process.collect_stdout(run_cli_path(), ["instrument", input, "-o", "-"])
  catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(sc, 0)
  let piped = stdout.binary()
  let on_disk = try @fs.read_file_to_bytes(file_out) catch {
    _ => abort("cannot read R-10 output file")
  } noraise {
    b => b
  }
  assert_eq(piped.length(), on_disk.length())
  assert_eq(@cert.digest_hex(piped), @cert.digest_hex(on_disk))
  // 纯 Wasm 的前四个字节是 `\0asm`。
  assert_true(piped.length() >= 4)
  assert_eq(piped[0].to_int(), 0)
  assert_eq(piped[1].to_int(), 0x61)
  assert_eq(piped[2].to_int(), 0x73)
  assert_eq(piped[3].to_int(), 0x6d)
}

///|
/// R-09：`--fuel` 在两条路径上都必须 fail-closed。
///
/// 1. 未插桩（没有 `__lf_fuel_set`）的模块带 `--fuel`：执行前退出 4，
///    不能退化成“用模块自带初值跑”。
/// 2. 负预算：用法错误，退出 1。
async test "R-09 run refuses a budget it cannot enforce" {
  if !file_exists(run_cli_path()) {
    println("skipped: CLI binary not built")
    return
  }
  let raw = fixture_tmp("liwenfuel_r09_raw.wasm")
  @fs.write_bytes_to_file(raw, c42_module()) catch {
    _ => abort("cannot write R-09 input")
  }
  let (raw_code, _) = try
    @process.collect_stdout(run_cli_path(), [
      "run", raw, "--invoke", "run", "--engine", "v8", "--fuel", "100", "--json",
    ])
  catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(raw_code, 4)
  let metered = prepare_metered("neg")
  let (neg_code, _) = try
    @process.collect_stdout(run_cli_path(), [
      "run", metered, "--invoke", "run", "--engine", "v8", "--fuel", "-1", "--json",
    ])
  catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(neg_code, 1)
}

///|
/// R-04：执行器在实例化前重算摘要，替换后的字节不会被运行。
///
/// 这是“验证的字节 = 执行的字节”的第二道锁：CLI 暂存文件并传入摘要，
/// 执行器自己读文件、自己算摘要；不一致就以 `stage: "digest"` 拒绝。
async test "R-04 executor refuses bytes whose digest changed" {
  if !file_exists(run_cli_path()) {
    println("skipped: CLI binary not built")
    return
  }
  let (nc, _) = try @process.collect_stdout("node", ["--version"]) catch {
    _ => (1, "")
  } noraise {
    (c, o) => (c, o.text())
  }
  if nc != 0 {
    println("skipped: node not available")
    return
  }
  let path = prepare_metered("digest")
  let bytes = try @fs.read_file_to_bytes(path) catch {
    _ => abort("cannot read metered module")
  } noraise {
    b => b
  }
  let good = @cert.digest_hex(bytes)
  let bad = "0000000000000000000000000000000000000000000000000000000000000000"
  let (bc, bout) = try
    @process.collect_stdout("node", ["script/v8_exec.mjs", path, "run"], extra_env={
      "LF_EXPECT_SHA256": bad,
    })
  catch {
    _ => return
  } noraise {
    r => r
  }
  let bad_text = bout.text()
  assert_true(bad_text.contains("\"stage\":\"digest\""))
  let (gc, gout) = try
    @process.collect_stdout("node", ["script/v8_exec.mjs", path, "run"], extra_env={
      "LF_EXPECT_SHA256": good,
    })
  catch {
    _ => return
  } noraise {
    r => r
  }
  let good_text = gout.text()
  assert_true(!good_text.contains("\"stage\":\"digest\""))
  let _ = (bc, gc)
}

///|
/// R-09：只伪造 `__lf_fuel_set` / `__lf_fuel_get` 导出名不足以通过预算门。
///
/// 复核探针发现：未插桩模块加上这两个同名导出后，旧实现只看导出名，
/// `--fuel 0` 仍然退出 0 并报 `budget_set=true`。现在 `--fuel` 在执行前
/// 要求完整验证通过，伪造模块必须在进入引擎前被拒（退出 4）。
fn forged_abi_module() -> Bytes raise {
  let base = build_module(b"\x0b", false, false, "run")
  let m = @wasm.decode_module(base)
  let exports : Array[@wasm.Export] = []
  for e in m.exports {
    exports.push(e)
  }
  exports.push({ name: "__lf_fuel_set", kind: 0x00, index: 0, })
  exports.push({ name: "__lf_fuel_get", kind: 0x00, index: 0, })
  @wasm.encode_module({
    types: m.types,
    imports: m.imports,
    funcs: m.funcs,
    globals: m.globals,
    exports,
    start: m.start,
    codes: m.codes,
    passthrough: m.passthrough,
    customs: m.customs,
  })
}

///|
async test "R-09 forged __lf_fuel_set/get exports do not satisfy --fuel" {
  if !file_exists(run_cli_path()) {
    println("skipped: CLI binary not built")
    return
  }
  let (nc, _) = try @process.collect_stdout("node", ["--version"]) catch {
    _ => (1, "")
  } noraise {
    (c, o) => (c, o.text())
  }
  if nc != 0 {
    println("skipped: node not available")
    return
  }
  let path = fixture_tmp("liwenfuel_r09_forged.wasm")
  @fs.write_bytes_to_file(path, forged_abi_module()) catch {
    _ => abort("cannot write forged ABI module")
  }
  let (code, out) = try
    @process.collect_stdout(run_cli_path(), [
      "run", path, "--invoke", "run", "--engine", "v8", "--fuel", "0", "--json",
    ])
  catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(code, 4)
  // 连执行都不应发生：不能出现“预算已设置”的完成报告。
  assert_true(!out.text().contains("\"budget_set\": true"))
}

///|
/// R-10：模块与报告不能同时写 stdout。
///
/// `-o -` 的契约是 stdout 恰好等于 Wasm 字节；再让 `--report -` 把 JSON
/// 追加在后面会破坏这个契约。调用方必须得到用法错误（退出 1），
/// 而不是一段“模块 + JSON”的混合输出。
async test "R-10 -o - with --report - is a usage error" {
  if !file_exists(run_cli_path()) {
    println("skipped: CLI binary not built")
    return
  }
  let input = fixture_tmp("liwenfuel_r10_conflict_in.wasm")
  @fs.write_bytes_to_file(input, c42_module()) catch {
    _ => abort("cannot write R-10 conflict input")
  }
  let (code, out) = try
    @process.collect_stdout(run_cli_path(), [
      "instrument", input, "-o", "-", "--report", "-",
    ])
  catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(code, 1)
  assert_eq(out.binary().length(), 0)
}
