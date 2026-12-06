# Wasm-GC Phase C C5 调用图上界基线

本文件冻结 `gc-phase-c5-baseline-1`：在 C4 的运行期差分之上，把上界从直线型函数体扩展到无环直接调用图。`gc-run` 现在区分 `flat`、`call-graph` 与 `control-flow` 三种形状：无控制流操作码的模块沿用 `static-cost-total`；可达函数体只含直线代码与直接 `call`、调用图无环且不调用导入函数时，按从导出函数出发的路径计数加权求和，得到 `reachable-call-cost`；其余形状不声明上界并记录原因。运行报告升级为 `gc-run-report-v2`。C5 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c4-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C5 冻结时的测量，自 2026-12-06 起由 `gc-phase-c6-baseline-1` 取代：`gc-run-report-v2` 增加 `branch-graph` 形状，无回边的结构化分支从 `control-flow` 移入 `branch-upper-bound`，C5 的三种形状与源码摘要不再表示当前行为。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c5-baseline-1` |
| 冻结日期 | 2026-12-06 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost`；`control-flow` → `none` |
| 形状原因 | `straight-line`、`acyclic-calls`、`control-opcode`、`call-cycle`、`import-call`、`imported-export` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `1f07476ea62f4f8e0168fb526c1ae0f231065d8ed5dd9876487c63fddd64892c`（117 个文件，按第 5 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c5_test.txt`、`docs/evidence/gc_phase_c5_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c5_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。复算方式与 C2–C4 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C5 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、篡改片段金额、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| 直线型形状不变 | 单站点夹具报告 `shape=flat`、`shape_reason=straight-line`、可达 `1/1/0/1`、`static_cost_total=2`、`expected_charge=2`、`bound_kind=static-cost-total`、`bound=2`；完成调用扣费 2 | 满足 |
| 无环调用链上界 | 双函数体夹具（导出体与直接被调体各一个站点）报告 `shape=call-graph`、`shape_reason=acyclic-calls`、可达 `2/2/1/1`、`static_cost_total=4`、`expected_charge=4`、`bound_kind=reachable-call-cost`、`bound=4`；完成调用扣费 4 | 满足 |
| 共享被调函数加权计数 | 两个调用者共享一个被调体、被调体在运行期执行两次的夹具报告可达 `4/3/4/2`、`static_cost_total=6`、`expected_charge=8`、`bound=8`；完成调用扣费 8。静态总额未重复计算被调体，加权上界按路径计数把它计两次 | 满足 |
| 不可达函数体不取消上界 | 可达调用链只含直线代码、另一个含 `if` 的函数体不可达的夹具仍报告 `shape=call-graph`、可达 `2` 个体、`bound=2`；完成调用扣费 2。形状判定只检查从导出函数可达的函数体 | 满足 |
| 导入调用与调用环不声明上界 | 单元测试中，含导入调用的调用链报告 `shape=control-flow`、`shape_reason=import-call`、`bound_kind=none`、可达计数为 0；含直接调用环的夹具报告 `shape_reason=call-cycle`。两者都无法经 CLI 执行：导入夹具缺少 `env.f`，环夹具没有预算且 V8 执行器无超时，故以单元测试固定分类 | 满足 |
| 控制流不声明上界 | 含 `if` 与控制流操作码的夹具报告 `shape=control-flow`、`shape_reason=control-opcode`、`bound_kind=none`、`bound=0`、可达计数为 0；完成调用扣费 2，状态 `passed` | 满足 |
| Trap 前扣费与预算耗尽 | `ref.cast` 夹具在 V8 上仍以 `guest_trap` 结束、扣费 2、`precharge_on_trap=true`；单站点夹具与调用链夹具在 `--fuel 1` 下均报告 `fuel_exhausted`、扣费 2、状态 `expected-difference` | 满足 |
| 多运行时不可比较项 | V8 报告语义、账本与 Trap 分类可比；wasm5 只报告语义可比，`ledger=false`、`trap_class=false`，逐项原因写入 `incomparable`；调用图夹具的差分在 V8 上执行，直线型与 `ref.cast` 夹具另在 wasm5 上执行 | 满足 |
| 溢出与失败关闭 | 加权求和使用非负 i64 加乘，溢出返回 `Unsupported("gc-run: cost overflows i64", -1)`，不产生截断上界 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 接受正例报告并约束形状、原因、上界种类与可达计数的一致性；`script/gc_phase_c5_test.py` 134/134 项通过；C4 契约测试对 v2 报告 106/106 项通过；`script/schema_check.py` 84 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 8 个夹具的原模块与插桩模块共 16 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 真实 MoonBit `wasm-gc` 产物 | `examples/moonbit_gc/probe.wasm` 含 `struct`/`array` 构造，按 `LF-E002` 被 `gc-restricted-1` 拒绝；C5 差分只覆盖四指令 Profile 内的夹具，真实产物覆盖仍记为阻塞项 | 阻塞 |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C4 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 退出 0；证据清单 source 为当次源码提交、dirty=false；release identity 为 candidate（未提供发布 tag）；逐项数字见第 5 节与 `docs/evidence/gc_phase_c5_baseline.txt` | 满足 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 形状扫描与成本绑定 | `src/gcprofile/gcrun.mbt` | `gc_run_shape` 为每个定义函数体记录站点成本、控制流操作码、导入调用与直接调用边。全局无控制流时取 `flat`；否则从导出函数对可达函数体做 DFS，检测调用环与导入调用，再按逆后序传播路径计数：每个函数体的执行次数等于进入它的路径数，上界为 Σ 函数体成本 × 执行次数。含控制流、环或导入调用时不声明上界并给出原因；导入导出直接记为 `imported-export` |
| 报告与摘要 | `src/gcprofile/gcrun.mbt` | 构造 `gc-run-report-v2` 的 32 个字段，新增 `shape_reason`、`reachable_body_count`、`reachable_site_count`、`call_edge_count`、`max_body_executions`；规范文本新增 `shape\|<shape>\|<reason>` 与 `reachable\|bodies\|sites\|edges\|max` 行；`run_sha256` 由规范文本重算，引擎版本参与摘要，因此摘要不作为跨版本基线条件 |
| CLI | `cmd/liwenfuel/gc_run.mbt`、`main.mbt` | `gc-run original metered --export NAME [--fuel N] [--arg V]… [--engine v8\|wasm5\|both] [--json] [-o FILE]`；摘要行输出 `shape=<shape> (<reason>) reachable=<bodies>/<sites>/<edges>/<max>`；退出码 0 通过或预期差异、1 差分失败、2 输入或用法错误、3 引擎没有执行 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 封闭 32 个字段；固定 Profile、成本、布局、起始燃料与 `instrument_check=verified`；`flat` 绑定 `straight-line` 与展示单站点计数，`call-graph` 绑定 `acyclic-calls`、至少两个可达函数体、至少一条调用边与 `bound≥2`，`control-flow` 绑定 `none`、`bound=0` 与可达计数 0；状态与引擎评估、预算与上界、不可比较字段逐项约束。`gc-run-report.schema.json` 保留为 C4 的历史 v1 格式 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增直接调用链、共享被调函数、调用环、导入调用、不可达含分支函数体、完成扣费等于可达上界与 v2 摘要字段七类用例；`src/gcprofile` 共 310 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c5_test.py`、`script/gc_phase_c5_baseline_test.py` | 前者复放 8 个夹具的插桩、双引擎差分、调用图计数、预算差异与负例，并固定身份摘要；后者复算基线身份并重放直线型、调用链、共享被调函数与控制流夹具 |
| 门禁 | `script/check.sh` | 4e assurance 阶段纳入 `gc_phase_c5_test`，输出写入 `docs/evidence/gc_phase_c5_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C5 只证明：在 `gc-restricted-1` 的四条转换指令夹具上，可达函数体只含直线代码与直接 `call`、调用图无环且不调用导入函数时，按路径计数加权的函数体成本之和可以作为完成扣费的上界，并与 V8 观测的完成扣费相等；不可达的函数体不改变形状判定；含控制流、调用环或导入调用的模块明确不声明上界。它不检查操作数栈上的值确实是该堆类型的引用，不覆盖带分支或循环的函数体、间接调用、导入调用或调用环，不覆盖真实 MoonBit `wasm-gc` 产物，也不签发收据。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 控制流函数上界 | 分支、循环与间接调用的路径记账 | 能声明上界或明确不声明，并与分支覆盖夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C5 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 复现

```sh
export MOON_HOME="$PWD/temp/gate_moon"
export LIWENFUEL_WASM5="$HOME/.moon/bin/wasm5"
export WASM_TOOLS="$(command -v wasm-tools)"

moon test --target native src/wasm
moon test --target native src/gcprofile
python3 script/gc_phase_c5_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c5_baseline_test.py
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c5_test.py` 与 `gc_phase_c5_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。

## 6 冻结的失效条件

以下任一变化使 `gc-phase-c5-baseline-1` 失效，需要发布新的基线编号并重跑第 5 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C5 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 直线型、调用链、共享被调函数或控制流夹具的原模块/插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。

## 7 与 C4 基线的关系

`gc-phase-c4-baseline-1` 冻结的是插桩复核前置、双引擎运行期差分与直线型静态上界，报告为 `gc-run-report-v1`。C5 扩展了 `src/gcprofile/gcrun.mbt`、`cmd/liwenfuel/gc_run.mbt`、`src/gcprofile/gcrun_test.mbt`、`script/check.sh`、`script/schema_check.py` 与 C4 契约测试，新增 v2 Schema 与 C5 脚本，因此 C4 的源码摘要不再对应当前树；C4 文档与证据保留为历史测量，v1 Schema 保留为历史格式。当前身份以本文件与 `docs/evidence/gc_phase_c5_baseline.txt` 为准。

C5 不重跑 Phase B 的 3438 个变异体，也不声称调用图上界改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。
