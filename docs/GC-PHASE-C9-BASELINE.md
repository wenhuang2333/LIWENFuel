# Wasm-GC Phase C C9 可枚举间接调用上界基线

本文件冻结 `gc-phase-c9-baseline-1`：在 C8 的循环族之上，把目标可静态枚举的 `call_indirect`（0x11）加入无环调用图。`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状；枚举成立时，每个 `call_indirect` 站点对元素段中的每个目标各连一条调用边，全部目标集的加权成本是保守上界，报告 `bound_kind=reachable-call-upper-bound`，完成扣费只要求不超过 `expected_charge`。不满足枚举条件的间接/尾/函数引用调用仍归入 `control-flow`/`indirect-call`。

枚举成立需要同时满足：

- 模块恰有一张表，本地定义、元素类型 `(ref null func)`、无初始化表达式，且表未导出；
- 元素段非空，且全部是活动索引式段（flags 0/2），目标表为 0；不存在被动、声明或表达式段；
- 没有 start 节；
- 任一函数体都不含表写入或元素段操作：`table.set`（0x26）、`table.init`（0xFC0C）、`elem.drop`（0xFC0D）、`table.copy`（0xFC0E）、`table.grow`（0xFC0F）、`table.fill`（0xFC11）；
- 每个 `call_indirect` 的表索引为 0；`return_call_indirect`（0x13）、`call_ref`（0x14）与 `return_call_ref`（0x15）仍不枚举；
- 元素段目标不得是导入函数；任一可达函数体中的可枚举 `call_indirect` 若指向的表含导入目标，按 `import-call` 拒绝。

元素段目标按完整函数索引空间记录，含重复项与不同偏移；目标类型索引不参与过滤，全部目标都计入，因此结果只会高于实际完成扣费。运行报告沿用 `gc-run-report-v2`，新增 `bound_kind` 取值 `reachable-call-upper-bound`，其余字段与枚举不变；C9 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c8-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C9 冻结时的测量，自 2026-12-07 起由 `gc-phase-c10-baseline-1` 取代：C10 新增非单位常量步长与循环内直接调用的边权重，C9 的源码摘要不再表示当前行为。可枚举间接调用目标与 `reachable-call-upper-bound` 在 C10 中保持不变。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c9-baseline-1` |
| 冻结日期 | 2026-12-07 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost`（纯直接调用图）或 `reachable-call-upper-bound`（含可枚举间接目标）；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 形状原因 | `straight-line`、`acyclic-calls`、`acyclic-branches`、`bounded-loop`、`control-opcode`、`loop-cycle`、`indirect-call`、`call-cycle`、`import-call`、`imported-export` |
| 可枚举间接目标 | 单一本地 funcref 表（无初始化表达式、未导出）、全部活动索引式元素段指向表 0、无 start 节、无表写入与元素段操作、目标非空且均为本地函数 |
| 无上界间接调用 | 不满足枚举条件的 0x11，以及 `return_call_indirect`（0x13）、`call_ref`（0x14）、`return_call_ref`（0x15），记为 `indirect-call`；可枚举目标含导入函数时记为 `import-call` |
| 分支操作码 | `block`（0x02）、`loop`（0x03）、`if`（0x04）、`else`（0x05）、`br`（0x0C）、`br_if`（0x0D）、`br_table`（0x0E）、`return`（0x0F） |
| 有界循环形状 | i32/i64 递减与 i32/i64 递增四种；空循环块类型，`C ≥ 1`，循环体内不得含直接或间接调用 |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `dfecda1307e7b1d9301b18ceb2c6c45a0c0d650acd9d19e846aedc44734239aa`（125 个文件，按第 5 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c9_test.txt`（门禁输出）、`docs/evidence/gc_phase_c9_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c9_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C9 相对 C8 新增 `script/gc_phase_c9_test.py` 与 `script/gc_phase_c9_baseline_test.py`，改动 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`docs/schema/gc-run-report-v2.schema.json`、`script/check.sh` 与 CLI 帮助文本；`script/schema_check.py` 与 `docs/vectors/gc/*` 不变。因此文件数从 123 变为 125，摘要整体变化。复算方式与 C2–C8 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C9 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、篡改片段金额、篡改表/元素段 passthrough、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C4–C8 契约不回归 | C8 契约 153/153、C7 契约 106/106、C6 契约 162/162、C5 契约 134/134、C4 契约 106/106 项通过；直线、直接调用图、分支、有界循环与零上界的既有观测不变 | 满足 |
| 纯直接调用图保持精确 | 不含 `call_indirect` 的调用图仍报告 `bound_kind=reachable-call-cost`，完成扣费必须等于 `expected_charge`；C5/C6 的共享被调函数体与分支加直接调用夹具通过 | 满足 |
| 双目标表 | 表 0 有 min 2、元素段目标为函数 1 与 2；根体 `i32.const 0; call_indirect type 0 table 0` 报告 `shape=call-graph`、`shape_reason=acyclic-calls`、站点 3、静态合计 6、可达 `3/3/2/1`、`expected_charge=6`、`bound_kind=reachable-call-upper-bound`、`bound=6`；完成调用扣费 2，低于上界判 `passed` | 满足 |
| 第二个表项 | 同一模块把索引改为 1 后完成扣费 4，上界仍为 6；运行期索引只影响实际扣费，不改变目标集合 | 满足 |
| 分支目标 | 目标体含 `if`/`else` 且仅 then 臂有站点时报告 `shape=branch-graph`、`shape_reason=acyclic-branches`、`bound_kind=branch-upper-bound`、`bound=6`、调用边 2；完成调用扣费 2 | 满足 |
| 双调用站点 | 同一函数体有两个 `call_indirect` 站点时每个站点各连一套目标边，`call_edge_count=4`、`max_body_executions=2`、`bound=12`；完成调用扣费 6 | 满足 |
| 被动元素段不声明上界 | 仅被动段时表无静态目标，报告 `shape=control-flow`、`shape_reason=indirect-call`、`bound_kind=none`、`bound=0`、可达计数 0；两侧都在 `call_indirect` 空表项上 Trap，状态 `passed`，扣费 0 | 满足 |
| 表写入不声明上界 | 任一函数体含 `table.grow` 即关闭枚举；报告 `shape=control-flow`、`shape_reason=indirect-call`、`bound_kind=none`；完成调用扣费 2 | 满足 |
| 循环内间接调用不声明上界 | 规范递减循环体含 `call_indirect` 时报告 `shape=control-flow`、`shape_reason=loop-cycle`、`bound_kind=none`、可达计数 0；完成调用扣费为循环体站点与目标共 12 | 满足 |
| 导入目标按 import-call 拒绝 | 元素段含导入函数时，可枚举目标集被识别但可达体按 `import-call` 拒绝；报告 `shape=control-flow`、`shape_reason=import-call`、`bound_kind=none`；导入无法解析，状态 `not-executed`，退出码 3 | 满足 |
| 单元测试拒绝形态 | 被动段、导入表、导入目标、表写入、导出表、start 节、循环内间接调用、间接环均报告无上界；可枚举双目标报告上界 6，扣费 2/8 分别通过/失败 | 满足 |
| 预算与上界的关系 | 双目标模块 `--fuel 1` 低于 `expected_charge=6` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | `--engine both` 同时产出 v8 与 wasm5；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段；`bound_kind` 增加 `reachable-call-upper-bound`，`call-graph` 的约束改为 `reachable-call-cost`/`reachable-call-upper-bound` 二选一，新增反向绑定；C9 契约测试 `script/gc_phase_c9_test.py` 115/115 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 8 个夹具的原模块与插桩模块共 16 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 真实 MoonBit `wasm-gc` 产物 | `examples/moonbit_gc/probe.wasm` 含 `struct`/`array` 构造，按 `LF-E002` 被 `gc-restricted-1` 拒绝；C9 差分只覆盖四指令 Profile 内的夹具，真实产物覆盖仍记为阻塞项 | 阻塞 |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C8 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c9_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 5 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 目标枚举 | `src/gcprofile/gcrun.mbt` | `gc_run_indirect_targets` 只读扫描 `scan_table_decls`、`scan_segment_counts`、`scan_element_decls` 与 `scan_ref_func_scope`，要求单一本地 funcref 表、无初始化表达式、未导出、全部活动索引式段指向表 0、无 start 节，并在任一函数体中拒绝六种表写入/元素段操作；不满足返回 `None`，调用方保持 `indirect-call` |
| 调用边 | `src/gcprofile/gcrun.mbt` | 每个表索引为 0 的 0x11 站点按元素段全部函数索引加入调用边；导入目标置 `import-call`，越界目标按 `unsupported` 拒绝；`enumerated_body` 记录实际使用枚举的站点所在函数体；0x13–0x15 仍置 `indirect-call` |
| 上界与评估 | `src/gcprofile/gcrun.mbt` | 调用图路径若任一可达函数体使用枚举，`bound_kind=reachable-call-upper-bound`，否则保持 `reachable-call-cost`；`gc_run_upper_bound` 纳入新取值，`gc_run_exact_bound` 不纳入；完成扣费低于上界判 `passed`，高于上界判 `failed` 并注明 “call upper bound”；Trap 扣费同样不得高于上界 |
| 循环与形状 | `src/gcprofile/gcrun.mbt` | 规范递减/递增循环体扫描新增 0x11–0x15 拒绝；循环、分支与调用边共同分派到 `call-graph`/`branch-graph`，含可枚举间接目标的分支图沿用 `branch-upper-bound` |
| CLI | `cmd/liwenfuel/gc_run.mbt`、`main.mbt` | 命令与参数不变：`gc-run original metered --export NAME [--fuel N] [--arg V]… [--engine v8\|wasm5\|both] [--json] [-o FILE]`；帮助文本说明可枚举间接调用上界；退出码 0 通过或预期差异、1 差分失败、2 输入或用法错误、3 引擎没有执行 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 32 个字段不变；`bound_kind` 枚举增加 `reachable-call-upper-bound`；`shape=call-graph` 绑定两种 `bound_kind`，新增 `bound_kind=reachable-call-upper-bound` 反向绑定 `shape=call-graph` 且 `bound≥2` |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 11 项：双目标调用图、低于/高于上界的评估、间接环、被动段、导入表、导入目标、表写入、循环内间接调用、start 节、导出表；`src/gcprofile` 共 349 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c9_test.py`、`script/gc_phase_c9_baseline_test.py` | 前者复放 8 个夹具的插桩、双引擎差分、目标枚举与拒绝形态、预算差异、确定性、`-o` 与负例（含元素段 passthrough 篡改）；后者复算基线身份并重放双目标、第二目标、分支目标、双站点、被动段、表写入、循环与导入目标夹具 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c9_test`，输出写入 `docs/evidence/gc_phase_c9_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C9 只证明：在 `gc-restricted-1` 的四条转换指令夹具上，当 `call_indirect` 的目标只能来自单一未导出 funcref 表的活动索引式元素段时，把全部元素目标加入无环调用图并按执行次数加权得到的值可以作为完成扣费的上界；每个调用站点在运行期只命中一个目标，因此它是保守上界，不是精确调用成本。表未导出排除宿主取表后插入元素的通道；无 start 节与无表写入排除实例化前后改写表内容的通道；导入目标与不可枚举形态继续 fail-closed。C9 不按 `call_indirect` 的类型索引过滤目标，不覆盖表达式/被动/声明元素段、导入表、导出表、表初始化表达式、表写入、`return_call_indirect`、`call_ref`/`return_call_ref`、变量边界循环、调用环、导入直接调用或真实 MoonBit `wasm-gc` 产物，也不签发收据。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 表达式与被动元素段 | flags 4–7 的 `ref.func`/`ref.null` 混合目标集合、被动段经 `table.init` 写入 | 能按声明类型与空值项枚举目标，或明确保持 `indirect-call`，并与对应夹具对照 |
| 可变边界循环 | 上界来自参数或局部、非单位步长、多个互斥回边或循环内调用 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle`，并与对应夹具对照 |
| 尾/引用调用 | `return_call_indirect`、`call_ref` 与 `return_call_ref` 的目标集合 | 目标可枚举或有成本身份，否则保持 `indirect-call` |
| 调用环 | 递归函数的终止度量或明确不声明 | 有终止证明或继续无上界，并与递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C9 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 复现

```sh
export MOON_HOME="$PWD/temp/gate_moon"
export LIWENFUEL_WASM5="$HOME/.moon/bin/wasm5"
export WASM_TOOLS="$(command -v wasm-tools)"

moon test --target native src/wasm
moon test --target native src/gcprofile
python3 script/gc_phase_c9_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c9_baseline_test.py
python3 script/gc_phase_c8_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c7_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c6_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c5_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c4_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c9_test.py` 与 `gc_phase_c9_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。

## 6 冻结的失效条件

以下任一变化使 `gc-phase-c9-baseline-1` 失效，需要发布新的基线编号并重跑第 5 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C9 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 双目标、第二目标、分支目标、双站点、被动段、表写入、循环或导入目标夹具的原模块/插桩模块摘要，或差分观测（形状、原因、可达计数、上界种类、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。

## 7 与 C8 基线的关系

`gc-phase-c8-baseline-1` 冻结的是四种常量迭代循环的 `bounded-loop`、123 个源文件与源码摘要 `5b8afa60…`。C9 扩展了 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`docs/schema/gc-run-report-v2.schema.json`、`script/check.sh` 与 CLI 帮助文本，新增 C9 契约与基线脚本，因此 C8 的源码摘要不再对应当前树；C8 文档与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c9_baseline.txt` 为准。

C9 不重跑 Phase B 的 3438 个变异体，也不声称间接目标枚举改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。
