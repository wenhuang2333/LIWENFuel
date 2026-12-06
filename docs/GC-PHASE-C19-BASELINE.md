# Wasm-GC Phase C C19 双参数调用基线

本文件冻结 `gc-phase-c19-baseline-1`：在 C13–C18 的单参数 / 多值传播之上，允许一个至少有一个参数、且全部参数为 i32、不可被导出/元素段/常量 `ref.func` 间接进入的被调函数体接收逐参数的已知实参元组。参数个数为 k ≥ 2 时，调用点前紧邻的 k 条指令必须分别是净压入一个 i32 的 `i32.const`（0x41）或 `local.get`（0x20）生产者；`local.tee` 弹出并压入同一值，在多槽位窗口中不满足“每槽一条净 +1 生产者”的相邻性约束，因此不参与多参数实参判定（单参数调用仍接受 tee，因为它的结果就是栈顶实参）。分析器把每个调用点观测到的实参记录为逐参数元组，对异值元组逐候选重建该函数体的逐局部已知值，逐个验证其规范循环，并计算该函数体的最大站点成本；取这些成本中的最大值，乘以现有边权重求出的调用总次数，得到保守上界：

    Σ 调用边执行次数 × 该边元组下的函数体成本
      ≤ 调用总次数 × 全部观测元组中的最大函数体成本

元组内分量按位置对应参数。同值元组继续按 C13–C18 的单值精确计算。每个候选元组下的调用点实参继续作为下游被调函数的观测元组传播，因此规则可以沿直接/尾调用链重复应用。任一槽位未知、任一候选元组使规范循环不成立、或参数含非 i32 类型时，整个形状保持 `control-flow`/`loop-cycle`。`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状；具体规则如下：

- 传播资格：被调函数至少有一个参数，全部参数类型为 i32，且不在函数导出/元素段/常量 `ref.func` 声明集合中；
- 参数个数 ≥ 2 时，调用点前 k 条指令逐槽必须是 `i32.const` 或 `local.get` 且取值已知（1..2^31−1）；`local.tee` 不作为独立生产者；
- 参数个数 = 1 时沿用 C13–C18 的 `gc_run_call_argument`，接受 `i32.const`、已知 `local.get` 与已知的链式 `local.tee`；
- 观测集合以元组为单位去重；全部调用点同元组时按该元组精确传播；
- 出现多个不同已知元组时，对每个候选元组重建函数体的已知局部，并把该候选元组下每个直接/尾调用点的实参元组加入下游被调函数的观测集合；
- 每个候选元组独立计算 `gc_run_body_max` 的分支/循环最大成本，取最大者；任一候选元组使规范循环不成立时，失败向上传播为 `loop-cycle`；
- 调用边的执行权重按每个候选元组下的外侧规范循环迭代次数计算，对每个调用点取最大者；调用次数仍由 `gc_run_call_counts` 按这些权重求和；
- 报告的成本是计数乘最大候选元组成本，不逐个调用边绑定权重；同值元组保持精确；
- 非可传播目标（导出、元素段、常量 `ref.func`、非 i32 参数）不记录参数，继续按原有规则判定；
- 报告沿用 `gc-run-report-v2` 的 32 个字段；不新增字段或枚举。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行双参数夹具。C19 契约在 V8 上核对实际扣费不超过保守上界，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。异值元组的实际扣费低于上界是预期结果，`status` 仍为 `passed`。

C19 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c18-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C19 冻结时的测量，自 2026-12-07 起取代 `gc-phase-c18-baseline-1`。C9–C18 的可枚举间接调用、尾调用、循环内边权重、根参数上界、单值/tee 参数传播、叶函数与非叶函数逐候选最大成本、入口局部循环上界保持不变；C13 契约中“双参数保持 `loop-cycle`”的夹具改为 C19 的保守上界，这是有意扩展的边界。C9–C18 的源码摘要不再表示当前行为，C18 文档与证据保留为历史测量。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c19-baseline-1` |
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
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可取自导出调用实参、单值/元组传播，或入口直线段单次 `local.set`/`local.tee` 的 i32 局部；多值/多参数时逐个候选元组独立计算；i64 形状仍只接受常量 |
| 参数传播 | 被调函数至少有一个参数、全部参数为 i32、不在函数导出/元素段/常量 `ref.func` 声明集合中；k ≥ 2 时调用点前 k 槽逐条为 `i32.const`/`local.get` 生产者，单参数调用保留 `local.tee`；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重；被调函数体可以继续包含直接/尾调用，每个候选元组继续传给下游；全部候选必须能通过规范循环 |
| 局部传播 | 非参数 i32 局部在首个控制流指令前恰好一次 `local.set` 或 `local.tee`，来源为 1..2^31−1 常量、已知参数/局部或已知的链式 tee；参数被写入、局部多次写入或赋值位于控制流之后时不声明上界 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `abc4d7d5a7f2aa9ef4744616c1c679a36df4b09a5def089e75f6de0409e29463`（145 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c19_test.txt`（门禁输出）、`docs/evidence/gc_phase_c19_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c19_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C19 改动 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`cmd/liwenfuel/gc_run.mbt`、`script/gc_phase_c13_test.py` 与 `script/check.sh`，新增 `script/gc_phase_c19_test.py` 与 `script/gc_phase_c19_baseline_test.py`；Schema 文件与 `script/schema_check.py` 不变。文件数从 143 变为 145，摘要整体变化。复算方式与 C2–C18 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C19 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C9–C18 契约不回归 | C18 契约 140/140、C17 契约 174/174、C16 契约 217/217、C15 契约 183/183、C14 契约 189/189、C13 契约 195/195、C12 契约 109/109、C11 契约 195/195、C10 契约 168/168、C9 契约 118/118、C8 契约 153/153、C7 契约 106/106、C6 契约 162/162、C5 契约 134/134、C4 契约 106/106 项通过 | 满足 |
| 异值元组 | 两个调用点分别传 (4,6) 与 (6,8)，被调函数用参数 1 作为步长 2 递增循环上界；候选成本 6/8，最大 8 乘 2 次加根站点 2 得上界 18；V8 实际扣费 16 且 `status=passed` | 满足 |
| 同值元组 | 两个调用点都传 (4,6)；上界 14、扣费 14，与单参数同值规则一致 | 满足 |
| 入口局部元组 | 四个已知局部在首个控制流指令前赋值为 (4,6)/(6,8)，再逐个以 `local.get` 组元组；上界 18、扣费 16 | 满足 |
| 双参数转发链 | 双参数中转函数把参数 0 传给单参数递减叶函数；叶函数按 4/6 成本 4/6，最大 6 乘 2 次加根站点 2 得上界 14；实际扣费 12 | 满足 |
| 双常量尾调用 | 根以两条常量生产者组成 (4,6) 直接 `return_call`；报告 `branch-graph`、`bounded-loop`、上界 6、可达函数体 2、调用边 1；实际扣费 6 | 满足 |
| 混合未知元组 | 一个已知 (4,6) 调用点加一个第二槽来自两次写入局部的调用点；未知标记沿中转函数传到叶函数，报告 `control-flow`/`loop-cycle`、`expected_charge=2`；实际扣费 14 | 满足 |
| 非相邻生产者 | 合法模块在两条生产者与调用之间插入 `local.set`；元组窗口不成立，报告 `control-flow`/`loop-cycle`、`expected_charge=2`；实际扣费 8 | 满足 |
| 非 i32 参数 | 被调函数类型为 `(i32,i64)->i32`；不是传播目标，报告 `control-flow`/`loop-cycle`、`expected_charge=2`；实际扣费 8 | 满足 |
| 预算与元组上界的关系 | 异值元组夹具 `--fuel 1` 低于 `static_cost_total=4` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 双参数转发链夹具 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C19 不改变 Schema；C19 契约测试 `script/gc_phase_c19_test.py` 152/152 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 8 个夹具的原模块与插桩模块共 16 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C18 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c19_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 传播资格 | `src/gcprofile/gcrun.mbt` | `gc_run_param_propagation_allowed` 只要求参数个数 ≥ 1 且全部为 i32；删除了 C13–C18 的“恰有一个参数”限制 |
| 实参元组 | `src/gcprofile/gcrun.mbt` | 新增 `gc_run_call_arguments`：k ≥ 2 时逐槽检查调用点前紧邻的 `i32.const`/`local.get` 生产者并取已知值；k = 1 时继续调用 `gc_run_call_argument`（含 tee）；新增 `gc_run_param_tuple_equal` 做逐分量比较 |
| 传播 | `src/gcprofile/gcrun.mbt` | `gc_run_propagate_params` 以 `Array[Array[Array[Int64]]]` 记录观测元组；同值元组写入 `body_params`，异值元组去重后写入 `body_candidates` 并按分量取最大值作为代表；下游调用点按每个候选元组转发 |
| 候选成本 | `src/gcprofile/gcrun.mbt` | `gc_run_shape_with_args` 对 `body_candidates` 中的每个元组重建已知局部并调用 `gc_run_body_max`，取最大成本；任一候选失败即沿用 `loop-cycle` |
| 边权重 | `src/gcprofile/gcrun.mbt` | `gc_run_apply_edge_weights` 接收逐函数体参数类型与元组候选数组，逐候选计算规范循环迭代次数并对每个调用点取最大值；非多值函数体沿用单次计算 |
| 计数与加权 | `src/gcprofile/gcrun.mbt` | `gc_run_call_counts` 不变；报告成本等于候选最大成本乘调用总次数，因此是保守上界 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明多参数相邻生产者规则、单参数 tee 例外与元组候选沿用 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 6 项：异值双参数元组、同值元组、双参数转发链、未知槽位保持无上界、非相邻生产者保持无上界、非 i32 参数保持无上界；`src/gcprofile` 共 426 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c19_test.py`、`script/gc_phase_c19_baseline_test.py` | 前者复放 8 个夹具的插桩、异值/同值/局部元组、转发链、尾调用、混合未知/非相邻/i64 负值、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 8 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c19_test`，输出写入 `docs/evidence/gc_phase_c19_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C19 只证明：在 `gc-restricted-1` 的转换指令夹具上，至少一个且全部为 i32 参数的不同已知实参元组可以在相邻纯生产者下按元组传播：每个候选元组独立验证规范循环并计算函数体成本，循环边权重取候选最大值，候选元组继续传给下游。C19 不覆盖：

- 参数被写入或调用方参数被写入的情形；
- tee 之外的多槽表达式、算术结果、全局变量或栈上计算得到的实参；
- 局部多次写入、零值、来源未知或赋值位于控制流之后的实参；
- 调用点前存在 `local.set` 等非净 +1 指令的元组窗口；
- 被导出、出现在元素段或被常量 `ref.func` 引用的函数体；
- i64/f32/f64/引用类型参数与混合类型元组；
- 调用环、递归、导入调用、不可枚举间接调用、`call_ref`/`return_call_ref` 与真实 MoonBit `wasm-gc` 产物；
- 逐调用边绑定权重与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 表达式实参 | tee 之外的算术结果、全局变量与栈上计算 | 有局部常量传播、支配关系与求值顺序证明，或明确保持 `loop-cycle` |
| 混合类型元组 | i64/f32/f64/引用类型参数的逐槽已知值 | 有各类型的已知值域与规范化规则，或明确拒绝 |
| 间接入口 | 导出、元素段、`ref.func` 目标与 `call_ref` | 有入口实参域约束或明确拒绝 |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 函数引用调用 | `call_ref`、`return_call_ref` 的可枚举或成本身份目标 | Profile 放行具体引用类型且目标可枚举，或明确保持 `indirect-call` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C19 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C18 基线的关系

`gc-phase-c18-baseline-1` 冻结的是非叶函数逐候选最大成本、单 i32 参数、143 个源文件与源码摘要 `d0b7ba09…`。C19 把传播资格从“恰有一个 i32 参数”扩展为“至少一个且全部为 i32 参数”，新增逐槽相邻生产者检查与元组观测/候选/转发，改动 CLI 帮助文本、C13 契约与 `script/check.sh`，新增 C19 契约与基线脚本，因此 C18 的源码摘要不再对应当前树；C18 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c19_baseline.txt` 为准。

C9–C18 的可枚举目标、`reachable-call-upper-bound`、非单位步长、直接调用边权重、尾调用、根参数上界、单值/tee 参数传播、逐候选最大成本与入口局部循环上界保持不变。C19 不重跑 Phase B 的 3438 个变异体，也不声称元组规则改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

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
python3 script/gc_phase_c19_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c19_baseline_test.py
python3 script/gc_phase_c18_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c17_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c16_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c15_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c14_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c13_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c19_test.py` 与 `gc_phase_c19_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C19 契约的无上界夹具都选择会终止的循环，因此可以交给 `gc-run` 执行；不会终止的原模块仍只做单测。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c19-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh`、C13 契约与两个 C19 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 异值/同值元组、入口局部元组、双参数转发链、双常量尾调用、混合未知、非相邻生产者或 i64 参数夹具的原模块/插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
