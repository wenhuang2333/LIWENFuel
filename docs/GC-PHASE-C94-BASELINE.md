# Wasm-GC Phase C C94 步长来自调用结果基线

本文件冻结 `gc-phase-c94-baseline-1`。C88 起四种规范循环形状的步长可以来自字面常量、已知非计数器局部或已知不可变全局；C93 增加了循环体内同值写入来源。C90 把“步长来自调用结果”记为拒绝，出口条件是“非零、至少为 1 与写入证明，且尾部位置要重构（调用占两个槽位）”。C94 实现单槽位切片：i64 递减（`eqz` 与有符号比较）与 i64 递增形状的步长槽位可以放一个零参数、单 i64 结果、纯表达式函数体的直接调用结果。

C94 的可靠性依赖已知全局数组与调用结果的最小不动点。`gc_run_loop_step_value` 在步长槽位读到 0x10 且形状类型为 i64 时，取 `Imm::Idx` 目标并调用 `gc_run_direct_i64_result_at(i64_results, target)`；`gc_run_loop_trip` 的 `i64_results` 由 `gc_run_known_global_values` 构建：不可变全局与“全程序所有写入都把该全局写成同一个值”的可变全局都在其中，导入全局与写入异值的可变全局不在。被调者读到的每个全局都必须在该数组中已知，否则调用结果未知；被调者须为零参数、恰一个 i64 结果、函数体恰为 `expr; end`，递归由最小不动点保持未知，除数为零返回 -1。结果须至少为 1 且与形状类型一致；零结果、未知结果与被调者读取写入异值的可变全局都保持 `loop-cycle`。i32 形状的 `call` + `i32.wrap_i64` 占两个槽位，尾部位置不变式未重构；直接 i32 调用的步长也不在本切片内，两者保持 `loop-cycle`。i64 直接调用恰好占一个槽位，规范形状的操作码位置不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C94 夹具。每个夹具含两个或三个函数：函数 0（导出 `run`）执行规范循环，其余函数是零参被调者。九个夹具：五个有界正例为 i64 递减 `eqz`、i64 有符号比较、i64 递增、两跳调用链与读取写入不变全局的递减；四个对照为循环体把被调者读取的全局写成异值、被调者函数体为 `block` 表达式、i32 递减的 `call` + `i32.wrap_i64` 步长与 i32 递减的直接 i32 调用步长，全部保持 `loop-cycle`。零调用结果的步长只由单测固定，因为它在运行期不终止。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c94-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 步长来源 | 字面常量、已知非计数器局部、已知不可变全局、循环体内同值写入；C94 起 i64 递减与递增形状还可以是常量来源的零参数单 i64 直接调用结果（值须至少为 1，被调者读取的全局须在已知全局数组中） |
| 循环形状与比较 | 与 C85–C93 完全一致 |
| 源码摘要 | `98ef71301ced3dd60529103568db98b040625af554d538cd09ccef6fc5649644`（295 个文件，按本节下文方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c94_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c94_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C94 修改 `src/gcprofile/gcrun.mbt`：`gc_run_loop_step_value` 增加 i64 类型的 0x10 分支，取直接调用目标并查 `i64_results`，结果至少为 1 才作为步长；`gc_run_loop_trip` 的调用点与 `step_total` 结体扫描沿用 C93 结构，结果数组仍是 `gc_run_known_global_values` 的产物。`src/gcprofile/gcrun_test.mbt` 新增 5 项 C94 单测（三个正例、零调用结果与包裹 i32 步长对照），`src/gcprofile` 共 894 项。`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c94_test`；新增 `script/gc_phase_c94_test.py` 与 `script/gc_phase_c94_baseline_test.py`。`src/wasm` 的解码器、Profile、成本模型、布局与 Schema 文件不变，CLI 自描述身份与 C93 相同。文件数从 293 变为 295，摘要整体变化。复算方式与 C2–C93 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C94 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝 | 满足 |
| C1–C93 契约不回归 | C93 契约 236/236、C92 契约 327/327、C91 契约 161/161、C90 契约 257/257、C89 契约 155/155、C88 契约 125/125、C87 契约 155/155、C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C75 契约 159/159、C50 契约 125/125；本轮由门禁逐脚本复跑全部退出 0 | 满足 |
| i64 形状消费零参直接调用结果 | `call-step-i64-desc`、`call-step-i64-gt`、`call-step-i64-asc`：`branch-graph`/`bounded-loop`、上界与扣费 6、静态成本 2、可达函数体 2、站点 1、调用边 1、最大结体执行 3；`call-step-i64-chain` 经两跳调用链同样上界与扣费 6、可达函数体 3、调用边 2 | 满足 |
| 写入证明 | `call-step-mut` 的被调者读取可变 i64 全局 6，全程序无其他写入：已知全局数组保留该值，步长 6 使递减循环一次执行，上界与扣费 2、可达函数体 2、调用边 1、最大结体执行 1 | 满足 |
| 安全切片保持 `loop-cycle` | `call-step-written-global`（循环体把全局写成 3，扣费 4）、`call-step-block-callee`（被调者函数体为 `block` 表达式，扣费 6）、`call-step-i32-wrap`（`call` + `i32.wrap_i64` 步长，扣费 6）、`call-step-i32-direct`（直接 i32 调用步长，扣费 6）都是 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`、可达函数体 0、调用边 0 | 满足 |
| 只按实测差分 | C93 源码提交 `4b73c2a` 构建的 CLI 与 C94 构建逐夹具比较：九个夹具在改造前全部是 `control-flow`/`loop-cycle`（`bound=0`、`expected_charge=2`）；C94 后五个转为 `branch-graph`/`bounded-loop`（四个上界与扣费 6、`call-step-mut` 2），四个对照判定不变；九个夹具运行期扣费与改造前一致（正例 6/6/6/6/2，对照 4/6/6/6） | 满足 |
| 预算与上界的关系 | 正例 `call-step-i64-desc` 在 `--fuel 1` 低于 `expected_charge=6` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C94 不改变 Schema；C94 契约测试 `script/gc_phase_c94_test.py` 168/168 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行（门禁环境） | 满足 |
| 外部 Validator 差分 | 9 个夹具的原模块与插桩模块共 18 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用、多表与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；多表模块按 `LF-E002 multiple tables` 拒绝；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C93 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c94_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 步长来源 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_step_value` 的 0x10 分支在 `kind == 0x7e` 时取 `Imm::Idx` 直接调用目标，查已知 i64 结果数组；结果至少为 1 才返回步长，否则保持未知 |
| 结果域 | `src/gcprofile/gcrun.mbt` | 复用 `gc_run_direct_i64_results`：零参数、单 i64 结果、函数体恰为 `expr; end` 的纯表达式才登记；递归经最小不动点保持未知，除数为零返回 -1；数组由 `gc_run_known_global_values` 构建，含全程序写入不变的可变全局 |
| 形状覆盖 | `src/gcprofile/gcrun.mbt` | i64 递减（`eqz` 与有符号比较）与 i64 递增的步长调用点不变；i64 直接调用占一个槽位，规范形状的尾部位置与操作码位置保持；i32 形状不进入该分支 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 5 项：i64 递减 `eqz`、i64 有符号比较、i64 递增三个正例、零调用结果与包裹 i32 步长对照；`src/gcprofile` 共 894 项 |
| 契约测试 | `script/gc_phase_c94_test.py`、`script/gc_phase_c94_baseline_test.py` | 复放 9 个 C94 夹具的插桩、5 个有界正例、4 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、真实产物拒绝与外部差分；后者复算基线身份 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C94 的直接调用步长切片、已知全局写入证明与尾部位置边界 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/wasm` / `src/gcprofile` | `src/wasm` 共 106 项、`src/gcprofile` 共 894 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1508 项通过 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c94_test`，输出写入 `docs/evidence/gc_phase_c94_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C94 只证明：在 `gc-restricted-1` 的夹具上，i64 递减与 i64 递增形状的步长槽位可以由常量来源的零参数单 i64 直接调用结果给出，结果至少为 1，被调者读取的全局在已知全局数组中。C94 不覆盖：

- 包裹 i32 调用结果（`call` + `i32.wrap_i64` 占两个槽位）与直接 i32 调用作为步长：保持 `loop-cycle`，尾部位置不变式未重构；
- 零调用结果：至少为 1 的条件不满足，保持 `loop-cycle`，且运行期不终止，只由单测固定；
- 被调者读取写入异值的可变全局与被调者函数体非直线（`block` 表达式）：结果未知，保持 `loop-cycle`；
- 带参数、多结果与递归调用的结果：C92 切片保持未知；
- i64 递减逐轮刷新（循环体内重新调用并刷新计数器）：保持 `loop-cycle`，需要逐轮调用的值域与终止证明；
- C90 明确不覆盖的边界：无符号比较与负值域、2 以上的有符号比较常量、递减形状初值小于等于 0、循环体内除 `local.tee` 外的其他逐迭代写入、尾调用环、导入调用与间接入口；
- 元素 GC 构造、真实 MoonBit wasm-gc 产物与收据签发。

C90 清单中的“步长来自调用结果”一项到此结束，出口条件取“实现零参、单 i64 结果、纯表达式直接调用的单槽位切片（i64 递减与递增形状），包裹 i32 结果与直接 i32 调用明确保持 `loop-cycle`”。C90 清单的其余项保持各自记录：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| i64 递减逐轮刷新 | 循环体内重新调用并由已知结果刷新计数器 | 有逐轮调用的值域与终止证明，或明确保持 `loop-cycle` |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C94 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

后续工作各自发布新身份：包裹 i32 步长需要尾部位置重构与两个槽位的值域证明；i64 递减逐轮刷新需要逐轮调用的值域与终止证明；带参数与多结果需要调用上下文与返回值域；元素 GC 构造与真实产物需要新的解析切片或 Profile 身份。
