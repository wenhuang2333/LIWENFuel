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
    "govern" => cmd_govern(argv)
    "admit" => cmd_admit(argv)
    "trace-instrument" => cmd_trace_instrument(argv)
    "trace" => match trace_group_argv(argv) {
      Some(sub_argv) => run_cli(sub_argv)
      None => {
        eprintln(
          "unknown trace subcommand: " +
          (if argv.length() > 2 { argv[2] } else { "" }),
        )
        print_usage()
        1
      }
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
    "gc" => match gc_group_argv(argv) {
      Some(sub_argv) => run_cli(sub_argv)
      None => {
        eprintln("unknown gc subcommand: " + (if argv.length() > 2 { argv[2] } else { "" }))
        print_usage()
        1
      }
    }
    "component" => match component_group_argv(argv) {
      Some(sub_argv) => run_cli(sub_argv)
      None => {
        eprintln(
          "unknown component subcommand: " +
          (if argv.length() > 2 { argv[2] } else { "" }),
        )
        print_usage()
        1
      }
    }
    "identity-manifest" => cmd_identity_manifest(argv)
    "check-identity" => cmd_check_identity(argv)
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
      println("liwenfuel 0.5.1 (LFS-1/LFS-2)")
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
  println("liwenfuel - engine-agnostic WebAssembly fuel metering (LFS-1/LFS-2)")
  println("")
  println("Usage: liwenfuel <command> [options]")
  println("")
  println("Grouped commands:")
  println("  trace <subcommand> ...                trace-* commands grouped (old names remain aliases)")
  println("  gc <subcommand> ...                   gc-* commands grouped (old names remain aliases)")
  println("  component <subcommand> ...            component-* commands grouped (old names remain aliases)")
  println("")
  println("Commands:")
  println("  govern <in.wasm|-> -o <out.wasm>      LFS-2 policy instrument + opt + self-check")
  println("    [--policy FILE] [--opt-slack N] [--no-opt] [--witness FILE] [--cert-out FILE] [--json]")
  println("  admit --bound FILE --original FILE    zero-instruction multi-dimensional admission")
  println("    [--arg V]... [--fuel N] [--depth N] [--mem-pages N]")
  println("  trace instrument <in.wasm|-> -o <out.wasm> [--mode digest|bitmap]  inject trace-v1")
  println("  trace-instrument <in.wasm|-> -o <out.wasm>  flat alias for trace instrument")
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
