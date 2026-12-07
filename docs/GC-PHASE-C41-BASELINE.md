# Wasm-GC Phase C C41 直线分支同值汇合基线

本文件冻结 `gc-phase-c41-baseline-1`：首个控制流指令是 void `if`，两臂均无嵌套控制流、调用或跳转，且两臂末对同一非参数局部的写入值相同，则汇合点采用该已知值。汇合后到首个 `loop` 之前的直线段继续按 C40 的写入规则更新局部状态；首个循环及其之后的任一写入使该局部保持未知，因为该写入可能不支配循环内的读取。两臂写入不同值或任一臂留下未知值时汇合点未知；参数任一次写入即失效。C40 的入口直线段多次写入规则在未识别出该汇合形状时保持不变。

C41 只放宽“汇合值”的来源，不改变循环形状、步长、比较操作码与成本模型：

- i32 递减：`<已知 i32 初值>; local.set L0; loop … local.get L0; i32.const S; i32.sub; local.tee L0; i32.eqz; i32.eqz; br_if 0; end`；
- i32 递增：`i32.const 0; local.set L0; loop … local.get L0; i32.const S; i32.add; local.tee L0; <已知 i32 上界表达式>; i32.lt_u; br_if 0; end`；
- i64 递减与递增沿用 C26–C40 的形状，初值与上界的已知值域为 0..2^63-1；
- 循环初值与上界的位置检查仍是 `value < 1L` / `init_i64 < 1L` / `bound_value < 1L`，0 在这些位置保持 `loop-cycle`。

参数规则：导出函数的 i32 参数由 `--arg` 绑定（0..2^31-1，函数体不写），i64 参数由 `--arg` 绑定（0..2^63-1，函数体不写）；C13–C19 的 i32 元组传播与 C37 的 i32/i64 混合元组传播都接受 0 分量。逐分量类型规则不变；入口直线段、分支臂、汇合后直线段或循环体内的任一次参数写入仍使参数未知。

`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状，报告仍为 `gc-run-report-v2` 的 32 个字段。C41 的边界规则如下：

- 汇合形状：首个控制流指令须为 `if`（0x04）且块类型为 void（0x40），恰有一个 `else`（0x05）与匹配的 `end`（0x0B）；两臂内不得出现 `block`/`loop`/`if`、调用、`br`/`br_if`/`br_table`/`return`、`br_on_null`/`br_on_non_null`；
- 汇合取值：两臂各自按指令顺序模拟局部写入；臂末同一局部的已知值相等时汇合值已知，否则未知；未写入的局部保留汇合前的值，因此“一臂写入 V、另一臂不写且原值也是 V”同样汇合为 V；
- 汇合之后：从 `end` 之后到首个 `loop` 之前的直线段继续按写入更新；首个 `loop` 及其之后的任一写入把该局部置为未知，不建模循环体写入后的支配关系；
- 回退规则：首个控制流不是该形状的 void `if`/`else`、两臂含控制流或汇合后不是直接进入首个 `loop` 时，按 C40 的规则处理，即首个控制流之后的任一写入使该局部未知；
- i32 右值：`i32.const`（0..2^31-1）、已知局部/参数的 `local.get` 与透传已知值的 `local.tee`；其他来源保持未知；
- i64 右值：C27–C40 的纯 i64 表达式窗口，可读取已知 i64/i32 局部、已知 i64/i32 全局、已知参数与 i64 二元运算/比较/扩展；臂内窗口写入规则沿用 C39；
- 参数：参数被任一次写入即失效，包括两臂与汇合后直线段内的写入；
- 已知值域：i32 为 0..2^31-1，i64 为 0..2^63-1；负值仍是未知，除数为 0 的除法/取余保持未知，乘法零操作数得 0；
- 循环位置：规范 i32 循环的初值或递增上界须落在 1..2^31-1，规范 i64 循环须落在 1..2^63-1；0 出现在这些位置时按 `loop-cycle` 拒绝；
- 调用实参窗口：`gc_run_call_arguments` 仍只接受唯一写入位于读取之前的非参数局部；分支臂与汇合值作为调用实参时保持未观测；
- 被调函数仍须不可导出、不在元素段声明集合中、也不被常量表达式里的 `ref.func` 引用；
- 循环步长仍只接受常量，计数器写入、间接调用与边权重规则沿用 C7–C40；
- 报告字段、枚举与默认 Profile 的关闭目录不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行同值汇合夹具。C41 契约在 V8 上核对实际扣费等于声明的上界，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。i32 汇合初值夹具在两臂都写 4 后递减循环执行 4 次，上界与扣费都是 8；i32 汇合上界夹具按步长 2 计数到 4 后退出，上界与扣费都是 4；i64 的两个对应夹具得上界与扣费 4/4。两臂异值的对照夹具保持 `loop-cycle`，运行时条件取假分支的 4，扣费 8；循环体内再次写入汇合局部的对照夹具保持 `loop-cycle`，运行时按已知初值 4 执行 4 次，i32 扣费 8、i64 扣费 4。

C41 只改分析器的入口分支汇合状态维护、注释与 CLI 帮助文本，不改变插桩布局、成本模型、Profile 或 Schema；C41 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c40-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C41 冻结时的测量，自 2026-12-07 起取代 `gc-phase-c40-baseline-1`。C40 的入口直线段多次写入、C39 的局部写入窗口、C38 的零值与比较、C37 的 i64 参数元组传播、C36 的 i64 有符号扩展、C35 的 i64 参数、C34 的 i64 旋转、C33 的 i32 参数叶子、C32 的 i32 二元算术、C31 的 i32 比较、C30 的 i32 叶子、C29 的 i64 比较窗口、C28 的已知 i64 局部来源、C27 的纯 i64 表达式窗口、C26 的 i64 全局来源、C25 的比较窗口、C24 的纯 i32 表达式窗口、C23 的 i32 全局循环边界、C22 的已知全局值、C20/C21 的全部 i32 二元算术、C19 的元组传播与 C7–C18 的循环族保持不变；C41 只把首个控制流的 void `if`/`else` 同值汇合纳入已知值来源。C40 的源码摘要不再表示当前行为，C40 文档与证据保留为历史测量。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c41-baseline-1` |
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
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可按 C12–C41 的实参、局部、i32 全局常量、表达式窗口、比较窗口与同值分支汇合取得，已知值域 0..2^31-1，但初值与上界位置仍须 1..2^31-1；i64 递减初值与 i64 递增上界可取自 `i64.const`、`i32.const`、已知不可变 i64/i32 全局、入口直线段多次写入或同值 `if`/`else` 汇合的已知 i64/i32 局部、已知 i32 参数（`--arg` 或调用点传播）、已知 i64 参数（`--arg` 或 C37 调用点传播，0..2^63-1）、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的扩展与 0xC2..0xC4 的 i64 有符号扩展组成的纯 i64 表达式窗口，初值与上界位置须 1..2^63-1；多值/多参数时逐个候选元组独立计算 |
| 参数传播 | 被调函数至少有一个参数、全部参数为整型（i32 或 i64）、不在函数导出/元素段/常量 `ref.func` 声明集合中；实参由调用指令前的类型化栈窗口求值：i32 槽位接受 `i32.const`/已知 i32 `local.get`/已知不可变 i32 全局的 `global.get`/0x6A..0x78 的全部 i32 二元运算与 0x45..0x4F 的比较，32 位环绕后记录 0..2^31-1；i64 槽位接受 `i64.const`/已知 i64 `local.get`/已知不可变 i64 全局的 `global.get`/0x7C..0x8A 的 i64 二元运算/0x51..0x5A 的 i64 比较/0xAC/0xAD 与 0xC2..0xC4 的扩展，记录 0..2^63-1；`local.set`/`local.tee` 按槽位弹出与压回，非参数局部的 `local.get` 只在其唯一写入位于读取之前时取用已知值；槽位类型须与参数类型一致；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重，候选元组继续传给下游 |
| 局部传播 | 非参数 i32 局部在入口直线段（首个控制流指令之前）可以写入多次：每次来源为 0..2^31-1 常量、已知参数/局部或透传已知值的 `local.tee`；未知写入把值置为未知，其后已知写入恢复，最后一次写入生效。C41 起，首个控制流若是 void `if`/`else` 且两臂均为直线型，臂末同值写入在汇合点生效，汇合后到首个 `loop` 前的直线段继续更新；首个循环及其之后的写入使该局部未知。i64 局部规则相同，值域 0..2^63-1，写入右值由 i64 表达式窗口求值。0 是已知值，但不是循环初值或上界 |
| i32 表达式窗口 | 白名单 `i32.const`、已知 i32 局部与已知 i32 参数的 `local.get`、已知不可变 i32 全局的 `global.get`、0x6A..0x78 的全部 i32 二元运算、0x45..0x4F 的 i32 比较；C39 起还可包含对非计数器 i32 局部的 `local.set`（0x21）与 `local.tee`（0x22）：写入值须为已知非负 i32，窗口内重建并在后续 `local.get` 读回；写入计数器 L、写入未知值后读取与该窗口外操作码保持 `loop-cycle`；循环初值与上界位置由调用方拒绝 0 |
| i64 表达式窗口 | 白名单 `i64.const`、`i32.const`、已知 i64 局部与已知 i32/i64 局部/i32/i64 参数（i32 来自 C12 的 `--arg` 绑定或 C13–C19 的已知元组传播，i64 来自 C35 的 `--arg` 绑定或 C37 的调用点传播）的 `local.get`、已知不可变 i64/i32 全局的 `global.get`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的 i32-to-i64 扩展与 0xC2..0xC4 的 i64 有符号扩展；求值维护 i32/i64 类型，i32 叶子、i32 算术与 i32/i64 比较产生 i32，扩展转回 i64，i64 二元运算只取 i64；i32 操作数与结果须在 0..2^31-1 且按 32 位环绕，i64 操作数与结果须在 0..2^63-1，加法/乘法先检查溢出，移位与旋转量取低 6 位，旋转结果按 64 位环绕，有符号扩展只折叠低 8/16/32 位为非负的结果；C39 起还可包含对非计数器 i32/i64 局部的 `local.set`/`local.tee`：窗口栈槽位携带类型，写入值与局部类型一致时重建并在后续 `local.get` 按该类型读回；写入计数器 L、局部类型不符、读取窗口内写入的未知值、参数写入、控制流之后的赋值、计数器读取、负值与溢出结果、除数为 0 的除法/取余与其他操作码保持未知；循环初值与上界位置由调用方拒绝 0 |
| 参数实参协议 | 位置实参与导出签名逐槽对应；i64 槽位在 V8 执行器前加 `i64:` 前缀并转换为 `BigInt`，wasm5 接收十进制文本；i32 槽位不加前缀 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `9a74f1cb360da4b5703e6511489f6cd04050c1b6fe11c7934ff5862208adc299`（189 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c41_test.txt`（门禁输出）、`docs/evidence/gc_phase_c41_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c41_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C41 在 `gcrun.mbt` 新增 `gc_run_if_merge_layout`、`gc_run_merge_write_i32`、`gc_run_merge_arm_i32`、`gc_run_merge_write_i64`、`gc_run_merge_arm_i64`，并在 `gc_run_known_local_values`、`gc_run_known_i64_local_values` 中识别首个 void `if`/`else`、模拟两臂、在汇合点取同值并更新汇合后到首个循环的直线段；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 纳入新契约，并新增 `script/gc_phase_c41_test.py` 与 `script/gc_phase_c41_baseline_test.py`；Schema 文件、既有契约与其余脚本不变。文件数从 187 变为 189，摘要整体变化。复算方式与 C2–C40 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C41 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C4–C40 契约不回归 | C40 契约 151/151、C39 契约 142/142、C38 契约 304/304、C37 契约 146/146、C36 契约 118/118、C35 契约 128/128、C34 契约 106/106、C33 契约 136/136、C32 契约 116/116、C31 契约 116/116、C30 契约 116/116、C29 契约 116/116、C28 契约 111/111、C27 契约 111/111、C26 契约 89/89、C25 契约 118/118、C24 契约 123/123、C23 契约 89/89、C22 契约 106/106、C21 契约 191/191、C20 契约 174/174、C19 契约 162/162、C18 契约 140/140、C17 契约 174/174、C16 契约 217/217、C15 契约 183/183、C14 契约 194/194、C13 契约 195/195、C12 契约 109/109、C11 契约 195/195、C10 契约 168/168、C9 契约 118/118、C8 契约 153/153、C7 契约 106/106、C6 契约 162/162、C5 契约 134/134、C4 契约 106/106 项通过 | 满足 |
| i32 同值汇合初值 | 两臂都写 4，汇合值作为递减初值，循环执行 4 次，`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 8 | 满足 |
| i32 同值汇合上界 | 两臂都写 4，递增循环按步长 2 计数到 4 后退出，上界与扣费都是 4 | 满足 |
| i64 同值汇合初值 | 两臂都写 4，递减循环按步长 2 执行 2 次，上界与扣费都是 4 | 满足 |
| i64 同值汇合上界 | 两臂都写 4，递增循环按步长 2 计数到 4 后退出，上界与扣费都是 4 | 满足 |
| 两臂异值 | i32 与 i64 对照夹具的两臂分别写入 2 与 4，汇合点未知，循环保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`expected_charge=2`；运行时取假分支写入的 4，扣费 8 与 4 | 满足 |
| 循环体内写入 | i32 与 i64 对照夹具在循环体内再次写入汇合局部，循环保持 `control-flow`/`loop-cycle`；运行时按汇合值 4 执行，扣费 8 与 4 | 满足 |
| 预算与上界的关系 | i32 汇合初值夹具 `--fuel 1` 低于 `static_cost_total=2` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | i32 汇合初值夹具 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C41 不改变 Schema；C41 契约测试 `script/gc_phase_c41_test.py` 151/151 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 8 个夹具的原模块与插桩模块共 16 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C40 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c41_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 分析器规则 | `src/gcprofile/gcrun.mbt` | 新增 `gc_run_if_merge_layout` 解析首个 void `if`/`else`/`end` 并拒绝嵌套控制流；`gc_run_merge_write_i32`、`gc_run_merge_arm_i32`、`gc_run_merge_write_i64`、`gc_run_merge_arm_i64` 按指令顺序模拟两臂写入；`gc_run_known_local_values` 与 `gc_run_known_i64_local_values` 在汇合点取两臂同值，更新汇合后到首个循环的直线段，并清除首个循环及其之后的写入；不满足形状时回退 C40 规则；头注释与函数注释同步 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明首个 void `if`/`else` 的同值汇合可作为循环初值/上界，异值与循环体内写入保持未知 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 8 项：i32 汇合初值、i32 汇合上界、i32 两臂异值、i32 循环体内写入、i64 汇合初值、i64 汇合上界、i64 两臂异值、i64 循环体内写入；`src/gcprofile` 共 567 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c41_test.py`、`script/gc_phase_c41_baseline_test.py` | 前者复放 8 个夹具的插桩、4 个有界汇合用例、4 个 fail-closed 对照、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 8 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c41_test`，输出写入 `docs/evidence/gc_phase_c41_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C41 只证明：在 `gc-restricted-1` 的转换指令夹具上，首个控制流指令若是 void `if`/`else` 且两臂为直线型，两臂末写入同一非参数局部的相同已知值时，汇合值可作为循环初值或上界；汇合后到首个循环的直线段继续更新，循环体及其后的写入使其未知。C41 不覆盖：

- 嵌套分支、多分支汇合、无 `else` 的 `if`、带结果值的块与循环体内的汇合；
- 循环体内写入后的支配关系与汇合后再次分支；
- 调用实参窗口内的多次写入或汇合值（`gc_run_call_arguments` 仍只接受唯一写入）；
- 直接/间接调用的 i64 结果作为已知值或循环初值/上界；
- 循环步长的表达式（步长仍只接受常量）；
- 负值与溢出结果的已知表示；
- 导入全局、可变全局、`global.get` 或 `ref.*` 初始化的全局；
- i32 循环的 i64 窗口或 i64 循环的 i32 窗口；
- 内存加载、块参数或栈上更早的值作为循环条件或实参来源；
- 被导出、出现在元素段或被常量 `ref.func` 引用的函数体作为参数传播目标；
- f32/f64/v128/引用类型参数，以及包含非整型的混合元组；
- 调用环、递归、导入调用、不可枚举间接调用、`call_ref`/`return_call_ref` 与真实 MoonBit `wasm-gc` 产物；
- 逐调用边绑定权重与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 多分支汇合 | 嵌套 `if`、无 `else` 的 `if`、`block` 汇合与多级同值汇合 | 有逐汇合点的同值证明与执行顺序证明，或明确保持 `loop-cycle` |
| 循环体内支配关系 | 循环体内写入后仍支配读取的已知值 | 有循环体内的支配证明与终值一致性，或明确保持未知 |
| 调用实参汇合 | 分支臂或汇合值作为直接调用实参、多写入局部实参 | 实参窗口按汇合状态求值，或明确保持未观测 |
| 非整数类型元组 | f32/f64/v128/引用类型参数的逐槽传播 | 有各类型的已知值域与规范化规则，或明确拒绝 |
| i64 调用结果 | 直接/间接调用的 i64 结果作为已知值或循环初值/上界 | 有被调函数返回值域与调用上下文证明，或明确保持 `loop-cycle` |
| 间接入口 | 导出、元素段、`ref.func` 目标与 `call_ref` | 有入口实参域约束或明确拒绝 |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 函数引用调用 | `call_ref`、`return_call_ref` 的可枚举或成本身份目标 | Profile 放行具体引用类型且目标可枚举，或明确保持 `indirect-call` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C41 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C40 基线的关系

`gc-phase-c40-baseline-1` 冻结的是入口直线段多次写入、187 个源文件与源码摘要 `7593aea0…`。C41 把已知局部值的来源从“入口直线段”扩展到“首个 void `if`/`else` 的两臂同值汇合”，新增 C41 契约与基线脚本，因此 C40 的源码摘要不再对应当前树；C40 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c41_baseline.txt` 为准。

C7–C40 的四种规范循环形状、非单位步长、循环内直接/尾调用与可枚举间接调用边权重、根参数上界、单值/元组参数传播、逐候选最大成本、`local.set`/`local.tee` 实参窗口、全部 i32 二元算术、已知 i32 全局值域、纯 i32 表达式窗口、比较窗口、已知 i64 全局来源、纯 i64 表达式窗口、已知 i64 局部、i64 比较、i32 叶子、i32 比较、i32 二元算术、i32 参数叶子、i64 旋转、i64 参数、i64 有符号扩展、已知值域 0、假比较/`eqz` 折叠、窗口内局部写入与入口直线段多次写入保持不变。C41 不重跑 Phase B 的 3438 个变异体，也不声称扩展改变默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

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
python3 script/gc_phase_c41_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c41_baseline_test.py
python3 script/gc_phase_c40_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c41_test.py` 与 `gc_phase_c41_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C41 契约的条件固定为 `i32.const 0`，运行时执行 `else` 臂；两臂写入相同值使分析结果与运行路径一致，异值对照则取 `else` 臂的值计算实际扣费。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c41-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C41 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 8 个夹具的原模块或插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
