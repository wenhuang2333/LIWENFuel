///|
/// 符号化 Bound 的**形态分析**契约（I-03）：条件上界必须是真上界。
///
/// 旧实现只扫导出函数一层：内部调用按 20 计、循环当直线代码、动态指令的
/// 操作数来源不做检查。结果是“条件上界”可能远小于实际成本——方向错误。
/// 这里固定四条拒绝/计入规则：
/// 1. 内部调用递归计入被调函数成本；
/// 2. 循环拒绝，不做线性化近似；
/// 3. 动态指令的规模必须来自函数参数或常数，来自局部变量则拒绝；
/// 4. 成本表达式用到的参数必须有调用方给的约束。

///|
/// CLI 路径。
fn ss_cli() -> String {
  "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
}

///|
/// 构造两个 `() -> ()` 函数的模块（导出 func 0，memory 1 页）。
fn ss_pair_module(f0 : Bytes, f1 : Bytes) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  // type: () -> ()
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  // func: 两个，均为 type 0
  for b in b"\x03\x03\x02\x00\x00".to_array() {
    res.push(b)
  }
  // memory: min 1
  for b in b"\x05\x03\x01\x00\x01".to_array() {
    res.push(b)
  }
  // export run -> func 0
  for b in b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00".to_array() {
    res.push(b)
  }
  let payload : Array[Byte] = [b'\x02']
  for body in [f0, f1] {
    let fb : Array[Byte] = [b'\x00']
    for x in body.to_array() {
      fb.push(x)
    }
    for x in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
      payload.push(x)
    }
    for x in fb {
      payload.push(x)
    }
  }
  res.push(b'\x0a')
  for b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
/// 构造 `(i32 n) -> i32` 单函数模块：`memory.fill(0, 1, n) ; return n`。
fn ss_param_module(prefix~ : Bytes = b"") -> Bytes {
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
  for b in b"\x05\x03\x01\x00\x01".to_array() {
    res.push(b)
  }
  for b in b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00".to_array() {
    res.push(b)
  }
  let body = b"\x00" + prefix + b"\x41\x00\x41\x01\x20\x00\xfc\x0b\x00\x20\x00\x0b"
  let payload : Array[Byte] = [b'\x01']
  for x in @wasm.encode_uleb32(body.length().reinterpret_as_uint()).to_array() {
    payload.push(x)
  }
  for b in body.to_array() {
    payload.push(b)
  }
  res.push(b'\x0a')
  for b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
/// 跑一次 `bound --symbolic`，返回（退出码，stdout）。
async fn ss_run(path : String, extra : Array[String]) -> (Int, String) {
  let args : Array[String] = ["bound", path, "--symbolic"]
  for a in extra {
    args.push(a)
  }
  let (code, out) = @process.collect_stdout(ss_cli(), args) catch {
    _ => (1, "")
  } noraise {
    (c, o) => (c, o.text())
  }
  (code, out)
}

///|
async test "I-03 internal call cost is counted, not a flat 20" {
  if !file_exists(ss_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  // func 0: i32.const 0 ; i32.const 0 ; i32.const 8 ; memory.fill ; call 1
  // func 1: 1000 × (i32.const 0 ; drop)
  let many : Array[Byte] = []
  let mut i = 0
  while i < 1000 {
    many.push(b'\x41')
    many.push(b'\x00')
    many.push(b'\x1a')
    i = i + 1
  }
  let f0 : Array[Byte] = [
    b'\x41', b'\x00', b'\x41', b'\x00', b'\x41', b'\x08', b'\xfc', b'\x0b', b'\x00',
    b'\x10', b'\x01', b'\x0b',
  ]
  many.push(b'\x0b')
  let path = fixture_tmp("liwenfuel_sym_call.wasm")
  try @fs.write_bytes_to_file(
    path,
    ss_pair_module(Bytes::from_array(f0), Bytes::from_array(many)),
  ) catch {
    _ => ()
  }
  let (code, text) = ss_run(path, ["--json"])
  assert_eq(code, 0)
  // 3 条压栈 + memory.fill(10 + 1) + call(5) + 1000×2 = 2019
  assert_true(text.contains("\"expression\": \"2019\""))
}

///|
async test "I-03 a loop is refused, not silently linearised" {
  if !file_exists(ss_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  // loop ( i32.const 0 ; i32.const 0 ; i32.const 8 ; memory.fill ; br 0 ) end
  let f0 : Array[Byte] = [
    b'\x03', b'\x40',
    b'\x41', b'\x00', b'\x41', b'\x00', b'\x41', b'\x08',
    b'\xfc', b'\x0b', b'\x00',
    b'\x0c', b'\x00',
    b'\x0b', b'\x0b',
  ]
  let path = fixture_tmp("liwenfuel_sym_loop.wasm")
  try @fs.write_bytes_to_file(path, ss_pair_module(Bytes::from_array(f0), b"\x0b")) catch {
    _ => ()
  }
  let (code, text) = ss_run(path, ["--param", "0:0:1024"])
  assert_eq(code, 1)
  assert_false(text.contains("\"bound_type\""))
}

///|
async test "I-03 a size taken from a local is refused" {
  if !file_exists(ss_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  // locals=1(i32) ; i32.const 0 ; i32.const 0 ; local.get 0 ; memory.fill ; end
  // local.get 0 指向局部变量而不是参数，调用方无法为它给出约束。
  let f0 : Array[Byte] = [
    b'\x01', b'\x01', b'\x7f',
    b'\x41', b'\x00', b'\x41', b'\x00', b'\x20', b'\x00',
    b'\xfc', b'\x0b', b'\x00', b'\x0b',
  ]
  let path = fixture_tmp("liwenfuel_sym_local.wasm")
  try @fs.write_bytes_to_file(path, ss_pair_module(Bytes::from_array(f0), b"\x0b")) catch {
    _ => ()
  }
  let (code, text) = ss_run(path, ["--param", "0:0:1024"])
  assert_eq(code, 1)
  assert_false(text.contains("\"bound_type\""))
}

///|
/// 条件上界必须带上参数的 Wasm 类型语义：类型、位宽、符号解释、区间。
async test "I-03 parameter semantics are part of the conditional bound" {
  if !file_exists(ss_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  let path = fixture_tmp("liwenfuel_sym_param.wasm")
  try @fs.write_bytes_to_file(path, ss_param_module()) catch {
    _ => ()
  }
  let (code, text) = ss_run(path, ["--param", "0:0:1024", "--json"])
  assert_eq(code, 0)
  assert_true(text.contains("\"wasm_type\": \"i32\""))
  assert_true(text.contains("\"bit_width\": 32"))
  assert_true(text.contains("\"interpretation\": \"unsigned\""))
  assert_true(text.contains("\"minimum\": 0"))
  assert_true(text.contains("\"maximum\": 1024"))
  // 数学上界 ≠ 已强制执行的参数检查。
  assert_true(text.contains("\"precondition_enforced\": false"))
}

///|
async test "I-03 a written parameter cannot be used as an invocation constraint" {
  if !file_exists(ss_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  let path = fixture_tmp("liwenfuel_sym_written_param.wasm")
  @fs.write_bytes_to_file(path, ss_param_module(prefix=b"\x41\x01\x21\x00"))
  let (code, text) = ss_run(path, ["--param", "0:0:1024", "--json"])
  assert_eq(code, 1)
  assert_false(text.contains("\"bound_type\""))
}

///|
/// 约束超出 u32 域时不可能由 i32 实参满足，必须拒绝。
async test "I-03 a constraint outside the u32 domain is refused" {
  if !file_exists(ss_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  let path = fixture_tmp("liwenfuel_sym_u32.wasm")
  try @fs.write_bytes_to_file(path, ss_param_module()) catch {
    _ => ()
  }
  let (code, text) = ss_run(path, ["--param", "0:0:4294967296"])
  assert_eq(code, 1)
  assert_false(text.contains("\"bound_type\""))
}

///|
async test "I-03 a parameter that drives cost must carry a constraint" {
  if !file_exists(ss_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  let path = fixture_tmp("liwenfuel_sym_unconstrained.wasm")
  try @fs.write_bytes_to_file(path, ss_param_module()) catch {
    _ => ()
  }
  // 成本由 n0 驱动，却只约束了 n1：条件缺了真正决定成本的那个参数。
  let (code, text) = ss_run(path, ["--param", "1:0:1024"])
  assert_eq(code, 1)
  assert_false(text.contains("\"bound_type\""))
}

///|
async test "I-03 a constraint that admits negative sizes is refused" {
  if !file_exists(ss_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  let path = fixture_tmp("liwenfuel_sym_negative.wasm")
  try @fs.write_bytes_to_file(path, ss_param_module()) catch {
    _ => ()
  }
  // 规模参数按 u32 解释：-1 会被零扩展成 4294967295，表达式在该点不是上界。
  let (code, text) = ss_run(path, ["--param", "0:-5:1024"])
  assert_eq(code, 1)
  assert_false(text.contains("\"bound_type\""))
}

///|
/// 构造 `(i32 a, i32 b) -> i32` 的 caller 与 `(i32 n) -> i32` 的 callee：
///
/// ```
/// callee(n): memory.fill(0, 1, n); return n
/// caller(a, b): return callee(b)
/// ```
///
/// 成本表达式只应出现在 `b`（参数 1）上；若分析器不做代换，会错误地
/// 把 callee 的 `n0` 当成 caller 的 `n0`（也就是 `a`）。
fn ss_caller_module() -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  // 两个类型：(i32)->i32，然后 (i32,i32)->i32
  for b in b"\x01\x0c\x02\x60\x01\x7f\x01\x7f\x60\x02\x7f\x7f\x01\x7f".to_array() {
    res.push(b)
  }
  // 两个函数：func0 = type1（caller），func1 = type0（callee）
  for b in b"\x03\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  // memory 1 页
  for b in b"\x05\x03\x01\x00\x01".to_array() {
    res.push(b)
  }
  // export run -> func 0
  for b in b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00".to_array() {
    res.push(b)
  }
  // code：caller（6 字节）、callee（13 字节）
  for b in b"\x0a\x16\x02\x06\x00\x20\x01\x10\x01\x0b\x0d\x00\x41\x00\x41\x01\x20\x00\xfc\x0b\x00\x20\x00\x0b".to_array() {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
async test "R-07 callee parameters are substituted with caller arguments" {
  if !file_exists(ss_cli()) {
    println("skipped: CLI binary not built")
    return
  }
  let path = fixture_tmp("liwenfuel_sym_subst.wasm")
  try @fs.write_bytes_to_file(path, ss_caller_module()) catch {
    _ => ()
  }
  let (code, text) = ss_run(path, [
    "--param", "0:0:1024", "--param", "1:0:1024", "--json",
  ])
  assert_eq(code, 0)
  // 表达式必须落在 n1（caller 的第二个参数），而不是 callee 的 n0。
  // 约束文本里出现 `n0` 是正常的（caller 也有第一个参数），所以只检查表达式。
  assert_true(text.contains("\"expression\""))
  assert_true(text.contains("ceil_div(n1, 8)"))
  assert_false(text.contains("ceil_div(n0"))
}
