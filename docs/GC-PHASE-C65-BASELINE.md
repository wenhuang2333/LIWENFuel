# Wasm-GC Phase C C65 不可达函数体基线

本文件冻结 `gc-phase-c65-baseline-1`：C64 的写入扫描逐个检查所有定义函数体的 `global.set`，因此一个从未被导出、从未被 `start`、也从未被任何可达函数直接调用的函数体，仍可能把可变全局判定为“被写入”，使依赖该全局的循环上界失去常量性。C65 先计算定义函数体的入口闭包：根集合由函数导出（kind 0x00）与 `start` 函数组成，闭包沿直接 `call`（0x10）与直接 `return_call`（0x12）的已定义目标展开；闭包外的函数体不执行，其 `global.set` 不再进入写入扫描。

C65 的可靠性依赖模块形态闸门。函数引用可以通过表、元素段、`ref.func` 或间接/函数引用调用进入一个直接调用图看不见的函数体，宿主也只能调用导出函数，但 Wasm 模块内的 `call_ref` 等指令仍可能把未导出的函数作为目标。闸门要求模块不含表导入（kind 0x01）、表节（id 4）、元素节（id 9）、`call_indirect`（0x11）、`return_call_indirect`（0x13）、`call_ref`（0x14）、`return_call_ref`（0x15）与 `ref.func`（0xD2），并且任何全局初始化表达式的原始字节都不含 0xD2。闸门成立时，定义函数体只有三种进入方式：被宿主按其函数导出调用、被 `start` 调用、被另一个可达函数体直接调用；导入函数无法取得本模块定义的 funcref，因此不能回调闭包外的函数体。闸门不成立时，整个分析回退到全函数体扫描，C64 及更早的保守结论不变。

本次改动集中在函数入口闭包与写入扫描：

- `gc_run_function_entries_are_closed` 检查闸门：导入表、表/元素透传节、五类引用调用/`ref.func` 操作码与全局初始化原始字节中的 0xD2；任一命中即返回假；
- `gc_run_reachable_functions` 按代码节索引返回可达数组：闸门失败时全部为真；闸门成立时把函数导出与 `start` 映射到定义函数索引，并按直接 `call`/`return_call` 的最小不动点扩展；
- `gc_run_blocked_globals` 取得该数组，只有 `body_reachable` 为真时才把 0x24 写入计入；`gc_run_entry_local_value` 仍按 C63 的全函数同值扫描运行，不使用入口闭包。

C65 不改变循环形状、步长、比较操作码、插桩布局、成本模型、Profile 或 Schema。`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状，报告仍为 `gc-run-report-v2` 的 32 个字段，`receipt_ready=false` 不变。C59–C64 的指令级可达性仍在每个函数体内部生效；C65 增加的是函数体级入口可达性，两者方向不同：前者判断“函数体内某条指令是否执行”，后者判断“这个函数体是否会进入”。

`gc-phase-c65-baseline-1` 的边界规则如下：

- 闸门导入：任何 kind 0x01 的表导入使闸门失败；
- 闸门节：`passthrough` 中 section id 4（表）或 9（元素）使闸门失败；其他透传节不触发；
- 闸门指令：任一函数体出现 0x11、0x13、0x14、0x15 或 0xD2 使闸门失败；0xD2 在全局初始化表达式的原始字节中出现同样使闸门失败；
- 根集合：每个函数导出（kind 0x00）的索引与 `start` 索引；索引须落在定义函数区间（导入函数数 < 索引 < 导入函数数 + 代码节长度）；全局/内存/表导出不作根；
- 闭包边：仅直接 `call`（0x10）与直接 `return_call`（0x12）；目标须为定义函数；间接调用、函数引用调用与导入调用不连边；
- 闭包失败回退：闸门失败时所有定义函数体都按可达处理，扫描结果与 C64 相同；
- 空根：模块无函数导出且无 `start` 时闭包为空；闸门成立时所有函数体都不会被宿主进入，写入扫描可以全部跳过；
- 写入扫描：只有 `gc_run_blocked_globals` 使用入口闭包；`gc_run_entry_local_value` 的全函数同值扫描仍扫描全部函数体，保持 C63–C64 行为；
- 指令级可达：函数体内部的 C59–C64 规则不变；不可达函数体整体跳过，可达函数体内的不可达指令仍按 C59–C64 跳过；
- 不可达函数体只影响 `global.set` 的计数；函数体本身仍参与插桩布局、站点计数与静态成本，报告字段与枚举不变；
- 目标规则、导出与导入、非常量初始化、值域与报告字段均保持 C64 不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C65 夹具。C65 契约在 V8 上核对实际扣费等于声明的上界或对照夹具的实测扣费，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。

- 未调用写入者单写入：根函数体先执行站点，然后 `global.get 0; call 1`；辅助函数体入口 `global.get 1; global.set 0`（全局 0 与全局 1 都是可变 i32 6），随后从 0 起步长 2 的递增循环；第三个函数体只写 `i32.const 4; global.set 0`，既未导出也未被调用，闸门成立，其写入不进入扫描；来源保持 6，`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 8；可达函数体 2、调用边 1、`max_body_executions` 1；
- 未调用写入者双写入：同一结构，未调用函数体连续写 4 与 5，两处都不进入扫描；上界与扣费都是 8；
- 未调用写入者分支写入：未调用函数体在两个 `if` 臂内分别写 4 与 5，两处都不进入扫描；上界与扣费都是 8；
- 导出写入者对照：同一写入函数体额外导出为 `write`（kind 0x00），函数导出进入根集合，写入可达并阻止来源；分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期只调用 `run`，扣费 8；
- `start` 写入者对照：写入函数体类型改为 `()->()` 并设为 `start`，实例化时执行写入，写入可达并阻止来源；分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，计量从导出调用开始，扣费 6；
- 直接调用写入者对照：根函数体在读取全局前直接 `call 2`，写入函数体进入闭包，写入可达并阻止来源；分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期调用写入者，扣费 6；
- 表与元素段闸门对照：模块增加一张 funcref 表与引用写入函数的活动元素段，闸门失败，写入扫描回退为全函数体扫描；写入阻止来源，分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期只调用 `run`，扣费 8。

三个正例的 `static_cost_total` 为 4，`site_count` 为 2，可达函数体 2、调用边 1、`max_body_executions` 1。正例夹具在 `--fuel 1` 低于 `static_cost_total=4` 时报告 `expected-difference`、计量 `fuel_exhausted`、扣费 2 并记录一条预期差异。

C65 只改分析器的函数入口闭包、注释与 CLI 帮助文本，不改变插桩布局、成本模型、Profile 或 Schema；C65 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c64-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C65 冻结时的测量，自 2026-12-08 起取代 `gc-phase-c64-baseline-1`。C64 的不可变全局条件、C63 的 i64 字面条件子表达式、C62 的 i32 字面条件表达式、C61 的字面 `br_if` 收窄、C60 的 `if` 常量条件两臂收窄、C59 的不可达指令跳过、C58 的可变来源最大不动点、C57 的不可变全局来源、C56 的同值入口多写入来源、C55 的入口单写入来源、C54 的同段局部来源、C53 的常量折叠写入、C52 的同值单常量写入、C51 的未写可变全局、C50 的循环界调用结果、C49 的最小不动点组合、C48 的纯 i64 表达式函数体、C47 的循环体嵌套汇合、C46 的循环体同值汇合、C45 的循环体直线前缀实参、C44 的零参数 i64 常量调用结果、C43 的入口写入与分支汇合实参、C42 的无 `else` 同值合并与链式汇合、C41 的带 `else` 直线同值汇合、C40 的入口直线段多次写入、C39 的局部写入窗口、C38 的零值与比较、C37 的 i64 参数元组传播、C36 的 i64 有符号扩展、C35 的 i64 参数、C34 的 i64 旋转、C33 的 i32 参数叶子、C32 的 i32 二元算术、C31 的 i32 比较、C30 的 i32 叶子、C29 的 i64 比较窗口、C28 的已知 i64 局部来源、C27 的纯 i64 表达式窗口、C26 的 i64 全局来源、C25 的比较窗口、C24 的纯 i32 表达式窗口、C23 的 i32 全局循环边界、C22 的已知全局值、C20/C21 的全部 i32 二元算术、C19 的元组传播与 C7–C18 的循环族保持不变。C64 的源码摘要不再表示当前行为，C64 文档与证据保留为历史测量。

C23、C24、C26 与 C51 契约中“写入但未调用”的对照夹具在 C65 下把写入函数导出为入口，保持“可达的 `global.set` 阻止全局常量”的原意；C51–C64 契约复跑后的用例数与结论为 C51 172/172、C64 138/138、其余各自保持原值。C51–C64 基线脚本与证据记录的是各自冻结时的树，不随 C65 重算。C65 的入口闭包只在闸门成立时跳过函数体；含表、元素段、`ref.func` 或间接/函数引用调用的模块与 C64 走同一全扫描路径。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c65-baseline-1` |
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
| 函数入口闭包 | 根为函数导出（kind 0x00）与 `start`；沿直接 `call`（0x10）与直接 `return_call`（0x12）的已定义目标展开；闸门要求无表导入、无表/元素透传节、无 0x11/0x13/0x14/0x15/0xD2 指令、全局初始化原始字节无 0xD2；闸门失败时全部定义函数体按可达处理 |
| 已知全局来源 | 定义全局的初值表达式恰为 `i32.const 0..2^31-1` 或 `i64.const 0..2^63-1`；不可变条目直接可用，可变条目在未被全局导出（kind 0x03）且每一处可达的 `global.set`（0x24）的写入者都折叠出同值同类型非负常量时可用；C52 只认紧邻常量，C53 认纯常量表达式，C54 起窗口的 `local.get` 可读取同一直线段内最近一次 `local.set`/`local.tee` 的折叠值，C55 起同段无写入时还可读取入口直线段内最早一次、早于读取的写入，C56 起该局部每次可达写入都须折叠出同一值，C57 起窗口还可通过 `global.get`（0x23）读取常量初始化的不可变定义全局，C58 起未导出的可变定义全局先按初始化值假定为常量并按最大不动点移除写入不能折叠回初始化值的条目，C59 起不动点与全函数同值扫描跳过确定不可达的指令，C60 起已知假/真条件的未执行 `if` 臂同样跳过，C61 起已知非 0 条件的 `br_if` 之后同层指令同样跳过，C62 起条件可以是 i32 `eqz`、i32 比较与 i32 二元运算折叠出的字面表达式，C63 起字面窗口还接受 i64 子表达式，C64 起条件窗口还可读取不可变字面定义全局的 `global.get`，C65 起写入扫描只统计入口闭包内函数体的写入；导出、导入、非常量初始化、异值写入与其他类型的全局读取保持未知；跨段局部读取、参数与入口局部、调用、转换、异值、未知折叠与零除数阻止；闭包外的函数体写入不再阻止 |
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可按 C12–C47 的实参、局部、i32 全局常量、表达式窗口、比较窗口、带 `else` 的同值汇合与无 `else`/链式汇合取得，已知值域 0..2^31-1，但初值与上界位置仍须 1..2^31-1；i64 递减初值与 i64 递增上界可取自 `i64.const`、`i32.const`、已知定义 i64/i32 全局（C51–C65 起含同值折叠写入且未导出的可变条目）、入口直线段多次写入或 C41/C42 汇合的已知 i64/i32 局部、已知 i32 参数（`--arg` 或调用点传播）、已知 i64 参数（`--arg` 或 C37 调用点传播，0..2^63-1）、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的扩展与 0xC2..0xC4 的 i64 有符号扩展组成的纯 i64 表达式窗口，C50 起还可包含已知非负的零参数单 i64 结果直接调用（0x10），初值与上界位置须 1..2^63-1；C45 的循环体直线前缀实参、C46 的循环体同值汇合与 C47 的嵌套汇合不进入这两个位置；多值/多参数时逐个候选元组独立计算；C65 不改变本行 |
| 参数传播 | 被调函数至少有一个参数、全部参数为整型（i32 或 i64）、不在函数导出/元素段/常量 `ref.func` 声明集合中；实参由调用指令前的类型化栈窗口求值：i32 槽位接受 `i32.const`/已知 i32 `local.get`/已知定义 i32 全局的 `global.get`/0x6A..0x78 的全部 i32 二元运算与 0x45..0x4F 的比较，32 位环绕后记录 0..2^31-1；i64 槽位接受 `i64.const`/已知 i64 `local.get`/已知定义 i64 全局的 `global.get`/0x7C..0x8A 的 i64 二元运算/0x51..0x5A 的 i64 比较/0xAC/0xAD 与 0xC2..0xC4 的扩展/C44 常量、C48 纯表达式或 C49 组合函数体的直接调用结果，记录 0..2^63-1；`local.set`/`local.tee` 按槽位弹出与压回，非参数局部的 `local.get` 只要求最后一次写入位于读取之前（C43 起入口直线段多次写入与 C41/C42 汇合值可用，直接 `call` 不重置调用方局部；C45 起循环体内直接调用点读取最内层循环头到调用的直线前缀写入，C46/C47 起该前缀中的嵌套 void `if`/`else` 按同值汇合恢复）；槽位类型须与参数类型一致；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重，候选元组继续传给下游；C65 的入口闭包不进入实参窗口 |
| 局部传播 | 非参数 i32 局部在入口直线段（首个控制流指令之前）可以写入多次：每次来源为 0..2^31-1 常量、已知参数/局部或透传已知值的 `local.tee`；未知写入把值置为未知，其后已知写入恢复，最后一次写入生效。C41 起，首个控制流若是 void `if`/`else` 且两臂均为直线型，臂末同值写入在汇合点生效；C42 起无 `else` 的 void `if` 只有 then 臂写入分支前相同已知值才合并，首个循环前连续的 void `if`/`else` 可以链式生效；各级汇合后到下一个控制流前的直线段继续更新；首个循环及其之后的写入使该局部未知。C43 起入口扫描把直接 `call` 视为直线型，尾调用、间接调用、函数引用调用与其他控制流仍是屏障。C44/C48/C49 起零参数 i64 直接调用的已知结果可作为 i64 局部的写入值。C45 起循环体内直接调用点另有前缀状态；C46 起该前缀中的 void `if`/`else` 汇合恢复已知值，C47 起汇合可以嵌套，不改变入口直线段的上述规则。i64 局部规则相同，值域 0..2^63-1，写入右值由 i64 表达式窗口求值。0 是已知值，但不是循环初值或上界；C54 的全局写入扫描另用同段最近写入独立判定，C55/C56 再回退到入口最早写入与全函数同值，C57–C64 只扩大写入窗口的来源或跳过不可达写入，C65 只按入口闭包跳过整个函数体，均不改变本行的入口传播 |
| i32 表达式窗口 | 白名单 `i32.const`、已知 i32 局部与已知 i32 参数的 `local.get`、已知定义 i32 全局的 `global.get`、0x6A..0x78 的全部 i32 二元运算、0x45..0x4F 的 i32 比较；C39 起还可包含对非计数器 i32 局部的 `local.set`（0x21）与 `local.tee`（0x22）：写入值须为已知非负 i32，窗口内重建并在后续 `local.get` 读回；写入计数器 L、写入未知值后读取与该窗口外操作码保持 `loop-cycle`；循环初值与上界位置由调用方拒绝 0；C52–C65 只扩大全局来源或跳过不可达写入，直接调用与 `i32.wrap_i64` 保持 `loop-cycle` |
| i64 表达式窗口 | 白名单 `i64.const`、`i32.const`、已知 i64 局部与已知 i32/i64 局部/i32/i64 参数（i32 来自 C12 的 `--arg` 绑定或 C13–C19 的已知元组传播，i64 来自 C35 的 `--arg` 绑定或 C37 的调用点传播）的 `local.get`、已知定义 i64/i32 全局的 `global.get`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的 i32-to-i64 扩展与 0xC2..0xC4 的 i64 有符号扩展；C44 起还包括零参数、单 i64 结果、函数体恰为 `i64.const C`（C ≥ 0）的直接 `call`，C48 起该函数体可放宽为一条覆盖全体的纯 i64 表达式，C49 起表达式内还可引用其他函数体的已知结果，C50 起该已知结果在规范循环的 i64 初值/上界位置同样可用（i32 窗口不接收）；求值维护 i32/i64 类型，i32 叶子、i32 算术与 i32/i64 比较产生 i32，扩展转回 i64，i64 二元运算只取 i64；i32 操作数与结果须在 0..2^31-1 且按 32 位环绕，i64 操作数与结果须在 0..2^63-1，加法/乘法先检查溢出，移位与旋转量取低 6 位，旋转结果按 64 位环绕，有符号扩展只折叠低 8/16/32 位为非负的结果；C39 起还可包含对非计数器 i32/i64 局部的 `local.set`/`local.tee`：窗口栈槽位携带类型，写入值与局部类型一致时重建并在后续 `local.get` 按该类型读回；写入计数器 L、局部类型不符、读取窗口内写入的未知值、参数写入、控制流之后的赋值、计数器读取、负值与溢出结果、除数为 0 的除法/取余与其他操作码保持未知；循环初值与上界位置由调用方拒绝 0；C65 不改变本行 |
| 参数实参协议 | 位置实参与导出签名逐槽对应；i64 槽位在 V8 执行器前加 `i64:` 前缀并转换为 `BigInt`，wasm5 接收十进制文本；i32 槽位不加前缀 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call`；C65 的入口闭包只沿 0x10/0x12 展开，且模块含 0x11/0x13/0x14/0x15/0xD2 时闸门失败 |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call`；C45–C47 的前缀实参只影响直接 `call` 的实参已知性，不改变边权重；C50 的界窗口调用同样按所在位置加权（递减初值在循环外、递增上界在条件内）；C65 不改变边权重 |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `fc8518552d5710a1bb97f72b8f5ed9b025dda152b8bf8db8ae47f2cce1692afe`（237 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c65_test.txt`（门禁输出）、`docs/evidence/gc_phase_c65_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c65_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C65 在 `src/gcprofile/gcrun.mbt` 新增 `gc_run_function_entries_are_closed` 与 `gc_run_reachable_functions`，并把入口闭包接入 `gc_run_blocked_globals`；`src/gcprofile/gcrun_test.mbt` 新增 7 项单测并调整 9 项既有单测的根函数体，使原本未调用的写入辅助函数变为可达；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c65_test`，并新增 `script/gc_phase_c65_test.py` 与 `script/gc_phase_c65_baseline_test.py`；C23、C24、C26 与 C51 契约中未调用写入者的对照夹具把写入函数导出为入口，其余夹具无改动；Schema 文件不变。文件数从 235 变为 237，摘要整体变化。复算方式与 C2–C64 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C65 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C4–C64 契约不回归 | C64 契约 138/138、C63 契约 138/138、C62 契约 138/138、C61 契约 138/138、C60 契约 138/138、C59 契约 138/138、C58 契约 138/138、C57 契约 138/138、C56 契约 138/138、C55 契约 138/138、C54 契约 138/138、C53 契约 138/138、C52 契约 138/138、C51 契约 172/172、C50 契约 121/121、C49 契约 108/108、C48 契约 168/168、C47 契约 129/129、C46 契约 125/125、C45 契约 112/112、C44 契约 104/104、C43 契约 172/172、C42 契约 151/151、C41 契约 151/151、C40 契约 151/151、C39 契约 142/142、C38 契约 304/304、C37 契约 146/146、C26 契约 89/89、C24 契约 123/123、C23 契约 89/89、C22 契约 106/106、C21 契约 196/196、C20 契约 179/179、C19 契约 167/167、C18 契约 145/145、C17 契约 179/179、C16 契约 222/222、C15 契约 188/188 项通过；其余 C4–C14 契约由完整门禁复跑 | 满足 |
| 未调用写入者单写入正例 | 第三个函数体写入 `global.set 0 = 4`，未导出、未设为 `start`、未被直接调用，闸门成立，写入不进入扫描；来源保持 6，`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 8；可达函数体 2、调用边 1、`max_body_executions` 1 | 满足 |
| 未调用写入者双写入正例 | 未调用函数体连续写 4 与 5，两处都不进入扫描；上界与扣费都是 8 | 满足 |
| 未调用写入者分支写入正例 | 未调用函数体在两个 `if` 臂内分别写 4 与 5，两处都不进入扫描；上界与扣费都是 8 | 满足 |
| 导出写入者对照 | 写入函数导出为 `write`，函数导出进入根集合，写入可达并阻止来源；分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期只调用 `run`，扣费 8 | 满足 |
| `start` 写入者对照 | 写入函数设为 `start`，实例化时执行写入，写入可达并阻止来源；分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，计量从导出调用开始，扣费 6 | 满足 |
| 直接调用写入者对照 | 根函数体在读取全局前直接 `call` 写入函数，写入函数进入闭包，写入可达并阻止来源；分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期调用写入者，扣费 6 | 满足 |
| 表与元素段闸门对照 | 模块增加 funcref 表与引用写入函数的活动元素段，闸门失败，全函数体扫描恢复；写入阻止来源，分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期只调用 `run`，扣费 8 | 满足 |
| 预算与上界的关系 | 未调用写入者单写入正例 `--fuel 1` 低于 `static_cost_total=4` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 未调用写入者双写入正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C65 不改变 Schema；C65 契约测试 `script/gc_phase_c65_test.py` 134/134 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 7 个夹具的原模块与插桩模块共 14 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C64 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c65_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 入口闸门 | `src/gcprofile/gcrun.mbt` | `gc_run_function_entries_are_closed` 拒绝表导入、表/元素透传节、0x11/0x13/0x14/0x15/0xD2 指令与全局初始化原始字节中的 0xD2 |
| 分析器规则 | `src/gcprofile/gcrun.mbt` | `gc_run_reachable_functions` 从函数导出与 `start` 出发按直接 `call`/`return_call` 求最小不动点；`gc_run_blocked_globals` 仅在 `body_reachable` 时统计 0x24 写入；`gc_run_entry_local_value` 保持全函数扫描；其他规则不变 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明入口闭包与全扫描回退 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 7 项：未调用写入者的单写入、双写入、分支写入，以及导出写入者、`start` 写入者、直接调用写入者、表与元素段闸门；9 项既有单测的根函数体追加直接调用，使原辅助写入函数可达；`src/gcprofile` 共 689 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1295 项通过 |
| 契约测试 | `script/gc_phase_c65_test.py`、`script/gc_phase_c65_baseline_test.py` | 前者复放 7 个夹具的插桩、3 个有界正例、4 个 fail-closed 对照、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 7 个夹具与预算差异 |
| 既有契约夹具 | `script/gc_phase_c23_test.py`、`script/gc_phase_c24_test.py`、`script/gc_phase_c26_test.py`、`script/gc_phase_c51_test.py` | “写入但未调用”的对照夹具把写入函数导出为入口，保持原意；其他夹具字节不变 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c65_test`，输出写入 `docs/evidence/gc_phase_c65_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C65 只证明：在 `gc-restricted-1` 的夹具上，闸门成立时，未进入函数导出/`start`/直接调用闭包的定义函数体的 `global.set` 不影响可变全局的常量性；导出、`start`、直接调用与表/元素段四种反例仍保持全扫描。C65 不覆盖：

- 通过表、元素段、`ref.func` 或间接/函数引用调用进入的函数体（闸门失败，回退全扫描）；
- 由导入函数回调本模块定义函数的路径（导入函数无法取得本模块 funcref，闸门已排除相关指令）；
- 由常量条件推导出的逐迭代可达性或循环不变量；
- `br_table` 的常量索引收窄；
- 跨函数的内联或常量传播；
- 入口闭包内的函数体内部逐路径写入证明（仍按 C59–C64 的指令级规则）；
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
| 表与引用入口 | 通过表、元素段、`ref.func` 或函数引用调用进入的函数体（C65 已覆盖无这些形态的直接调用闭包） | 有入口实参域与目标枚举证明，或明确保持全扫描 |
| 已知局部/可变全局条件 | 由入口已知局部或可变/导入全局产生的 `if`/`br_if` 条件（不可变字面全局已由 C64 覆盖） | 有窗口内已知值与逐路径证明，或明确保持两臂可达 |
| 常量索引 br_table | 字面索引与全目标可枚举的 `br_table` | 有索引域与目标枚举证明，或明确保持全目标可达 |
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

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C65 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C64 基线的关系

`gc-phase-c64-baseline-1` 冻结的是不可变全局条件、235 个源文件与源码摘要 `66e1ad96…`。C65 增加函数入口闭包并让写入扫描跳过闭包外的函数体，因此 C64 的源码摘要不再对应当前树；C64 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c65_baseline.txt` 为准。

C51–C64 契约在 C65 下复跑，结论保持通过（C51 172/172、C64 138/138，其余各自保持原值）；C23、C24、C26 与 C51 中未调用写入者的对照夹具把写入函数导出为入口，以保持“可达写入阻止全局常量”的原意，其余夹具字节不变。四份基线脚本仍按各自冻结语义，不随 C65 重算。C65 的入口闭包只影响 `gc_run_blocked_globals` 的 `global.set` 计数；不含表、元素段与引用调用的模块在 C64 下本来就只由真实可达写入阻止，C65 把这些模块的不可达函数体从扫描中移除。

C7–C64 的四种规范循环形状、非单位步长、循环内直接/尾调用与可枚举间接调用边权重、根参数上界、单值/元组参数传播、逐候选最大成本、`local.set`/`local.tee` 实参窗口、全部 i32 二元算术、已知 i32 全局值域、纯 i32 表达式窗口、比较窗口、已知 i64 全局来源、纯 i64 表达式窗口、已知 i64 局部、i64 比较、i32 叶子、i32 比较、i32 二元算术、i32 参数叶子、i64 旋转、i64 参数、i64 有符号扩展、已知值域 0、假比较/`eqz` 折叠、窗口内局部写入、入口直线段多次写入、带 `else` 的同值汇合、无 `else` 同值合并与链式汇合、直接调用实参复用入口写入与分支汇合、零参数 i64 常量调用结果、循环体直线前缀实参、循环体单层同值汇合、循环体嵌套同值汇合、纯 i64 表达式函数体、最小不动点组合、循环界调用结果、未写可变全局、单常量同值写入、常量折叠写入、同段局部来源、入口单写入来源、同值入口多写入来源、不可变全局来源、可变来源最大不动点、不可达写入跳过、`if` 常量条件两臂收窄、`br_if` 字面条件收窄、i32 字面条件表达式、i64 字面条件子表达式与不可变全局条件保持不变。C65 不重跑 Phase B 的 3438 个变异体，也不声称扩展改变默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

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
python3 script/gc_phase_c65_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c65_baseline_test.py
python3 script/gc_phase_c64_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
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

`gc_phase_c65_test.py` 与 `gc_phase_c65_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C65 契约的未调用写入者夹具使用三个定义函数：导出的 `run`、`run` 直接调用的 `helper`、既不导出也不被调用的 `writer`；三个对照分别把 `writer` 导出、设为 `start`、由 `run` 直接调用，第四个对照增加 funcref 表与活动元素段。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c65-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C65 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 7 个夹具的原模块或插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- 既有契约脚本的预期，或 `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 与 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
