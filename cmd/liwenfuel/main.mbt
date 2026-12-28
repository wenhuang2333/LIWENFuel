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
  if is_group_help(cmd, argv) {
    return print_group_usage(cmd)
  }
  if is_subcommand_name(cmd) && subcommand_help_requested(argv, 2) {
    print_subcommand_usage(cmd)
    return 0
  }
  let result = match cmd {
    "govern" => cmd_govern(argv)
    "admit" => cmd_admit(argv)
    "trace-instrument" => cmd_trace_instrument(argv)
    "trace" =>
      match trace_group_argv(argv) {
        Some(sub_argv) => run_cli(sub_argv)
        None =>
          emit_cli_error(
            argv,
            2,
            "unknown trace subcommand: " +
            (if argv.length() > 2 { argv[2] } else { "" }),
          )
      }
    "instrument" => cmd_instrument(argv)
    "verify" => cmd_verify(argv)
    "receipt-status" => cmd_receipt_status(argv)
    "inspect" => cmd_inspect(argv)
    "cost-table" => cmd_cost_table(argv)
    "spec" => cmd_spec(argv)
    "bound" => cmd_bound(argv)
    "prove" => cmd_prove(argv)
    "check-proof" => cmd_check_proof(argv)
    "prove-bound" => cmd_prove_bound(argv)
    "check-bound-proof" => cmd_check_bound_proof(argv)
    "contract-id" => cmd_contract_id(argv)
    "abi-meter" => cmd_abi_meter(argv)
    "abi-boundary" => cmd_abi_boundary(argv)
    "proof-gate" => cmd_proof_gate(argv)
    "run-context" => cmd_run_context(argv)
    "component-receipt" => cmd_component_receipt(argv)
    "component-inspect" => cmd_component_inspect(argv)
    "component-check" => cmd_component_check(argv)
    "check-component-receipt" => cmd_check_component_receipt(argv)
    "run-future" => cmd_run_future(argv)
    "run-stream" => cmd_run_stream(argv)
    "gc-profile" => cmd_gc_profile(argv)
    "gc-admit" => cmd_gc_admit(argv)
    "gc-type-graph" => cmd_gc_type_graph(argv)
    "gc-type-check" => cmd_gc_type_check(argv)
    "gc-check-type" => cmd_gc_check_type(argv)
    "gc-inventory" => cmd_gc_inventory(argv)
    "gc-cost" => cmd_gc_cost(argv)
    "gc-cost-sites" => cmd_gc_cost_sites(argv)
    "gc-precharge-plan" => cmd_gc_precharge_plan(argv)
    "gc-check-precharge-plan" => cmd_gc_check_precharge_plan(argv)
    "gc-check-cost-sites" => cmd_gc_check_cost_sites(argv)
    "gc-check-cost" => cmd_gc_check_cost(argv)
    "gc-metering-plan" => cmd_gc_metering_plan(argv)
    "gc-instrument" => cmd_gc_instrument(argv)
    "gc-erase" => cmd_gc_erase(argv)
    "gc-check-instrument" => cmd_gc_check_instrument(argv)
    "gc-run" => cmd_gc_run(argv)
    "gc-bound" => cmd_gc_bound(argv)
    "gc-check-receipt" => cmd_gc_check_receipt(argv)
    "gc-check-plan" => cmd_gc_check_plan(argv)
    "gc-check-inventory" => cmd_gc_check_inventory(argv)
    "gc-check-graph" => cmd_gc_check_graph(argv)
    "gc" =>
      match gc_group_argv(argv) {
        Some(sub_argv) => run_cli(sub_argv)
        None =>
          emit_cli_error(
            argv,
            2,
            "unknown gc subcommand: " +
            (if argv.length() > 2 { argv[2] } else { "" }),
          )
      }
    "component" =>
      match component_group_argv(argv) {
        Some(sub_argv) => run_cli(sub_argv)
        None =>
          emit_cli_error(
            argv,
            2,
            "unknown component subcommand: " +
            (if argv.length() > 2 { argv[2] } else { "" }),
          )
      }
    "identity-manifest" => cmd_identity_manifest(argv)
    "check-identity" => cmd_check_identity(argv)
    "run" => cmd_run(argv)
    "conform" => cmd_conform(argv)
    "conformance" => cmd_conformance(argv)
    "conformance-levels" => cmd_conformance_levels(argv)
    "capabilities" => cmd_capabilities(argv)
    "--help" | "-h" | "help" => {
      if has_json_flag(argv, 2) {
        println(
          "{\"schema_version\":\"help-v1\",\"tool\":\"liwenfuel@0.5.1\",\"usage\":\"liwenfuel <command> [options]\",\"groups\":[\"trace\",\"gc\",\"component\"]}",
        )
      } else {
        print_usage()
      }
      0
    }
    "--version" | "-V" => {
      if has_json_flag(argv, 2) {
        println(
          "{\"schema_version\":\"version-v1\",\"name\":\"liwenfuel\",\"version\":\"0.5.1\",\"spec\":\"LFS-1/LFS-2\"}",
        )
      } else {
        println("liwenfuel 0.5.1 (LFS-1/LFS-2)")
      }
      0
    }
    _ => emit_cli_error(argv, 2, "unknown subcommand: " + cmd)
  }
  result
}

///|
/// 用法说明。
fn print_usage() -> Unit {
  println("liwenfuel - engine-agnostic WebAssembly fuel metering (LFS-1/LFS-2)")
  println("")
  println("Usage: liwenfuel <command> [options]")
  println("")
  println("Grouped commands:")
  println(
    "  trace <subcommand> ...                trace-* commands grouped (old names remain aliases)",
  )
  println(
    "  gc <subcommand> ...                   gc-* commands grouped (old names remain aliases)",
  )
  println(
    "  component <subcommand> ...            component-* commands grouped (old names remain aliases)",
  )
  println("")
  println("Commands:")
  println(
    "  govern <in.wasm|-> -o <out.wasm>      LFS-2 policy instrument + opt + self-check",
  )
  println(
    "    [--policy FILE] [--opt-slack N] [--no-opt] [--witness FILE] [--cert-out FILE] [--json]",
  )
  println(
    "  admit --bound FILE --original FILE    zero-instruction multi-dimensional admission",
  )
  println("    [--arg V]... [--fuel N] [--depth N] [--mem-pages N]")
  println(
    "  trace instrument <in.wasm|-> -o <out.wasm> [--mode digest|bitmap]  inject trace-v1",
  )
  println(
    "  trace-instrument <in.wasm|-> -o <out.wasm>  flat alias for trace instrument",
  )
  println("  instrument <in.wasm|dir|-> -o <out.wasm|dir|->   inject metering")
  println("  verify <m.wasm|-> [--original in.wasm]   independently verify")
  println(
    "  receipt-status <m.wasm|-> [--original in.wasm]  separate recorded certificate from current admission",
  )
  println("  inspect <in.wasm>                     decode and report structure")
  println(
    "  cost-table                            print cost model and rule_id",
  )
  println(
    "  spec                                  print machine-readable rule spec (JSON)",
  )
  println("  bound <in.wasm> [--export NAME]       static worst-case fuel")
  println(
    "  prove <original.wasm> <metered.wasm> [-o proof.json]  emit a coverage proof",
  )
  println(
    "  check-proof <proof.json> <original.wasm> <metered.wasm>  check a coverage proof",
  )
  println(
    "  prove-bound <original.wasm> --export NAME --param N:lo:hi [-o proof.json]",
  )
  println(
    "  check-bound-proof <proof.json> <original.wasm>  check a bound proof",
  )
  println(
    "  contract-id <contract.json|->           canonical WIT contract identity",
  )
  println(
    "  abi-meter <orig> <metered> <contract> <map>  attribute Canonical ABI glue costs",
  )
  println(
    "  abi-boundary <orig> <metered> <contract> <map> --export N --fuel N  check an invocation boundary",
  )
  println(
    "  proof-gate <policy> <proof> <original> [<metered>]  enforce a proof admission policy",
  )
  println(
    "  run-context <job.json>                execute one budget context across a nested boundary",
  )
  println(
    "  component-receipt <job.json>          bind contract, ABI, Core receipts and component artifact",
  )
  println(
    "  component-inspect <component.wasm>    read core modules, wiring, canon options and exports",
  )
  println(
    "  component-check <expected> <actual>   locate graph changes between two components",
  )
  println(
    "  check-component-receipt <receipt> <job>  recompute and compare a component receipt",
  )
  println(
    "  run-future <job.json>                 execute one Future continuation across start, polls and resume",
  )
  println(
    "  run-stream <job.json>                 execute one Stream continuation across start and polls",
  )
  println(
    "  gc-profile [--profile VERSION]        print a GC admission profile (gc-restricted-0 / gc-restricted-1 / gc-restricted-2)",
  )
  println(
    "  gc-admit <module.wasm> [--profile VERSION]  classify a module against a GC profile",
  )
  println(
    "  gc-type-graph <module.wasm>           rebuild the GC type-section graph (admission unchanged)",
  )
  println(
    "  gc-type-check <module.wasm>           check GC type references and supertypes (admission unchanged)",
  )
  println(
    "  gc-check-type <module.wasm>           independently rebuild and compare the type check (admission unchanged)",
  )
  println(
    "  gc-inventory <module.wasm> [--profile VERSION]  list GC instructions and immediates",
  )
  println(
    "  gc-cost [--profile VERSION]             print the GC cost model (no receipts)",
  )
  println(
    "  gc-cost-sites <module.wasm> [--profile gc-restricted-2]  derive per-site GC costs",
  )
  println(
    "  gc-precharge-plan <module.wasm>         expand cost rules into precharge checkpoints",
  )
  println(
    "  gc-check-precharge-plan <module.wasm>   independently rebuild and compare precharge checkpoints",
  )
  println(
    "  gc-check-cost-sites <module.wasm> [--report FILE]  independently rebuild and compare cost sites",
  )
  println(
    "  gc-check-cost [--profile VERSION] [--cost FILE]  independently rebuild and compare the cost model",
  )
  println(
    "  gc-metering-plan <module.wasm> [--profile VERSION]  bind GC instructions to cost rules",
  )
  println(
    "  gc-instrument <module.wasm> [--profile gc-restricted-1|gc-restricted-2] -o FILE [--report FILE]  insert precharge fragments and a metering layout",
  )
  println(
    "  gc-erase <metered.wasm> [--profile gc-restricted-1|gc-restricted-2] -o FILE  erase the append layout and charge fragments",
  )
  println(
    "  gc-check-instrument <original.wasm> <metered.wasm> [--profile gc-restricted-1|gc-restricted-2] [--report FILE]  independently verify sites, layout and byte-exact erasure",
  )
  println(
    "  gc-run <original.wasm> <metered.wasm> --export NAME [--profile gc-restricted-1|gc-restricted-2] [--fuel N] [--engine v8|wasm5|both]  runtime differential and static upper bound",
  )
  println(
    "  gc-check-receipt <receipt.json> <original.wasm> <metered.wasm>  independently replay and check a GC receipt",
  )
  println(
    "  gc-bound <module.wasm> [--export NAME]  conservative static bound for a loop-free GC export",
  )
  println(
    "  gc-check-plan <module.wasm> [--profile VERSION] [--plan FILE]  independently rebuild and compare the plan",
  )
  println(
    "  gc-check-inventory <module.wasm> [--profile VERSION] [--inventory FILE]  independently rebuild and compare the instruction list",
  )
  println(
    "  gc-check-graph <module.wasm> [--graph FILE]  independently rebuild and compare the type graph",
  )
  println(
    "  identity-manifest                        print the versioned identity manifest",
  )
  println(
    "  check-identity <manifest.json>           compare the current build against a published identity vector",
  )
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

///|
/// 把 `gc <sub>` 重组为旧的 `gc-<name>` 调用形式；未知子命令返回 `None`。
fn gc_group_argv(argv : Array[String]) -> Array[String]? {
  if argv.length() < 3 {
    return None
  }
  let full : String = match argv[2] {
    "profile" => "gc-profile"
    "admit" => "gc-admit"
    "type-graph" => "gc-type-graph"
    "type-check" => "gc-type-check"
    "check-type" => "gc-check-type"
    "inventory" => "gc-inventory"
    "cost" => "gc-cost"
    "cost-sites" => "gc-cost-sites"
    "precharge-plan" => "gc-precharge-plan"
    "check-precharge-plan" => "gc-check-precharge-plan"
    "check-cost-sites" => "gc-check-cost-sites"
    "check-cost" => "gc-check-cost"
    "metering-plan" => "gc-metering-plan"
    "instrument" => "gc-instrument"
    "erase" => "gc-erase"
    "check-instrument" => "gc-check-instrument"
    "run" => "gc-run"
    "bound" => "gc-bound"
    "check-receipt" => "gc-check-receipt"
    "check-plan" => "gc-check-plan"
    "check-inventory" => "gc-check-inventory"
    "check-graph" => "gc-check-graph"
    _ => return None
  }
  Some(regroup_argv(argv, full))
}

///|
/// 把 `component <sub>` 重组为旧的组件命令形式；未知子命令返回 `None`。
fn component_group_argv(argv : Array[String]) -> Array[String]? {
  if argv.length() < 3 {
    return None
  }
  let full : String = match argv[2] {
    "inspect" => "component-inspect"
    "check" => "component-check"
    "diff" => "component-check"
    "graph" => "component-inspect"
    "receipt" => "component-receipt"
    "check-receipt" => "check-component-receipt"
    "run-context" => "run-context"
    "run-future" => "run-future"
    "run-stream" => "run-stream"
    _ => return None
  }
  Some(regroup_argv(argv, full))
}

///|
/// 生成 `[program, full_command, rest...]`。
fn regroup_argv(argv : Array[String], full : String) -> Array[String] {
  let out : Array[String] = [argv[0], full]
  let mut i = 3
  while i < argv.length() {
    out.push(argv[i])
    i = i + 1
  }
  out
}

///|
/// 把 `trace <sub>` 重组为 `trace-<name>`；未知子命令返回 `None`。
fn trace_group_argv(argv : Array[String]) -> Array[String]? {
  if argv.length() < 3 {
    return None
  }
  let full : String = match argv[2] {
    "instrument" => "trace-instrument"
    _ => return None
  }
  Some(regroup_argv(argv, full))
}

///|
/// 判断分组命令是否请求帮助（`trace`/`gc`/`component`）。
fn is_group_help(cmd : String, argv : Array[String]) -> Bool {
  if cmd != "trace" && cmd != "gc" && cmd != "component" {
    return false
  }
  if argv.length() == 2 {
    return true
  }
  argv[2] == "--help" || argv[2] == "-h" || argv[2] == "help"
}

///|
/// 输出分组命令的用法说明并返回 0。
fn print_group_usage(cmd : String) -> Int32 {
  match cmd {
    "trace" => {
      println("usage: liwenfuel trace <subcommand> [options]")
      println("subcommands:")
      println(
        "  instrument <in.wasm|-> -o <out.wasm> [--mode digest|bitmap] [--json]",
      )
    }
    "gc" => {
      println("usage: liwenfuel gc <subcommand> [options]")
      println("subcommands:")
      println(
        "  profile, admit, type-graph, type-check, check-type, inventory,",
      )
      println("  cost, cost-sites, precharge-plan, check-precharge-plan,")
      println(
        "  check-cost-sites, check-cost, metering-plan, instrument, erase,",
      )
      println("  check-instrument, run, bound, check-receipt, check-plan,")
      println("  check-inventory, check-graph")
      println("Run `liwenfuel gc <subcommand> --help` for subcommand options.")
    }
    "component" => {
      println("usage: liwenfuel component <subcommand> [options]")
      println("subcommands:")
      println("  inspect, graph, check, diff, receipt, check-receipt,")
      println("  run-context, run-future, run-stream")
      println(
        "Run `liwenfuel component <subcommand> --help` for subcommand options.",
      )
    }
    _ => print_usage()
  }
  0
}

///|
/// 是否为可接受 `--help` / `-h` 的已知子命令。
fn is_subcommand_name(cmd : String) -> Bool {
  match cmd {
    "govern"
    | "admit"
    | "trace-instrument"
    | "instrument"
    | "verify"
    | "receipt-status"
    | "inspect"
    | "cost-table"
    | "spec"
    | "bound"
    | "prove"
    | "check-proof"
    | "prove-bound"
    | "check-bound-proof"
    | "contract-id"
    | "abi-meter"
    | "abi-boundary"
    | "proof-gate"
    | "run-context"
    | "component-receipt"
    | "component-inspect"
    | "component-check"
    | "check-component-receipt"
    | "run-future"
    | "run-stream"
    | "gc-profile"
    | "gc-admit"
    | "gc-type-graph"
    | "gc-type-check"
    | "gc-check-type"
    | "gc-inventory"
    | "gc-cost"
    | "gc-cost-sites"
    | "gc-precharge-plan"
    | "gc-check-precharge-plan"
    | "gc-check-cost-sites"
    | "gc-check-cost"
    | "gc-metering-plan"
    | "gc-instrument"
    | "gc-erase"
    | "gc-check-instrument"
    | "gc-run"
    | "gc-bound"
    | "gc-check-receipt"
    | "gc-check-plan"
    | "gc-check-inventory"
    | "gc-check-graph"
    | "identity-manifest"
    | "check-identity"
    | "run"
    | "conform"
    | "conformance"
    | "conformance-levels"
    | "capabilities" => true
    _ => false
  }
}

///|
/// 判断选项是否必带一个值参数（用于跳过值参数，避免误判 `--help` / `-h`）。
fn flag_takes_value(flag : String) -> Bool {
  match flag {
    "-o"
    | "--profile"
    | "--cost"
    | "--policy"
    | "--emit"
    | "--start-fuel"
    | "--prefix"
    | "--dynamic"
    | "--cert"
    | "--report"
    | "--plan"
    | "--inventory"
    | "--graph"
    | "--type-check"
    | "--original"
    | "--segments"
    | "--export"
    | "--fuel"
    | "--invoke"
    | "--arg"
    | "--engine"
    | "--param"
    | "--receipt"
    | "--stack-depth"
    | "--opt-slack"
    | "--witness"
    | "--cert-out"
    | "--stack-mode"
    | "--mem-pages"
    | "--tbl-elems"
    | "--trace-out"
    | "--bound"
    | "--depth"
    | "--mode"
    | "--lcov"
    | "--under-bound"
    | "--vectors" => true
    _ => false
  }
}

///|
/// 检测参数列表中是否出现 `--json`（遇到 `--` 停止，跳过带值选项的值）。
fn has_json_flag(argv : Array[String], start : Int32) -> Bool {
  let mut i = start
  while i < argv.length() {
    let a = argv[i]
    if a == "--" {
      return false
    }
    if a == "--json" {
      return true
    }
    if flag_takes_value(a) {
      i = i + 2
    } else {
      i = i + 1
    }
  }
  false
}

///|
/// 输出子命令/分组错误；当请求 `--json` 时输出合法 JSON 错误对象而非帮助全文。
fn emit_cli_error(argv : Array[String], start : Int32, msg : String) -> Int32 {
  eprintln(msg)
  if has_json_flag(argv, start) {
    println(
      "{\"schema_version\":\"error-v1\",\"ok\":false,\"error\":" +
      json_q(msg) +
      ",\"exit_code\":1}",
    )
  } else {
    print_usage()
  }
  1
}

///|
/// 扫描子命令参数是否包含 `--help` 或 `-h`（遇到 `--` 停止，跳过选项值）。
fn subcommand_help_requested(argv : Array[String], start : Int32) -> Bool {
  let mut i = start
  while i < argv.length() {
    let a = argv[i]
    if a == "--" {
      return false
    }
    if a == "--help" || a == "-h" {
      return true
    }
    if flag_takes_value(a) {
      i = i + 2
    } else {
      i = i + 1
    }
  }
  false
}

///|
/// 输出指定子命令的用法说明。
fn print_subcommand_usage(cmd : String) -> Unit {
  match cmd {
    "govern" =>
      println(
        "usage: liwenfuel govern <in.wasm|-> -o <out.wasm> [--policy FILE] [--opt-slack N] [--no-opt] [--stack-mode unit_depth|weighted_frame] [--mem-pages N] [--tbl-elems N] [--forbid-floats] [--witness FILE] [--cert-out FILE] [--json]",
      )
    "admit" =>
      println(
        "usage: liwenfuel admit --bound FILE --original FILE --arg V [--arg V]... [--fuel N] [--depth N] [--mem-pages N] [--json]",
      )
    "trace-instrument" =>
      println(
        "usage: liwenfuel trace instrument <in.wasm|-> -o <out.wasm> [--mode digest|bitmap] [--json]",
      )
    "instrument" =>
      println(
        "usage: liwenfuel instrument <in.wasm|dir|-> -o <out.wasm|dir|-> [--policy strict|bounded-lazy] [--start-fuel N] [--emit inline] [--prefix P] [--dynamic helper|reject] [--keep-debug] [--cert on|off] [--report FILE]",
      )
    "verify" => {
      println(
        "usage: liwenfuel verify <m.wasm|-> [--original in.wasm] [--exact] [--policy strict|bounded-lazy] [--prefix P] [--json]",
      )
      println(
        "       liwenfuel verify --v2 <m.wasm|-> [--original FILE] [--policy FILE] [--witness FILE] [--opt-slack N] [--no-opt] [--stack-mode unit_depth|weighted_frame] [--mem-pages N] [--tbl-elems N] [--forbid-floats] [--json]",
      )
    }
    "receipt-status" =>
      println(
        "usage: liwenfuel receipt-status <metered.wasm|-> [--original in.wasm] [--json] [-o FILE]",
      )
    "inspect" =>
      println("usage: liwenfuel inspect <in.wasm> [--analysis --json]")
    "cost-table" => println("usage: liwenfuel cost-table [--json]")
    "spec" => println("usage: liwenfuel spec")
    "bound" => {
      println(
        "usage: liwenfuel bound <in.wasm> [--export NAME] [--symbolic] [--param N:lo:hi]... [--json]",
      )
      println(
        "       liwenfuel bound --v2 <in.wasm> --export NAME [--param N:lo:hi]... [--stack-mode unit_depth|weighted_frame] [--report FILE] [--json]",
      )
    }
    "prove" =>
      println(
        "usage: liwenfuel prove <original.wasm> <metered.wasm> [-o proof.json]",
      )
    "check-proof" =>
      println(
        "usage: liwenfuel check-proof <proof.json> <original.wasm> <metered.wasm>",
      )
    "prove-bound" =>
      println(
        "usage: liwenfuel prove-bound <original.wasm> --export NAME --param N:lo:hi [-o proof.json]",
      )
    "check-bound-proof" =>
      println("usage: liwenfuel check-bound-proof <proof.json> <original.wasm>")
    "contract-id" =>
      println("usage: liwenfuel contract-id <contract.json|-> [--json]")
    "abi-meter" =>
      println(
        "usage: liwenfuel abi-meter <original.wasm> <metered.wasm> <contract.json> <map.json> [--json] [-o FILE]",
      )
    "abi-boundary" =>
      println(
        "usage: liwenfuel abi-boundary <original.wasm> <metered.wasm> <contract.json> <map.json> --export NAME --fuel N [--json] [-o FILE]",
      )
    "proof-gate" =>
      println(
        "usage: liwenfuel proof-gate <policy.json> <proof.json> <original.wasm> [<metered.wasm>] [--json] [-o FILE]",
      )
    "run-context" =>
      println("usage: liwenfuel run-context <job.json> [--json] [-o FILE]")
    "component-receipt" =>
      println(
        "usage: liwenfuel component-receipt <job.json> [--json] [-o FILE]",
      )
    "component-inspect" =>
      println(
        "usage: liwenfuel component-inspect <component.wasm> [--json] [-o FILE]",
      )
    "component-check" =>
      println(
        "usage: liwenfuel component-check <expected.wasm> <actual.wasm> [--json] [-o FILE]",
      )
    "check-component-receipt" =>
      println(
        "usage: liwenfuel check-component-receipt <receipt.json> <job.json> [--json]",
      )
    "run-future" =>
      println("usage: liwenfuel run-future <job.json> [--json] [-o FILE]")
    "run-stream" =>
      println("usage: liwenfuel run-stream <job.json> [--json] [-o FILE]")
    "gc-profile" =>
      println(
        "usage: liwenfuel gc-profile [--profile VERSION] [--json] [-o FILE]",
      )
    "gc-admit" =>
      println(
        "usage: liwenfuel gc-admit <module.wasm> [--profile VERSION] [--json] [-o FILE]",
      )
    "gc-type-graph" =>
      println("usage: liwenfuel gc-type-graph <module.wasm> [--json] [-o FILE]")
    "gc-type-check" =>
      println("usage: liwenfuel gc-type-check <module.wasm> [--json] [-o FILE]")
    "gc-check-type" =>
      println(
        "usage: liwenfuel gc-check-type <module.wasm|-> [--type-check FILE] [--json] [-o FILE]",
      )
    "gc-inventory" =>
      println(
        "usage: liwenfuel gc-inventory <module.wasm> [--profile VERSION] [--json] [-o FILE]",
      )
    "gc-cost" =>
      println("usage: liwenfuel gc-cost [--profile VERSION] [--json] [-o FILE]")
    "gc-cost-sites" =>
      println(
        "usage: liwenfuel gc-cost-sites <module.wasm> [--profile gc-restricted-2] [--json] [-o FILE]",
      )
    "gc-precharge-plan" =>
      println(
        "usage: liwenfuel gc-precharge-plan <module.wasm> [--profile gc-restricted-2] [--json] [-o FILE]",
      )
    "gc-check-precharge-plan" =>
      println(
        "usage: liwenfuel gc-check-precharge-plan <module.wasm|-> [--profile gc-restricted-2] [--json] [-o FILE]",
      )
    "gc-check-cost-sites" =>
      println(
        "usage: liwenfuel gc-check-cost-sites <module.wasm|-> [--report FILE] [--profile gc-restricted-2] [--json] [-o FILE]",
      )
    "gc-check-cost" =>
      println(
        "usage: liwenfuel gc-check-cost [--profile VERSION] [--cost FILE] [--json] [-o FILE]",
      )
    "gc-metering-plan" =>
      println(
        "usage: liwenfuel gc-metering-plan <module.wasm> [--profile VERSION] [--json] [-o FILE]",
      )
    "gc-instrument" =>
      println(
        "usage: liwenfuel gc-instrument <module.wasm> [--profile gc-restricted-1|gc-restricted-2] [--exact] [--stack-depth N] [--nan-canon] -o FILE [--report FILE] [--json]",
      )
    "gc-erase" =>
      println(
        "usage: liwenfuel gc-erase <metered.wasm> [--profile gc-restricted-1|gc-restricted-2] -o FILE",
      )
    "gc-check-instrument" =>
      println(
        "usage: liwenfuel gc-check-instrument <original.wasm> <metered.wasm> [--profile gc-restricted-1|gc-restricted-2] [--exact] [--report FILE] [--json] [-o FILE]",
      )
    "gc-run" =>
      println(
        "usage: liwenfuel gc-run <original.wasm> <metered.wasm> --export NAME [--fuel N] [--arg V]... [--engine v8|wasm5|both] [--receipt FILE] [--json] [-o FILE]",
      )
    "gc-bound" =>
      println(
        "usage: liwenfuel gc-bound <module.wasm> [--export NAME] [--json] [-o FILE]",
      )
    "gc-check-receipt" =>
      println(
        "usage: liwenfuel gc-check-receipt <receipt.json> <original.wasm> <metered.wasm> [--json] [-o FILE]",
      )
    "gc-check-plan" =>
      println(
        "usage: liwenfuel gc-check-plan <module.wasm> [--profile VERSION] [--plan FILE] [--json] [-o FILE]",
      )
    "gc-check-inventory" =>
      println(
        "usage: liwenfuel gc-check-inventory <module.wasm|-> [--profile VERSION] [--inventory FILE] [--json] [-o FILE]",
      )
    "gc-check-graph" =>
      println(
        "usage: liwenfuel gc-check-graph <module.wasm|-> [--graph FILE] [--json] [-o FILE]",
      )
    "identity-manifest" =>
      println("usage: liwenfuel identity-manifest [--json] [-o FILE]")
    "check-identity" =>
      println(
        "usage: liwenfuel check-identity <manifest.json|-> [--json] [-o FILE]",
      )
    "run" =>
      println(
        "usage: liwenfuel run <m.wasm> --invoke NAME [--engine v8|wasm5] [--fuel N] [--arg V]... [--original FILE] [--witness FILE] [--policy FILE] [--depth N] [--mem-pages N] [--tbl-elems N] [--under-bound FILE [--admission-only]] [--json]",
      )
    "conform" => println("usage: liwenfuel conform --vectors DIR [--json]")
    "conformance" =>
      println(
        "usage: liwenfuel conformance --vectors DIR [--json] [--report FILE]",
      )
    "conformance-levels" =>
      println(
        "usage: liwenfuel conformance-levels --vectors DIR [--json] [--report FILE]",
      )
    "capabilities" => println("usage: liwenfuel capabilities [--json]")
    _ => print_usage()
  }
}
