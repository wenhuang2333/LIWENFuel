# Wasm-GC Phase C C84 i32 窗口消费 i64 调用结果基线

本文件冻结 `gc-phase-c84-baseline-1`。C48/C49 已把无参数、纯 i64 表达式函数体的直接 `call` 结果固定为已知值，C50 只把该结果接入规范循环的 i64 初值与 i64 递增上界窗口；i32 初值/上界窗口与循环步长当时仍拒绝调用结果。C84 把 i32 初值/上界窗口放宽一步：窗口可消费该已知 i64 结果，经 `i32.wrap_i64`（0xA7）按 32 位环绕折叠，只保留非负结果。二进制解码层不变，模块仍是标准 wasm；表、元素、全局与调用图规则不变，循环步长仍只接受字面量。

C84 的可靠性：窗口求值带 i32/i64 类型栈，`call` 只以 i64 值入栈；`i32.wrap_i64` 只接受 i64 操作数，环绕结果落在 0x80000000..0xFFFFFFFF 时记未知；i32 比较与 i32 二元运算只接受两个 i32 操作数，最终窗口值必须是单个 i32。已知调用结果仍由 `gc_run_direct_i64_result_at` 按函数索引查表，裸 `call` 未接 `i32.wrap_i64`、未知被调函数、未写局部、零或环绕为负的结果都保持未知，循环按 `loop-cycle` 拒绝。递增形状的初值仍须为字面 0，循环计数器、步长与回边形状沿用 C25/C26/C50，不自证终止。

`gc-phase-c84-baseline-1` 的边界规则如下：

- 递减形状：i32 初值窗口可含已知 i64 直接调用与 `i32.wrap_i64`，初值须在 1..2^31-1 且整除步长；
- 递增形状：初值仍须为字面 0，上界窗口可含已知 i64 直接调用、`i32.wrap_i64`、`i32.add` 等 i32 运算与 i32 比较，上界按步长取整数倍上界；
- 循环步长：仍只接受 `local.get`、`i32.const` 与规范二元运算，调用结果不进入步长；
- 类型栈：`call` 以 i64 入栈，`i32.wrap_i64` 弹 i64 推非负 i32，i32 运算与比较要求 i32 操作数，最终须为 i32；
- 其他分析：入口闭包、已知值、条件数组、外层不动点、成本、布局、Schema 与默认 Profile 保持不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C84 夹具。每个夹具含两个函数：函数 0（导出 `run`）的规范循环窗口调用函数 1，函数 1（`()->i64`）返回已知常量。递减夹具的初值为 `call; i32.wrap_i64; local.set`，函数 1 返回 4，步长 2，上界与扣费 4；递增夹具的初值为字面 0，上界为 `call; i32.wrap_i64`，函数 1 返回 6，步长 2，上界与扣费 6；上界表达式夹具为 `call; i32.wrap_i64; i32.const 1; i32.add`，折叠 5、按步长取上界 6，扣费 6。三个正例分析为 `branch-graph`/`bounded-loop`/`branch-upper-bound`，可达函数体 2、调用边 1。四个对照：递增形状的初值由调用结果写入（仍须字面 0），被调函数读取未写局部（结果未知），被调函数返回 0（上界为零），步长窗口内调用（步长非字面量）；四者都保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 2。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c84-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| i32 窗口 | 初值/上界窗口接受已知 i64 直接调用与 `i32.wrap_i64`；裸调用、未知结果与环绕为负保持 `loop-cycle`；递增初值仍为字面 0 |
| 循环步长 | 只接受 `local.get`、`i32.const` 与规范二元运算；调用结果不进入步长 |
| 解码与段 | 二进制解码、全局初始化、元素段与数据段规则维持 C83；C84 只改分析器窗口求值 |
| 源码摘要 | `2892369a19f1d407e9e7eadd433fa98cf243c82613ce311e308cd264079af4c7`（275 个文件，按第 3 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c84_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c84_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C84 修改 `src/gcprofile/gcrun.mbt` 的 i32 窗口求值（`gc_run_loop_expression_start` 接受已知 i64 直接调用与 0xA7；`gc_run_loop_expression_value` 增加 `i64_results` 参数与 i32/i64 类型栈，0x10 以 i64 入栈，0xA7 弹 i64 推非负 i32，0x45/0x46..0x4F/0x6A..0x78 按栈类型检查，最终值须为 i32）与三个调用点；`src/gcprofile/gcrun_test.mbt` 新增 6 项 C84 单测；`script/gc_phase_c50_test.py` 把 `i64-bound-call-i32` 从 `loop-cycle` 对照改判有界（125/125）；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c84_test`；新增 `script/gc_phase_c84_test.py` 与 `script/gc_phase_c84_baseline_test.py`；Schema 文件不变。文件数从 273 变为 275，摘要整体变化。复算方式与 C2–C83 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C84 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C1–C83 契约不回归 | C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C75 契约 159/159、C50 契约 125/125；C2–C83 其余契约逐脚本复跑全部退出 0 | 满足 |
| 递减初值 | 初值窗口 `call; i32.wrap_i64; local.set`，被调函数返回 4，步长 2；分析 `branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 4，`static_cost_total=2`、`site_count=1`、可达函数体 2、调用边 1、`max_body_executions=1` | 满足 |
| 递增上界 | 初值字面 0，上界窗口 `call; i32.wrap_i64`，被调函数返回 6，步长 2；上界与扣费 6，可达函数体 2、调用边 1、`max_body_executions=3` | 满足 |
| 上界表达式 | `call; i32.wrap_i64; i32.const 1; i32.add` 折叠 5，按步长取上界 6；上界与扣费 6，可达函数体 2、调用边 1、`max_body_executions=3` | 满足 |
| 递增初值对照 | 递增形状初值由调用结果写入，仍违反字面 0 规则；分析保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 2 | 满足 |
| 未知结果对照 | 被调函数读取未写局部，C48/C49 不求值；分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，扣费 2 | 满足 |
| 零上界对照 | 被调函数返回 0，上界为零；分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，扣费 2 | 满足 |
| 步长调用对照 | 步长窗口内含 `call; i32.wrap_i64`，步长非字面量；分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，扣费 2 | 满足 |
| 前后差分 | C83 身份提交 `275b985` 构建的 CLI 把七个夹具全部判为 `control-flow`/`loop-cycle`；C84 构建后前三个正例变为 `branch-graph`/`bounded-loop`（上界与扣费 4/6/6），四个对照保持 | 满足 |
| 环绕为负 | `i32.wrap_i64` 环绕为负时窗口未知；分析器单测以 `i64.const 2147483648` 的被调函数覆盖，形状保持 `control-flow`/`loop-cycle` | 满足 |
| 预算与上界的关系 | 正例 `--fuel 1` 低于 `expected_charge=4` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C84 不改变 Schema；C84 契约测试 `script/gc_phase_c84_test.py` 134/134 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 7 个夹具的原模块与插桩模块共 14 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C83 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c84_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 窗口起点扫描 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_expression_start` 对 0x10 通过 `gc_run_direct_i64_result_at` 查已知结果，未知时返回 -1；0xA7 按栈效果净零计入；i32 比较与二元运算沿用原需求计数 |
| 窗口求值 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_expression_value` 增加 `i64_results` 参数与并行 `kinds` 类型数组；0x10 以 kind 0（i64）入栈，0xA7 只接受 kind 0 并弹 i64 推非负 i32（kind 1），0x45/0x46..0x4F/0x6A..0x78 要求 kind 1，最终 `kinds[0]` 必须为 1 |
| 调用点 | `src/gcprofile/gcrun.mbt` | 递减初值、递增上界与上界起点预检三处传入 `i64_results`；递增形状的初值仍只解析字面 0，步长仍只解析 `local.get`/`i32.const`/二元运算 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 6 项：递减初值有界、递增上界有界、上界表达式有界、未知被调函数、零上界、环绕为负；使用既有的 `gc50_test_loop_call_module` 构造器 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C84 的 `i32.wrap_i64` 接受范围、非负限制与步长不变 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | `src/wasm` 共 106 项、`src/gcprofile` 共 804 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1418 项通过 |
| 契约测试 | `script/gc_phase_c84_test.py`、`script/gc_phase_c84_baseline_test.py`、`script/gc_phase_c50_test.py` | 复放 7 个 C84 夹具的插桩、3 个有界正例、4 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、遥测与真实产物拒绝、外部差分；C50 契约复放并把 `i64-bound-call-i32` 断言为有界；基线验证器复算身份 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c84_test`，输出写入 `docs/evidence/gc_phase_c84_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C84 只证明：在 `gc-restricted-1` 的夹具上，规范 i32 循环的初值/上界窗口可消费 C48/C49 已知的 i64 直接调用结果，经 `i32.wrap_i64` 折叠为非负 i32，且类型栈、非负限制、递增初值、零值与步长规则仍按 `loop-cycle` 拒绝越界情形。C84 不覆盖：

- 带参数、多结果、间接/尾/函数引用调用的返回值与 i64 调用的负值；
- `i64.extend_i32_s/u` 等其他跨类型转换进入 i32 窗口；
- 递增初值表达式（仍须字面 0）与步长表达式（仍须字面量）；
- 递减形状对调用结果的逐轮刷新（递减初值只在循环前执行一次）；
- i32 窗口中的除法、取余、移位与旋转操作码（沿用 C25/C26 白名单）；
- 运行期内联、真实 MoonBit wasm-gc 产物的 GC 构造与 `struct`/`array`；
- 尾调用环、导入调用、间接入口与逐调用边绑定权重；
- 收据签发、宿主写入约束与跨模块链接契约。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| i32 窗口中的完整整数运算 | 0x6D..0x78 的除法、取余、位运算、移位与旋转进入初值/上界窗口 | 有除零、溢出与环绕值域，或明确保持 `loop-cycle` |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 跨类型转换窗口 | `i64.extend_i32_s/u` 与有符号扩展进入 i32/i64 窗口 | 有类型栈与值域规则，或明确拒绝 |
| 递增初值表达式 | 非零字面初值、已知局部初值与划分步长后的终止度量 | 有初值到上界的剩余迭代计算，或明确保持 `loop-cycle` |
| i64 递减逐轮刷新 | 循环体内重新调用并由已知结果刷新计数器 | 有逐轮调用的值域与终止证明，或明确保持 `loop-cycle` |
| 表初始化与元素表达式扩展 | 表初始化表达式与元素表达式向量的 0x6A..0x6C（C83 遗留） | 有逐操作码解析与目标枚举，或明确保持 `LF-E002` 拒绝 |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C84 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
