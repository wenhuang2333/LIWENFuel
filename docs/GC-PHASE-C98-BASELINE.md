# Wasm-GC Phase C C98 带参数调用结果条件窗口基线

本文件冻结 `gc-phase-c98-baseline-1`。C90 留下的“带参数与多结果的调用结果”一项要求处理已知实参元组下的 i64 返回值与多结果选择，出口条件为“有调用上下文与返回值域证明，或明确保持未知”。C98 实现条件窗口里的带参数直接调用切片；多结果选择、写入窗口与循环上界窗口中的带参数调用保持未知。

C98 的调用上下文只收录定义函数：参数全部为 i32/i64、结果恰为一个 i64、函数体以 `end` 结束且可按单表达式扫描覆盖整个函数体。条件窗口在 `call` 处从自身类型化栈弹出参数个数的已知非负值，按被调函数的参数类型逐位核对（i32 参数要求栈类型 i32，i64 参数要求 i64），把实参作为参数局部种子进入被调函数体求值；非参数局部保持未知初值，全局读取使用本轮的 `condition_i32`/`condition_i64` 数组，零参数嵌套调用仍按 `constant_i64_results` 读取。求值与被调函数体都是纯表达式规则（`gc_run_i64_expression_value`），没有控制流与副作用，递归无法进入：带参数的被调函数不在零参数常量数组中，嵌套的带参数调用在函数体扫描处失败。

求值发生在 C81 外层最大不动点之内，与条件窗口的 `global.get` 叶子同一口径。被调函数读取的、尚未被阻止的可变全局在本轮取条件数组给出的初始值；若该全局在可达位置被写入不同值，写入不动点把它置为未知并触发新一轮，外层循环收敛后的最后一轮用最终 blocked 集合重算，结果随之为未知。调用上下文在不动点之外按模块结构一次性构建，只记录可求值的被调函数，不参与写入不动点。

以下情形保持未知并记录在本阶段边界：返回多个结果的被调函数不进入单 i64 结果路径；非 i64 结果的被调函数不收录；非整数（如 f32）参数不收录；嵌套的带参数调用在函数体扫描处失败；`global.set` 写入窗口、循环上界与循环体步长窗口中的带参数调用仍按空上下文求值；实参未知、实参类型与参数不符、实参个数不足时窗口失败。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c98-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 条件窗口调用 | 定义函数、i32/i64 参数、单 i64 结果、单表达式体；实参来自窗口类型化栈并按参数类型核对；逐调用求值在外层不动点内 |
| 保持未知 | 多结果、非 i64 结果、非整数参数、嵌套带参数调用、写入窗口与循环上界窗口中的带参数调用 |
| 源码摘要 | `84bf873b8e8412878b9f923e36bc98acbada5220fabf1ff055b9e12676d4473f`（303 个文件，按本节下文方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c98_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c98_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C98 修改 `src/gcprofile/gcrun.mbt`（新增调用上下文与条件窗口的带参数求值，向条件、入口与可达性路径传递上下文）、`src/gcprofile/gcrun_test.mbt`（新增 15 项 C98 测试）、`cmd/liwenfuel/gc_run.mbt` 帮助文本、`script/check.sh`（两个 4e assurance 循环纳入 `gc_phase_c98_test`），新增 `script/gc_phase_c98_test.py` 与 `script/gc_phase_c98_baseline_test.py`。Profile、成本模型、布局与 Schema 文件不变，CLI 自描述身份与 C97 相同。文件数从 301 变为 303，摘要整体变化。复算方式与 C2–C97 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C98 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| C1–C97 契约不回归 | C97 契约 41/41、C96 契约 177/177、C95 契约 121/121、C94 契约 168/168、C93 契约 236/236、C92 契约 327/327、C91 契约 161/161、C90 契约 257/257、C89 契约 155/155、C88 契约 125/125、C87 契约 155/155、C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C75 契约 159/159、C50 契约 125/125；本轮由门禁逐脚本复跑全部退出 0 | 满足 |
| 已知实参折叠 | 9 个有界夹具：扩展实参 5、实参加 1、实参乘 2、混合 `(i32, i64)` 实参、单 i64 实参、包裹后的非零结果、未被阻止的可变全局、带参数被调者读零参数常量、实参 0 的 `br_if` 跳过写入；全部 `branch-graph`、`bounded-loop`、上界与期望费用 8、运行费用 8 | 满足 |
| 保持未知对照 | 8 个对照夹具：实参 0 为真、实参来自被阻止的可变全局、多结果、非 i64 结果、未写入的局部、被阻止的可变全局、嵌套带参数调用、实参 5 的 `br_if` 写入可达；全部 `control-flow`、`loop-cycle`、上界 0、期望费用 2 | 满足 |
| 外部类型差分 | 17 个原模块与 17 个插桩模块全部被 `wasm-tools validate` 接受；夹具集不含结构非法的调用形状（实参不足与类型不符只在分析器单测中构造） | 满足 |
| 前 C98 差分 | 以 C97 源码提交 `e76c8fc` 构建的 CLI 在 `--legacy` 模式下把同一 17 个夹具全部判为 `loop-cycle`（221/221 项通过）；本轮 9 个有界夹具的行为差异全部来自 C98 的条件窗口带参数求值 | 满足 |
| 无回归差分 | C92 的“带参数被调者保持未知”对照夹具（实参 0、被调者返回 0）在 C98 下条件由未知变为已知为真，判定仍为 `loop-cycle`；C92 契约 327/327 全部复跑通过，无夹具翻转 | 满足 |
| 单元测试 | `src/gcprofile` 923/923（新增 15 项：已知实参、参数运算、混合参数、i64 参数、包裹、可变全局、嵌套零参数调用、真零值、未知实参、多结果、非 i64、未写入局部、被阻止全局、嵌套带参数、`br_if` 两向），`src/wasm` 112/112，在 wasm、wasm-gc、js、native 四个后端通过；native 全量 1543/1543 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C98 不改变 Schema；C98 契约测试 `script/gc_phase_c98_test.py` 286/286 项通过（9 个有界、8 个对照，含预算、双引擎、确定性与 fail-closed 负例） | 满足 |
| 真实产物与运行期 | `examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝；`gc-restricted-1` 仍是 `defined-analysis`，不签发运行期收据 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C97 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c98_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 分析层 | `src/gcprofile/gcrun.mbt` | 新增 `GcRunCallContext`、`gc_run_call_context`、`gc_run_call_context_param_count` 与 `gc_run_call_context_value`；`gc_run_literal_window_value` 在 `call` 处按上下文弹实参、核对类型、逐调用求值；条件、入口、稳定局部与可达性路径逐层传递上下文；写入窗口与循环窗口传空上下文 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 15 项 C98 测试与夹具构造器 `gc98_test_module`、`gc98_chain_module`、`gc98_test_helper_extra`；`src/gcprofile` 共 923 项 |
| 契约测试 | `script/gc_phase_c98_test.py`、`script/gc_phase_c98_baseline_test.py` | 复放 17 个夹具的形状、原因、上界、费用、可达计数与运行费用，预算、双引擎、确定性、`-o`、fail-closed 负例与 34 个模块的外部验证；`--legacy` 模式对前 C98 CLI 断言全部 `loop-cycle`；后者复算基线身份、两个有界夹具的摘要与有界/对照类 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明条件窗口带参数调用的收录条件、求值口径与保持未知的类别 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c98_test`，输出写入 `docs/evidence/gc_phase_c98_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C98 只证明条件窗口内的单 i64 结果、整数参数的直接调用可以在已知实参元组下求值，且求值口径与外层最大不动点一致；它不覆盖：

- 返回多个结果的调用与多结果选择：仍保持未知；选择哪一结果需要额外的结果域与栈选择证明；
- 写入窗口、循环上界与循环体步长窗口中的带参数调用：仍按空上下文求值，保持未知；
- 嵌套的带参数调用：函数体扫描只接受零参数常量来源，保持未知；
- 非整数参数（f32/f64/v128/reference）与除零、溢出等运行期失败：分别保持不可用与未知，不放宽结果范围；
- 间接调用、导入调用与尾调用：不在直接调用上下文内，保持 C90 记录的阻塞；
- 真实 MoonBit wasm-gc 产物、运行期收据与发布标记：分别由“真实产物与发布”一项与发布身份处理。

C90 清单中的“带参数与多结果的调用结果”一项按“条件窗口的带参数单 i64 结果已实现、多结果选择明确保持未知”记录。C90 清单的其余项保持各自记录：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |
| 发布身份 | `release identity` 停在 candidate | 提供发布 tag；按约束不推送 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C98 不得把本基线中的有界判定、插桩报告或外部验证观测当作运行期收据；`gc-restricted-1` 仍为 `defined-analysis`，收据签发保持关闭。
