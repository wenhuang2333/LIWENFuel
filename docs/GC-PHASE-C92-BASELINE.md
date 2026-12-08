# Wasm-GC Phase C C92 条件窗口已知调用结果基线

本文件冻结 `gc-phase-c92-baseline-1`。C65 起函数入口闭包从函数导出与 `start` 出发沿直接调用展开；C57–C91 让入口直线段与循环体内的已知局部、已知不可变全局与纯常量表达式进入条件与写入窗口。C90 及之前的条件窗口遇到 `call` 一律记未知：被调函数无参数、恰返回一个 i64、函数体是纯常量表达式时，调用结果虽由模块字节决定，`if`/`br_if` 条件与 `global.set` 写入窗口仍不消费它，循环被判为 `loop-cycle`。C92 增加常量来源的结果数组，让这类调用结果进入条件与写入窗口。

C92 的可靠性依赖求值顺序与来源不变性。`gc_run_constant_i64_results` 在 `gc_run_blocked_globals` 的外层循环之前一次求值：导入全局位置为 -1，定义全局只接受不变条目（`entry[1] == 0x00`），用 `gc_run_global_entry_value` / `gc_run_i64_global_entry_value` 折叠初值，再交给既有的 `gc_run_direct_i64_results`；后者只接受零参数、单 i64 结果、函数体恰为 `expr; end` 的纯表达式被调函数，递归由最小不动点保持未知，除数为零返回 -1。数组不读取任何可变全局，因此在整个分析中为常量，不参与写入不动点。求值顺序固定为：阻止全局集合 → 已知/条件全局 → 常量来源调用结果 → 入口局部 → 条件可达性 → 稳定局部 → 可达性 → 写入扫描；阻止集合只增不减，常量来源在扫描前后相同。依赖可变全局的调用结果按这一顺序无法在写入不动点内求值，C92 不实现它：这是本轮的安全切片，保持未知。完整精度的替代方案（每轮外层不动点重算可变全局依赖结果）列为后续工作，未实现。

C92 同时修正窗口的操作码映射：`i32.wrap_i64` 是 0xA7，`i64.extend_i32_u` 是 0xAD。C91 及之前的条件窗口把 0xAD 当作 i64→i32 环绕，且不接受 0xA7；C92 在两个窗口按真实操作码求值，写入窗口新增 0xA7，`i64.eqz` 与 i64 比较的结果类型也随 0xAC/0xAD 正确记为 i64。修正可能改变使用旧映射的模块判定，方向不保证单向；本轮二十个夹具上未观察到反向变化，其中改造前全部为 `control-flow`/`loop-cycle`，改造后九个转为 `branch-graph`/`bounded-loop`，十一个判定不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C92 夹具。每个夹具含三个或四个函数：函数 0（导出 `run`）执行一次站点序列后调用函数 1；函数 1 在循环后读取已知条件，为真时向全局 1 写入 4，循环计数器每轮加 2、与参数比较；函数 2 是零参 i64 被调者，函数体为纯表达式。全局 0 与 1 是可变 i32 6，全局 2 是可变 i32 0；不可变全局夹具另有 i64 全局。九个有界正例：非零调用结果的 `eqz` 为假、与零的不等为假、有符号大于零为假、`i32.wrap_i64` 后的非零结果为假、两跳调用链、不可变 i64 全局结果、写入窗口已知结果保持全局常量、0xA7 与 0xAD 非零常量的折叠。十一个对照：真条件形式（零结果 `eqz`、与零不等、wrap 零、不可变零、0xA7/0xAC 零常量）、可变全局被调者、带参被调者、多结果被调者、异值写入与未实现一元操作码（`i32.extend8_s`）保持未知。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c92-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 常量来源 | 零参数、单 i64 结果、纯表达式函数体、只读常量与不可变全局的直接调用结果；在写入不动点之前一次求值，全分析期间为常量 |
| 循环形状与比较 | 与 C85–C91 完全一致 |
| 源码摘要 | `aca97e285975a1dcf9ebfe27e59493d86c50a5cec7bc9c3b9682a2ae879c3882`（291 个文件，按本节下文方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c92_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c92_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C92 修改 `src/gcprofile/gcrun.mbt`：新增 `gc_run_constant_i64_results` 构建不可变 i32/i64 全局数组并调用既有的 `gc_run_direct_i64_results`；`gc_run_literal_window_value`、`gc_run_literal_condition`、`gc_run_entry_local_values`、`gc_run_stable_local_values`、`gc_run_reachable_instrs_at` 与写入窗口族（`gc_run_write_expression_start`、`gc_run_write_expression_value`、`gc_run_local_value_before`、`gc_run_entry_local_value`、`gc_run_global_write_keeps_constant`）接收结果数组；`gc_run_blocked_globals` 在外层循环前一次求值；`gc_run_reachable_instrs` 传入空数组（无模块上下文，调用保持未知）。`src/gcprofile/gcrun_test.mbt` 新增 22 项 C92 单测，`src/gcprofile` 共 880 项；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c92_test`；新增 `script/gc_phase_c92_test.py` 与 `script/gc_phase_c92_baseline_test.py`。`src/wasm` 的解码器没有改动。Profile、成本模型、布局与 Schema 文件不变，CLI 自描述身份与 C91 相同。文件数从 289 变为 291，摘要整体变化。复算方式与 C2–C91 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C92 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝 | 满足 |
| C1–C91 契约不回归 | C91 契约 161/161、C90 契约 257/257、C89 契约 155/155、C88 契约 125/125、C87 契约 155/155、C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C75 契约 159/159、C50 契约 125/125；本轮由门禁逐脚本复跑全部退出 0 | 满足 |
| 条件窗口消费零参 i64 调用结果 | `call-eqz-five`、`call-ne-zero`、`call-gt-zero`、`call-wrap-five`、`call-imm6`：`branch-graph`/`bounded-loop`、上界与扣费 8、可达函数体 3；`call-chain` 经两跳调用链同样上界与扣费 8、可达函数体 4 | 满足 |
| 写入窗口消费已知结果 | `write-keep` 的写入值等于全局当前常量：全局保持常量、上界与扣费 8；`write-differs` 写入异值：保持 `loop-cycle` | 满足 |
| 安全切片保持未知 | `call-mut6`（可变全局被调者）、`call-arg`（带参）、`call-multi`（多结果）都是 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`；递归被调者的 `call-cycle` 由单测固定 | 满足 |
| 0xA7/0xAD 操作码修正 | `wrap-const-five`（0xA7）与 `extendu-const-five`（0xAD）折叠为假、上界与扣费 8；`wrap-const-zero`、`extends-const-zero` 为真保持 `loop-cycle`；未实现的 `i32.extend8_s`（0xC0）不折叠，`extend8-unknown` 保持 `loop-cycle` | 满足 |
| 只按实测差分 | C91 源码提交 `84fcc78` 构建的 CLI 与 C92 构建逐夹具比较：二十个夹具在改造前全部是 `control-flow`/`loop-cycle`（`bound=0`、`expected_charge=2`）；C92 后九个转为 `branch-graph`/`bounded-loop`（上界与扣费 8），十一个判定不变；二十个夹具运行期全部 `passed`、扣费 8 | 满足 |
| 预算与上界的关系 | 正例 `call-eqz-five` 在 `--fuel 1` 低于 `expected_charge=8` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C92 不改变 Schema；C92 契约测试 `script/gc_phase_c92_test.py` 327/327 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 20 个夹具的原模块与插桩模块共 40 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用、多表与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；多表模块按 `LF-E002 multiple tables` 拒绝；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C91 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c92_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 常量来源 | `src/gcprofile/gcrun.mbt` | `gc_run_constant_i64_results` 为全部全局建 i32/i64 数组：导入位置 -1，定义全局只接受 `entry[1] == 0x00` 的不变条目并按 `gc_run_global_entry_value` / `gc_run_i64_global_entry_value` 折叠初值；不读取可变全局，数组在全分析中为常量 |
| 结果域 | `src/gcprofile/gcrun.mbt` | 复用 `gc_run_direct_i64_results`：零参数、单 i64 结果、函数体恰为 `expr; end` 的纯表达式才登记；递归经最小不动点保持未知，除数为零返回 -1 |
| 条件窗口 | `src/gcprofile/gcrun.mbt` | `gc_run_literal_window_value` 的 0x10 分支在扫描时按已知结果记账、求值时压入 i64 值；`gc_run_literal_condition` 透传结果数组 |
| 写入窗口 | `src/gcprofile/gcrun.mbt` | `gc_run_write_expression_start` 接受 0x10 叶子与 0xA7；`gc_run_write_expression_value` 对 0x10 压入已知值，0xA7 按 `i32.wrap_i64` 求值，`i64.eqz` 与 i64 比较的结果类型记为 i64 |
| 操作码修正 | `src/gcprofile/gcrun.mbt` | 条件窗口的 0xAC/0xAD 统一为 i32→i64 扩展，新增 0xA7 i64→i32 环绕；与 C91 的 0xAD 误标 i64→i32 相比按真实操作码求值 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 22 项：非零结果折叠、真条件保持、不可变/可变全局、带参、多结果、递归、调用链、写入同值/异值、0xA7/0xAD/0xAC 与未实现操作码；`src/gcprofile` 共 880 项 |
| 契约测试 | `script/gc_phase_c92_test.py`、`script/gc_phase_c92_baseline_test.py` | 复放 20 个 C92 夹具的插桩、9 个有界正例、11 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、真实产物拒绝与外部差分；后者复算基线身份 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C92 的常量来源、安全切片与 0xA7/0xAD 修正 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | `src/wasm` 共 106 项、`src/gcprofile` 共 880 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1494 项通过 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c92_test`，输出写入 `docs/evidence/gc_phase_c92_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C92 只证明：在 `gc-restricted-1` 的夹具上，零参数、单 i64 结果、纯表达式函数体、只读常量与不可变全局的直接调用结果可以进入 `if`/`br_if` 条件与 `global.set` 写入窗口，已知为假的条件使循环有界，写入窗口的已知同值使全局保持常量。C92 不覆盖：

- 依赖可变全局的调用结果：按求值顺序不能进入写入不动点，保持未知；完整精度的逐轮重算未实现；
- 带参数、多结果与递归调用的结果：保持未知（递归只在单测中固定）；
- 未实现的一元操作码（如 `i32.extend8_s`）：窗口不折叠，条件保持未知；
- C90 明确不覆盖的边界：无符号比较与负值域、2 以上的有符号比较常量、初值小于等于 0 的形状、循环体内除 `local.tee` 外的逐迭代写入、尾调用环、导入调用与间接入口；
- 元素 GC 构造、真实 MoonBit wasm-gc 产物与收据签发。

C90 清单中的“条件窗口中的已知调用”一项到此结束，出口条件取“常量来源部分实现，可变全局依赖、带参数与多结果部分明确保持未知”。C90 清单的其余项保持各自记录：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 步长来自调用结果 | 零参数直接调用或包裹结果作为步长 | 有非零、至少为 1 与写入证明，或明确保持拒绝 |
| 循环体内同值步长写 | 步长局部在循环体内被写入但每轮折叠为同一已知值 | 有逐轮写入的值域证明，或明确保持 `loop-cycle` |
| i64 递减逐轮刷新 | 循环体内重新调用并由已知结果刷新计数器 | 有逐轮调用的值域与终止证明，或明确保持 `loop-cycle` |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

表初始化与元素表达式的 0x6A..0x6C 一项已在 C91 以“保持 `LF-E002` 拒绝”结束。`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C92 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

后续工作各自发布新身份：可变全局依赖结果的逐轮重算需要定义外层不动点的收敛条件与上限；步长与逐轮刷新需要循环体的逐轮值域与终止证明；元素 GC 构造与真实产物需要新的解析切片或 Profile 身份。
