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
  /// `--stack-depth N`：gc-restricted-2 栈深守卫上限
  mut stack_depth_guard : Int32?
  /// `--nan-canon`：gc-restricted-2 NaN 规范化
  mut nan_canon : Bool
  /// `--v2`：选择 LFS-2 命令路径（verify / bound）
  mut v2 : Bool
  /// `--opt-slack N`：证明守恒合并的有界松弛
  mut opt_slack : Int64?
  /// `--no-opt`：关闭 opt-v1 优化
  mut no_opt : Bool
  /// `--witness FILE`：读取或写出 OptWitness JSON
  mut witness : String?
  /// `--cert-out FILE`：写出 cert-v2 JSON
  mut cert_out : String?
  /// `--stack-mode`：unit_depth / weighted_frame
  mut stack_mode : String?
  /// `--mem-pages N`：内存页预算（govern policy / run / admit）
  mut mem_pages : Int64?
  /// `--tbl-elems N`：表元素预算
  mut tbl_elems : Int64?
  /// `--forbid-floats`
  mut forbid_floats : Bool
  /// `--trace digest|bitmap`：trace-v1 模式（trace instrument / run）
  mut trace : String?
  /// `--trace-out FILE`：写出 trace 摘要
  mut trace_out : String?
  /// `--bound FILE`：admit 读取的 bound-v2 报告
  mut bound_file : String?
  /// `--depth N`：栈深预算
  mut depth_limit : Int32?
  /// `--independent`：V5 独立线扫验证
  mut independent : Bool
  /// `--mode`：trace 注入模式（digest / bitmap）
  mut mode : String?
  /// `--lcov FILE`：写出 LCOV 边覆盖率
  mut lcov : String?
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
    stack_depth_guard: None,
    nan_canon: false,
    v2: false,
    opt_slack: None,
    no_opt: false,
    witness: None,
    cert_out: None,
    stack_mode: None,
    mem_pages: None,
    tbl_elems: None,
    forbid_floats: false,
    trace: None,
    trace_out: None,
    bound_file: None,
    depth_limit: None,
    independent: false,
    mode: None,
    lcov: None,
  }
}

///|
/// 解析 argv（跳过程序名与子命令，子命令由调用方先行取出）。
pub fn parse_opts(argv : Array[String], start : Int32) -> Opts raise UsageError {
  let o = empty_opts()
  let mut i = start
  let mut end_of_opts = false
  while i < argv.length() {
    let a = argv[i]
    if end_of_opts {
      if a == "" {
        raise UsageError("empty positional argument")
      }
      o.positional.push(a)
      i = i + 1
      continue
    }
    if a == "--" {
      end_of_opts = true
    } else if a == "-o" {
      i = i + 1
      o.output = Some(need_flag_value(argv, i, "-o"))
    } else if a == "--profile" {
      i = i + 1
      o.profile = Some(need_flag_value(argv, i, "--profile"))
    } else if a == "--cost" {
      i = i + 1
      o.cost = Some(need_flag_value(argv, i, "--cost"))
    } else if a == "--policy" {
      i = i + 1
      o.policy = Some(need_flag_value(argv, i, "--policy"))
    } else if a == "--emit" {
      i = i + 1
      o.emit = Some(need_flag_value(argv, i, "--emit"))
    } else if a == "--start-fuel" {
      i = i + 1
      o.start_fuel = Some(
        parse_bounded_i64(
          need(argv, i, "--start-fuel"),
          "--start-fuel",
          0L,
          FUEL_MAX,
        ),
      )
    } else if a == "--prefix" {
      i = i + 1
      o.prefix = Some(need_flag_value(argv, i, "--prefix"))
    } else if a == "--dynamic" {
      i = i + 1
      o.dynamic = Some(need_flag_value(argv, i, "--dynamic"))
    } else if a == "--keep-debug" {
      o.keep_debug = true
    } else if a == "--cert" {
      i = i + 1
      o.cert = Some(need_flag_value(argv, i, "--cert"))
    } else if a == "--report" {
      i = i + 1
      o.report = Some(need_flag_value(argv, i, "--report"))
    } else if a == "--plan" {
      i = i + 1
      o.plan = Some(need_flag_value(argv, i, "--plan"))
    } else if a == "--inventory" {
      i = i + 1
      o.inventory = Some(need_flag_value(argv, i, "--inventory"))
    } else if a == "--graph" {
      i = i + 1
      o.graph = Some(need_flag_value(argv, i, "--graph"))
    } else if a == "--type-check" {
      i = i + 1
      o.type_check_file = Some(need_flag_value(argv, i, "--type-check"))
    } else if a == "--original" {
      i = i + 1
      o.original = Some(need_flag_value(argv, i, "--original"))
    } else if a == "--exact" {
      o.exact = true
    } else if a == "--json" {
      o.json = true
    } else if a == "--segments" {
      i = i + 1
      o.segments = Some(
        parse_nonneg_i32(need(argv, i, "--segments"), "--segments"),
      )
    } else if a == "--analysis" {
      o.analysis = true
    } else if a == "--export" {
      i = i + 1
      o.export_name = Some(need_flag_value(argv, i, "--export"))
    } else if a == "--fuel" {
      i = i + 1
      o.fuel = Some(
        parse_bounded_i64(need(argv, i, "--fuel"), "--fuel", 0L, FUEL_MAX),
      )
    } else if a == "--invoke" {
      i = i + 1
      o.invoke = Some(need_flag_value(argv, i, "--invoke"))
    } else if a == "--arg" {
      i = i + 1
      o.args.push(need(argv, i, "--arg"))
    } else if a == "--engine" {
      i = i + 1
      o.engine = Some(need_flag_value(argv, i, "--engine"))
    } else if a == "--symbolic" {
      o.symbolic = true
    } else if a == "--param" {
      i = i + 1
      o.params.push(need(argv, i, "--param"))
    } else if a == "--receipt" {
      i = i + 1
      o.receipt = Some(need_flag_value(argv, i, "--receipt"))
    } else if a == "--stack-depth" {
      i = i + 1
      o.stack_depth_guard = Some(
        parse_nonneg_i32(need(argv, i, "--stack-depth"), "--stack-depth"),
      )
    } else if a == "--nan-canon" {
      o.nan_canon = true
    } else if a == "--v2" {
      o.v2 = true
    } else if a == "--opt-slack" {
      i = i + 1
      o.opt_slack = Some(
        parse_bounded_i64(
          need(argv, i, "--opt-slack"),
          "--opt-slack",
          0L,
          MAX_COALESCE_SLACK,
        ),
      )
    } else if a == "--no-opt" {
      o.no_opt = true
    } else if a == "--witness" {
      i = i + 1
      o.witness = Some(need_flag_value(argv, i, "--witness"))
    } else if a == "--cert-out" {
      i = i + 1
      o.cert_out = Some(need_flag_value(argv, i, "--cert-out"))
    } else if a == "--stack-mode" {
      i = i + 1
      o.stack_mode = Some(need_flag_value(argv, i, "--stack-mode"))
    } else if a == "--mem-pages" {
      i = i + 1
      o.mem_pages = Some(
        parse_bounded_i64(
          need(argv, i, "--mem-pages"),
          "--mem-pages",
          0L,
          65536L,
        ),
      )
    } else if a == "--tbl-elems" {
      i = i + 1
      o.tbl_elems = Some(
        parse_bounded_i64(
          need(argv, i, "--tbl-elems"),
          "--tbl-elems",
          0L,
          2147483647L,
        ),
      )
    } else if a == "--forbid-floats" {
      o.forbid_floats = true
    } else if a == "--trace" {
      // `--trace` 可作开关（默认 digest），也可带一个模式值。
      if i + 1 < argv.length() && !argv[i + 1].has_prefix("-") {
        i = i + 1
        o.trace = Some(need_flag_value(argv, i, "--trace"))
      } else {
        o.trace = Some("digest")
      }
    } else if a == "--trace-out" {
      i = i + 1
      o.trace_out = Some(need_flag_value(argv, i, "--trace-out"))
    } else if a == "--bound" {
      i = i + 1
      o.bound_file = Some(need_flag_value(argv, i, "--bound"))
    } else if a == "--depth" {
      i = i + 1
      o.depth_limit = Some(
        parse_nonneg_i32(need(argv, i, "--depth"), "--depth"),
      )
    } else if a == "--independent" {
      o.independent = true
    } else if a == "--mode" {
      i = i + 1
      o.mode = Some(need_flag_value(argv, i, "--mode"))
    } else if a == "--lcov" {
      i = i + 1
      o.lcov = Some(need_flag_value(argv, i, "--lcov"))
    } else if a == "--under-bound" {
      i = i + 1
      o.under_bound = Some(need_flag_value(argv, i, "--under-bound"))
    } else if a == "--admission-only" {
      o.admission_only = true
    } else if a == "--vectors" {
      i = i + 1
      o.vectors = Some(need_flag_value(argv, i, "--vectors"))
    } else if a.has_prefix("--") || (a.length() > 1 && a.has_prefix("-")) {
      raise UsageError("unknown option: " + a)
    } else if a == "" {
      raise UsageError("empty argument")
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
/// 取路径/名称/枚举类选项值：拒绝缺失、空串及形如选项的值（保留单个 `-`）。
fn need_flag_value(
  argv : Array[String],
  i : Int32,
  flag : String,
) -> String raise UsageError {
  let v = need(argv, i, flag)
  if v == "" {
    raise UsageError("empty value for " + flag)
  }
  if v.length() > 1 && v.has_prefix("-") {
    raise UsageError("missing value for " + flag + " (got option " + v + ")")
  }
  v
}

///|
/// 用法错误。
pub(all) suberror UsageError {
  UsageError(String)
}
