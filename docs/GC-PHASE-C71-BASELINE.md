# Wasm-GC Phase C C71 字面索引 br_table 基线

本文件冻结 `gc-phase-c71-baseline-1`：C61 收窄已知非 0 条件的 `br_if`，C60 收窄已知条件的 `if`，但 `br_table` 的全部目标始终参与回边判定。只要循环体内的 `br_table` 有一个目标指向循环头，就会被记为非规范回边并给出 `loop-cycle`，即使选择子是紧邻的 `i32.const` 字面值、实际只会跳向块标签。C71 在 `gc_run_branch_layout` 中收窄这类 `br_table`：选择子为紧邻的非负 `i32.const` 字面值时，只有被选中的标签参与回边判定，其余标签不再构成回边。

C71 的可靠性来自 `br_table` 的静态语义。在类型正确的 wasm 中，`br_table` 弹出栈顶 i32 作为无符号索引；紧邻前一条指令产生该值，当前一条指令是 `i32.const C` 时索引就是 C。索引小于目标向量长度时选择 `targets[index]`，大于等于长度时选择 `default` 标签。模块验证保证每个标签深度都指向当前打开的块或循环；因此唯一可达的标签是确定的。C71 只把该标签交给 `gc_run_record_back_edge`。如果选中标签是块或函数帧，不记录回边；如果是循环帧，仍按操作码 0x0E 记为非规范回边并保持 `loop-cycle`（无条件跳回循环头本来就是不终止的循环）。选择子不是紧邻 `i32.const`、`i32.const` 值为负、或数组越界读取失败时返回未知，调用方继续记录全部目标，保持 C61 之前的保守行为。

C71 只改变 `br_table` 的回边枚举，不改变栈求值、可达性、成本或循环形状。`gc_run_reachable_instrs` 仍把 `br_table` 之后的同层指令记为不可达；`gc_run_branch_max` 仍不建模跳转目标，按未跳过计算上界；规范循环仍要求循环体末尾的单条 `br_if` 是唯一回边，并沿用 C10–C70 的初值、上界、步长与函数体成本规则。`gc-run` 的四种形状、`gc-run-report-v2` 的 32 个字段与 `receipt_ready=false` 都不变。

`gc-phase-c71-baseline-1` 的边界规则如下：

- 字面索引在目标向量内：选择 `targets[index]`，其余目标（包括 default）不记录回边；
- 字面索引大于等于目标向量长度：选择 `default`，目标向量不记录回边；
- 负字面索引：不按无符号回绕收窄，全部目标都记录；运行期该值按无符号数落到 default；
- 未知选择子：紧邻指令不是 `i32.const`（包括 `local.get` 或其他可折叠表达式）时全部目标都记录；
- 选中循环标签：`br_table` 仍是操作码 0x0E 的非规范回边，所在循环保持 `loop-cycle`；
- 选中块或外层函数帧：不记录回边，循环的其余 `br_if` 回边按原规则判定；
- `br`（0x0C）与 `br_if`（0x0D）：行为不变；`br_if` 仍须是循环体末尾的唯一回边；
- 可达性：`br_table` 之后的同层指令保持不可达，与操作码本身的选择结果无关；
- 成本：`gc_run_branch_max` 与静态成本不建模跳转目标，收窄只影响形状与上界，不改变站点计数与插桩布局；
- 其他分析：参数传播、已知全局来源、入口闭包、写入扫描与指令级可达规则保持不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C71 夹具。四个夹具共用一个单函数模块 `run(i32) -> i32`：函数声明两个 i32 局部（局部 1 为计数器、局部 2 为恒 0 的选择子），循环体开头的 `block` 内放置选择子与 `br_table`，随后是站点（`ref.null func; ref.test func; drop`）与规范递增循环尾（`local.get 1; i32.const 2; i32.add; local.tee 1; local.get 0; i32.lt_u; br_if 0`）。`gc-run` 以 `--arg 6` 调用 `run`。

- 命中目标向量：选择子 `i32.const 0`，`br_table` 目标向量 `[0]`、default 1（循环头）；索引 0 命中块标签。分析 `branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 6，`static_cost_total=2`、`site_count=1`、可达函数体 1、调用边 0、`max_body_executions=1`；
- 越界取默认标签：选择子 `i32.const 1`，目标向量 `[1]`（循环头）、default 0（块）；索引 1 等于向量长度，取 default 块标签。上界与扣费都是 6，其余计数同上；
- 未知选择子对照：选择子为 `local.get 2`（局部 2 恒 0，但分析器不读取运行时值），全部目标都记录，循环头目标使分析保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期只调用 `run`，扣费 6；
- 负字面选择子对照：选择子 `i32.const -1`，目标向量 `[1]`、default 0；负值不收窄，循环头目标使分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期按无符号索引落到 default 块，扣费 6。

两个正例在 `--fuel 1` 低于 `static_cost_total=2` 时报告 `expected-difference`、计量 `fuel_exhausted`、扣费 2 并记录一条预期差异。

C71 只改分支布局的回边枚举、注释与 CLI 帮助文本，不改变插桩布局、成本模型、Profile、Schema 或默认 Profile 输出；C71 仍不签发收据。这里的 “Phase C” 是承接 `gc-phase-c70-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C71 冻结时的测量，自 2026-12-08 起取代 `gc-phase-c70-baseline-1`。C70 的全局 `ref.func` 入口、C69 的私有表读取入口、C68 的可访问表入口、C67 的空表、C66 的惰性表与元素段、C65 的不可达函数体、C64 的不可变全局条件、C63 的 i64 字面条件子表达式、C62 的 i32 字面条件表达式、C61 的字面 `br_if` 收窄、C60 的 `if` 常量条件两臂收窄、C59 的不可达指令跳过、C58 的可变来源最大不动点、C57 的不可变全局来源、C56 的同值入口多写入来源、C55 的入口单写入来源、C54 的同段局部来源、C53 的常量折叠写入、C52 的同值单常量写入、C51 的未写可变全局、C50 的循环界调用结果、C49 的最小不动点组合、C48 的纯 i64 表达式函数体、C47 的循环体嵌套汇合、C46 的循环体同值汇合、C45 的循环体直线前缀实参、C44 的零参数 i64 常量调用结果、C43 的入口写入与分支汇合实参、C42 的无 `else` 同值合并与链式汇合、C41 的带 `else` 直线同值汇合、C40 的入口直线段多次写入、C39 的局部写入窗口、C38 的零值与比较、C37 的 i64 参数元组传播、C36 的 i64 有符号扩展、C35 的 i64 参数、C34 的 i64 旋转、C33 的 i32 参数叶子、C32 的 i32 二元算术、C31 的 i32 比较、C30 的 i32 叶子、C29 的 i64 比较窗口、C28 的已知 i64 局部来源、C27 的纯 i64 表达式窗口、C26 的 i64 全局来源、C25 的比较窗口、C24 的纯 i32 表达式窗口、C23 的 i32 全局循环边界、C22 的已知全局值、C20/C21 的全部 i32 二元算术、C19 的元组传播与 C7–C18 的循环族保持不变。C70 的源码摘要不再表示当前行为，C70 文档与证据保留为历史测量。

C71 的实现对同一组夹具做了前测与后测：在 C70 源码提交 `9b2f20a` 的临时工作树上构建的原生 CLI 对四个夹具都报告 `control-flow`/`loop-cycle`、`bound=0`、`expected_charge=2`、扣费 6；C71 构建后，两个字面选择子夹具变为 `branch-graph`/`bounded-loop`、上界与扣费 6，两个对照保持 `control-flow`。C1–C70 契约复跑后的用例数与结论为 C2 201/201、C3 117/117、C51 172/172、C65 134/134、C69 108/108、C70 108/108，其余各自保持原值。C51–C70 基线脚本与证据记录的是各自冻结时的树，不随 C71 重算。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c71-baseline-1` |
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
| 函数入口闭包 | 根为函数导出（kind 0x00）、`start`、元素段存在且（有导出/导入表或函数体执行 `table.get`）时的全部元素段函数索引，以及定义全局初始化表达式中的全部 `ref.func` 目标；沿直接 `call`（0x10）与直接 `return_call`（0x12）的已定义目标展开；始终拒绝 0x11/0x13/0x14/0x15 与函数体 0xD2；全局初始化或元素段无法精确解析时前提失败；前提失败时全部定义函数体按可达处理；C71 不改变本行 |
| 已知全局来源 | 定义全局的初值表达式恰为 `i32.const 0..2^31-1` 或 `i64.const 0..2^63-1`；不可变条目直接可用，可变条目在未被全局导出（kind 0x03）且每一处可达的 `global.set`（0x24）的写入者都折叠出同值同类型非负常量时可用；C52 只认紧邻常量，C53 认纯常量表达式，C54 起窗口的 `local.get` 可读取同一直线段内最近一次 `local.set`/`local.tee` 的折叠值，C55 起同段无写入时还可读取入口直线段内最早一次、早于读取的写入，C56 起该局部每次可达写入都须折叠出同一值，C57 起窗口还可通过 `global.get`（0x23）读取常量初始化的不可变定义全局，C58 起未导出的可变定义全局先按初始化值假定为常量并按最大不动点移除写入不能折叠回初始化值的条目，C59 起不动点与全函数同值扫描跳过确定不可达的指令，C60 起已知假/真条件的未执行 `if` 臂同样跳过，C61 起已知非 0 条件的 `br_if` 之后同层指令同样跳过，C62 起条件可以是 i32 `eqz`、i32 比较与 i32 二元运算折叠出的字面表达式，C63 起字面窗口还接受 i64 子表达式，C64 起条件窗口还可读取不可变字面定义全局的 `global.get`，C65 起写入扫描只统计入口闭包内函数体的写入，C66 起表既不导入也不导出且没有 `table.get` 时元素段不再使入口前提失败，C67 起没有元素段时表导入、表导出与 `table.get` 不再使入口前提失败，C68 起元素段存在且有导出/导入表时元素段函数索引成为入口、`table.get` 同样放行，C69 起没有可访问表但函数体执行 `table.get` 时元素段函数索引同样成为入口，C70 起全局初始化中的 `ref.func` 目标成为入口、元素表达式段的 `global.get` 不再使前提失败；导出、导入、非常量初始化、异值写入与其他类型的全局读取保持未知；跨段局部读取、参数与入口局部、调用、转换、异值、未知折叠与零除数阻止；闭包外的函数体写入不再阻止；C71 不改变本行 |
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可按 C12–C47 的实参、局部、i32 全局常量、表达式窗口、比较窗口、带 `else` 的同值汇合与无 `else`/链式汇合取得，已知值域 0..2^31-1，但初值与上界位置仍须 1..2^31-1；i64 递减初值与 i64 递增上界可取自 `i64.const`、`i32.const`、已知定义 i64/i32 全局（C51–C70 起含同值折叠写入且未导出的可变条目）、入口直线段多次写入或 C41/C42 汇合的已知 i64/i32 局部、已知 i32 参数（`--arg` 或调用点传播）、已知 i64 参数（`--arg` 或 C37 调用点传播，0..2^63-1）、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的扩展与 0xC2..0xC4 的 i64 有符号扩展组成的纯 i64 表达式窗口，C50 起还可包含已知非负的零参数单 i64 结果直接调用（0x10），初值与上界位置须 1..2^63-1；C45 的循环体直线前缀实参、C46 的循环体同值汇合与 C47 的嵌套汇合不进入这两个位置；多值/多参数时逐个候选元组独立计算；元素段声明与常量 `ref.func` 引用的函数不接收导出或调用点实参，其循环按未知界处理；C71 的 `br_table` 收窄只改变回边枚举，不改变本行 |
| 参数传播 | 被调函数至少有一个参数、全部参数为整型（i32 或 i64）、不在函数导出/元素段/常量 `ref.func` 声明集合中；实参由调用指令前的类型化栈窗口求值：i32 槽位接受 `i32.const`/已知 i32 `local.get`/已知定义 i32 全局的 `global.get`/0x6A..0x78 的全部 i32 二元运算与 0x45..0x4F 的比较，32 位环绕后记录 0..2^31-1；i64 槽位接受 `i64.const`/已知 i64 `local.get`/已知定义 i64 全局的 `global.get`/0x7C..0x8A 的 i64 二元运算/0x51..0x5A 的 i64 比较/0xAC/0xAD 与 0xC2..0xC4 的扩展/C44 常量、C48 纯表达式或 C49 组合函数体的直接调用结果，记录 0..2^63-1；`local.set`/`local.tee` 按槽位弹出与压回，非参数局部的 `local.get` 只要求最后一次写入位于读取之前（C43 起入口直线段多次写入与 C41/C42 汇合值可用，直接 `call` 不重置调用方局部；C45 起循环体内直接调用点读取最内层循环头到调用的直线前缀写入，C46/C47 起该前缀中的嵌套 void `if`/`else` 按同值汇合恢复）；槽位类型须与参数类型一致；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重，候选元组继续传给下游；C70 的全局 `ref.func` 目标与元素目标不进入实参窗口；C71 不改变本行 |
| 局部传播 | 非参数 i32 局部在入口直线段（首个控制流指令之前）可以写入多次：每次来源为 0..2^31-1 常量、已知参数/局部或透传已知值的 `local.tee`；未知写入把值置为未知，其后已知写入恢复，最后一次写入生效。C41 起，首个控制流若是 void `if`/`else` 且两臂均为直线型，臂末同值写入在汇合点生效；C42 起无 `else` 的 void `if` 只有 then 臂写入分支前相同已知值才合并，首个循环前连续的 void `if`/`else` 可以链式生效；各级汇合后到下一个控制流前的直线段继续更新；首个循环及其之后的写入使该局部未知。C43 起入口扫描把直接 `call` 视为直线型，尾调用、间接调用、函数引用调用与其他控制流仍是屏障。C44/C48/C49 起零参数 i64 直接调用的已知结果可作为 i64 局部的写入值。C45 起循环体内直接调用点另有前缀状态；C46 起该前缀中的 void `if`/`else` 汇合恢复已知值，C47 起汇合可以嵌套，不改变入口直线段的上述规则。i64 局部规则相同，值域 0..2^63-1，写入右值由 i64 表达式窗口求值。0 是已知值，但不是循环初值或上界；C54 的全局写入扫描另用同段最近写入独立判定，C55/C56 再回退到入口最早写入与全函数同值，C57–C64 只扩大写入窗口的来源或跳过不可达写入，C65 只按入口闭包跳过整个函数体，C66–C70 只放宽入口前提的表、元素段与全局引用判定，C71 只收窄 `br_table` 的回边，均不改变本行的入口传播 |
| i32 表达式窗口 | 白名单 `i32.const`、已知 i32 局部与已知 i32 参数的 `local.get`、已知定义 i32 全局的 `global.get`、0x6A..0x78 的全部 i32 二元运算、0x45..0x4F 的 i32 比较；C39 起还可包含对非计数器 i32 局部的 `local.set`（0x21）与 `local.tee`（0x22）：写入值须为已知非负 i32，窗口内重建并在后续 `local.get` 读回；写入计数器 L、写入未知值后读取与该窗口外操作码保持 `loop-cycle`；循环初值与上界位置由调用方拒绝 0；C52–C71 只扩大全局来源、跳过不可达写入或收窄 `br_table` 回边，直接调用与 `i32.wrap_i64` 保持 `loop-cycle` |
| i64 表达式窗口 | 白名单 `i64.const`、`i32.const`、已知 i64 局部与已知 i32/i64 局部/i32/i64 参数（i32 来自 C12 的 `--arg` 绑定或 C13–C19 的已知元组传播，i64 来自 C35 的 `--arg` 绑定或 C37 的调用点传播）的 `local.get`、已知定义 i64/i32 全局的 `global.get`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的 i32-to-i64 扩展与 0xC2..0xC4 的 i64 有符号扩展；C44 起还包括零参数、单 i64 结果、函数体恰为 `i64.const C`（C ≥ 0）的直接 `call`，C48 起该函数体可放宽为一条覆盖全体的纯 i64 表达式，C49 起表达式内还可引用其他函数体的已知结果，C50 起该已知结果在规范循环的 i64 初值/上界位置同样可用（i32 窗口不接收）；求值维护 i32/i64 类型，i32 叶子、i32 算术与 i32/i64 比较产生 i32，扩展转回 i64，i64 二元运算只取 i64；i32 操作数与结果须在 0..2^31-1 且按 32 位环绕，i64 操作数与结果须在 0..2^63-1，加法/乘法先检查溢出，移位与旋转量取低 6 位，旋转结果按 64 位环绕，有符号扩展只折叠低 8/16/32 位为非负的结果；C39 起还可包含对非计数器 i32/i64 局部的 `local.set`/`local.tee`：窗口栈槽位携带类型，写入值与局部类型一致时重建并在后续 `local.get` 按该类型读回；写入计数器 L、局部类型不符、读取窗口内写入的未知值、参数写入、控制流之后的赋值、计数器读取、负值与溢出结果、除数为 0 的除法/取余与其他操作码保持未知；循环初值与上界位置由调用方拒绝 0；C71 不改变本行 |
| 参数实参协议 | 位置实参与导出签名逐槽对应；i64 槽位在 V8 执行器前加 `i64:` 前缀并转换为 `BigInt`，wasm5 接收十进制文本；i32 槽位不加前缀 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call`；C65 的入口闭包只沿 0x10/0x12 展开，且模块含 0x11/0x13/0x14/0x15 或函数体 0xD2 时前提失败；C70 起全局初始化中的 0xD2 不再使前提失败，改为收集目标；C71 不改变本行 |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call`；C45–C47 的前缀实参只影响直接 `call` 的实参已知性，不改变边权重；C50 的界窗口调用同样按所在位置加权（递减初值在循环外、递增上界在条件内）；C71 不改变边权重 |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `1a4e6814512c1902cf09ab5bac1e0c42fc2032c6ebc1fa886cb98eb8eccb5014`（249 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c71_test.txt`（门禁输出）、`docs/evidence/gc_phase_c71_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c71_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C71 修改 `src/gcprofile/gcrun.mbt` 的 `br_table` 回边枚举，新增 `gc_run_literal_br_table_depth`；`src/gcprofile/gcrun_test.mbt` 新增 4 项单测与 `gc71_test_body` 构造器；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c71_test`，并新增 `script/gc_phase_c71_test.py` 与 `script/gc_phase_c71_baseline_test.py`；Schema 文件不变。文件数从 247 变为 249，摘要整体变化。复算方式与 C2–C70 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C71 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C4–C70 契约不回归 | C70 契约 108/108、C69 契约 108/108、C65 契约 134/134、C51 契约 172/172、C3 契约 117/117、C2 契约 201/201 复跑通过；其余 C4–C64 契约由完整门禁复跑 | 满足 |
| 字面索引命中目标向量 | 选择子 `i32.const 0`，`br_table` 目标向量 `[0]`、default 1（循环头）；只有块标签参与回边，分析 `branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 6，`static_cost_total=2`、`site_count=1`、可达函数体 1、调用边 0、`max_body_executions=1` | 满足 |
| 越界取默认标签 | 选择子 `i32.const 1`，目标向量 `[1]`、default 0（块）；索引等于向量长度，default 块标签参与回边，上界与扣费都是 6 | 满足 |
| 未知选择子对照 | 选择子为 `local.get 2`；全部目标都记录，循环头目标使分析保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 6 | 满足 |
| 负字面选择子对照 | 选择子 `i32.const -1`，目标向量 `[1]`、default 0；负值不收窄，循环头目标使分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期按无符号索引落到 default 块，扣费 6 | 满足 |
| 前后差分 | C70 源码提交 `9b2f20a` 构建的 CLI 对四个夹具都报告 `control-flow`/`loop-cycle`、`bound=0`、`expected_charge=2`、扣费 6；C71 构建后两个字面夹具变为 `branch-graph`、上界与扣费 6，两个对照保持原状 | 满足 |
| 预算与上界的关系 | 字面命中的正例 `--fuel 1` 低于 `static_cost_total=2` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 字面命中的正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C71 不改变 Schema；C71 契约测试 `script/gc_phase_c71_test.py` 91/91 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 4 个夹具的原模块与插桩模块共 8 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C70 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c71_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 分支布局 | `src/gcprofile/gcrun.mbt` | `gc_run_branch_layout` 对 `br_table` 先调用 `gc_run_literal_br_table_depth`；紧邻非负 `i32.const` 时只记录选中标签（索引小于向量长度取对应项，否则取 default），未知或负字面选择子仍记录全部目标；选中循环标签仍按 0x0E 记为非规范回边 |
| 字面选择子判定 | `src/gcprofile/gcrun.mbt` | `gc_run_literal_br_table_depth` 只读取 `instrs[k-1]` 的 `i32.const` 立即数；负值、非 `i32.const` 生产者、截断或越界数组返回 -1 |
| 分析器规则 | `src/gcprofile/gcrun.mbt` | 可达性、成本、循环形状、参数传播、全局来源与入口闭包不变；`br_if` 回边仍须位于循环体末尾 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明字面选择子的回边收窄与未知/负值选择子的保守行为 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 4 项：命中目标向量、越界取默认标签、未知选择子、负字面选择子；`gc71_test_body` 构造含两个局部、嵌套 `block` 与规范递增循环尾的函数体；`src/gcprofile` 共 710 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1316 项通过 |
| 契约测试 | `script/gc_phase_c71_test.py`、`script/gc_phase_c71_baseline_test.py` | 前者复放 4 个夹具的插桩、2 个有界正例、2 个 fail-closed 对照、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 4 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c71_test`，输出写入 `docs/evidence/gc_phase_c71_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C71 只证明：在 `gc-restricted-1` 的夹具上，`br_table` 的选择子为紧邻的非负 `i32.const` 字面值时，未命中的标签不再构成回边，含该表的规范循环仍可给出上界。C71 不覆盖：

- 选择子来自 `local.get`、参数、全局或其他可折叠表达式的情况（仍按全部目标处理）；
- 负字面索引按无符号语义落到 default 的精确收窄（保持全部目标）；
- 选中循环标签的 `br_table` 作为可终止循环的证明（保持 `loop-cycle`）；
- 多目标 `br_table` 按值域枚举全部可能索引；
- 扩展常量表达式、元素 GC 构造、间接入口与真实 MoonBit wasm-gc 产物；
- 已知局部/可变全局条件、逐迭代可达写入、支配汇合局部来源与非局部来源等价；
- 导出全局的宿主写入约束与只读链接契约、导入全局的跨模块初始化；
- 非整数全局与 f32/f64/v128 值域；
- 带参数、多结果、间接/尾/函数引用调用的 i64 调用结果；
- 可变边界循环、尾调用环与导入调用；
- 逐调用边绑定权重与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 扩展常量表达式 | 偏移与全局初始化中的 `i32.add`/`i32.sub`/`i32.mul` 等扩展常量，与模块解码器的支持范围同步 | 有逐操作码解析与目标枚举，或明确保持 `LF-E002` 拒绝 |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 已知局部/可变全局条件 | 由入口已知局部或可变/导入全局产生的 `if`/`br_if` 条件（不可变字面全局已由 C64 覆盖） | 有窗口内已知值与逐路径证明，或明确保持两臂可达 |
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

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C71 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
