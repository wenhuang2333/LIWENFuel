# Wasm-GC Phase C C88 规范步长来源基线

本文件冻结 `gc-phase-c88-baseline-1`。此前四种规范循环形状都只在步长位置接受字面量常量：i32 与 i64 的等零递减形状要求 `get, const 步长, sub, tee`，有符号递减形状要求 `get, const 步长, sub, tee, const 0, gt_s, br_if`，递增形状要求 `get, const 步长, add, tee, const 上界, lt, br_if`。C88 起这四处都可以改为循环前已知的非计数器局部（`local.get`）或已知全局（`global.get`），循环的迭代次数在上界证明成立时照常计算。

C88 的可靠性：步长值必须能证明至少为 1；局部步长的值来自循环前的已知值表，且该局部索引不得等于计数器，循环体内任何 `local.set`/`local.tee` 写到该局部即回退 `loop-cycle`；全局步长只读取已知全局表，其不变性由 C51–C58 的写入扫描保证，导入、导出或写入无法折叠回初始化值的全局保持未知。等零递减形状仍要求初值整除步长，有符号递减与递增形状仍按向上取整；步长为 1..类型最大值，减法/加法的计数器下界与上界证明沿用 C84–C87，不新增环绕风险。

`gc-phase-c88-baseline-1` 的边界规则如下：

- 步长来源：字面量常量、循环前已知的非计数器同类型局部、已知同类型全局，三者都要求值至少为 1；
- 局部步长：索引不得等于计数器；循环体内的 `local.set`/`local.tee` 写到该局部即整体回退 `loop-cycle`；
- 全局步长：只接受已知全局表中的条目，写入扫描沿用 C51 起的规则；
- 等零递减形状：`tee` 直接作条件或 `i64.eqz`/`i32.eqz`，初值仍须整除步长；
- 有符号递减形状：`i32.gt_s`/`i64.gt_s` 与字面零比较，迭代次数 `ceil(初值/步长)`；
- 递增形状：`i32.lt_u`/`i32.lt_s`/`i64.lt_u`/`i64.lt_s`，迭代次数按（上界 - 初值）除以步长向上取整；
- 其他分析：入口闭包、已知值、条件数组、外层不动点、成本、布局、Schema 与默认 Profile 保持不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C88 夹具。每个夹具含两个函数，函数 0（导出 `run`）承载循环，函数 1 不被调用，只用于固定模块形状。局部步长夹具在循环前把步长写入非计数器局部：i32 等零递减的初值 6、步长 2 执行 3 次，上界与扣费 6；i32 有符号递减的初值 5、步长 2 执行 3 次，上界与扣费 6；i64 有符号递减的初值 7、步长 3 执行 3 次，上界与扣费 6。全局步长夹具使用一个初始化 2 的不可变 i32 全局、初值 0、上界 6，执行 3 次，上界与扣费 6。两个对照：循环体把步长局部改写为 1（分析未知，运行期执行 6 次），计数器本身作为步长（减法结果恒为 0，运行期执行 1 次），两者都保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费分别是 12、2。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c88-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 步长来源 | 字面量、循环前已知的非计数器局部、已知全局；值至少为 1 |
| 步长约束 | 局部不得是计数器，循环体内不得写入；全局只取已知全局表 |
| 等零递减 | 与 C87 一致，初值仍须整除步长 |
| 有符号递减与递增 | 与 C86/C87 一致，迭代次数向上取整 |
| 源码摘要 | `5aa6243777e299f7a0d60e50fe77064991822ca7d0e0a73dadc86460d601b896`（283 个文件，按第 3 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c88_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c88_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C88 修改 `src/gcprofile/gcrun.mbt`：新增 `gc_run_loop_step_value`，并把等零递减（i32 与 i64）、有符号递减与递增四条分支的步长读取改为调用它；循环体扫描在计数器之外同时拒绝步长局部的写入。`src/gcprofile/gcrun_test.mbt` 新增 7 项 C88 单测，`src/gcprofile` 共 826 项；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c88_test`；新增 `script/gc_phase_c88_test.py` 与 `script/gc_phase_c88_baseline_test.py`；Schema 文件不变。文件数从 281 变为 283，摘要整体变化。复算方式与 C2–C87 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C88 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C1–C87 契约不回归 | C87 契约 155/155、C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C25 契约 118/118、C16 契约 222/222、C15 契约 188/188、C50 契约 125/125；C2–C87 其余契约逐脚本复跑全部退出 0 | 满足 |
| i32 局部步长等零递减 | 步长局部 2、初值 6：`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费 6，`static_cost_total=2`、`site_count=1`、可达函数体 1、调用边 0 | 满足 |
| i32 局部步长有符号递减 | 步长局部 2、初值 5：上界与扣费 6，运行期扣费 6（执行 3 次） | 满足 |
| i64 局部步长有符号递减 | 步长局部 3、初值 7：上界与扣费 6，运行期扣费 6（执行 3 次） | 满足 |
| 全局步长递增 | 不可变 i32 全局 2、初值 0、上界 6：上界与扣费 6，运行期扣费 6（执行 3 次） | 满足 |
| 步长局部被写对照 | 循环体写入步长局部：分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 12 | 满足 |
| 计数器作步长对照 | 减法恒为 0：分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期扣费 2 | 满足 |
| 步长下界与写入证明 | 步长至少为 1；局部步长不等于计数器且循环体内无写入；全局步长来自已知全局表；等零递减的整除与有符号递减/递增的取整沿用 C84–C87 的下界/上界证明 | 满足 |
| 前后差分 | C87 源码提交 `d7bcc8e` 构建的 CLI 把六个夹具全部判为 `control-flow`/`loop-cycle`；C88 构建后四个正例变为 `branch-graph`/`bounded-loop`（上界与扣费各 6），两个对照保持 | 满足 |
| 预算与上界的关系 | 正例 `--fuel 1` 低于 `expected_charge=6` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C88 不改变 Schema；C88 契约测试 `script/gc_phase_c88_test.py` 125/125 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 6 个夹具的原模块与插桩模块共 12 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C87 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c88_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 步长读取 | `src/gcprofile/gcrun.mbt` | 新增 `gc_run_loop_step_value`，按操作码识别字面量、`local.get`（同类型、非计数器、已知值至少为 1）与 `global.get`（同类型、已知值至少为 1）；无效时返回 -1 并回退 `loop-cycle` |
| 四条形状分支 | `src/gcprofile/gcrun.mbt` | i32 等零递减在 `end-4`、i64 等零递减在 `end-6`、有符号递减在 `end-6`、递增在 `bound_start-3` 读取步长，并记录局部步长索引供循环体扫描使用 |
| 循环体扫描 | `src/gcprofile/gcrun.mbt` | 计数器与步长局部在循环体内的 `local.set`/`local.tee` 写入都回退 `loop-cycle` |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 7 项：i32/i64 局部步长、局部步长有符号递减、全局步长递增、步长局部被写、计数器作步长、零步长递增；`src/gcprofile` 共 826 项 |
| 契约测试 | `script/gc_phase_c88_test.py`、`script/gc_phase_c88_baseline_test.py` | 复放 6 个 C88 夹具的插桩、4 个有界正例、2 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、真实产物拒绝与外部差分；后者复算基线身份 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C88 的三类步长来源与约束 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | `src/wasm` 共 106 项、`src/gcprofile` 共 826 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1440 项通过 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c88_test`，输出写入 `docs/evidence/gc_phase_c88_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C88 只证明：在 `gc-restricted-1` 的夹具上，四种规范形状的步长位置可以由循环前已知的非计数器局部或已知全局提供，只要值至少为 1、局部不被循环体写入且不是计数器，迭代次数与扣费就和运行期一致。C88 不覆盖：

- 步长来自表达式、调用结果、未知局部或未知全局；
- 步长小于 1、零步长或经由环绕得到的步长；
- 等零递减形状在初值不整除步长时的接受（仍拒绝）；
- 步长局部在循环体内被写入（即使写入折叠为同值，仍拒绝）；
- 递减形状的其余比较形式与无符号比较的负值域；
- 真实 MoonBit wasm-gc 产物与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 条件窗口中的已知调用 | `if`/`br_if` 条件与写入窗口消费 `i32.wrap_i64` 的已知结果 | 有已知全局/写入不动点的求值顺序，或明确保持未知 |
| 递减形状的其余比较 | `ge_s`、与 1 比较、不等于零等形式 | 有等号与环绕证明，或明确保持拒绝 |
| 步长来自调用结果 | 零参数直接调用或包裹结果作为步长 | 有非零、至少为 1 与写入证明，或明确保持拒绝 |
| 循环体内同值步长写 | 步长局部在循环体内被写入但每轮折叠为同一已知值 | 有逐轮写入的值域证明，或明确保持 `loop-cycle` |
| i64 递减逐轮刷新 | 循环体内重新调用并由已知结果刷新计数器 | 有逐轮调用的值域与终止证明，或明确保持 `loop-cycle` |
| 表初始化与元素表达式扩展 | 表初始化表达式与元素表达式向量的 0x6A..0x6C（C83 遗留） | 有逐操作码解析与目标枚举，或明确保持 `LF-E002` 拒绝 |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C88 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
