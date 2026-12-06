# Wasm-GC Phase C C7 有界循环上界基线

本文件冻结 `gc-phase-c7-baseline-1`：在 C6 的无回边结构化分支之上，识别一种规范递减循环并把迭代次数计入上界。`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状；可达函数体包含形如 `i32.const C; local.set L; loop … local.get L; i32.const 1; i32.sub; local.tee L; br_if 0; end` 的循环且 `C ≥ 1` 时，该循环的单次成本乘以 `C`，嵌套的有界循环递归相乘，`branch-graph` 的 `shape_reason` 记为 `bounded-loop`。不匹配该形状的回边仍归入 `control-flow`/`loop-cycle`，不声明上界。运行报告沿用 `gc-run-report-v2`，只扩展形状原因枚举；C7 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c6-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C7 冻结时的测量，自 2026-12-07 起由 `gc-phase-c8-baseline-1` 取代：`bounded-loop` 扩展到 i64 计数器与 i32/i64 递增循环，C7 的单一递减形状与源码摘要不再表示当前行为。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c7-baseline-1` |
| 冻结日期 | 2026-12-06 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost`；`branch-graph` → `branch-upper-bound`（含 `bounded-loop` 的迭代乘数）；`control-flow` → `none` |
| 形状原因 | `straight-line`、`acyclic-calls`、`acyclic-branches`、`bounded-loop`、`control-opcode`、`loop-cycle`、`indirect-call`、`call-cycle`、`import-call`、`imported-export` |
| 有界循环形状 | `i32.const C; local.set L; loop <body> local.get L; i32.const 1; i32.sub; local.tee L; br_if 0; end`；空循环块类型，`C ≥ 1`，`L` 为 i32 局部，初始化紧邻循环之前，循环体末尾是该回边的唯一分支，循环体内不再写 `L`，也不含直接调用 |
| 分支操作码 | `block`（0x02）、`loop`（0x03）、`if`（0x04）、`else`（0x05）、`br`（0x0C）、`br_if`（0x0D）、`br_table`（0x0E）、`return`（0x0F） |
| 无上界调用操作码 | 间接/尾/函数引用调用 0x11–0x15 记为 `indirect-call`；0xD5/0xD6 记为 `control-opcode` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `6b5ad2943b83fba213369ce73d5ff2cb2dfb5ddace9d0f5d4c31fe346405afea`（121 个文件，按第 5 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c7_test.txt`（门禁输出）、`docs/evidence/gc_phase_c7_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c7_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C7 相对 C6 新增 `script/gc_phase_c7_test.py` 与 `script/gc_phase_c7_baseline_test.py`，改动 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`docs/schema/gc-run-report-v2.schema.json`、`script/schema_check.py`、`script/check.sh` 与 CLI 帮助文本，因此文件数从 119 变为 121，摘要整体变化。复算方式与 C2–C6 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C7 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、篡改片段金额、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| 直线型形状不变 | 单站点夹具报告 `shape=flat`、`shape_reason=straight-line`、可达 `1/1/0/1`、`static_cost_total=2`、`expected_charge=2`、`bound_kind=static-cost-total`、`bound=2`；完成调用扣费 2 | 满足 |
| 无环调用图形状不变 | C6 契约测试在 C7 树上 162/162 项通过，其中双函数体夹具保持 `shape=call-graph`、`shape_reason=acyclic-calls`、`bound_kind=reachable-call-cost` 与扣费 4；C5 契约 134/134、C4 契约 106/106 同时通过 | 满足 |
| 无回边分支不变 | `if cond { ref.test; drop }` 夹具报告 `shape=branch-graph`、`shape_reason=acyclic-branches`、可达 `1/1/0/1`、`expected_charge=2`、`bound_kind=branch-upper-bound`、`bound=2`；完成调用扣费 2 | 满足 |
| 三次迭代递减循环 | 单站点、`i32.const 3; local.set 0; loop … local.tee 0; br_if 0` 夹具报告 `shape=branch-graph`、`shape_reason=bounded-loop`、可达 `1/1/0/1`、`static_cost_total=2`、`expected_charge=6`、`bound_kind=branch-upper-bound`、`bound=6`、`max_body_executions=1`；完成调用扣费 6 | 满足 |
| 一次迭代递减循环 | `C=1` 仍识别为回边，报告 `shape=branch-graph`、`shape_reason=bounded-loop`、`expected_charge=2`、`bound=2`；完成调用扣费 2 | 满足 |
| 嵌套递减循环 | 外层 `C=2`、内层 `C=2`、单站点夹具报告 `shape_reason=bounded-loop`、可达站点 1、`expected_charge=8`、`bound=8`；完成调用扣费 8，乘数按层递归 | 满足 |
| 零次初始化不声明上界 | 单元测试中 `C=0` 的循环报告 `shape=control-flow`、`shape_reason=loop-cycle`、`bound_kind=none`、`bound=0`、可达函数体 0；不把零次迭代当成有界循环 | 满足 |
| 额外计数器写入不声明上界 | 单元测试中循环体内再次 `local.set L` 的模块报告 `shape=control-flow`、`shape_reason=loop-cycle`、`bound_kind=none` | 满足 |
| 循环内直接调用不声明上界 | 单元测试中循环体含 `call` 的模块报告 `shape=control-flow`、`shape_reason=loop-cycle`、`bound_kind=none`、可达函数体 0；调用图按函数调用次数加权，不能按循环轮次重复计费 | 满足 |
| 上界不是等式 | 单元测试中完成扣费高于循环上界判 `failed`，差异文本包含 “branch upper bound”；完成扣费低于上界判 `passed` 且无差异 | 满足 |
| 预算与循环上界的关系 | `--fuel 1` 低于 `expected_charge=6` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异；未识别回边的预算差异记录 “not attributable” | 满足 |
| 未识别回边仍无上界 | 常量假条件回边夹具报告 `shape=control-flow`、`shape_reason=loop-cycle`、`bound_kind=none`、`bound=0`、可达计数 0；`static.bound` 列入 `incomparable`；完成调用扣费 2，状态 `passed` | 满足 |
| 双引擎与确定性 | `--engine both` 同时产出 v8 与 wasm5；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段，`shape_reason` 接受 `bounded-loop`，`branch-graph` 的约束改为 `acyclic-branches`/`bounded-loop` 二选一；C7 契约测试 `script/gc_phase_c7_test.py` 106/106 项通过；C6 162/162、C5 134/134、C4 106/106 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 5 个夹具的原模块与插桩模块共 10 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 真实 MoonBit `wasm-gc` 产物 | `examples/moonbit_gc/probe.wasm` 含 `struct`/`array` 构造，按 `LF-E002` 被 `gc-restricted-1` 拒绝；C7 差分只覆盖四指令 Profile 内的夹具，真实产物覆盖仍记为阻塞项 | 阻塞 |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C6 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c7_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 5 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 循环计数 | `src/gcprofile/gcrun.mbt` | `gc_run_i32_locals` 按函数类型定义先列参数、再展开代码节声明局部，得到每个索引是否为 i32；`gc_run_loop_trip` 校验空块类型、`start-2`/`start-1` 的常量初始化与 `local.set`、`C ≥ 1`、末尾五条指令的递减/`tee`/`br_if` 形态、计数器索引一致，并扫描循环体拒绝其他 `local.set`/`local.tee` 写同一局部及直接 `call`；任一不匹配调用 `gc_run_loop_unbounded`，按 `loop-cycle` 失败关闭 |
| 回边归集 | `src/gcprofile/gcrun.mbt` | `gc_run_record_back_edge` 只记录指向 `loop` 的分支；`gc_run_branch_layout` 在配对 `loop` 的 `end` 处要求恰好一条回边且位于 `end-1`，`br`、`br_table` 或多条分支使该循环不可界；规范回边交给 `gc_run_loop_trip` 得到迭代次数 |
| 上界计算 | `src/gcprofile/gcrun.mbt` | `GcRunBodyMax` 携带 `cost` 与 `bounded_loop`；`gc_run_branch_max` 对 `if` 取两臂较大者，对 `block` 求和，对 `loop` 在 `trip>0` 时用 `gc_run_i64_mul` 乘以循环体最大成本并把 `bounded_loop` 置真；`gc_run_body_max` 由 `gc_run_branch_layout` 产出迭代表后计算整个函数体。i64 乘法溢出按 `overflows` 拒绝，不产生部分上界 |
| 形状与报告 | `src/gcprofile/gcrun.mbt` | `gc_run_shape` 为每个函数体构造 i32 局部表；分支形状下任一可达函数体使用有界循环时 `shape_reason=bounded-loop`，否则保持 `acyclic-branches`；`shape`、`bound_kind`、可达计数与 `max_body_executions` 的语义不变，后者仍按直接调用边计，不乘循环轮次 |
| CLI | `cmd/liwenfuel/gc_run.mbt`、`main.mbt` | 命令与参数不变：`gc-run original metered --export NAME [--fuel N] [--arg V]… [--engine v8\|wasm5\|both] [--json] [-o FILE]`；帮助文本补充有界循环；退出码 0 通过或预期差异、1 差分失败、2 输入或用法错误、3 引擎没有执行 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 封闭 32 个字段；`shape_reason` 枚举增加 `bounded-loop`；`branch-graph` 约束由 `shape_reason const "acyclic-branches"` 改为 `enum ["acyclic-branches", "bounded-loop"]`，仍绑定 `branch-upper-bound`、至少一个可达函数体与站点、`bound≥0`；`control-flow` 的既有约束不变 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 10 项：三次与一次迭代、嵌套相乘、零次初始化拒绝、额外计数写入拒绝、循环内调用拒绝、扣费高于/低于上界、循环预算耗尽为预期差异、报告携带 `bounded-loop`；`src/gcprofile` 共 330 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c7_test.py`、`script/gc_phase_c7_baseline_test.py` | 前者复放 `bounded-3`、`bounded-1`、`nested-2x2`、`branch-if` 与 `loop-edge` 五个夹具的插桩、双引擎差分、形状/原因/计数/上界、预算差异与负例；后者复算基线身份并重放直线、三次迭代、一次迭代、嵌套、未界回边与分支夹具 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c7_test`，输出写入 `docs/evidence/gc_phase_c7_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C7 只证明：在 `gc-restricted-1` 的四条转换指令夹具上，`branch-graph` 可达函数体包含规范递减循环时，把循环体单次最大成本乘以常数迭代次数得到的值可以作为完成扣费的上界；嵌套的规范循环按层相乘；完成扣费不得超过该上界。循环体中的 `br`/`return` 提前离开、`br_if` 提前退出仍按完整迭代次数计入，因此它是保守上界，不是精确执行次数。C7 不检查操作数栈上的值确实是该堆类型的引用，不覆盖规范形状之外的循环、间接/尾/函数引用调用、导入调用或调用环，不覆盖真实 MoonBit `wasm-gc` 产物，也不签发收据。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 更多循环形态 | 非空块类型、非 i32 计数器、非常量初始化、增/减以外的更新、循环内调用或多次回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle`，并与对应夹具对照 |
| 间接/尾/引用调用 | 调用目标集合与目标成本 | 目标可枚举或有成本身份，否则保持 `indirect-call` |
| 调用环 | 递归函数的终止度量或明确不声明 | 有终止证明或继续无上界，并与递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C7 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 复现

```sh
export MOON_HOME="$PWD/temp/gate_moon"
export LIWENFUEL_WASM5="$HOME/.moon/bin/wasm5"
export WASM_TOOLS="$(command -v wasm-tools)"

moon test --target native src/wasm
moon test --target native src/gcprofile
python3 script/gc_phase_c7_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c7_baseline_test.py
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

`gc_phase_c7_test.py` 与 `gc_phase_c7_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。

## 6 冻结的失效条件

以下任一变化使 `gc-phase-c7-baseline-1` 失效，需要发布新的基线编号并重跑第 5 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C7 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 直线、三次迭代、一次迭代、嵌套、未界回边或分支夹具的原模块/插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。

## 7 与 C6 基线的关系

`gc-phase-c6-baseline-1` 冻结的是无回边结构化分支的 `branch-upper-bound`、`flat`/`call-graph`/`branch-graph`/`control-flow` 四种形状与 `bounded-loop` 之前的原因枚举。C7 扩展了 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`docs/schema/gc-run-report-v2.schema.json`、`script/schema_check.py`、`script/check.sh` 与 CLI 帮助文本，新增 C7 契约与基线脚本，因此 C6 的源码摘要不再对应当前树；C6 文档与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c7_baseline.txt` 为准。

C7 不重跑 Phase B 的 3438 个变异体，也不声称有界循环改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。
