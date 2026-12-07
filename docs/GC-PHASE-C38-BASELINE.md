# Wasm-GC Phase C C38 零值与比较基线

本文件冻结 `gc-phase-c38-baseline-1`：已知值域从正整数扩展到包含 0。`i32.const 0`/`i64.const 0`、零值初始化的不可变全局、入口直线段写入 0 的已知局部、零值 `--arg` 实参与实参窗口里的 0 槽位都是已知值；i32/i64 比较为真折叠为 1、为假折叠为 0，`i32.eqz` 对已知 0 得 1、对已知正数得 0，`i64.eqz` 同理。0 可以参与比较、算术与直接调用点的元组传播，但仍不是循环初值或递增上界：0 落在这些位置时按 `loop-cycle` 拒绝。C8/C10 的循环形状、步长与比较操作码不变：

- i32 递减：`<已知 i32 初值>; local.set L0; loop … local.get L0; i32.const S; i32.sub; local.tee L0; i32.eqz; i32.eqz; br_if 0; end`；
- i32 递增：`i32.const 0; local.set L0; loop … local.get L0; i32.const S; i32.add; local.tee L0; <已知 i32 上界表达式>; i32.lt_u; br_if 0; end`；
- i64 递减与递增沿用 C26–C37 的形状，初值与上界的已知值域扩展为 0..2^63-1；
- 循环初值与上界的位置检查仍是 `value < 1L` / `init_i64 < 1L` / `bound_value < 1L`，0 在这些位置保持 `loop-cycle`。

参数规则：导出函数的 i32 参数由 `--arg` 绑定（0..2^31-1，函数体不写），i64 参数由 `--arg` 绑定（0..2^63-1，函数体不写）；C13–C19 的 i32 元组传播与 C37 的 i32/i64 混合元组传播都接受 0 分量。逐分量类型规则不变。

`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状，报告仍为 `gc-run-report-v2` 的 32 个字段。C38 的边界规则如下：

- 已知值域：i32 为 0..2^31-1，i64 为 0..2^63-1；负值仍是未知，`-1L` 保持未知哨兵语义。`i64.const -1`（全 1 位模式）与哨兵冲突，保持保守未知；
- 比较：0x45..0x4F 的 i32 比较与 0x51..0x5A 的 i64 比较在操作数都已知且非负时为真得 1、为假得 0；`i32.eqz` 对已知 0 得 1、对已知正数得 0，`i64.eqz` 同理；
- i32 二元运算：操作数须在 0..2^31-1；加法、减法、乘法按 32 位环绕后只保留 0..2^31-1；除数为 0 的 `i32.div_s`/`i32.div_u`/`i32.rem_s`/`i32.rem_u` 保持未知；乘以 0 得已知 0；
- i64 二元运算：操作数须在 0..2^63-1；加法、减法、乘法先检查溢出，结果须在 0..2^63-1；除数为 0 的除法/取余保持未知；乘以 0 得已知 0；移位与旋转量取低 6 位，旋转结果按 64 位环绕后须在 0..2^63-1；
- 有符号扩展：`i64.extend8_s`/`i64.extend16_s`/`i64.extend32_s` 对已知 0 得 0，其余只折叠低 8/16/32 位为非负的结果；
- 循环位置：规范 i32 循环的初值或递增上界须落在 1..2^31-1，规范 i64 循环须落在 1..2^63-1；0 出现在这些位置时按 `loop-cycle` 拒绝。i32 递减计数器的 `zero_init` 特例保留：初值 0 在运行时对应 `count < 1` 的立即终止，分析仍不声明上界；
- 实参窗口与元组传播：槽位值按上述 0.. 值域接受，`local.set`/`local.tee` 按槽位弹出与压回，非参数局部的 `local.get` 仍只在其唯一写入位于读取之前时取用已知值；
- 被调函数仍须不可导出、不在元素段声明集合中、也不被常量表达式里的 `ref.func` 引用；
- 循环步长仍只接受常量，计数器写入、间接调用与边权重规则沿用 C7–C37；
- 报告字段、枚举与默认 Profile 的关闭目录不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行零值夹具。C38 契约在 V8 上核对实际扣费等于声明的上界，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。零值实参夹具的被调函数使用递增上界 `参数 + 1`，运行时上界为 1，循环只执行一次，实际扣费 4；零值中间的递减夹具与带零分量的元组按步长 2 计 2 次或 3 次迭代，实际扣费 6；0 直接作为上界的三个对照夹具与写入参数对照夹具保持 `loop-cycle`。

C38 只改分析器的已知值域、比较/`eqz` 折叠、二元运算零值处理与注释、CLI 帮助文本，不改变插桩布局、成本模型、Profile 或 Schema；C38 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c37-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C38 冻结时的测量，自 2026-12-07 起取代 `gc-phase-c37-baseline-1`。C37 的 i64 参数元组传播、C36 的 i64 有符号扩展、C35 的 i64 参数、C34 的 i64 旋转、C33 的 i32 参数叶子、C32 的 i32 二元算术、C31 的 i32 比较、C30 的 i32 叶子、C29 的 i64 比较窗口、C28 的已知 i64 局部来源、C27 的纯 i64 表达式窗口、C26 的 i64 全局来源、C25 的比较窗口、C24 的纯 i32 表达式窗口、C23 的 i32 全局循环边界、C22 的已知全局值、C20/C21 的全部 i32 二元算术、C19 的元组传播与 C7–C18 的循环族保持不变；C38 只把已知值域扩展到 0、把比较与 `eqz` 补成 0/1 值。C37 的源码摘要不再表示当前行为，C37 文档与证据保留为历史测量。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c38-baseline-1` |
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
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可按 C12–C38 的实参、局部、i32 全局常量、表达式窗口与比较窗口取得，已知值域 0..2^31-1，但初值与上界位置仍须 1..2^31-1；i64 递减初值与 i64 递增上界可取自 `i64.const`、`i32.const`、已知不可变 i64/i32 全局、入口直线段单次赋值的已知 i64/i32 局部、已知 i32 参数（`--arg` 或调用点传播）、已知 i64 参数（`--arg` 或 C37 调用点传播，0..2^63-1）、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的扩展与 0xC2..0xC4 的 i64 有符号扩展组成的纯 i64 表达式窗口，初值与上界位置须 1..2^63-1；多值/多参数时逐个候选元组独立计算 |
| 参数传播 | 被调函数至少有一个参数、全部参数为整型（i32 或 i64）、不在函数导出/元素段/常量 `ref.func` 声明集合中；实参由调用指令前的类型化栈窗口求值：i32 槽位接受 `i32.const`/已知 i32 `local.get`/已知不可变 i32 全局的 `global.get`/0x6A..0x78 的全部 i32 二元运算与 0x45..0x4F 的比较，32 位环绕后记录 0..2^31-1；i64 槽位接受 `i64.const`/已知 i64 `local.get`/已知不可变 i64 全局的 `global.get`/0x7C..0x8A 的 i64 二元运算/0x51..0x5A 的 i64 比较/0xAC/0xAD 与 0xC2..0xC4 的扩展，记录 0..2^63-1；`local.set`/`local.tee` 按槽位弹出与压回，非参数局部的 `local.get` 只在其唯一写入位于读取之前时取用已知值；槽位类型须与参数类型一致；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重，候选元组继续传给下游 |
| 局部传播 | 非参数 i32 局部在首个控制流指令前恰好一次 `local.set` 或 `local.tee`，来源为 0..2^31-1 常量、已知参数/局部、已知的链式 tee、比较或 i32 二元算术；参数被写入、局部多次写入或赋值位于控制流之后时不声明上界；i64 局部的规则相同，值域 0..2^63-1，来源还包括 i64 表达式窗口。0 是已知值，但不是循环初值或上界 |
| i64 表达式窗口 | 白名单 `i64.const`、`i32.const`、已知 i64 局部与已知 i32/i64 局部/i32/i64 参数（i32 来自 C12 的 `--arg` 绑定或 C13–C19 的已知元组传播，i64 来自 C35 的 `--arg` 绑定或 C37 的调用点传播）的 `local.get`、已知不可变 i64/i32 全局的 `global.get`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的 i32-to-i64 扩展与 0xC2..0xC4 的 i64 有符号扩展；求值维护 i32/i64 类型，i32 叶子、i32 算术与 i32/i64 比较产生 i32，扩展转回 i64，i64 二元运算只取 i64；i32 操作数与结果须在 0..2^31-1 且按 32 位环绕，i64 操作数与结果须在 0..2^63-1，加法/乘法先检查溢出，移位与旋转量取低 6 位，旋转结果按 64 位环绕，有符号扩展只折叠低 8/16/32 位为非负的结果；参数写入、多次写入、控制流之后的赋值、计数器读取、负值与溢出结果、除数为 0 的除法/取余、`local.set`/`local.tee` 与其他操作码保持未知；循环初值与上界位置由调用方拒绝 0 |
| 参数实参协议 | 位置实参与导出签名逐槽对应；i64 槽位在 V8 执行器前加 `i64:` 前缀并转换为 `BigInt`，wasm5 接收十进制文本；i32 槽位不加前缀 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `fd647ce352f6e46b105ee652c2205776363f26a946bea99aa9e5b6e11a396a04`（183 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c38_test.txt`（门禁输出）、`docs/evidence/gc_phase_c38_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c38_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C38 在 `gcrun.mbt` 把 `gc_run_wrap_i32`、`gc_run_global_entry_value`、`gc_run_i64_global_entry_value`、`gc_run_rotl_i64`/`gc_run_rotr_i64`、`gc_run_i64_sign_extend`、`gc_run_known_global_values`、`gc_run_known_i64_global_values`、`gc_run_known_params`、`gc_run_value_at`、`gc_run_known_local_values`、`gc_run_known_i64_local_values` 的接受域从 `>= 1L` 放宽到 `>= 0L`；`gc_run_i32_binop`/`gc_run_i64_binop` 的操作数守卫改为 `< 0L` 并为除数为 0 返回未知、为乘法零操作数返回 0；`gc_run_i32_compare`/`gc_run_i64_compare` 为假返回 0；`gc_run_loop_expression_value`/`gc_run_i64_expression_value` 加入 `i32.eqz`/`i64.eqz` 折叠；`gc_run_call_arguments` 与 `gc_run_propagate_params` 接受零值槽位但拒绝负值；`gc_run_loop_trip`、`gc_run_loop_expression_value` 的调用方与 `gc_run_shape_with_args` 的 `axis` 检查仍以 `< 1L` 拒绝循环位置上的 0。`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 纳入新契约，并新增 `script/gc_phase_c38_test.py` 与 `script/gc_phase_c38_baseline_test.py`；Schema 文件、C37 契约（仅零值实参期望随 C38 更新）与其余脚本不变。文件数从 181 变为 183，摘要整体变化。复算方式与 C2–C37 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C38 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C4–C37 契约不回归 | C37 契约 146/146（零值 i64 实参自 C38 起得上界 4、扣费 4）、C36 契约 118/118、C35 契约 128/128、C34 契约 106/106、C33 契约 136/136、C32 契约 116/116、C31 契约 116/116、C30 契约 116/116、C29 契约 116/116、C28 契约 106/106、C27 契约 111/111、C26 契约 89/89、C25 契约 118/118、C24 契约 123/123、C23 契约 89/89、C22 契约 106/106、C21 契约 191/191、C20 契约 174/174、C19 契约 162/162、C18 契约 140/140、C17 契约 174/174、C16 契约 217/217、C15 契约 183/183、C14 契约 189/189、C13 契约 195/195、C12 契约 109/109、C11 契约 195/195、C10 契约 168/168、C9 契约 118/118、C8 契约 153/153、C7 契约 106/106、C6 契约 162/162、C5 契约 134/134、C4 契约 106/106 项通过；零值期望更新后 C24/C29/C30/C31/C32/C33/C35 的旧“零值保持 loop-cycle”夹具改为有界期望 | 满足 |
| 零值中间 | 根以 `i32.const 0; i32.const 4; i32.add` 求值实参 4，调用步长 2 的递减被调函数，2 次迭代，总上界 6，V8 实际扣费 6 且 `status=passed` | 满足 |
| 零值实参到递增上界 | 根以 `i32.const 0` 调用递增被调函数（上界为参数加一），运行时上界 1，循环执行一次，总上界 4、扣费 4 | 满足 |
| 假比较折叠 | 根以 `i32.const 5; i32.const 3; i32.lt_u` 折叠出 0，同一递增被调函数得上界 4、扣费 4 | 满足 |
| `i32.eqz` 折叠 | `i32.const 0; i32.eqz` 得 1，`i32.const 4; i32.eqz` 得 0，两者进入递增被调函数都得总上界 4、扣费 4 | 满足 |
| 零值第二槽位 | 根以 `i32.const 4; i32.const 0` 调用 `(i32, i32)->i32` 的递减被调函数，元组 `[4, 0]` 逐槽传播，总上界 6、扣费 6 | 满足 |
| 零值局部与根参数 | 入口直线段写入 0 的局部加 4、`--arg 0` 加 4 都折叠为已知 4，递减被调函数总上界 6、扣费 6 | 满足 |
| 零值不可变全局 | 零值初始化的不可变 i32 全局加 4 折叠为已知 4，递减被调函数总上界 6、扣费 6 | 满足 |
| i64 零值 | `i64.const 0` 实参、`i64.const 0; i64.const 3; i64.add` 与零值 i64 局部加 3 都进入 i64 递增被调函数，得上界 4/6/6 与扣费 4/6/6；`i64.const 4; i64.eqz` 得 0 进入 i32 递增被调函数，得上界 4、扣费 4 | 满足 |
| 0 不是循环界 | `i32.const 0`、假比较与零值全局分别直接作为递增被调函数的循环上界时，报告 `control-flow`/`loop-cycle`、`expected_charge=2`，运行时仍终止、实际扣费 4；写入参数的对照夹具保持 `loop-cycle`、扣费 8 | 满足 |
| 预算与上界的关系 | 零值中间夹具 `--fuel 1` 低于 `static_cost_total=4` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 零值实参夹具 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C38 不改变 Schema；C38 契约测试 `script/gc_phase_c38_test.py` 304/304 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 17 个夹具的原模块与插桩模块共 34 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C37 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c38_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 分析器规则 | `src/gcprofile/gcrun.mbt` | 已知值域接受 0：常量叶子、零值全局、入口直线段零值局部、零值参数与零值槽位；i32/i64 比较为真得 1、为假得 0，`i32.eqz`/`i64.eqz` 对已知 0 得 1、对已知正数得 0；i32/i64 二元运算为除数为 0 返回未知、乘法零操作数返回 0；旋转与有符号扩展接受 0；循环初值与上界位置仍以 `< 1L` 拒绝 0；头注释与求值器注释同步 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明已知值域为 0..2^31-1 / 0..2^63-1，0 可以参与比较、算术与元组传播，但循环初值或递增上界仍须为正值 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 8 项旧“零值保持未知”单测改为 C38 有界期望，新增 6 项：零值第二槽位、零值局部加常量、零值根参数加常量、零值 `i64.eqz` 折叠为 1、零值 i64 局部加常量、零值递增上界仍 `loop-cycle`；`src/gcprofile` 共 545 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c38_test.py`、`script/gc_phase_c38_baseline_test.py` | 前者复放 17 个夹具的插桩、13 个有界零值用例、4 个 fail-closed 对照、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 17 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c38_test`，输出写入 `docs/evidence/gc_phase_c38_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C38 只证明：在 `gc-restricted-1` 的转换指令夹具上，已知值域可以同时表达 0 与 1，假比较与 `eqz` 折叠出的 0 可以参与算术、比较与直接调用点的元组传播，而 0 不会被当作循环初值或上界。C38 不覆盖：

- i64 窗口内的 `local.set`/`local.tee`、计数器读取与调用结果；
- 多次写入但各次同值的局部、支配关系与分支汇合后的已知值；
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
| 非整数类型元组 | f32/f64/v128/引用类型参数的逐槽传播 | 有各类型的已知值域与规范化规则，或明确拒绝 |
| 局部写入窗口 | 窗口内的 `local.set`/`local.tee` 与非计数器局部写入 | 有写入后的已知值重建规则与支配关系，或明确保持 `loop-cycle` |
| 支配关系 | 多次写入、分支汇合与循环体内写入后的已知值 | 有支配关系与执行顺序证明，或明确保持 `loop-cycle` |
| i64 调用结果 | 直接/间接调用的 i64 结果作为已知值或循环初值/上界 | 有被调函数返回值域与调用上下文证明，或明确保持 `loop-cycle` |
| 间接入口 | 导出、元素段、`ref.func` 目标与 `call_ref` | 有入口实参域约束或明确拒绝 |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 函数引用调用 | `call_ref`、`return_call_ref` 的可枚举或成本身份目标 | Profile 放行具体引用类型且目标可枚举，或明确保持 `indirect-call` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C38 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C37 基线的关系

`gc-phase-c37-baseline-1` 冻结的是 i64 参数元组传播、181 个源文件与源码摘要 `35198ea9…`。C38 把已知值域扩展到 0、把假比较与 `eqz` 补成 0/1 值，新增 C38 契约与基线脚本，因此 C37 的源码摘要不再对应当前树；C37 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c38_baseline.txt` 为准。

C7–C37 的四种规范循环形状、非单位步长、循环内直接/尾调用与可枚举间接调用边权重、根参数上界、单值/元组参数传播、逐候选最大成本、`local.set`/`local.tee` 实参窗口、全部 i32 二元算术、已知 i32 全局值域、纯 i32 表达式窗口、比较窗口、已知 i64 全局来源、纯 i64 表达式窗口、已知 i64 局部、i64 比较、i32 叶子、i32 比较、i32 二元算术、i32 参数叶子、i64 旋转（0 操作数与 0 旋转量在 C38 起为已知 0）、i64 参数与 i64 有符号扩展保持不变。C38 不重跑 Phase B 的 3438 个变异体，也不声称扩展改变默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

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
python3 script/gc_phase_c38_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c38_baseline_test.py
python3 script/gc_phase_c37_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c38_test.py` 与 `gc_phase_c38_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C38 契约的零值实参夹具使用递增上界 `参数 + 1`，运行时只执行一次；`i64.eqz` 夹具经 `i64.const 4; i64.eqz` 得 0，进入 i32 递增被调函数。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c38-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C38 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 13 个有界零值夹具、4 个 fail-closed 对照夹具的原模块或插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
