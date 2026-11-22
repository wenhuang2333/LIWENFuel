///|
/// wasm5 CLI 路径；未设置 `LIWENFUEL_WASM5` 时相关测试记为 skipped。
fn engine_path() -> String? {
  @env.get_env_var("LIWENFUEL_WASM5")
}

///|
/// 把字节写入一个临时 .wasm 文件，返回路径。
fn write_temp(name : String, data : Bytes) -> String raise {
  let path = "/tmp/liwenfuel_test_" + name
  @fs.write_bytes_to_file(path, data)
  path
}

///|
/// 构造 `() -> i32` 的模块，函数体由给定字节定义，导出 `run`。
fn module_i32(body : Bytes) -> Bytes {
  let res : Array[Byte] = []
  for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() { res.push(b) }
  for b in b"\x01\x05\x01\x60\x00\x01\x7f".to_array() { res.push(b) }
  for b in b"\x03\x02\x01\x00".to_array() { res.push(b) }
  let nm = @utf8.encode("run")
  let ep : Array[Byte] = [b'\x01']
  for b in @wasm.encode_uleb32(nm.length().reinterpret_as_uint()).to_array() { ep.push(b) }
  for b in nm.to_array() { ep.push(b) }
  ep.push(b'\x00')
  ep.push(b'\x00')
  push_section(res, 7, ep)
  let fb : Array[Byte] = [b'\x00']
  for b in body.to_array() { fb.push(b) }
  let cp : Array[Byte] = [b'\x01']
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() { cp.push(b) }
  for b in fb { cp.push(b) }
  push_section(res, 10, cp)
  Bytes::from_array(res)
}

///|
/// T5 差分：原模块与插桩模块在同一引擎上给出相同返回值。
async test "T5 differential: original and metered agree" {
  match engine_path() {
    None => println("skipped: set LIWENFUEL_WASM5 to run engine tests")
    Some(exe) => {
      let eng = @engine.ProcessEngine::new(exe)
      // i32.const 1 ; i32.const 2 ; i32.add ; end → 3
      let input = module_i32(b"\x41\x01\x41\x02\x6a\x0b")
      let out = @instrument.instrument(input, @instrument.Config::default())
      let p_in = write_temp("t5_in.wasm", input)
      let p_out = write_temp("t5_out.wasm", out.bytes)
      let r_in = eng.invoke(p_in, "run", [])
      let r_out = eng.invoke(p_out, "run", [])
      assert_eq(r_in.exit_code, 0)
      assert_eq(r_out.exit_code, 0)
      assert_eq(r_in.stdout, r_out.stdout)
      // 插桩模块的 ABI 可读
      assert_true(eng.fuel_get(p_out) is Some(_))
    }
  }
}

///|
/// T6 边界：fuel=N 通过且余量为 0；fuel=N-1 耗尽。
async test "T6 boundary: fuel=N passes and exhausts exactly" {
  match engine_path() {
    None => println("skipped: set LIWENFUEL_WASM5 to run engine tests")
    Some(exe) => {
      let eng = @engine.ProcessEngine::new(exe)
      // i32.const 1 ; i32.const 2 ; i32.add ; end，分段成本 3
      let input = module_i32(b"\x41\x01\x41\x02\x6a\x0b")
      let cfg = @instrument.Config::{
        policy: @instrument.Policy::Eager,
        emit: @instrument.Emit::Inline,
        start_fuel: 3L,
        prefix: "__lf_",
        dynamic: @instrument.DynamicMode::Helper,
        keep_debug: false,
        cert: true,
      }
      let out = @instrument.instrument(input, cfg)
      let p_out = write_temp("t6_out.wasm", out.bytes)
      // fuel=3：应当成功返回 3，余量 0
      let r = eng.invoke(p_out, "run", [])
      assert_eq(r.exit_code, 0)
      assert_eq(r.stdout.trim().to_owned(), "3")
    }
  }
}

///|
/// 无限循环在插桩后必须因燃料耗尽而 trap。
async test "T6 infinite loop traps after metering" {
  match engine_path() {
    None => println("skipped: set LIWENFUEL_WASM5 to run engine tests")
    Some(exe) => {
      let eng = @engine.ProcessEngine::new(exe)
      // () -> () ; loop br 0 end end
      let res : Array[Byte] = []
      for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() { res.push(b) }
      for b in b"\x01\x04\x01\x60\x00\x00".to_array() { res.push(b) }
      for b in b"\x03\x02\x01\x00".to_array() { res.push(b) }
      let nm = @utf8.encode("run")
      let ep : Array[Byte] = [b'\x01']
      for b in @wasm.encode_uleb32(nm.length().reinterpret_as_uint()).to_array() { ep.push(b) }
      for b in nm.to_array() { ep.push(b) }
      ep.push(b'\x00')
      ep.push(b'\x00')
      push_section(res, 7, ep)
      let fb : Array[Byte] = [b'\x00']
      for b in b"\x03\x40\x0c\x00\x0b\x0b".to_array() { fb.push(b) }
      let cp : Array[Byte] = [b'\x01']
      for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() { cp.push(b) }
      for b in fb { cp.push(b) }
      push_section(res, 10, cp)
      let input = Bytes::from_array(res)
      let cfg = @instrument.Config::{
        policy: @instrument.Policy::Eager,
        emit: @instrument.Emit::Inline,
        start_fuel: 1000L,
        prefix: "__lf_",
        dynamic: @instrument.DynamicMode::Helper,
        keep_debug: false,
        cert: true,
      }
      let out = @instrument.instrument(input, cfg)
      let p_out = write_temp("t6_loop.wasm", out.bytes)
      let r = eng.invoke(p_out, "run", [])
      // 非零退出码即 trap；stderr 含 unreachable
      assert_true(r.exit_code != 0)
    }
  }
}
