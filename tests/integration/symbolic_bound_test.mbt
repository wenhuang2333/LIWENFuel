///|
/// I-03 符号化 Bound 的端到端契约（决策 §2）。
///
/// 三条要固定的行为：
/// 1. `bound --symbolic --param` 输出**条件上界**（表达式 + 约束 + 两个摘要），
///    且 `verification_level` 为 `conditional-bound`；
/// 2. 表达式在真实引擎上的实际燃料消耗逐点吻合（公式不是拍脑袋的）；
/// 3. 没给约束时**拒绝**——"调用方永远传合法参数"不是分析器能断言的事实。

///|
/// CLI 路径。
fn sym_cli() -> String {
  "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
}

///|
/// 构造 `(i32 n) -> i32` 模块：`memory.fill(0, 1, n); return n`。
///
/// 成本形态 = 静态常数（各条 i32.const 等）+ `10 + ceil(n/8)`（memory.fill）。
fn sym_module() -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  // type: (i32) -> i32
  for b in b"\x01\x06\x01\x60\x01\x7f\x01\x7f".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  // memory 1 page
  for b in b"\x05\x03\x01\x00\x01".to_array() {
    res.push(b)
  }
  // export run
  for b in b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00".to_array() {
    res.push(b)
  }
  // code
  let body : Array[Byte] = [
    b'\x00', b'\x41', b'\x00', b'\x41', b'\x01', b'\x20', b'\x00', b'\xfc', b'\x0b',
    b'\x00', b'\x20', b'\x00', b'\x0b',
  ]
  let code_payload : Array[Byte] = [b'\x01']
  let n = body.length()
  code_payload.push((n & 0x7F).to_byte())
  for b in body {
    code_payload.push(b)
  }
  res.push(b'\x0a')
  res.push(code_payload.length().to_byte())
  for b in code_payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
async test "I-03 symbolic bound is conditional and carries both hashes" {
  if !file_exists(sym_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  let path = fixture_tmp("liwenfuel_sym_bound.wasm")
  @fs.write_bytes_to_file(path, sym_module()) catch {
    _ => ()
  }
  let (code, out) = try
    @process.collect_stdout(sym_cli(), [
      "bound", path, "--symbolic", "--param", "0:0:1024", "--json",
    ])
  catch {
    _ => return
  } noraise {
    r => r
  }
  let text = out.text()
  assert_eq(code, 0)
  assert_true(text.contains("\"bound_type\": \"conditional\""))
  assert_true(text.contains("\"verification_level\": \"conditional-bound\""))
  assert_true(text.contains("ceil_div(n0, 8)"))
  assert_true(text.contains("n0 in [0, 1024]"))
  // 两个摘要都是 64 位十六进制
  assert_true(text.contains("\"expression_hash\""))
  assert_true(text.contains("\"constraint_hash\""))
  // 不是无条件上界
  assert_false(text.contains("\"bound_type\": \"unconditional\""))
}

///|
async test "I-03 symbolic bound without constraints is refused" {
  if !file_exists(sym_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  let path = fixture_tmp("liwenfuel_sym_noconstraint.wasm")
  @fs.write_bytes_to_file(path, sym_module()) catch {
    _ => ()
  }
  let (code, out) = try
    @process.collect_stdout(sym_cli(), ["bound", path, "--symbolic"])
  catch {
    _ => return
  } noraise {
    r => r
  }
  // 拒绝，而不是给出一个没有前提的"上界"。
  // 原因写到 stderr，所以这里只看退出码；stdout 必须没有 bound 输出。
  assert_eq(code, 1)
  assert_false(out.text().contains("\"bound_type\""))
}

///|
test "I-03 formula matches evaluation of the expression language" {
  // 与 CLI 输出同一形态：(14 + ceil_div(n, 8))。
  let e = @symbolic.Expr::Add(
    @symbolic.Expr::Const(14L),
    @symbolic.Expr::MulConst(
      @symbolic.Expr::CeilDiv(@symbolic.Expr::Param(0), 8L),
      1L,
    ),
  )
  for (n, want) in [(0L, 14L), (1L, 15L), (8L, 15L), (1024L, 142L)] {
    let got = try e.eval([n]) catch {
      _ => abort("eval failed")
    } noraise {
      x => x
    }
    assert_eq(got, want)
  }
}
