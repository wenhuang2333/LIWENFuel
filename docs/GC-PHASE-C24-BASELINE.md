# Wasm-GC Phase C C24 循环初值与上界表达式窗口基线

本文件冻结 `gc-phase-c24-baseline-1`：在 C22/C23 的已知值域之上，允许规范 i32 循环的递减初值或递增上界是一个纯 i32 表达式窗口。C7–C14 的循环识别形状不变，只是初值/上界那个单条指令的位置放宽为一段连续表达式：

- i32 递减：`<init-expr>; local.set L; loop … local.get L; const S; sub; tee L; br_if 0; end`；
- i32 递增：`i32.const 0; local.set L; loop … local.get L; const S; add; tee L; <bound-expr>; lt_u; br_if 0; end`；
- i64 递减与递增仍按 C8 的常量形状，不接受表达式。

表达式窗口从 `local.set` 前（递减初值）或 `lt_u` 前（递增上界）的最后一条指令向前按栈效果收集恰好一个值。只允许 `i32.const`、已知 `local.get`、已知不可变 i32 全局的 `global.get` 与 0x6A..0x78 的全部 i32 二元运算；`local.set`/`local.tee`、其他操作码、越界索引或无法闭合的窗口返回未知，循环保持 `loop-cycle`。窗口内不得读取循环计数器：初值窗口读取计数器会让计数器先被使用再写入，递增上界窗口读取计数器会让上界随迭代变化，两者都不再是常量终止度量。

窗口正向解释沿用 C21 的值域：`i32.const` 经 32 位环绕后只保留 1..2^31-1 的已知值，0、负值或大于 2^31-1 的常量记为未知；已知 `local.get` 与 `global.get` 只在 1..2^31-1 内贡献值；二元运算要求两个操作数都在 1..2^31-1，按 32 位环绕折叠，结果不在该范围时记为未知。因此零操作数、零结果与溢出都 fail-closed。唯一例外是递增循环的字面初值 `i32.const 0`：该形状按定义从 0 开始计数，仍被接受；表达式算出的 0 不被当作已知初值。

已知全局值域与 C22/C23 完全共用 `gc_run_known_global_values`：先为每个导入全局放未知槽位，再逐个解析定义全局条目；只有不可变 i32、单个 `i32.const 1..2^31-1` 初始化、无尾随字节的条目才贡献已知值。

`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状，报告仍为 `gc-run-report-v2` 的 32 个字段。C24 的边界规则如下：

- 初值/上界窗口从 `last` 向前按纯值栈效果确定首指令；窗口必须恰好产生一个值；
- 允许 `0x41`、已知 `0x20`、已知 `0x23` 与 `0x6A..0x78`；其他操作码（含 `0x21`、`0x22`）不进入窗口；
- 递增形状的计数器更新序列按窗口首指令回退定位，因此初值/上界表达式的长度不影响 `get`/`const S`/`add`/`tee` 的校验；
- 循环体内的计数器写入检查、间接调用检查与边权重规则沿用 C7–C23；
- 报告字段、枚举与默认 Profile 的关闭目录不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行表达式夹具。C24 契约在 V8 上核对实际扣费不超过声明的上界，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。可变全局、零值全局与 tee 初值夹具的循环都会终止，因此可以直接核对 fail-closed 形状下的实际扣费。

C24 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c23-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C24 冻结时的测量，自 2026-12-07 起取代 `gc-phase-c23-baseline-1`。C22/C23 的已知全局值、C20/C21 的全部 i32 二元算术、C19 的元组传播与 C7–C18 的循环族保持不变；C24 只新增规范 i32 循环初值/上界的表达式窗口。C23 的源码摘要不再表示当前行为，C23 文档与证据保留为历史测量。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c24-baseline-1` |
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
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可取自导出调用实参、单值/元组传播、入口直线段单次 `local.set`/`local.tee` 的 i32 局部、`global.get` 读取的已知不可变 i32 全局常量，或由这些来源与全部 i32 二元运算组成的纯表达式窗口（不写局部、不读计数器、结果为 1..2^31-1）；多值/多参数时逐个候选元组独立计算；i64 形状仍只接受常量 |
| 参数传播 | 被调函数至少有一个参数、全部参数为 i32、不在函数导出/元素段/常量 `ref.func` 声明集合中；实参由调用指令前的栈窗口求值：白名单 `i32.const`/`local.get`/已知不可变 i32 全局的 `global.get`/`local.set`/`local.tee` 与 0x6A..0x78 的全部 i32 二元运算，32 位环绕后只记录 1..2^31-1；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重，候选元组继续传给下游 |
| 局部传播 | 非参数 i32 局部在首个控制流指令前恰好一次 `local.set` 或 `local.tee`，来源为 1..2^31-1 常量、已知参数/局部或已知的链式 tee；参数被写入、局部多次写入或赋值位于控制流之后时不声明上界 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `52864d2342ffcc241942f14af7c0cc53dedc3972179be245ce02eaf08eca7e8c`（155 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c24_test.txt`（门禁输出）、`docs/evidence/gc_phase_c24_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c24_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C24 新增 `gc_run_loop_expression_start` 与 `gc_run_loop_expression_value`，把 `gc_run_loop_trip` 的 i32 初值与递增上界匹配改为表达式窗口，并按窗口首指令回退定位递增形状的计数器更新序列；改动 `src/gcprofile/gcrun.mbt`、`src/gcprofile/gcrun_test.mbt`、`cmd/liwenfuel/gc_run.mbt` 与 `script/check.sh`，新增 `script/gc_phase_c24_test.py` 与 `script/gc_phase_c24_baseline_test.py`；Schema 文件、C23 契约与其余脚本不变。文件数从 153 变为 155，摘要整体变化。复算方式与 C2–C23 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C24 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C9–C23 契约不回归 | C23 契约 89/89、C22 契约 106/106、C21 契约 191/191、C20 契约 174/174、C19 契约 157/157、C18 契约 140/140、C17 契约 174/174、C16 契约 217/217、C15 契约 183/183、C14 契约 189/189、C13 契约 195/195、C12 契约 109/109、C11 契约 195/195、C10 契约 168/168、C9 契约 118/118、C8 契约 153/153、C7 契约 106/106、C6 契约 162/162、C5 契约 134/134、C4 契约 106/106 项通过 | 满足 |
| 全局加常量初值 | 不可变 i32 全局初始化为 4，`global.get 0; i32.const 2; i32.add` 折叠为 6 并写入计数器，步长 2；3 次迭代得上界 6；V8 实际扣费 6 且 `status=passed` | 满足 |
| 全局除法上界 | 不可变 i32 全局初始化为 10，递增循环上界为 `global.get 0; i32.const 2; i32.div_u` 折叠的 5，步长 2；`ceil(5/2)=3` 次迭代得上界 6；实际扣费 6 | 满足 |
| 已知局部加常量上界 | 入口直线段赋值的局部为 5，上界为 `local.get 1; i32.const 1; i32.add` 折叠的 6，步长 2；3 次迭代得上界 6；实际扣费 6 | 满足 |
| 可变全局操作数 | 可变 i32 全局初始化为 6，上界表达式 `global.get 0; i32.const 2; i32.add` 因操作数未知而不折叠；报告 `control-flow`/`loop-cycle`、`expected_charge=2`；运行期上界 8、4 轮循环，实际扣费 8 | 满足 |
| 零值全局操作数 | 不可变 i32 全局初始化为 0，上界表达式 `global.get 0; i32.const 1; i32.add` 因零操作数不在已知值域而不折叠；报告 `control-flow`/`loop-cycle`、`expected_charge=2`；运行期上界 1、一轮循环，实际扣费 2 | 满足 |
| tee 初值 | 初值窗口的最后一条指令是 `local.tee`，不属于纯表达式；报告 `control-flow`/`loop-cycle`、`expected_charge=2`；运行期 3 轮循环，实际扣费 6 | 满足 |
| 计数器读取（单测） | 递增上界表达式读取计数器时仅在 `moon test` 中分析：窗口拒绝读取计数器，循环保持 `loop-cycle` | 满足 |
| 预算与表达式上界的关系 | 表达式初值夹具 `--fuel 1` 低于 `static_cost_total=2` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 全局除法上界夹具 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C24 不改变 Schema；C24 契约测试 `script/gc_phase_c24_test.py` 118/118 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 6 个夹具的原模块与插桩模块共 12 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C23 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c24_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 窗口定位 | `src/gcprofile/gcrun.mbt` | 新增 `gc_run_loop_expression_start`：从最后一条指令向前按纯值栈效果收集一个值，只允许 `0x41`/`0x20`/`0x23` 与 `0x6A..0x78`，其他操作码或无法闭合返回 -1 |
| 窗口求值 | `src/gcprofile/gcrun.mbt` | 新增 `gc_run_loop_expression_value`：正向解释窗口，常量与已知局部/全局值须在 1..2^31-1，二元运算经 `gc_run_i32_binop` 折叠，拒绝读取计数器 |
| 循环识别 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_trip` 的 i32 递减初值改为表达式窗口；递增上界改为表达式窗口，并按 `gc_run_loop_expression_start` 的首指令回退定位 `get`/`const S`/`add`/`tee`；`tee_index` 随之移动；字面 `i32.const 0` 仍作为递增初值 |
| 参数类型守卫 | `src/gcprofile/gcrun.mbt` | 表达式求值继续检查计数器局部类型、i64 形状仅接受 `0x42` 常量、步长仅接受常量 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明循环初值/上界接受纯 i32 表达式窗口 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 5 项：全局加常量初值、全局加常量上界、已知局部加常量上界、计数器读取上界、tee 初值；`src/gcprofile` 共 454 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c24_test.py`、`script/gc_phase_c24_baseline_test.py` | 前者复放 6 个夹具的插桩、表达式初值/上界正值、可变/零值/tee 负值、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 6 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c24_test`，输出写入 `docs/evidence/gc_phase_c24_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C24 只证明：在 `gc-restricted-1` 的转换指令夹具上，规范 i32 循环的递减初值或递增上界可以由一个纯 i32 表达式窗口折叠得出，并按 C7–C23 的循环规则计算上界。C24 不覆盖：

- 窗口内的 `local.set`/`local.tee`（写入会改变后续已知值，保持 `loop-cycle`）；
- 上界或初值读取循环计数器；
- 表达式算出的 0 或负值；递增形状只接受字面 `i32.const 0`；
- 循环步长的表达式（步长仍只接受常量）；
- i64 循环的表达式初值或上界；
- 可变全局、导入全局、`global.get` 或 `ref.*` 初始化的全局、非 i32 全局；
- 比较运算与 `i32.eqz`、调用结果、内存加载、块参数或栈上更早的值作为循环条件或实参来源；
- 参数被写入或调用方参数被写入的情形；
- 被导出、出现在元素段或被常量 `ref.func` 引用的函数体；
- i64/f32/f64/引用类型参数与混合类型元组；
- 调用环、递归、导入调用、不可枚举间接调用、`call_ref`/`return_call_ref` 与真实 MoonBit `wasm-gc` 产物；
- 逐调用边绑定权重与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 循环表达式写入 | 窗口内的 `local.set`/`local.tee` 与非计数器局部写入 | 有写入后的已知值重建规则与支配关系，或明确保持 `loop-cycle` |
| 其余实参来源 | 调用结果、块参数与比较指令 | 有支配关系、求值顺序与值域证明，或明确保持 `loop-cycle` |
| 比较与零值 | `i32.eqz` 与比较指令作为 0/1 实参或循环条件 | 已知值域能同时表达 0 与 1，且不把 0 当作循环上界 |
| 混合类型元组 | i64/f32/f64/引用类型参数的逐槽已知值 | 有各类型的已知值域与规范化规则，或明确拒绝 |
| 间接入口 | 导出、元素段、`ref.func` 目标与 `call_ref` | 有入口实参域约束或明确拒绝 |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 函数引用调用 | `call_ref`、`return_call_ref` 的可枚举或成本身份目标 | Profile 放行具体引用类型且目标可枚举，或明确保持 `indirect-call` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C24 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C23 基线的关系

`gc-phase-c23-baseline-1` 冻结的是 `global.get` 作为规范 i32 循环初值/上界、153 个源文件与源码摘要 `63f96d17…`。C24 把该位置扩展为纯 i32 表达式窗口，重构循环识别与递增形状的计数器序列定位，新增 C24 契约与基线脚本，因此 C23 的源码摘要不再对应当前树；C23 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c24_baseline.txt` 为准。

C7–C23 的四种规范循环形状、非单位步长、循环内直接/尾调用与可枚举间接调用边权重、根参数上界、单值/元组参数传播、逐候选最大成本、`local.set`/`local.tee` 实参窗口、全部 i32 二元算术与已知全局值域保持不变。C24 不重跑 Phase B 的 3438 个变异体，也不声称循环初值来源改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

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
python3 script/gc_phase_c24_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c24_baseline_test.py
python3 script/gc_phase_c23_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c22_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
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

`gc_phase_c24_test.py` 与 `gc_phase_c24_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C24 契约的无上界夹具都选择会终止的循环；计数器读取与不可实例化形态只做单测。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c24-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C24 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 表达式初值/表达式上界/已知局部上界/可变全局/零值全局/tee 初值夹具的原模块或插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
