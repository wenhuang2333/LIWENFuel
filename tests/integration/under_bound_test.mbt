///|
/// P1 `run --under-bound` 的端到端契约（决策 §3）。
///
/// 五条要固定的行为：
/// 1. claim 绑定模块与导出；生成 claim 的模块、`--invoke` 必须匹配；
/// 2. 实参违反前提时拒绝（退出 2），不带着更贵的实参执行；
/// 3. 上界超过预算时在执行前拒绝（退出 20）；
/// 4. 正常执行后实际用量不得超过上界；伪造偏小的 claim 会被运行时复核抓住（退出 3）；
/// 5. 缺证书或缺预算时明确拒绝，不静默跳过检查。
///
/// 需要 node 与已构建的 CLI；缺失时跳过并写出原因。

///|
/// 两次调用之间共享的前置条件。
async fn ub_ready() -> Bool {
  if !file_exists(sym_cli()) {
    println("skipped: CLI binary not built")
    return false
  }
  let (nc, _) = @process.collect_stdout("node", ["--version"]) catch {
    _ => (1, "")
  } noraise {
    (c, o) => (c, o.text())
  }
  if nc != 0 {
    println("skipped: node not available")
    return false
  }
  true
}

///|
/// 准备一个目录：原模块、计量模块、claim。
async fn ub_setup(tag : String) -> String? {
  let dir = "/tmp/liwenfuel_ub_" + tag
  let _ = try @fs.create_dir(dir) catch {
    _ => ()
  } noraise {
    _ => ()
  }
  let orig = dir + "/orig.wasm"
  try @fs.write_bytes_to_file(orig, sym_module()) catch {
    _ => return None
  }
  let metered = dir + "/metered.wasm"
  let (ic, _) = @process.collect_stdout(sym_cli(), [
    "instrument", orig, "-o", metered,
  ]) catch {
    _ => return None
  } noraise {
    r => r
  }
  if ic != 0 {
    return None
  }
  let claim = dir + "/claim.json"
  let (bc, _) = @process.collect_stdout(sym_cli(), [
    "bound", orig, "--symbolic", "--param", "0:0:1024", "--report", claim, "--json",
  ]) catch {
    _ => return None
  } noraise {
    r => r
  }
  if bc != 0 {
    return None
  }
  Some(dir)
}

///|
/// 与 `sym_module` 不同的模块：`() -> i32 = 7`，用于绑定测试。
fn ub_other_module() -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x01\x05\x01\x60\x00\x01\x7f".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  for b in b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00".to_array() {
    res.push(b)
  }
  let body : Array[Byte] = [b'\x00', b'\x41', b'\x07', b'\x0b']
  let payload : Array[Byte] = [b'\x01', body.length().to_byte()]
  for b in body {
    payload.push(b)
  }
  res.push(b'\x0a')
  res.push(payload.length().to_byte())
  for b in payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
async test "P1 run --under-bound succeeds within the claim and reports the measured cost" {
  if !ub_ready() {
    return
  }
  let dir = match ub_setup("ok") {
    Some(d) => d
    None => {
      abort("under-bound setup failed")
    }
  }
  let (code, out) = @process.collect_stdout(sym_cli(), [
    "run", dir + "/metered.wasm", "--invoke", "run", "--engine", "v8",
    "--fuel", "100", "--arg", "5", "--under-bound", dir + "/claim.json", "--original", dir + "/orig.wasm", "--json",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  let text = out.text()
  assert_eq(code, 0)
  assert_true(text.contains("\"conditional_bound\""))
  assert_true(text.contains("\"value\": 15"))
  assert_true(text.contains("\"precondition_enforced\": true"))
  assert_true(text.contains("\"within_bound\": true"))
  assert_true(text.contains("\"fuel_used\": 15"))
}

///|
async test "P1 run --under-bound refuses a budget below the claim" {
  if !ub_ready() {
    return
  }
  let dir = match ub_setup("budget") {
    Some(d) => d
    None => {
      abort("under-bound setup failed")
    }
  }
  let (code, _) = @process.collect_stdout(sym_cli(), [
    "run", dir + "/metered.wasm", "--invoke", "run", "--engine", "v8",
    "--fuel", "10", "--arg", "5", "--under-bound", dir + "/claim.json", "--original", dir + "/orig.wasm",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  // 15 > 10：执行前拒绝，退出 20（燃料不足），不进入引擎。
  assert_eq(code, 20)
}

///|
async test "P1 run --under-bound refuses an argument outside the precondition" {
  if !ub_ready() {
    return
  }
  let dir = match ub_setup("arg") {
    Some(d) => d
    None => {
      abort("under-bound setup failed")
    }
  }
  let (code, _) = @process.collect_stdout(sym_cli(), [
    "run", dir + "/metered.wasm", "--invoke", "run", "--engine", "v8",
    "--fuel", "100", "--arg", "1025", "--under-bound", dir + "/claim.json", "--original", dir + "/orig.wasm",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(code, 2)
}

///|
async test "P1 run --under-bound rejects a forged smaller bound after execution" {
  if !ub_ready() {
    return
  }
  let dir = match ub_setup("forged") {
    Some(d) => d
    None => {
      abort("under-bound setup failed")
    }
  }
  let sha = @cert.digest_hex(sym_module())
  // 1）只改表达式、不重算摘要：R-08 要求在**执行前**就拒绝（退出 2）。
  let forged = dir + "/forged.json"
  let forged_text = "{\n" +
    "  \"export\": \"run\",\n" +
    "  \"module_sha256\": \"" + sha + "\",\n" +
    "  \"bound_type\": \"conditional\",\n" +
    "  \"expression\": \"n0\",\n" +
    "  \"verification_level\": \"conditional-bound\",\n" +
    "  \"constraints\": \"n0 in [0, 1024]\\n\"\n" +
    "}\n"
  try @fs.write_bytes_to_file(forged, @utf8.encode(forged_text)) catch {
    _ => return
  }
  let (code, _) = @process.collect_stdout(sym_cli(), [
    "run", dir + "/metered.wasm", "--invoke", "run", "--engine", "v8",
    "--fuel", "100", "--arg", "5", "--under-bound", forged, "--original", dir + "/orig.wasm", "--json",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(code, 2)

  // 2）伪造者自己重算摘要，让 claim 在语法上自洽：声明上界 5、实际 15，
  //    调用前检查放行，运行时差分复核必须拒绝（退出 3）。
  let expr = @symbolic.parse_expr("n0") catch {
    _ => abort("cannot parse n0")
  } noraise {
    x => x
  }
  let cons : Array[@symbolic.ParamConstraint] = [
    { param_index: 0, lo: 0L, hi: 1024L },
  ]
  let signed = dir + "/signed.json"
  let signed_text = "{\n" +
    "  \"export\": \"run\",\n" +
    "  \"module_sha256\": \"" + sha + "\",\n" +
    "  \"bound_type\": \"conditional\",\n" +
    "  \"expression\": \"n0\",\n" +
    "  \"expression_hash\": \"" + expr.sha256() + "\",\n" +
    "  \"verification_level\": \"conditional-bound\",\n" +
    "  \"constraints\": \"n0 in [0, 1024]\\n\",\n" +
    "  \"constraint_hash\": \"" + @symbolic.constraints_sha256(cons) + "\"\n" +
    "}\n"
  try @fs.write_bytes_to_file(signed, @utf8.encode(signed_text)) catch {
    _ => return
  }
  let (code2, out) = @process.collect_stdout(sym_cli(), [
    "run", dir + "/metered.wasm", "--invoke", "run", "--engine", "v8",
    "--fuel", "100", "--arg", "5", "--under-bound", signed, "--original", dir + "/orig.wasm", "--json",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  let text_out = out.text()
  assert_eq(code2, 3)
  assert_true(text_out.contains("\"within_bound\": false"))
}

///|
async test "P1 run --under-bound binds the claim to the module and export" {
  if !ub_ready() {
    return
  }
  let dir = match ub_setup("binding") {
    Some(d) => d
    None => {
      abort("under-bound setup failed")
    }
  }
  // 另一个模块：claim 的 module_sha256 不匹配。
  let other = dir + "/other.wasm"
  try @fs.write_bytes_to_file(other, ub_other_module()) catch {
    _ => return
  }
  let (oc, _) = @process.collect_stdout(sym_cli(), [
    "instrument", other, "-o", dir + "/other_metered.wasm",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  if oc != 0 {
    abort("instrument of the second module failed")
  }
  let (c1, _) = @process.collect_stdout(sym_cli(), [
    "run", dir + "/other_metered.wasm", "--invoke", "run", "--engine", "v8",
    "--fuel", "100", "--under-bound", dir + "/claim.json", "--original", dir + "/orig.wasm",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(c1, 2)
  // 导出名不匹配。
  let (c2, _) = @process.collect_stdout(sym_cli(), [
    "run", dir + "/metered.wasm", "--invoke", "other", "--engine", "v8",
    "--fuel", "100", "--arg", "5", "--under-bound", dir + "/claim.json", "--original", dir + "/orig.wasm",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(c2, 2)
}

///|
async test "P1 run --under-bound fails closed without a budget or a receipt" {
  if !ub_ready() {
    return
  }
  let dir = match ub_setup("closed") {
    Some(d) => d
    None => {
      abort("under-bound setup failed")
    }
  }
  // 没有 --original：不能做 V3 擦除等价，退出 2。
  let (c0, _) = @process.collect_stdout(sym_cli(), [
    "run", dir + "/metered.wasm", "--invoke", "run", "--engine", "v8",
    "--fuel", "100", "--arg", "5", "--under-bound", dir + "/claim.json",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(c0, 2)
  // 没有 --fuel：没有预算就无法比较，退出 1。
  let (c1, _) = @process.collect_stdout(sym_cli(), [
    "run", dir + "/metered.wasm", "--invoke", "run", "--engine", "v8",
    "--arg", "5", "--under-bound", dir + "/claim.json", "--original", dir + "/orig.wasm",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(c1, 1)
  // --cert off 的模块没有证书，无法绑定 claim，退出 2。
  let nocert = dir + "/nocert.wasm"
  let (ic, _) = @process.collect_stdout(sym_cli(), [
    "instrument", dir + "/orig.wasm", "-o", nocert, "--cert", "off",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  if ic != 0 {
    abort("instrument --cert off failed")
  }
  let (c2, _) = @process.collect_stdout(sym_cli(), [
    "run", nocert, "--invoke", "run", "--engine", "v8",
    "--fuel", "100", "--arg", "5", "--under-bound", dir + "/claim.json", "--original", dir + "/orig.wasm",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(c2, 2)
}

///|
async test "P1 run --under-bound checks measured fuel on a guest-trap path" {
  if !ub_ready() {
    return
  }
  let dir = match ub_setup("trap") {
    Some(d) => d
    None => abort("under-bound setup failed")
  }
  let m = @wasm.decode_module(sym_module())
  let instrs = m.codes[0].instrs.copy()
  instrs.insert(instrs.length() - 1, {
    opcode: 0x00, name: "unreachable", imm: @wasm.Imm::None, offset: -1,
  })
  let codes = m.codes.copy()
  codes[0] = { locals: m.codes[0].locals, instrs }
  let trap_module = @wasm.encode_module({
    types: m.types, imports: m.imports, funcs: m.funcs, globals: m.globals,
    exports: m.exports, start: m.start, codes,
    passthrough: m.passthrough, customs: m.customs,
  })
  let orig = dir + "/trap.wasm"
  try @fs.write_bytes_to_file(orig, trap_module) catch {
    _ => abort("cannot write trap fixture")
  } noraise {
    _ => ()
  }
  let metered = dir + "/trap_metered.wasm"
  let (ic, _) = @process.collect_stdout(sym_cli(), [
    "instrument", orig, "-o", metered,
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(ic, 0)
  let expr = @symbolic.parse_expr("0") catch {
    _ => abort("cannot parse constant bound")
  } noraise {
    x => x
  }
  let cons : Array[@symbolic.ParamConstraint] = [
    { param_index: 0, lo: 0L, hi: 1024L },
  ]
  let claim = dir + "/trap_claim.json"
  let claim_text = "{\n" +
    "  \"export\": \"run\",\n" +
    "  \"module_sha256\": \"" + @cert.digest_hex(trap_module) + "\",\n" +
    "  \"bound_type\": \"conditional\",\n" +
    "  \"expression\": \"0\",\n" +
    "  \"expression_hash\": \"" + expr.sha256() + "\",\n" +
    "  \"verification_level\": \"conditional-bound\",\n" +
    "  \"constraints\": \"n0 in [0, 1024]\\n\",\n" +
    "  \"constraint_hash\": \"" + @symbolic.constraints_sha256(cons) + "\"\n" +
    "}\n"
  try @fs.write_bytes_to_file(claim, @utf8.encode(claim_text)) catch {
    _ => abort("cannot write trap claim")
  } noraise {
    _ => ()
  }
  let (code, out) = @process.collect_stdout(sym_cli(), [
    "run", metered, "--invoke", "run", "--engine", "v8",
    "--fuel", "100", "--arg", "5", "--under-bound", claim, "--original", orig, "--json",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  let text = out.text()
  assert_eq(code, 3)
  assert_true(text.contains("\"class\": \"guest_trap\""))
  assert_true(text.contains("\"within_bound\": false"))
  assert_false(text.contains("\"fuel_used\": null"))
}

///|
/// R-03：`run --under-bound` 执行前必须完整验证模块。
///
/// 旧实现只核对 claim 的模块/导出绑定，模块本身哪怕被删掉计量点也照跑。
/// 这里从真实插桩产物里删掉一个入口片段，保持证书字节不变，然后要求
/// 在**调用前**被验证器拒绝（退出 2），而不是进入 V8。
async test "R-03 run --under-bound verifies the module before executing" {
  if !ub_ready() {
    return
  }
  let dir = match ub_setup("verify") {
    Some(d) => d
    None => {
      abort("under-bound setup failed")
    }
  }
  let path = dir + "/metered.wasm"
  let bytes = try @fs.read_file_to_bytes(path) catch {
    _ => abort("cannot read metered module")
  } noraise {
    b => b
  }
  let m = @wasm.decode_module(bytes)
  let tampered = delete_range(m, first_eager(m), eager_len())
  try @fs.write_bytes_to_file(path, tampered) catch {
    _ => abort("cannot write tampered module")
  }
  let (code, _) = @process.collect_stdout(sym_cli(), [
    "run", path, "--invoke", "run", "--engine", "v8",
    "--fuel", "100", "--arg", "5", "--under-bound", dir + "/claim.json", "--original", dir + "/orig.wasm", "--json",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(code, 2)
}

///|
/// R-03：structural 通过不代表准入。保留全部计费点、只改一条业务指令时，
/// 必须由 original-bound 的 V3 比较在执行前拒绝。
async test "R-03 run --under-bound rejects a structurally valid business mutation" {
  if !ub_ready() {
    return
  }
  let dir = match ub_setup("business") {
    Some(d) => d
    None => abort("under-bound setup failed")
  }
  let path = dir + "/metered.wasm"
  let bytes = try @fs.read_file_to_bytes(path) catch {
    _ => abort("cannot read metered module")
  } noraise {
    b => b
  }
  let m = @wasm.decode_module(bytes)
  let instrs = m.codes[0].instrs.copy()
  let value_index = eager_len() + 1
  let old = instrs[value_index]
  assert_eq(old.opcode, 0x41)
  let is_one = match old.imm {
    @wasm.Imm::I32(v) => v == 1
    _ => false
  }
  assert_true(is_one)
  instrs[value_index] = {
    opcode: old.opcode, name: old.name, imm: @wasm.Imm::I32(2), offset: old.offset,
  }
  let mutated = replace_func0(m, instrs)
  let stale = @verify.verify(mutated, None, @verify.VerifyConfig::default())
  assert_false(stale.ok)
  let mutated_module = @wasm.decode_module(mutated)
  let mut payload : Bytes? = None
  for c in mutated_module.customs {
    if c.name == @cert.CERT_SECTION_NAME {
      payload = Some(c.payload)
    }
  }
  let cert = match payload {
    Some(p) => @cert.parse_certificate_strict(p) catch {
      _ => abort("cannot parse fixture certificate")
    } noraise {
      c => c
    }
    None => abort("fixture certificate missing")
  }
  // 证书不是签名；重算 erased_sha256 后，structural 会接受同一业务篡改。
  let forged_cert = { ..cert, erased_sha256: stale.erased_sha256 }
  let customs = mutated_module.customs.copy()
  for i in 0..<customs.length() {
    if customs[i].name == @cert.CERT_SECTION_NAME {
      customs[i] = { name: @cert.CERT_SECTION_NAME, payload: forged_cert.to_bytes() }
    }
  }
  let forged = @wasm.encode_module({
    types: mutated_module.types, imports: mutated_module.imports,
    funcs: mutated_module.funcs, globals: mutated_module.globals,
    exports: mutated_module.exports, start: mutated_module.start,
    codes: mutated_module.codes, passthrough: mutated_module.passthrough, customs,
  })
  assert_true(@verify.verify(forged, None, @verify.VerifyConfig::default()).ok)
  assert_false(@verify.verify(forged, Some(sym_module()), @verify.VerifyConfig::default()).ok)
  try @fs.write_bytes_to_file(path, forged) catch {
    _ => abort("cannot write business-mutated module")
  } noraise {
    _ => ()
  }
  let (code, _) = @process.collect_stdout(sym_cli(), [
    "run", path, "--invoke", "run", "--engine", "v8",
    "--fuel", "100", "--arg", "5", "--under-bound", dir + "/claim.json",
    "--original", dir + "/orig.wasm", "--json",
  ]) catch {
    _ => return
  } noraise {
    r => r
  }
  assert_eq(code, 2)
}
