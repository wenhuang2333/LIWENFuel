# Wasm-GC Phase C C68 可调用表入口基线

本文件冻结 `gc-phase-c68-baseline-1`：C66 让既不导入也不导出、且模块内不执行 `table.get` 的定义表与元素段保持惰性；C67 在没有元素段时把表本身视为惰性。C68 处理剩下的组合：模块含元素段，且至少一张表被导出或导入。此类表由宿主持有，宿主可以读取表中的函数引用并调用它们；模块自己也可以用 `table.copy`、`table.init`、`table.set`、`table.fill` 把私有表中的元素函数搬进可访问表。因此元素段中的函数索引必须成为函数入口闭包的根，而不是让整个模块回退为全函数体扫描。

C68 的可靠性依赖两个结构事实。第一，函数引用进入表的唯一来源是元素段：`ref.func`（0xD2）与间接/函数引用调用（0x11、0x13、0x14、0x15）在所有情况下使前提失败，`table.get` 只能读回表中已有的引用，`table.grow` 的初值、`table.set`/`table.fill` 的写入值同样只能来自 `ref.null`、`table.get` 或元素段中的函数引用，模块无法凭空制造本模块函数的引用。第二，被导出或导入的表由宿主持有：宿主可以直接读取活动段初始化的表项，模块也可以用 `table.init` 把被动段写入该表，或用 `table.copy` 把任意私有表的表项复制进来。因此“所有元素段中出现的函数索引”是该宿主可调用集合的保守超集；把全部元素目标设为入口，既覆盖活动段直接写入的函数，也覆盖被动段与从私有表复制进来的函数。声明段中的函数同样计入，虽然它们不能经 `table.init` 写入，多算入口只会多扫函数体，不会漏扫。

可访问表存在时，`table.get` 读到的只可能是元素段中的函数引用或空引用；这些函数已经全部是入口，因此 `table.get` 不再使前提失败。没有可访问表时，C66 的规则保持不变：模块仍可用 `table.get` 取得元素函数引用，并通过返回 funcref 的导出函数或 funcref 全局把它交给宿主，所以 `table.get` 继续使前提失败，元素段保持惰性。

C68 的元素段解析支持全部八种段标志：索引式段（flags 0–3）读取函数索引向量，表达式段（flags 4–7）读取 `ref.func` 并跳过 `ref.null`。活动段与被动段的偏移表达式接受 `i32.const` 与 `global.get`；元素类型接受 `funcref`、`externref` 以及 `ref null`/`ref` 加堆类型的编码。无法解析的段结构（如表达式中的其他指令、扩展常量偏移）使前提失败并回退全函数体扫描，而不是跳过入口。

C68 不改变形状分析：元素段声明的函数仍然不在参数传播的候选中，导出的 `--arg` 实参与直接调用点实参都不会传播给它们，因为它们可能被宿主以任意实参调用；这类函数体内的规范循环继续按未知初值/上界处理。正例因此使用无参数的额外目标函数，循环界由根函数经直接调用传播给 `helper`。C68 只扩大函数入口闭包的根集合，不改变循环形状、步长、比较操作码、插桩布局、成本模型、Profile 或 Schema。`gc-run` 仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow` 四种形状，报告仍为 `gc-run-report-v2` 的 32 个字段，`receipt_ready=false` 不变。

`gc-phase-c68-baseline-1` 的边界规则如下：

- 无元素节：表保持 C67 的惰性，表导入、表导出与 `table.get` 不使前提失败；
- 元素节存在且有可访问表：表导入（kind 0x01）、表导出（kind 0x01）与 `table.get` 不使前提失败；元素段中全部定义函数索引成为入口；
- 元素节存在且无可访问表：元素段保持 C66 的惰性，`table.get` 使前提失败；
- 可访问表判定：出现任一 kind 0x01 的导入或任一 kind 0x01 的导出；
- 元素目标：索引式与表达式段的函数索引都计入，含活动、被动与声明段；导入函数索引不进入定义函数体闭包；
- 元素解析失败：未知标志、未知偏移表达式、未知元素类型、未知表达式指令或尾随字节都使前提失败；
- 间接与引用调用：0x11、0x13、0x14、0x15 在所有情况下使前提失败；
- `ref.func`：函数体中的 0xD2 与全局初始化原始字节中的 0xD2 在所有情况下使前提失败；
- 其他表指令：`table.set`、`table.size`、`table.grow`、`table.fill`、`table.copy`、`table.init` 与 `elem.drop` 不单独使前提失败；有可访问表时它们的目标函数已由元素段入口覆盖；
- 参数传播：元素段声明的函数保持“宿主可能以任意实参调用”，不接收导出的 `--arg` 或调用点实参；函数体内的规范循环按未知界处理；
- 空根：模块无函数导出、无 `start`、无元素段时闭包为空；
- 写入扫描：只有 `gc_run_blocked_globals` 使用入口闭包；`gc_run_entry_local_value` 的全函数同值扫描保持 C63–C67 行为；
- 指令级可达：函数体内部的 C59–C67 规则不变；
- 不可达函数体只影响 `global.set` 的计数；函数体、表与元素段仍参与插桩布局、站点计数与静态成本，报告字段与枚举不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C68 夹具。C68 契约在 V8 上核对实际扣费等于声明的上界或对照夹具的实测扣费，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。

- 导出表索引目标：根函数体先执行站点，然后 `global.get 0; call 1`；辅助函数体入口 `global.get 1; global.set 0`（全局 0 与全局 1 都是可变 i32 6），随后从 0 起步长 2 的递增循环；第三个函数体为空（`end`），未导出也未被调用；模块有一张导出为 `tab` 的 funcref 表，元素段为活动索引式（flags 0），目标函数索引 2；前提成立，第三个函数体成为入口但不写全局，写入扫描不增加来源；来源保持 6，`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 8；可达函数体 2、调用边 1、`max_body_executions` 1；
- 表达式段目标：同一结构把元素段换成表达式段（flags 4），表达式的函数索引为 2；前提成立，上界与扣费都是 8；
- 被动段目标：同一结构把元素段换成被动索引式段（flags 1），函数索引为 2；前提成立，上界与扣费都是 8；
- 导出表写入目标对照：元素段仍以函数索引 2 为目标，但第三个函数体执行 `i32.const 4; global.set 0`；该函数因元素段成为入口，全局 0 被阻止，辅助函数的循环界未知；分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期只调用 `run`，扣费 8；
- 私有表 `table.get` 对照：表不导出，根函数体执行 `i32.const 0; table.get 0; drop` 后调用辅助函数；没有可访问表，`table.get` 使前提失败，全函数体扫描恢复；写入阻止来源，分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期只调用 `run`，扣费 8。

导入表由单元测试覆盖：`gc c68: an imported table's element target keeps the closure closed` 使用同样的空目标函数与导入表，闭包成立且分析为有界循环。契约不执行导入表夹具，因为 `gc-run` 的运行期适配器不为导入表提供宿主实例。

三个正例的 `static_cost_total` 为 4，`site_count` 为 2，可达函数体 2、调用边 1、`max_body_executions` 1。正例夹具在 `--fuel 1` 低于 `static_cost_total=4` 时报告 `expected-difference`、计量 `fuel_exhausted`、扣费 2 并记录一条预期差异。

C68 只改分析器的函数入口前提、注释与 CLI 帮助文本，不改变插桩布局、成本模型、Profile 或 Schema；C68 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c67-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C68 冻结时的测量，自 2026-12-08 起取代 `gc-phase-c67-baseline-1`。C67 的空表、C66 的惰性表与元素段、C65 的不可达函数体、C64 的不可变全局条件、C63 的 i64 字面条件子表达式、C62 的 i32 字面条件表达式、C61 的字面 `br_if` 收窄、C60 的 `if` 常量条件两臂收窄、C59 的不可达指令跳过、C58 的可变来源最大不动点、C57 的不可变全局来源、C56 的同值入口多写入来源、C55 的入口单写入来源、C54 的同段局部来源、C53 的常量折叠写入、C52 的同值单常量写入、C51 的未写可变全局、C50 的循环界调用结果、C49 的最小不动点组合、C48 的纯 i64 表达式函数体、C47 的循环体嵌套汇合、C46 的循环体同值汇合、C45 的循环体直线前缀实参、C44 的零参数 i64 常量调用结果、C43 的入口写入与分支汇合实参、C42 的无 `else` 同值合并与链式汇合、C41 的带 `else` 直线同值汇合、C40 的入口直线段多次写入、C39 的局部写入窗口、C38 的零值与比较、C37 的 i64 参数元组传播、C36 的 i64 有符号扩展、C35 的 i64 参数、C34 的 i64 旋转、C33 的 i32 参数叶子、C32 的 i32 二元算术、C31 的 i32 比较、C30 的 i32 叶子、C29 的 i64 比较窗口、C28 的已知 i64 局部来源、C27 的纯 i64 表达式窗口、C26 的 i64 全局来源、C25 的比较窗口、C24 的纯 i32 表达式窗口、C23 的 i32 全局循环边界、C22 的已知全局值、C20/C21 的全部 i32 二元算术、C19 的元组传播与 C7–C18 的循环族保持不变。C67 的源码摘要不再表示当前行为，C67 文档与证据保留为历史测量。

C67 契约的夹具要么没有元素段，要么无可访问表，因此 C68 下语义不变：空表正例仍得上界，导出元素段表与 `table.get` 对照仍为 `control-flow`。C1–C67 契约复跑后的用例数与结论为 C51 172/172、C65 134/134、C66 108/108、C67 108/108，其余各自保持原值。C51–C67 基线脚本与证据记录的是各自冻结时的树，不随 C68 重算。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c68-baseline-1` |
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
| 函数入口闭包 | 根为函数导出（kind 0x00）、`start`，以及元素段存在且有导出/导入表时的全部元素段函数索引；沿直接 `call`（0x10）与直接 `return_call`（0x12）的已定义目标展开；始终拒绝 0x11/0x13/0x14/0x15/0xD2 与全局初始化 0xD2；元素节存在且无可访问表时拒绝 0x25；元素段无法解析时前提失败；前提失败时全部定义函数体按可达处理 |
| 已知全局来源 | 定义全局的初值表达式恰为 `i32.const 0..2^31-1` 或 `i64.const 0..2^63-1`；不可变条目直接可用，可变条目在未被全局导出（kind 0x03）且每一处可达的 `global.set`（0x24）的写入者都折叠出同值同类型非负常量时可用；C52 只认紧邻常量，C53 认纯常量表达式，C54 起窗口的 `local.get` 可读取同一直线段内最近一次 `local.set`/`local.tee` 的折叠值，C55 起同段无写入时还可读取入口直线段内最早一次、早于读取的写入，C56 起该局部每次可达写入都须折叠出同一值，C57 起窗口还可通过 `global.get`（0x23）读取常量初始化的不可变定义全局，C58 起未导出的可变定义全局先按初始化值假定为常量并按最大不动点移除写入不能折叠回初始化值的条目，C59 起不动点与全函数同值扫描跳过确定不可达的指令，C60 起已知假/真条件的未执行 `if` 臂同样跳过，C61 起已知非 0 条件的 `br_if` 之后同层指令同样跳过，C62 起条件可以是 i32 `eqz`、i32 比较与 i32 二元运算折叠出的字面表达式，C63 起字面窗口还接受 i64 子表达式，C64 起条件窗口还可读取不可变字面定义全局的 `global.get`，C65 起写入扫描只统计入口闭包内函数体的写入，C66 起表既不导入也不导出且没有 `table.get` 时元素段不再使入口前提失败，C67 起没有元素段时表导入、表导出与 `table.get` 不再使入口前提失败，C68 起元素段存在且有导出/导入表时元素段函数索引成为入口、`table.get` 同样放行；导出、导入、非常量初始化、异值写入与其他类型的全局读取保持未知；跨段局部读取、参数与入口局部、调用、转换、异值、未知折叠与零除数阻止；闭包外的函数体写入不再阻止 |
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可按 C12–C47 的实参、局部、i32 全局常量、表达式窗口、比较窗口、带 `else` 的同值汇合与无 `else`/链式汇合取得，已知值域 0..2^31-1，但初值与上界位置仍须 1..2^31-1；i64 递减初值与 i64 递增上界可取自 `i64.const`、`i32.const`、已知定义 i64/i32 全局（C51–C68 起含同值折叠写入且未导出的可变条目）、入口直线段多次写入或 C41/C42 汇合的已知 i64/i32 局部、已知 i32 参数（`--arg` 或调用点传播）、已知 i64 参数（`--arg` 或 C37 调用点传播，0..2^63-1）、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的扩展与 0xC2..0xC4 的 i64 有符号扩展组成的纯 i64 表达式窗口，C50 起还可包含已知非负的零参数单 i64 结果直接调用（0x10），初值与上界位置须 1..2^63-1；C45 的循环体直线前缀实参、C46 的循环体同值汇合与 C47 的嵌套汇合不进入这两个位置；多值/多参数时逐个候选元组独立计算；元素段声明的函数不接收导出或调用点实参，其循环按未知界处理；C68 不改变本行 |
| 参数传播 | 被调函数至少有一个参数、全部参数为整型（i32 或 i64）、不在函数导出/元素段/常量 `ref.func` 声明集合中；实参由调用指令前的类型化栈窗口求值：i32 槽位接受 `i32.const`/已知 i32 `local.get`/已知定义 i32 全局的 `global.get`/0x6A..0x78 的全部 i32 二元运算与 0x45..0x4F 的比较，32 位环绕后记录 0..2^31-1；i64 槽位接受 `i64.const`/已知 i64 `local.get`/已知定义 i64 全局的 `global.get`/0x7C..0x8A 的 i64 二元运算/0x51..0x5A 的 i64 比较/0xAC/0xAD 与 0xC2..0xC4 的扩展/C44 常量、C48 纯表达式或 C49 组合函数体的直接调用结果，记录 0..2^63-1；`local.set`/`local.tee` 按槽位弹出与压回，非参数局部的 `local.get` 只要求最后一次写入位于读取之前（C43 起入口直线段多次写入与 C41/C42 汇合值可用，直接 `call` 不重置调用方局部；C45 起循环体内直接调用点读取最内层循环头到调用的直线前缀写入，C46/C47 起该前缀中的嵌套 void `if`/`else` 按同值汇合恢复）；槽位类型须与参数类型一致；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重，候选元组继续传给下游；C68 的入口闭包与元素目标不进入实参窗口 |
| 局部传播 | 非参数 i32 局部在入口直线段（首个控制流指令之前）可以写入多次：每次来源为 0..2^31-1 常量、已知参数/局部或透传已知值的 `local.tee`；未知写入把值置为未知，其后已知写入恢复，最后一次写入生效。C41 起，首个控制流若是 void `if`/`else` 且两臂均为直线型，臂末同值写入在汇合点生效；C42 起无 `else` 的 void `if` 只有 then 臂写入分支前相同已知值才合并，首个循环前连续的 void `if`/`else` 可以链式生效；各级汇合后到下一个控制流前的直线段继续更新；首个循环及其之后的写入使该局部未知。C43 起入口扫描把直接 `call` 视为直线型，尾调用、间接调用、函数引用调用与其他控制流仍是屏障。C44/C48/C49 起零参数 i64 直接调用的已知结果可作为 i64 局部的写入值。C45 起循环体内直接调用点另有前缀状态；C46 起该前缀中的 void `if`/`else` 汇合恢复已知值，C47 起汇合可以嵌套，不改变入口直线段的上述规则。i64 局部规则相同，值域 0..2^63-1，写入右值由 i64 表达式窗口求值。0 是已知值，但不是循环初值或上界；C54 的全局写入扫描另用同段最近写入独立判定，C55/C56 再回退到入口最早写入与全函数同值，C57–C64 只扩大写入窗口的来源或跳过不可达写入，C65 只按入口闭包跳过整个函数体，C66–C68 只放宽入口前提的表与元素段判定，均不改变本行的入口传播 |
| i32 表达式窗口 | 白名单 `i32.const`、已知 i32 局部与已知 i32 参数的 `local.get`、已知定义 i32 全局的 `global.get`、0x6A..0x78 的全部 i32 二元运算、0x45..0x4F 的 i32 比较；C39 起还可包含对非计数器 i32 局部的 `local.set`（0x21）与 `local.tee`（0x22）：写入值须为已知非负 i32，窗口内重建并在后续 `local.get` 读回；写入计数器 L、写入未知值后读取与该窗口外操作码保持 `loop-cycle`；循环初值与上界位置由调用方拒绝 0；C52–C68 只扩大全局来源或跳过不可达写入，直接调用与 `i32.wrap_i64` 保持 `loop-cycle` |
| i64 表达式窗口 | 白名单 `i64.const`、`i32.const`、已知 i64 局部与已知 i32/i64 局部/i32/i64 参数（i32 来自 C12 的 `--arg` 绑定或 C13–C19 的已知元组传播，i64 来自 C35 的 `--arg` 绑定或 C37 的调用点传播）的 `local.get`、已知定义 i64/i32 全局的 `global.get`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较、0xAC/0xAD 的 i32-to-i64 扩展与 0xC2..0xC4 的 i64 有符号扩展；C44 起还包括零参数、单 i64 结果、函数体恰为 `i64.const C`（C ≥ 0）的直接 `call`，C48 起该函数体可放宽为一条覆盖全体的纯 i64 表达式，C49 起表达式内还可引用其他函数体的已知结果，C50 起该已知结果在规范循环的 i64 初值/上界位置同样可用（i32 窗口不接收）；求值维护 i32/i64 类型，i32 叶子、i32 算术与 i32/i64 比较产生 i32，扩展转回 i64，i64 二元运算只取 i64；i32 操作数与结果须在 0..2^31-1 且按 32 位环绕，i64 操作数与结果须在 0..2^63-1，加法/乘法先检查溢出，移位与旋转量取低 6 位，旋转结果按 64 位环绕，有符号扩展只折叠低 8/16/32 位为非负的结果；C39 起还可包含对非计数器 i32/i64 局部的 `local.set`/`local.tee`：窗口栈槽位携带类型，写入值与局部类型一致时重建并在后续 `local.get` 按该类型读回；写入计数器 L、局部类型不符、读取窗口内写入的未知值、参数写入、控制流之后的赋值、计数器读取、负值与溢出结果、除数为 0 的除法/取余与其他操作码保持未知；循环初值与上界位置由调用方拒绝 0；C68 不改变本行 |
| 参数实参协议 | 位置实参与导出签名逐槽对应；i64 槽位在 V8 执行器前加 `i64:` 前缀并转换为 `BigInt`，wasm5 接收十进制文本；i32 槽位不加前缀 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call`；C65 的入口闭包只沿 0x10/0x12 展开，且模块含 0x11/0x13/0x14/0x15/0xD2 时前提失败；C68 起含 0x25 时仅在元素节存在且无可访问表时失败 |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call`；C45–C47 的前缀实参只影响直接 `call` 的实参已知性，不改变边权重；C50 的界窗口调用同样按所在位置加权（递减初值在循环外、递增上界在条件内）；C68 不改变边权重 |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `8ad1f852bdfcd8bbaf89ad450ab5760a33972ba3fa488bb2b90ef513fae1dbbe`（243 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c68_test.txt`（门禁输出）、`docs/evidence/gc_phase_c68_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c68_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C68 修改 `src/gcprofile/gcrun.mbt` 的入口前提与可达函数闭包，新增元素段解析与目标收集；`src/gcprofile/gcrun_test.mbt` 新增 5 项单测与 C68 模块构造器；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c68_test`，并新增 `script/gc_phase_c68_test.py` 与 `script/gc_phase_c68_baseline_test.py`；C66/C67 契约无需改动；Schema 文件不变。文件数从 241 变为 243，摘要整体变化。复算方式与 C2–C67 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C68 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C4–C67 契约不回归 | C67 契约 108/108、C66 契约 108/108、C65 契约 134/134、C64 契约 138/138、C63 契约 138/138、C62 契约 138/138、C61 契约 138/138、C60 契约 138/138、C59 契约 138/138、C58 契约 138/138、C57 契约 138/138、C56 契约 138/138、C55 契约 138/138、C54 契约 138/138、C53 契约 138/138、C52 契约 138/138、C51 契约 172/172、C50 契约 121/121、C49 契约 108/108、C48 契约 168/168、C47 契约 129/129、C46 契约 125/125、C45 契约 112/112、C44 契约 104/104、C43 契约 172/172、C42 契约 151/151、C41 契约 151/151、C40 契约 151/151、C39 契约 142/142、C38 契约 304/304、C37 契约 146/146、C26 契约 89/89、C24 契约 123/123、C23 契约 89/89、C22 契约 106/106、C21 契约 196/196、C20 契约 179/179、C19 契约 167/167、C18 契约 145/145、C17 契约 179/179、C16 契约 222/222、C15 契约 188/188 项通过；其余 C4–C14 契约由完整门禁复跑 | 满足 |
| 导出表索引目标 | 导出为 `tab` 的 funcref 表带活动索引式元素段，目标为空的第三个函数；前提成立，目标成为入口但不写全局，上界与扣费都是 8；可达函数体 2、调用边 1、`max_body_executions` 1 | 满足 |
| 表达式段目标 | 元素段为表达式段，`ref.func 2` 的表达式把空函数写入表；前提成立，上界与扣费都是 8 | 满足 |
| 被动段目标 | 被动索引式段把空函数列为表候选，模块可用 `table.init` 写入导出表；前提成立，上界与扣费都是 8 | 满足 |
| 导入表目标 | 单元测试：导入 funcref 表与元素段目标为空的第三个函数，闭包成立，分析为 `branch-graph`/`bounded-loop`、上界 8 | 满足 |
| 导出表写入目标对照 | 元素目标换成写 `global.set 0` 的第三个函数，该函数成为入口并阻止全局 0；辅助函数的循环界未知，分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期只调用 `run`，扣费 8 | 满足 |
| 私有表 `table.get` 对照 | 表不导出，根函数体读取表项；没有可访问表，`table.get` 使前提失败，全函数体扫描恢复；写入阻止来源，分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期只调用 `run`，扣费 8 | 满足 |
| 元素段解析失败回退 | 单元测试：表达式段使用 `i32.const` 表达式，解析失败，前提不成立，全函数体扫描使写入计入并保持 `control-flow`/`loop-cycle` | 满足 |
| 预算与上界的关系 | 导出表索引目标正例 `--fuel 1` 低于 `static_cost_total=4` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 导出表索引目标正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C68 不改变 Schema；C68 契约测试 `script/gc_phase_c68_test.py` 108/108 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 5 个夹具的原模块与插桩模块共 10 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C67 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c68_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 入口前提 | `src/gcprofile/gcrun.mbt` | 元素节存在且有导出/导入表时不再拒绝表导出、表导入与 0x25，改为把元素段函数索引加入闭包根；无可访问表时保持 C66 的 0x25 拒绝；元素段解析失败时前提失败；0x11/0x13/0x14/0x15/0xD2 与全局初始化 0xD2 始终拒绝 |
| 元素段解析 | `src/gcprofile/gcrun.mbt` | `gc_run_element_targets` 支持 flags 0–7；索引式段读函数索引向量，表达式段读 `ref.func` 并跳过 `ref.null`；偏移接受 `i32.const` 与 `global.get`；元素类型接受 `funcref`、`externref` 与 `ref null`/`ref` 堆类型；未知结构返回解析失败 |
| 分析器规则 | `src/gcprofile/gcrun.mbt` | `gc_run_reachable_functions` 在导出/启动根之外加入元素目标；直接调用闭包与参数传播不变；`gc_run_blocked_globals` 与 `gc_run_entry_local_value` 不变 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明可访问表把元素目标作为入口、私有表与解析失败的回退 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 新增 5 项：导出表索引目标、表达式段目标、被动段目标、写入目标对照与解析失败回退；另含导入表目标；`src/gcprofile` 共 700 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1306 项通过 |
| 契约测试 | `script/gc_phase_c68_test.py`、`script/gc_phase_c68_baseline_test.py` | 前者复放 5 个夹具的插桩、3 个有界正例、2 个 fail-closed 对照、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 5 个夹具与预算差异 |
| 既有契约夹具 | `script/gc_phase_c66_test.py`、`script/gc_phase_c67_test.py` | 无需改动：C66 的导出表/`table.get` 对照与 C67 的空表夹具在 C68 下语义不变 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c68_test`，输出写入 `docs/evidence/gc_phase_c68_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C68 只证明：在 `gc-restricted-1` 的夹具上，含元素段的模块只要有一张导出或导入的表，元素段函数索引就构成入口闭包的一部分，宿主可调用它们；没有可访问表时 `table.get` 仍回退；无法解析的元素段仍回退。C68 不覆盖：

- 没有可访问表且存在 `table.get` 时的元素函数引用逃逸（返回 funcref 的导出函数、funcref 全局等；前提失败，回退全扫描）；
- 表达式段中的 GC 构造指令与扩展常量偏移（解析失败，回退）；
- 间接调用、函数引用调用与 `ref.func` 目标（0x11、0x13、0x14、0x15、0xD2 保持拒绝）；
- 元素段声明的函数被宿主以已知实参调用的情况（仍按未知实参处理，参数化循环保持无界）；
- 由常量条件推导出的逐迭代可达性或循环不变量；
- `br_table` 的常量索引收窄；
- 跨函数的内联或常量传播；
- 入口闭包内的函数体内部逐路径写入证明（仍按 C59–C67 的指令级规则）；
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
| 私有表读取逃逸 | 无可访问表但存在 `table.get` 与 funcref 返回/全局时的逃逸证明（C66/C67/C68 已覆盖惰性表与可访问表） | 有逃逸通道枚举或明确保持全扫描 |
| 元素表达式扩展 | 表达式段中的 GC 构造、`global.get` 结果与扩展常量偏移 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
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

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C68 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C67 基线的关系

`gc-phase-c67-baseline-1` 冻结的是空表惰性、241 个源文件与源码摘要 `2f91a2b9…`。C68 把含元素段且有可访问表的模块从全扫描改为元素目标入口，因此 C67 的源码摘要不再对应当前树；C67 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c68_baseline.txt` 为准。

C1–C67 契约在 C68 下复跑，结论保持通过（C51 172/172、C65 134/134、C66 108/108、C67 108/108，其余各自保持原值）。C67 契约的空表正例仍按 C67 的空表规则通过；C67 的导出元素段表与 `table.get` 对照在 C68 下仍为 `control-flow`，因为前者把写入函数作为元素目标（入口阻止全局），后者没有可访问表（`table.get` 仍回退）。C66 契约的导出表与 `table.get` 对照同理。七份基线脚本仍按各自冻结语义，不随 C68 重算。

C7–C67 的四种规范循环形状、非单位步长、循环内直接/尾调用与可枚举间接调用边权重、根参数上界、单值/元组参数传播、逐候选最大成本、`local.set`/`local.tee` 实参窗口、全部 i32 二元算术、已知 i32 全局值域、纯 i32 表达式窗口、比较窗口、已知 i64 全局来源、纯 i64 表达式窗口、已知 i64 局部、i64 比较、i32 叶子、i32 比较、i32 二元算术、i32 参数叶子、i64 旋转、i64 参数、i64 有符号扩展、已知值域 0、假比较/`eqz` 折叠、窗口内局部写入、入口直线段多次写入、带 `else` 的同值汇合、无 `else` 同值合并与链式汇合、直接调用实参复用入口写入与分支汇合、零参数 i64 常量调用结果、循环体直线前缀实参、循环体单层同值汇合、循环体嵌套同值汇合、纯 i64 表达式函数体、最小不动点组合、循环界调用结果、未写可变全局、单常量同值写入、常量折叠写入、同段局部来源、入口单写入来源、同值入口多写入来源、不可变全局来源、可变来源最大不动点、不可达写入跳过、`if` 常量条件两臂收窄、`br_if` 字面条件收窄、i32 字面条件表达式、i64 字面条件子表达式、不可变全局条件、不可达函数体、惰性表与空表保持不变。C68 不重跑 Phase B 的 3438 个变异体，也不声称扩展改变默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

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
python3 script/gc_phase_c68_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c68_baseline_test.py
python3 script/gc_phase_c67_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c66_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c65_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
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

`gc_phase_c68_test.py` 与 `gc_phase_c68_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C68 契约的正例使用导出表与活动/表达式/被动三种元素段，目标都是空的第三个函数；对照分别让第三个函数写 `global.set 0`，以及使用不导出的表并在根函数体执行 `table.get`。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c68-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C68 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 5 个夹具的原模块或插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- 既有契约脚本的预期，或 `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 与 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
