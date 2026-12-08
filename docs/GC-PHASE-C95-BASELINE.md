# Wasm-GC Phase C C95 i64 递减逐轮刷新基线

本文件冻结 `gc-phase-c95-baseline-1`。C94 让 i64 递减与递增形状的步长槽位消费常量来源的零参数单 i64 直接调用结果；C90 留下的“i64 递减逐轮刷新”一项要求循环体内重新调用并由已知结果刷新计数器，出口条件为“有逐轮调用的值域与终止证明，或明确保持 `loop-cycle`”。C95 实现 `eqz` 尾部的单轮切片：i64 递减尾部为 `call, local.set L, local.get L, i64.eqz, i32.eqz, br_if` 时，每轮调用的已知结果把计数器刷新为同一个值；结果为零时首轮刷新后条件立即退出，循环恰执行一轮。

C95 的可靠性依赖逐轮调用的常量性与尾部条件的常量求值。被调者须为零参数、恰一个 i64 结果、函数体恰为 `expr; end` 的纯表达式；结果数组复用 `gc_run_direct_i64_result_at(i64_results, target)`，由已知全局值构建（不可变全局与全程序写入不变的可变全局），递归经最小不动点保持未知，除数为零返回 -1。数组在整个分析中为常量，因此每轮刷新的值相同：`eqz` 尾部在结果未知或非零时条件恒为继续（非零刷新可证明不终止），保持 `loop-cycle`；只有已知零结果使首轮刷新后的条件为退出，迭代次数为 1、扣费 2。结体扫描只豁免刷新处的那一次 `local.set`；循环体内其他对计数器的写入仍按 `loop-cycle` 拒绝，刷新写入与条件读取还须指向同一个计数器局部。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C95 夹具。每个夹具含两个或三个函数：函数 0（导出 `run`）执行 i64 递减循环并在尾部重新调用，其余函数是零参被调者。六个夹具：三个有界正例为直接调用已知零结果、两跳调用链已知零结果与读取写入不变可变全局的零结果；三个对照为循环体把被调者读取的全局写成异值、被调者函数体为 `block` 表达式、刷新前还有一次计数器写入，全部保持 `loop-cycle`。已知非零结果的刷新只由单测固定，因为它在运行期不终止。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c95-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 计数器刷新 | C95 起 i64 递减尾部可以是 `call, local.set L, local.get L, i64.eqz, i32.eqz, br_if`：已知零结果刷新后条件退出、循环恰执行一轮；未知或非零结果保持 `loop-cycle` |
| 循环形状与比较 | 与 C85–C94 完全一致（C95 新增的刷新尾部只接 `eqz`） |
| 源码摘要 | `d8c755a810e18d260acdb26ff763d6337489fc1fe7513114f15288e769d64116`（297 个文件，按本节下文方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c95_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c95_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C95 修改 `src/gcprofile/gcrun.mbt`：`gc_run_loop_trip` 的 i64 递减分支先识别刷新尾部（0x10/0x21/0x20/0x50/0x45），查已知 i64 结果数组，结果为零时记 `trip = 1`；新增 `refresh_index`，结体扫描只豁免该位置的计数器写入。`src/gcprofile/gcrun_test.mbt` 新增 5 项 C95 单测，`src/gcprofile` 共 899 项；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c95_test`；新增 `script/gc_phase_c95_test.py` 与 `script/gc_phase_c95_baseline_test.py`。`src/wasm` 的解码器、Profile、成本模型、布局与 Schema 文件不变，CLI 自描述身份与 C94 相同。文件数从 295 变为 297，摘要整体变化。复算方式与 C2–C94 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C95 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝 | 满足 |
| C1–C94 契约不回归 | C94 契约 168/168、C93 契约 236/236、C92 契约 327/327、C91 契约 161/161、C90 契约 257/257、C89 契约 155/155、C88 契约 125/125、C87 契约 155/155、C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C75 契约 159/159、C50 契约 125/125；本轮由门禁逐脚本复跑全部退出 0 | 满足 |
| 零结果刷新有界 | `refresh-zero`、`refresh-mut-invariant`：`branch-graph`/`bounded-loop`、上界与扣费 2、静态成本 2、站点 1、可达函数体 2、调用边 1、最大结体执行 1；`refresh-chain` 经两跳调用链同样上界与扣费 2、可达函数体 3、调用边 2 | 满足 |
| 写入证明 | `refresh-mut-invariant` 的被调者读取可变 i64 全局 0，全程序无其他写入：已知全局数组保留该值，刷新为零 | 满足 |
| 安全切片保持 `loop-cycle` | `refresh-written-global`（循环体把全局写成 0、被调者读取异值的入口值 6）、`refresh-block-callee`（被调者函数体为 `block` 表达式）、`refresh-extra-counter-write`（刷新前还有一次计数器写入）都是 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`、可达函数体 0、调用边 0，运行期扣费 2 | 满足 |
| 非零与未知刷新 | 已知非零结果的刷新使 `eqz` 条件恒为继续，循环不终止，只由单测固定、不作运行期执行；未知结果没有逐轮值域证明 | 满足 |
| 只按实测差分 | C94 实现提交 `d79f09d` 构建的 CLI 与 C95 构建逐夹具比较：六个夹具在改造前全部是 `control-flow`/`loop-cycle`（`bound=0`、`expected_charge=2`）；C95 后三个转为 `branch-graph`/`bounded-loop`（上界与扣费 2），三个对照判定不变；六个夹具运行期扣费与改造前一致（全部 2） | 满足 |
| 预算与上界的关系 | 正例 `refresh-zero` 在 `--fuel 1` 低于 `expected_charge=2` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C95 不改变 Schema；C95 契约测试 `script/gc_phase_c95_test.py` 121/121 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行（门禁环境） | 满足 |
| 外部 Validator 差分 | 6 个夹具的原模块与插桩模块共 12 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用、多表与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；多表模块按 `LF-E002 multiple tables` 拒绝；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C94 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c95_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 刷新识别 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_trip` 的 i64 递减分支在 `end - 6 .. end - 2` 依次匹配 `0x10`、`0x21`、`0x20`、`0x50`、`0x45`，刷新与条件读取须指向计数器局部，否则按 `loop-cycle` 拒绝 |
| 结果与终止 | `src/gcprofile/gcrun.mbt` | 调用目标查 `i64_results`（零参数、单 i64 结果、纯表达式、已知全局写入证明）；结果为零时记录 1 轮，未知或非零保持 `loop-cycle`（非零刷新在 `eqz` 尾部可证明不终止） |
| 结体扫描 | `src/gcprofile/gcrun.mbt` | 新增 `refresh_index`，只豁免刷新处那一次 `local.set`；循环体内其他计数器写入仍拒绝，`local.tee` 路径不变 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 5 项：零结果刷新、非零结果（只分析）、非直线被调者、刷新前额外计数器写入、刷新写入非计数器局部；`src/gcprofile` 共 899 项 |
| 契约测试 | `script/gc_phase_c95_test.py`、`script/gc_phase_c95_baseline_test.py` | 复放 6 个 C95 夹具的插桩、3 个有界正例、3 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、真实产物拒绝与外部差分；后者复算基线身份 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C95 的刷新尾部、零结果单轮与未知/非零边界 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/wasm` / `src/gcprofile` | `src/wasm` 共 106 项、`src/gcprofile` 共 899 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1513 项通过 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c95_test`，输出写入 `docs/evidence/gc_phase_c95_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C95 只证明：在 `gc-restricted-1` 的夹具上，i64 递减形状的 `eqz` 尾部可以由一个零参数直接调用的已知零结果刷新计数器，首轮刷新后条件退出、循环恰执行一轮。C95 不覆盖：

- 已知非零结果的刷新：在 `eqz` 尾部条件恒为继续、循环不终止，保持 `loop-cycle`（只由单测固定，不作运行期执行）；
- 有符号比较尾部的刷新（`eq`/`ne`/`lt_s`/`le_s`/`gt_s`/`ge_s`）：本切片只匹配 `eqz`，其余保持 `loop-cycle`；
- 未知结果：被调者读取写入异值的可变全局、函数体非直线、带参数、多结果与递归调用都保持 `loop-cycle`；
- 循环体内刷新处以外的计数器写入、刷新写入非计数器局部：保持 `loop-cycle`；
- C94 的边界：包裹 i32 调用步长（两个槽位）与直接 i32 调用步长保持 `loop-cycle`；
- C90 明确不覆盖的边界：无符号比较与负值域、2 以上的有符号比较常量、初值小于等于 0、循环体内除 `local.tee` 与 C95 刷新外的逐迭代写入、尾调用环、导入调用与间接入口；
- 元素 GC 构造、真实 MoonBit wasm-gc 产物与收据签发。

C90 清单中的“i64 递减逐轮刷新”一项到此结束，出口条件取“实现 `eqz` 尾部、已知零结果刷新的单轮切片；非零、未知与有符号比较尾部的刷新保持 `loop-cycle`”。C90 清单的其余项保持各自记录：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C95 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

后续工作各自发布新身份：有符号比较尾部的刷新需要按常量比较结果判定退出或恒真；带参数与多结果需要调用上下文与返回值域；元素 GC 构造与真实产物需要新的解析切片或 Profile 身份。
