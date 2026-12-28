///|
/// 构造一个模块：函数 `f` 的函数体由给定的指令字节序列定义，带导出 `run`。
fn module_with_body(body : Bytes) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  // 导出 run
  for b in b"\x07\x07\x01\x03\x72\x75\x6e\x00\x00".to_array() {
    res.push(b)
  }
  let fb : Array[Byte] = []
  fb.push(b'\x00')
  for b in body.to_array() {
    fb.push(b)
  }
  let payload : Array[Byte] = []
  payload.push(b'\x01')
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
    payload.push(b)
  }
  for b in fb {
    payload.push(b)
  }
  res.push(b'\x0a')
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  Bytes::from_array(res)
}

///|
/// 默认配置插桩，返回 (输入, 输出, 结果)。
fn do_instrument(
  body : Bytes,
) -> (Bytes, Bytes, @instrument.InstrumentResult) raise {
  let input = module_with_body(body)
  let cfg = @instrument.Config::default()
  let result = @instrument.instrument(input, cfg)
  (input, result.bytes, result)
}

///|
test "FR-05 instrument appends ABI without changing original indices" {
  // i32.const 1 ; i32.const 2 ; i32.add ; end
  let (input, output, result) = do_instrument(b"\x41\x01\x41\x02\x6a\x0b")
  let m_in = @wasm.decode_module(input)
  let m_out = @wasm.decode_module(output)
  // 定义函数数量：原有 1 个 + 新增 7 个
  assert_eq(m_in.funcs.length(), 1)
  assert_eq(m_out.funcs.length(), 8)
  // 原导出保留
  assert_eq(m_out.exports[0].name, "run")
  assert_eq(m_out.exports[0].index, 0)
  // 新增三个 ABI 导出
  assert_eq(m_out.exports.length(), 4)
  assert_eq(m_out.exports[1].name, "__lf_fuel_get")
  assert_eq(m_out.exports[2].name, "__lf_fuel_set")
  assert_eq(m_out.exports[3].name, "__lf_status")
  // 新增两个全局
  assert_eq(m_out.globals.length(), 2)
  // 新增七个函数
  assert_eq(m_out.funcs.length(), 8)
  assert_eq(result.charge_points, 1)
  assert_eq(result.max_segment_cost, 3)
}

///|
test "FR-06 ABI export signatures" {
  let (_, output, _) = do_instrument(b"\x41\x01\x0b")
  let m = @wasm.decode_module(output)
  // funcs[0] 是原函数；新增项从 funcs[1] 起
  // __lf_fuel_get : () -> i64
  assert_eq(m.types[m.funcs[2]], b"\x60\x00\x01\x7e")
  // __lf_fuel_set : (i64) -> ()
  assert_eq(m.types[m.funcs[3]], b"\x60\x01\x7e\x00")
  // __lf_status : () -> i32
  assert_eq(m.types[m.funcs[4]], b"\x60\x00\x01\x7f")
}

///|
test "FR-06 G_FUEL initialized to start-fuel" {
  let (_, output, _) = do_instrument(b"\x41\x01\x0b")
  let m = @wasm.decode_module(output)
  // 全局 0 是 G_FUEL：0x7e 0x01 i64.const 100000000 end
  let g = m.globals[0]
  assert_eq(g[0], b'\x7e')
  assert_eq(g[1], b'\x01')
  // 解码初值
  let r = @wasm.Reader::new(g)
  let _ = r.read_byte()
  let _ = r.read_byte()
  assert_eq(r.read_byte(), b'\x42')
  assert_eq(@wasm.read_sleb64(r), 100000000L)
}

///|
test "FR-09 start-fuel configurable" {
  let input = module_with_body(b"\x41\x01\x0b")
  let cfg = @instrument.Config::{
    policy: @instrument.Policy::Strict,
    emit: @instrument.Emit::Inline,
    start_fuel: 500L,
    prefix: "__lf_",
    dynamic: @instrument.DynamicMode::Helper,
    keep_debug: false,
    cert: true,
  }
  let result = @instrument.instrument(input, cfg)
  let m = @wasm.decode_module(result.bytes)
  let g = m.globals[0]
  let r = @wasm.Reader::new(g)
  let _ = r.read_byte()
  let _ = r.read_byte()
  assert_eq(r.read_byte(), b'\x42')
  assert_eq(@wasm.read_sleb64(r), 500L)
}

///|
/// CM-08 回归：Emit::Call 尚未实现时必须 fail-closed 拒绝，不能静默回退到 inline。
test "CM-08 emit=call fails closed with LF-E002" {
  let input = module_with_body(b"\x41\x01\x0b")
  let cfg = @instrument.Config::{
    ..@instrument.Config::default(),
    emit: @instrument.Emit::Call,
  }
  let err = try @instrument.instrument(input, cfg) catch {
    e => e
  } noraise {
    _ => abort("expected LF-E002 for Emit::Call")
  }
  assert_eq(err.code(), "LF-E002")
}

///|
/// TR-01 回归：负数或大于 FUEL_MAX 的 start_fuel 必须拒绝。
test "TR-01 out-of-range start_fuel fails closed with LF-E005" {
  let input = module_with_body(b"\x41\x01\x0b")
  let cfg_neg = @instrument.Config::{
    ..@instrument.Config::default(),
    start_fuel: -1L,
  }
  let e1 = try @instrument.instrument(input, cfg_neg) catch {
    e => e
  } noraise {
    _ => abort("expected LF-E005 for negative start_fuel")
  }
  assert_eq(e1.code(), "LF-E005")
  let cfg_big = @instrument.Config::{
    ..@instrument.Config::default(),
    start_fuel: 4611686018427387904L,
  }
  let e2 = try @instrument.instrument(input, cfg_big) catch {
    e => e
  } noraise {
    _ => abort("expected LF-E005 for start_fuel > FUEL_MAX")
  }
  assert_eq(e2.code(), "LF-E005")
}

///|
test "FR-05 no new imports and no new locals" {
  let (input, output, _) = do_instrument(b"\x41\x01\x41\x02\x6a\x0b")
  let m_in = @wasm.decode_module(input)
  let m_out = @wasm.decode_module(output)
  assert_eq(m_out.imports.length(), m_in.imports.length())
  // 原函数体局部变量声明不变
  assert_eq(m_out.codes[0].locals.length(), m_in.codes[0].locals.length())
}

///|
test "LF-E003 export collision detected" {
  // 一个合法模块，导出名恰好是 __lf_status
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  let nm = "__lf_status"
  let name_bytes = @utf8.encode(nm)
  let payload : Array[Byte] = []
  payload.push(b'\x01') // 1 个导出
  for
    b in @wasm.encode_uleb32(name_bytes.length().reinterpret_as_uint()).to_array() {
    payload.push(b)
  }
  for b in name_bytes.to_array() {
    payload.push(b)
  }
  payload.push(b'\x00') // func
  payload.push(b'\x00') // index 0
  res.push(b'\x07')
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  // 代码节：一个空函数体
  for b in b"\x0a\x04\x01\x02\x00\x0b".to_array() {
    res.push(b)
  }
  let input = Bytes::from_array(res)
  let e = try
    @instrument.instrument(input, @instrument.Config::default())
  catch {
    err => err
  } noraise {
    _ => abort("expected")
  }
  assert_eq(e.code(), "LF-E003")
}

///|
test "FR-05 output is decodable and preserves instruction count plus fragments" {
  let (input, output, result) = do_instrument(b"\x41\x01\x41\x02\x6a\x0b")
  let m_in = @wasm.decode_module(input)
  let m_out = @wasm.decode_module(output)
  // 原函数体 = 原指令 + 一个片段（10 条）
  assert_eq(m_out.codes[0].instrs.length(), m_in.codes[0].instrs.length() + 10)
  assert_eq(result.charge_points, 1)
}

///|
test "INV-7 determinism: same input gives byte-identical output" {
  let input = module_with_body(b"\x41\x01\x41\x02\x6a\x0b")
  let r1 = @instrument.instrument(input, @instrument.Config::default())
  let r2 = @instrument.instrument(input, @instrument.Config::default())
  assert_eq(r1.bytes, r2.bytes)
}

///|
test "FR-07 dynamic instruction gets helper call" {
  // i32.const 1 ; memory.grow 0 ; end —— 需要内存节
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  // 内存节：1 个内存，限制 min=1
  for b in b"\x05\x03\x01\x00\x01".to_array() {
    res.push(b)
  }
  let body = b"\x41\x01\x40\x00\x1a\x0b"
  let fb : Array[Byte] = []
  fb.push(b'\x00')
  for b in body.to_array() {
    fb.push(b)
  }
  let payload : Array[Byte] = []
  payload.push(b'\x01')
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
    payload.push(b)
  }
  for b in fb {
    payload.push(b)
  }
  res.push(b'\x0a')
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
  let input = Bytes::from_array(res)
  let result = @instrument.instrument(input, @instrument.Config::default())
  assert_eq(result.dyn_grow, 1)
}
