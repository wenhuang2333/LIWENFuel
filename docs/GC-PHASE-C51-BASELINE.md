# Wasm-GC Phase C C51 未写可变全局基线

本文件冻结 `gc-phase-c51-baseline-1`：定义的可变全局（global 段中的可变条目）在初始化为常量、未被全局导出（导出 kind 0x03）且任何函数体都不执行 `global.set`（0x24）时，其初值作为已知常量。C51 放宽 C22/C23/C24/C26/C48 的全局来源：此前只有不可变定义全局可贡献已知值，现在未被宿主触及的可变定义全局同样可用。导入全局、被任意函数体写入的全局与导出的全局保持未知。

C51 的可靠性依据是宿主只能改写导出的全局：未导出且不存在 `global.set` 的定义全局，其值在整个执行期间等于初始化常量。写入扫描是保守的，覆盖不可达函数体；一次 `global.set` 即阻止该全局成为已知值，即使写入发生在不可达代码或写入值与初值相同。`global.set` 位于导入全局或定义全局的其他位置同样按全局索引阻止。全局导出按 kind 0x03 识别，导出名与是否被实际调用都不影响判定。

已知全局值的消费位置不变，只是来源扩大：

- 直接调用实参的类型化栈窗口：i32 槽位读取已知 i32 全局，i64 槽位读取已知 i64 全局（C22/C37 起的窗口规则）；
- 规范 i32 循环的递减初值与递增上界直接 `global.get`（C23 起）；
- 规范 i32/i64 循环初值与递增上界的纯表达式窗口（C24/C26 起）；
- 直接调用实参窗口与 i64 表达式窗口中的全局叶子（C37/C48 起）；
- 零参数单 i64 结果函数体的纯 i64 表达式（C48/C49/C50 起）。

本次改动集中在全局已知性判定上：新增 `gc_run_blocked_globals`，一次扫描全部函数体指令与导出表，返回按全局索引的阻止表；`gc_run_known_global_values` 与 `gc_run_known_i64_global_values` 计算阻止表，只对 `index >= imported_global_count()` 的定义条目求值，并把 `allow_mutable = !blocked[index]` 传给入口函数；`gc_run_global_entry_value` 与 `gc_run_i64_global_entry_value` 新增 `allow_mutable` 参数，可变类型字节（0x01）仅在允许时接受，初始化仍须是 `i32.const`/`i64.const` 常量。导入全局继续保持未知，不参与阻止表之外的新路径。全局初值仍只接受 i32/i64 的非负常量，f32/f64/引用类型与非常量初始化保持未知。

C51 不改变循环形状、步长、比较操作码、插桩布局、成本模型、Profile 或 Schema。`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状，报告仍为 `gc-run-report-v2` 的 32 个字段，`receipt_ready=false` 不变。

`gc-phase-c51-baseline-1` 的边界规则如下：

- 可变定义全局：初始化恰为 `i32.const 0..2^31-1` 或 `i64.const 0..2^63-1`，未导出为全局，且全模块不存在指向该索引的 `global.set`；
- 写入扫描：覆盖全部函数体（含不可达函数体），直接按指令流识别 0x24；不跟踪写入值，不要求写入可达；
- 导出扫描：导出表中任一 kind 0x03 的条目阻止对应全局；导出函数、内存、表等的其他 kind 不阻止全局；
- 导入全局：仍按 C22 起规则保持未知；
- 非常量初始化：`global.get` 初始化、f32/f64 初始化与引用类型初始化保持未知；
- 直接循环位置：0 仍是已知值但作为递减初值或递增上界时保持 `loop-cycle`；0 在表达式操作数与直接调用实参中可用（C38 起）；
- 报告字段、枚举、默认 Profile、插桩布局、成本模型与 Schema 不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C51 夹具。C51 契约在 V8 上核对实际扣费等于声明的上界或对照夹具的实测扣费，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。

- 可变全局实参：根函数 `global.get 0`（6）传给单 i32 参数被调函数，被调函数从 0 起每轮加 2，条件求值 4 次，扣费 8，上界 8；可达函数体 2、调用边 1、`max_body_executions` 1；
- 可变全局递减初值：i32 全局 6 作为初值，步长 2，条件求值 3 次，扣费 6，上界 6；
- 可变全局递增上界：i32 全局 5 作为上界，步长 2，条件求值 3 次，扣费 6，上界 6；
- 可变全局表达式操作数：i32 全局 6 加常量 2 得上界 8，步长 2，条件求值 4 次，扣费 8，上界 8；
- 可变 i64 全局初值：i64 全局 6 作为初值，步长 2，条件求值 3 次，扣费 6，上界 6；
- 可变 i64 全局上界：i64 全局 5 作为上界，步长 2，条件求值 3 次，扣费 6，上界 6；
- 被写全局对照：辅助函数体先 `i32.const 0; global.set 0`，根函数的 i32 全局递减初值保持 `loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`（入口函数体的静态成本），运行期仍执行 3 次条件求值、扣费 6；
- 导出全局对照：全局导出 g（kind 0x03），i32 全局递增上界保持 `loop-cycle`、`expected_charge=2`，运行期 3 次条件求值、扣费 6；
- 零值实参对照：可变全局初值 0 作为直接调用实参，0 在直接槽位保持未知，分析 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期根站点与被调函数各执行一次，扣费 4。

六个正例的 `static_cost_total` 为 4（可变全局实参）或 2（其余），`site_count` 为 2 或 1，可达函数体与调用边按夹具分别为 2/1 或 1/0。正例夹具在 `--fuel 1` 低于 `static_cost_total=4` 时报告 `expected-difference`、计量 `fuel_exhausted`、扣费 2 并记录一条预期差异。

C51 只改分析器的全局已知性、注释与 CLI 帮助文本，不改变插桩布局、成本模型、Profile 或 Schema；C51 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c50-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C51 冻结时的测量，自 2026-12-07 起取代 `gc-phase-c50-baseline-1`。C50 的循环界调用结果、C49 的最小不动点组合、C48 的纯 i64 表达式函数体、C47 的循环体嵌套汇合、C46 的循环体同值汇合、C45 的循环体直线前缀实参、C44 的零参数 i64 常量调用结果、C43 的入口写入与分支汇合实参、C42 的无 `else` 同值合并与链式汇合、C41 的带 `else` 直线同值汇合、C40 的入口直线段多次写入、C39 的局部写入窗口、C38 的零值与比较、C37 的 i64 参数元组传播、C36 的 i64 有符号扩展、C35 的 i64 参数、C34 的 i64 旋转、C33 的 i32 参数叶子、C32 的 i32 二元算术、C31 的 i32 比较、C30 的 i32 叶子、C29 的 i64 比较窗口、C28 的已知 i64 局部来源、C27 的纯 i64 表达式窗口、C26 的 i64 全局来源、C25 的比较窗口、C24 的纯 i32 表达式窗口、C23 的 i32 全局循环边界、C22 的已知全局值、C20/C21 的全部 i32 二元算术、C19 的元组传播与 C7–C18 的循环族保持不变。C50 的源码摘要不再表示当前行为，C50 文档与证据保留为历史测量。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c51-baseline-1` |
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
| 已知全局来源 | 定义全局的初值表达式恰为 `i32.const 0..2^31-1` 或 `i64.const 0..2^63-1`；不可变条目直接可用，可变条目在未被全局导出（kind 0x03）且任何函数体都不执行 `global.set`（0x24）时可用；写入扫描覆盖不可达函数体；导入全局、f32/f64/引用类型与非常量初始化保持未知 |
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可按 C12–C47 的实参、局部、i32 全局常量、表达式窗口、比较窗口、带 `else` 的同值汇合与无 `else`/链式汇合取得，已知值域 0..2^31-1，但初值与上界位置仍须 1..2^31-1；i64 递减初值与 i64 递增上界可取自 `i64.const`、`i32.const`、已知定义 i64/i32 全局（C51 起含未写未导出的可变条目）、入口直线段多次写入或 C41/C42 汇合的已知 i64/i32 局部、已知 i32 参数（`--arg` 或调用点传播）、已知 i64 参数（`--arg` 或 C37 调用点传播，0..2^63-1）、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的扩展与 0xC2..0xC4 的 i64 有符号扩展组成的纯 i64 表达式窗口，C50 起还可包含已知非负的零参数单 i64 结果直接调用（0x10），初值与上界位置须 1..2^63-1；C45 的循环体直线前缀实参、C46 的循环体同值汇合与 C47 的嵌套汇合不进入这两个位置；多值/多参数时逐个候选元组独立计算 |
| 参数传播 | 被调函数至少有一个参数、全部参数为整型（i32 或 i64）、不在函数导出/元素段/常量 `ref.func` 声明集合中；实参由调用指令前的类型化栈窗口求值：i32 槽位接受 `i32.const`/已知 i32 `local.get`/已知定义 i32 全局的 `global.get`/0x6A..0x78 的全部 i32 二元运算与 0x45..0x4F 的比较，32 位环绕后记录 0..2^31-1；i64 槽位接受 `i64.const`/已知 i64 `local.get`/已知定义 i64 全局的 `global.get`/0x7C..0x8A 的 i64 二元运算/0x51..0x5A 的 i64 比较/0xAC/0xAD 与 0xC2..0xC4 的扩展/C44 常量、C48 纯表达式或 C49 组合函数体的直接调用结果，记录 0..2^63-1；`local.set`/`local.tee` 按槽位弹出与压回，非参数局部的 `local.get` 只要求最后一次写入位于读取之前（C43 起入口直线段多次写入与 C41/C42 汇合值可用，直接 `call` 不重置调用方局部；C45 起循环体内直接调用点读取最内层循环头到调用的直线前缀写入，C46/C47 起该前缀中的嵌套 void `if`/`else` 按同值汇合恢复）；槽位类型须与参数类型一致；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重，候选元组继续传给下游 |
| 局部传播 | 非参数 i32 局部在入口直线段（首个控制流指令之前）可以写入多次：每次来源为 0..2^31-1 常量、已知参数/局部或透传已知值的 `local.tee`；未知写入把值置为未知，其后已知写入恢复，最后一次写入生效。C41 起，首个控制流若是 void `if`/`else` 且两臂均为直线型，臂末同值写入在汇合点生效；C42 起无 `else` 的 void `if` 只有 then 臂写入分支前相同已知值才合并，首个循环前连续的 void `if`/`else` 可以链式生效；各级汇合后到下一个控制流前的直线段继续更新；首个循环及其之后的写入使该局部未知。C43 起入口扫描把直接 `call` 视为直线型，尾调用、间接调用、函数引用调用与其他控制流仍是屏障。C44/C48/C49 起零参数 i64 直接调用的已知结果可作为 i64 局部的写入值。C45 起循环体内直接调用点另有前缀状态；C46 起该前缀中的 void `if`/`else` 汇合恢复已知值，C47 起汇合可以嵌套，不改变入口直线段的上述规则。i64 局部规则相同，值域 0..2^63-1，写入右值由 i64 表达式窗口求值。0 是已知值，但不是循环初值或上界 |
| i32 表达式窗口 | 白名单 `i32.const`、已知 i32 局部与已知 i32 参数的 `local.get`、已知定义 i32 全局的 `global.get`、0x6A..0x78 的全部 i32 二元运算、0x45..0x4F 的 i32 比较；C39 起还可包含对非计数器 i32 局部的 `local.set`（0x21）与 `local.tee`（0x22）：写入值须为已知非负 i32，窗口内重建并在后续 `local.get` 读回；写入计数器 L、写入未知值后读取与该窗口外操作码保持 `loop-cycle`；循环初值与上界位置由调用方拒绝 0；C51 只扩大全局来源，直接调用与 `i32.wrap_i64` 保持 `loop-cycle` |
| i64 表达式窗口 | 白名单 `i64.const`、`i32.const`、已知 i64 局部与已知 i32/i64 局部/i32/i64 参数（i32 来自 C12 的 `--arg` 绑定或 C13–C19 的已知元组传播，i64 来自 C35 的 `--arg` 绑定或 C37 的调用点传播）的 `local.get`、已知定义 i64/i32 全局的 `global.get`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的 i32-to-i64 扩展与 0xC2..0xC4 的 i64 有符号扩展；C44 起还包括零参数、单 i64 结果、函数体恰为 `i64.const C`（C ≥ 0）的直接 `call`，C48 起该函数体可放宽为一条覆盖全体的纯 i64 表达式，C49 起表达式内还可引用其他函数体的已知结果，C50 起该已知结果在规范循环的 i64 初值/上界位置同样可用（i32 窗口不接收）；求值维护 i32/i64 类型，i32 叶子、i32 算术与 i32/i64 比较产生 i32，扩展转回 i64，i64 二元运算只取 i64；i32 操作数与结果须在 0..2^31-1 且按 32 位环绕，i64 操作数与结果须在 0..2^63-1，加法/乘法先检查溢出，移位与旋转量取低 6 位，旋转结果按 64 位环绕，有符号扩展只折叠低 8/16/32 位为非负的结果；C39 起还可包含对非计数器 i32/i64 局部的 `local.set`/`local.tee`：窗口栈槽位携带类型，写入值与局部类型一致时重建并在后续 `local.get` 按该类型读回；写入计数器 L、局部类型不符、读取窗口内写入的未知值、参数写入、控制流之后的赋值、计数器读取、负值与溢出结果、除数为 0 的除法/取余与其他操作码保持未知；循环初值与上界位置由调用方拒绝 0 |
| 参数实参协议 | 位置实参与导出签名逐槽对应；i64 槽位在 V8 执行器前加 `i64:` 前缀并转换为 `BigInt`，wasm5 接收十进制文本；i32 槽位不加前缀 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call`；C45–C47 的前缀实参只影响直接 `call` 的实参已知性，不改变边权重；C50 的界窗口调用同样按所在位置加权（递减初值在循环外、递增上界在条件内）；C51 不改变边权重 |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `025007f2a1e808d0d4eae28e7751f93500cb6d30bdced2897659d104cd7945bc`（209 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c51_test.txt`（门禁输出）、`docs/evidence/gc_phase_c51_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c51_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C51 在 `src/gcprofile/gcrun.mbt` 新增 `gc_run_blocked_globals`，并让两个已知全局构建器把 `allow_mutable` 传给 `gc_run_global_entry_value` 与 `gc_run_i64_global_entry_value`；`src/gcprofile/gcrun_test.mbt` 新增 4 项单测并调整 C18/C19/C22/C23/C26 的既有单测来源；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c51_test`，并新增 `script/gc_phase_c51_test.py` 与 `script/gc_phase_c51_baseline_test.py`；Schema 文件不变。文件数从 207 变为 209，摘要整体变化。复算方式与 C2–C50 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C51 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C4–C50 契约不回归 | C50 契约 121/121、C49 契约 108/108、C48 契约 168/168、C47 契约 129/129、C46 契约 125/125、C45 契约 112/112、C44 契约 104/104、C43 契约 172/172、C42 契约 151/151、C41 契约 151/151、C40 契约 151/151、C39 契约 142/142、C38 契约 304/304、C37 契约 146/146、C26 契约 89/89、C24 契约 123/123、C23 契约 89/89、C22 契约 106/106、C21 契约 196/196、C20 契约 179/179、C19 契约 167/167、C18 契约 145/145、C17 契约 179/179、C16 契约 222/222、C15 契约 188/188 项通过；其余 C4–C36 契约由完整门禁复跑 | 满足 |
| 可变全局实参正例 | 根函数读取未写可变 i32 全局 6 并作为直接调用实参；被调函数从 0 起每轮加 2，条件求值 4 次，`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 8；可达函数体 2、调用边 1、`max_body_executions` 1 | 满足 |
| 可变全局递减初值正例 | 未写可变 i32 全局 6 作为初值，步长 2，条件求值 3 次，上界与扣费都是 6；`static_cost_total=2`、`site_count=1` | 满足 |
| 可变全局递增上界正例 | 未写可变 i32 全局 5 作为上界，步长 2，条件求值 3 次，上界与扣费都是 6 | 满足 |
| 可变全局表达式操作数正例 | 未写可变 i32 全局 6 加常量 2 得上界 8，步长 2，条件求值 4 次，上界与扣费都是 8 | 满足 |
| 可变 i64 全局初值正例 | 未写可变 i64 全局 6 作为初值，步长 2，条件求值 3 次，上界与扣费都是 6 | 满足 |
| 可变 i64 全局上界正例 | 未写可变 i64 全局 5 作为上界，步长 2，条件求值 3 次，上界与扣费都是 6 | 满足 |
| 被写全局对照 | 辅助函数体 `i32.const 0; global.set 0` 阻止全局 0；根函数的 i32 全局递减初值保持未知；分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期条件求值 3 次、扣费 6 | 满足 |
| 导出全局对照 | 全局 g 以 kind 0x03 导出；i32 全局递增上界保持未知；分析 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期条件求值 3 次、扣费 6 | 满足 |
| 零值直接槽位对照 | 未写可变 i32 全局初值 0 作为直接调用实参；0 在直接槽位保持未知；分析 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期根站点与被调函数各执行一次、扣费 4 | 满足 |
| 预算与上界的关系 | 可变全局实参正例 `--fuel 1` 低于 `static_cost_total=4` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 可变全局实参正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C51 不改变 Schema；C51 契约测试 `script/gc_phase_c51_test.py` 172/172 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 9 个夹具的原模块与插桩模块共 18 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C50 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c51_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 分析器规则 | `src/gcprofile/gcrun.mbt` | 新增 `gc_run_blocked_globals(m)`：导出 kind 0x03 与全部 0x24 指令按全局索引标记阻止；`gc_run_known_global_values` 与 `gc_run_known_i64_global_values` 跳过导入条目、只对定义条目求值并传入 `allow_mutable`；`gc_run_global_entry_value` 与 `gc_run_i64_global_entry_value` 接受类型 0x7F/0x7E 与可变字节 0x01（仅在允许时），初始化仍须常量 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明定义的可变全局在未导出且未被写入时同样可贡献已知值，导入全局保持未知 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | C18/C19 改用未写局部、C22/C23/C26 改用被写的可变全局以保持原有未知对照；新增 4 项：未写可变 i32 全局作为调用实参、未写可变 i64 全局作为递减初值、被写可变全局保持未知、导出可变全局保持未知；`src/gcprofile` 共 622 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1228 项通过 |
| 契约测试 | `script/gc_phase_c51_test.py`、`script/gc_phase_c51_baseline_test.py` | 前者复放 9 个夹具的插桩、6 个有界正例、3 个 fail-closed 对照、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 9 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c51_test`，输出写入 `docs/evidence/gc_phase_c51_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C51 只证明：在 `gc-restricted-1` 的夹具上，未写、未导出的可变定义全局可以作为已知常量进入直接调用实参、规范循环 i32/i64 初值与上界、i32/i64 表达式窗口与纯 i64 结果函数体；被写、导出、导入与非常量初始化的全局保持未知。C51 不覆盖：

- 被任意函数体写入或导出给宿主的可变全局；
- 导入全局与跨模块初始化；
- f32/f64、v128 与引用类型全局；
- `global.set` 的值域分析与写入后恢复；
- 宿主侧通过其他途径修改未导出全局的假设；
- 间接调用、尾调用或函数引用调用的返回值组合；
- 调用图调用环内的返回值；
- 非整数类型元组；
- 内存加载、块参数或栈上更早的值；
- 逐调用边绑定权重与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 可变全局写入恢复 | 写入值与初值相同或不可达写入的精确判定 | 有写入值域与可达性证明，或明确保持未知 |
| 全局跨模块 | 导入全局的初始化来源与宿主约束 | 有导入值域或模块链接契约，或明确拒绝 |
| 非整数全局 | f32/f64/v128/引用类型全局的已知值域 | 有各类型规范化规则，或明确拒绝 |
| i64 调用结果（扩展） | 带参数、多结果、间接/尾/函数引用调用的返回值 | 有返回值域、带参数传播与调用上下文证明，或明确保持 `loop-cycle` |
| 间接入口 | 导出、元素段、`ref.func` 目标与 `call_ref` | 有入口实参域约束或明确拒绝 |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 函数引用调用 | `call_ref`、`return_call_ref` 的可枚举或成本身份目标 | Profile 放行具体引用类型且目标可枚举，或明确保持 `indirect-call` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C51 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C50 基线的关系

`gc-phase-c50-baseline-1` 冻结的是规范循环界的调用结果、207 个源文件与源码摘要 `f9bf822f…`。C51 把已知全局从"仅不可变定义条目"扩展到"未被写入且未被导出的可变定义条目"，因此 C50 的源码摘要不再对应当前树；C50 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c51_baseline.txt` 为准。

C7–C50 的四种规范循环形状、非单位步长、循环内直接/尾调用与可枚举间接调用边权重、根参数上界、单值/元组参数传播、逐候选最大成本、`local.set`/`local.tee` 实参窗口、全部 i32 二元算术、已知 i32 全局值域、纯 i32 表达式窗口、比较窗口、已知 i64 全局来源、纯 i64 表达式窗口、已知 i64 局部、i64 比较、i32 叶子、i32 比较、i32 二元算术、i32 参数叶子、i64 旋转、i64 参数、i64 有符号扩展、已知值域 0、假比较/`eqz` 折叠、窗口内局部写入、入口直线段多次写入、带 `else` 的同值汇合、无 `else` 同值合并与链式汇合、直接调用实参复用入口写入与分支汇合、零参数 i64 常量调用结果、循环体直线前缀实参、循环体单层同值汇合、循环体嵌套同值汇合、纯 i64 表达式函数体、最小不动点组合与循环界调用结果保持不变。C51 不重跑 Phase B 的 3438 个变异体，也不声称扩展改变默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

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
python3 script/gc_phase_c51_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c51_baseline_test.py
python3 script/gc_phase_c50_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c51_test.py` 与 `gc_phase_c51_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C51 契约的可变全局夹具初值为 i32/i64 的 6 或 5，步长为 2；被写对照的辅助函数体先写全局 0，导出对照的全局以 kind 0x03 导出，零值对照的初值为 0。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c51-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C51 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 9 个夹具的原模块或插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- 既有契约脚本的预期，或 `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 与 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
