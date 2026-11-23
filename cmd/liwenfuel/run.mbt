///|
/// `run` 与 `conform` 子命令。
///
/// `run` 通过 `LIWENFUEL_WASM5` 指定的 wasm5 CLI 子进程执行插桩模块。
async fn cmd_run(argv : Array[String]) -> Int {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  let path = match opts.positional.get(0) {
    Some(p) => p
    None => {
      eprintln("usage: liwenfuel run <m.wasm> --fuel N --invoke NAME [--arg V]...")
      return 1
    }
  }
  let invoke = match opts.invoke {
    Some(name) => name
    None => {
      eprintln("missing --invoke NAME")
      return 1
    }
  }
  // `--fuel`（运行时预算）在当前子进程适配器下无法生效：wasm5 CLI 每次进程
  // 只在一台新实例上调用一个导出函数，没有“先 __lf_fuel_set 再调用”的入口。
  // 静默忽略会让调用方误以为限流生效（D03），因此显式拒绝、退出 4。
  // 需要固定预算时，用 `instrument --start-fuel N` 在插桩期设定 G_FUEL 初值。
  match opts.fuel {
    Some(_) => {
      eprintln(
        "--fuel is not supported by the wasm5 subprocess adapter: it cannot set a runtime budget before invoking. Use `instrument --start-fuel N` to set the initial budget instead.",
      )
      return 4
    }
    None => ()
  }
  let input = match read_input(path) {
    Some(b) => b
    None => return 2
  }
  let m = @wasm.decode_module(input) catch {
    e => {
      eprintln(e.describe())
      return exit_code_of(e)
    }
  }
  let _ = m
  match @env.get_env_var("LIWENFUEL_WASM5") {
    Some(exe) => {
      let eng = @engine.ProcessEngine::new(exe)
      let obs = eng.invoke_classified(path, invoke, opts.args)
      println("stdout: " + obs.stdout)
      println("class: " + obs.class.name())
      // 退出码：正常 0；耗尽沿用 21（历史约定），并靠 class 区分原因。
      match obs.class {
        @engine.CallClass::Completed => 0
        @engine.CallClass::FuelExhausted => 21
        @engine.CallClass::GuestTrap => 21
        @engine.CallClass::UnclassifiedTrap =>
          // 无法分类不猜测为耗尽，用独立退出码。
          22
      }
    }
    None => {
      eprintln(
        "engine not configured: set LIWENFUEL_WASM5 to a wasm5 executable path",
      )
      4
    }
  }
}
