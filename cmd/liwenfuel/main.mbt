///|
/// LIWENFuel CLI 入口（DOC-07 §7.1）。
///
/// 退出码（DOC-07 §7.1）：
/// - 0 成功
/// - 1 用法错误
/// - 2 输入被拒绝（LF-E001/LF-E002/LF-E005）
/// - 3 验证失败（VF-xxx）
/// - 4 引擎或执行错误
/// - 5 配置错误（LF-E003/LF-E004）
/// - 20/21 `run` 专用：燃料耗尽 / 其他 trap
/// - 70 内部错误（LF-E900）
async fn main {
  let argv = @env.args()
  let code = run_cli(argv)
  @sys.exit(code)
}

///|
/// 执行 CLI 并返回退出码。
async fn run_cli(argv : Array[String]) -> Int32 {
  if argv.length() < 2 {
    print_usage()
    return 1
  }
  let cmd = argv[1]
  let result = match cmd {
    "instrument" => cmd_instrument(argv)
    "verify" => cmd_verify(argv)
    "inspect" => cmd_inspect(argv)
    "cost-table" => cmd_cost_table(argv)
    "spec" => cmd_spec(argv)
    "bound" => cmd_bound(argv)
    "run" => cmd_run(argv)
    "conform" => cmd_conform(argv)
    "conformance" => cmd_conformance(argv)
    "conformance-levels" => cmd_conformance_levels(argv)
    "capabilities" => cmd_capabilities(argv)
    "--help" | "-h" | "help" => {
      print_usage()
      0
    }
    "--version" | "-V" => {
      println("liwenfuel 0.2.0 (LFS-1)")
      0
    }
    _ => {
      eprintln("unknown subcommand: " + cmd)
      print_usage()
      1
    }
  }
  result
}

///|
/// 用法说明。
fn print_usage() -> Unit {
  println("liwenfuel - engine-agnostic WebAssembly fuel metering (LFS-1)")
  println("")
  println("Usage: liwenfuel <command> [options]")
  println("")
  println("Commands:")
  println("  instrument <in.wasm|dir|-> -o <out.wasm|dir|->   inject metering")
  println("  verify <m.wasm|-> [--original in.wasm]   independently verify")
  println("  inspect <in.wasm>                     decode and report structure")
  println(
    "  cost-table                            print cost model and rule_id",
  )
  println(
    "  spec                                  print machine-readable rule spec (JSON)",
  )
  println("  bound <in.wasm> [--export NAME]       static worst-case fuel")
  println(
    "  run <m.wasm> --invoke NAME            execute via an engine (--under-bound FILE)",
  )
  println("  conform [--vectors DIR]               run conformance vectors")
  println(
    "  conformance --vectors DIR             cross-runtime conformance lab (wasm5 + v8)",
  )
  println(
    "  conformance-levels --vectors DIR      C0-C4 graded conformance (PASS/FAIL/SKIP/NA)",
  )
  println(
    "  capabilities                          print engine adapter capabilities (JSON)",
  )
  println("")
  println("Exit codes: 0 ok, 1 usage, 2 rejected input, 3 verify failed,")
  println(
    "            4 engine error, 5 config error, 6 conformance incomplete (SKIP/NA),",
  )
  println(
    "            20 out of fuel, 21 trap, 22 unclassified trap, 70 internal",
  )
  println("")
  println(
    "Paths: `-` means standard input/output. Directories trigger batch mode (instrument).",
  )
  println("Outputs are written atomically (temp file + rename).")
}

///|
/// 把 `LfError` 映射到退出码。
fn exit_code_of(err : @wasm.LfError) -> Int32 {
  match err.code() {
    "LF-E001" => 2
    "LF-E002" => 2
    "LF-E005" => 2
    "LF-E003" => 5
    "LF-E004" => 5
    "LF-E900" => 70
    _ => 70
  }
}

///|
/// 读文件；失败时打印错误并返回 `None`。
fn read_input(path : String) -> Bytes? {
  let b = try @fs.read_file_to_bytes(path) catch {
    _ => {
      eprintln("cannot read " + path)
      return None
    }
  } noraise {
    b => Some(b)
  }
  b
}
