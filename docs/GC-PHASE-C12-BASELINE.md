# Wasm-GC Phase C C12 参数上界循环基线

本文件冻结 `gc-phase-c12-baseline-1`：在 C10 的规范循环族与 C11 的尾调用/循环内可枚举间接调用之上，允许导出函数的 i32 参数充当规范 i32 递减循环的迭代初值或 i32 递增循环的上界。参数值来自该次 `gc-run` 的 `--arg`，因此上界只对这次调用成立，而不是函数的普遍属性。`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状；具体规则如下：

- 递减循环的 `i32.const C; local.set L` 初始化可以写成 `local.get P; local.set L`，其中 P 是导出函数的 i32 参数；递增循环的 `i32.const C` 上界可以写成 `local.get P`；
- P 必须在该次调用的 `--arg` 中提供严格十进制值，取值范围 1..2147483647；缺失、非十进制、零、负数或超出 i32 正范围的实参都不声明上界；
- P 在函数体内不得被 `local.set` 或 `local.tee` 写入，且递减循环的 P 不得同时是计数器 L；任一条件不成立都回到 `control-flow`/`loop-cycle`；
- 递增循环仍要求初值 0、单位或非单位常量步长 `S ≥ 1`、`lt_u` 比较和 `ceil(P/S)` 次迭代；递减循环仍要求 `S ≥ 1` 且 `P % S == 0`，迭代次数为 `P/S`；
- 只有导出函数自己的函数体有已知参数值；被调函数体的循环仍按 `loop-cycle` 拒绝。i64 参数、参数被写入、非整除递减与实际执行会不终止的循环都不声明上界；
- 上界仍是 `branch-upper-bound`，`expected_charge` 等于该次调用的上界；报告已在既有 `arguments` 字段记录实参，Schema 不新增字段或枚举。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）都能执行参数上界夹具。C12 契约在 V8 上核对扣费等于上界，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。

C12 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c11-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C12 冻结时的测量，自 2026-12-07 起取代 `gc-phase-c11-baseline-1`，并由同日冻结的 `gc-phase-c13-baseline-1` 取代。C9–C11 的可枚举间接调用、尾调用与循环内边权重保持不变；C9–C11 的源码摘要不再表示当前行为，C11 文档与证据保留为历史测量。C12 的源码摘要也不再对应当前树，本文件与 C12 证据保留为历史测量。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c12-baseline-1` |
| 冻结日期 | 2026-12-07 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 形状原因 | `straight-line`、`acyclic-calls`、`acyclic-branches`、`bounded-loop`、`control-opcode`、`loop-cycle`、`indirect-call`、`call-cycle`、`import-call`、`imported-export` |
| 有界循环形状 | C10 的四种规范形状；其中 i32 递减初值与 i32 递增上界还可取自导出函数的未写入 i32 参数，实参必须是 1..2^31-1 的严格十进制值；i64 形状仍只接受常量 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `bca0ff65d7407f9e10a00a1acdd798a8781b41f05d412ce77a26b891e63462d1`（131 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c12_test.txt`（门禁输出）、`docs/evidence/gc_phase_c12_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c12_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C12 相对 C11 新增 `script/gc_phase_c12_test.py` 与 `script/gc_phase_c12_baseline_test.py`，改动 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`cmd/liwenfuel/gc_run.mbt`、`src/gcprofile/pkg.generated.mbti` 与 `script/check.sh`；Schema 文件与 `script/schema_check.py` 不变。文件数从 129 变为 131，摘要整体变化。复算方式与 C2–C11 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C12 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C8–C11 契约不回归 | C11 契约 195/195、C10 契约 168/168、C9 契约 118/118、C8 契约 153/153、C7 契约 106/106、C6 契约 162/162、C5 契约 134/134、C4 契约 106/106 项通过 | 满足 |
| 参数递减初值 | `local.get P; local.set L`、步长 2、`--arg 6` 的夹具报告 `shape=branch-graph`、`shape_reason=bounded-loop`、`static_cost_total=2`、`expected_charge=6`、`bound=6`、`bound_kind=branch-upper-bound`、可达函数体 1、调用边 0、`max_body_executions=1`、`status=passed`；V8 完成扣费 6 | 满足 |
| 参数递增上界 | `local.get P` 作为 `lt_u` 上界、步长 2、`--arg 5` 的夹具报告同一形状与上界 6，完成扣费 6 | 满足 |
| 一次迭代边界 | 同一参数递减夹具、步长 1、`--arg 1` 报告上界 2、`expected_charge=2`，完成扣费 2 | 满足 |
| 被写入的参数保持无上界 | 函数体先 `local.set P` 再进入循环、`--arg 6` 的夹具报告 `shape=control-flow`、`shape_reason=loop-cycle`、`bound_kind=none`、可达函数体 0；实际循环 7 次，完成扣费 14，`status=passed` | 满足 |
| 无实参、非整除、i64 参数与零值保持无上界 | 四类夹具只在 `src/gcprofile` 单测中断言 `control-flow`/`loop-cycle`；这些原模块的未插桩执行会不终止，因此冻结契约不通过 `gc-run` 执行它们 | 满足（形状）/ 不作为运行期夹具 |
| C11 回归 | 两次迭代、单目标 `call_indirect` 的夹具报告 `branch-graph`/`bounded-loop`、`site_count=4`、`static_cost_total=8`、`expected_charge=16`、`bound=16`、调用边 2、`max_body_executions=2`；索引 0 完成扣费 8 | 满足 |
| 预算与参数上界的关系 | 参数递减夹具 `--arg 6 --fuel 1` 低于静态成本 2 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 参数递减夹具 `--arg 6 --engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告并保留 `arguments=["6"]` | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C12 不改变 Schema；C12 契约测试 `script/gc_phase_c12_test.py` 109/109 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 5 个夹具的原模块与插桩模块共 10 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C11 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c12_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 参数采集 | `src/gcprofile/gcrun.mbt` | `gc_run_param_kinds` 按函数类型记录参数种类；`gc_run_known_params` 只把 i32 参数位置上的严格十进制 `--arg` 值（1..2^31-1）记为已知，其他位置为 -1 |
| 循环识别 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_trip` 的递减初始化新增 `local.get P` 分支；i32 递增上界新增 `local.get P` 分支；两条路径都要求 P 是已知 i32 参数、函数体内没有 `local.set`/`local.tee` 写 P，递减还要求 P 不是计数器；一旦不满足即调用 `gc_run_loop_unbounded` 保持 `loop-cycle` |
| 参数传递 | `src/gcprofile/gcrun.mbt` | `gc_run_shape_with_args` 计算根函数体的已知参数数组，其他函数体为空数组；`gc_run_branch_layout`、`gc_run_body_max` 与 `gc_run_apply_edge_weights` 逐函数体接收参数数组，被调函数体的循环不获得根调用的实参 |
| CLI | `cmd/liwenfuel/gc_run.mbt`、`main.mbt` | `gc-run` 把既有 `opts.args` 传给 `gc_run_shape_with_args`；帮助文本说明参数上界与 `--arg` 的绑定关系；命令与参数不变 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举；`arguments` 已有字段承载这次调用的实参 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | C12 新增 8 项：参数递减、无实参、参数被写入、非整除参数、参数递增上界、递增上界被写入、i64 参数与零实参；`src/gcprofile` 共 375 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c12_test.py`、`script/gc_phase_c12_baseline_test.py` | 前者复放 5 个夹具的插桩、参数递减/递增/一次迭代/被写入参数、C11 回归、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 5 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c12_test`，输出写入 `docs/evidence/gc_phase_c12_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C12 只证明：在 `gc-restricted-1` 的四条转换指令夹具上，导出函数自身未写入的 i32 参数可以充当规范 i32 循环的迭代初值或递增上界，且在该次 `--arg` 调用下构成完成扣费的上界。C12 不覆盖：

- 被调函数体的参数上界：只有根导出函数体获得该次调用的实参，`call`/`return_call`/间接调用进入的函数体没有已知参数，其中的循环保持 `loop-cycle`；
- i64 参数与非常量步长之外的参数组合：i64 形状仍只接受常量，参数不得被写入，递减要求整除；
- 非严格十进制实参：`Number` 可接受十六进制、指数或前后空白，但分析只接受严格十进制，因此这些形式保守地保持无上界，不会得到错误上界；
- 多个互斥回边、参数同时作为多个循环的计数、循环内 `return_call_indirect`、不可枚举间接调用与调用环；
- `call_ref`/`return_call_ref` 的运行期目标与真实 MoonBit `wasm-gc` 产物覆盖，仍受 `LF-E002` 或运行期阻塞；
- 导入调用、收据签发与成本校准。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 被调函数参数上界 | 调用点把常量或已知实参传入被调函数体 | 有调用点实参映射与调用图无环证明，或明确保持 `loop-cycle` |
| 参数局部化 | 参数复制到局部后被写入、或多条互斥路径写参数 | 有局部数据流证明与每轮成本，或明确保持 `loop-cycle` |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 函数引用调用 | `call_ref`、`return_call_ref` 的可枚举或成本身份目标 | Profile 放行具体引用类型且目标可枚举，或明确保持 `indirect-call` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 循环内 `return_call_indirect` | 可枚举目标的尾间接调用位于规范循环内 | 证明每次迭代至多选中一个目标，给出加权上界或明确保持 `loop-cycle` |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C12 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C11 基线的关系

`gc-phase-c11-baseline-1` 冻结的是尾调用边、可枚举 `return_call_indirect`、循环内可枚举 `call_indirect` 的迭代权重、129 个源文件与源码摘要 `8030d037…`。C12 扩展了 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、CLI 帮助文本与 `script/check.sh`，新增 C12 契约与基线脚本，因此 C11 的源码摘要不再对应当前树；C11 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c12_baseline.txt` 为准。

C9–C11 的可枚举目标、`reachable-call-upper-bound`、非单位步长、直接调用边权重与尾调用规则保持不变。C12 不重跑 Phase B 的 3438 个变异体，也不声称参数上界改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

## 6 复现

```sh
export MOON_HOME="$PWD/temp/gate_moon"
export LIWENFUEL_WASM5="$HOME/.moon/bin/wasm5"
export WASM_TOOLS="$(command -v wasm-tools)"

moon test --target native src/wasm
moon test --target native src/gcprofile
moon test --target wasm src/gcprofile
moon test --target wasm-gc src/gcprofile
moon test --target js src/gcprofile
python3 script/gc_phase_c12_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c12_baseline_test.py
python3 script/gc_phase_c11_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c10_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c9_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c12_test.py` 与 `gc_phase_c12_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C12 契约的四类负例（无实参、非整除、i64 参数、零值）只在 `src/gcprofile` 单测中运行，因为其原模块的未插桩执行会不终止，不能交给 `gc-run`。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c12-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C12 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 参数递减（实参 6/步长 2、实参 1/步长 1）、参数递增（实参 5/步长 2）、被写入参数或 C11 回归夹具的原模块/插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
