# Wasm-GC Phase C C11 尾调用与循环内间接调用基线

本文件冻结 `gc-phase-c11-baseline-1`：在 C9 的可枚举间接调用目标与 C10 的循环边权重之上，把尾调用纳入调用图，并允许目标可静态枚举的 `call_indirect` 出现在规范循环内。`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状；具体规则如下：

- 直接 `return_call`（0x12）与 `call`（0x10）一样加入一条直接调用边；目标为导入函数时按 `import-call` 拒绝，目标构成调用环时按 `call-cycle` 拒绝；
- `return_call_indirect`（0x13）在 C9 的枚举条件成立时与 `call_indirect` 一样，按元素段中的全部目标加入调用边，报告 `reachable-call-upper-bound`；
- `call_ref`（0x14）与 `return_call_ref`（0x15）保持 `indirect-call`；
- 目标可枚举的 `call_indirect`（0x11）位于规范递减/递增循环内时不再按 `loop-cycle` 拒绝：每个目标各得一条边，边权重等于外侧各层循环迭代次数的乘积；目标不可枚举（被动/声明/表达式元素段、表导出、表写入或导入目标）时仍为 `indirect-call`；
- `return_call_indirect` 位于规范循环内时仍为 `loop-cycle`；`return_call` 位于规范循环内时按外侧迭代次数加权，由于它在第一次迭代后离开函数，完成扣费通常低于加权上界，这是保守上界而不是精确次数。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）的两个引擎都能执行尾调用夹具。C11 契约因此在 V8 与 wasm5 上同时运行直接尾调用、循环内尾调用、可枚举 `return_call_indirect` 与循环内 `return_call_indirect`，只用运行期观测对照静态上界；这不改变引擎版本参与 `run_sha256` 的既有规则。

运行报告沿用 `gc-run-report-v2`，C11 不新增字段或枚举；C11 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c10-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C11 冻结时的测量，自 2026-12-07 起取代 `gc-phase-c10-baseline-1`，并由同日冻结的 `gc-phase-c12-baseline-1` 取代。C9/C10 的可枚举间接调用、`reachable-call-upper-bound`、非单位步长与直接调用边权重保持不变；C9 与 C10 的源码摘要不再表示当前行为，C10 文档与证据保留为历史测量。C11 的源码摘要也不再对应当前树，本文件与 C11 证据保留为历史测量。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c11-baseline-1` |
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
| 有界循环形状 | 与 C10 相同：i32/i64 递减与 i32/i64 递增四种；空循环块类型，`C ≥ 1`，递减要求 `S ≥ 1` 且 `C % S == 0`，递增要求初值 0、`S ≥ 1` 且无符号比较；`L` 为对应宽度的整数局部，初始化紧邻循环之前，循环体末尾是该回边的唯一分支，循环体内不再写 `L` |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `8030d03751d4d462aae937e5d256785afde0f9ebc3a207d9720c6fd551c0d9ac`（129 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c11_test.txt`（门禁输出）、`docs/evidence/gc_phase_c11_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c11_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C11 相对 C10 新增 `script/gc_phase_c11_test.py` 与 `script/gc_phase_c11_baseline_test.py`，改动 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`cmd/liwenfuel/gc_run.mbt`、`script/gc_phase_c9_test.py`、`script/gc_phase_c10_test.py` 与 `script/check.sh`；Schema 文件与 `script/schema_check.py` 不变。文件数从 127 变为 129，摘要整体变化。复算方式与 C2–C10 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

C9 契约第 7 段（循环内可枚举 `call_indirect`）与 C10 契约第 9 段（循环内可枚举间接调用）已从历史上的 `control-flow`/`loop-cycle` 断言更新为 C11 的 `branch-graph`/`bounded-loop` 加权断言，因为门禁让每一阶段的契约在当前 CLI 上复放。C9 契约因此从 115 项变为 118 项，C10 契约从 163 项变为 168 项；C9/C10 的冻结证据与基线脚本仍保留历史测量，只在各自源码提交上可复放。

## 2 C11 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、篡改片段金额、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C8–C10 契约不回归 | C10 契约 168/168、C9 契约 118/118、C8 契约 153/153、C7 契约 106/106、C6 契约 162/162、C5 契约 134/134、C4 契约 106/106 项通过；C10 的步长二递减仍报告 `bounded-loop`、上界 6、扣费 6 | 满足 |
| 循环内可枚举间接调用按迭代加权 | 两次迭代、单目标的 `call_indirect` 夹具报告 `shape=branch-graph`、`shape_reason=bounded-loop`、`site_count=4`、`static_cost_total=8`、`expected_charge=16`、`bound=16`、可达函数体 3、可达站点 4、调用边 2、`max_body_executions=2`；索引 0 的执行扣费 8 | 满足 |
| 同一上界覆盖第二个目标 | 同一循环把索引改为 1 时静态值与上界不变，完成扣费 12（根体站点 4 加双站点目标体 8） | 满足 |
| 每次迭代两个间接站点 | 两次迭代、两个 `call_indirect` 站点的夹具报告调用边 4、`max_body_executions=4`、`expected_charge=28`、`bound=28`；完成扣费 16 | 满足 |
| 不可枚举目标保持拒绝 | 被动元素段的循环内 `call_indirect` 报告 `control-flow`、`indirect-call`、`bound_kind=none`、可达函数体 0；执行时空函数 Trap，扣费 2，状态 `passed` | 满足 |
| 直接尾调用加入调用图 | `return_call` 夹具报告 `shape=call-graph`、`shape_reason=acyclic-calls`、`static_cost_total=4`、`expected_charge=4`、`bound_kind=reachable-call-cost`、`bound=4`、可达函数体 2、调用边 1；V8 完成执行并扣费 4，返回 1 | 满足 |
| 循环内直接尾调用加权 | 两次迭代循环内的 `return_call` 报告 `shape=branch-graph`、`shape_reason=bounded-loop`、`expected_charge=8`、`bound=8`、`max_body_executions=2`；实际在第一次迭代后离开，扣费 4，未超过上界 | 满足 |
| 可枚举 `return_call_indirect` | 双目标夹具报告 `shape=call-graph`、`shape_reason=acyclic-calls`、`static_cost_total=6`、`expected_charge=6`、`bound_kind=reachable-call-upper-bound`、`bound=6`、调用边 2；索引 0 的执行扣费 2 | 满足 |
| 循环内 `return_call_indirect` 保持无上界 | 报告 `shape=control-flow`、`shape_reason=loop-cycle`、`bound_kind=none`、可达函数体 0；执行在第一次迭代后离开，扣费 4，状态 `passed` | 满足 |
| 导入尾目标在执行前拒绝 | `return_call` 指向导入函数时报告 `shape=control-flow`、`shape_reason=import-call`、`bound_kind=none`、`status=not-executed`，退出码 3 | 满足 |
| 预算与加权上界的关系 | 循环间接调用夹具 `--fuel 1` 低于 `expected_charge=16` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 循环间接调用与直接尾调用夹具 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C11 不改变 Schema；C11 契约测试 `script/gc_phase_c11_test.py` 195/195 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 10 个夹具的原模块与插桩模块共 20 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用保持无上界 | `call_ref` 与 `return_call_ref` 在单测中报告 `control-flow`/`indirect-call`；`gc-restricted-1` 对具体类型引用的 `ref.null` 与引用局部按 `LF-E002` 拒绝，因此该两项没有 CLI 运行期夹具 | 满足（形状）/ 阻塞（运行期） |
| 真实 MoonBit `wasm-gc` 产物 | `examples/moonbit_gc/probe.wasm` 含 `struct`/`array` 构造，按 `LF-E002` 被 `gc-restricted-1` 拒绝；C11 差分只覆盖四指令 Profile 内的夹具，真实产物覆盖仍记为阻塞项 | 阻塞 |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C10 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c11_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 递归扫描 | `src/gcprofile/gcrun.mbt` | `gc_run_shape` 对 0x12 单独记一条直接边，目标为导入函数时置 `import_call`，否则加入 `edges`、调用点与权重 1；0x11/0x13 在枚举成立时对每个目标各连一条边，目标越界仍按内部错误拒绝；0x14/0x15 与不可枚举的 0x11/0x13 仍置 `indirect_body` |
| 循环扫描 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_trip` 的循环体扫描允许 0x12 与可枚举 0x11；其他间接、尾、函数引用操作码、多个回边、非常量计数、不整除或零步长仍调用 `gc_run_loop_unbounded`，保持 `loop-cycle` |
| 边权重 | `src/gcprofile/gcrun.mbt` | `gc_run_apply_edge_weights` 按调用点外侧各层有界循环的迭代次数相乘写入每条边；`allow_indirect` 仅在 C9 枚举成立时为真，使循环内的可枚举 0x11 与直接 0x12 获得与实际选中的目标边；`gc_run_call_counts` 按 `counts[node] × weight` 累加目标体执行次数 |
| 形状与报告 | `src/gcprofile/gcrun.mbt` | `call-graph`、`branch-graph`、`bound_kind` 与既有 32 个字段保持不变；循环内可枚举间接调用使 `bounded-loop` 与 `branch-upper-bound` 成立；`return_call_indirect` 在循环内仍使形状退回 `control-flow`/`loop-cycle` |
| CLI | `cmd/liwenfuel/gc_run.mbt`、`main.mbt` | 命令与参数不变；帮助文本说明直接 `return_call`、可枚举 `return_call_indirect` 与循环内可枚举间接调用的边权重，以及 `call_ref`/`return_call_ref` 的无上界边界 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | C11 新增 9 项并改写 2 项：循环内可枚举间接调用（两次与三次迭代）、直接尾调用、循环内尾调用、可枚举 `return_call_indirect`、被动 `return_call_indirect`、`call_ref`、`return_call` 环、导入尾目标、被动循环内间接调用与循环内 `return_call_indirect` 拒绝；`src/gcprofile` 共 367 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c11_test.py`、`script/gc_phase_c11_baseline_test.py` | 前者复放 10 个夹具的插桩、双引擎差分、循环内间接调用的两个索引/双站点/被动段、直接尾调用/循环内尾调用/可枚举 `return_call_indirect`/循环内 `return_call_indirect`/导入尾目标、预算差异与负例；后者复算基线身份并重放全部 10 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c11_test`，输出写入 `docs/evidence/gc_phase_c11_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C11 只证明：在 `gc-restricted-1` 的四条转换指令夹具上，直接 `return_call` 可以作为调用边、可枚举 `return_call_indirect` 可以按全部目标计入调用图，目标可枚举的 `call_indirect` 可以位于规范循环内并按迭代次数加权，且这些值构成完成扣费的上界；尾调用在循环内提前退出时，完成扣费低于加权上界不构成差分失败。C11 不覆盖：

- `call_ref`/`return_call_ref` 的运行期目标与成本：`gc-restricted-1` 当前按 `LF-E002` 拒绝具体类型引用与引用局部，CLI 无法构造可执行夹具，只在形状层保持 `indirect-call`；
- 调用环与递归尾调用的终止度量：`return_call` 环保持 `call-cycle`，冻结契约不执行会无限运行的循环；
- 上界来自参数或局部、不整除、零步长、多个互斥回边的循环，以及循环内 `return_call_indirect`；
- 导入调用、真实 MoonBit `wasm-gc` 产物与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 可变边界循环 | 上界来自参数或局部、非单位步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle`，并与对应夹具对照 |
| 函数引用调用 | `call_ref`、`return_call_ref` 的可枚举或成本身份目标 | Profile 放行具体引用类型且目标可枚举，或明确保持 `indirect-call` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 循环内 `return_call_indirect` | 可枚举目标的尾间接调用位于规范循环内 | 证明每次迭代至多选中一个目标，给出加权上界或明确保持 `loop-cycle` |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C11 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C10 基线的关系

`gc-phase-c10-baseline-1` 冻结的是非单位常量步长、循环内直接调用边权重、127 个源文件与源码摘要 `2e2dd2c6…`。C11 扩展了 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、CLI 帮助文本、C9/C10 契约中的循环内间接调用段落与 `script/check.sh`，新增 C11 契约与基线脚本，因此 C10 的源码摘要不再对应当前树；C10 文档、契约历史断言与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c11_baseline.txt` 为准。

C9 的可枚举目标、`reachable-call-upper-bound` 与 C10 的非单位步长、直接调用边权重保持不变。C11 不重跑 Phase B 的 3438 个变异体，也不声称尾调用扩展改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

## 6 复现

```sh
export MOON_HOME="$PWD/temp/gate_moon"
export LIWENFUEL_WASM5="$HOME/.moon/bin/wasm5"
export WASM_TOOLS="$(command -v wasm-tools)"

moon test --target native src/wasm
moon test --target native src/gcprofile
python3 script/gc_phase_c11_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c11_baseline_test.py
python3 script/gc_phase_c10_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c9_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c8_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c11_test.py` 与 `gc_phase_c11_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c11-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C11 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 循环内间接调用（首目标、第二目标、双站点、被动段）、直接尾调用、循环内尾调用、可枚举 `return_call_indirect`、循环内 `return_call_indirect` 或导入尾目标夹具的原模块/插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
