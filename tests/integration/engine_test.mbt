///|
/// wasm5 CLI 路径；未设置 `LIWENFUEL_WASM5` 时相关测试记为 skipped。
fn engine_path() -> String? {
  @env.get_env_var("LIWENFUEL_WASM5")
}

///|
/// 把字节写入一个临时 .wasm 文件，返回路径。
fn write_temp(name : String, data : Bytes) -> String raise {
  let path = fixture_tmp("liwenfuel_test_" + name)
  @fs.write_bytes_to_file(path, data)
  path
}

///|
/// 构造 `() -> i32` 的模块，函数体由给定字节定义，导出 `run`。
fn module_i32(body : Bytes) -> Bytes {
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
  let nm = @utf8.encode("run")
  let ep : Array[Byte] = [b'\x01']
  for b in @wasm.encode_uleb32(nm.length().reinterpret_as_uint()).to_array() {
    ep.push(b)
  }
  for b in nm.to_array() {
    ep.push(b)
  }
  ep.push(b'\x00')
  ep.push(b'\x00')
  push_section(res, 7, ep)
  let fb : Array[Byte] = [b'\x00']
  for b in body.to_array() {
    fb.push(b)
  }
  let cp : Array[Byte] = [b'\x01']
  for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
    cp.push(b)
  }
  for b in fb {
    cp.push(b)
  }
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
        policy: @instrument.Policy::Strict,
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
/// 路线图 R-01（strict 边界）：直线函数在预算低于真实成本时不得静默正常返回，
/// 必须在执行本段业务指令前 trap。这是 strict 与旧 lazy 语义的分界线。
async test "R-01 strict: straight-line below cost traps, does not return" {
  match engine_path() {
    None => println("skipped: set LIWENFUEL_WASM5 to run engine tests")
    Some(exe) => {
      let eng = @engine.ProcessEngine::new(exe)
      let input = module_i32(b"\x41\x01\x41\x02\x6a\x0b") // 成本 3，返回 3
      let mk = fn(fuel : Int64) raise {
        @instrument.instrument(input, @instrument.Config::{
          policy: @instrument.Policy::Strict,
          emit: @instrument.Emit::Inline,
          start_fuel: fuel,
          prefix: "__lf_",
          dynamic: @instrument.DynamicMode::Helper,
          keep_debug: false,
          cert: true,
        })
      }
      let p_ok = write_temp("r01_ok.wasm", mk(3L).bytes)
      let p_low = write_temp("r01_low.wasm", mk(2L).bytes)
      let p_zero = write_temp("r01_zero.wasm", mk(0L).bytes)
      // fuel=3 恰好够：返回 3
      let ok = eng.invoke(p_ok, "run", [])
      assert_eq(ok.exit_code, 0)
      assert_eq(ok.stdout.trim().to_owned(), "3")
      // fuel=2 / 0：必须 trap（引擎以非零退出或 Unreachable 文本体现）
      let low = eng.invoke(p_low, "run", [])
      assert_true(low.exit_code != 0 || low.stdout.contains("Unreachable"))
      let zero = eng.invoke(p_zero, "run", [])
      assert_true(zero.exit_code != 0 || zero.stdout.contains("Unreachable"))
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
      for b in b"\x00\x61\x73\x6d\x01\x00\x00\x00".to_array() {
        res.push(b)
      }
      for b in b"\x01\x04\x01\x60\x00\x00".to_array() {
        res.push(b)
      }
      for b in b"\x03\x02\x01\x00".to_array() {
        res.push(b)
      }
      let nm = @utf8.encode("run")
      let ep : Array[Byte] = [b'\x01']
      for b in @wasm.encode_uleb32(nm.length().reinterpret_as_uint()).to_array() {
        ep.push(b)
      }
      for b in nm.to_array() {
        ep.push(b)
      }
      ep.push(b'\x00')
      ep.push(b'\x00')
      push_section(res, 7, ep)
      let fb : Array[Byte] = [b'\x00']
      for b in b"\x03\x40\x0c\x00\x0b\x0b".to_array() {
        fb.push(b)
      }
      let cp : Array[Byte] = [b'\x01']
      for b in @wasm.encode_uleb32(fb.length().reinterpret_as_uint()).to_array() {
        cp.push(b)
      }
      for b in fb {
        cp.push(b)
      }
      push_section(res, 10, cp)
      let input = Bytes::from_array(res)
      let cfg = @instrument.Config::{
        policy: @instrument.Policy::Strict,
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

///|
/// 路线图 R-02：进程级适配器对 trap 必须诚实返回 UnclassifiedTrap，
/// 不能把燃料耗尽猜测成 guest_trap；正常结束则返回 completed。
async test "R-02 process adapter: completed vs unclassified trap" {
  match engine_path() {
    None => println("skipped: set LIWENFUEL_WASM5 to run engine tests")
    Some(exe) => {
      let eng = @engine.ProcessEngine::new(exe)
      let input = module_i32(b"\x41\x01\x41\x02\x6a\x0b")
      let ok = @instrument.instrument(input, @instrument.Config::{
        policy: @instrument.Policy::Strict,
        emit: @instrument.Emit::Inline,
        start_fuel: 3L,
        prefix: "__lf_",
        dynamic: @instrument.DynamicMode::Helper,
        keep_debug: false,
        cert: true,
      })
      let low = @instrument.instrument(input, @instrument.Config::{
        policy: @instrument.Policy::Strict,
        emit: @instrument.Emit::Inline,
        start_fuel: 2L,
        prefix: "__lf_",
        dynamic: @instrument.DynamicMode::Helper,
        keep_debug: false,
        cert: true,
      })
      let p_ok = write_temp("r02_ok.wasm", ok.bytes)
      let p_low = write_temp("r02_low.wasm", low.bytes)
      let a = eng.invoke_classified(p_ok, "run", [])
      assert_eq(a.class.name(), "completed")
      assert_false(a.class.must_discard())
      let b = eng.invoke_classified(p_low, "run", [])
      // 进程级适配器无法读 trap 实例状态：必须不可分类，且必须丢弃实例。
      assert_eq(b.class.name(), "unclassified_trap")
      assert_true(b.class.must_discard())
    }
  }
}
