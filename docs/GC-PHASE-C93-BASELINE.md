# Wasm-GC Phase C C93 循环体内同值步长写基线

本文件冻结 `gc-phase-c93-baseline-1`。C88 起四种规范循环形状的步长可以来自字面常量、已知非计数器局部或已知不可变全局；局部步长按入口已知值求值，循环体内任何对步长局部的 `local.set`/`local.tee` 都使形状回到 `loop-cycle`。C93 增加一个逐轮值域切片：入口值未知的步长局部可以从循环体内最近的同值写入取得步长。

C93 的可靠性依赖“全程序同值”证明。`gc_run_loop_body_step_source` 从步长读取处向前扫描到循环头，取最近的同类型、非计数器的 `local.set`/`local.tee`，回扫遇到 `unreachable`、结构化控制、`else`/`end`、分支、跳转、`return` 或尾调用即停止，因此只有每条到达读取处的路径都执行的写入才被接受。写入的写前窗口用空局部表求值：只接受字面常量、条件全局与 C92 常量来源的零参数 i64 调用结果，值须至少为 1 且类型与步长局部一致，因此该值与轮次无关。入口前缀内对同一步长局部的每次写入还须折叠为同一个值，结体扫描要求循环体内其余写入同样折叠为该值；两者任一不满足即回到 `loop-cycle`。入口与体内写入值不同时（入口 2、体内 1）保持拒绝：最近的体内写入在读取处占优这一事实单独成立，但本轮按“入口前缀与体内写入全同值”证明，作为保守的安全切片。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C93 夹具。每个夹具含两个函数：函数 0（导出 `run`）执行规范循环，函数 1 是零参纯 i64 表达式，不参与判定。十三个夹具覆盖四种规范形状与两个递增边界。九个有界正例：四种形状入口与体内同值写入（i32/i64 递减、有符号递减、i32/i64 递增）、无入口写入的纯体内步长（i32/i64 递减与递增）、递增零初值计数到上界、递增初值已不小于上界。四个对照：入口与体内异值、体内步长写入读取计数器、条件分支内的步长写入、体内两次异值写入，全部保持 `loop-cycle`；零步长写入只由单测固定，因为它在运行期不终止。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c93-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 步长来源 | 字面常量、已知非计数器局部、已知不可变全局；C93 起入口值未知的局部还可以来自循环体内最近的同值写入（空局部表的纯窗口、无控制指令间隔、入口前缀与体内写入全同值） |
| 循环形状与比较 | 与 C85–C92 完全一致 |
| 源码摘要 | `13bd1e8cc4101f8c5ea8d22dc8fe4e31281ae4a29b9424ad383bdd224cf36241`（293 个文件，按本节下文方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c93_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c93_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C93 修改 `src/gcprofile/gcrun.mbt`：`gc_run_loop_step_value` 增加 `start` 与 `i64_results` 参数，入口值未知的 `local.get` 分支回退到新函数 `gc_run_loop_body_step_source`；后者从读取处回扫到循环头，求值最近写入的空局部表窗口，并检查入口前缀同值；`gc_run_loop_trip` 记录 `step_total`，结体扫描只在步长局部每次写入都折叠为该值时放行。`src/gcprofile/gcrun_test.mbt` 新增 9 项 C93 单测，`src/gcprofile` 共 889 项；C88 的“体内写入使循环无界”单测保持通过。`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c93_test`；新增 `script/gc_phase_c93_test.py` 与 `script/gc_phase_c93_baseline_test.py`。`src/wasm` 的解码器、Profile、成本模型、布局与 Schema 文件不变，CLI 自描述身份与 C92 相同。文件数从 291 变为 293，摘要整体变化。复算方式与 C2–C92 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C93 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝 | 满足 |
| C1–C92 契约不回归 | C92 契约 327/327、C91 契约 161/161、C90 契约 257/257、C89 契约 155/155、C88 契约 125/125、C87 契约 155/155、C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C75 契约 159/159、C50 契约 125/125；本轮由门禁逐脚本复跑全部退出 0 | 满足 |
| 四种形状的体内同值写入 | `same-entry-i32`、`same-entry-i64`、`same-entry-signed`、`body-only-desc-i32`、`body-only-desc-i64`、`body-only-asc-i32`、`body-only-asc-i64`：`branch-graph`/`bounded-loop`、上界与扣费 6、可达函数体 1、站点 1；九个正例运行期全部 `passed`、扣费 6 | 满足 |
| 递增形状的边界 | `asc-zero-init`（初值 0、上界 8、步长 2）为 4 次迭代、上界与扣费 8；`asc-init-eq-bound`（初值 8、上界 8）按一次执行计、上界与扣费 2 | 满足 |
| 入口与体内异值保持拒绝 | `entry-differs`（入口 2、体内 1，与 C88 的 `i32-step-written` 同一字节）是 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`、运行期扣费 12 | 满足 |
| 回扫与同值限制 | `body-reads-counter`（体内步长读取计数器）、`body-conditional`（条件分支内写入）、`body-differs-writes`（体内两次异值写入）都是 `control-flow`/`loop-cycle`，运行期扣费分别为 2、6、4；零步长写入由单测固定，只做分析、不执行（运行期不终止） | 满足 |
| 只按实测差分 | C92 源码提交 `0c95fdf` 构建的 CLI 与 C93 构建逐夹具比较：十三个夹具在改造前全部是 `control-flow`/`loop-cycle`（`bound=0`、`expected_charge=2`）；C93 后九个转为 `branch-graph`/`bounded-loop`（七个 6、`asc-zero-init` 8、`asc-init-eq-bound` 2），四个判定不变；十三个夹具运行期扣费与改造前一致 | 满足 |
| 预算与上界的关系 | 正例 `same-entry-i32` 在 `--fuel 1` 低于 `expected_charge=6` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C93 不改变 Schema；C93 契约测试 `script/gc_phase_c93_test.py` 236/236 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行（门禁环境） | 满足 |
| 外部 Validator 差分 | 13 个夹具的原模块与插桩模块共 26 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用、多表与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；多表模块按 `LF-E002 multiple tables` 拒绝；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C92 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c93_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 步长来源 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_step_value` 的 `local.get` 分支在入口值未知或小于 1 时调用 `gc_run_loop_body_step_source`：回扫到循环头，取最近的同类型非计数器写入，空局部表求值写前窗口，值须至少为 1 |
| 回扫边界 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_body_step_source` 在 `unreachable`、0x02..0x0F 与尾调用处停止，只有直线路径到达读取处的写入被接受；入口前缀内对同一步长局部的每次写入须折叠为同一个值 |
| 结体扫描 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_trip` 记录 `step_total`；步长局部的结体写入只在空局部表窗口给出同类型、同值时放行，其余仍按 `loop-cycle` 拒绝；计数器自身的写入仍一律拒绝 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 9 项：四种形状的体内同值写入、递增零初值与初值等于上界、体内读取计数器、零步长、条件写入、体内异值写入；C88 的体内异值单测保持通过；`src/gcprofile` 共 889 项 |
| 契约测试 | `script/gc_phase_c93_test.py`、`script/gc_phase_c93_baseline_test.py` | 复放 13 个 C93 夹具的插桩、9 个有界正例、4 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、真实产物拒绝与外部差分；后者复算基线身份 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C93 的同值来源、回扫边界与全程序同值切片 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | `src/wasm` 共 106 项、`src/gcprofile` 共 889 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1503 项通过 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c93_test`，输出写入 `docs/evidence/gc_phase_c93_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C93 只证明：在 `gc-restricted-1` 的夹具上，规范循环的步长局部在入口值未知时，可以由循环体内最近的同值、纯窗口、无控制指令间隔的写入给出，且入口前缀与循环体内的全部写入折叠为同一个值。C93 不覆盖：

- 入口与体内写入值不同：最近的体内写入在读取处占优这一更强事实不单独证明，保持 `loop-cycle`；
- 条件分支内、循环体内的两次异值写入与读取计数器的步长窗口：回扫或结体扫描拒绝，保持 `loop-cycle`；
- 零步长写入：至少为 1 的条件不满足，保持 `loop-cycle`，且运行期不终止，只由单测固定；
- C90 明确不覆盖的边界：无符号比较与负值域、2 以上的有符号比较常量、递减形状初值小于等于 0、循环体内除 `local.tee` 外的其他逐迭代写入、尾调用环、导入调用与间接入口；
- 步长来自调用结果与 i64 递减逐轮刷新：保持各自记录；
- 元素 GC 构造、真实 MoonBit wasm-gc 产物与收据签发。

C90 清单中的“循环体内同值步长写”一项到此结束，出口条件取“实现入口前缀与体内写入全同值的切片，异值与条件写入保持 `loop-cycle`”。C90 清单的其余项保持各自记录：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 步长来自调用结果 | 零参数直接调用或包裹结果作为步长 | 有非零、至少为 1 与写入证明，或明确保持拒绝 |
| i64 递减逐轮刷新 | 循环体内重新调用并由已知结果刷新计数器 | 有逐轮调用的值域与终止证明，或明确保持 `loop-cycle` |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C93 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

后续工作各自发布新身份：步长来自调用结果需要尾部位置重构与值域证明；i64 递减逐轮刷新需要逐轮调用的值域与终止证明；元素 GC 构造与真实产物需要新的解析切片或 Profile 身份。
