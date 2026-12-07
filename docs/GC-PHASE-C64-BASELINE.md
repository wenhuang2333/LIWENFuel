# Wasm-GC Phase C C64 不可变全局条件基线

本文件冻结 `gc-phase-c64-baseline-1`：C63 的字面条件窗口只接受常量与纯数值运算，`global.get` 不在窗口内。C64 让 `if` 与 `br_if` 的条件窗口读取不可变、字面初始化定义全局的 `global.get`（0x23）值，使编译期全局开关可以直接决定未执行臂：初始化表达式恰为 `i32.const 0..2^31-1` 或 `i64.const 0..2^63-1` 的不可变定义全局按已知叶子进入类型化栈，窗口照 C62/C63 的规则折叠；折叠为 0 时 `if` 的 then 臂与折叠为非 0 时 `if` 的 else 臂不可达，`br_if` 条件非 0 时其后同层指令不可达。可变定义全局、导入全局、负字面初始化与无法折叠的窗口保持两臂与后续指令可达。

C64 的可靠性依赖值的固定性：不可变全局在模块实例化时由初始化表达式确定，之后不会有 `global.set`，宿主也不能写入，因此它的值在任何执行点都等于初始化值；条件数组在写入扫描的不动点开始之前构造完毕，并且只包含不可变条目，不随可变全局的假定常量变化。若把当前按不动点假定为常量的可变全局也放进条件数组，可达性就会与"某个全局是否被写入"互相依赖：可达性剪掉写入、写入又决定该全局是否常量，二者不构成单调关系。C64 因此只接受不可变条目，可变全局即使写入同值也仍使条件未知。窗口本身沿用 C62/C63 的自闭合性：向后扫描按栈效果累计恰好一个待产生值，`global.get` 与 `i32.const`/`i64.const` 一样把计数减一，窗口内没有控制流、局部访问或调用，任何分支都无法跳到窗口中间；向前折叠沿用类型化栈，`global.get` 的槽位类型由已知值所在数组决定，最终结果仍须为 0..2^31-1 的 i32。

本次改动集中在条件判定与可达性表：

- `gc_run_literal_condition` 新增两个条件数组参数与 `global.get` 叶子：索引在 `condition_i32` 中为已知值时压入 i32，否则在 `condition_i64` 中为已知值时压入 i64，两处都没有时窗口未知；
- `gc_run_reachable_instrs` 把两个条件数组传给条件判定，`if`（0x04）两臂与 `br_if`（0x0D）后续指令的帧规则与终结指令集合保持 C59–C63 不变；
- `gc_run_blocked_globals` 在不动点之前构造只含不可变字面定义全局的条件数组并传给可达性；`gc_run_entry_local_value` 没有模块上下文，传入空条件数组，`global.get` 条件在该路径保持未知，因此 C63 的全函数同值扫描行为不变。

C64 不改变循环形状、步长、比较操作码、插桩布局、成本模型、Profile 或 Schema。`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状，报告仍为 `gc-run-report-v2` 的 32 个字段，`receipt_ready=false` 不变。C57/C58 的写入表达式窗口早已支持 `global.get` 读取常量初始化的不可变定义全局；C64 把同一类来源用于 `if`/`br_if` 条件判定，两者的数组口径不同：写入窗口的数组允许当前假定为常量的可变条目，条件数组只允许不可变条目。

`gc-phase-c64-baseline-1` 的边界规则如下：

- 条件识别：紧邻 `i32.const` 保持 C61 的直接真假判定（任意非 0 编码为真）；否则窗口必须由 `i32.const`、`i64.const`、`i32.eqz`、`i64.eqz`、0x46..0x4F 的 i32 比较、0x51..0x5A 的 i64 比较、0x6A..0x78 的 i32 二元运算、0x7C..0x8A 的 i64 二元运算、0xAC/0xAD 的类型扩展、0xC2..0xC4 的 i64 有符号扩展与 `global.get`（0x23）组成并自闭合；
- 全局叶子：`global.get` 的索引按 wasm 全局索引空间解释（先导入、后定义）；导入全局的数组条目为 -1，只能按未知处理；不可变定义全局的初始化表达式必须是单条 `i32.const 0..2^31-1` 或 `i64.const 0..2^63-1`；可变定义全局、非常量初始化、负字面初始化与其他类型都记 -1；
- 窗口求值：沿指令顺序模拟类型化栈，i32 操作数与结果须在 0..2^31-1，i64 操作数与结果须在 0..2^63-1；最终结果须为 i32；
- 假条件：`if` 的 then 臂不可达，else 臂按进入状态；`br_if` 条件为 0 时后续指令保持可达；
- 真条件：`if` 的 else 臂不可达，then 臂按进入状态；`br_if` 条件非 0 时后续指令不可达；
- 未知条件：两臂与后续指令都按进入状态，与 C59–C63 的保守路径相同；可变全局、导入全局、负值与无法闭合的窗口都归入未知；
- 外层不可达：外层 `entry` 为假时，即使窗口折叠出真值，内层仍为不可达，不会被重新打开；
- 写入扫描：只有 `gc_run_blocked_globals` 的 `global.set` 不动点使用不可变全局条件；`gc_run_entry_local_value` 的全函数同值扫描仍按 C63 的空条件数组运行，因而不把 `global.get` 条件当作已知识别；
- 不动点顺序：条件数组在不动点之前固定，只含不可变条目，因此不会出现"可达性依赖可变全局的假定常量、假定常量又依赖可达性"的循环；
- 不可达函数体：仍按入口可达分析，整函数可达性不在本阶段处理；
- 目标规则、导出与导入、非常量初始化、值域与报告字段均保持 C63 不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C64 夹具。C64 契约在 V8 上核对实际扣费等于声明的上界或对照夹具的实测扣费，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。

- 不可变假开关 then 臂实参：辅助函数体入口 `global.get 1; global.set 0`（全局 0 与全局 1 都是可变 i32 6），全局 2 是不可变 i32 0；随后从 0 起步长 2 的递增循环，循环结束后 `global.get 2; if` 的条件折叠为 0，then 臂 `i32.const 4; global.set 1` 不可达；来源保持 6，条件求值 3 次，扣费 8，上界 8；可达函数体 2、调用边 1、`max_body_executions` 1；
- 不可变真开关 else 臂实参：全局 2 是不可变 i32 1，`global.get 2; if; else 写入` 的条件折叠为 1，else 臂的写入不可达；来源保持 6，扣费 8，上界 8；
- 不可变真开关 `br_if` 实参：循环结束后 `block; global.get 2; br_if 0; 写入; end` 的条件折叠为 1，分支之后的写入不可达；来源保持 6，扣费 8，上界 8；
- 不可变 i64 零 `eqz` else 臂实参：全局 2 是不可变 i64 0，`global.get 2; i64.eqz` 折叠为 1，else 臂的写入不可达；来源保持 6，扣费 8，上界 8；
- 可变零开关对照：同样字节把全局 2 改为可变 i32 0，`global.get 2` 不在条件数组内，按未知处理；两臂写入都可达，来源被阻止，分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期条件为 0、then 臂写入执行，扣费 8；
- 负不可变开关对照：全局 2 是不可变 i32 初始化 `i32.const -1`，折叠值超出 0..2^31-1，按未知处理；then 臂的写入可达，分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期条件为假、then 臂写入执行，扣费 8；
- 真开关 then 臂对照：全局 2 是不可变 i32 1，then 臂含写入；条件折叠为真但写入按可达处理并阻止来源，分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期写入执行，扣费 8。

四个正例的 `static_cost_total` 为 4，`site_count` 为 2，可达函数体 2、调用边 1、`max_body_executions` 1。正例夹具在 `--fuel 1` 低于 `static_cost_total=4` 时报告 `expected-difference`、计量 `fuel_exhausted`、扣费 2 并记录一条预期差异。

C64 只改分析器的条件判定、注释与 CLI 帮助文本，不改变插桩布局、成本模型、Profile 或 Schema；C64 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c63-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C64 冻结时的测量，自 2026-12-08 起取代 `gc-phase-c63-baseline-1`。C63 的 i64 字面条件子表达式、C62 的 i32 字面条件表达式、C61 的字面 `br_if` 收窄、C60 的 `if` 常量条件两臂收窄、C59 的不可达指令跳过、C58 的可变来源最大不动点、C57 的不可变全局来源、C56 的同值入口多写入来源、C55 的入口单写入来源、C54 的同段局部来源、C53 的常量折叠写入、C52 的同值单常量写入、C51 的未写可变全局、C50 的循环界调用结果、C49 的最小不动点组合、C48 的纯 i64 表达式函数体、C47 的循环体嵌套汇合、C46 的循环体同值汇合、C45 的循环体直线前缀实参、C44 的零参数 i64 常量调用结果、C43 的入口写入与分支汇合实参、C42 的无 `else` 同值合并与链式汇合、C41 的带 `else` 直线同值汇合、C40 的入口直线段多次写入、C39 的局部写入窗口、C38 的零值与比较、C37 的 i64 参数元组传播、C36 的 i64 有符号扩展、C35 的 i64 参数、C34 的 i64 旋转、C33 的 i32 参数叶子、C32 的 i32 二元算术、C31 的 i32 比较、C30 的 i32 叶子、C29 的 i64 比较窗口、C28 的已知 i64 局部来源、C27 的纯 i64 表达式窗口、C26 的 i64 全局来源、C25 的比较窗口、C24 的纯 i32 表达式窗口、C23 的 i32 全局循环边界、C22 的已知全局值、C20/C21 的全部 i32 二元算术、C19 的元组传播与 C7–C18 的循环族保持不变。C63 的源码摘要不再表示当前行为，C63 文档与证据保留为历史测量。

C51–C63 契约的夹具在 C64 下复跑，用例数与结论保持 138/138（C51 为 172/172）；C51–C63 基线脚本与证据记录的是各自冻结时的树，不随 C64 重算。C63 的 i64 条件、C62 的 i32 条件、C61 的 0 条件与未知条件对照在 C64 下语义不变；不含 `global.get` 的窗口走与 C63 相同的路径。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c64-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 形状原因 | `straight-line`、`acyclic-calls`、`acyclic-branches`、`bounded-loop`、`control-opcode`、`loop-cycle`、`indirect-call`、`call-cycle`、`import-call`、`imported-export` |
| 已知全局来源 | 定义全局的初值表达式恰为 `i32.const 0..2^31-1` 或 `i64.const 0..2^63-1`；不可变条目直接可用，可变条目在未被全局导出（kind 0x03）且每一处可达的 `global.set`（0x24）的写入者都折叠出同值同类型非负常量时可用；C52 只认紧邻常量，C53 认纯常量表达式，C54 起窗口的 `local.get` 可读取同一直线段内最近一次 `local.set`/`local.tee` 的折叠值，C55 起同段无写入时还可读取入口直线段内最早一次、早于读取的写入，C56 起该局部每次可达写入都须折叠出同一值，C57 起窗口还可通过 `global.get`（0x23）读取常量初始化的不可变定义全局，C58 起未导出的可变定义全局先按初始化值假定为常量并按最大不动点移除写入不能折叠回初始化值的条目，C59 起不动点与全函数同值扫描跳过确定不可达的指令，C60 起已知假/真条件的未执行 `if` 臂同样跳过，C61 起已知非 0 条件的 `br_if` 之后同层指令同样跳过，C62 起条件可以是 i32 `eqz`、i32 比较与 i32 二元运算折叠出的字面表达式，C63 起字面窗口还接受 i64 子表达式，C64 起条件窗口还可读取不可变字面定义全局的 `global.get`，但只有写入扫描使用该条件数组；导出、导入、非常量初始化、异值写入与其他类型的全局读取保持未知；跨段局部读取、参数与入口局部、调用、转换、异值、未知折叠与零除数阻止；未调用函数体内的可达写入仍阻止 |
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可按 C12–C47 的实参、局部、i32 全局常量、表达式窗口、比较窗口、带 `else` 的同值汇合与无 `else`/链式汇合取得，已知值域 0..2^31-1，但初值与上界位置仍须 1..2^31-1；i64 递减初值与 i64 递增上界可取自 `i64.const`、`i32.const`、已知定义 i64/i32 全局（C51–C64 起含同值折叠写入且未导出的可变条目）、入口直线段多次写入或 C41/C42 汇合的已知 i64/i32 局部、已知 i32 参数（`--arg` 或调用点传播）、已知 i64 参数（`--arg` 或 C37 调用点传播，0..2^63-1）、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的扩展与 0xC2..0xC4 的 i64 有符号扩展组成的纯 i64 表达式窗口，C50 起还可包含已知非负的零参数单 i64 结果直接调用（0x10），初值与上界位置须 1..2^63-1；C45 的循环体直线前缀实参、C46 的循环体同值汇合与 C47 的嵌套汇合不进入这两个位置；多值/多参数时逐个候选元组独立计算；C64 不改变本行 |
| 参数传播 | 被调函数至少有一个参数、全部参数为整型（i32 或 i64）、不在函数导出/元素段/常量 `ref.func` 声明集合中；实参由调用指令前的类型化栈窗口求值：i32 槽位接受 `i32.const`/已知 i32 `local.get`/已知定义 i32 全局的 `global.get`/0x6A..0x78 的全部 i32 二元运算与 0x45..0x4F 的比较，32 位环绕后记录 0..2^31-1；i64 槽位接受 `i64.const`/已知 i64 `local.get`/已知定义 i64 全局的 `global.get`/0x7C..0x8A 的 i64 二元运算/0x51..0x5A 的 i64 比较/0xAC/0xAD 与 0xC2..0xC4 的扩展/C44 常量、C48 纯表达式或 C49 组合函数体的直接调用结果，记录 0..2^63-1；`local.set`/`local.tee` 按槽位弹出与压回，非参数局部的 `local.get` 只要求最后一次写入位于读取之前（C43 起入口直线段多次写入与 C41/C42 汇合值可用，直接 `call` 不重置调用方局部；C45 起循环体内直接调用点读取最内层循环头到调用的直线前缀写入，C46/C47 起该前缀中的嵌套 void `if`/`else` 按同值汇合恢复）；槽位类型须与参数类型一致；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重，候选元组继续传给下游；C64 的条件数组只用于写入扫描，不进入实参窗口 |
| 局部传播 | 非参数 i32 局部在入口直线段（首个控制流指令之前）可以写入多次：每次来源为 0..2^31-1 常量、已知参数/局部或透传已知值的 `local.tee`；未知写入把值置为未知，其后已知写入恢复，最后一次写入生效。C41 起，首个控制流若是 void `if`/`else` 且两臂均为直线型，臂末同值写入在汇合点生效；C42 起无 `else` 的 void `if` 只有 then 臂写入分支前相同已知值才合并，首个循环前连续的 void `if`/`else` 可以链式生效；各级汇合后到下一个控制流前的直线段继续更新；首个循环及其之后的写入使该局部未知。C43 起入口扫描把直接 `call` 视为直线型，尾调用、间接调用、函数引用调用与其他控制流仍是屏障。C44/C48/C49 起零参数 i64 直接调用的已知结果可作为 i64 局部的写入值。C45 起循环体内直接调用点另有前缀状态；C46 起该前缀中的 void `if`/`else` 汇合恢复已知值，C47 起汇合可以嵌套，不改变入口直线段的上述规则。i64 局部规则相同，值域 0..2^63-1，写入右值由 i64 表达式窗口求值。0 是已知值，但不是循环初值或上界；C54 的全局写入扫描另用同段最近写入独立判定，C55/C56 再回退到入口最早写入与全函数同值，C57–C64 只扩大写入窗口的来源或跳过不可达写入，均不改变本行的入口传播 |
| i32 表达式窗口 | 白名单 `i32.const`、已知 i32 局部与已知 i32 参数的 `local.get`、已知定义 i32 全局的 `global.get`、0x6A..0x78 的全部 i32 二元运算、0x45..0x4F 的 i32 比较；C39 起还可包含对非计数器 i32 局部的 `local.set`（0x21）与 `local.tee`（0x22）：写入值须为已知非负 i32，窗口内重建并在后续 `local.get` 读回；写入计数器 L、写入未知值后读取与该窗口外操作码保持 `loop-cycle`；循环初值与上界位置由调用方拒绝 0；C52–C64 只扩大全局来源或跳过不可达写入，直接调用与 `i32.wrap_i64` 保持 `loop-cycle` |
| i64 表达式窗口 | 白名单 `i64.const`、`i32.const`、已知 i64 局部与已知 i32/i64 局部/i32/i64 参数（i32 来自 C12 的 `--arg` 绑定或 C13–C19 的已知元组传播，i64 来自 C35 的 `--arg` 绑定或 C37 的调用点传播）的 `local.get`、已知定义 i64/i32 全局的 `global.get`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的 i32-to-i64 扩展与 0xC2..0xC4 的 i64 有符号扩展；C44 起还包括零参数、单 i64 结果、函数体恰为 `i64.const C`（C ≥ 0）的直接 `call`，C48 起该函数体可放宽为一条覆盖全体的纯 i64 表达式，C49 起表达式内还可引用其他函数体的已知结果，C50 起该已知结果在规范循环的 i64 初值/上界位置同样可用（i32 窗口不接收）；求值维护 i32/i64 类型，i32 叶子、i32 算术与 i32/i64 比较产生 i32，扩展转回 i64，i64 二元运算只取 i64；i32 操作数与结果须在 0..2^31-1 且按 32 位环绕，i64 操作数与结果须在 0..2^63-1，加法/乘法先检查溢出，移位与旋转量取低 6 位，旋转结果按 64 位环绕，有符号扩展只折叠低 8/16/32 位为非负的结果；C39 起还可包含对非计数器 i32/i64 局部的 `local.set`/`local.tee`：窗口栈槽位携带类型，写入值与局部类型一致时重建并在后续 `local.get` 按该类型读回；写入计数器 L、局部类型不符、读取窗口内写入的未知值、参数写入、控制流之后的赋值、计数器读取、负值与溢出结果、除数为 0 的除法/取余与其他操作码保持未知；循环初值与上界位置由调用方拒绝 0；C64 不改变本行 |
| 参数实参协议 | 位置实参与导出签名逐槽对应；i64 槽位在 V8 执行器前加 `i64:` 前缀并转换为 `BigInt`，wasm5 接收十进制文本；i32 槽位不加前缀 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call`；C45–C47 的前缀实参只影响直接 `call` 的实参已知性，不改变边权重；C50 的界窗口调用同样按所在位置加权（递减初值在循环外、递增上界在条件内）；C64 不改变边权重 |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `66e1ad96106ed06582af7c3d3d65a37824299c4cc4b9d5adb6bd9823a848d079`（235 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c64_test.txt`（门禁输出）、`docs/evidence/gc_phase_c64_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c64_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C64 扩展 `src/gcprofile/gcrun.mbt` 的 `gc_run_literal_condition` 与 `gc_run_reachable_instrs` 签名，并在 `gc_run_blocked_globals` 中构造不可变条件数组；`src/gcprofile/gcrun_test.mbt` 新增 7 项单测；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c64_test`，并新增 `script/gc_phase_c64_test.py` 与 `script/gc_phase_c64_baseline_test.py`；C51–C63 的契约夹具在 C64 下复跑无改动；Schema 文件不变。文件数从 233 变为 235，摘要整体变化。复算方式与 C2–C63 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C64 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C4–C63 契约不回归 | C63 契约 138/138、C62 契约 138/138、C61 契约 138/138、C60 契约 138/138、C59 契约 138/138、C58 契约 138/138、C57 契约 138/138、C56 契约 138/138、C55 契约 138/138、C54 契约 138/138、C53 契约 138/138、C52 契约 138/138、C51 契约 172/172、C50 契约 121/121、C49 契约 108/108、C48 契约 168/168、C47 契约 129/129、C46 契约 125/125、C45 契约 112/112、C44 契约 104/104、C43 契约 172/172、C42 契约 151/151、C41 契约 151/151、C40 契约 151/151、C39 契约 142/142、C38 契约 304/304、C37 契约 146/146、C26 契约 89/89、C24 契约 123/123、C23 契约 89/89、C22 契约 106/106、C21 契约 196/196、C20 契约 179/179、C19 契约 167/167、C18 契约 145/145、C17 契约 179/179、C16 契约 222/222、C15 契约 188/188 项通过；其余 C4–C14 契约由完整门禁复跑 | 满足 |
| 不可变假开关 then 臂正例 | 入口写入目标 0，递增循环结束后 `global.get 2; if` 的不可变 i32 0 折叠为 0，then 臂写入不可达；来源保持 6，`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 8；可达函数体 2、调用边 1、`max_body_executions` 1 | 满足 |
| 不可变真开关 else 臂正例 | `global.get 2; if; else 写入` 的不可变 i32 1 折叠为 1，else 臂写入不可达；来源保持 6，上界与扣费都是 8 | 满足 |
| 不可变真开关 `br_if` 正例 | `block; global.get 2; br_if 0; 写入; end` 的不可变 i32 1 折叠为 1，分支之后写入不可达；来源保持 6，上界与扣费都是 8 | 满足 |
| 不可变 i64 零 `eqz` else 臂正例 | `global.get 2; i64.eqz` 的不可变 i64 0 折叠为 1，else 臂写入不可达；来源保持 6，上界与扣费都是 8 | 满足 |
| 可变零开关对照 | 同样字节把全局 2 改为可变 i32 0；`global.get 2` 不在条件数组内，按未知处理；then 臂写入可达，分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期条件为 0、写入执行，扣费 8 | 满足 |
| 负不可变开关对照 | 全局 2 是不可变 i32 `i32.const -1`，折叠值超出 0..2^31-1，按未知处理；then 臂写入可达，分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期条件为假、写入执行，扣费 8 | 满足 |
| 真开关 then 臂对照 | 全局 2 是不可变 i32 1，then 臂含写入；条件折叠为真但写入按可达处理并阻止来源，分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期写入执行，扣费 8 | 满足 |
| 预算与上界的关系 | 不可变假开关正例 `--fuel 1` 低于 `static_cost_total=4` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 不可变真开关正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C64 不改变 Schema；C64 契约测试 `script/gc_phase_c64_test.py` 138/138 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 7 个夹具的原模块与插桩模块共 14 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C63 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c64_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 条件判定 | `src/gcprofile/gcrun.mbt` | `gc_run_literal_condition` 的窗口增加 `global.get`（0x23）叶子：按 `condition_i32`/`condition_i64` 的已知值压入 i32/i64 槽位，两处都没有时窗口未知；`i32.const` 直接判定保持 C61 口径 |
| 分析器规则 | `src/gcprofile/gcrun.mbt` | `gc_run_reachable_instrs` 接收两个条件数组并传给 `if` 两臂与 `br_if` 后续指令判定；`gc_run_blocked_globals` 在不动点前构造只含不可变字面定义全局的条件数组；`gc_run_entry_local_value` 传空条件数组，保持 C63 行为；其他规则不变 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明条件窗口可读取不可变字面定义全局的 `global.get`，可变与导入全局仍使条件未知 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 7 项：不可变假/真开关的 then/else 臂、不可变真开关 `br_if`、不可变 i64 零 `eqz`、可变零开关、负不可变开关、真开关 then 臂；`src/gcprofile` 共 682 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1288 项通过 |
| 契约测试 | `script/gc_phase_c64_test.py`、`script/gc_phase_c64_baseline_test.py` | 前者复放 7 个夹具的插桩、4 个有界正例、3 个 fail-closed 对照、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 7 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c64_test`，输出写入 `docs/evidence/gc_phase_c64_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C64 只证明：在 `gc-restricted-1` 的夹具上，`if`/`br_if` 的条件窗口可以读取不可变、字面初始化定义全局的 `global.get` 值，并按折叠结果收窄未执行臂；可变全局、导入全局、负字面初始化、非常量初始化与无法闭合的窗口仍使两臂与后续指令可达。C64 不覆盖：

- 由入口已知局部产生的 `if`/`br_if` 条件（C64 只增加 `global.get` 叶子，不含 `local.get`）；
- 由可变定义全局或导入全局产生的条件（条件数组只含不可变条目，可变条目即使当前假定为常量也不参与）；
- 由常量条件推导出的循环不变量或逐迭代可达性；
- `br_table` 的常量索引收窄；
- 通过调用图或导出集合判定“整个函数体不可达”；
- 跨函数的内联或常量传播；
- 导出可变全局的宿主写入约束与只读链接契约；
- 导入全局作为来源的跨模块初始化；
- 非常量初始化的可变全局；
- 入口前缀之外、支配读取但全函数不同值的唯一写入；
- 读取前存在多个互斥写入、各自折叠出不同值但实际执行路径只写同一值的证明；
- 局部来源不限于常量的写入（参数值、调用结果、内存加载）；
- f32/f64、v128 与引用类型全局；
- 间接调用、尾调用或函数引用调用的返回值组合；
- 非整数类型元组；
- 逐调用边绑定权重与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 已知局部/可变全局条件 | 由入口已知局部或可变/导入全局产生的 `if`/`br_if` 条件（不可变字面全局已由 C64 覆盖） | 有窗口内已知值与逐路径证明，或明确保持两臂可达 |
| 常量索引 br_table | 字面索引与全目标可枚举的 `br_table` | 有索引域与目标枚举证明，或明确保持全目标可达 |
| 不可达函数体 | 导出集合、调用图与元素段之外的整个函数体 | 有入口可达性证明，或明确保持全扫描 |
| 逐迭代可达写入 | 循环体内仅在部分迭代执行的分支写入 | 有逐迭代谓词与终止度量，或明确保持阻止 |
| 导出全局约束 | 宿主写入或导出后只读的模块链接契约 | 有宿主约束或明确拒绝 |
| 全局跨模块 | 导入全局的初始化来源与宿主约束 | 有导入值域或模块链接契约，或明确拒绝 |
| 非整数全局 | f32/f64/v128/引用类型全局的已知值域 | 有各类型规范化规则，或明确拒绝 |
| 支配汇合局部来源 | 分支/循环汇合后唯一或同值写入支配读取的证明 | 有支配关系与逐迭代证明，或明确保持未知 |
| 非局部来源等价 | 参数值、调用结果或内存加载与初始化值相等的证明 | 有调用点值域或加载值域，或明确保持未知 |
| i64 调用结果（扩展） | 带参数、多结果、间接/尾/函数引用调用的返回值 | 有返回值域、带参数传播与调用上下文证明，或明确保持 `loop-cycle` |
| 间接入口 | 导出、元素段、`ref.func` 目标与 `call_ref` | 有入口实参域约束或明确拒绝 |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C64 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C63 基线的关系

`gc-phase-c63-baseline-1` 冻结的是 i64 字面条件子表达式、233 个源文件与源码摘要 `28a6e794…`。C64 把条件窗口的叶子扩展到不可变字面定义全局的 `global.get`，因此 C63 的源码摘要不再对应当前树；C63 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c64_baseline.txt` 为准。

C51–C63 契约在 C64 下复跑，用例数与结论保持 138/138（C51 为 172/172）。C63 基线脚本仍按 C63 语义冻结，不随 C64 重算。C64 的 `global.get` 叶子只读取不可变条目；不含 `global.get` 的条件窗口与 C63 走同一条折叠路径，单一直字面条件的真假判定保持 C61 的原始值口径；C64 的可变全局、导入全局与负字面初始化在 C63 下本来就不在窗口内，因此它们在 C64 下保持未知。

C7–C63 的四种规范循环形状、非单位步长、循环内直接/尾调用与可枚举间接调用边权重、根参数上界、单值/元组参数传播、逐候选最大成本、`local.set`/`local.tee` 实参窗口、全部 i32 二元算术、已知 i32 全局值域、纯 i32 表达式窗口、比较窗口、已知 i64 全局来源、纯 i64 表达式窗口、已知 i64 局部、i64 比较、i32 叶子、i32 比较、i32 二元算术、i32 参数叶子、i64 旋转、i64 参数、i64 有符号扩展、已知值域 0、假比较/`eqz` 折叠、窗口内局部写入、入口直线段多次写入、带 `else` 的同值汇合、无 `else` 同值合并与链式汇合、直接调用实参复用入口写入与分支汇合、零参数 i64 常量调用结果、循环体直线前缀实参、循环体单层同值汇合、循环体嵌套同值汇合、纯 i64 表达式函数体、最小不动点组合、循环界调用结果、未写可变全局、单常量同值写入、常量折叠写入、同段局部来源、入口单写入来源、同值入口多写入来源、不可变全局来源、可变来源最大不动点、不可达写入跳过、`if` 常量条件两臂收窄、`br_if` 字面条件收窄、i32 字面条件表达式与 i64 字面条件子表达式保持不变。C64 不重跑 Phase B 的 3438 个变异体，也不声称扩展改变默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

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
python3 script/gc_phase_c64_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c64_baseline_test.py
python3 script/gc_phase_c63_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c62_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c61_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c60_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c59_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c58_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c57_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c56_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c55_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c54_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c53_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c52_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c51_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c64_test.py` 与 `gc_phase_c64_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C64 契约的不可达写入夹具在辅助函数体循环结束后用不可变全局开关（i32 假/真、真 `br_if`、i64 零 `eqz`）跳过写入；三个可达对照分别使用同字节的可变全局、负不可变初始化与真开关后的 then 臂。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c64-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C64 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 7 个夹具的原模块或插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- 既有契约脚本的预期，或 `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 与 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
