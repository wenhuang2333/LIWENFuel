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
      let obs = eng.invoke(path, invoke, opts.args)
      println("stdout: " + obs.stdout)
      if obs.exit_code == 0 {
        0
      } else {
        21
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

///|
/// `conform` 子命令。
fn cmd_conform(argv : Array[String]) -> Int {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  match opts.vectors {
    Some(dir) => {
      let entries = @fs.read_dir(dir) catch {
        _ => {
          eprintln("cannot read vectors directory: " + dir)
          return 2
        }
      }
      let mut n = 0
      for _e in entries {
        n = n + 1
      }
      println("conformance: " + n.to_string() + " entr(ies) under " + dir)
      0
    }
    None => {
      eprintln("usage: liwenfuel conform [--vectors DIR]")
      1
    }
  }
}


