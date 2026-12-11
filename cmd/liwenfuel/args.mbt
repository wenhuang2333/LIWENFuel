///|
/// 解析后的命令行选项。
pub struct Opts {
  /// 位置参数（子命令后的文件名等）
  positional : Array[String]
  /// `-o` 输出文件
  mut output : String?
  /// `--profile` GC Profile 版本（`gc-restricted-0` / `gc-restricted-1`）
  mut profile : String?
  /// `--cost` 成本表（`cost-v1` 或文件）
  mut cost : String?
  /// `--policy` eager / lazy
  mut policy : String?
  /// `--emit` inline / call
  mut emit : String?
  /// `--start-fuel`
  mut start_fuel : Int64?
  /// `--prefix`
  mut prefix : String?
  /// `--dynamic` helper / reject
  mut dynamic : String?
  /// `--keep-debug`
  mut keep_debug : Bool
  /// `--cert` on / off
  mut cert : String?
  /// `--report` 报告输出文件
  mut report : String?
  /// `--plan` 已发布 GC 计量计划（`gc-check-plan` 的输入）
  mut plan : String?
  /// `--inventory` 已发布 GC 指令清单（`gc-check-inventory` 的输入）
  mut inventory : String?
  /// `--graph` 已发布 GC 类型节结构图（`gc-check-graph` 的输入）
  mut graph : String?
  /// `--type-check` 已发布 GC 类型检查报告（`gc-check-type` 的输入）
  mut type_check_file : String?
  /// `--original` 原模块（verify 用）
  mut original : String?
  /// `--exact`
  mut exact : Bool
  /// `--json`
  mut json : Bool
  /// `--segments` 函数索引
  mut segments : Int32?
  /// `inspect --analysis --json` 输出结构化计量计划。
  mut analysis : Bool
  /// `--export` 导出名
  mut export_name : String?
  /// `--fuel`
  mut fuel : Int64?
  /// `--invoke`
  mut invoke : String?
  /// `--arg` 参数列表
  args : Array[String]
  /// `--engine`
  mut engine : String?
  /// `--vectors`
  mut vectors : String?
  /// `--symbolic`：对 `bound` 输出条件上界（表达式 + 约束）
  mut symbolic : Bool
  /// `--param N`：`--symbolic` 下参数个数的区间上界（可重复）
  params : Array[String]
  /// `--under-bound FILE`：调用前读取条件上界 claim，校验实参并比较预算
  mut under_bound : String?
  /// Check one verified invocation without instantiating the module.
  mut admission_only : Bool
  /// `--receipt`：gc-run 额外写出的 GC 运行期收据
  mut receipt : String?
}

///|
/// 空选项。
fn empty_opts() -> Opts {
  {
    positional: [],
    output: None,
    profile: None,
    cost: None,
    policy: None,
    emit: None,
    start_fuel: None,
    prefix: None,
    dynamic: None,
    keep_debug: false,
    cert: None,
    report: None,
    plan: None,
    inventory: None,
    graph: None,
    type_check_file: None,
    original: None,
    exact: false,
    json: false,
    segments: None,
    analysis: false,
    export_name: None,
    fuel: None,
    invoke: None,
    args: [],
    engine: None,
    vectors: None,
    symbolic: false,
    params: [],
    under_bound: None,
    admission_only: false,
    receipt: None,
  }
}

///|
/// 解析 argv（跳过程序名与子命令，子命令由调用方先行取出）。
pub fn parse_opts(argv : Array[String], start : Int32) -> Opts raise UsageError {
  let o = empty_opts()
  let mut i = start
  while i < argv.length() {
    let a = argv[i]
    if a == "-o" {
      i = i + 1
      o.output = Some(need(argv, i, "-o"))
    } else if a == "--profile" {
      i = i + 1
      o.profile = Some(need(argv, i, "--profile"))
    } else if a == "--cost" {
      i = i + 1
      o.cost = Some(need(argv, i, "--cost"))
    } else if a == "--policy" {
      i = i + 1
      o.policy = Some(need(argv, i, "--policy"))
    } else if a == "--emit" {
      i = i + 1
      o.emit = Some(need(argv, i, "--emit"))
    } else if a == "--start-fuel" {
      i = i + 1
      o.start_fuel = Some(parse_i64(need(argv, i, "--start-fuel")))
    } else if a == "--prefix" {
      i = i + 1
      o.prefix = Some(need(argv, i, "--prefix"))
    } else if a == "--dynamic" {
      i = i + 1
      o.dynamic = Some(need(argv, i, "--dynamic"))
    } else if a == "--keep-debug" {
      o.keep_debug = true
    } else if a == "--cert" {
      i = i + 1
      o.cert = Some(need(argv, i, "--cert"))
    } else if a == "--report" {
      i = i + 1
      o.report = Some(need(argv, i, "--report"))
    } else if a == "--plan" {
      i = i + 1
      o.plan = Some(need(argv, i, "--plan"))
    } else if a == "--inventory" {
      i = i + 1
      o.inventory = Some(need(argv, i, "--inventory"))
    } else if a == "--graph" {
      i = i + 1
      o.graph = Some(need(argv, i, "--graph"))
    } else if a == "--type-check" {
      i = i + 1
      o.type_check_file = Some(need(argv, i, "--type-check"))
    } else if a == "--original" {
      i = i + 1
      o.original = Some(need(argv, i, "--original"))
    } else if a == "--exact" {
      o.exact = true
    } else if a == "--json" {
      o.json = true
    } else if a == "--segments" {
      i = i + 1
      o.segments = Some(parse_i32(need(argv, i, "--segments")))
    } else if a == "--analysis" {
      o.analysis = true
    } else if a == "--export" {
      i = i + 1
      o.export_name = Some(need(argv, i, "--export"))
    } else if a == "--fuel" {
      i = i + 1
      o.fuel = Some(parse_i64(need(argv, i, "--fuel")))
    } else if a == "--invoke" {
      i = i + 1
      o.invoke = Some(need(argv, i, "--invoke"))
    } else if a == "--arg" {
      i = i + 1
      o.args.push(need(argv, i, "--arg"))
    } else if a == "--engine" {
      i = i + 1
      o.engine = Some(need(argv, i, "--engine"))
    } else if a == "--symbolic" {
      o.symbolic = true
    } else if a == "--param" {
      i = i + 1
      o.params.push(need(argv, i, "--param"))
    } else if a == "--receipt" {
      i = i + 1
      o.receipt = Some(need(argv, i, "--receipt"))
    } else if a == "--under-bound" {
      i = i + 1
      o.under_bound = Some(need(argv, i, "--under-bound"))
    } else if a == "--admission-only" {
      o.admission_only = true
    } else if a == "--vectors" {
      i = i + 1
      o.vectors = Some(need(argv, i, "--vectors"))
    } else if a.has_prefix("--") {
      raise UsageError("unknown option: " + a)
    } else {
      o.positional.push(a)
    }
    i = i + 1
  }
  o
}

///|
/// 取下一个参数，缺失即用法错误。
fn need(
  argv : Array[String],
  i : Int32,
  flag : String,
) -> String raise UsageError {
  if i >= argv.length() {
    raise UsageError("missing value for " + flag)
  }
  argv[i]
}

///|
/// 用法错误。
pub(all) suberror UsageError {
  UsageError(String)
}
