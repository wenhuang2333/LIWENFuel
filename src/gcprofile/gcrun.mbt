///|
/// Phase C C32：`gc-restricted-1` 的运行期差分与结构化控制流上界。
///
/// 本文件只做纯计算：从原模块重建直线型/无环调用图/结构化分支/控制流形状
/// 与站点成本，对两个运行时（V8 同实例、wasm5 进程级）的原模块/插桩模块
/// 观测做差分评估，并构造 `gc-run-report-v2`。执行本身由 CLI 与两个适配器
/// 完成。
///
/// 上界在三种形状下成立：
/// - 直线型（全部函数体内没有分支或调用）：`static_cost_total` 是上界，
///   `expected_charge` 是被调函数体内的精确扣费；
/// - 无环调用图（可达函数体内没有分支、不可枚举的间接/函数引用调用或
///   导入调用，且调用图无环；`call_indirect`/`return_call_indirect` 的目标
///   取自静态可枚举的元素段时按全部目标加入调用边，直接 `return_call`
///   按目标函数加入一条边）：按每个函数体的执行次数加权求和，
///   `expected_charge` 等于上界；含可枚举间接目标时全部目标集是保守上界，
///   `bound_kind` 记为 `reachable-call-upper-bound`；
/// - 结构化分支图（可达函数体内的 `block`/`if`/`else`/`br`/`br_if`/
///   `br_table`/`return` 不构成回边，或回边是规范递减/递增循环，且调用图
///   无环、不调用导入函数）：逐函数体取分支路径的最大站点成本，有界循环
///   按迭代次数乘以其循环体最大值，再按执行次数加权；循环内的直接调用、
///   直接尾调用与目标可静态枚举的间接调用按外侧迭代次数加权；目标不可枚举
///   的间接调用、循环内的 `return_call_indirect` 与函数引用调用使该循环不
///   声明上界；`expected_charge` 是该上界，完成扣费只要求不超过它。
/// 规范 i32 递减循环的迭代初值与 i32 递增循环的上界还可以取自导出函数的
/// i32 参数：该次调用通过 `--arg` 提供 1..2^31-1 的十进制值，且该参数在
/// 函数体内从未被写入。上界只对该次调用成立，报告已在 `arguments` 中记录
/// 实参；被调函数体没有已知参数值，其中的循环仍按 `loop-cycle` 拒绝。
/// i64 参数、缺失实参、被写入的参数与非整除递减循环都不声明上界。
/// 直接调用点还可以把调用指令前实参窗口内可静态求值的 i32 值传播给至少
/// 一个且全部为 i32 参数、不能经函数导出、元素段或常量 `ref.func` 间接
/// 进入的被调函数体。实参窗口从调用指令向前按栈效果累计实参个数，只解释
/// `i32.const`、调用方已知的 `local.get`、已知不可变 i32 全局的
/// `global.get`、`local.set`/`local.tee`（弹出后丢弃或压回同一个值）、
/// 全部 i32 二元运算（`i32.add` 到 `i32.rotr`，含除法、取余、位运算、
/// 移位与循环移位，按 32 位环绕）与 i32 比较运算（`i32.eq` 到
/// `i32.ge_u`，已知操作数比较为真得 1，为假或 `i32.eqz` 记为未知）；
/// 窗口内的其他操作码、栈下溢或未知值使该调用点不记录观测，0、负值或
/// 大于 2^31-1 的结果也不传播。单参数与多参数共用这一窗口规则。若全部
/// 可达直接调用点给出同一个实参元组，被调函数体的规范循环因此也能使用
/// 这些参数；若调用点给出多个已知元组，则对每个观测到的不同元组分别重建
/// 被调函数体的已知局部、逐个验证规范循环并计算函数体最大成本，取其中
/// 最大者与调用总次数相乘得到保守上界；被调函数体可以继续包含直接/尾
/// 调用。函数体内调用点的执行权重按外侧规范循环在每个候选元组下的迭代
/// 次数取最大，并继续把每个候选元组传给下游被调函数。调用点实参未知、
/// 或任一所测值的规范循环不成立时保持 `loop-cycle`。
/// 规范循环的初值/上界还可以是入口直线段中的已知 i32 局部：该局部在
/// 首个控制流指令之前由 `i32.const` 或已知参数/局部经 `local.set` 或
/// `local.tee` 写入；C40 起同一局部可以在控制流之前多次写入，最后一次
/// 已知写入的值生效，来源未知的写入可被其后的已知写入恢复。参数一旦被
/// 写入即失效；未被恢复的未知写入或控制流之后的任何写入使该局部不声明
/// 上界。同一个已知局部也
/// 可以作为直接调用的实参；`i32.const`、`local.get` 与 `local.tee` 形式
/// 与已知参数一样按调用点传播，全部可达调用点仍须同值。
/// 自 C23 起，规范 i32 循环的递减初值或递增上界还可以直接由 `global.get`
/// 读取模块的已知不可变 i32 全局常量；C24 把同一位置扩展为纯 i32 表达式
/// 窗口：`i32.const`、已知 `local.get`、已知 `global.get` 与全部 i32 二元
/// 运算可组合成一个值，窗口内不写入局部（C39 起允许对非计数器局部的
/// 写入并在窗口内重建），且不得读取循环计数器。C25 起
/// 窗口与直接调用实参窗口还接受 i32 比较：已知操作数比较为真时结果恰为 1，
/// 为假时结果为零，仍按未知处理。C26 起，规范 i64 循环的递减初值或递增
/// 上界可以直接由 `global.get` 读取模块的已知不可变 i64 全局常量；C27 把
/// 同一位置扩展为纯 i64 表达式窗口：`i64.const`、已知不可变 i64 全局的
/// `global.get` 与 `i64.add` 到 `i64.shr_u` 的 i64 二元运算可折叠成一个
/// 1..2^63-1 的值；C28 起窗口还可读取入口直线段中的已知 i64
/// 局部；C40 起同一局部可以在控制流之前多次写入，最后一次已知写入生效，
/// 参数写入、未被恢复的未知写入与控制流之后的赋值不折叠。i64 窗口在 C28 时不含
/// `local.set`/`local.tee`（C39 起允许对非计数器局部的写入）；零/负/溢出
/// 结果保持未知；
/// 导入全局、可变全局与其他操作码保持 `loop-cycle`。C29 起 i64 窗口还接受
/// i64 比较（`i64.eqz` 与 `i64.eq` 到 `i64.ge_u`）及
/// `i64.extend_i32_s`/`i64.extend_i32_u`：比较结果为 i32，只有经扩展回到
/// i64 后才可继续参与运算；已知操作数比较为真扩展为 1，为假与 `i64.eqz`
/// 保持未知。C30 起窗口的叶子还可以是 `i32.const`、入口直线段中恰好写入
/// 一次的已知 i32 局部与已知不可变 i32 全局，它们以 i32 入栈，必须经同一
/// 扩展回到 i64；i32 叶子须在 1..2^31-1，零值保持未知。C31 起这些 i32
/// 叶子可先经 `i32.eqz`（0x45）与 `i32.eq` 到 `i32.ge_u`（0x46..0x4F）
/// 折叠为已知 1，再经扩展回到 i64；假比较与 `i32.eqz` 保持未知。C32 起
/// i32 叶子还可先经 0x6A..0x78 的 i32 二元运算（32 位环绕，只保留
/// 1..2^31-1）再比较或扩展；零/负/溢出结果保持未知。C33 起 i32 叶子还
/// 包括已知 i32 参数：导出函数由 `--arg` 绑定、被调函数由 C13–C19 的已知
/// 元组传播，函数体不得写入该参数；缺失、零值与写入参数保持未知。C34 起
/// i64 二元运算还包括 `i64.rotl`/`i64.rotr`（0x89/0x8A，64 位环绕，只保留
/// 1..2^63-1）。循环步长仍只接受常量。
/// C38 起已知值域包含 0：`i32.const 0`/`i64.const 0`、零值实参、零值初始化
/// 的不可变全局、入口直线段中写入 0 的局部，以及假比较与 `i32.eqz`/
/// `i64.eqz` 折叠出的 0 都是已知值；两个操作数非负时比较为真得 1、为假得
/// 0，`eqz` 对已知 0 得 1、对已知正数得 0。除数为 0、负值与溢出结果仍保持
/// 未知。0 可以参与比较、算术与直接调用点的元组传播，但规范循环的初值或
/// 上界仍须落在 1..2^31-1（i32）或 1..2^63-1（i64），0 落在这些位置时按
/// `loop-cycle` 拒绝。
/// C39 起 i32 与 i64 表达式窗口可以包含对非计数器局部的 `local.set`/
/// `local.tee`：窗口按栈效果穿过这些写入，写入的已知值在窗口内按局部
/// 类型重建，后续同窗口的 `local.get` 优先读取窗口内写入值；写入循环
/// 计数器、类型不符或写入未知值时窗口保持未知，循环初值/上界位置与
/// 之前一样拒绝 0。
/// C40 起入口直线段的已知局部可以多次写入：i32 局部按 `gc_run_value_at`
/// （`i32.const`、已知 `local.get` 与 `local.tee` 透传）求值，i64 局部按
/// C27–C39 的纯 i64 窗口求值；未知写入把值置为未知，其后仍可被已知写入
/// 恢复，最后一个控制流之前的已知写入值生效。控制流之后的任何写入、未被
/// 恢复的未知写入与参数写入仍使该局部保持未知；分支汇合、循环体内写入后
/// 的支配关系仍不声明。
/// 其余形状只报告观测，不声明上界，燃料耗尽也不归因于预算。
///
/// 本命令不签发收据：`gc-instrument-v1` 的 `receipt_ready=false` 不受影响。

///|
pub const GC_RUN_SCHEMA_VERSION : String = "gc-run-report-v2"

///|
pub const GC_RUN_STATUS_PASSED : String = "passed"

///|
/// 差分观察到不一致。
pub const GC_RUN_STATUS_FAILED : String = "failed"

///|
/// 差分与文档一致：预算低于静态扣费时的耗尽或控制流下的耗尽。
pub const GC_RUN_STATUS_EXPECTED : String = "expected-difference"

///|
/// 请求的引擎没有产生观测。
pub const GC_RUN_STATUS_NOT_EXECUTED : String = "not-executed"

///|
pub const GC_RUN_SHAPE_FLAT : String = "flat"

///|
pub const GC_RUN_SHAPE_CALL_GRAPH : String = "call-graph"

///|
pub const GC_RUN_SHAPE_BRANCH_GRAPH : String = "branch-graph"

///|
pub const GC_RUN_SHAPE_CONTROL_FLOW : String = "control-flow"

///|
pub const GC_RUN_BOUND_STATIC : String = "static-cost-total"

///|
pub const GC_RUN_BOUND_CALL_GRAPH : String = "reachable-call-cost"

///|
pub const GC_RUN_BOUND_CALL_GRAPH_UPPER : String = "reachable-call-upper-bound"

///|
pub const GC_RUN_BOUND_BRANCH_GRAPH : String = "branch-upper-bound"

///|
/// `gc-bound` 的直线型静态上界：模块全部静态成本，覆盖一次无控制流调用。
pub const GC_RUN_BOUND_STRAIGHT_LINE_UPPER : String = "straight-line-static-upper"

///|
/// 无循环、无调用但含分支的导出：模块静态成本之和是完成扣费的上界。
pub const GC_RUN_BOUND_ACYCLIC_UPPER : String = "acyclic-static-upper"

///|
pub const GC_RUN_BOUND_NONE : String = "none"

///|
pub const GC_RUN_REASON_STRAIGHT_LINE : String = "straight-line"

///|
pub const GC_RUN_REASON_ACYCLIC_CALLS : String = "acyclic-calls"

///|
pub const GC_RUN_REASON_ACYCLIC_BRANCHES : String = "acyclic-branches"

///|
/// 有界递减计数器循环：`i32.const C; local.set L; loop … end`，循环体末尾
/// 为 `local.get L; i32.const 1; i32.sub; local.tee L; br_if 0`，C ≥ 1。
pub const GC_RUN_REASON_BOUNDED_LOOP : String = "bounded-loop"

///|
pub const GC_RUN_REASON_CONTROL_OPCODE : String = "control-opcode"

///|
pub const GC_RUN_REASON_LOOP_CYCLE : String = "loop-cycle"

///|
pub const GC_RUN_REASON_INDIRECT_CALL : String = "indirect-call"

///|
pub const GC_RUN_REASON_CALL_CYCLE : String = "call-cycle"

///|
pub const GC_RUN_REASON_IMPORT_CALL : String = "import-call"

///|
pub const GC_RUN_REASON_IMPORTED_EXPORT : String = "imported-export"

///|
pub const GC_RUN_CLASS_COMPLETED : String = "completed"

///|
pub const GC_RUN_CLASS_FUEL_EXHAUSTED : String = "fuel_exhausted"

///|
pub const GC_RUN_CLASS_GUEST_TRAP : String = "guest_trap"

///|
pub const GC_RUN_CLASS_UNCLASSIFIED : String = "unclassified_trap"

///|
pub const GC_RUN_ENGINE_V8 : String = "v8"

///|
pub const GC_RUN_ENGINE_WASM5 : String = "wasm5"

///|
/// 原模块的形状与静态成本。
pub(all) struct GcRunShape {
  export_name : String
  /// 导出的函数索引（含导入函数的索引空间）
  func_index : Int
  /// 定义函数体序号；导出的是导入函数时为 -1
  body_index : Int
  /// `flat` / `call-graph` / `branch-graph` / `control-flow`
  shape : String
  /// 形状的判定原因
  shape_reason : String
  body_count : Int
  site_count : Int
  /// 模块全部站点的静态成本之和
  static_cost_total : Int64
  /// 完成路径的精确扣费；分支图与含可枚举间接目标的调用图为上界；
  /// 不可声明时为被调函数体内的静态合计
  expected_charge : Int64
  /// `static-cost-total` / `reachable-call-cost` /
  /// `reachable-call-upper-bound` / `branch-upper-bound` / `none`
  bound_kind : String
  /// 直线型时为 `static_cost_total`；调用图为加权可达成本（含可枚举间接
  /// 目标时按全部目标集计为上界）；分支图为分支上界；否则为 0
  bound : Int64
  /// 可达函数体数量
  reachable_body_count : Int
  /// 可达函数体内的站点数量
  reachable_site_count : Int
  /// 可达调用图的直接调用边数量
  call_edge_count : Int
  /// 单个函数体的最大执行次数
  max_body_executions : Int64
  /// 函数体中出现的控制流操作码，升序去重
  control_flow_opcodes : Array[Int]
}

///|
/// 一个函数体单次执行的最大成本，以及该成本是否依赖有界循环的迭代次数。
priv struct GcRunBodyMax {
  cost : Int64
  bounded_loop : Bool
}

///|
/// 一次模块执行观测（单侧）。
pub(all) struct GcRunSide {
  /// 引擎是否产生了观测
  executed : Bool
  /// `completed` / `fuel_exhausted` / `guest_trap` / `unclassified_trap` / `not-executed`
  class_name : String
  trapped : Bool
  /// 十进制文本；不可得为 `null`
  result : String
  /// 打印流文本；不可得为 `null`
  printed : String
  /// 十进制文本；不可得为 `null`
  status : String
  /// 调用前余额；不可得为 `null`
  fuel_before : String
  /// 调用后余额；不可得为 `null`
  fuel_after : String
  /// 引擎错误或 trap 文本；无则空串
  error : String
}

///|
/// 一个引擎上的差分可比性。
pub(all) struct GcRunComparability {
  /// 语义（返回结果与是否 trap）可比
  semantics : Bool
  /// 燃料账本可比（同实例适配器）
  ledger : Bool
  /// Trap 分类可比（同实例适配器）
  trap_class : Bool
}

///|
/// 一个引擎上的差分报告。
pub(all) struct GcRunEngineReport {
  engine : String
  engine_version : String
  original : GcRunSide
  metered : GcRunSide
  comparable_semantics : Bool
  comparable_ledger : Bool
  comparable_trap_class : Bool
  /// Trap 前是否已有扣费；无账本或未 trap 时为 `None`
  precharge_on_trap : Bool?
  /// `passed` / `failed` / `expected-difference` / `not-executed`
  assessment : String
  mismatches : Array[String]
  expected_differences : Array[String]
}

///|
/// 一项不可比较的观测。
pub(all) struct GcRunIncomparable {
  /// `v8` / `wasm5` / `static`
  engine : String
  field : String
  reason : String
}

///|
/// 一次 `gc-run` 报告。
pub(all) struct GcRunReport {
  schema_version : String
  profile_version : String
  cost_model : String
  cost_model_sha256 : String
  layout_id : String
  layout_sha256 : String
  status : String
  export_name : String
  arguments : Array[String]
  budget : Int64
  budget_explicit : Bool
  start_fuel : Int64
  shape : String
  shape_reason : String
  body_count : Int
  site_count : Int
  static_cost_total : Int64
  expected_charge : Int64
  bound_kind : String
  bound : Int64
  reachable_body_count : Int
  reachable_site_count : Int
  call_edge_count : Int
  max_body_executions : Int64
  original_sha256 : String
  metered_sha256 : String
  erased_sha256 : String
  erased_bytes_equal : Bool
  instrument_check : String
  engines : Array[GcRunEngineReport]
  incomparable : Array[GcRunIncomparable]
  run_sha256 : String
}

///|
/// 控制流操作码：出现即让函数体不再是直线型。
///
/// 分支（`block`/`loop`/`if`/`else`/`br`/`br_if`/`br_table`/`return`/
/// `br_on_null`/`br_on_non_null`）与调用（`call`/`call_indirect` 及尾调用、
/// 函数引用调用）都可能让一个站点执行多次或跨函数执行。
fn gc_run_control_flow_opcode(op : Int) -> Bool {
  if op >= 0x02 && op <= 0x05 {
    return true
  }
  if op >= 0x0C && op <= 0x15 {
    return true
  }
  op == 0xD5 || op == 0xD6
}

///|
/// 局部状态扫描的控制流屏障。直接 `call`（0x10）只可能不返回或 Traps，
/// 不会改写调用方局部，因此按直线型处理；尾调用、间接调用、函数引用调用、
/// 分支与跳转仍是屏障。C43 用它在调用点之前保留 C41/C42 的汇合状态。
fn gc_run_local_state_barrier(op : Int) -> Bool {
  gc_run_control_flow_opcode(op) && op != 0x10
}

///|
/// 可进入结构化分支分析的操作码：`block`/`loop`/`if`/`else`/`br`/`br_if`/
/// `br_table`/`return`。`end`（0x0B）是结构配对符，不计入形状判定。
fn gc_run_branch_opcode(op : Int) -> Bool {
  (op >= 0x02 && op <= 0x05) || (op >= 0x0C && op <= 0x0F)
}

///|
/// 间接、尾或函数引用调用操作码族：`call_indirect`（0x11）、`return_call`
/// （0x12）、`return_call_indirect`（0x13）、`call_ref`（0x14）、
/// `return_call_ref`（0x15）。调用方把目标可静态确定的 `return_call` 当作
/// 直接调用边处理，其余成员按目标可否枚举分类。
fn gc_run_indirect_opcode(op : Int) -> Bool {
  op >= 0x11 && op <= 0x15
}

///|
/// 暂不分析的控制操作码：`br_on_null`（0xD5）与 `br_on_non_null`（0xD6）。
fn gc_run_unsupported_control_opcode(op : Int) -> Bool {
  op == 0xD5 || op == 0xD6
}

///|
/// 把一个操作码加入升序去重数组。
fn gc_run_add_opcode(out : Array[Int], op : Int) -> Unit {
  for value in out {
    if value == op {
      return
    }
  }
  out.push(op)
  let mut i = 1
  while i < out.length() {
    let key = out[i]
    let mut j = i - 1
    while j >= 0 && out[j] > key {
      out[j + 1] = out[j]
      j = j - 1
    }
    out[j + 1] = key
    i = i + 1
  }
}

///|
/// 受检的 Int64 加法：只接受非负操作数，溢出即拒绝。
fn gc_run_i64_add(a : Int64, b : Int64) -> Int64 raise @wasm.LfError {
  if a < 0L || b < 0L || a > 9223372036854775807L - b {
    raise @wasm.LfError::Unsupported("gc-run: cost overflows i64", -1)
  }
  a + b
}

///|
/// 受检的 Int64 乘法：只接受非负操作数，溢出即拒绝。
fn gc_run_i64_mul(a : Int64, b : Int64) -> Int64 raise @wasm.LfError {
  if a < 0L || b < 0L {
    raise @wasm.LfError::Unsupported("gc-run: cost overflows i64", -1)
  }
  if a == 0L || b == 0L {
    return 0L
  }
  if a > 9223372036854775807L / b {
    raise @wasm.LfError::Unsupported("gc-run: cost overflows i64", -1)
  }
  a * b
}

///|
/// 从导出函数出发深度优先遍历直接调用图。
///
/// 灰色再次访问表示环；可达函数体含间接/尾调用、暂不分析的控制操作码或
/// 导入调用时分别报出具体原因，由调用方映射为形状原因。
fn gc_run_reach_dfs(
  node : Int,
  edges : Array[Array[Int]],
  import_call : Array[Bool],
  indirect_call : Array[Bool],
  unsupported_control : Array[Bool],
  colors : Array[Int],
  order : Array[Int],
) -> Unit raise @wasm.LfError {
  if colors[node] == 1 {
    raise @wasm.LfError::Unsupported(
      "gc-run: direct-call graph has a cycle",
      -1,
    )
  }
  if colors[node] == 2 {
    return
  }
  colors[node] = 1
  if indirect_call[node] {
    raise @wasm.LfError::Unsupported(
      "gc-run: reachable body has an indirect call",
      -1,
    )
  }
  if unsupported_control[node] {
    raise @wasm.LfError::Unsupported(
      "gc-run: reachable body has an unsupported control opcode",
      -1,
    )
  }
  if import_call[node] {
    raise @wasm.LfError::Unsupported(
      "gc-run: reachable body calls an imported function",
      -1,
    )
  }
  for target in edges[node] {
    gc_run_reach_dfs(
      target, edges, import_call, indirect_call, unsupported_control, colors,
      order,
    )
  }
  colors[node] = 2
  order.push(node)
}

///|
/// 按逆后序（拓扑序）累加每个函数体的执行次数。
fn gc_run_call_counts(
  body_count : Int,
  edges : Array[Array[Int]],
  edge_weights : Array[Array[Int64]],
  order : Array[Int],
  root : Int,
) -> Array[Int64] raise @wasm.LfError {
  let counts : Array[Int64] = []
  let mut i = 0
  while i < body_count {
    counts.push(0L)
    i = i + 1
  }
  if body_count > 0 {
    counts[root] = 1L
  }
  let mut k = order.length()
  while k > 0 {
    k = k - 1
    let node = order[k]
    let mut e = 0
    while e < edges[node].length() {
      let target = edges[node][e]
      counts[target] = gc_run_i64_add(
        counts[target],
        gc_run_i64_mul(counts[node], edge_weights[node][e]),
      )
      e = e + 1
    }
  }
  counts
}

///|
/// 为每个可达函数体的调用边写入执行权重：调用点外侧每层规范有界循环的
/// 迭代次数相乘。无回边的 `loop` 单次执行，权重保持 1。多值函数体按每个
/// 候选值分别计算迭代次数，对每个调用点取最大值，因此允许不同上下文下
/// 循环次数不同。布局失败（不可界回边）与 `gc_run_body_max` 一样按
/// `loop-cycle` 交给调用方。`param_kinds` 是每个函数体的参数类型数组。
fn gc_run_apply_edge_weights(
  codes : Array[@wasm.FuncBody],
  local_kinds : Array[Array[Int]],
  param_kinds : Array[Array[Int]],
  order : Array[Int],
  edges : Array[Array[Int]],
  edge_sites : Array[Array[Int]],
  edge_weights : Array[Array[Int64]],
  allow_indirect : Bool,
  body_values : Array[Array[Int64]],
  body_params : Array[Array[Int64]],
  body_candidates : Array[Array[Array[Int64]]],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> Unit raise @wasm.LfError {
  for node in order {
    let instrs = codes[node].instrs
    let site_weights : Array[Int64] = []
    let mut k = 0
    while k < instrs.length() {
      site_weights.push(1L)
      k = k + 1
    }
    let contexts : Array[(Array[Int64], Array[Int64])] = []
    if body_candidates[node].length() > 0 {
      for cand in body_candidates[node] {
        contexts.push(
          (
            gc_run_known_local_values(
              instrs, local_kinds[node], param_kinds[node], cand,
            ),
            cand,
          ),
        )
      }
    } else {
      contexts.push((body_values[node], body_params[node]))
    }
    for context in contexts {
      let (known_values, param_values) = context
      let i64_values = gc_run_known_i64_local_values(
        instrs, local_kinds[node], param_kinds[node], param_values,
        global_values, i64_global_values, known_values, i64_results,
      )
      let (open_end, _, loop_trips) = gc_run_branch_layout(
        instrs, local_kinds[node], allow_indirect, known_values,
        global_values, i64_global_values, i64_values, i64_results,
      )
      let ctx_weights : Array[Int64] = []
      let mut ck = 0
      while ck < instrs.length() {
        ctx_weights.push(1L)
        ck = ck + 1
      }
      ck = 0
      while ck < instrs.length() {
        if instrs[ck].opcode == 0x03 && open_end[ck] >= 0 &&
          loop_trips[ck] > 0L {
          let trip = loop_trips[ck]
          let mut inner = ck + 1
          while inner < open_end[ck] {
            ctx_weights[inner] = gc_run_i64_mul(ctx_weights[inner], trip)
            inner = inner + 1
          }
        }
        ck = ck + 1
      }
      k = 0
      while k < instrs.length() {
        if site_weights[k] < ctx_weights[k] {
          site_weights[k] = ctx_weights[k]
        }
        k = k + 1
      }
    }
    let mut e = 0
    while e < edges[node].length() {
      edge_weights[node][e] = site_weights[edge_sites[node][e]]
      e = e + 1
    }
  }
}

///|
/// 把 DFS 或结构化分析失败文本映射为形状原因。
fn gc_run_call_failure_reason(message : String) -> String {
  if message.contains("loop") {
    GC_RUN_REASON_LOOP_CYCLE
  } else if message.contains("indirect") {
    GC_RUN_REASON_INDIRECT_CALL
  } else if message.contains("cycle") {
    GC_RUN_REASON_CALL_CYCLE
  } else if message.contains("imported") {
    GC_RUN_REASON_IMPORT_CALL
  } else {
    GC_RUN_REASON_CONTROL_OPCODE
  }
}

///|
/// 不能声明上界的回边循环。
fn gc_run_loop_unbounded(offset : Int) -> Unit raise @wasm.LfError {
  raise @wasm.LfError::Unsupported(
    "gc-run: reachable body has a loop back edge",
    offset,
  )
}

///|
/// 一个函数体的局部变量类型：0 表示非整数，0x7f 表示 i32，0x7e 表示 i64。
/// 参数在前，声明局部在后。
fn gc_run_local_kinds(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  body_index : Int,
) -> Array[Int] {
  let kinds : Array[Int] = []
  let mut params : Array[String] = []
  if body_index >= 0 && body_index < m.funcs.length() {
    let type_index = m.funcs[body_index]
    for def in graph.types {
      if def.index == type_index {
        params = def.params
      }
    }
  }
  for param in params {
    let kind = if param == "i32" {
      0x7f
    } else if param == "i64" {
      0x7e
    } else {
      0
    }
    kinds.push(kind)
  }
  for decl in m.codes[body_index].locals {
    let kind = match decl.valtype_byte() {
      Some(b) if b == b'\x7f' => 0x7f
      Some(b) if b == b'\x7e' => 0x7e
      _ => 0
    }
    let mut i = 0
    while i < decl.count {
      kinds.push(kind)
      i = i + 1
    }
  }
  kinds
}

///|
/// C79：函数体的参数个数。类型索引无法在已解析的图中找到时返回 -1，
/// 调用方据此关闭零初始化，避免把实参局部当成声明的零初值局部。
fn gc_run_param_count(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  body_index : Int,
) -> Int {
  if body_index >= 0 && body_index < m.funcs.length() {
    let type_index = m.funcs[body_index]
    for def in graph.types {
      if def.index == type_index {
        return def.params.length()
      }
    }
  }
  -1
}

///|
/// 函数体的参数局部类型：0 表示非整数，0x7f 表示 i32，0x7e 表示 i64。
fn gc_run_param_kinds(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  body_index : Int,
) -> Array[Int] {
  let kinds : Array[Int] = []
  if body_index >= 0 && body_index < m.funcs.length() {
    let type_index = m.funcs[body_index]
    for def in graph.types {
      if def.index == type_index {
        for param in def.params {
          let kind = if param == "i32" {
            0x7f
          } else if param == "i64" {
            0x7e
          } else {
            0
          }
          kinds.push(kind)
        }
      }
    }
  }
  kinds
}

///|
/// C98：条件窗口内的带参数直接调用上下文。按绝对函数索引保存可求值的
/// 被调函数：必须是定义函数、参数全部为 i32/i64、恰返回一个 i64，且
/// 函数体以 `end` 结束、可按单表达式扫描覆盖。导入函数、多结果、非 i64
/// 结果、非整数参数与无函数体的条目一律不可用，调用保持未知。
priv struct GcRunCallContext {
  usable : Array[Bool]
  param_kinds : Array[Array[Int]]
  body_instrs : Array[Array[@wasm.Instr]]
  body_locals : Array[Array[Int]]
}

///|
/// C98：空上下文：所有直接调用都按 C92 的零参数规则求值。
fn gc_run_empty_call_context() -> GcRunCallContext {
  {
    usable: [],
    param_kinds: [],
    body_instrs: [],
    body_locals: [],
  }
}

///|
/// C98：被调函数是否恰返回一个 i64。
fn gc_run_single_i64_result(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  body_index : Int,
) -> Bool {
  if body_index >= 0 && body_index < m.funcs.length() {
    let type_index = m.funcs[body_index]
    for def in graph.types {
      if def.index == type_index {
        return def.results.length() == 1 && def.results[0] == "i64"
      }
    }
  }
  false
}

///|
/// C98：构建条件窗口的带参数调用上下文。参数须全部为 i32/i64；结果须
/// 恰为一个 i64；函数体以 `end` 结束。条目只记录可求值的被调函数，其余
/// 位置保持不可用。
fn gc_run_call_context(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
) -> GcRunCallContext {
  let imported = m.imported_func_count()
  let total = imported + m.codes.length()
  let usable : Array[Bool] = []
  let param_kinds : Array[Array[Int]] = []
  let body_instrs : Array[Array[@wasm.Instr]] = []
  let body_locals : Array[Array[Int]] = []
  let mut i = 0
  while i < total {
    usable.push(false)
    param_kinds.push([])
    body_instrs.push([])
    body_locals.push([])
    i = i + 1
  }
  let mut k = 0
  while k < m.codes.length() {
    let kinds = gc_run_param_kinds(graph, m, k)
    let mut numeric = kinds.length() > 0
    for kind in kinds {
      if kind == 0 {
        numeric = false
      }
    }
    if numeric && gc_run_single_i64_result(graph, m, k) {
      let instrs = m.codes[k].instrs
      if instrs.length() >= 2 && instrs[instrs.length() - 1].opcode == 0x0B {
        usable[imported + k] = true
        param_kinds[imported + k] = kinds
        body_instrs[imported + k] = instrs
        body_locals[imported + k] = gc_run_local_kinds(graph, m, k)
      }
    }
    k = k + 1
  }
  {
    usable: usable,
    param_kinds: param_kinds,
    body_instrs: body_instrs,
    body_locals: body_locals,
  }
}

///|
/// C98：可求值被调函数的参数个数；不可用时返回 -1。
fn gc_run_call_context_param_count(
  calls : GcRunCallContext,
  target : Int,
) -> Int {
  if target >= 0 && target < calls.usable.length() && calls.usable[target] {
    calls.param_kinds[target].length()
  } else {
    -1
  }
}

///|
/// C98：在调用点按已知实参元组求值一个带参数被调函数。函数体按
/// `gc_run_i64_expression_value` 求值，参数局部按实参种子，其余局部保持
/// 未知初值；表达式内的直接调用仍只用零参数规则（`i64_results`），因此
/// 带参数的嵌套调用保持未知。结果须非负，否则返回 -1。
fn gc_run_call_context_value(
  calls : GcRunCallContext,
  target : Int,
  args_i32 : Array[Int64],
  args_i64 : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> Int64 {
  if target < 0 || target >= calls.usable.length() || !calls.usable[target] {
    return -1L
  }
  let instrs = calls.body_instrs[target]
  if instrs.length() < 2 || instrs[instrs.length() - 1].opcode != 0x0B {
    return -1L
  }
  let last = instrs.length() - 2
  if gc_run_i64_expression_start(instrs, last, i64_results) != 0 {
    return -1L
  }
  let kinds = calls.body_locals[target]
  let i32_values : Array[Int64] = []
  let i64_values : Array[Int64] = []
  let mut i = 0
  while i < kinds.length() {
    i32_values.push(-1L)
    i64_values.push(-1L)
    i = i + 1
  }
  let params = calls.param_kinds[target]
  let mut p = 0
  while p < params.length() {
    if params[p] == 0x7f {
      if p < args_i32.length() {
        i32_values[p] = args_i32[p]
      }
    } else if params[p] == 0x7e {
      if p < args_i64.length() {
        i64_values[p] = args_i64[p]
      }
    }
    p = p + 1
  }
  gc_run_i64_expression_value(
    instrs, last, kinds, global_values, i64_global_values, i32_values,
    i64_values, -1, i64_results,
  )
}

///|
/// 求一个零参数、返回单个 i64 的函数体的已知结果。函数体须是一条覆盖
/// 全体的纯 i64 表达式：常量、已知不可变 i32/i64 全局、窗口内
/// `local.set`/`local.tee` 写入的已知局部、i32/i64 二元运算与比较、
/// i32 到 i64 扩展与 i64 有符号扩展，按 `gc_run_i64_expression_value`
/// 求值，结果须非负。`i64_results` 提供表达式内直接调用叶子的已知值；
/// 未知叶子使扫描或求值失败并返回 -1。带参数、多个结果、非 i64 结果、
/// 表达式之外的指令与未知局部叶子都返回 -1。
fn gc_run_direct_i64_body_value(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  b : Int,
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> Int64 {
  if b < 0 || b >= m.codes.length() || b >= m.funcs.length() {
    return -1L
  }
  let type_index = m.funcs[b]
  let mut is_i64 = false
  for def in graph.types {
    if def.index == type_index {
      is_i64 = def.params.length() == 0 && def.results.length() == 1 &&
        def.results[0] == "i64"
    }
  }
  if !is_i64 {
    return -1L
  }
  let instrs = m.codes[b].instrs
  if instrs.length() < 2 || instrs[instrs.length() - 1].opcode != 0x0B {
    return -1L
  }
  let last = instrs.length() - 2
  if gc_run_i64_expression_start(instrs, last, i64_results) != 0 {
    return -1L
  }
  let local_kinds = gc_run_local_kinds(graph, m, b)
  let i32_local_values : Array[Int64] = []
  let i64_local_values : Array[Int64] = []
  let mut k = 0
  while k < local_kinds.length() {
    i32_local_values.push(-1L)
    i64_local_values.push(-1L)
    k = k + 1
  }
  let computed = gc_run_i64_expression_value(
    instrs, last, local_kinds, global_values, i64_global_values,
    i32_local_values, i64_local_values, -1, i64_results,
  )
  if computed >= 0L {
    computed
  } else {
    -1L
  }
}

///|
/// C92：只依赖常量来源的零参数 i64 函数体结果摘要。数组按绝对函数索引
/// 排列，-1 表示未知。与 `gc_run_direct_i64_results` 的区别是这里的全局
/// 已知值只取**不可变**字面初始化的定义全局：不读取任何可变全局，因此
/// 不依赖 `gc_run_blocked_globals` 的写入不动点，整个分析过程中是常量。
/// 函数体读取可变全局时返回 -1，不论该全局此刻是否被证明为常量——条件
/// 窗口与写入窗口的已知值反过来决定哪些写入可达，若让依赖可变全局的
/// 调用结果进入这两个窗口，求值会成环。被调函数本身也须是常量来源。
fn gc_run_constant_i64_results(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  imported : Int,
  body_count : Int,
) -> Array[Int64] {
  let immutable_i32 : Array[Int64] = []
  let immutable_i64 : Array[Int64] = []
  let total_globals = m.imported_global_count() + m.globals.length()
  let mut g = 0
  while g < total_globals {
    immutable_i32.push(-1L)
    immutable_i64.push(-1L)
    g = g + 1
  }
  let imported_globals = m.imported_global_count()
  let mut d = 0
  while d < m.globals.length() {
    let entry = m.globals[d]
    if entry.length() >= 2 && entry[1].to_int() == 0x00 {
      immutable_i32[imported_globals + d] = gc_run_global_entry_value(entry, false)
      immutable_i64[imported_globals + d] = gc_run_i64_global_entry_value(
        entry, false,
      )
    }
    d = d + 1
  }
  gc_run_direct_i64_results(
    graph, m, imported, body_count, immutable_i32, immutable_i64,
  )
}

///|
/// 零参数、返回单个 i64 的函数体结果摘要。数组按绝对函数索引（导入函数
/// 各占一个 -1 占位）排列，-1 表示未知。C44 只接受恰为 `i64.const C`
/// 的常量函数体；C48 起函数体可以是一个覆盖全体的纯 i64 表达式；C49 起
/// 表达式内的直接调用可以引用其他函数体的已知结果，按最小不动点解析：
/// 初始全部未知，每轮只对仍未知的函数体求值，一次成功求值把一个函数体
/// 从 -1 翻成已知值，已知值不再改变；最多 body_count 轮翻转，随后一轮
/// 无变化即停止。自递归或互相调用的函数体永远拿不到已知的被调结果，
/// 保持未知，因此函数间结果依赖有终止证明。
fn gc_run_direct_i64_results(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  imported : Int,
  body_count : Int,
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
) -> Array[Int64] {
  let results : Array[Int64] = []
  let mut i = 0
  while i < imported {
    results.push(-1L)
    i = i + 1
  }
  let mut b = 0
  while b < body_count {
    results.push(-1L)
    b = b + 1
  }
  let mut changed = true
  let mut passes = 0
  while changed && passes <= body_count {
    changed = false
    let mut k = 0
    while k < body_count {
      if results[imported + k] < 0L {
        let value = gc_run_direct_i64_body_value(
          graph, m, k, global_values, i64_global_values, results,
        )
        if value >= 0L {
          results[imported + k] = value
          changed = true
        }
      }
      k = k + 1
    }
    passes = passes + 1
  }
  results
}

///|
/// 按绝对函数索引读取 C44 的 i64 常量返回摘要；越界或非零参数常量返回
/// 都返回 -1。
fn gc_run_direct_i64_result_at(
  i64_results : Array[Int64],
  target : Int,
) -> Int64 {
  if target >= 0 && target < i64_results.length() {
    i64_results[target]
  } else {
    -1L
  }
}

///|
/// 配对每个结构化控制指令到其 `end` 下标。解码器已保证 `block`/`loop`/
/// `if` 的配对，这里只重建区间，不重复校验。C45 用它判定调用点被哪些
/// 循环包围。
fn gc_run_open_ends(instrs : Array[@wasm.Instr]) -> Array[Int] {
  let open_ends : Array[Int] = []
  let mut i = 0
  while i < instrs.length() {
    open_ends.push(-1)
    i = i + 1
  }
  let starts : Array[Int] = []
  let mut k = 0
  while k < instrs.length() {
    let op = instrs[k].opcode
    if op == 0x02 || op == 0x03 || op == 0x04 {
      starts.push(k)
    } else if op == 0x0B && starts.length() > 0 {
      let start = starts[starts.length() - 1]
      let _ = starts.pop()
      open_ends[start] = k
    }
    k = k + 1
  }
  open_ends
}

///|
/// 纯字面表达式窗口的类型化求值：从 `k - 1` 向前按栈效果收集恰好一个
/// 自闭合的纯表达式，窗口内只允许字面常量与纯数值运算：`i32.const`、
/// `i64.const`、`i32.eqz`（0x45）、`i64.eqz`（0x50）、0x46..0x4F 的 i32
/// 比较、0x51..0x5A 的 i64 比较、0x6A..0x78 的 i32 二元运算、0x7C..0x8A
/// 的 i64 二元运算、0xAC/0xAD 的 i32 到 i64 扩展、0xA7 的 `i32.wrap_i64`
/// 与 0xC2..0xC4 的 i64 有符号扩展，除取值叶子外不含调用或控制流。C92 起直接调用（0x10）也是
/// 取值叶子：被调函数须是零参数、返回 i64 且结果只依赖常量来源（见
/// `gc_run_constant_i64_results`），按 `constant_i64_results` 给出的
/// 已知 i64 结果压栈；其他调用使窗口未知。C63 起窗口按类型化栈求值：
/// i32 操作数与结果须在 0..2^31-1，i64 操作数与结果须在 0..2^63-1，比较与
/// `eqz` 产生 i32，扩展改变类型。C64 起窗口中的
/// `global.get`（0x23）也是取值叶子：按 `condition_i32`/`condition_i64`
/// 给出的不可变、字面初始化定义全局的已知值压栈，类型由已知值所在数组
/// 决定；可变定义全局与导入全局在这两个数组中为 -1，读取它们仍使窗口
/// 未知。C72 起窗口中的 `local.get`（0x20）在 `stable_i32`/`stable_i64`
/// 给出的入口常量局部上同样是取值叶子，压栈类型由已知值所在数组决定；
/// 其他局部读取仍使窗口未知。成功时返回栈顶的非负值与类型（1 为 i32、
/// 0 为 i64）。遇到其他操作码、无法闭合、栈类型不符或求值失败（除零、
/// 溢出或值超出对应范围）时返回 (-1, -1)。
fn gc_run_literal_window_value(
  instrs : Array[@wasm.Instr],
  k : Int,
  stable_i32 : Array[Int64],
  stable_i64 : Array[Int64],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
  calls : GcRunCallContext,
) -> (Int64, Int) {
  if k <= 0 || k > instrs.length() {
    return (-1L, -1)
  }
  let mut i = k - 1
  let mut need = 1
  while need > 0 {
    if i < 0 {
      return (-1L, -1)
    }
    let op = instrs[i].opcode
    if op == 0x41 || op == 0x42 || op == 0x23 || op == 0x20 {
      need = need - 1
    } else if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let param_count = gc_run_call_context_param_count(calls, target)
      if param_count > 0 {
        need = need + param_count - 1
      } else if gc_run_direct_i64_result_at(constant_i64_results, target) >= 0L {
        need = need - 1
      } else {
        return (-1L, -1)
      }
    } else if op == 0x45 || op == 0x50 || op == 0xAC || op == 0xAD ||
      op == 0xA7 || (op >= 0xC2 && op <= 0xC4) {
      ()
    } else if (op >= 0x46 && op <= 0x4F) || (op >= 0x51 && op <= 0x5A) ||
      (op >= 0x6A && op <= 0x78) || (op >= 0x7C && op <= 0x8A) {
      need = need + 1
    } else {
      return (-1L, -1)
    }
    i = i - 1
  }
  let start = i + 1
  let stack : Array[Int64] = []
  let kinds : Array[Int] = []
  let mut sp = 0
  let mut failed = false
  let mut j = start
  while j < k && !failed {
    let op = instrs[j].opcode
    if op == 0x41 {
      match instrs[j].imm {
        @wasm.Imm::I32(value) => {
          let value = gc_run_wrap_i32(value.to_int64())
          if value < 0L {
            failed = true
          } else {
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          }
        }
        _ => failed = true
      }
    } else if op == 0x42 {
      match instrs[j].imm {
        @wasm.Imm::I64(value) => {
          if value < 0L {
            failed = true
          } else {
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 0
            } else {
              kinds.push(0)
            }
            sp = sp + 1
          }
        }
        _ => failed = true
      }
    } else if op == 0x10 {
      let target = match instrs[j].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let param_count = gc_run_call_context_param_count(calls, target)
      if param_count > 0 {
        if sp < param_count {
          failed = true
        } else {
          let args_i32 : Array[Int64] = []
          let args_i64 : Array[Int64] = []
          let mut q = 0
          while q < param_count {
            args_i32.push(-1L)
            args_i64.push(-1L)
            q = q + 1
          }
          let params = calls.param_kinds[target]
          let base = sp - param_count
          let mut usable_args = true
          let mut a = 0
          while a < param_count {
            let value_kind = kinds[base + a]
            let value = stack[base + a]
            if params[a] == 0x7f {
              if value_kind != 1 || value < 0L {
                usable_args = false
              } else {
                args_i32[a] = value
              }
            } else if params[a] == 0x7e {
              if value_kind != 0 || value < 0L {
                usable_args = false
              } else {
                args_i64[a] = value
              }
            } else {
              usable_args = false
            }
            a = a + 1
          }
          if !usable_args {
            failed = true
          } else {
            let value = gc_run_call_context_value(
              calls, target, args_i32, args_i64, condition_i32,
              condition_i64, constant_i64_results,
            )
            if value < 0L {
              failed = true
            } else {
              sp = base
              if sp < stack.length() {
                stack[sp] = value
              } else {
                stack.push(value)
              }
              if sp < kinds.length() {
                kinds[sp] = 0
              } else {
                kinds.push(0)
              }
              sp = sp + 1
            }
          }
        }
      } else {
        let value = gc_run_direct_i64_result_at(constant_i64_results, target)
        if value < 0L {
          failed = true
        } else {
          if sp < stack.length() {
            stack[sp] = value
          } else {
            stack.push(value)
          }
          if sp < kinds.length() {
            kinds[sp] = 0
          } else {
            kinds.push(0)
          }
          sp = sp + 1
        }
      }
    } else if op == 0x23 {
      match instrs[j].imm {
        @wasm.Imm::Idx(source) =>
          if source >= 0 && source < condition_i32.length() &&
            condition_i32[source] >= 0L {
            let value = condition_i32[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          } else if source >= 0 && source < condition_i64.length() &&
            condition_i64[source] >= 0L {
            let value = condition_i64[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 0
            } else {
              kinds.push(0)
            }
            sp = sp + 1
          } else {
            failed = true
          }
        _ => failed = true
      }
    } else if op == 0x20 {
      match instrs[j].imm {
        @wasm.Imm::Idx(source) =>
          if source >= 0 && source < stable_i32.length() &&
            stable_i32[source] >= 0L {
            let value = stable_i32[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          } else if source >= 0 && source < stable_i64.length() &&
            stable_i64[source] >= 0L {
            let value = stable_i64[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 0
            } else {
              kinds.push(0)
            }
            sp = sp + 1
          } else {
            failed = true
          }
        _ => failed = true
      }
    } else if op == 0x45 {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        let value = stack[sp - 1]
        stack[sp - 1] = if value < 0L {
          -1L
        } else if value == 0L {
          1L
        } else {
          0L
        }
      }
    } else if op == 0x50 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        let value = stack[sp - 1]
        stack[sp - 1] = if value < 0L {
          -1L
        } else if value == 0L {
          1L
        } else {
          0L
        }
        kinds[sp - 1] = 1
      }
    } else if op >= 0x46 && op <= 0x4F {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_compare(op, a, b)
      }
    } else if op >= 0x51 && op <= 0x5A {
      if sp < 2 || kinds[sp - 1] != 0 || kinds[sp - 2] != 0 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i64_compare(op, a, b)
        kinds[sp - 1] = 1
      }
    } else if op >= 0x6A && op <= 0x78 {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_binop(op, a, b)
      }
    } else if op >= 0x7C && op <= 0x8A {
      if sp < 2 || kinds[sp - 1] != 0 || kinds[sp - 2] != 0 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i64_binop(op, a, b)
      }
    } else if op == 0xAC || op == 0xAD {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        kinds[sp - 1] = 0
      }
    } else if op == 0xA7 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        let value = gc_run_wrap_i32(stack[sp - 1])
        if value < 0L {
          failed = true
        } else {
          stack[sp - 1] = value
          kinds[sp - 1] = 1
        }
      }
    } else if op >= 0xC2 && op <= 0xC4 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        stack[sp - 1] = gc_run_i64_sign_extend(op, stack[sp - 1])
      }
    } else {
      failed = true
    }
    j = j + 1
  }
  if failed || sp != 1 {
    return (-1L, -1)
  }
  let value = stack[0]
  if value < 0L {
    return (-1L, -1)
  }
  (value, kinds[0])
}

///|
/// C62：判定 `if`（0x04）或 `br_if`（0x0D）的条件是否为已知字面值。
/// 当前一条指令是 `i32.const` 时直接返回 0 或 1（非 0 都算真，与 C61 的
/// 字面条件一致）；否则用 `gc_run_literal_window_value` 求值条件窗口，
/// 只有窗口成功且结果类型为 i32 时才返回 0 或 1，否则返回 -1 表示未知。
/// C64/C72 的取值叶子与窗口规则见 `gc_run_literal_window_value`；C92 起
/// 窗口内的直接调用按 `constant_i64_results` 读取常量来源的已知结果。
fn gc_run_literal_condition(
  instrs : Array[@wasm.Instr],
  k : Int,
  stable_i32 : Array[Int64],
  stable_i64 : Array[Int64],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
  calls : GcRunCallContext,
) -> Int64 {
  if k <= 0 || k > instrs.length() {
    return -1L
  }
  if instrs[k - 1].opcode == 0x41 {
    let mut literal_known = false
    let mut literal_truth = false
    match instrs[k - 1].imm {
      @wasm.Imm::I32(value) => {
        literal_known = true
        literal_truth = value.to_int64() != 0L
      }
      _ => ()
    }
    if literal_known {
      if literal_truth {
        return 1L
      }
      return 0L
    }
    return -1L
  }
  let (value, kind) = gc_run_literal_window_value(
    instrs, k, stable_i32, stable_i64, condition_i32, condition_i64,
    constant_i64_results, calls,
  )
  if kind != 1 {
    return -1L
  }
  if value == 0L {
    0L
  } else {
    1L
  }
}

///|
/// C75：`instrs[lo..hi)` 中是否有写入（`local.set`/`local.tee`）目标为
/// `target` 的指令。只按操作码与索引判断，不要求窗口可折叠。C76 起只统计
/// `reachable` 为真的写入：可达映射由已知字面条件（条件窗口与条件全局）
/// 给出，未执行臂中的写入不参与建立。
fn gc_run_local_written_between(
  instrs : Array[@wasm.Instr],
  lo : Int,
  hi : Int,
  target : Int,
  reachable : Array[Bool],
) -> Bool {
  let mut i = lo
  while i < hi && i < instrs.length() {
    let op = instrs[i].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[i].imm {
        @wasm.Imm::Idx(value) =>
          if value == target && i < reachable.length() && reachable[i] {
            return true
          }
        _ => ()
      }
    }
    i = i + 1
  }
  false
}

///|
/// C75：`instrs[0..limit)` 中是否有读取目标为 `target` 的 `local.get`。
/// `if` 的 `end` 之前的任何读取都可能先于两臂写入，因此该局部不能在那里
/// 使用汇合值。
fn gc_run_local_read_before(
  instrs : Array[@wasm.Instr],
  limit : Int,
  target : Int,
) -> Bool {
  let mut i = 0
  while i < limit && i < instrs.length() {
    if instrs[i].opcode == 0x20 {
      match instrs[i].imm {
        @wasm.Imm::Idx(value) => if value == target { return true }
        _ => ()
      }
    }
    i = i + 1
  }
  false
}

///|
/// C77：函数首个控制流指令的下标（0x00、0x02..0x0F、0x12..0x15 中最早的
/// 一条）；没有控制流指令时返回指令数。
fn gc_run_first_control_index(instrs : Array[@wasm.Instr]) -> Int {
  let n = instrs.length()
  let mut i = 0
  while i < n {
    let op = instrs[i].opcode
    if op == 0x00 || (op >= 0x02 && op <= 0x0F) ||
      (op >= 0x12 && op <= 0x15) {
      return i
    }
    i = i + 1
  }
  n
}

///|
/// C77：入口直线段建立的常量局部。入口直线段内每一次针对同一局部的
/// `local.set`/`local.tee` 都求值出同一个非负常量与同一类型，且至少一次
/// 写入；窗口规则与 C74 相同（字面常量、纯数值运算与
/// `condition_i32`/`condition_i64` 给出的已知全局）。C78 起窗口的
/// `local.get` 叶子还可读取入口直线段内较早写入的常量局部：求值按指令
/// 顺序推进，每次写入后用该写入的已知值更新当前状态，后续窗口读取的是
/// 最近一次已执行写入的值；读取尚未写入或写入未知的局部保持未知。
/// C79 起，非参数且声明为 i32/i64 的局部以声明的零初值开始：入口窗口在
/// 首次写入之前读取它时得到 0，首个控制流指令的条件读取没有入口写入的
/// 此类局部时也得到 0；参数局部的初值来自调用实参，非整数局部与未声明
/// 的索引仍未知。入口写入都先于首个控制流指令执行，因此首个控制流指令
/// 的条件读取看到的该局部值就是此常量。返回按局部索引对齐的 i32/i64
/// 数组，未知为 -1。
fn gc_run_entry_local_values(
  instrs : Array[@wasm.Instr],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
  local_kinds : Array[Int],
  param_count : Int,
  constant_i64_results : Array[Int64],
  calls : GcRunCallContext,
) -> (Array[Int64], Array[Int64]) {
  let entry_end = gc_run_first_control_index(instrs)
  let written : Array[Bool] = []
  let first_kinds : Array[Int] = []
  let first_i32 : Array[Int64] = []
  let first_i64 : Array[Int64] = []
  let state_kinds : Array[Int] = []
  let state_i32 : Array[Int64] = []
  let state_i64 : Array[Int64] = []
  let conflicts : Array[Bool] = []
  let mut init = 0
  while init < local_kinds.length() {
    written.push(false)
    first_kinds.push(-1)
    first_i32.push(-1L)
    first_i64.push(-1L)
    conflicts.push(false)
    if init >= param_count && local_kinds[init] == 0x7f {
      state_kinds.push(1)
      state_i32.push(0L)
      state_i64.push(-1L)
    } else if init >= param_count && local_kinds[init] == 0x7e {
      state_kinds.push(0)
      state_i32.push(-1L)
      state_i64.push(0L)
    } else {
      state_kinds.push(-1)
      state_i32.push(-1L)
      state_i64.push(-1L)
    }
    init = init + 1
  }
  let mut w = 0
  while w < entry_end {
    let op = instrs[w].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[w].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 {
            while written.length() <= target {
              written.push(false)
              first_kinds.push(-1)
              first_i32.push(-1L)
              first_i64.push(-1L)
              state_kinds.push(-1)
              state_i32.push(-1L)
              state_i64.push(-1L)
              conflicts.push(false)
            }
            written[target] = true
            let (value, kind) = gc_run_literal_window_value(
              instrs, w, state_i32, state_i64, condition_i32, condition_i64,
              constant_i64_results, calls,
            )
            if value < 0L || kind < 0 || kind > 1 {
              conflicts[target] = true
              state_kinds[target] = -1
              state_i32[target] = -1L
              state_i64[target] = -1L
            } else {
              if first_kinds[target] < 0 {
                first_kinds[target] = kind
                if kind == 1 {
                  first_i32[target] = value
                } else {
                  first_i64[target] = value
                }
              } else if first_kinds[target] != kind {
                conflicts[target] = true
              } else if kind == 1 && first_i32[target] != value {
                conflicts[target] = true
              } else if kind == 0 && first_i64[target] != value {
                conflicts[target] = true
              }
              state_kinds[target] = kind
              if kind == 1 {
                state_i32[target] = value
                state_i64[target] = -1L
              } else {
                state_i64[target] = value
                state_i32[target] = -1L
              }
            }
          }
        _ => ()
      }
    }
    w = w + 1
  }
  let result_i32 : Array[Int64] = []
  let result_i64 : Array[Int64] = []
  let mut q = 0
  while q < written.length() {
    if written[q] && !conflicts[q] {
      result_i32.push(first_i32[q])
      result_i64.push(first_i64[q])
    } else if !written[q] && q < local_kinds.length() && q >= param_count &&
      local_kinds[q] == 0x7f {
      result_i32.push(0L)
      result_i64.push(-1L)
    } else if !written[q] && q < local_kinds.length() && q >= param_count &&
      local_kinds[q] == 0x7e {
      result_i32.push(-1L)
      result_i64.push(0L)
    } else {
      result_i32.push(-1L)
      result_i64.push(-1L)
    }
    q = q + 1
  }
  (result_i32, result_i64)
}

///|
/// C72：函数体内的条件常量局部。入口直线段是首个控制流指令（0x00、
/// 0x02..0x0F、0x12..0x15）之前的前缀。C74 起判定规则为：局部在入口
/// 直线段内至少有一次 `local.set`/`local.tee`，且函数体内每一次针对该
/// 局部的写入，其紧邻的纯字面表达式窗口都求值出同一个非负常量与同一
/// 类型。入口写入先于任何控制流条件执行（条件本身就是控制流指令）；此后
/// 即使分支或循环体再次写入，值也不变，因此所有条件读取都看到该常量。
/// 写入窗口见 `gc_run_literal_window_value`：可含字面常量、纯数值运算与
/// `condition_i32`/`condition_i64` 给出的已知全局，但不读取其他局部；
/// C92 起窗口内的直接调用按 `constant_i64_results` 读取常量来源的已知结果。
/// 只把 `reachable` 为真的写入计入“全部写入”：C76 起可达映射由已知字面
/// 条件（条件窗口与条件全局）给出，C77 起首个控制流指令的条件还可读取
/// `entry_i32`/`entry_i64` 给出的入口常量局部；未执行臂中的异值或未知
/// 窗口写入不参与判定。没有入口写入的局部仍保持未知，但 C75 起：若
/// 函数首个控制流指令是 void `if`/`else`、两臂均为直线型，则按首分支条件
/// 的实际执行路径建立：条件为真（1）时只要求 then 臂（含无 `else` 的跳过
/// 路径）；条件为假（0）时只要求含 `else` 的 else 臂；条件未知时仍要求
/// 两臂都写入。该局部的 `local.get` 还必须全部出现在 `if` 的 `end` 之后，
/// 因为 Wasm 局部以 0 初始化而本规则不建模零初始化，`end` 之前的读取可能
/// 先于写入。C79 起，函数体内从未被写入、非参数且声明为 i32/i64 的局部
/// 以声明的零初值为常量：它在任何位置读取都是 0，不受 `end` 前读取限制
/// 影响。C80 起写入不再一律使该规则失效：只要每一次条件可达的写入都折叠
/// 出同一类型与声明的非负常量 0，或者针对该局部的写入全部条件不可达，
/// 读取仍是 0——写入前读到声明的零初值，写入后读到折叠的 0，两者相同；
/// 任一可达写入未知、异值或类型不符时保持未知。参数局部的初值来自调用
/// 实参，非整数局部仍未知。返回按局部索引对齐的 i32/i64 已知值数组，
/// 未知为 -1。
fn gc_run_stable_local_values(
  instrs : Array[@wasm.Instr],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
  entry_i32 : Array[Int64],
  entry_i64 : Array[Int64],
  reachable : Array[Bool],
  local_kinds : Array[Int],
  param_count : Int,
  constant_i64_results : Array[Int64],
  calls : GcRunCallContext,
) -> (Array[Int64], Array[Int64]) {
  let n = instrs.length()
  let entry_end = gc_run_first_control_index(instrs)
  let written : Array[Bool] = []
  let mut j = 0
  while j < n {
    let op = instrs[j].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[j].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 {
            while written.length() <= target {
              written.push(false)
            }
            written[target] = true
          }
        _ => ()
      }
    }
    j = j + 1
  }
  while written.length() < local_kinds.length() {
    written.push(false)
  }
  let stable_i32 : Array[Int64] = []
  let stable_i64 : Array[Int64] = []
  let conflicts : Array[Bool] = []
  let entry_written : Array[Bool] = []
  let kinds : Array[Int] = []
  let mut l = 0
  while l < written.length() {
    stable_i32.push(-1L)
    stable_i64.push(-1L)
    conflicts.push(false)
    entry_written.push(false)
    kinds.push(-1)
    l = l + 1
  }
  let no_stable_i32 : Array[Int64] = []
  let no_stable_i64 : Array[Int64] = []
  let mut w = 0
  while w < n {
    let op = instrs[w].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[w].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 && target < written.length() &&
            w < reachable.length() && reachable[w] {
            if w < entry_end {
              entry_written[target] = true
            }
            let (value, kind) = gc_run_literal_window_value(
              instrs, w, no_stable_i32, no_stable_i64, condition_i32,
              condition_i64, constant_i64_results, calls,
            )
            if value < 0L || kind < 0 || kind > 1 {
              conflicts[target] = true
            } else if kinds[target] < 0 {
              kinds[target] = kind
              if kind == 1 {
                stable_i32[target] = value
              } else {
                stable_i64[target] = value
              }
            } else if kinds[target] != kind {
              conflicts[target] = true
            } else if kind == 1 && stable_i32[target] != value {
              conflicts[target] = true
            } else if kind == 0 && stable_i64[target] != value {
              conflicts[target] = true
            }
          }
        _ => ()
      }
    }
    w = w + 1
  }
  let mut first_if_else = -1
  let mut first_if_end = -1
  let mut first_if_cond = -1L
  if entry_end < n && instrs[entry_end].opcode == 0x04 {
    let (merge_else, merge_end) = gc_run_if_merge_layout(instrs, entry_end)
    first_if_else = merge_else
    first_if_end = merge_end
    if merge_end >= 0 {
      first_if_cond = gc_run_literal_condition(
        instrs, entry_end, entry_i32, entry_i64, condition_i32, condition_i64,
        constant_i64_results, calls,
      )
    }
  }
  let mut q = 0
  while q < written.length() {
    let mut established = entry_written[q]
    if !established && first_if_end >= 0 &&
      !gc_run_local_read_before(instrs, first_if_end, q) {
      let then_hi = if first_if_else >= 0 { first_if_else } else { first_if_end }
      let then_writes = gc_run_local_written_between(
        instrs, entry_end + 1, then_hi, q, reachable,
      )
      let else_writes = first_if_else >= 0 &&
        gc_run_local_written_between(
          instrs, first_if_else + 1, first_if_end, q, reachable,
        )
      if first_if_cond == 1L {
        established = then_writes
      } else if first_if_cond == 0L {
        established = first_if_else >= 0 && else_writes
      } else {
        established = first_if_else >= 0 && then_writes && else_writes
      }
    }
    let zero_stable = !conflicts[q] && q < local_kinds.length() &&
      q >= param_count &&
      (kinds[q] < 0 ||
       (local_kinds[q] == 0x7f && kinds[q] == 1 && stable_i32[q] == 0L) ||
       (local_kinds[q] == 0x7e && kinds[q] == 0 && stable_i64[q] == 0L))
    if (conflicts[q] || !established) && !zero_stable {
      stable_i32[q] = -1L
      stable_i64[q] = -1L
    }
    if zero_stable {
      if local_kinds[q] == 0x7f {
        stable_i32[q] = 0L
        stable_i64[q] = -1L
      } else if local_kinds[q] == 0x7e {
        stable_i32[q] = -1L
        stable_i64[q] = 0L
      }
    }
    q = q + 1
  }
  (stable_i32, stable_i64)
}

///|
/// C59：按结构化控制边界标记每条指令是否可能执行计算。函数入口视为可达；
/// `block`/`loop`/`if` 记录进入时的可达性，`else` 与 `end` 恢复到该层进入
/// 时的可达性。`unreachable`、`br`、`br_table`、`return`、`return_call`、
/// `return_call_indirect` 与 `return_call_ref` 之后的同层指令不可达。
/// C60 起，`if`（0x04）按已知条件收窄两臂：条件为 0 时 then 臂不可达，
/// 条件非 0 时 else 臂不可达；C61 起 `br_if`（0x0D）条件已知非 0 时，
/// 同层后续指令不可达（分支必然发生）。C62 起条件不再限于紧邻的
/// `i32.const`，还可以是 `i32.eqz`、0x46..0x4F 的 i32 比较与 0x6A..0x78
/// 的 i32 二元运算组成的自闭合字面窗口；C63 起窗口还接受 `i64.const`、
/// `i64.eqz`、0x51..0x5A 的 i64 比较、0x7C..0x8A 的 i64 二元运算、
/// 0xAC/0xAD 的类型扩展与 0xC2..0xC4 的 i64 有符号扩展组成的 i64
/// 子表达式，最终条件仍须为 i32；C64 起窗口还可读取
/// `condition_i32`/`condition_i64` 中的不可变字面初始化定义全局值。
/// C72 起，条件窗口还可读取 `stable_i32`/`stable_i64` 给出的本函数入口
/// 常量局部值（见 `gc_run_stable_local_values`），其他局部读取仍未知。
/// C92 起条件窗口内的直接调用读取 `constant_i64_results` 给出的常量来源
/// 已知结果，未知调用的条件仍未知。
/// 条件为 0 或未知时两臂/后续指令仍按进入状态可达。未识别的操作码保持
/// 当前状态，因此只会多算可达，不会漏算可达指令。四个数组为空时与 C63
/// 完全一致（`global.get` 与 `local.get` 叶子一律未知）。
/// C77 起可只在 `first_at` 下标处改用 `first_i32`/`first_i64` 求值条件：
/// 该下标是入口直线段的终点，其条件窗口完全位于入口，入口常量局部在此
/// 仍有效；其他下标的条件仍用 `stable_i32`/`stable_i64`。
fn gc_run_reachable_instrs_at(
  instrs : Array[@wasm.Instr],
  stable_i32 : Array[Int64],
  stable_i64 : Array[Int64],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
  first_at : Int,
  first_i32 : Array[Int64],
  first_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
  calls : GcRunCallContext,
) -> Array[Bool] {
  let n = instrs.length()
  let reachable : Array[Bool] = []
  let mut i = 0
  while i < n {
    reachable.push(false)
    i = i + 1
  }
  let entry : Array[Bool] = []
  let then_live : Array[Bool] = []
  let else_live : Array[Bool] = []
  let mut live = true
  let mut k = 0
  while k < n {
    let op = instrs[k].opcode
    reachable[k] = live
    if op == 0x02 || op == 0x03 {
      entry.push(live)
      then_live.push(live)
      else_live.push(live)
    } else if op == 0x04 {
      entry.push(live)
      let (at_i32, at_i64) = if k == first_at {
        (first_i32, first_i64)
      } else {
        (stable_i32, stable_i64)
      }
      let condition = gc_run_literal_condition(
        instrs, k, at_i32, at_i64, condition_i32, condition_i64,
        constant_i64_results, calls,
      )
      if condition == 0L {
        then_live.push(false)
        else_live.push(live)
        live = false
      } else if condition == 1L {
        then_live.push(live)
        else_live.push(false)
      } else {
        then_live.push(live)
        else_live.push(live)
      }
    } else if op == 0x05 {
      if else_live.length() > 0 {
        live = else_live[else_live.length() - 1]
      } else {
        live = false
      }
    } else if op == 0x0B {
      if entry.length() > 0 {
        let was_live = entry[entry.length() - 1]
        let _ = entry.pop()
        let _ = then_live.pop()
        let _ = else_live.pop()
        live = was_live
      } else {
        live = false
      }
    } else if op == 0x0D {
      let (at_i32, at_i64) = if k == first_at {
        (first_i32, first_i64)
      } else {
        (stable_i32, stable_i64)
      }
      if gc_run_literal_condition(
        instrs, k, at_i32, at_i64, condition_i32, condition_i64,
        constant_i64_results, calls,
      ) == 1L {
        live = false
      }
    } else if op == 0x00 || op == 0x0C || op == 0x0E || op == 0x0F ||
      op == 0x12 || op == 0x13 || op == 0x15 {
      live = false
    }
    k = k + 1
  }
  reachable
}

///|
/// C59：按结构化控制边界标记每条指令是否可能执行计算；不带 C77 的入口
/// 首条件覆盖，等价于 `first_at = -1` 的 `gc_run_reachable_instrs_at`。
/// 这里没有模块上下文，C92 的常量来源调用结果传空数组：条件窗口内的
/// 直接调用保持未知。
fn gc_run_reachable_instrs(
  instrs : Array[@wasm.Instr],
  stable_i32 : Array[Int64],
  stable_i64 : Array[Int64],
  condition_i32 : Array[Int64],
  condition_i64 : Array[Int64],
) -> Array[Bool] {
  gc_run_reachable_instrs_at(
    instrs, stable_i32, stable_i64, condition_i32, condition_i64, -1,
    stable_i32, stable_i64, [], gc_run_empty_call_context(),
  )
}

///|
/// C46：把循环体前缀中下标 `w` 的 `local.set`/`local.tee` 应用到状态。
/// 参数、写过的参数与非 i32/i64 局部写入后保持未知；i32 局部按
/// `gc_run_value_at`、i64 局部按纯 i64 窗口求值。
fn gc_run_loop_prefix_write(
  instrs : Array[@wasm.Instr],
  w : Int,
  local_kinds : Array[Int],
  param_count : Int,
  i32_state : Array[Int64],
  i64_state : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
  written : Array[Bool],
) -> Unit {
  if w <= 0 {
    return
  }
  let op = instrs[w].opcode
  if op != 0x21 && op != 0x22 {
    return
  }
  match instrs[w].imm {
    @wasm.Imm::Idx(target) =>
      if target >= 0 && target < local_kinds.length() {
        written[target] = true
        if target < param_count {
          i32_state[target] = -1L
          i64_state[target] = -1L
        } else if local_kinds[target] == 0x7f {
          let value = gc_run_value_at(instrs, w - 1, i32_state)
          i32_state[target] = if value >= 0L { value } else { -1L }
          i64_state[target] = -1L
        } else if local_kinds[target] == 0x7e {
          let value = gc_run_i64_expression_value(
            instrs, w - 1, local_kinds, global_values, i64_global_values,
            i32_state, i64_state, -1, i64_results,
          )
          i64_state[target] = if value >= 0L { value } else { -1L }
          i32_state[target] = -1L
        } else {
          i32_state[target] = -1L
          i64_state[target] = -1L
        }
      }
    _ => ()
  }
}

///|
/// C47：循环体前缀不允许的结构控制除 void `if` 外都使扫描失败：`block`、
/// `loop`、`else`、`end`、分支、跳转、尾/间接/函数引用调用与尾调用环。
fn gc_run_loop_prefix_op_forbidden(op : Int) -> Bool {
  (op >= 0x02 && op <= 0x03) || op == 0x05 || (op >= 0x0B && op <= 0x0F) ||
  (op >= 0x11 && op <= 0x15) || op == 0xD5 || op == 0xD6
}

///|
/// C47：检查循环体前缀的嵌套 void `if` 形状。每个 `if` 的匹配 `end` 必须
/// 位于当前范围之内；范围顶层最多一个 `else`；臂内允许继续嵌套 void `if`，
/// 其他结构控制、分支与跳转拒绝。深度超过 64 时 fail-closed 返回 false。
fn gc_run_loop_prefix_shape_ok(
  instrs : Array[@wasm.Instr],
  start : Int,
  end : Int,
  open_ends : Array[Int],
  depth : Int,
) -> Bool {
  if depth > 64 {
    return false
  }
  let mut q = start
  while q < end {
    let op = instrs[q].opcode
    if op == 0x04 {
      let e = open_ends[q]
      if e <= q || e >= end {
        return false
      }
      let mut else_at = -1
      let mut r = q + 1
      while r < e {
        let ro = instrs[r].opcode
        if ro == 0x04 {
          let re = open_ends[r]
          if re <= r || re >= e {
            return false
          }
          r = re + 1
        } else if ro == 0x05 {
          if else_at >= 0 {
            return false
          }
          else_at = r
          r = r + 1
        } else if gc_run_loop_prefix_op_forbidden(ro) {
          return false
        } else {
          r = r + 1
        }
      }
      let then_end = if else_at >= 0 { else_at } else { e }
      if !gc_run_loop_prefix_shape_ok(
        instrs, q + 1, then_end, open_ends, depth + 1,
      ) {
        return false
      }
      if else_at >= 0 && !gc_run_loop_prefix_shape_ok(
        instrs, else_at + 1, e, open_ends, depth + 1,
      ) {
        return false
      }
      q = e + 1
    } else if gc_run_loop_prefix_op_forbidden(op) {
      return false
    } else {
      q = q + 1
    }
  }
  true
}

///|
/// C46/C47：把一个 void `if` 的两臂状态合并到汇合前状态。两臂都写同一
/// 局部且值相同则采用该值；无 `else` 时 then 臂未写或写入汇合前相同值则
/// 保留原值；其余情况置为未知。
fn gc_run_loop_prefix_merge(
  local_kinds : Array[Int],
  base_i32 : Array[Int64],
  base_i64 : Array[Int64],
  then_i32 : Array[Int64],
  then_i64 : Array[Int64],
  then_written : Array[Bool],
  else_i32 : Array[Int64],
  else_i64 : Array[Int64],
  else_written : Array[Bool],
  has_else : Bool,
) -> (Array[Int64], Array[Int64]) {
  let merged_i32 = gc_run_copy_values(base_i32)
  let merged_i64 = gc_run_copy_values(base_i64)
  let mut t = 0
  while t < local_kinds.length() {
    let kind = local_kinds[t]
    if kind == 0x7f {
      let tw = then_written[t]
      let ew = else_written[t]
      if !tw && !ew {
        ()
      } else if has_else {
        if tw && ew && then_i32[t] >= 0L && then_i32[t] == else_i32[t] {
          merged_i32[t] = then_i32[t]
        } else {
          merged_i32[t] = -1L
        }
      } else if !tw || (then_i32[t] >= 0L && then_i32[t] == base_i32[t]) {
        ()
      } else {
        merged_i32[t] = -1L
      }
      merged_i64[t] = -1L
    } else if kind == 0x7e {
      let tw = then_written[t]
      let ew = else_written[t]
      if !tw && !ew {
        ()
      } else if has_else {
        if tw && ew && then_i64[t] >= 0L && then_i64[t] == else_i64[t] {
          merged_i64[t] = then_i64[t]
        } else {
          merged_i64[t] = -1L
        }
      } else if !tw || (then_i64[t] >= 0L && then_i64[t] == base_i64[t]) {
        ()
      } else {
        merged_i64[t] = -1L
      }
      merged_i32[t] = -1L
    } else if then_written[t] || else_written[t] {
      merged_i32[t] = -1L
      merged_i64[t] = -1L
    }
    t = t + 1
  }
  (merged_i32, merged_i64)
}

///|
/// C47：递归重放循环体前缀的一个范围，返回范围末状态与写过的局部集合。
/// 遇到 void `if` 时递归重放两臂，再按同值规则合并；嵌套 `if` 按
/// `open_ends` 跳过，因此多层汇合可以逐层生效。
fn gc_run_loop_prefix_range(
  instrs : Array[@wasm.Instr],
  start : Int,
  end : Int,
  local_kinds : Array[Int],
  param_count : Int,
  base_i32 : Array[Int64],
  base_i64 : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
  open_ends : Array[Int],
) -> (Array[Int64], Array[Int64], Array[Bool]) {
  let n = local_kinds.length()
  let written = Array::make(n, false)
  let mut i32_state = gc_run_copy_values(base_i32)
  let mut i64_state = gc_run_copy_values(base_i64)
  let mut w = start
  while w < end {
    let op = instrs[w].opcode
    if op == 0x04 {
      let e = open_ends[w]
      let mut else_at = -1
      let mut q = w + 1
      while q < e {
        let qo = instrs[q].opcode
        if qo == 0x04 {
          q = open_ends[q] + 1
        } else {
          if qo == 0x05 {
            else_at = q
          }
          q = q + 1
        }
      }
      let then_end = if else_at >= 0 { else_at } else { e }
      let (then_i32, then_i64, then_written) = gc_run_loop_prefix_range(
        instrs, w + 1, then_end, local_kinds, param_count,
        i32_state, i64_state, global_values, i64_global_values, i64_results,
        open_ends,
      )
      let (else_i32, else_i64, else_written) = if else_at >= 0 {
        gc_run_loop_prefix_range(
          instrs, else_at + 1, e, local_kinds, param_count,
          i32_state, i64_state, global_values, i64_global_values, i64_results,
          open_ends,
        )
      } else {
        (
          gc_run_copy_values(i32_state),
          gc_run_copy_values(i64_state),
          Array::make(n, false),
        )
      }
      let (merged_i32, merged_i64) = gc_run_loop_prefix_merge(
        local_kinds, i32_state, i64_state,
        then_i32, then_i64, then_written,
        else_i32, else_i64, else_written,
        else_at >= 0,
      )
      i32_state = merged_i32
      i64_state = merged_i64
      let mut t = 0
      while t < n {
        if then_written[t] || else_written[t] {
          written[t] = true
        }
        t = t + 1
      }
      w = e + 1
    } else {
      gc_run_loop_prefix_write(
        instrs, w, local_kinds, param_count, i32_state, i64_state,
        global_values, i64_global_values, i64_results, written,
      )
      w = w + 1
    }
  }
  (i32_state, i64_state, written)
}

///|
/// C45/C46/C47：直接调用点被至少一层 `loop` 包围，且从最内层循环头到
/// 调用点的指令为直线型或由嵌套 void `if`/`else` 臂组成的汇合前缀时，
/// 重建调用点的 i32/i64 局部已知值。循环体任意位置的写入都是循环携带值，
/// 先在循环头处失效；随后按前缀的写入顺序恢复。C46 起 void `if`/`else`
/// 两臂对同一局部写入相同已知值时在汇合点采用该值；无 `else` 的 void `if`
/// 在条件为假时保留汇合前的值，只有 then 臂写入该相同值才合并。C47 起
/// 汇合可以嵌套在多级 void `if` 中。参数一旦被写入即保持未观测。返回空
/// 数组表示调用点不在可分析的循环体前缀内。
fn gc_run_loop_prefix_values(
  instrs : Array[@wasm.Instr],
  call_index : Int,
  local_kinds : Array[Int],
  param_count : Int,
  caller_values : Array[Int64],
  caller_i64_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
  open_ends : Array[Int],
) -> (Array[Int64], Array[Int64]) {
  let mut innermost = -1
  let mut k = 0
  while k < call_index {
    if instrs[k].opcode == 0x03 && open_ends[k] > call_index {
      innermost = k
    }
    k = k + 1
  }
  if innermost < 0 {
    return ([], [])
  }
  if !gc_run_loop_prefix_shape_ok(
    instrs, innermost + 1, call_index, open_ends, 0,
  ) {
    return ([], [])
  }
  let i32_state = gc_run_copy_values(caller_values)
  let i64_state = gc_run_copy_values(caller_i64_values)
  let mut h = 0
  while h < call_index {
    if instrs[h].opcode == 0x03 && open_ends[h] > call_index {
      let mut w = h + 1
      while w < open_ends[h] {
        let op = instrs[w].opcode
        if op == 0x21 || op == 0x22 {
          match instrs[w].imm {
            @wasm.Imm::Idx(target) =>
              if target >= 0 && target < local_kinds.length() {
                i32_state[target] = -1L
                i64_state[target] = -1L
              }
            _ => ()
          }
        }
        w = w + 1
      }
    }
    h = h + 1
  }
  let (prefix_i32, prefix_i64, _) = gc_run_loop_prefix_range(
    instrs, innermost + 1, call_index, local_kinds, param_count,
    i32_state, i64_state, global_values, i64_global_values, i64_results,
    open_ends,
  )
  (prefix_i32, prefix_i64)
}

///|
/// 导出函数在该次调用中的已知参数值：C38 起 i32 参数取 0..2^31-1，i64
/// 参数取 0..2^63-1。数组按参数索引排列，-1 表示未知或不在支持域内
/// （非整数、缺失、非十进制或越界）。0 可以参与比较、算术与调用点传播，
/// 但用作循环初值或上界的位置仍由循环分析按未知拒绝。
fn gc_run_known_params(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  body_index : Int,
  arguments : Array[String],
) -> Array[Int64] {
  let kinds = gc_run_param_kinds(graph, m, body_index)
  let values : Array[Int64] = []
  let mut i = 0
  while i < kinds.length() {
    let mut value = -1L
    if i < arguments.length() {
      match gc_run_parse_i64(arguments[i]) {
        Some(parsed) =>
          if kinds[i] == 0x7f && parsed >= 0L && parsed <= 2147483647L {
            value = parsed
          } else if kinds[i] == 0x7e && parsed >= 0L &&
            parsed <= 9223372036854775807L {
            value = parsed
          }
        None => ()
      }
    }
    values.push(value)
    i = i + 1
  }
  values
}

///|
/// 实参窗口内一条指令的栈效果：(弹出, 压入)。`i32.const`、`i64.const`、
/// `local.get` 与 `global.get` 净压入一个值；`local.set` 净弹出一个值；
/// `local.tee` 弹出并压回同一个值；`i32.add` 到 `i32.rotr`（0x6A..0x78）
/// 的全部 i32 二元运算与 0x46..0x4F 的 i32 比较、`i64.add` 到 `i64.rotr`
/// （0x7C..0x8A）的全部 i64 二元运算与 0x51..0x5A 的 i64 比较弹两个压一个；
/// `i32.eqz`（0x45）、`i64.eqz`（0x50）、`i64.extend_i32_s/u`（0xAC/0xAD）
/// 与 `i64.extend8_s` 到 `i64.extend32_s`（0xC2..0xC4）弹一个压一个。
/// 其他操作码返回 (-1, -1)，表示不能作为实参窗口的一部分。
fn gc_run_arg_window_effect(op : Int) -> (Int, Int) {
  if op == 0x41 || op == 0x42 || op == 0x20 || op == 0x23 {
    (0, 1)
  } else if op == 0x21 {
    (1, 0)
  } else if op == 0x22 || op == 0x45 || op == 0x50 || op == 0xAC ||
    op == 0xAD || (op >= 0xC2 && op <= 0xC4) {
    (1, 1)
  } else if (op >= 0x46 && op <= 0x4F) || (op >= 0x51 && op <= 0x5A) ||
    (op >= 0x6A && op <= 0x78) || (op >= 0x7C && op <= 0x8A) {
    (2, 1)
  } else {
    (-1, -1)
  }
}

///|
/// i32 运算结果按 32 位环绕后只保留 0..2^31-1 的已知值；负值或大于
/// 2^31-1 的结果记为未知（-1）。C38 起已知值域包含 0：0 可以参与比较与
/// 算术并作为实参，但用作循环初值或上界的位置仍由循环分析按未知拒绝。
fn gc_run_wrap_i32(value : Int64) -> Int64 {
  let wrapped = value & 0xFFFFFFFFL
  if wrapped >= 0L && wrapped <= 2147483647L {
    wrapped
  } else {
    -1L
  }
}

///|
/// 模块全局索引空间的逐项已知 i32 值。导入全局没有初始化表达式，记为未知；
/// 定义全局按原始条目解析，只有不可变且初始化表达式恰为
/// `i32.const 0..2^31-1` 时才是已知值。索引顺序与 wasm 的全局索引空间
/// 一致：先导入，后定义。
fn gc_run_known_global_values(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
) -> Array[Int64] {
  let values : Array[Int64] = []
  let mut i = 0
  while i < m.imported_global_count() {
    values.push(-1L)
    i = i + 1
  }
  let blocked = gc_run_blocked_globals(graph, m)
  let imported = m.imported_global_count()
  let mut defined = 0
  for entry in m.globals {
    let index = imported + defined
    let allow_mutable = index >= 0 && index < blocked.length() &&
      !blocked[index]
    values.push(gc_run_global_entry_value(entry, allow_mutable))
    defined = defined + 1
  }
  values
}

///|
/// C65–C70：模块的函数体入口闭包前提。函数体出现间接调用（0x11、0x13）或
/// 函数引用调用（0x14、0x15）时前提失败；函数体出现 `ref.func`（0xD2）也
/// 失败。C66 起表既不导入也不导出且没有 `table.get`（0x25）时元素段保持
/// 惰性；C67 起没有元素段时表本身是惰性的，导入、导出与 `table.get` 都不再
/// 使前提失败；C68 起元素段存在且至少一张表被导出或导入时，元素段中的函数
/// 索引成为入口：宿主可经导出/导入的表读取并调用它们，模块也可用
/// `table.copy`/`table.init` 把私有表项搬进可访问表；此时 `table.get` 只读回
/// 这些元素函数或空引用，因此同样放行。C69 起元素段存在、没有可访问表但
/// 函数体执行 `table.get` 时，元素段函数索引同样成为入口：模块能读到的本
/// 模块函数引用只能是元素段目标，把全部目标设为入口即可覆盖它们经 funcref
/// 返回值或 funcref 全局的逃逸；`table.get` 读出的其余引用只能是空引用或
/// 宿主提供的引用。C70 起定义全局初始化表达式中的 `ref.func` 不再使前提
/// 失败，其目标成为入口：宿主可经导出的 funcref 全局或返回 funcref 的导出
/// 函数调用它们；全局初始化无法精确解析时仍按前提失败处理。C70 起元素表达式
/// 段接受 `global.get`，其值只能是已设为入口的全局 `ref.func` 目标、空引用或
/// 宿主提供的引用。元素段无法解析时按前提失败处理，保持全函数体扫描。
fn gc_run_has_element_section(m : @wasm.Module) -> Bool {
  for (id, payload) in m.passthrough {
    let _ = payload
    if id == 9 {
      return true
    }
  }
  false
}

///|
/// C68：至少一张表被导出（kind 0x01）或导入（kind 0x01）时，宿主持有该表，
/// 元素段写入其中的函数引用可由宿主读取并调用。
fn gc_run_table_is_host_accessible(m : @wasm.Module) -> Bool {
  for imp in m.imports {
    if imp.kind == b'\x01' {
      return true
    }
  }
  for e in m.exports {
    if e.kind == b'\x01' {
      return true
    }
  }
  false
}

///|
/// C69：任一函数体执行 `table.get`（0x25）时，模块可以读取私有表的元素
/// 函数引用。没有可访问表时，这些引用只能被丢弃、写回私有表，或经
/// funcref 返回值/全局逃逸；把元素段目标全部设为入口即可覆盖最后一种。
fn gc_run_table_reads(m : @wasm.Module) -> Bool {
  for body in m.codes {
    for ins in body.instrs {
      if ins.opcode == 0x25 {
        return true
      }
    }
  }
  false
}

///|
/// C68：元素段解析结果。`ok=false` 表示段结构不在支持下，调用方按前提
/// 失败处理；`values` 是段中出现的函数索引（含被动、声明与表达式段），
/// 重复项不合并。
priv struct GcRunElementTargets {
  ok : Bool
  values : Array[Int]
}

///|
fn gc_run_element_uleb32(r : @wasm.Reader) -> Int {
  let value = @wasm.read_uleb32(r) catch {
    _ => return -1
  }
  value.reinterpret_as_int()
}

///|
fn gc_run_skip_element_s33(r : @wasm.Reader) -> Bool {
  let mut i = 0
  while i < 5 {
    let byte = r.read_byte() catch {
      _ => return false
    }
    if (byte.to_int() & 0x80) == 0 {
      return true
    }
    i = i + 1
  }
  false
}

///|
/// 跳过元素段偏移表达式：接受 `i32.const`、`global.get` 与 C83 起
/// 0x6A..0x6C 的 i32 add/sub/mul。元素偏移类型是 i32，i64 操作与其他
/// 操作码按解析失败返回，调用方回退为全函数体扫描。
fn gc_run_skip_element_offset(r : @wasm.Reader) -> Bool {
  while true {
    let op = r.read_byte() catch {
      _ => return false
    }
    let opcode = op.to_int()
    if opcode == 0x0B {
      return true
    } else if opcode == 0x41 {
      let _ = @wasm.read_sleb32(r) catch {
        _ => return false
      }
    } else if opcode == 0x23 {
      let _ = @wasm.read_uleb32(r) catch {
        _ => return false
      }
    } else if opcode == 0x6A || opcode == 0x6B || opcode == 0x6C {
      ()
    } else {
      return false
    }
  }
  false
}

///|
fn gc_run_skip_element_kind(r : @wasm.Reader) -> Bool {
  let kind = r.read_byte() catch {
    _ => return false
  }
  kind.to_int() == 0x00
}

///|
fn gc_run_skip_element_reftype(r : @wasm.Reader) -> Bool {
  let byte = r.read_byte() catch {
    _ => return false
  }
  let value = byte.to_int()
  if value == 0x70 || value == 0x6F {
    true
  } else if value == 0x63 || value == 0x64 {
    gc_run_skip_element_s33(r)
  } else {
    false
  }
}

///|
fn gc_run_element_funcs(
  r : @wasm.Reader,
  values : Array[Int],
  expressions : Bool,
) -> Bool {
  let count = gc_run_element_uleb32(r)
  if count < 0 {
    return false
  }
  let mut i = 0
  while i < count {
    if expressions {
      let op = r.read_byte() catch {
        _ => return false
      }
      let opcode = op.to_int()
      if opcode == 0xD2 {
        let index = gc_run_element_uleb32(r)
        if index < 0 {
          return false
        }
        values.push(index)
      } else if opcode == 0xD0 {
        if !gc_run_skip_element_s33(r) {
          return false
        }
      } else if opcode == 0x23 {
        let index = gc_run_element_uleb32(r)
        if index < 0 {
          return false
        }
      } else {
        return false
      }
      let end = r.read_byte() catch {
        _ => return false
      }
      if end.to_int() != 0x0B {
        return false
      }
    } else {
      let index = gc_run_element_uleb32(r)
      if index < 0 {
        return false
      }
      values.push(index)
    }
    i = i + 1
  }
  true
}

///|
/// C68：扫描元素节载荷，收集全部段中的函数索引。索引式段（flags 0–3）
/// 直接读取函数索引向量；表达式段（flags 4–7）读取 `ref.func` 索引、跳过
/// `ref.null`，C70 起还接受 `global.get`（其值只能是已作为入口的全局
/// `ref.func` 目标、空引用或宿主提供的引用，因此不追加函数索引）。偏移
/// 表达式只接受 `i32.const` 与 `global.get`，元素类型接受 `funcref`、
/// `externref` 与 `ref null`/`ref` 加堆类型；其他结构按解析失败返回。
/// C96：表达式段中的 GC 构造指令（0xFB 前缀）与 GC 堆类型在模块解码层
/// 已按 LF-E002 拒绝（`skip_const_expr_abs` 与 `check_reftype_byte`），
/// 不会到达这里；解析器只接受上述三种引用构造，其余可解码表达式
/// （数值常量、`block` 等）仍按解析失败返回，入口闭包回退为全函数体
/// 扫描。逐类边界与外部校验差分见 `docs/GC-PHASE-C96-BASELINE.md`。
fn gc_run_element_targets(m : @wasm.Module) -> GcRunElementTargets {
  let values : Array[Int] = []
  let mut payload = b""
  let mut found = false
  for (id, bytes) in m.passthrough {
    if id == 9 {
      payload = bytes
      found = true
    }
  }
  if !found {
    return { ok: true, values: values }
  }
  let r = @wasm.Reader::new(payload)
  let count = gc_run_element_uleb32(r)
  if count < 0 {
    return { ok: false, values: values }
  }
  let mut i = 0
  while i < count {
    let flags = gc_run_element_uleb32(r)
    if flags < 0 {
      return { ok: false, values: values }
    }
    let mut ok = true
    if flags == 0 {
      ok = gc_run_skip_element_offset(r) &&
        gc_run_element_funcs(r, values, false)
    } else if flags == 1 {
      ok = gc_run_skip_element_kind(r) &&
        gc_run_element_funcs(r, values, false)
    } else if flags == 2 {
      let table_index = gc_run_element_uleb32(r)
      ok = table_index >= 0 && gc_run_skip_element_offset(r) &&
        gc_run_skip_element_kind(r) && gc_run_element_funcs(r, values, false)
    } else if flags == 3 {
      ok = gc_run_skip_element_kind(r) &&
        gc_run_element_funcs(r, values, false)
    } else if flags == 4 {
      ok = gc_run_skip_element_offset(r) &&
        gc_run_element_funcs(r, values, true)
    } else if flags == 5 {
      ok = gc_run_skip_element_reftype(r) &&
        gc_run_element_funcs(r, values, true)
    } else if flags == 6 {
      let table_index = gc_run_element_uleb32(r)
      ok = table_index >= 0 && gc_run_skip_element_offset(r) &&
        gc_run_skip_element_reftype(r) &&
        gc_run_element_funcs(r, values, true)
    } else if flags == 7 {
      ok = gc_run_skip_element_reftype(r) &&
        gc_run_element_funcs(r, values, true)
    } else {
      ok = false
    }
    if !ok {
      return { ok: false, values: values }
    }
    i = i + 1
  }
  if !r.at_end() {
    return { ok: false, values: values }
  }
  { ok: true, values: values }
}

///|
/// C70：定义全局初始化表达式中的 `ref.func` 目标。模块解码器只放行
/// `end`、`i32.const`/`i64.const`/`f32.const`/`f64.const`、`global.get`、
/// `ref.null` 与 `ref.func`，这里按同一结构精确跳过立即数并收集 `ref.func`
/// 索引。条目原始字节不含 0xD2 时无需解析；含 0xD2 但结构不符合时返回
/// `ok=false`，调用方按前提失败处理。
priv struct GcRunGlobalRefTargets {
  ok : Bool
  values : Array[Int]
}

///|
fn gc_run_global_entry_has_d2(entry : Bytes) -> Bool {
  let mut i = 0
  while i < entry.length() {
    if entry[i].to_int() == 0xD2 {
      return true
    }
    i = i + 1
  }
  false
}

///|
fn gc_run_global_ref_targets(m : @wasm.Module) -> GcRunGlobalRefTargets {
  let values : Array[Int] = []
  for entry in m.globals {
    if gc_run_global_entry_has_d2(entry) {
      let r = @wasm.Reader::new(entry)
      let type_byte = r.read_byte() catch {
        _ => return { ok: false, values: values }
      }
      let type_code = type_byte.to_int()
      if type_code == 0x63 || type_code == 0x64 {
        if !gc_run_skip_element_s33(r) {
          return { ok: false, values: values }
        }
      }
      let _ = r.read_byte() catch {
        _ => return { ok: false, values: values }
      }
      let mut ended = false
      while !ended {
        let op = r.read_byte() catch {
          _ => return { ok: false, values: values }
        }
        let opcode = op.to_int()
        if opcode == 0x0B {
          ended = true
        } else if opcode == 0x41 {
          let _ = @wasm.read_sleb32(r) catch {
            _ => return { ok: false, values: values }
          }
        } else if opcode == 0x42 {
          let _ = @wasm.read_sleb64(r) catch {
            _ => return { ok: false, values: values }
          }
        } else if opcode == 0x43 {
          let _ = r.read_bytes(4) catch {
            _ => return { ok: false, values: values }
          }
        } else if opcode == 0x44 {
          let _ = r.read_bytes(8) catch {
            _ => return { ok: false, values: values }
          }
        } else if opcode == 0x23 {
          let index = gc_run_element_uleb32(r)
          if index < 0 {
            return { ok: false, values: values }
          }
        } else if opcode == 0xD0 {
          if !gc_run_skip_element_s33(r) {
            return { ok: false, values: values }
          }
        } else if opcode == 0xD2 {
          let index = gc_run_element_uleb32(r)
          if index < 0 {
            return { ok: false, values: values }
          }
          values.push(index)
        } else if opcode == 0x02 || opcode == 0x03 || opcode == 0x04 {
          let _ = r.read_byte() catch {
            _ => return { ok: false, values: values }
          }
        } else {
          return { ok: false, values: values }
        }
      }
      if !r.at_end() {
        return { ok: false, values: values }
      }
    }
  }
  { ok: true, values: values }
}

///|
/// C91：定义表初始化表达式中的 `ref.func` 目标。带初始化表达式的表按
/// `0x40 0x00`、元素类型、limits、初始化表达式的顺序编码。这里按同一结构
/// 跳过表项与立即数并收集 `ref.func` 索引。初始化表达式里的 `global.get`
/// 只能引用导入全局（定义全局在该位置不可见），其值不可能是本模块函数，
/// 因此不追加函数索引。结构不符合时返回 `ok=false`，调用方按前提失败
/// 处理。
priv struct GcRunTableRefTargets {
  ok : Bool
  values : Array[Int]
}

///|
/// 跳过一个常量表达式并收集其中的 `ref.func` 索引；接受集合与
/// `gc_run_global_ref_targets` 的全局初始化表达式相同。模块解码器还会
/// 跳过带块类型的 `block`/`loop`/`if` 与 0xCC，这里不接受它们：返回
/// `false` 使前提失败，回退为全函数体扫描。C96 起 GC 构造与转换操作码
/// 在常量表达式扫描处保持 LF-E002，本函数不增加类别。
fn gc_run_table_init_targets(
  r : @wasm.Reader,
  values : Array[Int],
) -> Bool {
  let mut ended = false
  while !ended {
    let op = r.read_byte() catch {
      _ => return false
    }
    let opcode = op.to_int()
    if opcode == 0x0B {
      ended = true
    } else if opcode == 0x41 {
      let _ = @wasm.read_sleb32(r) catch {
        _ => return false
      }
    } else if opcode == 0x42 {
      let _ = @wasm.read_sleb64(r) catch {
        _ => return false
      }
    } else if opcode == 0x43 {
      let _ = r.read_bytes(4) catch {
        _ => return false
      }
    } else if opcode == 0x44 {
      let _ = r.read_bytes(8) catch {
        _ => return false
      }
    } else if opcode == 0x23 {
      let index = gc_run_element_uleb32(r)
      if index < 0 {
        return false
      }
    } else if opcode == 0xD0 {
      if !gc_run_skip_element_s33(r) {
        return false
      }
    } else if opcode == 0xD2 {
      let index = gc_run_element_uleb32(r)
      if index < 0 {
        return false
      }
      values.push(index)
    } else {
      return false
    }
  }
  true
}

///|
/// 读取一个 limits（flags 单字节字面量与 min，flags 为 1 时再有 max），
/// 与模块解码器的 `read_table_limits` 使用同一结构。
fn gc_run_skip_table_limits(r : @wasm.Reader) -> Bool {
  let flags = r.read_byte() catch {
    _ => return false
  }
  let value = flags.to_int()
  if value != 0 && value != 1 {
    return false
  }
  if gc_run_element_uleb32(r) < 0 {
    return false
  }
  if value == 1 && gc_run_element_uleb32(r) < 0 {
    return false
  }
  true
}

///|
/// C91：扫描表节载荷，收集全部带初始化表达式的表中的 `ref.func` 索引。
/// 导入表没有初始化表达式，不在此列；不带初始化表达式的定义表只占
/// 表项。元素类型与 limits 的接受范围与元素段解析一致。
fn gc_run_table_ref_targets(m : @wasm.Module) -> GcRunTableRefTargets {
  let values : Array[Int] = []
  for (id, bytes) in m.passthrough {
    if id == 4 {
      let r = @wasm.Reader::new(bytes)
      let count = gc_run_element_uleb32(r)
      if count < 0 {
        return { ok: false, values: values }
      }
      let mut i = 0
      while i < count {
        // 表项结构与模块解码器的 `validate_tables` 相同：首字节为 0x40 时
        // 是带初始化表达式的表（0x40、保留字节 0x00、reftype、limits、
        // 初始化表达式），否则首字节本身就是 reftype。
        let has_init = match r.peek_byte() {
          Some(b) => b.to_int() == 0x40
          None => return { ok: false, values: values }
        }
        if has_init {
          let _ = r.read_byte() catch {
            _ => return { ok: false, values: values }
          }
          let reserved = r.read_byte() catch {
            _ => return { ok: false, values: values }
          }
          if reserved.to_int() != 0 {
            return { ok: false, values: values }
          }
        }
        if !gc_run_skip_element_reftype(r) {
          return { ok: false, values: values }
        }
        if !gc_run_skip_table_limits(r) {
          return { ok: false, values: values }
        }
        if has_init &&
          !gc_run_table_init_targets(r, values) {
          return { ok: false, values: values }
        }
        i = i + 1
      }
      if !r.at_end() {
        return { ok: false, values: values }
      }
    }
  }
  { ok: true, values: values }
}

///|
fn gc_run_function_entries_are_closed(m : @wasm.Module) -> Bool {
  let has_elements = gc_run_has_element_section(m)
  let accessible = gc_run_table_is_host_accessible(m)
  let element_entries = has_elements &&
    (accessible || gc_run_table_reads(m))
  let table_entries = accessible || gc_run_table_reads(m)
  for body in m.codes {
    for ins in body.instrs {
      let op = ins.opcode
      if op == 0x11 || op == 0x13 || op == 0x14 || op == 0x15 || op == 0xD2 {
        return false
      }
    }
  }
  if !gc_run_global_ref_targets(m).ok {
    return false
  }
  if element_entries && !gc_run_element_targets(m).ok {
    return false
  }
  if table_entries && !gc_run_table_ref_targets(m).ok {
    return false
  }
  true
}

///|
/// C65：定义函数体是否可能执行的闭包。入口是全部函数导出（kind 0x00）与
/// start；C68 起，元素段存在且至少一张表被导出或导入时，元素段中的函数
/// 索引也是入口；C69 起，没有可访问表但函数体执行 `table.get` 时，元素段
/// 函数索引同样是入口；C70 起，定义全局初始化表达式中的 `ref.func` 目标
/// 也是入口（宿主可经导出的 funcref 全局或返回 funcref 的导出函数调用
/// 它们）；C91 起，表初始化表达式中的 `ref.func` 目标在同样的表可访问或
/// 被 `table.get` 读取的条件下也是入口，与元素段目标同等对待。从入口沿
/// 直接 `call`（0x10）与直接 `return_call`（0x12）的目标
/// 继续扩展。返回值按代码节下标（即定义函数下标减去导入函数数）排列；
/// `gc_run_function_entries_are_closed` 不成立时全部为 true，保持全函数
/// 扫描。未进入闭包的定义函数体不会执行，其 `global.set` 不阻止全局。
fn gc_run_reachable_functions(m : @wasm.Module) -> Array[Bool] {
  let imported = m.imported_func_count()
  let bodies = m.codes.length()
  let closed = gc_run_function_entries_are_closed(m)
  let reachable : Array[Bool] = []
  let mut i = 0
  while i < bodies {
    reachable.push(!closed)
    i = i + 1
  }
  if !closed {
    return reachable
  }
  let total = imported + bodies
  for e in m.exports {
    if e.kind == b'\x00' && e.index >= imported && e.index < total {
      reachable[e.index - imported] = true
    }
  }
  match m.start {
    Some(index) =>
      if index >= imported && index < total {
        reachable[index - imported] = true
      }
    None => ()
  }
  if gc_run_has_element_section(m) &&
    (gc_run_table_is_host_accessible(m) || gc_run_table_reads(m)) {
    let targets = gc_run_element_targets(m)
    for target in targets.values {
      if target >= imported && target < total {
        reachable[target - imported] = true
      }
    }
  }
  // C91：表初始化表达式放入定义表的函数引用与元素段目标同等对待。表被
  // 导出或导入时宿主持有该表，可以读取并调用该引用；私有表被 `table.get`
  // 读取时引用可能经 funcref 返回值或全局逃逸。
  if gc_run_table_is_host_accessible(m) || gc_run_table_reads(m) {
    let init_targets = gc_run_table_ref_targets(m)
    for target in init_targets.values {
      if target >= imported && target < total {
        reachable[target - imported] = true
      }
    }
  }
  let global_refs = gc_run_global_ref_targets(m)
  for target in global_refs.values {
    if target >= imported && target < total {
      reachable[target - imported] = true
    }
  }
  let mut changed = true
  while changed {
    changed = false
    let mut c = 0
    while c < bodies {
      if reachable[c] {
        for ins in m.codes[c].instrs {
          if ins.opcode == 0x10 || ins.opcode == 0x12 {
            match ins.imm {
              @wasm.Imm::Idx(target) =>
                if target >= imported && target < total &&
                  !reachable[target - imported] {
                  reachable[target - imported] = true
                  changed = true
                }
              _ => ()
            }
          }
        }
      }
      c = c + 1
    }
  }
  reachable
}

///|
/// 全局索引空间中不能按常量初始值使用的定义全局。C51 起，可变全局只要
/// 没有被任何函数体的 `global.set`（0x24）写入、也没有以全局导出
/// （kind 0x03）暴露给宿主，就仍是常量。C52 起，紧邻 `global.set` 之前的
/// 常量写入者若与初始化常量同值同类型，该写入不阻止全局；C53 起该写入者
/// 可以是折叠出同值的纯常量算术表达式；C54 起写入窗口的 `local.get` 叶子
/// 还可以读取同一直线段内最近一次 `local.set`/`local.tee` 写入的折叠值，
/// 或入口直线段内最早一次且全部写入同值的同类写入，C57 起写入窗口的
/// `global.get` 还可读取常量初始化的不可变定义全局。
/// C58 起，未被导出的定义可变全局先按初始化值假定为常量，再按最大不动点
/// 逐轮移除写入不能折叠回初始化值的条目：读取其他假定常量的可变全局可以
/// 继续成立，自引用与同值互引用在每一处写入都写回初始化值时保持常量；
/// 被移除的条目立即变为未知，后续轮次的写入判定据此失效。写入值不同或
/// 无法确认时仍阻止。C59 起写入扫描跳过函数体内确定不可达的指令（见
/// `gc_run_reachable_instrs`），C60 起字面常量条件的未执行 `if` 臂同样跳过，
/// C61 起字面非 0 条件的 `br_if` 之后的同层指令也跳过；C64 起条件窗口的
/// `global.get` 叶子可读取不可变、字面初始化定义全局的已知值（条件数组在
/// 不动点之前固定，不随可变全局的假定常量变化）；C65 起，入口闭包（全部
/// 函数导出、start 与直接调用闭包）之外的定义函数体的写入也不计入扫描，
/// 表、元素段、导入表、间接调用或 `ref.func` 存在时仍按全函数扫描；其余
/// 写入仍全部覆盖；导出项一律阻止；导入全局没有初始化表达式，由调用方
/// 直接记为未知。C72 起条件窗口的 `local.get` 还可读取本函数的入口常量
/// 局部（见 `gc_run_stable_local_values`）。C72 至 C80 条件数组按语法写入
/// 扫描排除被写过的可变全局；C81 起改为外层最大不动点：未被导出的常量
/// 初始化可变定义全局先以折叠初始常量进入条件数组，每轮用当前 blocked 集
/// 重建已知与条件数组并重算各函数体的可达图，内层写入不动点只增 blocked；
/// 条件收窄因而可以排除针对自身或其他假定常量全局的写入，任一收窄后仍
/// 可达的异值写入都会阻止该全局并在下一轮把它逐出条件数组，blocked 不再
/// 增长时得到的常量假设自洽。
fn gc_run_blocked_globals(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
) -> Array[Bool] {
  let total = m.imported_global_count() + m.globals.length()
  let blocked : Array[Bool] = []
  let mut i = 0
  while i < total {
    blocked.push(false)
    i = i + 1
  }
  for e in m.exports {
    if e.kind == b'\x03' && e.index >= 0 && e.index < total {
      blocked[e.index] = true
    }
  }
  let reachable_functions = gc_run_reachable_functions(m)
  let imported = m.imported_global_count()
  let constant_i64_results = gc_run_constant_i64_results(
    graph, m, m.imported_func_count(), m.codes.length(),
  )
  let calls = gc_run_call_context(graph, m)
  let mut changed = true
  while changed {
    changed = false
    let known_i32 : Array[Int64] = []
    let known_i64 : Array[Int64] = []
    let condition_i32 : Array[Int64] = []
    let condition_i64 : Array[Int64] = []
    let mut g = 0
    while g < total {
      known_i32.push(-1L)
      known_i64.push(-1L)
      condition_i32.push(-1L)
      condition_i64.push(-1L)
      g = g + 1
    }
    let mut d = 0
    while d < m.globals.length() {
      let entry = m.globals[d]
      let index = imported + d
      if entry.length() >= 2 && entry[1].to_int() == 0x00 {
        let i32_value = gc_run_global_entry_value(entry, false)
        let i64_value = gc_run_i64_global_entry_value(entry, false)
        known_i32[index] = i32_value
        known_i64[index] = i64_value
        condition_i32[index] = i32_value
        condition_i64[index] = i64_value
      } else if entry.length() >= 2 && entry[1].to_int() == 0x01 &&
        index >= 0 && index < blocked.length() && !blocked[index] {
        known_i32[index] = gc_run_global_entry_value(entry, true)
        known_i64[index] = gc_run_i64_global_entry_value(entry, true)
        condition_i32[index] = known_i32[index]
        condition_i64[index] = known_i64[index]
      }
      d = d + 1
    }
    let reachable_codes : Array[Array[Bool]] = []
    let no_stable_i32 : Array[Int64] = []
    let no_stable_i64 : Array[Int64] = []
    let mut r = 0
    while r < m.codes.length() {
      let instrs = m.codes[r].instrs
      let param_count = gc_run_param_count(graph, m, r)
      let local_kinds = if param_count >= 0 {
        gc_run_local_kinds(graph, m, r)
      } else {
        []
      }
      let seed_param_count = if param_count >= 0 { param_count } else { 0 }
      let first_at = gc_run_first_control_index(instrs)
      let (entry_i32, entry_i64) = gc_run_entry_local_values(
        instrs, condition_i32, condition_i64, local_kinds, seed_param_count,
        constant_i64_results, calls,
      )
      let condition_reach = gc_run_reachable_instrs_at(
        instrs, no_stable_i32, no_stable_i64, condition_i32, condition_i64,
        first_at, entry_i32, entry_i64, constant_i64_results, calls,
      )
      let (stable_i32, stable_i64) = gc_run_stable_local_values(
        instrs, condition_i32, condition_i64, entry_i32, entry_i64,
        condition_reach, local_kinds, seed_param_count, constant_i64_results,
        calls,
      )
      reachable_codes.push(
        gc_run_reachable_instrs_at(
          instrs, stable_i32, stable_i64, condition_i32, condition_i64,
          first_at, entry_i32, entry_i64, constant_i64_results, calls,
        ),
      )
      r = r + 1
    }
    let mut round_changed = true
    while round_changed {
      round_changed = false
      let mut c = 0
      while c < m.codes.length() {
        let instrs = m.codes[c].instrs
        let reachable = reachable_codes[c]
        let body_reachable = c >= 0 && c < reachable_functions.length() &&
          reachable_functions[c]
        let mut j = 0
        while j < instrs.length() {
          let ins = instrs[j]
          if body_reachable && ins.opcode == 0x24 && reachable[j] {
            match ins.imm {
              @wasm.Imm::Idx(value) =>
                if value >= imported && value < total && !blocked[value] {
                  let entry = m.globals[value - imported]
                  let mutable = entry.length() >= 2 && entry[1].to_int() == 0x01
                  if mutable {
                    let same = j > 0 &&
                      gc_run_global_write_keeps_constant(
                        instrs, j - 1, entry, known_i32, known_i64,
                        constant_i64_results,
                      )
                    if !same {
                      blocked[value] = true
                      known_i32[value] = -1L
                      known_i64[value] = -1L
                      changed = true
                      round_changed = true
                    }
                  }
                }
              _ => ()
            }
          }
          j = j + 1
        }
        c = c + 1
      }
    }
  }
  blocked
}

///|
/// 一次 `global.set` 之前的写入表达式窗口起点：从 `last` 向前按栈效果收集
/// 恰好一个值。C53 起允许 `i32.const`/`i64.const`、`i32.eqz`/`i64.eqz`、
/// 0x46..0x4F 与 0x51..0x5A 的 i32/i64 比较、0x6A..0x78 与 0x7C..0x8A 的
/// i32/i64 二元运算；C54 起 `local.get`（0x20）也是取值叶子，其值由同一直线
/// 段内最近一次 `local.set`/`local.tee` 的窗口提供，C55 起还可由入口直线段内
/// 最早一次同值写入的窗口提供；C57 起常量初始化的不可变定义全局的
/// `global.get`（0x23）也是取值叶子；C58 起已知表还包括按最大不动点证明为
/// 常量的可变定义全局，读取它们的 `global.get` 同样是取值叶子。C92 起直接
/// 调用（0x10）在 `constant_i64_results` 给出被调函数的已知结果时也是取值
/// 叶子（零参数、返回 i64、只依赖常量来源，见 `gc_run_constant_i64_results`）；
/// C92 同一批次把 `i32.wrap_i64`（0xA7）加入单目运算，窗口因此可以消费已知
/// i64 调用结果包裹后的 i32 值。其他操作码（局部/全局写入、未知结果的调用、
/// 未列出的转换、控制流）都返回 -1。
fn gc_run_write_expression_start(
  instrs : Array[@wasm.Instr],
  last : Int,
  constant_i64_results : Array[Int64],
) -> Int {
  if last < 0 || last >= instrs.length() {
    return -1
  }
  let mut i = last
  let mut need = 1
  while need > 0 {
    if i < 0 {
      return -1
    }
    let op = instrs[i].opcode
    if op == 0x41 || op == 0x42 || op == 0x20 || op == 0x23 {
      need = need - 1
    } else if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if gc_run_direct_i64_result_at(constant_i64_results, target) >= 0L {
        need = need - 1
      } else {
        return -1
      }
    } else if op == 0x45 || op == 0x50 || op == 0xA7 {
      ()
    } else if (op >= 0x46 && op <= 0x4F) || (op >= 0x51 && op <= 0x5A) ||
      (op >= 0x6A && op <= 0x78) || (op >= 0x7C && op <= 0x8A) {
      need = need + 1
    } else {
      return -1
    }
    i = i - 1
  }
  i + 1
}

///|
/// 写入表达式窗口的已知值：返回 `(值, 类型)`，类型 1 为 i32、0 为 i64。
/// 窗口内每个常量与中间值都必须在非负已知值域（i32 为 0..2^31-1，i64 为
/// 0..2^63-1）；二元运算与比较沿用 `gc_run_i32_binop`/`gc_run_i64_binop` 与
/// 两个比较函数的折叠规则；`local.get` 读取 `gc_run_local_value_before`
/// 给出的同段写入值或入口全部同值写入的折叠值；C57 起 `global.get` 读取
/// 常量初始化的不可变定义全局；C92 起直接调用按 `constant_i64_results`
/// 读取常量来源的已知 i64 结果，`i32.wrap_i64`（0xA7）把已知 i64 值按 32 位
/// 环绕后压成 i32（只保留非负结果），`i64.eqz` 与 i64 比较把结果类型改成
/// i32。任一中间值未知、栈效果不符或 `depth` 超过 64 时返回 `(-1, -1)`。
fn gc_run_write_expression_value(
  instrs : Array[@wasm.Instr],
  last : Int,
  depth : Int,
  known_i32 : Array[Int64],
  known_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
) -> (Int64, Int) {
  if depth > 64 {
    return (-1L, -1)
  }
  let start = gc_run_write_expression_start(instrs, last, constant_i64_results)
  if start < 0 {
    return (-1L, -1)
  }
  let stack : Array[Int64] = []
  let kinds : Array[Int] = []
  let mut sp = 0
  let mut failed = false
  let mut k = start
  while k <= last && !failed {
    let op = instrs[k].opcode
    if op == 0x41 {
      match instrs[k].imm {
        @wasm.Imm::I32(value) => {
          let value = gc_run_wrap_i32(value.to_int64())
          if value < 0L {
            failed = true
          } else {
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          }
        }
        _ => failed = true
      }
    } else if op == 0x42 {
      match instrs[k].imm {
        @wasm.Imm::I64(value) =>
          if value < 0L {
            failed = true
          } else {
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 0
            } else {
              kinds.push(0)
            }
            sp = sp + 1
          }
        _ => failed = true
      }
    } else if op == 0x20 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) => {
          let (value, kind) = gc_run_local_value_before(
            instrs, k - 1, source, depth + 1, known_i32, known_i64,
            constant_i64_results,
          )
          if value < 0L || (kind != 0 && kind != 1) {
            failed = true
          } else {
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = kind
            } else {
              kinds.push(kind)
            }
            sp = sp + 1
          }
        }
        _ => failed = true
      }
    } else if op == 0x23 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) =>
          if source >= 0 && source < known_i32.length() &&
            known_i32[source] >= 0L {
            let value = known_i32[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          } else if source >= 0 && source < known_i64.length() &&
            known_i64[source] >= 0L {
            let value = known_i64[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 0
            } else {
              kinds.push(0)
            }
            sp = sp + 1
          } else {
            failed = true
          }
        _ => failed = true
      }
    } else if op == 0x10 {
      let target = match instrs[k].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let value = gc_run_direct_i64_result_at(constant_i64_results, target)
      if value < 0L {
        failed = true
      } else {
        if sp < stack.length() {
          stack[sp] = value
        } else {
          stack.push(value)
        }
        if sp < kinds.length() {
          kinds[sp] = 0
        } else {
          kinds.push(0)
        }
        sp = sp + 1
      }
    } else if op == 0x45 {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        stack[sp - 1] = if stack[sp - 1] == 0L { 1L } else { 0L }
      }
    } else if op == 0x50 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        stack[sp - 1] = if stack[sp - 1] == 0L { 1L } else { 0L }
        kinds[sp - 1] = 1
      }
    } else if op == 0xA7 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        let value = gc_run_wrap_i32(stack[sp - 1])
        if value < 0L {
          failed = true
        } else {
          stack[sp - 1] = value
          kinds[sp - 1] = 1
        }
      }
    } else if op >= 0x46 && op <= 0x4F {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_compare(op, a, b)
      }
    } else if op >= 0x51 && op <= 0x5A {
      if sp < 2 || kinds[sp - 1] != 0 || kinds[sp - 2] != 0 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i64_compare(op, a, b)
        kinds[sp - 1] = 1
      }
    } else if op >= 0x6A && op <= 0x78 {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_binop(op, a, b)
      }
    } else if op >= 0x7C && op <= 0x8A {
      if sp < 2 || kinds[sp - 1] != 0 || kinds[sp - 2] != 0 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i64_binop(op, a, b)
      }
    } else {
      failed = true
    }
    k = k + 1
  }
  if failed || sp != 1 || stack[0] < 0L {
    return (-1L, -1)
  }
  (stack[0], kinds[0])
}

///|
/// 同一直线段内 `local.get` 读取的最近一次写入值：从 `last` 向前扫描，
/// 目标局部的 `local.set`/`local.tee` 用其写前窗口求值；0x00、0x02..0x0F
/// 与 0x12..0x15 的控制流停止同段扫描；调用与其他指令不改变帧内局部，继续
/// 向前。没有同段写入时回退到 C55/C56 的跨段规则：入口直线段内最早一次
/// 写入且全部写入同值（见 `gc_run_entry_local_value`）仍然生效；没有该写入
/// 时返回未知。C92 起写入窗口内的直接调用按 `constant_i64_results` 读取
/// 常量来源的已知结果。
fn gc_run_local_value_before(
  instrs : Array[@wasm.Instr],
  last : Int,
  source : Int,
  depth : Int,
  known_i32 : Array[Int64],
  known_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
) -> (Int64, Int) {
  if depth > 64 {
    return (-1L, -1)
  }
  let mut i = last
  while i >= 0 {
    let op = instrs[i].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[i].imm {
        @wasm.Imm::Idx(target) =>
          if target == source {
            return gc_run_write_expression_value(
              instrs, i - 1, depth + 1, known_i32, known_i64,
              constant_i64_results,
            )
          }
        _ => ()
      }
    } else if op == 0x00 || (op >= 0x02 && op <= 0x0F) ||
      (op >= 0x12 && op <= 0x15) {
      break
    }
    i = i - 1
  }
  gc_run_entry_local_value(
    instrs, last + 1, source, depth, known_i32, known_i64,
    constant_i64_results,
  )
}

///|
/// 跨控制流仍成立的局部来源：`read` 处的 `local.get` 读取入口直线段内最早
/// 一次 `local.set`/`local.tee` 的折叠值，并要求函数体对同一局部的每一次
/// 写入都折叠出同一 `(值, 类型)`。入口直线段是该函数首个控制流指令
/// （0x00、0x02..0x0F、0x12..0x15）之前的前缀；入口写入必须早于 `read`，
/// 因此任何到达 `read` 的路径都先执行该写入，之后无论执行哪一次同值写入
/// 都不会改变该值。调用不改变当前帧局部，可以穿过。没有入口写入、入口
/// 写入晚于读取，或任一次写入折叠值不同/未知时返回未知。C59 起
/// `gc_run_reachable_instrs` 判定为不可达的写入不计入“全部写入”，
/// 因为它们在任何执行路径上都不会发生；C60 起字面常量条件的未执行
/// `if` 臂、C61 起字面非 0 条件的 `br_if` 之后指令也由该函数标记为不可达。
/// C64 的不可变全局条件、C72 的无写入可变全局与入口常量局部条件只用于
/// `gc_run_blocked_globals` 的写入扫描；本函数没有模块上下文，向可达性
/// 传入空的条件与入口常量局部数组，`global.get` 与 `local.get` 条件保持
/// 未知。C92 起写入窗口内的直接调用按 `constant_i64_results` 读取常量来源
/// 的已知结果。
fn gc_run_entry_local_value(
  instrs : Array[@wasm.Instr],
  read : Int,
  source : Int,
  depth : Int,
  known_i32 : Array[Int64],
  known_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
) -> (Int64, Int) {
  if depth > 64 {
    return (-1L, -1)
  }
  let n = instrs.length()
  let no_stable_i32 : Array[Int64] = []
  let no_stable_i64 : Array[Int64] = []
  let no_condition_i32 : Array[Int64] = []
  let no_condition_i64 : Array[Int64] = []
  let reachable = gc_run_reachable_instrs(
    instrs, no_stable_i32, no_stable_i64, no_condition_i32, no_condition_i64,
  )
  let mut entry_end = n
  let mut i = 0
  while i < n && entry_end == n {
    let op = instrs[i].opcode
    if op == 0x00 || (op >= 0x02 && op <= 0x0F) ||
      (op >= 0x12 && op <= 0x15) {
      entry_end = i
    } else {
      i = i + 1
    }
  }
  let mut entry_write = -1
  let mut j = 0
  while j < n {
    let op = instrs[j].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[j].imm {
        @wasm.Imm::Idx(target) =>
          if target == source && j < entry_end && reachable[j] &&
            entry_write < 0 {
            entry_write = j
          }
        _ => ()
      }
    }
    j = j + 1
  }
  if entry_write < 0 || entry_write >= read {
    return (-1L, -1)
  }
  let (value, kind) = gc_run_write_expression_value(
    instrs, entry_write - 1, depth + 1, known_i32, known_i64,
    constant_i64_results,
  )
  if value < 0 {
    return (-1L, -1)
  }
  let mut k = 0
  while k < n {
    let op = instrs[k].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target == source && k != entry_write && reachable[k] {
            let (other, other_kind) = gc_run_write_expression_value(
              instrs, k - 1, depth + 1, known_i32, known_i64,
              constant_i64_results,
            )
            if other < 0 || other != value || other_kind != kind {
              return (-1L, -1)
            }
          }
        _ => ()
      }
    }
    k = k + 1
  }
  (value, kind)
}

///|
/// 定义的可变全局条目在一次 `global.set` 之下是否仍等于初始化常量。C52
/// 起，紧邻写入之前的单个同类型同值常量不阻止；C53 起写入者可折叠纯常量
/// 表达式；C54 起窗口的 `local.get` 叶子还可以读取同一直线段内最近一次
/// `local.set`/`local.tee` 的折叠值，C55 起还可读取入口直线段内最早一次、
/// 全部写入同值的写入，C57 起还可读取常量初始化的不可变定义全局，C58 起
/// 还可读取按最大不动点证明为常量的可变定义全局。未证明为常量的可变全局
/// 读取、调用、异值写入、不可变目标条目与未知初始化都返回假，由调用方将
/// 全局记为未知。C92 起写入值是常量来源已知结果的直接调用时同样参与折叠；
/// 依赖可变全局的调用结果不参与，写入窗口内这类调用保持未知。
fn gc_run_global_write_keeps_constant(
  instrs : Array[@wasm.Instr],
  last : Int,
  entry : Bytes,
  known_i32 : Array[Int64],
  known_i64 : Array[Int64],
  constant_i64_results : Array[Int64],
) -> Bool {
  if entry.length() < 5 || entry[1].to_int() != 0x01 {
    return false
  }
  let (value, kind) = gc_run_write_expression_value(
    instrs, last, 0, known_i32, known_i64, constant_i64_results,
  )
  if value < 0L {
    return false
  }
  if entry[0].to_int() == 0x7F {
    let known = gc_run_global_entry_value(entry, true)
    kind == 1 && known >= 0L && known == value
  } else if entry[0].to_int() == 0x7E {
    let known = gc_run_i64_global_entry_value(entry, true)
    kind == 0 && known >= 0L && known == value
  } else {
    false
  }
}

///|
/// 全局初始化表达式的折叠求值：按栈解释 `i32.const`/`i64.const` 与
/// 0x6A..0x6C、0x7C..0x7E 的 add/sub/mul，返回栈上唯一的最终值。
/// `result_kind` 为 1 表示 i32、0 表示 i64；最终值类型必须相同。任一
/// 常量或中间结果为负、任一操作类型不符、栈深不符、出现其他操作码或
/// 没有恰好读完整个表达式时返回 -1（未知）。i32 运算按 32 位环绕，
/// i64 运算沿用 C38 的加法/乘法溢出检查；越界结果保持未知。
fn gc_run_const_expr_value(expr : Bytes, result_kind : Int) -> Int64 {
  let r = @wasm.Reader::new(expr)
  let values : Array[Int64] = []
  let kinds : Array[Int] = []
  let mut done = false
  while !done {
    let b = r.read_byte() catch {
      _ => return -1L
    }
    let code = b.to_int()
    if code == 0x0B {
      done = true
    } else if code == 0x41 {
      let v = @wasm.read_sleb32(r) catch {
        _ => return -1L
      }
      let wrapped = gc_run_wrap_i32(v.to_int64())
      if wrapped < 0L {
        return -1L
      }
      values.push(wrapped)
      kinds.push(1)
    } else if code == 0x42 {
      let v = @wasm.read_sleb64(r) catch {
        _ => return -1L
      }
      if v < 0L {
        return -1L
      }
      values.push(v)
      kinds.push(0)
    } else if code == 0x6A || code == 0x6B || code == 0x6C ||
      code == 0x7C || code == 0x7D || code == 0x7E {
      let kind = if code < 0x7C { 1 } else { 0 }
      let n = values.length()
      if n < 2 || kinds[n - 1] != kind || kinds[n - 2] != kind {
        return -1L
      }
      let folded = if kind == 1 {
        gc_run_i32_binop(code, values[n - 2], values[n - 1])
      } else {
        gc_run_i64_binop(code, values[n - 2], values[n - 1])
      }
      if folded < 0L {
        return -1L
      }
      values[n - 2] = folded
      kinds[n - 2] = kind
      let _ = values.pop()
      let _ = kinds.pop()
    } else {
      return -1L
    }
  }
  if !r.at_end() || values.length() != 1 || kinds[0] != result_kind {
    return -1L
  }
  values[0]
}

///|
/// 定义全局条目（globaltype + 初始化表达式）的已知值。接受 `0x7F 0x00`
/// 的不可变 i32 类型与折叠出非负 i32 的常量初始化；C51 起 `0x7F 0x01`
/// 的可变 i32 在 `allow_mutable` 为真时同样接受；C82 起初始化表达式可以
/// 是扩展常量表达式：`i32.const` 与 0x6A..0x6C 的 add/sub/mul、`i64.const`
/// 与 0x7C..0x7E 的 i64 add/sub/mul（结果类型须为 i32）。其他值类型、
/// 被阻塞的可变全局、`global.get` 等导入引用、尾随字节、负值或越界都
/// 记为未知。C38 起 `i32.const 0` 初始化的不可变全局是已知 0。
fn gc_run_global_entry_value(entry : Bytes, allow_mutable : Bool) -> Int64 {
  if entry.length() < 5 {
    return -1L
  }
  if entry[0].to_int() != 0x7F {
    return -1L
  }
  let mutable = entry[1].to_int() == 0x01
  if entry[1].to_int() != 0x00 && !(mutable && allow_mutable) {
    return -1L
  }
  gc_run_const_expr_value(entry[2:entry.length()].to_owned(), 1)
}

///|
/// 模块全局索引空间的逐项已知 i64 值。导入全局没有初始化表达式，记为未知；
/// 定义全局按原始条目解析，只有不可变且初始化表达式恰为
/// `i64.const 0..2^63-1` 时才是已知值。索引顺序与 wasm 的全局索引空间
/// 一致：先导入，后定义。
fn gc_run_known_i64_global_values(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
) -> Array[Int64] {
  let values : Array[Int64] = []
  let mut i = 0
  while i < m.imported_global_count() {
    values.push(-1L)
    i = i + 1
  }
  let blocked = gc_run_blocked_globals(graph, m)
  let imported = m.imported_global_count()
  let mut defined = 0
  for entry in m.globals {
    let index = imported + defined
    let allow_mutable = index >= 0 && index < blocked.length() &&
      !blocked[index]
    values.push(gc_run_i64_global_entry_value(entry, allow_mutable))
    defined = defined + 1
  }
  values
}

///|
/// 定义 i64 全局条目的已知值。接受 `0x7E 0x00` 的不可变 i64 类型与
/// 折叠出非负 i64 的常量初始化；C51 起 `0x7E 0x01` 的可变 i64 在
/// `allow_mutable` 为真时同样接受；C82 起初始化表达式可以是扩展常量
/// 表达式：`i64.const` 与 0x7C..0x7E 的 i64 add/sub/mul（结果类型须为
/// i64）。其他值类型、被阻塞的可变全局、`global.get` 等导入引用、尾随
/// 字节、负值或越界都记为未知。C38 起 `i64.const 0` 初始化的不可变
/// 全局是已知 0。
fn gc_run_i64_global_entry_value(entry : Bytes, allow_mutable : Bool) -> Int64 {
  if entry.length() < 5 {
    return -1L
  }
  if entry[0].to_int() != 0x7E {
    return -1L
  }
  let mutable = entry[1].to_int() == 0x01
  if entry[1].to_int() != 0x00 && !(mutable && allow_mutable) {
    return -1L
  }
  gc_run_const_expr_value(entry[2:entry.length()].to_owned(), 0)
}

///|
/// 32 位循环左移。移位量按 wasm 语义取低 5 位；结果为无符号 32 位值，
/// 由调用方再交给 `gc_run_wrap_i32` 过滤。
fn gc_run_rotl_i32(a : Int64, b : Int64) -> Int64 {
  let n = (b & 31L).to_int()
  if n == 0 {
    a
  } else {
    ((a << n) | (a >> (32 - n))) & 0xFFFFFFFFL
  }
}

///|
/// 32 位循环右移。移位量按 wasm 语义取低 5 位；结果为无符号 32 位值。
fn gc_run_rotr_i32(a : Int64, b : Int64) -> Int64 {
  let n = (b & 31L).to_int()
  if n == 0 {
    a
  } else {
    ((a >> n) | (a << (32 - n))) & 0xFFFFFFFFL
  }
}

///|
/// 64 位循环左移。移位量按 wasm 语义取低 6 位；结果在 64 位内环绕，
/// 移入符号位时为负值，只有仍落在 0..2^63-1 时才是已知值，否则返回
/// 未知（-1）。C38 起 0 操作数旋转仍为已知 0。
fn gc_run_rotl_i64(a : Int64, b : Int64) -> Int64 {
  let n = (b & 63L).to_int()
  if n == 0 {
    a
  } else {
    let rotated = (a << n) | (a >> (64 - n))
    if rotated < 0L {
      -1L
    } else {
      rotated
    }
  }
}

///|
/// 64 位循环右移。移位量按 wasm 语义取低 6 位；结果在 64 位内环绕，
/// 移入符号位时为负值，只有仍落在 0..2^63-1 时才是已知值，否则返回
/// 未知（-1）。C38 起 0 操作数旋转仍为已知 0。
fn gc_run_rotr_i64(a : Int64, b : Int64) -> Int64 {
  let n = (b & 63L).to_int()
  if n == 0 {
    a
  } else {
    let rotated = (a >> n) | (a << (64 - n))
    if rotated < 0L {
      -1L
    } else {
      rotated
    }
  }
}

///|
/// i32 二元运算的窗口求值：操作码 0x6A..0x78 覆盖加减乘、有符号/无符号
/// 除法与取余、位与/或/异或、左右移位与循环移位。任一操作数未知（-1）
/// 时结果为未知；C38 起已知操作数可以是 0..2^31-1，但除数或取余数为 0
/// 时按运行期 Trap 记为未知。移位量取低 5 位；结果统一按 32 位环绕并只
/// 保留 0..2^31-1 的已知值。
fn gc_run_i32_binop(op : Int, a : Int64, b : Int64) -> Int64 {
  if a < 0L || b < 0L {
    return -1L
  }
  if b == 0L && (op == 0x6D || op == 0x6E || op == 0x6F || op == 0x70) {
    return -1L
  }
  if op == 0x6A {
    gc_run_wrap_i32(a + b)
  } else if op == 0x6B {
    gc_run_wrap_i32(a - b)
  } else if op == 0x6C {
    gc_run_wrap_i32(a * b)
  } else if op == 0x6D || op == 0x6E {
    gc_run_wrap_i32(a / b)
  } else if op == 0x6F || op == 0x70 {
    gc_run_wrap_i32(a % b)
  } else if op == 0x71 {
    gc_run_wrap_i32(a & b)
  } else if op == 0x72 {
    gc_run_wrap_i32(a | b)
  } else if op == 0x73 {
    gc_run_wrap_i32(a ^ b)
  } else if op == 0x74 {
    gc_run_wrap_i32(a << (b & 31L).to_int())
  } else if op == 0x75 || op == 0x76 {
    gc_run_wrap_i32(a >> (b & 31L).to_int())
  } else if op == 0x77 {
    gc_run_wrap_i32(gc_run_rotl_i32(a, b))
  } else {
    gc_run_wrap_i32(gc_run_rotr_i32(a, b))
  }
}

///|
/// i32 比较运算的窗口求值：0x46..0x4F 覆盖相等/不等、有符号与无符号的
/// 小于/大于/小于等于/大于等于。两个操作数都必须是已知值（0..2^31-1），
/// 此时有符号与无符号比较结果相同；C38 起比较为真返回 1，为假返回 0。
/// 任一操作数未知时返回 -1。
fn gc_run_i32_compare(op : Int, a : Int64, b : Int64) -> Int64 {
  if a < 0L || b < 0L {
    return -1L
  }
  let result = if op == 0x46 {
    a == b
  } else if op == 0x47 {
    a != b
  } else if op == 0x48 || op == 0x49 {
    a < b
  } else if op == 0x4A || op == 0x4B {
    a > b
  } else if op == 0x4C || op == 0x4D {
    a <= b
  } else {
    a >= b
  }
  if result {
    1L
  } else {
    0L
  }
}

///|
/// 从 `call_index` 向前按栈效果累计 `arity` 个待产生值，确定实参窗口的
/// 起点；窗口内的指令必须全部是白名单操作码，遇到其他操作码或控制流即
/// 停止。`local.set`/`local.tee` 净效果为负或零，会把待产生计数推高或保持不变，
/// 因此窗口可以穿过它们继续向前找生产者；起点之前留在栈底的值不属于任何
/// 实参槽位。
fn gc_run_argument_window_start(
  instrs : Array[@wasm.Instr],
  call_index : Int,
  arity : Int,
  i64_results : Array[Int64],
) -> Int {
  let mut need = arity
  let mut start = -1
  let mut i = call_index - 1
  while i >= 0 {
    let op = instrs[i].opcode
    let mut pops = 0
    let mut pushes = 0
    if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if gc_run_direct_i64_result_at(i64_results, target) < 0L {
        break
      }
      pushes = 1
    } else {
      let (p, q) = gc_run_arg_window_effect(op)
      if p < 0 {
        break
      }
      pops = p
      pushes = q
    }
    need = need - pushes + pops
    if need <= 0 {
      if need == 0 {
        start = i
      }
      break
    }
    i = i - 1
  }
  start
}

///|
/// 从 `last` 向前按栈效果收集恰好一个纯 i32 值，返回该表达式的首指令
/// 索引；只允许 `i32.const`、`local.get`、`global.get`、0x6A..0x78 的
/// i32 二元运算、0x45..0x4F 的 i32 比较运算，以及 C84 起结果已知的直接
/// `call`（0x10）后接 `i32.wrap_i64`（0xA7）。C39 起 `local.set` 按其
/// 弹出一个值的净效果计入栈分析，`local.tee` 按弹出一个值并压回同值处理，
/// 窗口因此可以穿过对非计数器局部的写入继续向前找生产者；其他操作码或
/// 无法闭合时返回 -1。
fn gc_run_loop_expression_start(
  instrs : Array[@wasm.Instr],
  last : Int,
  i64_results : Array[Int64],
) -> Int {
  if last < 0 || last >= instrs.length() {
    return -1
  }
  let mut i = last
  let mut need = 1
  while need > 0 {
    if i < 0 {
      return -1
    }
    let op = instrs[i].opcode
    if op == 0x41 || op == 0x20 || op == 0x23 {
      need = need - 1
    } else if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if gc_run_direct_i64_result_at(i64_results, target) < 0L {
        return -1
      }
      need = need - 1
    } else if op == 0x21 {
      need = need + 1
    } else if op == 0x45 || op == 0x22 || op == 0xA7 {
      ()
    } else if (op >= 0x46 && op <= 0x4F) || (op >= 0x6A && op <= 0x78) {
      need = need + 1
    } else {
      return -1
    }
    i = i - 1
  }
  i + 1
}

///|
/// 规范循环初值或上界的一个纯 i32 表达式窗口：从 `last` 向前按栈效果
/// 收集恰好一个值，只允许 `i32.const`、已知 `local.get`、已知不可变 i32
/// 全局的 `global.get`、0x6A..0x78 的 i32 二元运算、0x45..0x4F 的 i32
/// 比较运算，以及 C84 起结果已知且非负的直接 `call`（0x10）与紧随其后的
/// `i32.wrap_i64`（0xA7）。C38 起窗口内的已知值域是 0..2^31-1：假比较与
/// `i32.eqz` 可以得到已知 0 作为中间值，但最终结果仍须在 1..2^31-1，0
/// 交给调用方按 `loop-cycle` 拒绝。C39 起窗口可以包含对非计数器 i32 局部
/// 的 `local.set`/`local.tee`：写入的已知值在窗口内重建，后续 `local.get`
/// 读取该局部时优先取窗口内写入值；写入计数器 `forbidden_local`、类型
/// 不符或写入未知值时失败。C84 的 `i32.wrap_i64` 按 32 位环绕，只保留
/// 非负结果；调用结果未知、环绕为负或裸调用未经 `i32.wrap_i64` 时失败。
/// 其他操作码、读取 `forbidden_local` 或越界索引时返回 -1。
fn gc_run_loop_expression_value(
  instrs : Array[@wasm.Instr],
  last : Int,
  local_kinds : Array[Int],
  known_values : Array[Int64],
  global_values : Array[Int64],
  forbidden_local : Int,
  i64_results : Array[Int64],
) -> Int64 {
  let start = gc_run_loop_expression_start(instrs, last, i64_results)
  if start < 0 {
    return -1L
  }
  let stack : Array[Int64] = []
  let kinds : Array[Int] = []
  let window_values : Array[Int64] = []
  let window_written : Array[Bool] = []
  let mut w = 0
  while w < local_kinds.length() {
    window_values.push(-1L)
    window_written.push(false)
    w = w + 1
  }
  let mut sp = 0
  let mut failed = false
  let mut k = start
  while k <= last && !failed {
    let op = instrs[k].opcode
    if op == 0x41 {
      match instrs[k].imm {
        @wasm.Imm::I32(value) => {
          let value = gc_run_wrap_i32(value.to_int64())
          if value < 0L {
            failed = true
          } else {
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          }
        }
        _ => failed = true
      }
    } else if op == 0x10 {
      let target = match instrs[k].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let value = gc_run_direct_i64_result_at(i64_results, target)
      if value < 0L {
        failed = true
      } else {
        if sp < stack.length() {
          stack[sp] = value
        } else {
          stack.push(value)
        }
        if sp < kinds.length() {
          kinds[sp] = 0
        } else {
          kinds.push(0)
        }
        sp = sp + 1
      }
    } else if op == 0x20 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) =>
          if source == forbidden_local || source < 0 ||
            source >= known_values.length() || source >= local_kinds.length() ||
            source >= window_written.length() || local_kinds[source] != 0x7f {
            failed = true
          } else {
            let mut value = known_values[source]
            if window_written[source] {
              value = window_values[source]
            }
            if value < 0L {
              failed = true
            } else {
              if sp < stack.length() {
                stack[sp] = value
              } else {
                stack.push(value)
              }
              if sp < kinds.length() {
                kinds[sp] = 1
              } else {
                kinds.push(1)
              }
              sp = sp + 1
            }
          }
        _ => failed = true
      }
    } else if op == 0x21 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target < 0 || target >= local_kinds.length() ||
            target >= window_written.length() || target == forbidden_local ||
            local_kinds[target] != 0x7f || sp < 1 {
            failed = true
          } else {
            let value = stack[sp - 1]
            sp = sp - 1
            window_written[target] = true
            window_values[target] = value
          }
        _ => failed = true
      }
    } else if op == 0x22 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target < 0 || target >= local_kinds.length() ||
            target >= window_written.length() || target == forbidden_local ||
            local_kinds[target] != 0x7f || sp < 1 {
            failed = true
          } else {
            window_written[target] = true
            window_values[target] = stack[sp - 1]
          }
        _ => failed = true
      }
    } else if op == 0x23 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) =>
          if source < 0 || source >= global_values.length() ||
            global_values[source] < 0L {
            failed = true
          } else {
            let value = global_values[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          }
        _ => failed = true
      }
    } else if op == 0x45 {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        let value = stack[sp - 1]
        stack[sp - 1] = if value < 0L { -1L } else if value == 0L { 1L } else { 0L }
      }
    } else if op >= 0x46 && op <= 0x4F {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_compare(op, a, b)
      }
    } else if op == 0xA7 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        let value = gc_run_wrap_i32(stack[sp - 1])
        if value < 0L {
          failed = true
        } else {
          stack[sp - 1] = value
          kinds[sp - 1] = 1
        }
      }
    } else if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
      failed = true
    } else {
      let b = stack[sp - 1]
      let a = stack[sp - 2]
      sp = sp - 1
      stack[sp - 1] = gc_run_i32_binop(op, a, b)
    }
    k = k + 1
  }
  if failed || sp != 1 || kinds[0] != 1 {
    return -1L
  }
  stack[0]
}

///|
/// 从 `last` 向前按栈效果收集恰好一个纯 i64 值，返回该表达式的首指令
/// 索引；允许 `i64.const`、已知 i64 局部的 `local.get`、`global.get`、
/// 0x7C..0x8A 的 i64 二元运算、0x50..0x5A 的 i64 比较、0xC2..0xC4 的
/// i64 有符号扩展与 0xAC/0xAD 的 i32-to-i64 扩展。C39 起 `local.set`
/// 按其弹出一个值的净效果计入栈分析，`local.tee` 按弹出一个值并压回同值
/// 处理，窗口因此可以穿过对非计数器局部的写入继续向前找生产者；其他
/// 操作码或无法闭合时返回 -1。
fn gc_run_i64_expression_start(
  instrs : Array[@wasm.Instr],
  last : Int,
  i64_results : Array[Int64],
) -> Int {
  if last < 0 || last >= instrs.length() {
    return -1
  }
  let mut i = last
  let mut need = 1
  while need > 0 {
    if i < 0 {
      return -1
    }
    let op = instrs[i].opcode
    if op == 0x41 || op == 0x42 || op == 0x20 || op == 0x23 {
      need = need - 1
    } else if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if gc_run_direct_i64_result_at(i64_results, target) >= 0L {
        need = need - 1
      } else {
        return -1
      }
    } else if op == 0x21 {
      need = need + 1
    } else if op == 0x45 || op == 0x50 || op == 0xAC || op == 0xAD ||
      op == 0x22 || (op >= 0xC2 && op <= 0xC4) {
      ()
    } else if (op >= 0x7C && op <= 0x8A) || (op >= 0x46 && op <= 0x5A) ||
      (op >= 0x6A && op <= 0x78) {
      need = need + 1
    } else {
      return -1
    }
    i = i - 1
  }
  i + 1
}

///|
/// i64 二元运算的窗口求值：0x7C..0x8A 覆盖加减乘、有符号/无符号除法与
/// 取余、位与/或/异或、左移、右移与循环移位。C38 起两个操作数都可在
/// 0..2^63-1；除数或取余数为 0 时按运行期 Trap 记为未知。加法与乘法先
/// 检查溢出，减法、取余、位运算、移位、循环移位与除法结果不在 0..2^63-1
/// 时记为未知。移位量取低 6 位；循环移位在 64 位内环绕，移入符号位的
/// 结果为未知。
fn gc_run_i64_binop(op : Int, a : Int64, b : Int64) -> Int64 {
  if a < 0L || b < 0L {
    return -1L
  }
  if b == 0L && (op == 0x7F || op == 0x80 || op == 0x81 || op == 0x82) {
    return -1L
  }
  if op == 0x7C {
    if a > 9223372036854775807L - b {
      return -1L
    }
    let result = a + b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x7D {
    let result = a - b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x7E {
    if a == 0L || b == 0L {
      return 0L
    }
    if a > 9223372036854775807L / b {
      return -1L
    }
    let result = a * b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x7F || op == 0x80 {
    let result = a / b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x81 || op == 0x82 {
    let result = a % b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x83 {
    let result = a & b
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x84 || op == 0x85 {
    let result = if op == 0x84 { a | b } else { a ^ b }
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x86 {
    let n = (b & 63L).to_int()
    if n == 0 {
      a
    } else if a > (9223372036854775807L >> n) {
      -1L
    } else {
      a << n
    }
  } else if op == 0x87 || op == 0x88 {
    let result = a >> (b & 63L).to_int()
    if result < 0L {
      -1L
    } else {
      result
    }
  } else if op == 0x89 {
    gc_run_rotl_i64(a, b)
  } else if op == 0x8A {
    gc_run_rotr_i64(a, b)
  } else {
    -1L
  }
}

///|
/// i64 有符号扩展的窗口折叠：`i64.extend8_s`（0xC2）、`i64.extend16_s`
/// （0xC3）与 `i64.extend32_s`（0xC4）把操作数的低 8/16/32 位按符号扩展
/// 到 64 位。C38 起已知操作数可在 0..2^63-1；只在扩展结果仍为非负且在
/// 0..2^63-1 时才是已知值，低 8/16/32 位的高位为 1（扩展后为负）时
/// 返回未知。
fn gc_run_i64_sign_extend(op : Int, a : Int64) -> Int64 {
  if a < 0L {
    return -1L
  }
  let limit = if op == 0xC2 { 127L } else if op == 0xC3 { 32767L } else {
    2147483647L
  }
  if a > limit {
    -1L
  } else {
    a
  }
}

///|
/// i64 比较的窗口折叠：两个操作数都须在 0..2^63-1，C38 起比较为真得 1，
/// 为假得 0。有符号与无符号比较在非负操作数上结果相同；任一操作数未知
/// 时返回 -1。
fn gc_run_i64_compare(op : Int, a : Int64, b : Int64) -> Int64 {
  if a < 0L || b < 0L {
    return -1L
  }
  let result = if op == 0x51 { a == b }
    else if op == 0x52 { a != b }
    else if op == 0x53 || op == 0x54 { a < b }
    else if op == 0x55 || op == 0x56 { a > b }
    else if op == 0x57 || op == 0x58 { a <= b }
    else { a >= b }
  if result { 1L } else { 0L }
}

///|
/// 规范 i64 循环初值/上界与入口直线段 i64 局部初值的一个纯 i64 表达式
/// 窗口：从 `last` 向前收集恰好一个 i64 值，允许 `i64.const`、`i32.const`、
/// 已知 i64 局部与已知 i32/i64 局部/i32/i64 参数（C12/C35 的 `--arg` 绑定
/// 或 C13–C19 的已知元组传播）的 `local.get`、已知不可变 i64/i32 全局的
/// `global.get`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、
/// 0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的 i32-to-i64 扩展与
/// 0xC2..0xC4 的 i64 有符号扩展。求值维护 i32/i64 两种栈类型：i32 叶子以
/// i32 入栈，i32 二元运算按 32 位环绕并只保留 0..2^31-1，i32 比较与 i64
/// 比较都产生 i32，扩展把 i32 转回 i64，i64 二元运算只取 i64。C38 起
/// 比较为真折叠为 1、为假为 0，`i32.eqz`/`i64.eqz` 对已知 0 给 1、对已知
/// 正数给 0。C39 起窗口可以包含对非计数器局部的 `local.set`/`local.tee`：
/// 写入的已知值在窗口内按局部类型重建，后续 `local.get` 读取该局部时优先
/// 取窗口内写入值；写入计数器 `forbidden_local`、类型不符或写入未知值时
/// 失败。窗口内出现其他操作码、越界索引、类型不符或负值结果时返回
/// -1；循环位置由调用方再拒绝 0，入口直线段的 i64 局部初值接受 0。
fn gc_run_i64_expression_value(
  instrs : Array[@wasm.Instr],
  last : Int,
  local_kinds : Array[Int],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i32_local_values : Array[Int64],
  i64_local_values : Array[Int64],
  forbidden_local : Int,
  i64_results : Array[Int64],
) -> Int64 {
  let start = gc_run_i64_expression_start(instrs, last, i64_results)
  if start < 0 {
    return -1L
  }
  let stack : Array[Int64] = []
  let kinds : Array[Int] = []
  let window_values : Array[Int64] = []
  let window_written : Array[Bool] = []
  let mut w = 0
  while w < local_kinds.length() {
    window_values.push(-1L)
    window_written.push(false)
    w = w + 1
  }
  let mut sp = 0
  let mut failed = false
  let mut k = start
  while k <= last && !failed {
    let op = instrs[k].opcode
    if op == 0x10 {
      let target = match instrs[k].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let value = gc_run_direct_i64_result_at(i64_results, target)
      if value < 0L {
        failed = true
      } else {
        if sp < stack.length() {
          stack[sp] = value
        } else {
          stack.push(value)
        }
        if sp < kinds.length() {
          kinds[sp] = 0
        } else {
          kinds.push(0)
        }
        sp = sp + 1
      }
    } else if op == 0x42 {
      match instrs[k].imm {
        @wasm.Imm::I64(value) => {
          if sp < stack.length() {
            stack[sp] = value
          } else {
            stack.push(value)
          }
          if sp < kinds.length() {
            kinds[sp] = 0
          } else {
            kinds.push(0)
          }
          sp = sp + 1
        }
        _ => failed = true
      }
    } else if op == 0x41 {
      match instrs[k].imm {
        @wasm.Imm::I32(value) =>
          if value < 0 || value > 2147483647 {
            failed = true
          } else {
            let value64 = value.to_int64()
            if sp < stack.length() {
              stack[sp] = value64
            } else {
              stack.push(value64)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          }
        _ => failed = true
      }
    } else if op == 0x20 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) =>
          if source == forbidden_local || source < 0 ||
            source >= local_kinds.length() ||
            source >= window_written.length() {
            failed = true
          } else if window_written[source] {
            let value = window_values[source]
            if value < 0L {
              failed = true
            } else {
              let kind = if local_kinds[source] == 0x7e { 0 } else { 1 }
              if sp < stack.length() {
                stack[sp] = value
              } else {
                stack.push(value)
              }
              if sp < kinds.length() {
                kinds[sp] = kind
              } else {
                kinds.push(kind)
              }
              sp = sp + 1
            }
          } else if local_kinds[source] == 0x7e {
            if source >= i64_local_values.length() ||
              i64_local_values[source] < 0L {
              failed = true
            } else {
              let value = i64_local_values[source]
              if sp < stack.length() {
                stack[sp] = value
              } else {
                stack.push(value)
              }
              if sp < kinds.length() {
                kinds[sp] = 0
              } else {
                kinds.push(0)
              }
              sp = sp + 1
            }
          } else if local_kinds[source] == 0x7f {
            if source >= i32_local_values.length() ||
              i32_local_values[source] < 0L {
              failed = true
            } else {
              let value = i32_local_values[source]
              if sp < stack.length() {
                stack[sp] = value
              } else {
                stack.push(value)
              }
              if sp < kinds.length() {
                kinds[sp] = 1
              } else {
                kinds.push(1)
              }
              sp = sp + 1
            }
          } else {
            failed = true
          }
        _ => failed = true
      }
    } else if op == 0x21 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target < 0 || target >= local_kinds.length() ||
            target >= window_written.length() || target == forbidden_local ||
            sp < 1 {
            failed = true
          } else {
            let local_kind = local_kinds[target]
            let value_kind = kinds[sp - 1]
            if (local_kind == 0x7e && value_kind != 0) ||
              (local_kind == 0x7f && value_kind != 1) ||
              (local_kind != 0x7e && local_kind != 0x7f) {
              failed = true
            } else {
              let value = stack[sp - 1]
              sp = sp - 1
              window_written[target] = true
              window_values[target] = value
            }
          }
        _ => failed = true
      }
    } else if op == 0x22 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target < 0 || target >= local_kinds.length() ||
            target >= window_written.length() || target == forbidden_local ||
            sp < 1 {
            failed = true
          } else {
            let local_kind = local_kinds[target]
            let value_kind = kinds[sp - 1]
            if (local_kind == 0x7e && value_kind != 0) ||
              (local_kind == 0x7f && value_kind != 1) ||
              (local_kind != 0x7e && local_kind != 0x7f) {
              failed = true
            } else {
              window_written[target] = true
              window_values[target] = stack[sp - 1]
            }
          }
        _ => failed = true
      }
    } else if op == 0x23 {
      match instrs[k].imm {
        @wasm.Imm::Idx(source) =>
          if source < 0 || source >= i64_global_values.length() ||
            source >= global_values.length() {
            failed = true
          } else if i64_global_values[source] >= 0L {
            let value = i64_global_values[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 0
            } else {
              kinds.push(0)
            }
            sp = sp + 1
          } else if global_values[source] >= 0L {
            let value = global_values[source]
            if sp < stack.length() {
              stack[sp] = value
            } else {
              stack.push(value)
            }
            if sp < kinds.length() {
              kinds[sp] = 1
            } else {
              kinds.push(1)
            }
            sp = sp + 1
          } else {
            failed = true
          }
        _ => failed = true
      }
    } else if op == 0x45 {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        let value = stack[sp - 1]
        stack[sp - 1] = if value < 0L { -1L } else if value == 0L { 1L } else { 0L }
        kinds[sp - 1] = 1
      }
    } else if op >= 0x46 && op <= 0x4F {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_compare(op, a, b)
        kinds[sp - 1] = 1
      }
    } else if op >= 0x6A && op <= 0x78 {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_binop(op, a, b)
        kinds[sp - 1] = 1
      }
    } else if op == 0x50 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        let value = stack[sp - 1]
        stack[sp - 1] = if value < 0L { -1L } else if value == 0L { 1L } else { 0L }
        kinds[sp - 1] = 1
      }
    } else if op >= 0x51 && op <= 0x5A {
      if sp < 2 || kinds[sp - 1] != 0 || kinds[sp - 2] != 0 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i64_compare(op, a, b)
        kinds[sp - 1] = 1
      }
    } else if op == 0xAC || op == 0xAD {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        kinds[sp - 1] = 0
      }
    } else if op >= 0xC2 && op <= 0xC4 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        stack[sp - 1] = gc_run_i64_sign_extend(op, stack[sp - 1])
      }
    } else if sp < 2 || kinds[sp - 1] != 0 || kinds[sp - 2] != 0 {
      failed = true
    } else {
      let b = stack[sp - 1]
      let a = stack[sp - 2]
      sp = sp - 1
      stack[sp - 1] = gc_run_i64_binop(op, a, b)
    }
    k = k + 1
  }
  if failed || sp != 1 || kinds[0] != 0 {
    return -1L
  }
  stack[0]
}

///|
/// 实参窗口求值的类型化栈槽：在 `sp` 处压入 `kind`（0 表示 i64、1 表示
/// i32）的 `value`，返回新的栈深。
fn gc_run_slot_push(
  stack : Array[Int64],
  kinds : Array[Int],
  sp : Int,
  kind : Int,
  value : Int64,
) -> Int {
  if sp < stack.length() {
    stack[sp] = value
  } else {
    stack.push(value)
  }
  if sp < kinds.length() {
    kinds[sp] = kind
  } else {
    kinds.push(kind)
  }
  sp + 1
}

///|
/// 直接调用点传入的逐参数已知实参元组。先从调用指令向前按栈效果确定
/// 实参窗口，再从窗口起点正向解释白名单指令，按槽位类型分别求值：
/// i32 槽位接受 `i32.const`（0..2^31-1）、调用方已知 i32 局部的
/// `local.get`、已知不可变 i32 全局的 `global.get`、0x6A..0x78 的 i32
/// 二元运算与 0x45..0x4F 的 i32 比较；i64 槽位接受 `i64.const`
/// （0..2^63-1）、已知 i64 局部的 `local.get`、已知不可变 i64 全局、
/// 0x7C..0x8A 的 i64 二元运算、0x51..0x5A 的 i64 比较、0xAC/0xAD 的
/// i32-to-i64 扩展与 0xC2..0xC4 的有符号扩展。`local.tee` 压回同类型
/// 槽位，`local.set` 弹出。C20 起单参数与多参数共用这一窗口规则；C21、
/// C22 与 C25 扩展了 i32 运算、全局与比较；C37 起窗口按被调函数参数类型
/// 求值 i64 槽位，允许 i32 与 i64 混合的实参元组；C38 起已知值域包含 0，
/// 假比较与 `i32.eqz`/`i64.eqz` 得到已知 0，零值实参按已知元组传播。
/// 每个槽位类型必须与参数类型一致，值须落在各自的已知值域（i32 取
/// 0..2^31-1，i64 取 0..2^63-1）；窗口内的任何其他操作码、栈下溢或未知值
/// 都使整个元组保持未观测。C43 起非参数局部的 `local.get` 只要求该局部的
/// 最后一次写入位于读取之前，因此入口直线段多次写入与 C41/C42 汇合得到的
/// 已知值都可以作为实参；读取之后仍有写入（包括循环体内写入）时保持
/// 未观测，避免把晚写入的值用在更早的读取上。C45 起循环体内的调用点按
/// `dominance` 模式读取局部：循环体任意位置写入的局部先按跨迭代失效，
/// 再由循环头到调用的直线前缀写入重新建立，前缀内读取之后仍有写入时保持
/// 未观测；C46 起直线前缀中的 void `if`/`else` 按两臂同值汇合恢复局部，
/// 无 `else` 时只有 then 臂写入相同值才保留汇合前的值；C47 起汇合可以
/// 嵌套在多级 void `if` 中。
fn gc_run_call_arguments(
  instrs : Array[@wasm.Instr],
  call_index : Int,
  param_kinds : Array[Int],
  caller_param_kinds : Array[Int],
  local_kinds : Array[Int],
  caller_values : Array[Int64],
  caller_i64_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
  dominance : Bool,
  dominance_i32 : Array[Int64],
  dominance_i64 : Array[Int64],
) -> Array[Int64] {
  let arity = param_kinds.length()
  let arguments : Array[Int64] = []
  if arity <= 0 || call_index <= 0 {
    return arguments
  }
  let start = gc_run_argument_window_start(instrs, call_index, arity, i64_results)
  if start < 0 {
    return arguments
  }
  let caller_params = caller_param_kinds.length()
  let write_at : Array[Int] = []
  let mut w = 0
  while w < local_kinds.length() {
    write_at.push(-1)
    w = w + 1
  }
  let mut wi = 0
  while wi < instrs.length() {
    let op = instrs[wi].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[wi].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 && target < write_at.length() {
            write_at[target] = wi
          }
        _ => ()
      }
    }
    wi = wi + 1
  }
  let last_write : Array[Int] = []
  let mut lw = 0
  while lw < local_kinds.length() {
    last_write.push(-1)
    lw = lw + 1
  }
  lw = start
  while lw < call_index {
    let op = instrs[lw].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[lw].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 && target < last_write.length() {
            last_write[target] = lw
          }
        _ => ()
      }
    }
    lw = lw + 1
  }
  let stack : Array[Int64] = []
  let kinds : Array[Int] = []
  let mut sp = 0
  let mut failed = false
  let mut i = start
  while i < call_index && !failed {
    let op = instrs[i].opcode
    if op == 0x10 {
      let target = match instrs[i].imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let value = gc_run_direct_i64_result_at(i64_results, target)
      if value < 0L {
        failed = true
      } else {
        sp = gc_run_slot_push(stack, kinds, sp, 0, value)
      }
    } else if op == 0x41 {
      let value = match instrs[i].imm {
        @wasm.Imm::I32(value) =>
          if value >= 0 && value <= 2147483647 {
            value.to_int64()
          } else {
            -1L
          }
        _ => -1L
      }
      sp = gc_run_slot_push(stack, kinds, sp, 1, value)
    } else if op == 0x42 {
      let value = match instrs[i].imm {
        @wasm.Imm::I64(value) => value
        _ => -1L
      }
      sp = gc_run_slot_push(stack, kinds, sp, 0, value)
    } else if op == 0x20 {
      match instrs[i].imm {
        @wasm.Imm::Idx(source) =>
          if source < 0 || source >= local_kinds.length() {
            failed = true
          } else {
            let kind = local_kinds[source]
            let mut value = -1L
            let mut usable = false
            if dominance {
              if kind == 0x7f {
                if source < dominance_i32.length() {
                  value = dominance_i32[source]
                }
              } else if kind == 0x7e {
                if source < dominance_i64.length() {
                  value = dominance_i64[source]
                }
              } else {
                failed = true
              }
              let mut later_write = false
              if source >= 0 && source < last_write.length() &&
                last_write[source] > i {
                later_write = true
              }
              usable = value >= 0L && !later_write
            } else if kind == 0x7f {
              if source < caller_values.length() {
                value = caller_values[source]
              }
              usable = source < caller_params ||
                ((write_at[source] >= 0 && write_at[source] < i) &&
                value >= 0L)
            } else if kind == 0x7e {
              if source < caller_i64_values.length() {
                value = caller_i64_values[source]
              }
              usable = source < caller_params ||
                ((write_at[source] >= 0 && write_at[source] < i) &&
                value >= 0L)
            } else {
              failed = true
            }
            if !failed {
              if !usable {
                value = -1L
              }
              let slot_kind = if kind == 0x7e { 0 } else { 1 }
              sp = gc_run_slot_push(stack, kinds, sp, slot_kind, value)
            }
          }
        _ => failed = true
      }
    } else if op == 0x23 {
      match instrs[i].imm {
        @wasm.Imm::Idx(source) =>
          if source >= 0 && source < i64_global_values.length() &&
            i64_global_values[source] >= 0L {
            sp = gc_run_slot_push(stack, kinds, sp, 0, i64_global_values[source])
          } else if source >= 0 && source < global_values.length() &&
            global_values[source] >= 0L {
            sp = gc_run_slot_push(stack, kinds, sp, 1, global_values[source])
          } else {
            sp = gc_run_slot_push(stack, kinds, sp, 1, -1L)
          }
        _ => failed = true
      }
    } else if op == 0x22 {
      if sp == 0 {
        failed = true
      }
    } else if op == 0x21 {
      if sp == 0 {
        failed = true
      } else {
        sp = sp - 1
      }
    } else if op == 0x45 {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        let value = stack[sp - 1]
        stack[sp - 1] = if value < 0L { -1L } else if value == 0L { 1L } else { 0L }
        kinds[sp - 1] = 1
      }
    } else if op >= 0x46 && op <= 0x4F {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_compare(op, a, b)
      }
    } else if op >= 0x6A && op <= 0x78 {
      if sp < 2 || kinds[sp - 1] != 1 || kinds[sp - 2] != 1 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i32_binop(op, a, b)
      }
    } else if op == 0x50 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        let value = stack[sp - 1]
        stack[sp - 1] = if value < 0L { -1L } else if value == 0L { 1L } else { 0L }
        kinds[sp - 1] = 1
      }
    } else if op >= 0x51 && op <= 0x5A {
      if sp < 2 || kinds[sp - 1] != 0 || kinds[sp - 2] != 0 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i64_compare(op, a, b)
        kinds[sp - 1] = 1
      }
    } else if op >= 0x7C && op <= 0x8A {
      if sp < 2 || kinds[sp - 1] != 0 || kinds[sp - 2] != 0 {
        failed = true
      } else {
        let b = stack[sp - 1]
        let a = stack[sp - 2]
        sp = sp - 1
        stack[sp - 1] = gc_run_i64_binop(op, a, b)
      }
    } else if op == 0xAC || op == 0xAD {
      if sp < 1 || kinds[sp - 1] != 1 {
        failed = true
      } else {
        kinds[sp - 1] = 0
      }
    } else if op >= 0xC2 && op <= 0xC4 {
      if sp < 1 || kinds[sp - 1] != 0 {
        failed = true
      } else {
        stack[sp - 1] = gc_run_i64_sign_extend(op, stack[sp - 1])
      }
    } else {
      failed = true
    }
    i = i + 1
  }
  if failed || sp < arity {
    return arguments
  }
  let base = sp - arity
  let mut k = 0
  while k < arity {
    let slot = base + k
    let expected = param_kinds[k]
    let kind_ok = if expected == 0x7f {
      kinds[slot] == 1
    } else if expected == 0x7e {
      kinds[slot] == 0
    } else {
      false
    }
    if !kind_ok || stack[slot] < 0L {
      return arguments
    }
    arguments.push(stack[slot])
    k = k + 1
  }
  arguments
}

///|
/// 两个实参元组是否逐分量相等，用于判定单值传播与候选去重。
fn gc_run_param_tuple_equal(
  first : Array[Int64],
  other : Array[Int64],
) -> Bool {
  if first.length() != other.length() {
    return false
  }
  let mut i = 0
  while i < first.length() {
    if first[i] != other[i] {
      return false
    }
    i = i + 1
  }
  true
}

///|
/// 第 `index` 条指令留在栈顶的已知 i32 值：`i32.const` 的 0..2^31-1 常量、
/// `local.get` 读取的已知局部，或 `local.tee` 透传其前一条指令的值。其他形式
/// 返回 -1。`local.tee` 向前递归，链式写入不会绕过检查。
fn gc_run_value_at(
  instrs : Array[@wasm.Instr],
  index : Int,
  values : Array[Int64],
) -> Int64 {
  if index < 0 || index >= instrs.length() {
    return -1L
  }
  let instr = instrs[index]
  match instr.opcode {
    0x41 =>
      match instr.imm {
        @wasm.Imm::I32(value) =>
          if value >= 0 && value <= 2147483647 {
            value.to_int64()
          } else {
            -1L
          }
        _ => -1L
      }
    0x20 =>
      match instr.imm {
        @wasm.Imm::Idx(source) =>
          if source >= 0 && source < values.length() {
            values[source]
          } else {
            -1L
          }
        _ => -1L
      }
    0x22 => gc_run_value_at(instrs, index - 1, values)
    _ => -1L
  }
}

///|
/// 控制流指令若为 void `if`，其臂均为直线型，返回 `(else 索引, end 索引)`；
/// 无 `else` 时 else 索引为 -1。嵌套结构、调用、跳转与带结果值的块都拒绝，
/// 无法找到匹配 `end` 时返回 `(-1, -1)`。
fn gc_run_if_merge_layout(
  instrs : Array[@wasm.Instr],
  start : Int,
) -> (Int, Int) {
  match instrs[start].imm {
    @wasm.Imm::BlockType(value) =>
      if value.to_int() != 0x40 {
        return (-1, -1)
      }
    _ => return (-1, -1)
  }
  let mut else_pos = -1
  let mut end_pos = -1
  let mut j = start + 1
  while j < instrs.length() {
    let op = instrs[j].opcode
    if op == 0x02 || op == 0x03 || op == 0x04 {
      return (-1, -1)
    } else if op == 0x05 {
      if else_pos >= 0 {
        return (-1, -1)
      }
      else_pos = j
    } else if op == 0x0B {
      end_pos = j
      break
    } else if gc_run_control_flow_opcode(op) {
      return (-1, -1)
    }
    j = j + 1
  }
  if end_pos < 0 {
    return (-1, -1)
  }
  (else_pos, end_pos)
}

///|
/// 把一条 `local.set`/`local.tee` 依次写入 i32 局部状态：参数写入即失效，
/// 非参数 i32 局部的右值按 `gc_run_value_at` 求值，未知右值置为未知。
fn gc_run_merge_write_i32(
  instrs : Array[@wasm.Instr],
  k : Int,
  values : Array[Int64],
  local_kinds : Array[Int],
  param_count : Int,
) -> Unit {
  let op = instrs[k].opcode
  if (op == 0x21 || op == 0x22) && k > 0 {
    match instrs[k].imm {
      @wasm.Imm::Idx(target) =>
        if target >= 0 && target < values.length() {
          if target < param_count {
            values[target] = -1L
          } else if local_kinds[target] == 0x7f {
            let value = gc_run_value_at(instrs, k - 1, values)
            values[target] = if value >= 0L { value } else { -1L }
          }
        }
      _ => ()
    }
  }
}

///|
/// 复制一份局部状态数组。
fn gc_run_copy_values(base : Array[Int64]) -> Array[Int64] {
  let out : Array[Int64] = []
  let mut i = 0
  while i < base.length() {
    out.push(base[i])
    i = i + 1
  }
  out
}

///|
/// 在一条直线型分支臂上按指令顺序更新 i32 局部状态，返回臂末状态。
fn gc_run_merge_arm_i32(
  instrs : Array[@wasm.Instr],
  lo : Int,
  hi : Int,
  base : Array[Int64],
  local_kinds : Array[Int],
  param_count : Int,
) -> Array[Int64] {
  let arm : Array[Int64] = []
  let mut i = 0
  while i < base.length() {
    arm.push(base[i])
    i = i + 1
  }
  let mut k = lo
  while k < hi {
    gc_run_merge_write_i32(instrs, k, arm, local_kinds, param_count)
    k = k + 1
  }
  arm
}

///|
/// 函数体内的已知 i32 局部值。参数值只来自 `param_values`；参数一旦被
/// `local.set`/`local.tee` 写入即失效。非参数局部的已知值来自入口直线段
/// （首个控制流指令之前）的写入：同一局部可以多次写入，每次写入的来源须为
/// 0..2^31-1 的 `i32.const`、另一个已知值或透传已知值的 `local.tee`；来源
/// 未知的写入把值置为未知，其后仍可被已知写入恢复，最后一次写入的值在控制
/// 流之前生效。C41 起，若首个控制流指令是 void `if`/`else` 且两臂均为直线型，
/// 臂末对同一局部的值相同则在汇合点取该已知值；汇合后到首个循环之前的直线段
/// 继续按写入更新。C42 起无 `else` 的 void `if` 在条件为假时保留汇合前的值，
/// 只有 then 臂写入该相同已知值才合并；首个循环前连续的 void `if`/`else`
/// 汇合可以链式生效。C43 起直接 `call`（0x10）不改变调用方局部，入口与
/// 级间扫描按直线型穿过它；链在函数末尾结束且其后没有控制流时返回链末
/// 状态供调用实参分析使用。首个循环及其之后的任一写入仍使该局部保持未知，
/// 因为该写入可能不支配循环内的读取。`-1` 表示未知，C38 起 0 是已知值。
fn gc_run_known_local_values(
  instrs : Array[@wasm.Instr],
  local_kinds : Array[Int],
  param_kinds : Array[Int],
  param_values : Array[Int64],
) -> Array[Int64] {
  let values : Array[Int64] = []
  let mut i = 0
  while i < local_kinds.length() {
    let value = if i < param_values.length() && i < param_kinds.length() &&
      param_kinds[i] == 0x7f {
      param_values[i]
    } else {
      -1L
    }
    values.push(value)
    i = i + 1
  }
  let param_count = param_kinds.length()
  let mut prefix_end = instrs.length()
  let mut scan = 0
  while scan < instrs.length() {
    if gc_run_local_state_barrier(instrs[scan].opcode) {
      prefix_end = scan
      break
    }
    scan = scan + 1
  }
  let mut k = 0
  while k < prefix_end {
    gc_run_merge_write_i32(instrs, k, values, local_kinds, param_count)
    k = k + 1
  }
  if prefix_end < instrs.length() && instrs[prefix_end].opcode == 0x04 {
    let state = gc_run_copy_values(values)
    let mut cursor = prefix_end
    while cursor < instrs.length() && instrs[cursor].opcode == 0x04 {
      let (else_pos, end_pos) = gc_run_if_merge_layout(instrs, cursor)
      if end_pos < 0 {
        break
      }
      let then_hi = if else_pos >= 0 { else_pos } else { end_pos }
      let then_arm = gc_run_merge_arm_i32(
        instrs, cursor + 1, then_hi, state, local_kinds, param_count,
      )
      let else_arm = if else_pos >= 0 {
        gc_run_merge_arm_i32(
          instrs, else_pos + 1, end_pos, state, local_kinds, param_count,
        )
      } else {
        gc_run_copy_values(state)
      }
      let mut m = 0
      while m < state.length() {
        let a = then_arm[m]
        let b = else_arm[m]
        state[m] = if a >= 0L && b == a { a } else { -1L }
        m = m + 1
      }
      let mut next = end_pos + 1
      while next < instrs.length() &&
        !gc_run_local_state_barrier(instrs[next].opcode) {
        gc_run_merge_write_i32(instrs, next, state, local_kinds, param_count)
        next = next + 1
      }
      if next >= instrs.length() {
        return state
      }
      if instrs[next].opcode == 0x03 {
        let mut w = next
        while w < instrs.length() {
          let op = instrs[w].opcode
          if op == 0x21 || op == 0x22 {
            match instrs[w].imm {
              @wasm.Imm::Idx(target) =>
                if target >= 0 && target < state.length() {
                  state[target] = -1L
                }
              _ => ()
            }
          }
          w = w + 1
        }
        return state
      }
      if instrs[next].opcode != 0x04 {
        break
      }
      cursor = next
    }
  }
  let mut w = prefix_end
  while w < instrs.length() {
    let op = instrs[w].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[w].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 && target < values.length() {
            values[target] = -1L
          }
        _ => ()
      }
    }
    w = w + 1
  }
  values
}

///|
/// 把一条 `local.set`/`local.tee` 依次写入 i32/i64 局部状态：参数写入即
/// 失效，i32 局部的右值按 `gc_run_value_at` 求值，i64 局部的右值按纯 i64
/// 表达式窗口求值，未知右值置为未知。
fn gc_run_merge_write_i64(
  instrs : Array[@wasm.Instr],
  k : Int,
  i32_values : Array[Int64],
  i64_values : Array[Int64],
  local_kinds : Array[Int],
  param_count : Int,
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> Unit {
  let op = instrs[k].opcode
  if (op == 0x21 || op == 0x22) && k > 0 {
    match instrs[k].imm {
      @wasm.Imm::Idx(target) =>
        if target >= 0 && target < i64_values.length() {
          if target < param_count {
            i32_values[target] = -1L
            i64_values[target] = -1L
          } else if local_kinds[target] == 0x7f {
            let value = gc_run_value_at(instrs, k - 1, i32_values)
            i32_values[target] = if value >= 0L { value } else { -1L }
          } else if local_kinds[target] == 0x7e {
            let value = gc_run_i64_expression_value(
              instrs, k - 1, local_kinds, global_values, i64_global_values,
              i32_values, i64_values, -1, i64_results,
            )
            i64_values[target] = if value >= 0L { value } else { -1L }
          }
        }
      _ => ()
    }
  }
}

///|
/// 在一条直线型分支臂上按指令顺序更新 i32/i64 局部状态，返回
/// `(臂末 i32 状态, 臂末 i64 状态)`。
fn gc_run_merge_arm_i64(
  instrs : Array[@wasm.Instr],
  lo : Int,
  hi : Int,
  base_i32 : Array[Int64],
  base_i64 : Array[Int64],
  local_kinds : Array[Int],
  param_count : Int,
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> (Array[Int64], Array[Int64]) {
  let i32_arm : Array[Int64] = []
  let i64_arm : Array[Int64] = []
  let mut i = 0
  while i < base_i64.length() {
    i32_arm.push(base_i32[i])
    i64_arm.push(base_i64[i])
    i = i + 1
  }
  let mut k = lo
  while k < hi {
    gc_run_merge_write_i64(
      instrs, k, i32_arm, i64_arm, local_kinds, param_count, global_values,
      i64_global_values, i64_results,
    )
    k = k + 1
  }
  (i32_arm, i64_arm)
}

///|
/// 入口直线段（首个控制流指令之前）的 i64 局部已知值。已知 i64 参数来自
/// `param_values`：导出函数由 `--arg` 绑定，C37 起被调函数由直接调用点的
/// 已知元组传播；参数一旦被写入即失效。非参数局部的写入值由同一位置之前
/// 的纯 i64 表达式窗口求值，窗口可读取更早的已知 i64 局部、已知 i32 局部
/// 与已知 i32 全局常量。同一局部可以在控制流之前多次写入：来源未知的写入
/// 把值置为未知，其后仍可被已知写入恢复，最后一次写入的值在控制流之前
/// 生效。C41 起，若首个控制流指令是 void `if`/`else` 且两臂均为直线型，
/// 臂末对同一局部的值相同则在汇合点取该已知值；汇合后到首个循环之前的
/// 直线段继续按写入更新。C42 起无 `else` 的 void `if` 在条件为假时保留
/// 汇合前的值，只有 then 臂写入该相同已知值才合并；首个循环前连续的
/// void `if`/`else` 汇合可以链式生效。C43 起直接 `call`（0x10）不改变
/// 调用方局部，入口与级间扫描按直线型穿过它；链在函数末尾结束且其后没有
/// 控制流时返回链末状态供调用实参分析使用。首个循环及其之后的任一写入
/// 仍使该局部保持未知；来源未知或结果不在 0..2^63-1 时保持未知；C38 起
/// 零值写入是已知 0。
fn gc_run_known_i64_local_values(
  instrs : Array[@wasm.Instr],
  local_kinds : Array[Int],
  param_kinds : Array[Int],
  param_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i32_local_values : Array[Int64],
  i64_results : Array[Int64],
) -> Array[Int64] {
  let values : Array[Int64] = []
  let mut i = 0
  while i < local_kinds.length() {
    let seeded = if i < param_kinds.length() && param_kinds[i] == 0x7e &&
      i < param_values.length() {
      param_values[i]
    } else {
      -1L
    }
    values.push(seeded)
    i = i + 1
  }
  let param_count = param_kinds.length()
  let mut prefix_end = instrs.length()
  let mut scan = 0
  while scan < instrs.length() {
    if gc_run_local_state_barrier(instrs[scan].opcode) {
      prefix_end = scan
      break
    }
    scan = scan + 1
  }
  let mut k = 0
  while k < prefix_end {
    let op = instrs[k].opcode
    if (op == 0x21 || op == 0x22) && k > 0 {
      match instrs[k].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 && target < values.length() {
            if target < param_count {
              values[target] = -1L
            } else if local_kinds[target] == 0x7e {
              let value = gc_run_i64_expression_value(
                instrs, k - 1, local_kinds, global_values, i64_global_values,
                i32_local_values, values, -1, i64_results,
              )
              values[target] = if value >= 0L { value } else { -1L }
            }
          }
        _ => ()
      }
    }
    k = k + 1
  }
  if prefix_end < instrs.length() && instrs[prefix_end].opcode == 0x04 {
    let state_i32 = gc_run_copy_values(i32_local_values)
    let state_i64 = gc_run_copy_values(values)
    let mut cursor = prefix_end
    while cursor < instrs.length() && instrs[cursor].opcode == 0x04 {
      let (else_pos, end_pos) = gc_run_if_merge_layout(instrs, cursor)
      if end_pos < 0 {
        break
      }
      let then_hi = if else_pos >= 0 { else_pos } else { end_pos }
      let (then_i32, then_i64) = gc_run_merge_arm_i64(
        instrs, cursor + 1, then_hi, state_i32, state_i64, local_kinds,
        param_count, global_values, i64_global_values, i64_results,
      )
      let (else_i32, else_i64) = if else_pos >= 0 {
        gc_run_merge_arm_i64(
          instrs, else_pos + 1, end_pos, state_i32, state_i64, local_kinds,
          param_count, global_values, i64_global_values, i64_results,
        )
      } else {
        (gc_run_copy_values(state_i32), gc_run_copy_values(state_i64))
      }
      let mut m = 0
      while m < state_i64.length() {
        let a32 = then_i32[m]
        let b32 = else_i32[m]
        state_i32[m] = if a32 >= 0L && b32 == a32 { a32 } else { -1L }
        let a64 = then_i64[m]
        let b64 = else_i64[m]
        state_i64[m] = if a64 >= 0L && b64 == a64 { a64 } else { -1L }
        m = m + 1
      }
      let mut next = end_pos + 1
      while next < instrs.length() &&
        !gc_run_local_state_barrier(instrs[next].opcode) {
        gc_run_merge_write_i64(
          instrs, next, state_i32, state_i64, local_kinds, param_count,
          global_values, i64_global_values, i64_results,
        )
        next = next + 1
      }
      if next >= instrs.length() {
        return state_i64
      }
      if instrs[next].opcode == 0x03 {
        let mut w = next
        while w < instrs.length() {
          let op = instrs[w].opcode
          if op == 0x21 || op == 0x22 {
            match instrs[w].imm {
              @wasm.Imm::Idx(target) =>
                if target >= 0 && target < state_i64.length() {
                  state_i32[target] = -1L
                  state_i64[target] = -1L
                }
              _ => ()
            }
          }
          w = w + 1
        }
        return state_i64
      }
      if instrs[next].opcode != 0x04 {
        break
      }
      cursor = next
    }
  }
  let mut w = prefix_end
  while w < instrs.length() {
    let op = instrs[w].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[w].imm {
        @wasm.Imm::Idx(target) =>
          if target >= 0 && target < values.length() {
            values[target] = -1L
          }
        _ => ()
      }
    }
    w = w + 1
  }
  values
}

///|
/// 被调函数体是否可作为 C13–C19 参数传播的目标：至少一个参数且全部为
/// 整型（i32 或 i64），函数索引不在导出或元素段声明集合中，也不被常量
/// 表达式里的 `ref.func` 引用。这样该函数只能经直接调用进入，调用点的
/// 实参才能代表全部入口。C19 起两个及以上 i32 参数的函数体也可逐参数
/// 传播；C20 起实参由调用指令前的栈窗口求值，算术与 `local.set`/`local.tee`
/// 不再要求紧邻；C37 起 i64 参数与 i32/i64 混合参数也按逐参数元组传播。
fn gc_run_param_propagation_allowed(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  imported : Int,
  callee : Int,
  declared : Array[Int],
  const_uses : Array[@wasm.GcRefFuncUse],
) -> Bool {
  let kinds = gc_run_param_kinds(graph, m, callee)
  if kinds.length() == 0 {
    return false
  }
  for kind in kinds {
    if kind != 0x7f && kind != 0x7e {
      return false
    }
  }
  let index = imported + callee
  let mut allowed = true
  for item in declared {
    if item == index {
      allowed = false
    }
  }
  for entry in const_uses {
    if entry.value == index {
      allowed = false
    }
  }
  allowed
}

///|
/// 把直接调用点的已知实参传播到被调函数体。只处理至少一个参数且全部为
/// 整型（i32 或 i64）、不可被导出、元素段或常量 `ref.func` 间接进入的
/// 函数体。全部可达直接调用点给出同一个实参元组时，按该元组逐参数传播；
/// 给出多个已知元组时，把去重后的全部元组写入 `body_candidates`，由调用
/// 方逐个计算函数体最大成本并取最大值，`body_params` 仍记录逐分量最大的
/// 数值供布局使用。C38 起 i32 值取 0..2^31-1，i64 值取 0..2^63-1，零值
/// 元组按已知元组传播；0 落在被调函数的循环初值或上界位置时仍按
/// `loop-cycle` 拒绝。函数体可以
/// 继续包含调用：本轮按每个候选元组重建已知 i32 与 i64 局部，逐候选元组
/// 求调用点实参并把它作为下游被调函数的观测值，同时按候选元组枚举其调用
/// 边。实参统一由调用指令前的类型化栈窗口求值：`i32.const`/`i64.const`、
/// 调用方逐局部已知值数组中的 `local.get`、已知不可变 i32/i64 全局的
/// `global.get`、`local.set`/`local.tee`、全部 i32/i64 二元运算与比较，
/// 以及 0xAC/0xAD 与 0xC2..0xC4 的扩展；单参数与多参数共用同一窗口规则，
/// 槽位类型须与被调函数的参数类型一致。C45 起循环体内的调用点可以读取
/// 最内层循环头到调用的直线前缀写入：循环体任意位置的写入先按循环携带
/// 失效，再由前缀写入恢复，前缀内读取之后的写入仍使该值未观测。C46 起
/// 前缀中的 void `if`/`else` 按两臂同值汇合恢复局部，无 `else` 时只有 then
/// 臂写入相同值才保留汇合前的值；C47 起汇合可以嵌套在多级 void `if` 中。
///
/// `order` 是 DFS 后序，反转后即为调用图的拓扑序：先处理根，再处理被调
/// 函数，因此轮到某个函数体时，它的全部可达直接调用点都已累加完毕；本轮
/// 参数确定后立即重建该函数体的逐局部已知值，供其调用点使用。
fn gc_run_propagate_params(
  graph : @wasm.GcTypeGraph,
  m : @wasm.Module,
  imported : Int,
  body_count : Int,
  order : Array[Int],
  body_params : Array[Array[Int64]],
  body_local_kinds : Array[Array[Int]],
  body_values : Array[Array[Int64]],
  body_candidates : Array[Array[Array[Int64]]],
  declared : Array[Int],
  const_uses : Array[@wasm.GcRefFuncUse],
) -> Unit {
  let allowed : Array[Bool] = []
  let calls : Array[Int] = []
  let unknown : Array[Bool] = []
  let observed : Array[Array[Array[Int64]]] = []
  let param_kinds_all : Array[Array[Int]] = []
  let mut init = 0
  while init < body_count {
    allowed.push(
      gc_run_param_propagation_allowed(
        graph, m, imported, init, declared, const_uses,
      ),
    )
    calls.push(0)
    unknown.push(false)
    observed.push([])
    param_kinds_all.push(gc_run_param_kinds(graph, m, init))
    init = init + 1
  }
  let global_values = gc_run_known_global_values(graph, m)
  let i64_global_values = gc_run_known_i64_global_values(graph, m)
  let i64_results = gc_run_direct_i64_results(
    graph, m, imported, body_count, global_values, i64_global_values,
  )
  let mut cursor = order.length()
  while cursor > 0 {
    cursor = cursor - 1
    let node = order[cursor]
    let instrs = m.codes[node].instrs
    if body_params[node].length() == 0 && allowed[node] && calls[node] > 0 &&
      !unknown[node] && observed[node].length() > 0 {
      let first = observed[node][0]
      let mut same = true
      for tuple in observed[node] {
        if !gc_run_param_tuple_equal(first, tuple) {
          same = false
        }
      }
      if same {
        for value in first {
          body_params[node].push(value)
        }
      } else {
        let maxima : Array[Int64] = []
        for value in first {
          maxima.push(value)
        }
        for tuple in observed[node] {
          let mut present = false
          for cand in body_candidates[node] {
            if gc_run_param_tuple_equal(cand, tuple) {
              present = true
            }
          }
          if !present {
            body_candidates[node].push(tuple)
          }
          let mut i = 0
          while i < maxima.length() {
            if tuple[i] > maxima[i] {
              maxima[i] = tuple[i]
            }
            i = i + 1
          }
        }
        for value in maxima {
          body_params[node].push(value)
        }
      }
    }
    let param_kinds = param_kinds_all[node]
    body_values[node] = gc_run_known_local_values(
      instrs, body_local_kinds[node], param_kinds, body_params[node],
    )
    let i64_values = gc_run_known_i64_local_values(
      instrs, body_local_kinds[node], param_kinds, body_params[node],
      global_values, i64_global_values, body_values[node], i64_results,
    )
    let open_ends = gc_run_open_ends(instrs)
    let contexts : Array[(Array[Int64], Array[Int64])] = []
    if body_candidates[node].length() > 0 {
      for cand in body_candidates[node] {
        let cand_values = gc_run_known_local_values(
          instrs, body_local_kinds[node], param_kinds, cand,
        )
        contexts.push(
          (
            cand_values,
            gc_run_known_i64_local_values(
              instrs, body_local_kinds[node], param_kinds, cand,
              global_values, i64_global_values, cand_values, i64_results,
            ),
          ),
        )
      }
    } else {
      contexts.push((body_values[node], i64_values))
    }
    for context in contexts {
      let (caller_values, caller_i64_values) = context
      let mut k = 0
      while k < instrs.length() {
        let op = instrs[k].opcode
        if op == 0x10 || op == 0x12 {
          let target = match instrs[k].imm {
            @wasm.Imm::Idx(value) => value
            _ => -1
          }
          let callee = target - imported
          if callee >= 0 && callee < body_count && callee != node &&
            allowed[callee] {
            calls[callee] = calls[callee] + 1
            let arity = param_kinds_all[callee].length()
            let (dominance_i32, dominance_i64) = gc_run_loop_prefix_values(
              instrs, k, body_local_kinds[node], param_kinds.length(),
              caller_values, caller_i64_values, global_values,
              i64_global_values, i64_results, open_ends,
            )
            let arguments = gc_run_call_arguments(
              instrs, k, param_kinds_all[callee], param_kinds,
              body_local_kinds[node], caller_values, caller_i64_values,
              global_values, i64_global_values, i64_results,
              dominance_i32.length() > 0, dominance_i32, dominance_i64,
            )
            let mut known = arguments.length() == arity
            for value in arguments {
              if value < 0L {
                known = false
              }
            }
            if !known {
              unknown[callee] = true
            } else {
              observed[callee].push(arguments)
            }
          }
        }
        k = k + 1
      }
    }
  }
}

///|
/// C88：规范循环的步长可以来自字面常量、已知非计数器局部或已知不可变
/// 全局。返回（步长值, 局部索引）；字面量与全局的局部索引为 -1。未知
/// 局部、类型不符、值为 0 或被读作步长的计数器本身都返回 (-1, -1)。
/// C93 起入口值未知的步长局部还可以来自循环体内最近的同值写入：
/// `gc_run_loop_body_step_source` 从读取处向前扫描到循环头，求值该写入的
/// 纯常量窗口；窗口只读常量、条件全局与常量来源调用结果，因此每轮相同。
/// 入口值已知的步长局部仍要求循环体内的每次写入折叠为同一值，由
/// `gc_run_loop_trip` 的结体扫描检查。C94 起 i64 形状的步长槽位还可以是
/// 常量来源的零参数单 i64 结果直接调用（0x10），结果须至少为 1；i32 形状
/// 的调用结果需要包裹、占两个槽位，尾部位置不变式尚未重构，保持
/// `loop-cycle`。
fn gc_run_loop_step_value(
  instrs : Array[@wasm.Instr],
  at : Int,
  start : Int,
  kind : Int,
  counter : Int,
  local_kinds : Array[Int],
  known_values : Array[Int64],
  global_values : Array[Int64],
  i64_local_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> (Int64, Int) {
  let ins = instrs[at]
  if kind == 0x7f && ins.opcode == 0x41 {
    match ins.imm {
      @wasm.Imm::I32(value) => return (value.to_int64(), -1)
      _ => ()
    }
  } else if kind == 0x7e && ins.opcode == 0x42 {
    match ins.imm {
      @wasm.Imm::I64(value) => return (value, -1)
      _ => ()
    }
  } else if ins.opcode == 0x20 {
    match ins.imm {
      @wasm.Imm::Idx(index) =>
        if index >= 0 && index < local_kinds.length() &&
          local_kinds[index] == kind && index != counter {
          let value = if kind == 0x7f {
            known_values[index]
          } else {
            i64_local_values[index]
          }
          if value >= 1L {
            return (value, index)
          }
          let expected = if kind == 0x7f { 1 } else { 0 }
          let (body_value, body_index) = gc_run_loop_body_step_source(
            instrs, at, start, index, expected, global_values, i64_global_values,
            i64_results,
          )
          if body_index >= 0 {
            return (body_value, body_index)
          }
        }
      _ => ()
    }
  } else if ins.opcode == 0x23 {
    match ins.imm {
      @wasm.Imm::Idx(index) =>
        if kind == 0x7f {
          if index >= 0 && index < global_values.length() &&
            global_values[index] >= 1L {
            return (global_values[index], -1)
          }
        } else if index >= 0 && index < i64_global_values.length() &&
          i64_global_values[index] >= 1L {
          return (i64_global_values[index], -1)
        }
      _ => ()
    }
  } else if ins.opcode == 0x10 && kind == 0x7e {
    // C94：i64 步长槽位可以是常量来源的零参数 i64 直接调用。`i64_results`
    // 由已知全局值构建：不可变全局与全程序写入不变的可变全局已知，读取
    // 写入异值可变全局的被调者为未知。结果在整个分析中为常量；结果未知、
    // 为零或为负时不作步长。i32 形状的包裹结果占两个槽位，尾部位置不变式
    // 尚未重构，仍保持 `loop-cycle`。
    let target = match ins.imm {
      @wasm.Imm::Idx(value) => value
      _ => -1
    }
    let value = gc_run_direct_i64_result_at(i64_results, target)
    if value >= 1L {
      return (value, -1)
    }
  }
  (-1L, -1)
}

///|
/// C93：循环体内同值步长来源。从步长读取处向前扫描到循环头为止，取最近的
/// 同类型非计数器局部写入，用空局部表求值其写前窗口：窗口只读常量、条件
/// 全局与常量来源调用结果时，该值在每一轮相同。遇到控制、分支、跳转或
/// 尾部调用指令即停止，只接受每条到达读取处的路径都会执行的写入。入口
/// 前缀内的每次写入还须折叠为同一个值：入口写入不同值时本函数保持
/// `loop-cycle`，作为本轮保守的安全切片。返回（值, 局部索引）；找不到
/// 写入、窗口未知、类型不符或值小于 1 时返回 (-1, -1)。
fn gc_run_loop_body_step_source(
  instrs : Array[@wasm.Instr],
  at : Int,
  start : Int,
  source : Int,
  expected_kind : Int,
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_results : Array[Int64],
) -> (Int64, Int) {
  let no_i32 : Array[Int64] = []
  let no_i64 : Array[Int64] = []
  let mut i = at - 1
  while i > start {
    let op = instrs[i].opcode
    if op == 0x21 || op == 0x22 {
      match instrs[i].imm {
        @wasm.Imm::Idx(target) =>
          if target == source {
            let (value, kind) = gc_run_literal_window_value(
              instrs, i, no_i32, no_i64, global_values, i64_global_values,
              i64_results, gc_run_empty_call_context(),
            )
            if value < 0L || kind < 0 || kind != expected_kind || value < 1L {
              return (-1L, -1)
            }
            // 入口前缀内的每次写入也须折叠为同一个值。入口写入不同值时
            // 保持 C88 的 loop-cycle（如 i32-step-written：入口 2、体内 1），
            // 这是本轮保守的安全切片。
            let mut e = 0
            while e < start {
              let ep = instrs[e].opcode
              if ep == 0x21 || ep == 0x22 {
                match instrs[e].imm {
                  @wasm.Imm::Idx(target) =>
                    if target == source {
                      let (entry_value, entry_kind) = gc_run_literal_window_value(
                        instrs, e, no_i32, no_i64, global_values,
                        i64_global_values, i64_results,
                        gc_run_empty_call_context(),
                      )
                      if entry_value < 1L || entry_kind != expected_kind ||
                        entry_value != value {
                        return (-1L, -1)
                      }
                    }
                  _ => ()
                }
              }
              e = e + 1
            }
            return (value, source)
          }
        _ => ()
      }
    } else if op == 0x00 || (op >= 0x02 && op <= 0x0F) ||
      (op >= 0x12 && op <= 0x15) {
      break
    }
    i = i - 1
  }
  (-1L, -1)
}

///|
/// 识别一个规范的有界递减或递增循环并返回迭代次数。
///
/// i32 递减形状：
/// `i32.const C; local.set L; loop … local.get L; i32.const S; i32.sub;
/// local.tee L; br_if 0; end`，C ≥ 1、S ≥ 1 且 C 是 S 的整数倍，迭代
/// 次数为 C/S；
/// i64 递减形状：
/// `i64.const C; local.set L; loop … local.get L; i64.const S; i64.sub;
/// local.tee L; i64.eqz; i32.eqz; br_if 0; end`，条件同上；
/// i32/i64 递增形状：
/// `const 0; local.set L; loop … local.get L; const S; add; local.tee L;
/// const C; lt_u; br_if 0; end`，C ≥ 1、S ≥ 1，迭代次数为
/// `ceil(C/S)`。
/// i32 形状中的初值 `C`（递减）或上界 `C`（递增）可以是指令 `local.get P`
/// 读取的 i32 局部；此时 `known_values[P]` 必须来自导出调用实参、C13 的
/// 直接调用点传播，或入口直线段中赋值一次的 i32 局部。参数或局部在函数
/// 体内被多次写入、来源未知或赋值位于控制流之后时保持未知。
/// i32 形状中的初值/上界是一个纯 i32 表达式窗口：从 `local.set L` 前或
/// `lt_u` 前的最后一条指令向前按栈效果收集一个值，只允许 `i32.const`、
/// 已知 `local.get`、已知 `global.get` 与 0x6A..0x78 的全部 i32 二元运算
/// （32 位环绕；C38 起窗口内的中间值可以是 0，但最终结果仍须在
/// 1..2^31-1）；C39 起窗口可以写入非计数器局部并在窗口内重建其已知值，
/// 但不得写入或读取计数器 L。`global.get G`
/// 的值来自已知全局值域：只有不可变 i32、单个 `i32.const 0..2^31-1`
/// 初始化的定义全局才可得；导入、可变、负值及其他初始化形式保持
/// `loop-cycle`，C38 起零值全局是已知 0 但作为循环界仍保持 `loop-cycle`。
/// C50 起 i64 初值与上界窗口还可以包含结果为已知的非负 `i64` 的直接调用
/// （0x10）：被调函数按 C48/C49 的纯表达式规则求值，调用点在递减形状的
/// 初值处只执行一次，在递增形状的上界处每轮执行一次但结果是常量；i32
/// 窗口与循环步长仍只接受原有操作码，直接调用保持 `loop-cycle`。
/// C88 起四种规范形状的步长 S 可以是已知非计数器 `local.get` 或已知
/// `global.get`：局部步长按入口已知值求值，循环体内任何对它的
/// 0x21/0x22 写入都使形状回到 `loop-cycle`；全局步长来自已知全局值域，
/// 含 C51 起证明写入不变的可变全局。C93 起入口值未知的局部步长还可以
/// 来自循环体内最近的同值写入：从步长读取处向前扫描到循环头，最近的
/// 同类型写入须由空局部表上的纯窗口求值（只读常量、条件全局与常量来源
/// 调用结果），且入口前缀内对同一步长局部的每次写入折叠为同一个值；
/// 结体扫描要求循环体内的其余写入也折叠为该值，条件分支内的写入因回扫
/// 遇到控制指令而保持 `loop-cycle`。入口与体内写入值不同时（如入口 2、
/// 体内 1）仍回到 `loop-cycle`：本轮按“全程序同值”证明，最近的体内写入
/// 在读取处占优这一更强事实只在单测中描述。步长值仍须至少为 1，等零递减
/// 形状仍要求初值整除步长。C94 起 i64 递减（`eqz` 与有符号比较）与 i64
/// 递增形状的步长槽位可以是常量来源的零参数单 i64 直接调用：被调函数按
/// C48/C49 的纯表达式规则求值，读取的全局须在已知全局数组中（不可变全局
/// 与全程序写入不变的可变全局），结果在整个分析中为常量且
/// 至少为 1；i32 形状的包裹结果占两个槽位，尾部位置不变式未重构，保持
/// `loop-cycle`。C95 起 i64 递减尾部还可以是 `call, local.set L,
/// local.get L, i64.eqz, i32.eqz, br_if`：被调者的零参数单 i64 已知结果
/// 每轮把计数器刷新为同一个值，结果为零时第一轮刷新后条件退出、循环恰
/// 执行一轮；结果未知或非零保持 `loop-cycle`。C89 起规范递减形状还接受
/// `i32.ge_s`/`i64.ge_s`
/// 与字面零的比较：循环在计数器非负时继续，迭代次数为
/// `floor(初值/步长) + 1`；初值至少为 1，商达到 i64 最大值（步长 1、
/// 初值为 i64 最大值）时上界溢出，按 `loop-cycle` 拒绝。C90 起同一规范
/// 尾部还接受 `eq`/`ne`/`lt_s`/`le_s` 与字面 0/1 的比较，以及
/// `gt_s`/`ge_s` 与 1 的比较：`gt_s` 按 `ceil((初值-常量)/步长)`（初值
/// 不大于常量时 1 次）、`ge_s` 按 `floor((初值-常量)/步长) + 1`、
/// `lt_s`/`le_s` 只在首轮结果已使比较为假时接受 1 次、`eq` 在首轮结果
/// 恰等于常量时 2 次否则 1 次、`ne` 只在初值大于常量且差整除步长时接受
/// `(初值-常量)/步长`；其余组合的计数器继续减小且比较恒真，按
/// `loop-cycle` 拒绝。无符号比较与 2 以上的常量保持 `loop-cycle`。
/// 循环体内除以 `local.tee L` 更新计数器或 C95 的单次刷新 `local.set L`
/// 外不得写 L，也不得包含不可枚举的间接调用；直接调用、直接尾调用与可枚举
/// 目标集合的 `call_indirect` 按外层循环迭代次数加权计入调用边。任何不匹配
/// 都按 `loop-cycle` 拒绝。
fn gc_run_loop_trip(
  instrs : Array[@wasm.Instr],
  start : Int,
  end : Int,
  local_kinds : Array[Int],
  allow_indirect : Bool,
  known_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_local_values : Array[Int64],
  i64_results : Array[Int64],
) -> Int64 raise @wasm.LfError {
  let loop_offset = instrs[start].offset
  match instrs[start].imm {
    @wasm.Imm::BlockType(value) =>
      if value.to_int() != 0x40 {
        gc_run_loop_unbounded(loop_offset)
      }
    _ => gc_run_loop_unbounded(loop_offset)
  }
  if start < 2 || end < start + 5 {
    gc_run_loop_unbounded(loop_offset)
  }
  let init_const = instrs[start - 2]
  let init_set = instrs[start - 1]
  if init_set.opcode != 0x21 {
    gc_run_loop_unbounded(init_set.offset)
  }
  let mut init_kind = 0
  let mut init_i32 = 0
  let mut init_i64 : Int64 = 0L
  let counter = match init_set.imm {
    @wasm.Imm::Idx(value) => value
    _ => {
      gc_run_loop_unbounded(init_set.offset)
      0
    }
  }
  let counter_kind = if counter >= 0 && counter < local_kinds.length() {
    local_kinds[counter]
  } else {
    0
  }
  if init_const.opcode == 0x42 {
    init_kind = 0x7e
    match init_const.imm {
      @wasm.Imm::I64(value) => init_i64 = value
      _ => gc_run_loop_unbounded(init_const.offset)
    }
  } else if counter_kind == 0x7e {
    let value = gc_run_i64_expression_value(
      instrs, start - 2, local_kinds, global_values, i64_global_values,
      known_values, i64_local_values, counter, i64_results,
    )
    if value < 1L {
      gc_run_loop_unbounded(init_const.offset)
    }
    init_kind = 0x7e
    init_i64 = value
  } else {
    let zero_init = if init_const.opcode == 0x41 {
      match init_const.imm {
        @wasm.Imm::I32(value) => value == 0
        _ => false
      }
    } else {
      false
    }
    if zero_init {
      init_kind = 0x7f
      init_i32 = 0
    } else {
      let value = gc_run_loop_expression_value(
        instrs, start - 2, local_kinds, known_values, global_values, counter,
        i64_results,
      )
      if value < 1L {
        gc_run_loop_unbounded(init_const.offset)
      }
      init_kind = 0x7f
      init_i32 = value.to_int()
    }
  }
  if counter < 0 || counter >= local_kinds.length() ||
    local_kinds[counter] != init_kind {
    gc_run_loop_unbounded(init_set.offset)
  }
  let br = instrs[end - 1]
  if br.opcode != 0x0D {
    gc_run_loop_unbounded(br.offset)
  }
  let tail_head = instrs[end - 2].opcode
  let mut signed_desc = tail_head == 0x46 || tail_head == 0x47 ||
    tail_head == 0x4A || tail_head == 0x4C || tail_head == 0x4E ||
    tail_head == 0x51 || tail_head == 0x52 || tail_head == 0x55 ||
    tail_head == 0x57 || tail_head == 0x59
  if (tail_head == 0x48 || tail_head == 0x53) && end >= start + 7 {
    // lt_s 同时是递增形状的比较操作码；只有 get/sub/tee 三者都指向计数器
    // 时才按递减形状处理，否则留给递增分支。
    let get = instrs[end - 7]
    let sub = instrs[end - 5]
    let tee = instrs[end - 4]
    if get.opcode == 0x20 && tee.opcode == 0x22 &&
      (sub.opcode == 0x6B || sub.opcode == 0x7D) {
      let get_local = match get.imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let tee_local = match tee.imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if get_local == counter && tee_local == counter {
        signed_desc = true
      }
    }
  }
  let mut trip : Int64 = 0L
  let mut tee_index = -1
  let mut refresh_index = -1
  let mut step_local = -1
  let mut step_total : Int64 = 0L
  if tail_head == 0x22 {
    // i32 递减：get, const 1, sub, tee, br_if。tee 留下的 i32 直接作为条件。
    if init_kind != 0x7f || end < start + 5 {
      gc_run_loop_unbounded(loop_offset)
    }
    let get = instrs[end - 5]
    let one = instrs[end - 4]
    let sub = instrs[end - 3]
    let tee = instrs[end - 2]
    if get.opcode != 0x20 || tee.opcode != 0x22 || sub.opcode != 0x6B {
      gc_run_loop_unbounded(br.offset)
    }
    let get_local = match get.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(get.offset)
        0
      }
    }
    let tee_local = match tee.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(tee.offset)
        0
      }
    }
    if get_local != counter || tee_local != counter {
      gc_run_loop_unbounded(br.offset)
    }
    let (step_value, step_index) = gc_run_loop_step_value(
      instrs, end - 4, start, 0x7f, counter, local_kinds, known_values,
      global_values, i64_local_values, i64_global_values, i64_results,
    )
    step_local = step_index
    step_total = step_value
    if step_value < 1L {
      gc_run_loop_unbounded(one.offset)
    }
    let step = step_value
    let count = init_i32.to_int64()
    if count < 1L || count % step != 0L {
      gc_run_loop_unbounded(init_const.offset)
    }
    trip = count / step
    tee_index = end - 2
  } else if tail_head == 0x45 {
    // i64 递减：get, i64.const 1, i64.sub, tee, i64.eqz, i32.eqz, br_if。
    if init_kind != 0x7e || end < start + 7 {
      gc_run_loop_unbounded(loop_offset)
    }
    let maybe_call = instrs[end - 6]
    let maybe_set = instrs[end - 5]
    let maybe_get = instrs[end - 4]
    let maybe_eqz64 = instrs[end - 3]
    let maybe_eqz32 = instrs[end - 2]
    let refresh_shape = maybe_call.opcode == 0x10 &&
      maybe_set.opcode == 0x21 && maybe_get.opcode == 0x20 &&
      maybe_eqz64.opcode == 0x50 && maybe_eqz32.opcode == 0x45
    if refresh_shape {
      // C95：i64 递减逐轮刷新：call, 计数器 local.set, 计数器 local.get,
      // i64.eqz, i32.eqz, br_if。被调者的已知 i64 结果在整个分析中为常量，
      // 每轮都把计数器刷新为同一个值；结果为零时第一轮刷新后条件立即退出，
      // 循环恰执行一轮。结果未知或非零时保持 `loop-cycle`：非零刷新使条件
      // 恒为继续，循环不终止；未知结果没有逐轮值域证明。
      let set_local = match maybe_set.imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let get_local = match maybe_get.imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      if set_local != counter || get_local != counter {
        gc_run_loop_unbounded(br.offset)
      }
      let target = match maybe_call.imm {
        @wasm.Imm::Idx(value) => value
        _ => -1
      }
      let value = gc_run_direct_i64_result_at(i64_results, target)
      if value != 0L {
        gc_run_loop_unbounded(maybe_call.offset)
      }
      trip = 1L
      refresh_index = end - 5
    } else {
    let get = instrs[end - 7]
    let one = instrs[end - 6]
    let sub = instrs[end - 5]
    let tee = instrs[end - 4]
    let eqz64 = instrs[end - 3]
    let eqz32 = instrs[end - 2]
    if get.opcode != 0x20 || tee.opcode != 0x22 || sub.opcode != 0x7D ||
      eqz64.opcode != 0x50 || eqz32.opcode != 0x45 {
      gc_run_loop_unbounded(br.offset)
    }
    let get_local = match get.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(get.offset)
        0
      }
    }
    let tee_local = match tee.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(tee.offset)
        0
      }
    }
    if get_local != counter || tee_local != counter {
      gc_run_loop_unbounded(br.offset)
    }
    let (step_value, step_index) = gc_run_loop_step_value(
      instrs, end - 6, start, 0x7e, counter, local_kinds, known_values,
      global_values, i64_local_values, i64_global_values, i64_results,
    )
    step_local = step_index
    step_total = step_value
    if step_value < 1L {
      gc_run_loop_unbounded(one.offset)
    }
    let step = step_value
    if init_i64 < 1L || init_i64 % step != 0L {
      gc_run_loop_unbounded(init_const.offset)
    }
    trip = init_i64 / step
    tee_index = end - 4
    }
  } else if signed_desc {
    // 有符号递减：get, 步长, sub, tee, 常量 0/1, 有符号比较, br_if。
    // C87 起接受 gt_s（0x4A/0x55）与 0，C89 起接受 ge_s（0x4E/0x59）
    // 与 0；C90 起接受 eq（0x46/0x51）、ne（0x47/0x52）、lt_s
    // （0x48/0x53）、le_s（0x4C/0x57）与 0/1 常量，以及 gt_s/ge_s 与 1。
    if end < start + 7 {
      gc_run_loop_unbounded(loop_offset)
    }
    let get = instrs[end - 7]
    let one = instrs[end - 6]
    let sub = instrs[end - 5]
    let tee = instrs[end - 4]
    let bound_const = instrs[end - 3]
    let compare = instrs[end - 2]
    if get.opcode != 0x20 || tee.opcode != 0x22 || compare.opcode != tail_head {
      gc_run_loop_unbounded(br.offset)
    }
    let get_local = match get.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(get.offset)
        0
      }
    }
    let tee_local = match tee.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(tee.offset)
        0
      }
    }
    if get_local != counter || tee_local != counter {
      gc_run_loop_unbounded(br.offset)
    }
    let i32_compare = tail_head == 0x46 || tail_head == 0x47 ||
      tail_head == 0x48 || tail_head == 0x4A || tail_head == 0x4C ||
      tail_head == 0x4E
    let mut compare_const : Int64 = 0L
    if i32_compare {
      if init_kind != 0x7f || sub.opcode != 0x6B || bound_const.opcode != 0x41 {
        gc_run_loop_unbounded(br.offset)
      }
      match bound_const.imm {
        @wasm.Imm::I32(value) => compare_const = value.to_int64()
        _ => gc_run_loop_unbounded(bound_const.offset)
      }
    } else {
      if init_kind != 0x7e || sub.opcode != 0x7D || bound_const.opcode != 0x42 {
        gc_run_loop_unbounded(br.offset)
      }
      match bound_const.imm {
        @wasm.Imm::I64(value) => compare_const = value
        _ => gc_run_loop_unbounded(bound_const.offset)
      }
    }
    let step_kind = if i32_compare {
      0x7f
    } else {
      0x7e
    }
    if compare_const != 0L && compare_const != 1L {
      gc_run_loop_unbounded(bound_const.offset)
    }
    let (step_value, step_index) = gc_run_loop_step_value(
      instrs, end - 6, start, step_kind, counter, local_kinds, known_values,
      global_values, i64_local_values, i64_global_values, i64_results,
    )
    step_local = step_index
    step_total = step_value
    if step_value < 1L {
      gc_run_loop_unbounded(one.offset)
    }
    let step = step_value
    let count = if i32_compare {
      init_i32.to_int64()
    } else {
      init_i64
    }
    if count < 1L {
      gc_run_loop_unbounded(init_const.offset)
    }
    if tail_head == 0x4A || tail_head == 0x55 {
      // gt_s：计数器大于常量时继续；停在第一个不大于常量的值。
      let gap = count - compare_const
      if gap < 1L {
        trip = 1L
      } else {
        trip = gap / step
        if gap % step != 0L {
          trip = trip + 1L
        }
      }
    } else if tail_head == 0x4E || tail_head == 0x59 {
      // ge_s：停在第一个小于常量的值；商达到 i64 最大值时上界溢出。
      let quotient = (count - compare_const) / step
      if quotient == 9223372036854775807L {
        gc_run_loop_unbounded(init_const.offset)
      }
      trip = quotient + 1L
    } else if tail_head == 0x48 || tail_head == 0x53 {
      // lt_s：只有首轮结果不小于常量时停止；否则计数器继续减小，
      // 首轮之后的比较恒为真。
      if count - step < compare_const {
        gc_run_loop_unbounded(init_const.offset)
      }
      trip = 1L
    } else if tail_head == 0x4C || tail_head == 0x57 {
      // le_s：只有首轮结果大于常量时停止；否则同理恒为真。
      if count - step <= compare_const {
        gc_run_loop_unbounded(init_const.offset)
      }
      trip = 1L
    } else if tail_head == 0x46 || tail_head == 0x51 {
      // eq：序列严格递减，只有首轮恰好等于常量时再执行一轮。
      if count - step == compare_const {
        trip = 2L
      } else {
        trip = 1L
      }
    } else {
      // ne：只有序列恰好到达常量时停止；否则比较恒为真。
      if compare_const >= count || (count - compare_const) % step != 0L {
        gc_run_loop_unbounded(init_const.offset)
      }
      trip = (count - compare_const) / step
    }
    tee_index = end - 4
  } else if tail_head == 0x49 || tail_head == 0x54 || tail_head == 0x48 ||
    tail_head == 0x53 {
    // 递增：get, const 1, add, tee, 初值/上界表达式, lt_u, br_if。
    if end < start + 7 {
      gc_run_loop_unbounded(loop_offset)
    }
    let bound = instrs[end - 3]
    let lt = instrs[end - 2]
    let mut bound_start = end - 3
    if bound.opcode == 0x42 {
      bound_start = end - 3
    } else if init_kind == 0x7e {
      bound_start = gc_run_i64_expression_start(instrs, end - 3, i64_results)
    } else {
      bound_start = gc_run_loop_expression_start(instrs, end - 3, i64_results)
    }
    if bound_start < start + 5 {
      gc_run_loop_unbounded(bound.offset)
    }
    let get = instrs[bound_start - 4]
    let one = instrs[bound_start - 3]
    let add = instrs[bound_start - 2]
    let tee = instrs[bound_start - 1]
    if get.opcode != 0x20 || tee.opcode != 0x22 {
      gc_run_loop_unbounded(br.offset)
    }
    let get_local = match get.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(get.offset)
        0
      }
    }
    let tee_local = match tee.imm {
      @wasm.Imm::Idx(value) => value
      _ => {
        gc_run_loop_unbounded(tee.offset)
        0
      }
    }
    if get_local != counter || tee_local != counter {
      gc_run_loop_unbounded(br.offset)
    }
    let (step_value, step_index) = gc_run_loop_step_value(
      instrs, bound_start - 3, start, init_kind, counter, local_kinds,
      known_values, global_values, i64_local_values, i64_global_values,
      i64_results,
    )
    step_local = step_index
    step_total = step_value
    if step_value < 1L {
      gc_run_loop_unbounded(one.offset)
    }
    let step = step_value
    if init_kind == 0x7f {
      if add.opcode != 0x6A || (lt.opcode != 0x49 && lt.opcode != 0x48) {
        gc_run_loop_unbounded(br.offset)
      }
      let bound_value = gc_run_loop_expression_value(
        instrs, end - 3, local_kinds, known_values, global_values, counter,
        i64_results,
      )
      if bound_value < 1L {
        gc_run_loop_unbounded(bound.offset)
      }
      if lt.opcode == 0x48 && bound_value > 2147483647L - (step - 1L) {
        gc_run_loop_unbounded(bound.offset)
      }
      let b = bound_value
      let init = init_i32.to_int64()
      if b <= init {
        trip = 1L
      } else {
        let span = b - init
        trip = span / step
        if span % step != 0L {
          trip = trip + 1L
        }
      }
    } else {
      if add.opcode != 0x7C || (lt.opcode != 0x54 && lt.opcode != 0x53) {
        gc_run_loop_unbounded(br.offset)
      }
      let bound_value = gc_run_i64_expression_value(
        instrs, end - 3, local_kinds, global_values, i64_global_values,
        known_values, i64_local_values, counter, i64_results,
      )
      if bound_value < 1L {
        gc_run_loop_unbounded(bound.offset)
      }
      if lt.opcode == 0x53 &&
        bound_value > 9223372036854775807L - (step - 1L) {
        gc_run_loop_unbounded(bound.offset)
      }
      let b = bound_value
      if b <= init_i64 {
        trip = 1L
      } else {
        let span = b - init_i64
        trip = span / step
        if span % step != 0L {
          trip = trip + 1L
        }
      }
    }
    tee_index = bound_start - 1
  } else {
    gc_run_loop_unbounded(br.offset)
  }
  let no_i32 : Array[Int64] = []
  let no_i64 : Array[Int64] = []
  let mut k = start + 1
  while k < end {
    let op = instrs[k].opcode
    if gc_run_indirect_opcode(op) &&
      !(op == 0x12 || (op == 0x11 && allow_indirect)) {
      gc_run_loop_unbounded(instrs[k].offset)
    }
    if (op == 0x21 || op == 0x22) && k != tee_index && k != refresh_index {
      match instrs[k].imm {
        @wasm.Imm::Idx(value) =>
          if value == counter {
            gc_run_loop_unbounded(instrs[k].offset)
          } else if step_local >= 0 && value == step_local {
            // C93：步长局部在循环体内写入时，只有每轮写入同一个已知值才
            // 保留有界判定；窗口只读常量、条件全局与常量来源调用结果，
            // 与入口值未知时的求值口径相同。
            let (written, written_kind) = gc_run_literal_window_value(
              instrs, k, no_i32, no_i64, global_values, i64_global_values,
              i64_results, gc_run_empty_call_context(),
            )
            let expected = if value >= 0 && value < local_kinds.length() &&
              local_kinds[value] == 0x7e {
              0
            } else {
              1
            }
            if written < 0L || written_kind != expected ||
              written != step_total {
              gc_run_loop_unbounded(instrs[k].offset)
            }
          }
        _ => ()
      }
    }
    k = k + 1
  }
  trip
}

///|
/// C71：`br_table` 的选择子在紧邻前一条指令为 `i32.const` 且值为非负
/// 字面值时是唯一索引。索引小于目标向量长度时取 `targets[selector]`，
/// 否则取 `default`；返回该标签深度。选择子未知、为负字面值或超出数组
/// 边界时返回 -1，调用方按全部目标处理。
fn gc_run_literal_br_table_depth(
  instrs : Array[@wasm.Instr],
  k : Int,
  targets : Array[Int],
  default : Int,
) -> Int {
  if k <= 0 || k > instrs.length() {
    return -1
  }
  let prev = instrs[k - 1]
  if prev.opcode != 0x41 {
    return -1
  }
  match prev.imm {
    @wasm.Imm::I32(value) =>
      if value < 0 {
        -1
      } else if value.to_int64() < targets.length().to_int64() {
        targets[value]
      } else {
        default
      }
    _ => -1
  }
}

///|
/// 记录一条指向 `loop` 的分支。只有循环体末尾的单条 `br_if` 可以构成
/// 有界循环；其余回边（`br`、`br_table` 或多条分支）一律记为不可界。
/// C71 起 `br_table` 由字面选择子收窄到唯一标签，未命中标签不记录。
fn gc_run_record_back_edge(
  op : Int,
  depth : Int,
  site : Int,
  starts : Array[Int],
  kinds : Array[Int],
  back_count : Array[Int],
  back_site : Array[Int],
  back_bad : Array[Bool],
) -> Unit {
  if depth >= 0 && depth < starts.length() {
    let frame = starts.length() - 1 - depth
    if kinds[frame] == 0x03 {
      let loop_start = starts[frame]
      back_count[loop_start] = back_count[loop_start] + 1
      if op != 0x0D || back_count[loop_start] > 1 {
        back_bad[loop_start] = true
      }
      if back_site[loop_start] < 0 {
        back_site[loop_start] = site
      }
    }
  }
}

///|
/// 为一个函数体配对结构化控制流，返回每个开启指令的 `end` 与 `else`
/// 位置，以及每个 `loop` 的迭代次数（0 表示无回边、单次执行）。回边不是
/// 规范递减或递增循环时按 `loop-cycle` 拒绝。C71 起 `br_table` 的选择子
/// 为紧邻的非负 `i32.const` 字面值时只记录被选中的标签（越界取
/// `default`），其余标签不构成回边；选择子未知或为负字面值时仍记录全部
/// 目标。
fn gc_run_branch_layout(
  instrs : Array[@wasm.Instr],
  local_kinds : Array[Int],
  allow_indirect : Bool,
  known_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_local_values : Array[Int64],
  i64_results : Array[Int64],
) -> (Array[Int], Array[Int], Array[Int64]) raise @wasm.LfError {
  let n = instrs.length()
  let open_end : Array[Int] = []
  let open_else : Array[Int] = []
  let loop_trips : Array[Int64] = []
  let back_count : Array[Int] = []
  let back_site : Array[Int] = []
  let back_bad : Array[Bool] = []
  let mut i = 0
  while i < n {
    open_end.push(-1)
    open_else.push(-1)
    loop_trips.push(0L)
    back_count.push(0)
    back_site.push(-1)
    back_bad.push(false)
    i = i + 1
  }
  let starts : Array[Int] = []
  let kinds : Array[Int] = []
  let mut k = 0
  while k < n {
    let op = instrs[k].opcode
    if op == 0x02 || op == 0x03 || op == 0x04 {
      starts.push(k)
      kinds.push(op)
    } else if op == 0x05 {
      if starts.length() > 0 {
        open_else[starts[starts.length() - 1]] = k
      }
    } else if op == 0x0B {
      if starts.length() > 0 {
        let start = starts[starts.length() - 1]
        let kind = kinds[starts.length() - 1]
        let _ = starts.pop()
        let _ = kinds.pop()
        open_end[start] = k
        if kind == 0x03 {
          if back_bad[start] || back_count[start] > 1 {
            gc_run_loop_unbounded(instrs[start].offset)
          }
          if back_count[start] == 1 {
            if back_site[start] != k - 1 {
              gc_run_loop_unbounded(instrs[start].offset)
            }
            loop_trips[start] = gc_run_loop_trip(
              instrs, start, k, local_kinds, allow_indirect, known_values,
              global_values, i64_global_values, i64_local_values, i64_results,
            )
          }
        }
      }
    } else if op == 0x0C || op == 0x0D || op == 0x0E {
      match instrs[k].imm {
        @wasm.Imm::Idx(value) =>
          gc_run_record_back_edge(
            op, value, k, starts, kinds, back_count, back_site, back_bad,
          )
        @wasm.Imm::BrTable(targets, default) => {
          let selected = gc_run_literal_br_table_depth(
            instrs, k, targets, default,
          )
          if selected >= 0 {
            gc_run_record_back_edge(
              op, selected, k, starts, kinds, back_count, back_site, back_bad,
            )
          } else {
            for target in targets {
              gc_run_record_back_edge(
                op, target, k, starts, kinds, back_count, back_site, back_bad,
              )
            }
            gc_run_record_back_edge(
              op, default, k, starts, kinds, back_count, back_site, back_bad,
            )
          }
        }
        _ => ()
      }
    }
    k = k + 1
  }
  (open_end, open_else, loop_trips)
}

///|
/// 一个结构化区间内单次执行的最大站点成本：顺序取和，`if` 取两支的较大
/// 者，`block` 取内容，有界循环按迭代次数乘以循环体最大值。分支提前
/// 离开只跳过代码，按未跳过计算仍是上界，因此不建模跳转目标。
fn gc_run_branch_max(
  instrs : Array[@wasm.Instr],
  costs : Array[Int64],
  open_end : Array[Int],
  open_else : Array[Int],
  loop_trips : Array[Int64],
  lo : Int,
  hi : Int,
) -> GcRunBodyMax raise @wasm.LfError {
  let mut sum : Int64 = 0L
  let mut bounded = false
  let mut k = lo
  while k < hi {
    let op = instrs[k].opcode
    if op == 0x04 {
      let end = open_end[k]
      if end < 0 {
        raise @wasm.LfError::Unsupported(
          "gc-run: unclosed structured control",
          instrs[k].offset,
        )
      }
      let else_pos = open_else[k]
      let then_hi = if else_pos >= 0 { else_pos } else { end }
      let then_result = gc_run_branch_max(
        instrs, costs, open_end, open_else, loop_trips, k + 1, then_hi,
      )
      let else_result = if else_pos >= 0 {
        gc_run_branch_max(
          instrs, costs, open_end, open_else, loop_trips, else_pos + 1, end,
        )
      } else {
        { cost: 0L, bounded_loop: false }
      }
      let arm = if then_result.cost > else_result.cost {
        then_result
      } else {
        else_result
      }
      sum = gc_run_i64_add(sum, arm.cost)
      if then_result.bounded_loop || else_result.bounded_loop {
        bounded = true
      }
      k = end + 1
    } else if op == 0x02 {
      let end = open_end[k]
      if end < 0 {
        raise @wasm.LfError::Unsupported(
          "gc-run: unclosed structured control",
          instrs[k].offset,
        )
      }
      let inner = gc_run_branch_max(
        instrs, costs, open_end, open_else, loop_trips, k + 1, end,
      )
      sum = gc_run_i64_add(sum, inner.cost)
      if inner.bounded_loop {
        bounded = true
      }
      k = end + 1
    } else if op == 0x03 {
      let end = open_end[k]
      if end < 0 {
        raise @wasm.LfError::Unsupported(
          "gc-run: unclosed structured control",
          instrs[k].offset,
        )
      }
      let inner = gc_run_branch_max(
        instrs, costs, open_end, open_else, loop_trips, k + 1, end,
      )
      let trip = loop_trips[k]
      if trip > 0L {
        sum = gc_run_i64_add(sum, gc_run_i64_mul(inner.cost, trip))
        bounded = true
      } else {
        sum = gc_run_i64_add(sum, inner.cost)
      }
      if inner.bounded_loop {
        bounded = true
      }
      k = end + 1
    } else if op == 0x05 || op == 0x0B {
      k = k + 1
    } else {
      sum = gc_run_i64_add(sum, costs[k])
      k = k + 1
    }
  }
  { cost: sum, bounded_loop: bounded }
}

///|
/// 一个函数体单次执行的最大站点成本，以及是否使用了有界循环。
fn gc_run_body_max(
  instrs : Array[@wasm.Instr],
  costs : Array[Int64],
  local_kinds : Array[Int],
  allow_indirect : Bool,
  known_values : Array[Int64],
  global_values : Array[Int64],
  i64_global_values : Array[Int64],
  i64_local_values : Array[Int64],
  i64_results : Array[Int64],
) -> GcRunBodyMax raise @wasm.LfError {
  let (open_end, open_else, loop_trips) =
    gc_run_branch_layout(
      instrs, local_kinds, allow_indirect, known_values, global_values,
      i64_global_values, i64_local_values, i64_results,
    )
  gc_run_branch_max(
    instrs, costs, open_end, open_else, loop_trips, 0, instrs.length(),
  )
}

///|
/// 把 GC 站点成本按函数体与指令位置展开。清单按函数体与偏移升序扫描，
/// 因此与解码后的指令序列合并即可；有站点找不到指令时按失败关闭处理。
fn gc_run_site_costs(
  inventory : @wasm.GcInventory,
  codes : Array[@wasm.FuncBody],
) -> Array[Array[Int64]] raise @wasm.LfError {
  let all : Array[Array[Int64]] = []
  let mut b = 0
  while b < codes.length() {
    let costs : Array[Int64] = []
    let mut k = 0
    while k < codes[b].instrs.length() {
      costs.push(0L)
      k = k + 1
    }
    all.push(costs)
    b = b + 1
  }
  let items = inventory.instructions
  let mut item = 0
  b = 0
  while b < codes.length() {
    let instrs = codes[b].instrs
    let mut k = 0
    while k < instrs.length() {
      if item < items.length() && items[item].body_index == b &&
        items[item].offset == instrs[k].offset {
        let rule = match gc_cost_rule_v1(items[item].subopcode) {
          Some(value) => value
          None =>
            raise @wasm.LfError::Unsupported(
              "GC instruction without a gc-cost-v1 rule: " + items[item].name,
              items[item].offset,
            )
        }
        all[b][k] = (rule.base).to_int64()
        item = item + 1
      }
      k = k + 1
    }
    b = b + 1
  }
  if item != items.length() {
    raise @wasm.LfError::Unsupported(
      "gc-run: GC site offset not found in the code section",
      -1,
    )
  }
  all
}

///|
/// 表写入或元素段操作：`table.set`（0x26）、`table.init`（0xFC0C）、
/// `elem.drop`（0xFC0D）、`table.copy`（0xFC0E）、`table.grow`（0xFC0F）、
/// `table.fill`（0xFC11）。`table.get`/`table.size` 只读，不计入。
fn gc_run_table_write_opcode(op : Int) -> Bool {
  op == 0x26 ||
  op == 0xFC0C ||
  op == 0xFC0D ||
  op == 0xFC0E ||
  op == 0xFC0F ||
  op == 0xFC11
}

///|
/// 枚举 `call_indirect` 的静态可能目标（完整函数索引空间）。
///
/// 返回非空 `Some` 需同时满足：模块恰有一张本地定义、`(ref null func)`、
/// 无初始化表达式的表；元素段全部为活动索引式段并指向表 0；没有被动、
/// 声明或表达式段；没有 start 节；表未导出；任一函数体都不含表写入或
/// 元素段操作。满足时表内容只由这些元素段决定，任一 `call_indirect` 只能
/// 命中该函数集合；集合按目标类型再过滤也只会更小，因此全集合是保守上界。
fn gc_run_indirect_targets(
  original : Bytes,
  m : @wasm.Module,
) -> Array[Int]? raise @wasm.LfError {
  let tables = @wasm.scan_table_decls(original)
  if tables.length() != 1 {
    return None
  }
  let table = tables[0]
  if table.imported || table.has_init ||
    table.element_type != "(ref null func)" {
    return None
  }
  let counts = @wasm.scan_segment_counts(original)
  let elements = @wasm.scan_element_decls(original)
  if elements.length() != counts.element_count || elements.length() == 0 {
    return None
  }
  for element in elements {
    if element.table_index != 0 || element.element_type != "(ref func)" {
      return None
    }
  }
  let scope = @wasm.scan_ref_func_scope(original)
  match scope.start_index {
    Some(_) => return None
    None => ()
  }
  for export_use in scope.export_uses {
    if export_use.kind == "table" {
      return None
    }
  }
  for code in m.codes {
    for ins in code.instrs {
      if gc_run_table_write_opcode(ins.opcode) {
        return None
      }
    }
  }
  let targets : Array[Int] = []
  for entry in scope.elem_func_uses {
    targets.push(entry.value)
  }
  Some(targets)
}

///|
/// 重建原模块的形状、站点与静态成本。
///
/// 导出不存在、不是函数、或 GC 指令没有 `gc-cost-v1` 规则都直接报错。
pub fn gc_run_shape(
  original : Bytes,
  export_name : String,
) -> GcRunShape raise @wasm.LfError {
  gc_run_shape_with_args(original, export_name, [])
}

///|
/// 导出函数的函数索引与函数体索引：按名字找到导出项；缺失导出或非函数
/// 导出抛出，导入函数的导出体索引为 -1。
fn gc_run_export_indices(
  m : @wasm.Module,
  export_name : String,
) -> (Int, Int) raise @wasm.LfError {
  let mut found : Int? = None
  let mut found_kind = b'\x00'
  for e in m.exports {
    if e.name == export_name {
      found = Some(e.index)
      found_kind = e.kind
    }
  }
  let func_index = match found {
    Some(value) => value
    None =>
      raise @wasm.LfError::Unsupported(
        "export not found: " + export_name,
        -1,
      )
  }
  if found_kind != b'\x00' {
    raise @wasm.LfError::Unsupported(
      "export is not a function: " + export_name,
      -1,
    )
  }
  let imported = m.imported_func_count()
  let body_index = if func_index >= imported {
    func_index - imported
  } else {
    -1
  }
  (func_index, body_index)
}

///|
/// 导出函数的参数类型：0x7F 为 i32、0x7E 为 i64，其他类型为 0。执行器
/// 据此按参数类型传入 `--arg` 值（V8 对 i64 参数要求 BigInt）。导出缺失、
/// 非函数导出或导入函数体返回空数组。
pub fn gc_run_export_param_kinds(
  original : Bytes,
  export_name : String,
) -> Array[Int] raise @wasm.LfError {
  let m = @wasm.decode_module_gc_casts(original)
  let (_, body_index) = gc_run_export_indices(m, export_name)
  if body_index < 0 {
    []
  } else {
    let graph = @wasm.parse_gc_type_graph(original)
    gc_run_param_kinds(graph, m, body_index)
  }
}

///|
/// 与 `gc_run_shape` 相同，但把该次调用的 `--arg` 字符串纳入分析：导出函数
/// 的 i32 参数在 0..2^31-1 的十进制取值可作为规范循环的迭代初值或递增上界
/// （C38 起 0 是已知值，但不是循环界），也可经扩展进入 i64 表达式窗口；
/// i64 参数在 0..2^63-1 的十进制取值可作为 i64 表达式窗口的叶子、初值或
/// 上界。已知参数还会经直接调用点继续传播给被调函数体。
pub fn gc_run_shape_with_args(
  original : Bytes,
  export_name : String,
  arguments : Array[String],
) -> GcRunShape raise @wasm.LfError {
  let m = @wasm.decode_module_gc_casts(original)
  let imported = m.imported_func_count()
  let body_count = m.codes.length()
  let (func_index, body_index) = gc_run_export_indices(m, export_name)
  let graph = @wasm.parse_gc_type_graph(original)
  let body_local_kinds : Array[Array[Int]] = []
  let body_param_kinds : Array[Array[Int]] = []
  let mut locals_body = 0
  while locals_body < body_count {
    body_local_kinds.push(gc_run_local_kinds(graph, m, locals_body))
    body_param_kinds.push(gc_run_param_kinds(graph, m, locals_body))
    locals_body = locals_body + 1
  }
  let root_params = gc_run_known_params(graph, m, body_index, arguments)
  let inventory = @wasm.scan_gc_instructions(original)
  let indirect_targets = gc_run_indirect_targets(original, m)
  let mut site_count = 0
  let mut total : Int64 = 0L
  let body_sites : Array[Int] = []
  let body_cost : Array[Int64] = []
  let branch_body : Array[Bool] = []
  let indirect_body : Array[Bool] = []
  let enumerated_body : Array[Bool] = []
  let unsupported_body : Array[Bool] = []
  let import_call : Array[Bool] = []
  let edges : Array[Array[Int]] = []
  let edge_sites : Array[Array[Int]] = []
  let edge_weights : Array[Array[Int64]] = []
  let mut i = 0
  while i < body_count {
    body_sites.push(0)
    body_cost.push(0L)
    branch_body.push(false)
    indirect_body.push(false)
    enumerated_body.push(false)
    unsupported_body.push(false)
    import_call.push(false)
    edges.push([])
    edge_sites.push([])
    edge_weights.push([])
    i = i + 1
  }
  for item in inventory.instructions {
    let rule = match gc_cost_rule_v1(item.subopcode) {
      Some(value) => value
      None =>
        raise @wasm.LfError::Unsupported(
          "GC instruction without a gc-cost-v1 rule: " + item.name,
          item.offset,
        )
    }
    let is_static = match rule.source {
      GcCostSource::Static => true
      _ => false
    }
    if !is_static {
      raise @wasm.LfError::Unsupported(
        "gc-restricted-1 cast rule is not static: " + item.name,
        item.offset,
      )
    }
    let cost = (rule.base).to_int64()
    site_count = site_count + 1
    total = gc_run_i64_add(total, cost)
    body_sites[item.body_index] = body_sites[item.body_index] + 1
    body_cost[item.body_index] = gc_run_i64_add(
      body_cost[item.body_index], cost,
    )
  }
  let flow : Array[Int] = []
  let mut b = 0
  while b < body_count {
    let instrs = m.codes[b].instrs
    let mut k = 0
    while k < instrs.length() {
      let ins = instrs[k]
      if gc_run_control_flow_opcode(ins.opcode) {
        gc_run_add_opcode(flow, ins.opcode)
      }
      if gc_run_branch_opcode(ins.opcode) {
        branch_body[b] = true
      }
      if ins.opcode != 0x12 && gc_run_indirect_opcode(ins.opcode) {
        let mut enumerated = false
        if ins.opcode == 0x11 || ins.opcode == 0x13 {
          match indirect_targets {
            Some(targets) =>
              match ins.imm {
                @wasm.Imm::CallIndirect(_, table) =>
                  if table == 0 {
                    enumerated = true
                    enumerated_body[b] = true
                    for target in targets {
                      if target < 0 || target >= imported + body_count {
                        raise @wasm.LfError::Unsupported(
                          "gc-run: indirect call target out of range",
                          ins.offset,
                        )
                      }
                      if target < imported {
                        import_call[b] = true
                      } else {
                        edges[b].push(target - imported)
                        edge_sites[b].push(k)
                        edge_weights[b].push(1L)
                      }
                    }
                  }
                _ => ()
              }
            None => ()
          }
        }
        if !enumerated {
          indirect_body[b] = true
        }
      }
      if gc_run_unsupported_control_opcode(ins.opcode) {
        unsupported_body[b] = true
      }
      if ins.opcode == 0x10 || ins.opcode == 0x12 {
        let target = match ins.imm {
          @wasm.Imm::Idx(value) => value
          _ => -1
        }
        if target < imported {
          import_call[b] = true
        } else {
          let callee = target - imported
          if callee >= 0 && callee < body_count {
            edges[b].push(callee)
            edge_sites[b].push(k)
            edge_weights[b].push(1L)
          } else {
            raise @wasm.LfError::Unsupported(
              "gc-run: call target out of range",
              -1,
            )
          }
        }
      }
      k = k + 1
    }
    b = b + 1
  }
  let root_charge = if body_index >= 0 && body_index < body_count {
    body_cost[body_index]
  } else {
    0L
  }
  let mut shape = GC_RUN_SHAPE_CONTROL_FLOW
  let mut reason = GC_RUN_REASON_CONTROL_OPCODE
  let mut expected = root_charge
  let mut bound_kind = GC_RUN_BOUND_NONE
  let mut bound = 0L
  let mut reachable_bodies = 0
  let mut reachable_sites = 0
  let mut call_edges = 0
  let mut max_exec : Int64 = 0L
  if flow.length() == 0 && body_index >= 0 {
    shape = GC_RUN_SHAPE_FLAT
    reason = GC_RUN_REASON_STRAIGHT_LINE
    expected = root_charge
    bound_kind = GC_RUN_BOUND_STATIC
    bound = total
    reachable_bodies = 1
    reachable_sites = body_sites[body_index]
    max_exec = 1L
  } else if body_index >= 0 {
    let colors : Array[Int] = []
    let order : Array[Int] = []
    let mut c = 0
    while c < body_count {
      colors.push(0)
      c = c + 1
    }
    let mut failure = ""
    let _ = try
      gc_run_reach_dfs(
        body_index, edges, import_call, indirect_body, unsupported_body,
        colors, order,
      )
    catch {
      e => {
        failure = e.describe()
        0
      }
    } noraise {
      _ => 0
    }
    if failure == "" {
      let mut edge_total = 0
      let mut has_branch = false
      for node in order {
        edge_total = edge_total + edges[node].length()
        if branch_body[node] {
          has_branch = true
        }
      }
      if has_branch {
        let body_params : Array[Array[Int64]] = []
        let mut params_body = 0
        while params_body < body_count {
          body_params.push([])
          params_body = params_body + 1
        }
        if body_index >= 0 && body_index < body_count {
          body_params[body_index] = root_params
        }
        let body_values : Array[Array[Int64]] = []
        let body_candidates : Array[Array[Array[Int64]]] = []
        let mut values_body = 0
        while values_body < body_count {
          body_values.push([])
          body_candidates.push([])
          values_body = values_body + 1
        }
        let ref_scope = @wasm.scan_ref_func_scope(original)
        gc_run_propagate_params(
          graph, m, imported, body_count, order, body_params,
          body_local_kinds, body_values, body_candidates,
          ref_scope.declared, ref_scope.const_uses,
        )
        let costs = gc_run_site_costs(inventory, m.codes)
        let global_values = gc_run_known_global_values(graph, m)
        let i64_global_values = gc_run_known_i64_global_values(graph, m)
        let i64_results = gc_run_direct_i64_results(
          graph, m, imported, body_count, global_values, i64_global_values,
        )
        let mut weighted : Int64 = 0L
        let mut bounded_loop = false
        let mut branch_failure = ""
        let mut counts : Array[Int64] = []
        let allow_indirect = match indirect_targets {
          Some(_) => true
          None => false
        }
        let _ = try {
          gc_run_apply_edge_weights(
            m.codes, body_local_kinds, body_param_kinds, order, edges,
            edge_sites, edge_weights, allow_indirect, body_values, body_params,
            body_candidates, global_values, i64_global_values, i64_results,
          )
          counts = gc_run_call_counts(
            body_count, edges, edge_weights, order, body_index,
          )
          for node in order {
            let instrs = m.codes[node].instrs
            let candidates = body_candidates[node]
            let mut node_cost : Int64 = 0L
            let mut node_bounded = false
            if candidates.length() > 1 {
              for cand in candidates {
                let cand_values = gc_run_known_local_values(
                  instrs, body_local_kinds[node], body_param_kinds[node], cand,
                )
                let cand_i64_values = gc_run_known_i64_local_values(
                  instrs, body_local_kinds[node], body_param_kinds[node], cand,
                  global_values, i64_global_values, cand_values, i64_results,
                )
                let cand_max = gc_run_body_max(
                  instrs, costs[node], body_local_kinds[node], allow_indirect,
                  cand_values, global_values, i64_global_values,
                  cand_i64_values, i64_results,
                )
                if cand_max.cost > node_cost {
                  node_cost = cand_max.cost
                }
                if cand_max.bounded_loop {
                  node_bounded = true
                }
              }
            } else {
              let body_i64_values = gc_run_known_i64_local_values(
                instrs, body_local_kinds[node], body_param_kinds[node],
                body_params[node], global_values, i64_global_values,
                body_values[node], i64_results,
              )
              let own = gc_run_body_max(
                instrs, costs[node], body_local_kinds[node], allow_indirect,
                body_values[node], global_values, i64_global_values,
                body_i64_values, i64_results,
              )
              node_cost = own.cost
              node_bounded = own.bounded_loop
            }
            weighted = gc_run_i64_add(
              weighted,
              gc_run_i64_mul(counts[node], node_cost),
            )
            if node_bounded {
              bounded_loop = true
            }
          }
        } catch {
          e => {
            branch_failure = e.describe()
            0
          }
        } noraise {
          _ => 0
        }
        if branch_failure.contains("overflows") {
          raise @wasm.LfError::Unsupported(branch_failure, -1)
        }
        if branch_failure == "" {
          for node in order {
            reachable_sites = reachable_sites + body_sites[node]
            if counts[node] > max_exec {
              max_exec = counts[node]
            }
          }
          shape = GC_RUN_SHAPE_BRANCH_GRAPH
          reason = if bounded_loop {
            GC_RUN_REASON_BOUNDED_LOOP
          } else {
            GC_RUN_REASON_ACYCLIC_BRANCHES
          }
          expected = weighted
          bound_kind = GC_RUN_BOUND_BRANCH_GRAPH
          bound = weighted
          reachable_bodies = order.length()
          call_edges = edge_total
        } else {
          reason = gc_run_call_failure_reason(branch_failure)
        }
      } else if edge_total > 0 {
        let counts = gc_run_call_counts(
          body_count, edges, edge_weights, order, body_index,
        )
        let mut weighted : Int64 = 0L
        let mut enumerated = false
        for node in order {
          weighted = gc_run_i64_add(
            weighted,
            gc_run_i64_mul(counts[node], body_cost[node]),
          )
          reachable_sites = reachable_sites + body_sites[node]
          if counts[node] > max_exec {
            max_exec = counts[node]
          }
          if enumerated_body[node] {
            enumerated = true
          }
        }
        shape = GC_RUN_SHAPE_CALL_GRAPH
        reason = GC_RUN_REASON_ACYCLIC_CALLS
        expected = weighted
        bound_kind = if enumerated {
          GC_RUN_BOUND_CALL_GRAPH_UPPER
        } else {
          GC_RUN_BOUND_CALL_GRAPH
        }
        bound = weighted
        reachable_bodies = order.length()
        call_edges = edge_total
      }
    } else {
      reason = gc_run_call_failure_reason(failure)
    }
  } else {
    reason = GC_RUN_REASON_IMPORTED_EXPORT
  }
  {
    export_name,
    func_index,
    body_index,
    shape,
    shape_reason: reason,
    body_count,
    site_count,
    static_cost_total: total,
    expected_charge: expected,
    bound_kind,
    bound,
    reachable_body_count: reachable_bodies,
    reachable_site_count: reachable_sites,
    call_edge_count: call_edges,
    max_body_executions: max_exec,
    control_flow_opcodes: flow,
  }
}

///|
/// 解析十进制 i64（允许前导负号）。
fn gc_run_parse_i64(text : String) -> Int64? {
  if text.length() == 0 || text == "null" {
    return None
  }
  let mut i = 0
  let mut neg = false
  if text[0].to_int() == 0x2D {
    neg = true
    i = 1
  }
  if i >= text.length() {
    return None
  }
  let mut value : Int64 = 0L
  while i < text.length() {
    let c = text[i].to_int()
    if c < 0x30 || c > 0x39 {
      return None
    }
    let digit = (c - 0x30).to_int64()
    if value > (9223372036854775807L - digit) / 10L {
      return None
    }
    value = value * 10L + digit
    i = i + 1
  }
  if neg {
    Some(-value)
  } else {
    Some(value)
  }
}

///|
/// 一次观测的扣费文本；余额不可得时为 `null`。
pub fn GcRunSide::charged_text(self : GcRunSide) -> String {
  match (gc_run_parse_i64(self.fuel_before), gc_run_parse_i64(self.fuel_after)) {
    (Some(before), Some(after)) => (before - after).to_string()
    _ => "null"
  }
}

///|
/// 成功完成的观测（无账本）。
pub fn gc_run_side_completed(result : String) -> GcRunSide {
  {
    executed: true,
    class_name: GC_RUN_CLASS_COMPLETED,
    trapped: false,
    result,
    printed: "null",
    status: "null",
    fuel_before: "null",
    fuel_after: "null",
    error: "",
  }
}

///|
/// 带账本的成功完成观测。
pub fn gc_run_side_completed_with_ledger(
  result : String,
  fuel_before : String,
  fuel_after : String,
) -> GcRunSide {
  {
    executed: true,
    class_name: GC_RUN_CLASS_COMPLETED,
    trapped: false,
    result,
    printed: "null",
    status: "0",
    fuel_before,
    fuel_after,
    error: "",
  }
}

///|
/// Trap 观测。
pub fn gc_run_side_trap(
  class_name : String,
  status : String,
  fuel_before : String,
  fuel_after : String,
) -> GcRunSide {
  {
    executed: true,
    class_name,
    trapped: true,
    result: "null",
    printed: "null",
    status,
    fuel_before,
    fuel_after,
    error: "",
  }
}

///|
/// 由引擎输出构造观测。
pub fn gc_run_side_observed(
  class_name : String,
  trapped : Bool,
  result : String,
  printed : String,
  status : String,
  fuel_before : String,
  fuel_after : String,
  error : String,
) -> GcRunSide {
  {
    executed: true,
    class_name,
    trapped,
    result,
    printed,
    status,
    fuel_before,
    fuel_after,
    error,
  }
}

///|
/// 引擎没有执行的观测。
pub fn gc_run_side_not_executed(error : String) -> GcRunSide {
  {
    executed: false,
    class_name: GC_RUN_STATUS_NOT_EXECUTED,
    trapped: false,
    result: "null",
    printed: "null",
    status: "null",
    fuel_before: "null",
    fuel_after: "null",
    error,
  }
}

///|
/// 观测的简短描述，用于差分不一致文本。
fn gc_run_side_brief(side : GcRunSide) -> String {
  let trapped = if side.trapped { "trapped" } else { "completed" }
  side.class_name +
  "(" +
  trapped +
  ", result=" +
  side.result +
  ", printed=" +
  side.printed +
  ")"
}

///|
fn gc_run_error_suffix(error : String) -> String {
  if error == "" {
    ""
  } else {
    ": " + error
  }
}

///|
/// 形状是否给出完成路径的精确扣费与上界。
fn gc_run_exact_bound(shape : GcRunShape) -> Bool {
  shape.bound_kind == GC_RUN_BOUND_STATIC ||
  shape.bound_kind == GC_RUN_BOUND_CALL_GRAPH
}

///|
/// 形状是否声明了扣费上界（精确或分支上界）。
fn gc_run_upper_bound(shape : GcRunShape) -> Bool {
  gc_run_exact_bound(shape) ||
  shape.bound_kind == GC_RUN_BOUND_CALL_GRAPH_UPPER ||
  shape.bound_kind == GC_RUN_BOUND_BRANCH_GRAPH ||
  shape.bound_kind == GC_RUN_BOUND_STRAIGHT_LINE_UPPER ||
  shape.bound_kind == GC_RUN_BOUND_ACYCLIC_UPPER
}

///|
/// 对一对观测做差分评估。
///
/// 语义不一致一律失败。燃料账本只在同实例适配器上可比；直线型模块的
/// 完成扣费必须等于被调函数体的静态成本，Trap 扣费必须落在静态成本内。
/// 预算低于直线型静态扣费时的 `fuel_exhausted`、以及控制流模块的耗尽，
/// 记为 `expected-difference`；其余耗尽按失败处理。
pub fn gc_run_assess(
  shape : GcRunShape,
  budget : Int64,
  engine : String,
  engine_version : String,
  original : GcRunSide,
  metered : GcRunSide,
  comparability : GcRunComparability,
) -> GcRunEngineReport {
  let mismatches : Array[String] = []
  let expected_differences : Array[String] = []
  let mut assessment = GC_RUN_STATUS_PASSED
  if !original.executed || !metered.executed {
    assessment = GC_RUN_STATUS_NOT_EXECUTED
    if !original.executed {
      mismatches.push(
        "original module was not executed" + gc_run_error_suffix(original.error),
      )
    }
    if !metered.executed {
      mismatches.push(
        "metered module was not executed" + gc_run_error_suffix(metered.error),
      )
    }
  } else {
    let charged = gc_run_parse_i64(metered.charged_text())
    let sem_match = original.trapped == metered.trapped &&
      (original.trapped ||
        (original.result == metered.result &&
          original.printed == metered.printed))
    if metered.class_name == GC_RUN_CLASS_FUEL_EXHAUSTED {
      if gc_run_upper_bound(shape) && budget < shape.expected_charge {
        match charged {
          Some(value) =>
            if value < 2L {
              assessment = GC_RUN_STATUS_FAILED
              mismatches.push(
                "metered run exhausted fuel without charging the exhausting site",
              )
            } else if value > shape.expected_charge {
              assessment = GC_RUN_STATUS_FAILED
              mismatches.push(
                "exhausted run charged " +
                value.to_string() +
                ", above the static charge " +
                shape.expected_charge.to_string(),
              )
            } else {
              assessment = GC_RUN_STATUS_EXPECTED
              expected_differences.push(
                "budget " +
                budget.to_string() +
                " is below the static charge " +
                shape.expected_charge.to_string() +
                "; the metered run exhausted after charging " +
                value.to_string(),
              )
            }
          None => {
            assessment = GC_RUN_STATUS_FAILED
            mismatches.push("metered fuel_exhausted has no comparable ledger")
          }
        }
      } else if shape.shape == GC_RUN_SHAPE_CONTROL_FLOW {
        match charged {
          Some(value) =>
            if value < 2L {
              assessment = GC_RUN_STATUS_FAILED
              mismatches.push(
                "metered run exhausted fuel without charging the exhausting site",
              )
            } else {
              assessment = GC_RUN_STATUS_EXPECTED
              expected_differences.push(
                "control-flow module: fuel exhaustion is not attributable to the budget " +
                "(charged " +
                value.to_string() +
                "); no upper bound is claimed",
              )
            }
          None => {
            assessment = GC_RUN_STATUS_FAILED
            mismatches.push("metered fuel_exhausted has no comparable ledger")
          }
        }
      } else {
        assessment = GC_RUN_STATUS_FAILED
        mismatches.push(
          "metered run exhausted fuel although budget " +
          budget.to_string() +
          " covers the static charge " +
          shape.expected_charge.to_string(),
        )
      }
    } else if !sem_match {
      assessment = GC_RUN_STATUS_FAILED
      mismatches.push(
        "semantics mismatch: original " +
        gc_run_side_brief(original) +
        " vs metered " +
        gc_run_side_brief(metered),
      )
    } else if metered.class_name == GC_RUN_CLASS_UNCLASSIFIED &&
      comparability.trap_class {
      assessment = GC_RUN_STATUS_FAILED
      mismatches.push("metered trap could not be classified")
    } else if comparability.ledger {
      match charged {
        None => {
          assessment = GC_RUN_STATUS_FAILED
          mismatches.push(
            "metered ledger is not comparable although the module exports the metering ABI",
          )
        }
        Some(value) =>
          if value < 0L {
            assessment = GC_RUN_STATUS_FAILED
            mismatches.push("metered charge is negative")
          } else if value > budget {
            assessment = GC_RUN_STATUS_FAILED
            mismatches.push(
              "charged fuel " +
              value.to_string() +
              " exceeds budget " +
              budget.to_string() +
              " on a non-exhausted run",
            )
          } else if gc_run_upper_bound(shape) {
            if metered.class_name == GC_RUN_CLASS_GUEST_TRAP {
              if value > shape.expected_charge {
                assessment = GC_RUN_STATUS_FAILED
                let label = if gc_run_exact_bound(shape) {
                  "the static charge"
                } else if shape.bound_kind == GC_RUN_BOUND_BRANCH_GRAPH {
                  "the branch upper bound"
                } else if shape.bound_kind ==
                  GC_RUN_BOUND_STRAIGHT_LINE_UPPER {
                  "the straight-line upper bound"
                } else if shape.bound_kind == GC_RUN_BOUND_ACYCLIC_UPPER {
                  "the acyclic upper bound"
                } else {
                  "the call upper bound"
                }
                mismatches.push(
                  "guest trap charged " +
                  value.to_string() +
                  ", above " +
                  label +
                  " " +
                  shape.expected_charge.to_string(),
                )
              }
            } else if gc_run_exact_bound(shape) {
              if value != shape.expected_charge {
                assessment = GC_RUN_STATUS_FAILED
                mismatches.push(
                  "completed run charged " +
                  value.to_string() +
                  ", static charge is " +
                  shape.expected_charge.to_string(),
                )
              }
            } else if value > shape.expected_charge {
              assessment = GC_RUN_STATUS_FAILED
              let label = if shape.bound_kind == GC_RUN_BOUND_BRANCH_GRAPH {
                "the branch upper bound"
              } else if shape.bound_kind ==
                GC_RUN_BOUND_STRAIGHT_LINE_UPPER {
                "the straight-line upper bound"
              } else if shape.bound_kind == GC_RUN_BOUND_ACYCLIC_UPPER {
                "the acyclic upper bound"
              } else {
                "the call upper bound"
              }
              mismatches.push(
                "completed run charged " +
                value.to_string() +
                ", above " +
                label +
                " " +
                shape.expected_charge.to_string(),
              )
            }
          }
      }
    }
  }
  let precharge = if metered.executed && metered.trapped && comparability.ledger {
    match (
      gc_run_parse_i64(metered.fuel_before),
      gc_run_parse_i64(metered.fuel_after),
    ) {
      (Some(before), Some(after)) => Some(before - after > 0L)
      _ => None
    }
  } else {
    None
  }
  {
    engine,
    engine_version,
    original,
    metered,
    comparable_semantics: comparability.semantics,
    comparable_ledger: comparability.ledger,
    comparable_trap_class: comparability.trap_class,
    precharge_on_trap: precharge,
    assessment,
    mismatches,
    expected_differences,
  }
}

///|
/// 由各引擎评估汇总整体状态。
fn gc_run_overall_status(engines : Array[GcRunEngineReport]) -> String {
  let mut failed = false
  let mut not_executed = false
  let mut passed = false
  let mut expected = false
  for engine in engines {
    if engine.assessment == GC_RUN_STATUS_FAILED {
      failed = true
    } else if engine.assessment == GC_RUN_STATUS_NOT_EXECUTED {
      not_executed = true
    } else if engine.assessment == GC_RUN_STATUS_PASSED {
      passed = true
    } else if engine.assessment == GC_RUN_STATUS_EXPECTED {
      expected = true
    }
  }
  if failed {
    GC_RUN_STATUS_FAILED
  } else if not_executed {
    GC_RUN_STATUS_NOT_EXECUTED
  } else if passed {
    GC_RUN_STATUS_PASSED
  } else if expected {
    GC_RUN_STATUS_EXPECTED
  } else {
    GC_RUN_STATUS_PASSED
  }
}

///|
/// 构造报告并计算摘要。
pub fn gc_run_report_build(
  shape : GcRunShape,
  arguments : Array[String],
  budget : Int64,
  budget_explicit : Bool,
  original_sha256 : String,
  metered_sha256 : String,
  erased_sha256 : String,
  erased_bytes_equal : Bool,
  instrument_check : String,
  engines : Array[GcRunEngineReport],
  incomparable : Array[GcRunIncomparable],
) -> GcRunReport {
  let cost_model = gc_cost_model_report_v1()
  let draft : GcRunReport = {
    schema_version: GC_RUN_SCHEMA_VERSION,
    profile_version: GC_PROFILE_V1_VERSION,
    cost_model: GC_COST_V1_MODEL_ID,
    cost_model_sha256: cost_model.model_sha256,
    layout_id: GC_METERING_LAYOUT_V1_ID,
    layout_sha256: gc_metering_layout_v1_sha256(),
    status: gc_run_overall_status(engines),
    export_name: shape.export_name,
    arguments,
    budget,
    budget_explicit,
    start_fuel: GC_INSTRUMENT_START_FUEL,
    shape: shape.shape,
    shape_reason: shape.shape_reason,
    body_count: shape.body_count,
    site_count: shape.site_count,
    static_cost_total: shape.static_cost_total,
    expected_charge: shape.expected_charge,
    bound_kind: shape.bound_kind,
    bound: shape.bound,
    reachable_body_count: shape.reachable_body_count,
    reachable_site_count: shape.reachable_site_count,
    call_edge_count: shape.call_edge_count,
    max_body_executions: shape.max_body_executions,
    original_sha256,
    metered_sha256,
    erased_sha256,
    erased_bytes_equal,
    instrument_check,
    engines,
    incomparable,
    run_sha256: "",
  }
  { ..draft, run_sha256: @cert.sha256_hex(@utf8.encode(draft.canonical())) }
}

///|
/// 观测的规范文本片段。
fn gc_run_side_canonical(side : GcRunSide) -> String {
  let trapped = if side.trapped { "true" } else { "false" }
  side.class_name +
  "|" +
  trapped +
  "|" +
  side.result +
  "|" +
  @cert.json_escape(side.printed) +
  "|" +
  side.status +
  "|" +
  side.fuel_before +
  "|" +
  side.fuel_after
}

///|
/// 报告的规范文本。
pub fn GcRunReport::canonical(self : GcRunReport) -> String {
  let b = StringBuilder()
  b.write_string(self.schema_version + "\n")
  b.write_string("profile|" + self.profile_version + "\n")
  b.write_string(
    "cost_model|" + self.cost_model + "|" + self.cost_model_sha256 + "\n",
  )
  b.write_string("layout|" + self.layout_id + "|" + self.layout_sha256 + "\n")
  b.write_string("status|" + self.status + "\n")
  b.write_string("export|" + self.export_name + "\n")
  b.write_string(
    "arguments|" +
    (if self.arguments.length() == 0 {
      "-"
    } else {
      self.arguments.join(",")
    }) +
    "\n",
  )
  b.write_string("budget|" + self.budget.to_string() + "\n")
  b.write_string(
    "budget_explicit|" + (if self.budget_explicit { "true" } else { "false" }) + "\n",
  )
  b.write_string("start_fuel|" + self.start_fuel.to_string() + "\n")
  b.write_string("shape|" + self.shape + "|" + self.shape_reason + "\n")
  b.write_string(
    "reachable|" +
    self.reachable_body_count.to_string() +
    "|" +
    self.reachable_site_count.to_string() +
    "|" +
    self.call_edge_count.to_string() +
    "|" +
    self.max_body_executions.to_string() +
    "\n",
  )
  b.write_string("bodies|" + self.body_count.to_string() + "\n")
  b.write_string("sites|" + self.site_count.to_string() + "\n")
  b.write_string(
    "static_cost_total|" + self.static_cost_total.to_string() + "\n",
  )
  b.write_string("expected_charge|" + self.expected_charge.to_string() + "\n")
  b.write_string(
    "bound|" + self.bound_kind + "|" + self.bound.to_string() + "\n",
  )
  b.write_string("original|" + self.original_sha256 + "\n")
  b.write_string("metered|" + self.metered_sha256 + "\n")
  b.write_string("erased|" + self.erased_sha256 + "\n")
  b.write_string(
    "erased_bytes_equal|" +
    (if self.erased_bytes_equal { "true" } else { "false" }) +
    "\n",
  )
  b.write_string("instrument_check|" + self.instrument_check + "\n")
  for engine in self.engines {
    let precharge = match engine.precharge_on_trap {
      Some(value) => if value { "true" } else { "false" }
      None => "null"
    }
    b.write_string(
      "engine|" +
      engine.engine +
      "|" +
      engine.engine_version +
      "|original|" +
      gc_run_side_canonical(engine.original) +
      "|metered|" +
      gc_run_side_canonical(engine.metered) +
      "|precharge|" +
      precharge +
      "|assessment|" +
      engine.assessment +
      "\n",
    )
  }
  for engine in self.engines {
    for mismatch in engine.mismatches {
      b.write_string("mismatch|" + engine.engine + "|" + mismatch + "\n")
    }
    for difference in engine.expected_differences {
      b.write_string(
        "expected_difference|" + engine.engine + "|" + difference + "\n",
      )
    }
  }
  for item in self.incomparable {
    b.write_string(
      "incomparable|" +
      item.engine +
      "|" +
      item.field +
      "|" +
      item.reason +
      "\n",
    )
  }
  b.to_string()
}

///|
/// 观测的规范 JSON。
fn gc_run_side_json(b : StringBuilder, indent : String, side : GcRunSide) -> Unit {
  let trapped = if side.trapped { "true" } else { "false" }
  b.write_string("{\n")
  b.write_string(indent + "  \"executed\": " + (if side.executed { "true" } else { "false" }) + ",\n")
  b.write_string(indent + "  \"class\": " + json_q(side.class_name) + ",\n")
  b.write_string(indent + "  \"trapped\": " + trapped + ",\n")
  b.write_string(indent + "  \"result\": " + json_q(side.result) + ",\n")
  b.write_string(indent + "  \"printed\": " + json_q(side.printed) + ",\n")
  b.write_string(indent + "  \"status\": " + json_q(side.status) + ",\n")
  b.write_string(indent + "  \"fuel_before\": " + json_q(side.fuel_before) + ",\n")
  b.write_string(indent + "  \"fuel_after\": " + json_q(side.fuel_after) + ",\n")
  b.write_string(indent + "  \"charged\": " + json_q(side.charged_text()) + ",\n")
  b.write_string(indent + "  \"error\": " + json_q(side.error) + "\n")
  b.write_string(indent + "}")
}

///|
/// 报告的规范 JSON。
pub fn GcRunReport::to_json(self : GcRunReport) -> String {
  let b = StringBuilder()
  b.write_string("{\n")
  b.write_string("  \"schema_version\": " + json_q(self.schema_version) + ",\n")
  b.write_string("  \"profile_version\": " + json_q(self.profile_version) + ",\n")
  b.write_string("  \"cost_model\": " + json_q(self.cost_model) + ",\n")
  b.write_string(
    "  \"cost_model_sha256\": " + json_q(self.cost_model_sha256) + ",\n",
  )
  b.write_string("  \"layout_id\": " + json_q(self.layout_id) + ",\n")
  b.write_string("  \"layout_sha256\": " + json_q(self.layout_sha256) + ",\n")
  b.write_string("  \"status\": " + json_q(self.status) + ",\n")
  b.write_string("  \"export\": " + json_q(self.export_name) + ",\n")
  b.write_string("  \"arguments\": [")
  let mut i = 0
  for argument in self.arguments {
    if i > 0 {
      b.write_string(", ")
    }
    b.write_string(json_q(argument))
    i = i + 1
  }
  b.write_string("],\n")
  b.write_string("  \"budget\": " + self.budget.to_string() + ",\n")
  b.write_string(
    "  \"budget_explicit\": " +
    (if self.budget_explicit { "true" } else { "false" }) +
    ",\n",
  )
  b.write_string("  \"start_fuel\": " + self.start_fuel.to_string() + ",\n")
  b.write_string("  \"shape\": " + json_q(self.shape) + ",\n")
  b.write_string("  \"shape_reason\": " + json_q(self.shape_reason) + ",\n")
  b.write_string("  \"body_count\": " + self.body_count.to_string() + ",\n")
  b.write_string("  \"site_count\": " + self.site_count.to_string() + ",\n")
  b.write_string(
    "  \"static_cost_total\": " + self.static_cost_total.to_string() + ",\n",
  )
  b.write_string("  \"expected_charge\": " + self.expected_charge.to_string() + ",\n")
  b.write_string("  \"bound_kind\": " + json_q(self.bound_kind) + ",\n")
  b.write_string("  \"bound\": " + self.bound.to_string() + ",\n")
  b.write_string(
    "  \"reachable_body_count\": " +
    self.reachable_body_count.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"reachable_site_count\": " +
    self.reachable_site_count.to_string() +
    ",\n",
  )
  b.write_string(
    "  \"call_edge_count\": " + self.call_edge_count.to_string() + ",\n",
  )
  b.write_string(
    "  \"max_body_executions\": " + self.max_body_executions.to_string() + ",\n",
  )
  b.write_string("  \"original_sha256\": " + json_q(self.original_sha256) + ",\n")
  b.write_string("  \"metered_sha256\": " + json_q(self.metered_sha256) + ",\n")
  b.write_string("  \"erased_sha256\": " + json_q(self.erased_sha256) + ",\n")
  b.write_string(
    "  \"erased_bytes_equal\": " +
    (if self.erased_bytes_equal { "true" } else { "false" }) +
    ",\n",
  )
  b.write_string("  \"instrument_check\": " + json_q(self.instrument_check) + ",\n")
  b.write_string("  \"engines\": [")
  let mut e = 0
  for engine in self.engines {
    if e > 0 {
      b.write_string(",")
    }
    b.write_string("\n    {\n")
    b.write_string("      \"engine\": " + json_q(engine.engine) + ",\n")
    b.write_string(
      "      \"engine_version\": " + json_q(engine.engine_version) + ",\n",
    )
    b.write_string("      \"comparable\": {")
    b.write_string(" \"semantics\": " + (if engine.comparable_semantics { "true" } else { "false" }))
    b.write_string(", \"ledger\": " + (if engine.comparable_ledger { "true" } else { "false" }))
    b.write_string(", \"trap_class\": " + (if engine.comparable_trap_class { "true" } else { "false" }) + " },\n")
    b.write_string("      \"original\": ")
    gc_run_side_json(b, "      ", engine.original)
    b.write_string(",\n")
    b.write_string("      \"metered\": ")
    gc_run_side_json(b, "      ", engine.metered)
    b.write_string(",\n")
    let precharge = match engine.precharge_on_trap {
      Some(value) => if value { "true" } else { "false" }
      None => "null"
    }
    b.write_string("      \"precharge_on_trap\": " + precharge + ",\n")
    b.write_string("      \"assessment\": " + json_q(engine.assessment) + ",\n")
    b.write_string("      \"mismatches\": [")
    let mut m = 0
    for mismatch in engine.mismatches {
      if m > 0 {
        b.write_string(",")
      }
      b.write_string("\n        " + json_q(mismatch))
      m = m + 1
    }
    b.write_string("\n      ],\n")
    b.write_string("      \"expected_differences\": [")
    let mut d = 0
    for difference in engine.expected_differences {
      if d > 0 {
        b.write_string(",")
      }
      b.write_string("\n        " + json_q(difference))
      d = d + 1
    }
    b.write_string("\n      ]\n")
    b.write_string("    }")
    e = e + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"incomparable\": [")
  let mut k = 0
  for item in self.incomparable {
    if k > 0 {
      b.write_string(",")
    }
    b.write_string("\n    { ")
    b.write_string("\"engine\": " + json_q(item.engine))
    b.write_string(", \"field\": " + json_q(item.field))
    b.write_string(", \"reason\": " + json_q(item.reason))
    b.write_string(" }")
    k = k + 1
  }
  b.write_string("\n  ],\n")
  b.write_string("  \"run_sha256\": " + json_q(self.run_sha256) + "\n")
  b.write_string("}\n")
  b.to_string()
}
