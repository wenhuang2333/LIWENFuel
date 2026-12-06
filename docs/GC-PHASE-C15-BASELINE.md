# Wasm-GC Phase C C15 已知局部调用实参基线

本文件冻结 `gc-phase-c15-baseline-1`：在 C13/C14 的已知值之上，允许入口直线段中赋值一次的 i32 局部作为直接 `call`/`return_call` 的实参，使被调函数的规范循环也能得到上界。被调函数仍须恰有一个 i32 参数且不可被导出、元素段或常量 `ref.func` 间接进入；全部可达直接调用点仍须给出同一个 1..2^31−1 的值。实参是调用前一条 `local.get` 时，取调用方逐局部已知值数组中该局部的值。`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状；具体规则如下：

- 已知值按局部索引维护：参数值只来自导出调用的 `--arg` 或 C13 的直接调用点传播，非参数局部只来自入口直线段的单次赋值；
- 参数一旦被 `local.set`/`local.tee` 写入即失效；非参数局部必须在首个控制流操作码之前恰好写入一次，来源为 1..2^31−1 的 `i32.const` 或另一个已知参数/局部；
- 实参取 `call`/`return_call` 的前一条指令：接受 `i32.const` 的 1..2^31−1 常量，或 `local.get` 读取的已知值；零值、未知值、两次写入或控制流后赋值的局部保持未知；
- 传播沿无环直接调用图逐层进行；每当一个函数体的参数确定，就立即重建它的逐局部已知值，因此该函数体把参数复制到入口直线段局部后，可以继续把该值传给下一个被调函数；
- 全部可达直接调用点必须同值；异值、缺失或未知值都不传播；
- 被调函数体获得值后，C12/C14 的规范循环规则照常要求参数未被写入、递减整除或递增无符号上界；
- 报告沿用 `gc-run-report-v2` 的 32 个字段，实参仍由既有 `arguments` 字段承载；不新增字段或枚举。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行局部实参夹具。C15 契约在 V8 上核对扣费等于局部传播后的上界，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。

C15 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c14-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C15 冻结时的测量，自 2026-12-07 起取代 `gc-phase-c14-baseline-1`。C9–C14 的可枚举间接调用、尾调用、循环内边权重、根参数上界、直接调用点参数传播与入口局部循环上界保持不变；C13 契约的 `callee-unknown-local` 与 C14 契约的 `call-argument-local` 从无上界改为 C15 上界，这是有意扩展的边界。C9–C14 的源码摘要不再表示当前行为，C14 文档与证据保留为历史测量。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c15-baseline-1` |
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
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可取自导出调用实参、C13/C15 传播实参，或入口直线段单次赋值的 i32 局部；i64 形状仍只接受常量 |
| 参数传播 | 被调函数恰有一个 i32 参数、不在函数导出/元素段/常量 `ref.func` 声明集合中；直接 `call`/`return_call` 前一条指令为 1..2^31−1 的 `i32.const` 或逐局部已知值中的 `local.get`；全部可达直接调用点同值 |
| 局部传播 | 非参数 i32 局部在首个控制流指令前恰好一次 `local.set`，来源为 1..2^31−1 常量或已知参数/局部；参数被写入、局部多次写入或赋值位于控制流之后时不声明上界 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `4a2d96c327b7673f330b415a7d3d85ec310f9559d927adea73e17b22bb3a99a0`（137 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c15_test.txt`（门禁输出）、`docs/evidence/gc_phase_c15_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c15_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C15 相对 C14 新增 `script/gc_phase_c15_test.py` 与 `script/gc_phase_c15_baseline_test.py`，改动 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`cmd/liwenfuel/gc_run.mbt`、`script/gc_phase_c13_test.py`、`script/gc_phase_c14_test.py` 与 `script/check.sh`；Schema 文件与 `script/schema_check.py` 不变。文件数从 135 变为 137，摘要整体变化。复算方式与 C2–C14 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C15 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C9–C14 契约不回归 | C14 契约 189/189、C13 契约 187/187、C12 契约 109/109、C11 契约 195/195、C10 契约 168/168、C9 契约 118/118、C8 契约 153/153、C7 契约 106/106、C6 契约 162/162、C5 契约 134/134、C4 契约 106/106 项通过 | 满足 |
| 根局部实参递减 | 根局部 0 在入口直线段赋 6，`local.get 0; call H`，H 以步长 2 递减；报告 `shape=branch-graph`、`shape_reason=bounded-loop`、`static_cost_total=4`、`expected_charge=8`、`bound=8`、`bound_kind=branch-upper-bound`、可达函数体 2、站点 2、调用边 1、`max_body_executions=1`；V8 完成扣费 8 | 满足 |
| 根参数复制到局部实参 | 根函数带 i32 参数，`local.get P; local.set T; local.get T; call H`，`--arg 6`；报告 `arguments=["6"]`、上界 8、扣费 8 | 满足 |
| 同值双调用点 | 根局部 6 两次传入 H；报告上界 14、调用边 2、`max_body_executions=2`，扣费 14 | 满足 |
| 异值局部保持无上界 | 两个调用点分别传局部 4 与 6；报告 `control-flow`/`loop-cycle`、`bound_kind=none`、`expected_charge=2`；实际扣费 12，`status=passed` | 满足 |
| 两次写入局部不传播 | 根局部先赋 6 再赋 7；报告 `control-flow`/`loop-cycle`、`expected_charge=2`；实际扣费 16 | 满足 |
| 控制流后赋值不传播 | `block` 之后再给局部赋 6；报告 `control-flow`/`loop-cycle`、`expected_charge=2`；实际扣费 14 | 满足 |
| 零值局部不传播 | 根局部赋 0 后传入递增上界 H；报告 `control-flow`/`loop-cycle`、`expected_charge=2`；实际扣费 4（递增形状执行一轮） | 满足 |
| 尾调用局部实参 | 根局部 6 后 `local.get 0; return_call H`；报告 `static_cost_total=2`、上界 6、调用边 1，扣费 6 | 满足 |
| 被调局部复制继续传播 | 根传 6 给 H1，H1 把参数复制到局部后调用 H2；报告上界 8、可达函数体 3、站点 2、调用边 2，扣费 8 | 满足 |
| 导出目标不传播 | H 同时以 `helper` 导出；即使根局部传 6，报告 `control-flow`/`loop-cycle`、`expected_charge=2`，实际扣费 8 | 满足 |
| 预算与局部实参上界的关系 | 根局部夹具 `--fuel 1` 低于 `static_cost_total=4` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 根局部夹具 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告并保留根参数局部实参的 `arguments=["6"]` | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C15 不改变 Schema；C15 契约测试 `script/gc_phase_c15_test.py` 178/178 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 10 个夹具的原模块与插桩模块共 20 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C14 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c15_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 已知值构造 | `src/gcprofile/gcrun.mbt` | `gc_run_known_local_values` 初始化参数值、统计全部写入并让被写入参数失效，再扫描首个控制流指令之前的 `local.set`，只接受唯一写入且来源已知的非参数 i32 局部 |
| 实参提取 | `src/gcprofile/gcrun.mbt` | `gc_run_call_argument` 读取 `call`/`return_call` 前一条 `i32.const` 或逐局部已知值中的 `local.get`；原先的调用方参数写扫描删除，失效规则统一由已知值数组承担 |
| 传播 | `src/gcprofile/gcrun.mbt` | `gc_run_propagate_params` 在参数确定后立即重建该函数体的 `body_values`，再用逐局部已知值提取调用实参；反向拓扑序保证每个被调函数轮到前已收齐全部调用点的值 |
| 循环识别 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_trip` 继续使用完整逐局部已知值数组作为初值/递增上界来源 |
| 形状装配 | `src/gcprofile/gcrun.mbt` | `gc_run_shape_with_args` 在传播前分配 `body_values`，传播后直接用于循环布局、边权重与函数体最大值 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明已知局部可作为直接调用实参 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举；`arguments` 已承载根调用实参 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | C15 新增 9 项：根局部实参、参数复制局部、同值双调用点、异值局部、两次写入、控制流后赋值、零值、尾调用、导出目标与三函数局部复制链（共 9 个新增测试）；`src/gcprofile` 共 402 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c15_test.py`、`script/gc_phase_c15_baseline_test.py` | 前者复放 10 个夹具的插桩、局部实参正值、各类无上界负值、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 10 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c15_test`，输出写入 `docs/evidence/gc_phase_c15_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C15 只证明：在 `gc-restricted-1` 的四条转换指令夹具上，入口直线段中赋值一次的 i32 局部可作为直接调用的实参，经单 i32 参数被调函数传播后进入其规范循环上界；被调函数把参数复制到局部后还能继续传给下一层。C15 不覆盖：

- 两个及以上参数的被调函数、i64 参数、参数被写入或调用方参数被写入的情形；
- 由表达式、全局变量或栈上计算得到的实参；`local.tee` 直接作为实参也仍保持未知；
- 局部多次写入、零值、来源未知或赋值位于控制流之后的实参；
- 不同调用点传入不同值的函数体；
- 被导出、出现在元素段或被常量 `ref.func` 引用的函数体；
- 调用环、递归、导入调用、不可枚举间接调用、`call_ref`/`return_call_ref` 与真实 MoonBit `wasm-gc` 产物；
- 收据签发与成本校准。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 多值调用点 | 不同调用点传入不同常量或局部值，按调用边分别取上界 | 逐个调用边绑定实参与权重，或明确保持 `loop-cycle` |
| 多参数目标 | 两个及以上参数的被调函数与逐参数已知值 | 栈效果分析能确定每个实参，或明确保持 `loop-cycle` |
| 表达式实参 | `local.tee`、算术结果、全局变量与栈上计算 | 有局部常量传播、支配关系与求值顺序证明，或明确保持 `loop-cycle` |
| 间接入口 | 导出、元素段、`ref.func` 目标与 `call_ref` | 有入口实参域约束或明确拒绝 |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 函数引用调用 | `call_ref`、`return_call_ref` 的可枚举或成本身份目标 | Profile 放行具体引用类型且目标可枚举，或明确保持 `indirect-call` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C15 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C14 基线的关系

`gc-phase-c14-baseline-1` 冻结的是入口直线段单次赋值 i32 局部作为循环初值/上界、135 个源文件与源码摘要 `f7c737b1…`。C15 扩展了 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、CLI 帮助文本、C13/C14 契约与 `script/check.sh`，新增 C15 契约与基线脚本，因此 C14 的源码摘要不再对应当前树；C14 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c15_baseline.txt` 为准。

C9–C14 的可枚举目标、`reachable-call-upper-bound`、非单位步长、直接调用边权重、尾调用、根参数上界、被调函数参数传播与入口局部循环上界保持不变。C15 不重跑 Phase B 的 3438 个变异体，也不声称局部实参改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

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
python3 script/gc_phase_c15_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c15_baseline_test.py
python3 script/gc_phase_c14_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c13_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c15_test.py` 与 `gc_phase_c15_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C15 契约的无上界夹具都选择会终止的循环，因此可以交给 `gc-run` 执行；不会终止的原模块仍只做单测。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c15-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh`、C13/C14 契约与两个 C15 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 根局部实参、参数复制、同值双调用点、异值局部、两次写入、控制流后赋值、零值、尾调用、三函数复制链或导出目标夹具的原模块/插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
