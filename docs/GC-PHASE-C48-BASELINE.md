# Wasm-GC Phase C C48 纯 i64 表达式调用结果基线

本文件冻结 `gc-phase-c48-baseline-1`：零参数、结果类型恰为一个 `i64` 的直接 `call`（0x10），其函数体可以是一条覆盖全体的纯 i64 表达式，而不再只接受 `i64.const C; end`。表达式按 C27–C44 的 i64 表达式窗口求值：常量、已知不可变 i32/i64 全局、窗口内 `local.set`/`local.tee` 写入的已知局部、i32/i64 二元运算与比较、0xAC/0xAD 的 i32-to-i64 扩展与 0xC2..0xC4 的 i64 有符号扩展都可以折叠，结果须非负。函数体内的直接调用、表达式之外的指令、未写局部、带参数、多结果与非 i64 结果保持未观测。

C48 只扩展“直接 i64 调用结果的函数体形状”，不改变循环形状、步长、比较操作码与成本模型：

- i32 递减：`<已知 i32 初值>; local.set L0; loop … local.get L0; i32.const S; i32.sub; local.tee L0; i32.eqz; i32.eqz; br_if 0; end`；
- i32 递增：`i32.const 0; local.set L0; loop … local.get L0; i32.const S; i32.add; local.tee L0; <已知 i32 上界表达式>; i32.lt_u; br_if 0; end`；
- i64 递减与递增沿用 C26–C47 的形状，初值与上界的已知值域为 0..2^63-1；
- 循环初值与上界的位置检查仍是 `value < 1L` / `init_i64 < 1L` / `bound_value < 1L`，0 在这些位置保持 `loop-cycle`。

C48 的判定由 `gc_run_direct_i64_results` 完成：数组按绝对函数索引排列，导入函数各占一个 -1 占位。对每个函数体，先要求类型恰为零参数、单 `i64` 结果，且最后一条指令是函数 `end`；再以空结果表调用 `gc_run_i64_expression_start`，从末指令之前的 `last` 向前收集，起点必须为 0，即表达式恰好覆盖 `0..last` 的全部指令。满足形状后按局部类型表建立 -1 的 i32/i64 局部初值，以 `forbidden_local = -1` 调用 `gc_run_i64_expression_value` 求值；空结果表使任何 0x10 在扫描与求值两处都失败，因此函数体内的直接调用保持未知，不会引入函数间结果依赖或递归。`gc_run_propagate_params` 与分支形状的计算点都把已知全局表传给该函数；求值结果非负才写入摘要。

`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状，报告仍为 `gc-run-report-v2` 的 32 个字段。C48 的边界规则如下：

- 函数体形状：必须是覆盖全体的单条表达式；表达式之前的指令（包括 dead code）、`drop` 或其他栈调整使函数体保持未观测；
- 表达式叶子：`i64.const` 与 `i32.const`、已知不可变 i32/i64 全局的 `global.get`、窗口内已写入局部的 `local.get`；未写局部、参数、可变/导入全局与非常量初始化保持未知；
- 窗口写入：`local.set`/`local.tee` 可位于表达式内部，写入值须与局部类型一致并在窗口内重建；写入未知值后读取该局部保持未知；
- 运算与扩展：0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的比较、0xAC/0xAD 与 0xC2..0xC4 的扩展；零除数、溢出、移位/旋转异常与有符号扩展为负的结果保持未知；
- 结果值域：只有非负结果进入摘要；0 是已知调用结果（C38），但作为规范循环初值或上界位置时仍由循环分析按未知拒绝；
- 函数体内的调用：任何直接调用都使该函数体的结果保持未知；调用结果之间的组合留待后续切片；
- 使用位置：C48 的结果仍只进入 i64 表达式窗口与直接调用实参槽；循环初值与上界表达式窗口继续传空结果表，不接收调用结果；
- 报告字段、枚举、默认 Profile、插桩布局、成本模型与 Schema 不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C48 夹具。C48 契约在 V8 上核对实际扣费等于声明的上界或对照夹具的实测扣费，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。调用方循环从 4 开始、每轮减 2，共执行 2 次；被调函数从实参开始每轮减 2，实参 4 时执行 2 次。i64 加法 `i64.const 4; i64.const 0; i64.add`、i32 扩展 `i32.const 4; i64.extend_i32_u`、`local.tee` 表达式、不可变 i64 全局四只正例得上界与扣费 4；比较经 `i64.extend_i32_u` 折叠为 1、步长 1 的被调函数执行 1 次，得上界与扣费 2。未写局部（运行期返回 2）、表达式前指令（返回 4）、函数体内直接调用（返回 4）与可变全局（返回 4）四只对照保持 `control-flow`/`loop-cycle`、`bound_kind=none` 与 `expected_charge=0`，实际扣费分别 2/4/4/4。正例夹具在 `--fuel 1` 低于 `static_cost_total=2` 时报告 `expected-difference`、计量 `fuel_exhausted`、扣费 2 并记录一条预期差异。

C48 只改分析器的直接 i64 调用结果、注释与 CLI 帮助文本，不改变插桩布局、成本模型、Profile 或 Schema；C48 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c47-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C48 冻结时的测量，自 2026-12-07 起取代 `gc-phase-c47-baseline-1`。C47 的循环体嵌套汇合、C46 的循环体同值汇合、C45 的循环体直线前缀实参、C44 的零参数 i64 常量调用结果、C43 的入口写入与分支汇合实参、C42 的无 `else` 同值合并与链式汇合、C41 的带 `else` 直线同值汇合、C40 的入口直线段多次写入、C39 的局部写入窗口、C38 的零值与比较、C37 的 i64 参数元组传播、C36 的 i64 有符号扩展、C35 的 i64 参数、C34 的 i64 旋转、C33 的 i32 参数叶子、C32 的 i32 二元算术、C31 的 i32 比较、C30 的 i32 叶子、C29 的 i64 比较窗口、C28 的已知 i64 局部来源、C27 的纯 i64 表达式窗口、C26 的 i64 全局来源、C25 的比较窗口、C24 的纯 i32 表达式窗口、C23 的 i32 全局循环边界、C22 的已知全局值、C20/C21 的全部 i32 二元算术、C19 的元组传播与 C7–C18 的循环族保持不变；C48 只把单条纯 i64 表达式函数体纳入直接调用结果的已知识别。C47 的源码摘要不再表示当前行为，C47 文档与证据保留为历史测量。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c48-baseline-1` |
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
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可按 C12–C47 的实参、局部、i32 全局常量、表达式窗口、比较窗口、带 `else` 的同值汇合与无 `else`/链式汇合取得，已知值域 0..2^31-1，但初值与上界位置仍须 1..2^31-1；i64 递减初值与 i64 递增上界可取自 `i64.const`、`i32.const`、已知不可变 i64/i32 全局、入口直线段多次写入或 C41/C42 汇合的已知 i64/i32 局部、已知 i32 参数（`--arg` 或调用点传播）、已知 i64 参数（`--arg` 或 C37 调用点传播，0..2^63-1）、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的扩展与 0xC2..0xC4 的 i64 有符号扩展组成的纯 i64 表达式窗口，初值与上界位置须 1..2^63-1；C44/C48 的已知调用结果、C45 的循环体直线前缀实参、C46 的循环体同值汇合与 C47 的嵌套汇合不进入这两个位置；多值/多参数时逐个候选元组独立计算 |
| 参数传播 | 被调函数至少有一个参数、全部参数为整型（i32 或 i64）、不在函数导出/元素段/常量 `ref.func` 声明集合中；实参由调用指令前的类型化栈窗口求值：i32 槽位接受 `i32.const`/已知 i32 `local.get`/已知不可变 i32 全局的 `global.get`/0x6A..0x78 的全部 i32 二元运算与 0x45..0x4F 的比较，32 位环绕后记录 0..2^31-1；i64 槽位接受 `i64.const`/已知 i64 `local.get`/已知不可变 i64 全局的 `global.get`/0x7C..0x8A 的 i64 二元运算/0x51..0x5A 的 i64 比较/0xAC/0xAD 与 0xC2..0xC4 的扩展/C44 零参数常量或 C48 纯表达式函数体的直接调用结果，记录 0..2^63-1；`local.set`/`local.tee` 按槽位弹出与压回，非参数局部的 `local.get` 只要求最后一次写入位于读取之前（C43 起入口直线段多次写入与 C41/C42 汇合值可用，直接 `call` 不重置调用方局部；C45 起循环体内直接调用点读取最内层循环头到调用的直线前缀写入，C46/C47 起该前缀中的嵌套 void `if`/`else` 按同值汇合恢复）；槽位类型须与参数类型一致；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重，候选元组继续传给下游 |
| 局部传播 | 非参数 i32 局部在入口直线段（首个控制流指令之前）可以写入多次：每次来源为 0..2^31-1 常量、已知参数/局部或透传已知值的 `local.tee`；未知写入把值置为未知，其后已知写入恢复，最后一次写入生效。C41 起，首个控制流若是 void `if`/`else` 且两臂均为直线型，臂末同值写入在汇合点生效；C42 起无 `else` 的 void `if` 只有 then 臂写入分支前相同已知值才合并，首个循环前连续的 void `if`/`else` 可以链式生效；各级汇合后到下一个控制流前的直线段继续更新；首个循环及其之后的写入使该局部未知。C43 起入口扫描把直接 `call` 视为直线型，尾调用、间接调用、函数引用调用与其他控制流仍是屏障。C44/C48 起零参数 i64 直接调用的已知结果可作为 i64 局部的写入值。C45 起循环体内直接调用点另有前缀状态；C46 起该前缀中的 void `if`/`else` 汇合恢复已知值，C47 起汇合可以嵌套，不改变入口直线段的上述规则。i64 局部规则相同，值域 0..2^63-1，写入右值由 i64 表达式窗口求值。0 是已知值，但不是循环初值或上界 |
| i32 表达式窗口 | 白名单 `i32.const`、已知 i32 局部与已知 i32 参数的 `local.get`、已知不可变 i32 全局的 `global.get`、0x6A..0x78 的全部 i32 二元运算、0x45..0x4F 的 i32 比较；C39 起还可包含对非计数器 i32 局部的 `local.set`（0x21）与 `local.tee`（0x22）：写入值须为已知非负 i32，窗口内重建并在后续 `local.get` 读回；写入计数器 L、写入未知值后读取与该窗口外操作码保持 `loop-cycle`；循环初值与上界位置由调用方拒绝 0 |
| i64 表达式窗口 | 白名单 `i64.const`、`i32.const`、已知 i64 局部与已知 i32/i64 局部/i32/i64 参数（i32 来自 C12 的 `--arg` 绑定或 C13–C19 的已知元组传播，i64 来自 C35 的 `--arg` 绑定或 C37 的调用点传播）的 `local.get`、已知不可变 i64/i32 全局的 `global.get`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的 i32-to-i64 扩展与 0xC2..0xC4 的 i64 有符号扩展；C44 起还包括零参数、单 i64 结果、函数体恰为 `i64.const C`（C ≥ 0）的直接 `call`，C48 起该函数体可放宽为一条覆盖全体的纯 i64 表达式（见上）；求值维护 i32/i64 类型，i32 叶子、i32 算术与 i32/i64 比较产生 i32，扩展转回 i64，i64 二元运算只取 i64；i32 操作数与结果须在 0..2^31-1 且按 32 位环绕，i64 操作数与结果须在 0..2^63-1，加法/乘法先检查溢出，移位与旋转量取低 6 位，旋转结果按 64 位环绕，有符号扩展只折叠低 8/16/32 位为非负的结果；C39 起还可包含对非计数器 i32/i64 局部的 `local.set`/`local.tee`：窗口栈槽位携带类型，写入值与局部类型一致时重建并在后续 `local.get` 按该类型读回；写入计数器 L、局部类型不符、读取窗口内写入的未知值、参数写入、控制流之后的赋值、计数器读取、负值与溢出结果、除数为 0 的除法/取余与其他操作码保持未知；循环初值与上界位置由调用方拒绝 0 |
| 参数实参协议 | 位置实参与导出签名逐槽对应；i64 槽位在 V8 执行器前加 `i64:` 前缀并转换为 `BigInt`，wasm5 接收十进制文本；i32 槽位不加前缀 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call`；C45–C47 的前缀实参只影响直接 `call` 的实参已知性，不改变边权重 |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `d7c1bf383164d9b3270eec9cd91a92e659570379e68f4e09cc74eb6a769ac763`（203 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c48_test.txt`（门禁输出）、`docs/evidence/gc_phase_c48_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c48_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C48 在 `src/gcprofile/gcrun.mbt` 为 `gc_run_direct_i64_results` 增加全局表参数，把函数体判定改为“覆盖全体的单条纯 i64 表达式”，并在两处调用点传入已知全局表；`src/gcprofile/gcrun_test.mbt` 的 C44“非常量函数体”断言改为 C48 正例并新增 6 项单测，含四函数模块的嵌套调用对照；`script/gc_phase_c44_test.py` 的非常量对照改为读取未写局部，预期扣费从 8 改为 2；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c48_test`，并新增 `script/gc_phase_c48_test.py` 与 `script/gc_phase_c48_baseline_test.py`；Schema 文件不变。文件数从 201 变为 203，摘要整体变化。复算方式与 C2–C47 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C48 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C4–C47 契约不回归 | C47 契约 129/129、C46 契约 125/125、C45 契约 112/112、C44 契约 104/104、C43 契约 172/172、C42 契约 151/151、C41 契约 151/151、C40 契约 151/151、C39 契约 142/142、C38 契约 304/304、C37 契约 146/146、C21 契约 196/196、C20 契约 179/179、C19 契约 167/167、C18 契约 145/145、C17 契约 179/179、C16 契约 222/222、C15 契约 188/188 项通过；其余 C4–C36 契约由完整门禁复跑 | 满足 |
| i64 加法表达式正例 | 函数体 `i64.const 4; i64.const 0; i64.add` 折叠为 4；调用方执行 2 次，被调函数从 4 递减 2、执行 2 次，`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 4 | 满足 |
| i32 扩展表达式正例 | 函数体 `i32.const 4; i64.extend_i32_u` 折叠为 4；上界与扣费都是 4 | 满足 |
| `local.tee` 表达式正例 | 函数体 `i64.const 2; i64.const 2; i64.mul; local.tee L0` 折叠为 4，窗口内写入被接受；上界与扣费都是 4 | 满足 |
| 不可变 i64 全局正例 | 函数体 `global.get 0` 读取不可变 i64 全局 `4`；上界与扣费都是 4 | 满足 |
| 比较表达式正例 | 函数体 `i64.const 4; i64.const 4; i64.eq; i64.extend_i32_u` 折叠为 1；步长 1 的被调函数执行 1 次，上界与扣费都是 2 | 满足 |
| 未写局部对照 | 函数体 `local.get L0; i64.const 2; i64.add`，局部在函数体内无写入，保持未知；分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`expected_charge=0`，运行期局部初值 0 得 2，扣费 2 | 满足 |
| 表达式前指令对照 | 函数体 `i64.const 4; drop; i64.const 4` 不是覆盖全体的单条表达式，保持未知；运行期返回 4，扣费 4 | 满足 |
| 函数体内直接调用对照 | 表达式函数体只有 `call` 一个常量函数（四函数模块），空结果表使扫描与求值都拒绝；分析 `loop-cycle`，运行期返回 4，扣费 4 | 满足 |
| 可变全局对照 | 同一个 `global.get 0` 读取可变 i64 全局 `4`，保持未知；运行期返回 4，扣费 4 | 满足 |
| 预算与上界的关系 | i64 加法正例 `--fuel 1` 低于 `static_cost_total=2` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | i64 加法正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C48 不改变 Schema；C48 契约测试 `script/gc_phase_c48_test.py` 168/168 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 9 个夹具的原模块与插桩模块共 18 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C47 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c48_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 分析器规则 | `src/gcprofile/gcrun.mbt` | `gc_run_direct_i64_results` 增加 `global_values`/`i64_global_values` 参数；函数体判定由 `i64.const C; end` 放宽为覆盖全体的单条纯 i64 表达式：以空结果表做 `gc_run_i64_expression_start` 且起点为 0，再以未知局部初值与空结果表调用 `gc_run_i64_expression_value`，非负结果写入摘要；`gc_run_propagate_params` 与分支形状计算点传入全局表；循环初值/上界窗口仍传空结果表，调用实参窗口与 i64 表达式窗口的 0x10 分支不变 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明纯 i64 表达式函数体、窗口可用的叶子与运算、非负结果要求，以及函数体内直接调用与其他未观测边界 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | C44 的“非常量函数体”断言改为 C48 加法正例；新增 6 项：i32 扩展、`local.tee`、未写局部对照、表达式前指令对照、函数体内直接调用对照（四函数模块）、负结果对照；`src/gcprofile` 共 610 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1216 项通过 |
| 契约测试 | `script/gc_phase_c48_test.py`、`script/gc_phase_c48_baseline_test.py` | 前者复放 9 个夹具的插桩、5 个有界正例、4 个 fail-closed 对照、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 9 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c48_test`，输出写入 `docs/evidence/gc_phase_c48_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C48 只证明：在 `gc-restricted-1` 的直接调用夹具上，零参数单 i64 结果函数体若是一条覆盖全体的纯 i64 表达式，可以折叠为非负已知值并作为直接调用实参；函数体内的直接调用、表达式之前的指令、未写局部、可变全局、参数、多结果、非 i64 结果与负结果保持未观测。C48 不覆盖：

- 带参数、多结果函数的返回值；
- 函数体内直接调用、间接调用、尾调用或函数引用调用的返回值组合；
- 调用环、递归与导入调用的返回值；
- 调用结果作为规范循环初值或上界表达式；
- 非整数类型元组；
- 循环步长的表达式；
- 导入全局、可变全局与 `ref.*` 初始化的全局；
- 内存加载、块参数或栈上更早的值；
- f32/f64/v128/引用类型参数；
- 逐调用边绑定权重与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| i64 调用结果（扩展） | 带参数、多结果、间接/尾/函数引用调用与函数体内直接调用的返回值 | 有返回值域、函数间结果依赖的终止证明与调用上下文证明，或明确保持 `loop-cycle` |
| 非整数类型元组 | f32/f64/v128/引用类型参数的逐槽传播 | 有各类型的已知值域与规范化规则，或明确拒绝 |
| 间接入口 | 导出、元素段、`ref.func` 目标与 `call_ref` | 有入口实参域约束或明确拒绝 |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 函数引用调用 | `call_ref`、`return_call_ref` 的可枚举或成本身份目标 | Profile 放行具体引用类型且目标可枚举，或明确保持 `indirect-call` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C48 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C47 基线的关系

`gc-phase-c47-baseline-1` 冻结的是循环体嵌套同值汇合、201 个源文件与源码摘要 `130ce7f8…`。C48 把直接 i64 调用结果的函数体从“恰为一个非负 `i64.const`”扩展为“一条覆盖全体的纯 i64 表达式”，新增 C48 契约与基线脚本，因此 C47 的源码摘要不再对应当前树；C47 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c48_baseline.txt` 为准。

C7–C47 的四种规范循环形状、非单位步长、循环内直接/尾调用与可枚举间接调用边权重、根参数上界、单值/元组参数传播、逐候选最大成本、`local.set`/`local.tee` 实参窗口、全部 i32 二元算术、已知 i32 全局值域、纯 i32 表达式窗口、比较窗口、已知 i64 全局来源、纯 i64 表达式窗口、已知 i64 局部、i64 比较、i32 叶子、i32 比较、i32 二元算术、i32 参数叶子、i64 旋转、i64 参数、i64 有符号扩展、已知值域 0、假比较/`eqz` 折叠、窗口内局部写入、入口直线段多次写入、带 `else` 的同值汇合、无 `else` 同值合并与链式汇合、直接调用实参复用入口写入与分支汇合、零参数 i64 常量调用结果、循环体直线前缀实参、循环体单层同值汇合与循环体嵌套同值汇合保持不变。C48 不重跑 Phase B 的 3438 个变异体，也不声称扩展改变默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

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
python3 script/gc_phase_c48_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c48_baseline_test.py
python3 script/gc_phase_c47_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c44_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c48_test.py` 与 `gc_phase_c48_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C48 契约的调用方循环固定从 4 开始、每轮减 2；四类正例的被调函数从 4 开始每轮减 2、执行 2 次，比较正例的被调函数步长 1、从 1 开始执行 1 次，分析上界与运行期扣费按实际路径计算。C44 契约的非常量对照改为读取未写局部，运行期返回 2、扣费 2。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c48-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C48 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 9 个夹具的原模块或插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- 既有契约脚本的预期，或 `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 与 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
