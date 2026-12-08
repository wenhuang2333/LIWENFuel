# Wasm-GC Phase C C87 有符号递减比较基线

本文件冻结 `gc-phase-c87-baseline-1`。规范递减形状此前只接受减法后的等零判断：i32 形状把 `local.tee` 留下的计数器直接作为条件，i64 形状用 `i64.eqz`/`i32.eqz`，两者都要求已知初值能被步长整除。C87 接受减法后的有符号“大于零”比较 `i32.const 0; i32.gt_s` / `i64.const 0; i64.gt_s`：循环体在每次迭代末尾先减步长，再判断计数器是否仍大于零，因此迭代次数为初值除以步长向上取整，初值不要求整除。减法只把计数器从正数降到零或负数，最小值不低于 `1 - 步长`（步长至多为类型有符号最大值），不会越出有符号范围，因此不需要额外守卫。

C87 的可靠性：初值至少为 1，步长为 1..MAX_SIGNED 的字面量；第 k 次迭代后计数器为 `初值 - k*步长`，终止于第一个非正值，故执行次数等于 `ceil(初值/步长)`。计数器始终落在 `[初值 - 执行次数*步长, 初值]` 内，下界为 `1 - 步长 ≥ MIN_SIGNED + 2`；比较的操作数是计数器和字面零，顺序固定为 `i32.gt_s`/`i64.gt_s`。零初值、非零比较常量、未知初值或非常量步长均不执行、不计算上界，直接按 `loop-cycle` 拒绝。既有的等零递减形状与递增形状路径不变。

`gc-phase-c87-baseline-1` 的边界规则如下：

- 有符号递减形状：`local.get`、`i32.const`/`i64.const` 步长、`i32.sub`/`i64.sub`、`local.tee`、`i32.const 0`/`i64.const 0`、`i32.gt_s`/`i64.gt_s`、`br_if`，计数器局部在循环内只由该 `local.tee` 写入；
- 初值与步长：初值窗口沿用 C85 的已知值规则且至少为 1；步长仍只接受字面量，至少为 1；
- 迭代次数：`ceil(初值 / 步长)`，与是否整除无关；
- 等零递减形状：`tee` 直接作条件或 `i64.eqz`/`i32.eqz` 的接受范围与 C86 完全一致；
- 其他分析：入口闭包、已知值、条件数组、外层不动点、成本、布局、Schema 与默认 Profile 保持不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C87 夹具。每个夹具含两个函数：函数 0（导出 `run`）的规范递减循环使用有符号大于零比较，函数 1（`()->i64`）作为已知调用来源。初值 6、步长 2 的循环执行 3 次，上界与扣费 6；初值 5、步长 2 的不可整除循环执行 3 次，上界与扣费 6；包裹调用初值 4、步长 2 执行 2 次，上界与扣费 4；i64 初值 6、步长 2 执行 3 次，上界与扣费 6；i64 初值 9、步长 4 的不可整除循环执行 3 次，上界与扣费 6。三个对照：初值 0、步长 1（分析未知，运行期执行 1 次），比较常量为 1、初值 6、步长 2（分析未知，运行期执行 3 次），初值由未写局部给出（分析未知，运行期初值 0、执行 1 次），三者都保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费分别是 2、6、2。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c87-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 递减比较 | 接受 `i32.gt_s`/`i64.gt_s` 与字面零；初值至少为 1，迭代次数为 `ceil(初值/步长)` |
| 初值与步长 | 初值窗口沿用 C85；步长为 1..类型最大值的字面量 |
| 等零与递增形状 | 与 C86 完全一致 |
| 源码摘要 | `e74bf7b7552ded6ebc14f148d07ff692abd3a7a395bb766dbba074ca1dc79d35`（281 个文件，按第 3 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c87_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c87_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C87 修改 `src/gcprofile/gcrun.mbt` 的 `gc_run_loop_trip`：新增 `tail_head == 0x4A || tail_head == 0x55` 分支，校验 `get`、`const 步长`、`sub`、`tee`、`const 0`、`gt_s` 的完整尾部与计数器局部，按 `ceil(初值/步长)` 求迭代次数；`src/gcprofile/gcrun_test.mbt` 新增 5 项 C87 单测，`src/gcprofile` 共 819 项；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c87_test`；新增 `script/gc_phase_c87_test.py` 与 `script/gc_phase_c87_baseline_test.py`；Schema 文件不变。文件数从 279 变为 281，摘要整体变化。复算方式与 C2–C86 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C87 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C1–C86 契约不回归 | C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C25 契约 118/118、C16 契约 222/222、C15 契约 188/188、C50 契约 125/125；C2–C86 其余契约逐脚本复跑全部退出 0 | 满足 |
| 常量初值 | 初值 6、步长 2：`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费 6，`static_cost_total=2`、`site_count=1`、可达函数体 1、调用边 0 | 满足 |
| 不可整除初值 | 初值 5、步长 2：上界与扣费 6，运行期扣费 6（执行 3 次） | 满足 |
| 包裹调用初值 | `call; i32.wrap_i64` 初值 4、步长 2：上界与扣费 4，可达函数体 2、调用边 1 | 满足 |
| i64 常量初值 | i64 初值 6、步长 2：上界与扣费 6；i64 初值 9、步长 4：上界与扣费 6 | 满足 |
| 零初值对照 | 初值 0、步长 1：分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 2 | 满足 |
| 非零比较常量对照 | 比较常量为 1、初值 6、步长 2：分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期扣费 6 | 满足 |
| 未知初值对照 | 初值由未写局部给出：分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期扣费 2 | 满足 |
| 无环绕证明 | 计数器第 k 次迭代后为 `初值 - k*步长`，终止于第一个非正值；下界 `1 - 步长 ≥ MIN_SIGNED + 2`，分析与运行期都不做额外守卫 | 满足 |
| 前后差分 | C86 源码提交 `9369a82` 构建的 CLI 把八个夹具全部判为 `control-flow`/`loop-cycle`；C87 构建后五个正例变为 `branch-graph`/`bounded-loop`（上界与扣费 6/6/4/6/6），三个对照保持 | 满足 |
| 预算与上界的关系 | 正例 `--fuel 1` 低于 `expected_charge=6` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C87 不改变 Schema；C87 契约测试 `script/gc_phase_c87_test.py` 155/155 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 8 个夹具的原模块与插桩模块共 16 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C86 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c87_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 递减形状分支 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_trip` 新增尾部 0x4A（`i32.gt_s`）与 0x55（`i64.gt_s`）分支，要求 `get`、`const 步长`、`sub`、`tee`、`const 0`、`gt_s`、`br_if` 完整出现 |
| 初值与步长 | `src/gcprofile/gcrun.mbt` | 初值沿用 C85 的已知值规则并至少为 1；步长只接受字面量且至少为 1；比较常量必须为字面零 |
| 迭代次数 | `src/gcprofile/gcrun.mbt` | 按 `ceil(初值/步长)` 求次数，不要求整除，减法不越出有符号范围 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 5 项：i32 不可整除、i64 不可整除、零初值、非零比较常量、未知初值；`src/gcprofile` 共 819 项 |
| 契约测试 | `script/gc_phase_c87_test.py`、`script/gc_phase_c87_baseline_test.py` | 复放 8 个 C87 夹具的插桩、5 个有界正例、3 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、真实产物拒绝与外部差分；后者复算基线身份 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C87 的有符号递减接受范围与迭代次数公式 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | `src/wasm` 共 106 项、`src/gcprofile` 共 819 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1433 项通过 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c87_test`，输出写入 `docs/evidence/gc_phase_c87_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C87 只证明：在 `gc-restricted-1` 的夹具上，规范递减形状使用与字面零的有符号大于比较时，只要初值至少为 1、步长是正字面量，迭代次数与扣费按向上取整计算且与运行期一致；零初值、非零比较常量、未知初值与非常量步长仍拒绝。C87 不覆盖：

- 递减比较使用其他有符号形式（`i32.ge_s`/`i32.lt_s`、与 1 或不等于零的比较）；
- 无符号比较的负值域与环绕计数器；
- 初值或上界来自运行时值、未知局部或间接调用；
- 步长来自表达式、局部或调用结果；
- 循环体内的逐迭代写入、尾调用环、导入调用与间接入口；
- 真实 MoonBit wasm-gc 产物与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 条件窗口中的已知调用 | `if`/`br_if` 条件与写入窗口消费 `i32.wrap_i64` 的已知结果 | 有已知全局/写入不动点的求值顺序，或明确保持未知 |
| 递减形状的其余比较 | `ge_s`、与 1 比较、不等于零等形式 | 有等号与环绕证明，或明确保持拒绝 |
| 步长来源 | 步长来自已知局部、全局或调用结果 | 有非零与整除证明，或明确保持字面量要求 |
| i64 递减逐轮刷新 | 循环体内重新调用并由已知结果刷新计数器 | 有逐轮调用的值域与终止证明，或明确保持 `loop-cycle` |
| 表初始化与元素表达式扩展 | 表初始化表达式与元素表达式向量的 0x6A..0x6C（C83 遗留） | 有逐操作码解析与目标枚举，或明确保持 `LF-E002` 拒绝 |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C87 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
