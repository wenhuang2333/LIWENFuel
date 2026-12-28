///|
/// 构造模块：可选内存节，可选 start 函数，一个函数体与一个导出。
pub fn build_module(
  body : Bytes,
  with_memory : Bool,
  with_start : Bool,
  export_name : String,
) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
    res.push(b)
  }
  // 类型节：一个 () -> ()
  for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
    res.push(b)
  }
  // 函数节：一个函数
  for b in b"\x03\x02\x01\x00".to_array() {
    res.push(b)
  }
  if with_memory {
    for b in b"\x05\x03\x01\x00\x01".to_array() {
      res.push(b)
    }
  }
  // 导出
  let name_bytes = @utf8.encode(export_name)
  let payload : Array[Byte] = []
  payload.push(b'\x01')
  for
    b in @wasm.encode_uleb32(name_bytes.length().reinterpret_as_uint()).to_array() {
    payload.push(b)
  }
  for b in name_bytes.to_array() {
    payload.push(b)
  }
  payload.push(b'\x00')
  payload.push(b'\x00')
  push_section(res, 7, payload)
  // start 节
  if with_start {
    push_section(res, 8, [b'\x00'])
  }
  // 代码节
  let fb : Array[Byte] = []
  fb.push(b'\x00')
  for b in body.to_array() {
    fb.push(b)
  }
  let code_payload : Array[Byte] = []
  code_payload.push(b'\x01')
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
    code_payload.push(b)
  }
  for b in fb {
    code_payload.push(b)
  }
  push_section(res, 10, code_payload)
  Bytes::from_array(res)
}

///|
/// 追加一个节。
fn push_section(res : Array[Byte], id : Byte, payload : Array[Byte]) -> Unit {
  res.push(id)
  for
    b in @wasm.encode_uleb32(payload.length().reinterpret_as_uint()).to_array() {
    res.push(b)
  }
  for b in payload {
    res.push(b)
  }
}

///|
/// 插桩 + 验证，返回验证报告。
pub fn instrument_and_verify(
  body : Bytes,
  with_memory : Bool,
) -> @verify.VerifyReport raise {
  let input = build_module(body, with_memory, false, "run")
  let out = @instrument.instrument(input, @instrument.Config::default())
  @verify.verify(out.bytes, Some(input), @verify.VerifyConfig::default())
}

///|
// 只有 native 目标上的测试文件使用临时文件路径。
#cfg(target="native")
fn fixture_tmp(name : String) -> String {
  let dir = @env.get_env_var("TMPDIR").unwrap_or(
    @env.get_env_var("TEMP").unwrap_or(
      @env.get_env_var("TMP").unwrap_or("/tmp"),
    ),
  )
  dir + "/" + name
}
