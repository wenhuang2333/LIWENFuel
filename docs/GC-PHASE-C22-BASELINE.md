# Wasm-GC Phase C C22 已知全局实参基线

本文件冻结 `gc-phase-c22-baseline-1`：在 C20/C21 的调用前栈窗口之上，允许窗口读取已知不可变 i32 全局的 `global.get`（0x23）。窗口的确定方式不变：`i32.const`、`local.get` 与 `global.get` 净压入一个值，`local.set` 净弹出一个值，`local.tee` 弹出并压回同一值，0x6A..0x78 的每个二元运算弹两个压一个；遇到其他操作码或控制流即停止。窗口起点确定后正向解释窗口内的指令，`global.get` 把对应全局的已知值压栈，未知全局压入 -1，任何未知值使整个元组保持未观测。

全局值的来源按 wasm 的全局索引空间逐项建立：先为每个导入全局放一个未知（-1）值，再依次解析定义全局的原始条目。定义全局只有在同时满足以下条件时才贡献已知值：全局类型恰为 `0x7F 0x00`（不可变 i32），初始化表达式恰为 `0x41 <sleb32> 0x0B`，常量落在 1..2^31-1，且条目没有尾随字节。可变全局（`0x7F 0x01`）、其他值类型、`global.get` 或 `ref.*` 初始化、畸形或过长条目、0 与负值都记为未知。

`global.get` 的索引立即数从 `Instr.imm` 的 `Idx` 读取；越界索引或非索引立即数返回未知，不读取数组之外。已知全局与 `i32.const` 在窗口中完全同权，因此可以与 `local.set`/`local.tee`、加减乘、除法/取余、位运算、移位和循环移位自由组合；未知或零值仍按 C20/C21 的规则 fail-closed。

元组观测、去重、候选最大元组、逐候选函数体成本与边权重、下游转发全部沿用 C19–C21：同值元组按单值精确计算，异值元组逐候选重建已知局部并验证规范循环，取最大成本乘以调用总次数作为保守上界。`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状；具体规则如下：

- 传播资格不变：被调函数至少有一个参数、全部为 i32，且不在函数导出/元素段/常量 `ref.func` 声明集合中；
- 实参窗口从调用指令向前按栈效果累计 `arity` 个待产生值，只允许 `i32.const`、`local.get`、已知不可变 i32 全局的 `global.get`、`local.set`、`local.tee` 与 0x6A..0x78 的全部 i32 二元运算；
- 正向解释窗口：常量、已知 `local.get` 与已知 `global.get` 压入 1..2^31-1 或未知（-1）；`local.set` 弹出一个值；`local.tee` 弹出后压回同一值；二元运算弹两个、按 32 位环绕折叠后压回；
- 算术结果不在 1..2^31-1、任一操作数为未知或 0、栈下溢或窗口内出现其他操作码时，整个元组不进入观测；
- 元组观测、候选去重、同值精确传播与异值保守上界沿用 C19–C21；
- 报告沿用 `gc-run-report-v2` 的 32 个字段；不新增字段或枚举。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行全局夹具。C22 契约在 V8 上核对实际扣费不超过声明的上界，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。导入全局无法在无导入的契约运行器中实例化，因此只做 `moon test`；可变全局与零值全局的模块可以运行，用于核对 fail-closed 形状下的实际扣费。

C22 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c21-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C22 冻结时的测量，自 2026-12-07 起取代 `gc-phase-c21-baseline-1`。C9–C21 的可枚举间接调用、尾调用、循环内边权重、根参数上界、单值/元组参数传播、逐候选最大成本、栈窗口 set/tee、全部 i32 二元算术保持不变；C22 只新增 `global.get` 作为窗口值来源。C9–C21 的源码摘要不再表示当前行为，C21 文档与证据保留为历史测量。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c22-baseline-1` |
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
| 参数传播 | 被调函数至少有一个参数、全部参数为 i32、不在函数导出/元素段/常量 `ref.func` 声明集合中；实参由调用指令前的栈窗口求值：白名单 `i32.const`/`local.get`/已知不可变 i32 全局的 `global.get`/`local.set`/`local.tee` 与 0x6A..0x78 的全部 i32 二元运算，32 位环绕后只记录 1..2^31-1；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重，候选元组继续传给下游 |
| 局部传播 | 非参数 i32 局部在首个控制流指令前恰好一次 `local.set` 或 `local.tee`，来源为 1..2^31-1 常量、已知参数/局部或已知的链式 tee；参数被写入、局部多次写入或赋值位于控制流之后时不声明上界 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `4a597887185b66e90e84f0e1171b72f4bfa909df7f0c4378b853eda0cbcc0cf7`（151 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c22_test.txt`（门禁输出）、`docs/evidence/gc_phase_c22_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c22_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C22 新增 `gc_run_known_global_values` 与 `gc_run_global_entry_value`，把 `gc_run_arg_window_effect` 的 `global.get` 记为净 +1，给 `gc_run_call_arguments` 增加全局值数组并读取索引立即数，在 `gc_run_propagate_params` 每轮构造一次全局值数组；改动 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`cmd/liwenfuel/gc_run.mbt` 与 `script/check.sh`，新增 `script/gc_phase_c22_test.py` 与 `script/gc_phase_c22_baseline_test.py`；Schema 文件、C21 契约与其余脚本不变。文件数从 149 变为 151，摘要整体变化。复算方式与 C2–C21 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C22 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C9–C21 契约不回归 | C21 契约 191/191、C20 契约 174/174、C19 契约 157/157、C18 契约 140/140、C17 契约 174/174、C16 契约 217/217、C15 契约 183/183、C14 契约 189/189、C13 契约 195/195、C12 契约 109/109、C11 契约 195/195、C10 契约 168/168、C9 契约 118/118、C8 契约 153/153、C7 契约 106/106、C6 契约 162/162、C5 契约 134/134、C4 契约 106/106 项通过 | 满足 |
| 单全局实参 | 不可变 i32 全局初始化为 6，`global.get 0` 传给单 i32 参数被调函数；3 次迭代成本 6 加根站点 2 得上界 8；V8 实际扣费 8 且 `status=passed` | 满足 |
| 双全局元组 | 两个不可变全局 (4,6) 组成双参数元组；被调函数用参数 1 作为步长 2 递增循环上界，3 次迭代得成本 6，加上根站点 2 得上界 8；实际扣费 8 | 满足 |
| 全局加常量算术 | `global.get 0`（4）与 `i32.const 2` 经 `i32.add` 得 6；上界 8、扣费 8，说明全局与 C21 算术同权 | 满足 |
| 可变全局 | 可变 i32 全局初始化为 6；窗口值未知，报告 `control-flow`/`loop-cycle`、`expected_charge=2`；运行期实参 6，实际扣费 8 | 满足 |
| 零值全局 | 不可变 i32 全局初始化为 0；0 不在已知值域，报告 `control-flow`/`loop-cycle`、`expected_charge=2`；运行期一轮循环，实际扣费 4 | 满足 |
| 导入全局（单测） | 带 `env.g` 导入全局的模块仅在 `moon test` 中分析：导入槽位保持未知，`global.get 0` 不传播 | 满足 |
| 预算与全局上界的关系 | 单全局夹具 `--fuel 1` 低于 `static_cost_total=4` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 双全局元组夹具 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C22 不改变 Schema；C22 契约测试 `script/gc_phase_c22_test.py` 106/106 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 5 个夹具的原模块与插桩模块共 10 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C21 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c22_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 全局值 | `src/gcprofile/gcrun.mbt` | 新增 `gc_run_known_global_values`：先按导入全局数压入未知槽位，再逐个解析定义全局条目 |
| 条目解析 | `src/gcprofile/gcrun.mbt` | 新增 `gc_run_global_entry_value`：只接受 `0x7F 0x00` 与 `0x41 <sleb32> 0x0B`，校验结尾与无尾随字节，值经 `gc_run_wrap_i32` 过滤 |
| 栈效果 | `src/gcprofile/gcrun.mbt` | `gc_run_arg_window_effect` 把 `global.get`（0x23）记为净 +1 |
| 正向解释 | `src/gcprofile/gcrun.mbt` | `gc_run_call_arguments` 增加全局值数组参数，读取 `Imm::Idx`，越界或非索引立即数压入未知 |
| 传播入口 | `src/gcprofile/gcrun.mbt` | `gc_run_propagate_params` 每轮构造一次全局值数组并传给每个直接调用点 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明已知不可变 i32 全局的 `global.get` 可作为窗口来源 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 6 项：单全局、双全局元组、全局加算术、可变全局、零值全局、导入全局；新增三个带全局/导入节的模块构造器；`src/gcprofile` 共 444 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c22_test.py`、`script/gc_phase_c22_baseline_test.py` | 前者复放 5 个夹具的插桩、单/双全局与全局算术正值、可变/零值全局负值、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 5 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c22_test`，输出写入 `docs/evidence/gc_phase_c22_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C22 只证明：在 `gc-restricted-1` 的转换指令夹具上，调用指令前的栈窗口可以把已知不可变 i32 全局常量与常量、已知局部、`local.set`/`local.tee` 和全部 i32 二元运算一起折叠成逐参数实参元组，并按 C19–C21 的元组规则传播。C22 不覆盖：

- 已知全局作为规范循环的初值或递增上界（当前只作为直接调用实参）；
- 可变全局、导入全局、`global.get` 或 `ref.*` 初始化的全局、非 i32 全局与 0/负值全局；
- 比较运算与 `i32.eqz`、调用结果、内存加载、块参数或栈上更早的值作为实参来源；
- 32 位环绕后落在 0、负值或大于 2^31-1 的算式结果；
- 参数被写入或调用方参数被写入的情形；
- 被导出、出现在元素段或被常量 `ref.func` 引用的函数体；
- i64/f32/f64/引用类型参数与混合类型元组；
- 调用环、递归、导入调用、不可枚举间接调用、`call_ref`/`return_call_ref` 与真实 MoonBit `wasm-gc` 产物；
- 逐调用边绑定权重与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 全局循环边界 | 已知不可变 i32 全局作为规范递减初值或递增上界 | 有全局值域、写入检查与循环终止度量，或明确保持 `loop-cycle` |
| 其余实参来源 | 调用结果、块参数与比较指令 | 有支配关系、求值顺序与值域证明，或明确保持 `loop-cycle` |
| 比较与零值 | `i32.eqz` 与比较指令作为 0/1 实参或循环条件 | 已知值域能同时表达 0 与 1，且不把 0 当作循环上界 |
| 混合类型元组 | i64/f32/f64/引用类型参数的逐槽已知值 | 有各类型的已知值域与规范化规则，或明确拒绝 |
| 间接入口 | 导出、元素段、`ref.func` 目标与 `call_ref` | 有入口实参域约束或明确拒绝 |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 函数引用调用 | `call_ref`、`return_call_ref` 的可枚举或成本身份目标 | Profile 放行具体引用类型且目标可枚举，或明确保持 `indirect-call` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C22 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C21 基线的关系

`gc-phase-c21-baseline-1` 冻结的是完整 i32 二元算术窗口、149 个源文件与源码摘要 `412ccd09…`。C22 给窗口增加已知不可变 i32 全局的 `global.get`，新增两个全局值辅助函数与一个参数，改动 CLI 帮助文本与 `script/check.sh`，新增 C22 契约与基线脚本，因此 C21 的源码摘要不再对应当前树；C21 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c22_baseline.txt` 为准。

C9–C21 的可枚举目标、`reachable-call-upper-bound`、非单位步长、直接调用边权重、尾调用、根参数上界、单值/元组参数传播、逐候选最大成本、`local.set`/`local.tee` 窗口与全部 i32 二元算术保持不变。C22 不重跑 Phase B 的 3438 个变异体，也不声称窗口规则改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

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
python3 script/gc_phase_c22_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c22_baseline_test.py
python3 script/gc_phase_c21_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c20_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c19_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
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

`gc_phase_c22_test.py` 与 `gc_phase_c22_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C22 契约的无上界夹具都选择会终止的循环；导入全局与不可实例化形态只做单测。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c22-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C22 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 单全局/双全局元组/全局算术夹具、可变全局或零值全局夹具的原模块/插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
