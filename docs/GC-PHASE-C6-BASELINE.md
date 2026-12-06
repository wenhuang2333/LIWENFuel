# Wasm-GC Phase C C6 结构化分支上界基线

本文件冻结 `gc-phase-c6-baseline-1`：在 C5 的无环直接调用图之上，把上界扩展到无回边的结构化分支。`gc-run` 现在区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状：无控制流操作码的模块沿用 `static-cost-total`；可达函数体只含直线代码与直接 `call`、调用图无环且不调用导入函数时，按路径计数加权求和得到 `reachable-call-cost`；可达函数体还可包含不构成回边的 `block`/`loop`/`if`/`else`/`br`/`br_if`/`br_table`/`return` 时，每个函数体取最大分支路径成本，再按直接调用边加权，得到 `branch-upper-bound`；指向 `loop` 的回边、间接/尾/函数引用调用、调用环、导入调用、暂不分析的控制操作码与导入导出仍不声明上界。运行报告沿用 `gc-run-report-v2`，只扩展形状、原因与上界类别枚举。C6 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c5-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C6 冻结时的测量，自 2026-12-06 起由 `gc-phase-c7-baseline-1` 取代：`branch-graph` 增加 `bounded-loop` 原因，规范递减循环从 `control-flow` 的 `loop-cycle` 移入 `branch-upper-bound` 并按迭代次数相乘，C6 的源码摘要与回边判定不再表示当前行为。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c6-baseline-1` |
| 冻结日期 | 2026-12-06 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 形状原因 | `straight-line`、`acyclic-calls`、`acyclic-branches`、`control-opcode`、`loop-cycle`、`indirect-call`、`call-cycle`、`import-call`、`imported-export` |
| 分支操作码 | `block`（0x02）、`loop`（0x03）、`if`（0x04）、`else`（0x05）、`br`（0x0C）、`br_if`（0x0D）、`br_table`（0x0E）、`return`（0x0F） |
| 无上界调用操作码 | 间接/尾/函数引用调用 0x11–0x15 记为 `indirect-call`；0xD5/0xD6 记为 `control-opcode` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `f9b63d1a5b4090124719ece547babf2bc2b071c5852cac9b4a1131a8d00ca357`（119 个文件，按第 5 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c6_test.txt`、`docs/evidence/gc_phase_c6_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c6_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C6 相对 C5 增加两个脚本文件，并改动 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`docs/schema/gc-run-report-v2.schema.json`、`script/schema_check.py`、`script/check.sh` 与 C4/C5 契约测试，因此文件数从 117 变为 119，摘要整体变化。复算方式与 C2–C5 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C6 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、篡改片段金额、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| 直线型形状不变 | 单站点夹具报告 `shape=flat`、`shape_reason=straight-line`、可达 `1/1/0/1`、`static_cost_total=2`、`expected_charge=2`、`bound_kind=static-cost-total`、`bound=2`；完成调用扣费 2 | 满足 |
| 无环调用图形状不变 | 双函数体夹具报告 `shape=call-graph`、`shape_reason=acyclic-calls`、可达 `2/2/1/1`、`expected_charge=4`、`bound_kind=reachable-call-cost`、`bound=4`；完成调用扣费 4 | 满足 |
| 单臂 `if` 的上界 | 含一个 `if` 与一个站点、另一臂为空的夹具报告 `shape=branch-graph`、`shape_reason=acyclic-branches`、可达 `1/1/0/1`、`static_cost_total=2`、`expected_charge=2`、`bound_kind=branch-upper-bound`、`bound=2`；完成调用扣费 2 | 满足 |
| 双臂 `if/else` 取较重分支 | 两臂各一个站点、静态合计 4 的夹具报告 `shape=branch-graph`、可达 `1/2/0/1`、`static_cost_total=4`、`expected_charge=2`、`bound=2`；完成调用扣费 2。静态总额不参与上界，`if` 两支取较大者 | 满足 |
| `block` 与单次 `loop` | `block` 夹具与不含回边的 `loop` 夹具都报告 `shape=branch-graph`、`shape_reason=acyclic-branches`、`bound_kind=branch-upper-bound`、`bound=2`；完成调用扣费 2 | 满足 |
| 回边不声明上界 | 迭代一次即终止的 `br_if` 回边夹具报告 `shape=control-flow`、`shape_reason=loop-cycle`、`bound_kind=none`、`bound=0`、可达计数为 0；`static.bound` 列入 `incomparable`；完成调用扣费 2，状态 `passed` | 满足 |
| 间接调用不声明上界 | 含 `call_indirect` 的模块在单元测试中报告 `shape=control-flow`、`shape_reason=indirect-call`、`bound_kind=none`；夹具不执行，只固定形状分类 | 满足 |
| 分支加直接调用的加权 | 导出体的分支内调用第二个函数体、两体各一个站点的夹具报告 `shape=branch-graph`、可达 `2/2/1/1`、`expected_charge=4`、`bound_kind=branch-upper-bound`、`bound=4`；完成调用扣费 4 | 满足 |
| 上界不是等式 | 单元测试中完成扣费高于分支上界判 `failed`，差异文本包含 “branch upper bound”；完成扣费低于上界判 `passed` 且无差异。预算低于 `expected_charge` 时为 `expected-difference`；预算覆盖上界却耗尽时判 `failed` | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段，接受 `branch-graph`/`acyclic-branches`/`branch-upper-bound`，并约束分支报告至少一个可达函数体与站点、上界非负；C6 契约测试 `script/gc_phase_c6_test.py` 162/162 项通过，C5 契约测试 134/134 项、C4 契约测试 106/106 项通过；`script/schema_check.py` 85 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 9 个夹具的原模块与插桩模块共 18 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 真实 MoonBit `wasm-gc` 产物 | `examples/moonbit_gc/probe.wasm` 含 `struct`/`array` 构造，按 `LF-E002` 被 `gc-restricted-1` 拒绝；C6 差分只覆盖四指令 Profile 内的夹具，真实产物覆盖仍记为阻塞项 | 阻塞 |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C5 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 退出 0；证据清单 source 为当次源码提交、dirty=false；release identity 为 candidate（未提供发布 tag）；逐项数字见第 5 节与 `docs/evidence/gc_phase_c6_baseline.txt` | 满足 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 形状扫描与分支记账 | `src/gcprofile/gcrun.mbt` | `gc_run_shape` 记录可达函数体的分支操作码、间接调用、控制操作码、导入调用与直接调用边。可达 DFS 先检测调用环、间接/尾/函数引用调用、控制操作码与导入调用；通过后按逆后序传播调用边计数。无分支且无调用时取 `flat`；有直接调用且无分支时取 `call-graph`；有分支时分别计算静态总额与分支上界。分支上界按 `gc_run_branch_layout` 配对 `block`/`loop`/`if`/`else`/`end`，`gc_run_branch_max` 对 `if` 取两臂较大者、对 `block`/`loop` 取内容之和，`gc_run_body_max` 再乘该函数体的入边计数求和；指向 `loop` 的标签立即记为 `loop-cycle` |
| 站点成本合并 | `src/gcprofile/gcrun.mbt` | `gc_run_site_costs` 把 `gc-inventory` 的原模块绝对偏移与解码指令逐条合并，为每个站点填入规则成本；偏移或数量不匹配即拒绝，不产生部分上界 |
| 报告与摘要 | `src/gcprofile/gcrun.mbt` | 保持 `gc-run-report-v2` 的 32 个字段与既有规范行，新增形状原因与分支上界类别；`shape\|branch-graph\|acyclic-branches` 与 `reachable\|bodies\|sites\|edges\|max` 行由报告字段重算；`run_sha256` 由规范文本重算，引擎版本参与摘要，因此摘要不作为跨版本基线条件 |
| CLI | `cmd/liwenfuel/gc_run.mbt`、`main.mbt` | 命令与参数不变：`gc-run original metered --export NAME [--fuel N] [--arg V]… [--engine v8\|wasm5\|both] [--json] [-o FILE]`；摘要行输出 `shape=<shape> (<reason>) reachable=<bodies>/<sites>/<edges>/<max>`；退出码 0 通过或预期差异、1 差分失败、2 输入或用法错误、3 引擎没有执行 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 封闭 32 个字段；`shape` 枚举增加 `branch-graph`，`shape_reason` 增加 `acyclic-branches`/`loop-cycle`/`indirect-call`，`bound_kind` 增加 `branch-upper-bound`；`allOf` 绑定 `branch-graph` ↔ `branch-upper-bound`、至少一个可达函数体与站点、`bound≥0`，并保留 `flat`/`call-graph`/`control-flow` 的既有约束 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 `if`/`if-else`、`block`、无回边 `loop`、回边 `loop`、分支加调用、间接调用、上界过高/过低与分支报告规范行用例；`src/gcprofile` 共 320 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c6_test.py`、`script/gc_phase_c6_baseline_test.py` | 前者复放 9 个夹具的插桩、双引擎差分、分支形状/计数/上界、预算差异与负例，并固定身份摘要；后者复算基线身份并重放直线、单臂分支、双臂分支、回边与分支调用夹具 |
| 门禁 | `script/check.sh` | 4e assurance 阶段纳入 `gc_phase_c6_test`，输出写入 `docs/evidence/gc_phase_c6_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C6 只证明：在 `gc-restricted-1` 的四条转换指令夹具上，可达函数体包含不构成回边的结构化分支、直接调用图无环且不调用导入函数时，每个函数体取最大分支路径成本并按调用边加权得到的值可以作为完成扣费的上界；完成扣费不得超过该上界。`br` 提前跳过的代码仍按未跳过计入，`if` 取较重分支，因此它是保守上界，不是精确路径成本。C6 不检查操作数栈上的值确实是该堆类型的引用，不覆盖带回边的循环、间接/尾/函数引用调用、导入调用或调用环，不覆盖真实 MoonBit `wasm-gc` 产物，也不签发收据。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 回边循环 | 有界循环的迭代计数与每轮成本 | 能声明上界或明确不声明，并与循环夹具对照 |
| 间接/尾/引用调用 | 调用目标集合与目标成本 | 目标可枚举或有成本身份，否则保持 `indirect-call` |
| 调用环 | 递归函数的终止度量或明确不声明 | 有终止证明或继续无上界，并与递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C6 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 复现

```sh
export MOON_HOME="$PWD/temp/gate_moon"
export LIWENFUEL_WASM5="$HOME/.moon/bin/wasm5"
export WASM_TOOLS="$(command -v wasm-tools)"

moon test --target native src/wasm
moon test --target native src/gcprofile
python3 script/gc_phase_c6_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c6_baseline_test.py
python3 script/gc_phase_c4_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c5_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c6_test.py` 与 `gc_phase_c6_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。

## 6 冻结的失效条件

以下任一变化使 `gc-phase-c6-baseline-1` 失效，需要发布新的基线编号并重跑第 5 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C6 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 直线型、单臂分支、双臂分支、回边或分支调用夹具的原模块/插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。

## 7 与 C5 基线的关系

`gc-phase-c5-baseline-1` 冻结的是无环直接调用图的加权可达成本上界、`flat`/`call-graph`/`control-flow` 三种形状与 v2 报告的初始枚举。C6 扩展了 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`docs/schema/gc-run-report-v2.schema.json`、`script/schema_check.py`、`script/check.sh`、C4 与 C5 契约测试，新增 C6 契约与基线脚本，因此 C5 的源码摘要不再对应当前树；C5 文档与证据保留为历史测量，`gc-run-report-v1` 保留为 C4 历史格式。当前身份以本文件与 `docs/evidence/gc_phase_c6_baseline.txt` 为准。

C6 不重跑 Phase B 的 3438 个变异体，也不声称分支上界改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。
