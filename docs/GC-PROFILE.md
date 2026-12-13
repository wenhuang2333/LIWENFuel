# Wasm-GC Phase A 受限 Profile

本文件描述三个 GC 准入 Profile：`gc-restricted-0`（关闭目录，拒绝全部 GC 构造）、`gc-restricted-1`（Phase C 分析准入，只放行四条 Core 堆类型的转换指令）与 `gc-restricted-2`（Phase B 解码准入，接受 GC 类型形式、类型化引用、堆类型与 0xFB 0x00–0x1E；C107 起提供 `gc-metering-layout-v2` 静态预扣插桩、独立复查与逐字节擦除，C109 起同时计量 Core 指令，仍不签发收据）。两者都不是支持声明：`cost-v1` 不覆盖 GC，`gc-restricted-1` 的分析成本身份是独立的 `gc-cost-v1`，仍不签发收据。Phase C C3 已为该 Profile 发布静态预扣插桩、独立复核与逐字节擦除等价，插桩只改变模块字节，不执行 GC 语义、不产生可执行收据。Phase C C4 在 C3 制品上增加运行期差分：在 V8（同实例）与 wasm5（进程级）上执行原模块与插桩模块，分别报告语义、燃料账本、Trap 分类与不可比较项，并对直线型函数体声明静态成本和为上界；Phase C C5 把上界扩展到无环直接调用图，按每个函数体的执行次数加权求和，同时记录形状原因与可达调用图计数；Phase C C6 把上界扩展到无环结构化分支；Phase C C7 识别规范递减计数器循环，按迭代次数乘以循环体最大值；Phase C C8 把循环族扩展到 i64 计数器与 i32/i64 常量上界递增循环；Phase C C9 在单一未导出 funcref 表的静态元素段目标上扩展 `call_indirect`，发布 `reachable-call-upper-bound` 保守上界；Phase C C10 支持非单位常量步长的规范递减/递增循环，并把循环内直接调用按迭代次数加权计入调用边；Phase C C11 把直接 `return_call` 与可枚举 `return_call_indirect` 加入调用图，并允许目标可枚举的 `call_indirect` 位于规范循环内按迭代次数加权；Phase C C12 允许导出函数自身体内未写入的 i32 参数在该次 `--arg` 调用下充当规范 i32 递减初值或递增上界；Phase C C13 把直接调用点的常量或调用方已知 i32 参数传播给恰有一个 i32 参数且不可被间接进入的被调函数体；Phase C C14 允许入口直线段中赋值一次的 i32 局部作为规范递减初值或递增上界；Phase C C15 允许同一已知局部作为直接调用实参，由单 i32 参数被调函数继续传播；Phase C C16 允许 `local.tee` 写入入口直线段已知局部或直接作为调用实参，链式 tee 传递同一已知值；Phase C C17 允许不同直接调用点传入多个已知值，对被调叶函数逐个值求最大成本后取最大者作为保守上界；Phase C C18 把多值规则扩展到含调用的被调函数，逐候选值计算函数体成本与循环边权重，并把候选值继续传给下游被调函数；Phase C C19 把多值规则扩展到至少一个且全部为 i32 参数的被调函数：两个及以上参数时，调用点前紧邻的每个槽位必须是 `i32.const` 或 `local.get` 生产者，观测值按逐参数元组记录，异值元组逐候选重建函数体成本与边权重并继续向下游传播，同值元组保持精确；Phase C C20 把实参判定改为调用指令前的栈窗口求值：从调用向前按栈效果累计实参个数，只解释 `i32.const`、调用方已知的 `local.get`、`local.set`/`local.tee` 与 `i32.add`/`i32.sub`/`i32.mul`（32 位环绕），单参数与多参数共用，窗口内其他操作码、未知值或 0/负值结果不传播；Phase C C21 把窗口算术从加减乘扩展到 `i32.add` 到 `i32.rotr` 的全部 i32 二元运算，覆盖有符号/无符号除法与取余、位与/或/异或、左右移位与循环移位，移位量取低 5 位，结果按 32 位环绕且只保留 1..2^31-1，零/未知操作数保持未知；Phase C C22 让窗口读取已知不可变 i32 全局的 `global.get`：定义全局只有在类型恰为不可变 i32 且初始化表达式恰为 `i32.const 1..2^31-1` 时才贡献已知值，导入全局、可变全局、其他值类型与非常量初始化保持未知；Phase C C23 让规范 i32 循环的递减初值或递增上界直接由 `global.get` 读取同一已知全局常量，可变/导入/零值全局与非常量初始化保持 `loop-cycle`，i64 循环仍只接受常量；Phase C C24 把该位置扩展为纯 i32 表达式窗口，`i32.const`、已知 `local.get`、已知 `global.get` 与全部 i32 二元运算可折叠成一个值，窗口不写局部且不读计数器，零操作数、零/负结果、`local.set`/`local.tee` 与其他操作码保持 `loop-cycle`，循环步长与 i64 形状仍只接受常量；Phase C C25 让直接调用实参窗口与循环初值/上界表达式窗口接受 `i32.eqz`（0x45）与 `i32.eq` 到 `i32.ge_u`（0x46..0x4F）的比较运算，已知操作数比较为真时折叠为已知 1，比较为假或 `i32.eqz` 的结果为零，仍记为未知并使调用点或循环保持未观测；Phase C C26 让规范 i64 循环的递减初值或递增上界直接由 `global.get` 读取已知不可变 i64 全局常量（初始化表达式恰为 `i64.const 1..2^63-1`），导入/可变/零值 i64 全局与非常量初始化保持 `loop-cycle`，i64 形状仍不接受表达式窗口；Phase C C27 把同一位置扩展为纯 i64 表达式窗口，`i64.const`、已知不可变 i64 全局的 `global.get` 与 `i64.add` 到 `i64.shr_u` 的 i64 二元运算可折叠成一个 1..2^63-1 的值，窗口不含 `local.get` 与 `i64.rotl`/`i64.rotr`，零/负/溢出结果保持 `loop-cycle`；Phase C C28 让 i64 表达式窗口读取入口直线段中恰好写入一次的已知 i64 局部（多次写入自 C40 起取最后一个控制流之前的已知写入），参数、控制流之后的赋值与跨类型局部保持 `loop-cycle`，窗口仍不写局部；Phase C C29 让 i64 窗口接受 `i64.eqz` 与 `i64.eq` 到 `i64.ge_u` 的比较以及 `i64.extend_i32_s`/`i64.extend_i32_u` 扩展，比较结果为 i32，须经扩展回到 i64，为真得 1，为假与 `i64.eqz` 保持 `loop-cycle`；Phase C C30 让 i64 表达式窗口的叶子接受 `i32.const`、入口直线段中恰好写入一次的已知 i32 局部与已知不可变 i32 全局，三者以 i32 入栈并须经 `i64.extend_i32_s`/`i64.extend_i32_u` 回到 i64，零值叶子保持 `loop-cycle`；Phase C C31 让 i32 叶子可先经 `i32.eqz`（0x45）与 `i32.eq` 到 `i32.ge_u`（0x46..0x4F）比较折叠为已知 1，再经同一扩展回到 i64，假比较与 `i32.eqz` 保持 `loop-cycle`，循环步长仍只接受常量；Phase C C32 再让 i32 叶子先经 `i32.add` 到 `i32.rotr`（0x6A..0x78）的全部 i32 二元运算（加减乘、有符号/无符号除法与取余、位运算、移位与循环移位），结果按 32 位环绕且只保留 1..2^31-1，零/负/溢出结果保持 `loop-cycle`，运算结果仍是 i32，须再经 i32 比较或 `i64.extend_i32_s`/`i64.extend_i32_u` 回到 i64；Phase C C33 让 i64 表达式窗口的 i32 叶子还包括已知 i32 参数：导出函数由 `--arg` 绑定、被调函数由 C13–C19 的已知元组传播，函数体不得写入该参数，参数同样以 i32 入栈并须经 i32 比较或扩展回到 i64，缺失、零值与写入参数保持 `loop-cycle`。Phase C C34 让 i64 二元运算还包括 `i64.rotl`/`i64.rotr`（0x89/0x8A）：移位量取低 6 位，结果在 64 位内环绕，只有仍落在 1..2^63-1 时才是已知值，移入符号位的结果保持 `loop-cycle`。Phase C C35 让 i64 表达式窗口的 i64 叶子还包括已知 i64 参数：导出函数由 `--arg` 绑定（1..2^63-1，函数体不写该参数），参数以 i64 入栈并可直接参与 i64 二元运算或比较；`gc-run` 按导出签名给 i64 位置的实参加 `i64:` 前缀供 V8 执行器转换为 `BigInt`，wasm5 接收十进制文本；缺失、零值与写入参数保持 `loop-cycle`。Phase C C36 让 i64 表达式窗口还包括 `i64.extend8_s`/`i64.extend16_s`/`i64.extend32_s`（0xC2..0xC4）有符号扩展：操作数须为已知 i64（1..2^63-1），低 8/16/32 位为正时结果同值并保持已知，最高位为 1 时扩展为负并保持 `loop-cycle`。Phase C C37 把直接调用点的已知实参元组传播扩展到至少一个且全部为整型（i32 或 i64）参数的被调函数：调用点前的类型化栈窗口按被调函数参数类型求值 i32 与 i64 槽位（`i32.const`/`i64.const`、调用方已知 i32/i64 局部、已知不可变 i32/i64 全局、全部 i32/i64 二元运算与比较、`i64.extend_i32_s/u` 与 `i64.extend8_s` 到 `i64.extend32_s`），槽位类型须与参数类型一致，i32 值取 1..2^31-1、i64 值取 1..2^63-1；混合 `(i32, i64)` 元组、根 i64 参数转发与调用点 i64 算术都得上界，写入的被调参数保持 `loop-cycle`，零值 i64 实参自 C38 起得上界 4。Phase C C38 把已知值域扩展到包含 0：`i32.const 0`/`i64.const 0`、零值初始化的不可变全局、入口直线段写入 0 的局部、零值 `--arg` 实参与零值槽位都是已知值，i32/i64 比较为真得 1、为假得 0，`i32.eqz`/`i64.eqz` 对已知 0 得 1、对已知正数得 0；i32 值域 0..2^31-1、i64 值域 0..2^63-1，除数为 0 的除法/取余、负值与溢出保持未知；0 不是循环初值或上界，落在这些位置时按 `loop-cycle` 拒绝。Phase C C39 让 i32 与 i64 表达式窗口可以包含对非计数器局部的 `local.set`/`local.tee`：窗口按栈效果穿过写入（`local.set` 弹出一个值、`local.tee` 保留栈顶），写入的已知值在窗口内按局部类型重建，后续同窗口的 `local.get` 优先读取窗口内写入值；写入循环计数器、局部类型不符或读取窗口内写入的未知值时窗口保持未知。Phase C C40 让入口直线段的已知局部可以多次写入：i32 局部按 `gc_run_value_at`、i64 局部按纯 i64 窗口逐次求值，未知写入把值置为未知，其后已知写入恢复，最后一个控制流之前的已知写入生效；控制流之后的任何写入、未被恢复的未知写入与参数写入仍使该局部未知，分支汇合与循环体内写入后的支配关系仍不声明。Phase C C41 让首个控制流为 void `if`/`else` 时，两臂均为直线型且臂末对同一非参数局部写入相同的已知值，汇合点采用该值，汇合后到首个循环前的直线段继续更新；两臂异值、首个循环及其之后的写入、嵌套分支与调用实参窗口仍保持未知。Phase C C42 让无 `else` 的 void `if` 在条件为假时保留分支前的值，只有 then 臂写入该相同已知值才合并；首个循环前连续的 void `if`/`else` 汇合可以链式生效，级间直线段继续更新；链终止于首个循环后，该循环及其之后的写入仍使局部未知，非链形状回退 C40。Phase C C43 让直接调用实参窗口接受入口直线段的多次写入与 C41/C42 的分支汇合值：非参数局部的 `local.get` 只要求最后一次写入位于读取之前，直接 `call`（0x10）不改变调用方局部、入口扫描按直线型穿过，读取之后的写入、异值汇合、尾调用/间接调用/函数引用调用或其他控制流仍使该元组保持未观测，穿过直接 `call` 后仍已知的局部也可继续作为循环初值或上界。Phase C C44 让零参数、函数体恰为 `i64.const C`（C ≥ 0）且结果类型恰为一个 i64 的直接 `call` 结果作为 i64 表达式窗口与直接调用实参槽的已知生产者；带参数、函数体含其他指令、结果非 i64 或常量为负时保持未观测，该结果用作循环初值或上界表达式时仍是边界。Phase C C45 让规范循环体内的直接 `call` 点读取最内层循环头到调用的直线前缀写入：循环体任意位置写入的局部先按循环携带失效（含外层循环体），再由前缀内最后一次写入重新建立；前缀内不得出现结构化控制、分支、跳转、`end` 或尾调用/间接调用/函数引用调用，前缀写过的参数与读取后仍有写入的局部保持未观测，调用之后的写入不使读取失效，因为前缀写入每轮重新执行。Phase C C46 让该直线前缀包含 void `if`/`else` 汇合：两臂均为直线型且臂末对同一局部写入相同的已知值时，汇合点采用该值并继续更新到调用点；无 `else` 的 void `if` 在条件为假时保留汇合前的值，只有 then 臂写入该相同值才合并；臂内嵌套控制、异值汇合与读取前分支仍使实参保持未知。Phase C C47 让汇合可以嵌套：臂内继续出现 void `if`/`else` 时按同样规则逐层合并，多层同值汇合都可以把已知值带到调用点；嵌套深度超过 64 层或臂内出现其他结构控制时保持未知。Phase C C48 把直接 i64 调用结果从单常量函数体扩展到覆盖全体的纯 i64 表达式：`i64.const`、已知不可变 i32/i64 全局、窗口内写入的局部、i32/i64 二元运算与比较、扩展都可折叠，结果须非负；函数体内的直接调用、表达式之外的指令、未知局部、参数、多结果与非 i64 结果保持未观测。Phase C C49 让函数体内的直接调用可以引用其他函数体的已知 i64 结果，按最小不动点逐轮解析：每轮只对仍未知的函数体求值，一次成功求值把一个函数体固定为已知值，翻转轮次不超过函数体数量，自递归与互相调用保持未知。C50 让该已知 i64 结果作为规范循环的 i64 递减初值或 i64 递增上界表达式：递减形状的调用在循环前执行一次，递增形状的调用每轮执行一次但结果是常量；i32 初值/上界窗口与循环步长仍不接收调用结果。Phase C C51 放宽 C22/C23/C24/C26/C48 的已知全局来源：定义的可变全局只有在初始化为常量、未被全局导出且任何函数体都不执行 `global.set` 时才贡献已知值，写入扫描覆盖不可达函数体，导入全局保持未知。Phase C C52 放宽该写入判定：紧邻 `global.set` 的同类型同值常量写入不阻止全局，异值或非常量写入仍阻止。Phase C C53 把写入等价证明扩展到纯常量表达式：`global.set` 之前由 `i32.const`/`i64.const`、`i32.eqz`/`i64.eqz`、i32/i64 比较与 0x6A..0x78/0x7C..0x8A 整数运算构成的窗口折叠出与初始化值相同的非负值时，该写入不阻止全局；局部/全局读取、调用、转换、异值与未知折叠仍阻止。Phase C C54 把窗口中的 `local.get` 接到同一直线段内最近一次 `local.set`/`local.tee` 写入：该写入折叠出与初始化值相同的非负值时，`global.set` 不阻止全局；跨控制流读取、参数与入口局部、异值与未知折叠仍阻止。Phase C C55 在同一段没有写入时回退到入口直线段内唯一一次、早于读取的 `local.set`/`local.tee` 写入：该写入折叠出与初始化值相同的非负值时，跨块/跨循环的 `global.set` 不阻止全局；块内写入、多次写入、写入晚于读取、异值与未知折叠仍阻止。Phase C C56 允许该局部在函数体内有多次写入：只要每一次写入都折叠出同一个非负值、入口直线段内最早一次写入早于读取，该值等于初始化值时跨块/跨循环的 `global.set` 不阻止全局；异值、未知、没有入口写入或入口写入晚于读取仍阻止。Phase C C57 进一步允许写入窗口通过 `global.get` 读取常量初始化的不可变定义全局：该值不随写入扫描变化，等于初始化值时不阻止目标全局；可变、导入、非常量初始化来源与导出目标仍保持未知。Phase C C58 进一步把未导出的可变定义全局纳入同一来源表：先按初始化值假定为常量，再按最大不动点移除写入不能折叠回初始化值的条目，剩余条目（含同值自引用与同值互引用）可作为 `global.get` 来源；导出、导入、非常量初始化与异值写入的来源保持未知。Phase C C59 让局部与全局写入扫描跳过函数体内确定不可达的指令：`return`、`br`、`br_table` 与尾调用之后的同层指令不计入“全部写入”，可达路径上的写入仍全部计入。Phase C C60 在 `if` 条件恰为字面 `i32.const` 时收窄两臂的可达性：条件为 0 时 then 臂的写入不计入，条件非 0 时 else 臂的写入不计入；条件未知时两臂仍全部计入。Phase C C61 在 `br_if` 条件恰为非 0 字面 `i32.const` 时把同层后续指令标为不可达：分支必然发生，其后的写入不再计入；条件为 0 或未知时后续写入仍全部计入。Phase C C62 把条件从紧邻字面常量扩展为 `i32.eqz`、i32 比较与 i32 二元运算折叠出的自闭合字面表达式：折叠出假/真或非 0 时仍按 C60/C61 的规则收窄两臂与分支之后的可达性，求值失败、折叠值超出 0..2^31-1 或条件含局部/全局/调用时保持两臂与后续写入全部计入。Phase C C63 把字面窗口的 i64 侧也纳入折叠：`i64.const`、`i64.eqz`、i64 比较、i64 二元运算与 i32/i64 类型扩展组成的 i64 子表达式只要最终折叠为 0..2^31-1 的 i32 条件，就同样收窄；负 i64 常量、i64 结果越界与求值失败仍保持两臂与后续写入全部计入。Phase C C64 让条件窗口读取不可变、字面初始化定义全局的 `global.get` 值：条件数组在写入不动点之前固定且只含不可变条目，编译期全局开关为假/真时按 C60/C61 规则收窄；可变定义全局、导入全局、负字面初始化与无法折叠的窗口仍保持两臂与后续写入全部计入。Phase C C65 从函数导出与 `start` 出发沿直接 `call`/`return_call` 求定义函数体的入口闭包，闭包外函数体的 `global.set` 不再阻止可变全局；模块含表、元素段、`ref.func` 或间接/函数引用调用时回退为全函数体扫描。Phase C C66 允许既不导入也不导出、且模块内不执行 `table.get` 的定义表与元素段存在，元素段中的函数索引保持非入口；表导出、表导入与 `table.get` 仍回退为全函数体扫描。Phase C C67 在没有元素段时把表本身视为惰性：表导出、表导入与 `table.get` 不再使入口前提失败；含元素段的模块保持 C66 的表约束，间接/函数引用调用与 `ref.func` 始终回退。Phase C C68 在元素段存在且至少一张表被导出或导入时，把元素段中的函数索引作为入口：宿主持有该表并可直接调用表项，模块也可用 `table.copy`/`table.init` 把私有表项搬进可访问表，因此表导出、表导入与 `table.get` 不再回退。Phase C C69 在没有可访问表但函数体执行 `table.get` 时，把元素段函数索引同样作为入口：模块能读到的本模块函数引用只能是元素段目标，`table.get` 读出的其余引用只能是空引用或宿主提供的引用；元素段无法解析时仍回退，没有可访问表且无 `table.get` 时元素段保持惰性。Phase C C70 把定义全局初始化表达式中的 `ref.func` 目标设为入口（宿主可经导出的 funcref 全局或返回 funcref 的导出函数调用它们），并接受元素表达式段中的 `global.get`：其值只能是已作为入口的全局 `ref.func` 目标、空引用或宿主提供的引用；全局初始化或元素段无法解析时仍回退。Phase C C71 起 `br_table` 的选择子为紧邻的非负 `i32.const` 字面值时只采用被选中的标签（索引小于目标向量长度取对应项，否则取默认标签），未命中的标签不再构成回边；选择子未知或为负字面值时仍记录全部目标，命中循环标签的 `br_table` 仍按非规范回边拒绝。Phase C C72 起条件窗口还可读取未被导出、在任何可达函数体内都没有 `global.set` 目标的可变定义全局（以其折叠初始常量），以及本函数入口直线段内恰有一次非负字面写入的入口常量局部；C81 起该写入判定改为外层最大不动点：每轮按当前 blocked 集重建条件数组并重算可达图，可达写入折叠回初始常量或被条件收窄证明不可达时都不阻止该全局，任一可达异值写入阻止它并在下一轮移出条件数组。C73 起入口常量局部的写入值可由紧邻写入的纯常量表达式窗口求出，与条件窗口使用同一类型化求值规则；窗口可含字面常量、纯数值运算与已知全局，但不读取其他局部。C74 起条件局部不再要求全函数单写：入口直线段内至少有一次写入，且全函数每次写入都求出同一非负常量与同一类型；分支两臂与循环体内的同值写入不再使局部未知，没有入口写入或写入窗口未知时仍保持未知。C75 起，没有入口写入的条件局部还可由首个控制流 void `if`/`else` 的同值两臂写入建立：两臂均为直线型且都写入该局部、该局部全部 `local.get` 位于该 `if` 的 `end` 之后时，汇合点的常量在整个函数内有效；缺少 `else`、臂内嵌套控制、两臂异值或 `end` 之前读取保持未知（C79 起另行建模非参数整数局部的零初值）。C76 起，同值判定只统计条件可达映射为真的写入，且首分支按已知条件（0、1 或未知）只要求实际执行路径上的同值写入：未执行臂中的异值写与未知窗口写不参与判定，已知真条件可缺 `else`，未知条件仍要求两臂都写入。C77 起，首个控制流指令的条件还可读取入口直线段建立的常量局部：该局部在入口内每一次 `local.set`/`local.tee` 都须求值出同一非负常量与同一类型，首个条件因此可折叠为 0 或 1 并选择实际执行臂；入口写入异值、首个条件读取未写局部或读取晚于写入时仍按未知处理。C78 起入口窗口的 `local.get` 叶子还可读取入口直线段内较早写入的常量局部：求值按入口指令顺序推进，每次写入后用其已知值更新状态，后续窗口读取最近一次已执行写入的值；尚未写入或写入未知的局部保持未知。C79 起，非参数且声明为 i32/i64 的局部以零初值参与条件判定：入口窗口在首次写入之前读取它时得到 0，首个控制流指令的条件读取没有入口写入的此类局部时也得到 0；函数体内从未写入的此类局部在任何后续条件读取中都是 0。参数局部与非整数局部保持未知；C80 起条件可达的写入不再使零初值失效：每一次条件可达的写入都折叠出同一非负常量 0，或针对该局部的写入全部条件不可达时，该局部在任意条件读取中仍为 0；任一可达写入未知、异值或类型不符时保持未知。C81 起条件窗口读取的可变全局不再要求语法上无写入：未导出的常量初始化可变全局先按初始常量参与条件收窄，写入判定与可达图按最大不动点逐轮重建，条件收窄排除的写入与折叠回初始值的写入都不阻止该全局；收窄后仍可达的异值、未知或非初始常量写入阻止它并在下一轮将其移出条件数组。C82 起全局初始化表达式接受扩展常量表达式：`i32.const`/`i64.const` 与 i32/i64 的 add/sub/mul（0x6A..0x6C、0x7C..0x7E）按栈折叠，折叠出的非负结果参与上述已知值；负结果、环绕与操作数类型不符保持未知，其他常量表达式位置仍按 `LF-E002` 拒绝。C83 起元素段与数据段的偏移表达式也接受同一组 i32 add/sub/mul 扩展表达式（元素段 flags 0/2/4/6、数据段 flags 0/2 的活动偏移），表初始化表达式与元素表达式向量保持严格并按 `LF-E002` 拒绝。C84 起规范 i32 循环的初值/上界窗口可消费 C48/C49 已知的 i64 直接调用结果，经 `i32.wrap_i64`（0xA7）按 32 位环绕折叠，只保留非负结果；裸调用、未知结果、环绕为负或操作数类型不符时窗口保持未知，递增形状的初值仍须为字面零（C85 起放宽为已知非零值），循环步长仍只接收字面量，解码层不变。C85 起规范递增循环的初值窗口可以折叠已知非零值，迭代次数按（上界 - 初值）除以步长向上取整，初值不小于上界时按一次执行计；初值仍须至少为 1，步长仍是字面量。C86 起规范递增形状接受 `i32.lt_s`/`i64.lt_s`，只要已知上界不超过类型最大值减去步长；无符号与有符号在该区间内同序，越过上限时仍按 `loop-cycle` 拒绝。C87 起规范递减形状接受 `i32.gt_s`/`i64.gt_s` 与字面零的比较（`get, const 步长, sub, tee, const 0, gt_s, br_if`），已知初值至少为 1 时迭代次数按初值除以步长向上取整，减法不会越出有符号范围；零初值、非零比较常量与未知初值仍按 `loop-cycle` 拒绝。C88 起四种规范形状的循环步长可以来自循环前已知的非计数器局部或已知全局（含 C51 起证明写入不变的可变全局）：步长局部在循环体内不得被写入，步长不得是计数器本身，步长值仍须至少为 1；等零递减形状仍要求初值整除步长，有符号递减与递增形状仍按向上取整。C89 起规范递减形状还接受 `i32.ge_s`/`i64.ge_s` 与字面零的比较：循环在计数器非负时继续，迭代次数按初值整除步长向下取整再加 1；初值至少为 1，商达到 i64 最大值时上界溢出，仍按 `loop-cycle` 拒绝。C90 起同一规范递减形状还接受 `eq`/`ne`/`lt_s`/`le_s` 与字面 0/1 的比较以及 `gt_s`/`ge_s` 与 1 的比较：`gt_s` 按（初值-常量）除以步长向上取整（初值不大于常量时 1 次），`ge_s` 按向下取整加 1，`lt_s`/`le_s` 只在首轮结果已使比较为假时执行 1 次，`eq` 只在首轮结果恰好等于常量时执行 2 次、否则 1 次，`ne` 只在初值大于常量且差整除步长时执行差值除以步长次；其余组合的计数器继续减小且比较恒真，无符号比较与 2 以上的常量仍按 `loop-cycle` 拒绝。C91 起带初始化表达式的定义表是函数引用进入表的第二个来源：表被导出或导入，或任何函数体执行 `table.get` 时，初始化表达式中的 `ref.func` 目标与元素段目标同等成为函数入口；表私有且未被读取时目标不进入闭包。初始化表达式里的 `global.get` 只能引用导入全局，经它进入表的引用不可能是本模块函数；多表模块按 `LF-E002 multiple tables` 拒绝。表初始化表达式与元素表达式中的 i32 add/sub/mul（0x6A..0x6C）保持 `LF-E002` 拒绝：这两个位置的结果类型是引用，扩展常量表达式没有产生引用的运算符，`wasm-tools validate` 对同一模块报 `type mismatch: expected funcref, found i32`。C92 起循环条件与 `global.set` 写入窗口消费零参纯 i64 直接调用的已知常量结果：被调函数无参数、恰返回一个 i64、函数体恰为纯表达式且只读常量与不可变全局时，结果在写入不动点之前一次求值；可变全局依赖、带参数、多结果与递归调用保持未知。C93 起入口值未知的步长局部还可以来自循环体内最近的同值写入：从步长读取处回扫到循环头，取最近的同类型非计数器写入，用空局部表求值其写前窗口（只读常量、条件全局与常量来源调用结果），回扫在控制、分支、跳转与尾调用处停止；入口前缀内对该局部的每次写入还须折叠为同一个值，结体扫描要求体内其余写入同值。入口与体内写入值不同、条件分支内的写入与读取计数器的窗口保持 `loop-cycle`。C94 起 i64 递减与递增形状的步长槽位可以是常量来源的零参数单 i64 直接调用结果：结果须至少为 1，被调者须为零参数、单 i64 结果、函数体恰为 纯表达式，其读取的全部全局须在已知全局数组中（不可变全局与全程序写入不变的可变全局），递归经最小不动点保持未知，除数为零保持未知。包裹 i32 结果（两个槽位）与直接 i32 调用的步长保持 `loop-cycle`。C95 起 i64 递减的 `eqz` 尾部还可以是 `call, local.set 计数器, local.get 计数器, i64.eqz, i32.eqz, br_if`：被调者的零参数单 i64 已知结果每轮把计数器刷新为同一个值，结果为零时首轮刷新后条件退出、循环恰执行一轮；结果未知或非零保持 `loop-cycle`（非零刷新在 `eqz` 尾部可证明不终止）。循环体内刷新处以外的计数器写入仍保持拒绝。C96 起元素表达式与表初始化表达式中的 GC 构造指令、GC 堆类型与 GC 引用类型保持 `LF-E002`：需要 struct/array 类型的构造在类型节处拒绝，GC reftype 段在元素段类型处拒绝，`ref.null` 的 GC 堆类型在堆类型字节处拒绝；解析器仍只接受 `ref.func`、`ref.null` 与 `global.get`，其余可解码表达式回退为全函数体扫描。core 类型 externref 段中的 `ref.i31` 与 any/extern 转换表达式类型合法但同样保持拒绝。C97 起表初始化表达式与元素表达式向量中的 i32.add/sub/mul（0x6A..0x6C）保持 `LF-E002`：这两个位置按表类型与段 reftype 只接受引用类型表达式，算术只能产出 i32，无法通过 WebAssembly 类型检查；合法类别 `ref.func`/`ref.null`/`global.get` 保持接受。C98 起条件窗口中的直接调用可带已知实参求值：被调函数须是定义函数、参数全部为 i32/i64、恰返回一个 i64、函数体为单表达式，实参取自窗口类型化栈的已知非负值并按参数类型核对；多结果选择、嵌套带参数调用、写入窗口与循环上界窗口中的带参数调用保持未知。C99 起真实 MoonBit wasm-gc 产物仍按 `LF-E002`“GC (array type)”在 offset 11 拒绝：复合类型、类型化引用、堆类型与 0x14–0x17 之外的 0xFB 子操作码保持拒绝，`ref.test`/`ref.cast` 子集不受影响；Phase B 的 Profile 扩展与新身份未创建。0xA7 按 `i32.wrap_i64`、0xAC/0xAD 按 `i64.extend_i32_s/u` 求值，写入窗口同样接受 0xA7。

## 1 范围

| 字段 | 内容 |
| --- | --- |
| 目标 | 定义可枚举、可版本化、可 fail-closed 检查的 GC Core 形状 |
| Profile 版本 | `gc-restricted-0` |
| 状态 | `defined-unsupported` |
| 成本模型 | `cost-v1` |
| GC 成本状态 | `undefined-for-gc` |
| GC 成本规则 | `gc-cost-v0`（`evaluating`，`receipt_ready_rules=0`） |
| Phase C 分析成本规则 | `gc-cost-v1`（`defined-analysis`，4 条静态规则，`receipt_ready_rules=0`） |
| GC 计量计划 | `gc-metering-plan-v1`（静态/立即数站点预扣，运行期站点动态读操作数） |
| GC 插桩制品与布局 | `gc-instrument-v1`（静态预扣片段与 `gc-metering-layout-v1`）；`gc-instrument-check-v1`（第二实现复核站点与规则绑定，要求擦除后逐字节等价） |
| 独立计划检查 | `gc-plan-check-v1`（第二实现重建站点与规则绑定并逐项比对，可读取已发布计划并复核绑定） |
| 独立清单检查 | `gc-inventory-check-v1`（第二实现重建指令、立即数与偏移并逐项比对，可读取已发布清单并复核绑定） |
| 独立结构图检查 | `gc-graph-check-v1`（第二实现重建类型节结构并逐行比对，可读取已发布结构图并复核绑定） |
| 独立类型检查 | `gc-type-recheck-v1`（第二实现重建类型定义、supertype 与具体引用，复查二十条规则，可读取已发布类型检查报告并复核绑定） |
| 支持指令 | 空 |
| 支持类型 | 空 |
| 验证 | `gc-profile` / `gc-admit` / `gc-type-graph` / `gc-type-check` / `gc-check-type` / `gc-inventory` / `gc-cost` / `gc-check-cost` / `gc-metering-plan` / `gc-check-plan` / `gc-check-inventory` / `gc-check-graph` 的 JSON Schema、单元测试、集成测试与公开向量包 |

Profile 覆盖 Core Module 二进制中的 GC 构造，不覆盖 Component 容器、WIT 或 Canonical ABI 选项。

## 2 关闭目录

### 2.1 指令

`0xFB` 前缀后的 31 个标准子操作码 `0x00`–`0x1E` 全部登记为未支持：

| 子操作码 | 指令 | 立即数 |
| --- | --- | --- |
| `0x00`–`0x05` | `struct.new`、`struct.new_default`、`struct.get`、`struct.get_s`、`struct.get_u`、`struct.set` | `typeidx`（`struct.new*`）/ `typeidx,fieldidx`（`struct.get*`、`struct.set`） |
| `0x06`–`0x13` | `array.new`、`array.new_default`、`array.new_fixed`、`array.new_data`、`array.new_elem`、`array.get`、`array.get_s`、`array.get_u`、`array.set`、`array.len`、`array.fill`、`array.copy`、`array.init_data`、`array.init_elem` | `typeidx` / `dataidx` / `elemidx` / `none` |
| `0x14`–`0x19` | `ref.test`、`ref.test null`、`ref.cast`、`ref.cast null`、`br_on_cast`、`br_on_cast_fail` | `heaptype`（`ref.test*`、`ref.cast*`）/ `castflags,labelidx,heaptype,heaptype`（`br_on_cast*`） |
| `0x1A`–`0x1E` | `any.convert_extern`、`extern.convert_any`、`ref.i31`、`i31.get_s`、`i31.get_u` | `none` |

遇到 `0xFB` 时解码器先读子操作码再拒绝，报告 `GC <助记符>`；目录外的子操作码报告 `GC unknown opcode 0xfb <N>`。偏移指向 `0xFB` 前缀字节。

### 2.2 类型形式与堆类型

类型节首字节的 7 个 GC 形式全部未支持：`0x4E` rec group、`0x50` sub type、`0x4F` final sub type、`0x5F` struct type、`0x5E` array type、`0x63` ref null type、`0x64` ref type。

GC 抽象堆类型 `0x69` exn、`0x6A` array、`0x6B` struct、`0x6C` i31、`0x6D` eq、`0x6E` any、`0x71` none、`0x72` noextern、`0x73` nofunc、`0x74` noexn 全部未支持。`0x70` func 与 `0x6F` extern 同时是 Core 值类型，保持可用。

诊断名区分形式与堆类型，例如 `GC (struct type)`、`GC (any heap type)`。报告偏移一律是模块绝对字节偏移，不是节内或函数体相对偏移。

### 2.3 模块形状

`gc-profile` 发布的 `module_shape` 是准入检查必须保持的五条不变量：

| 形状行 | 含义 |
| --- | --- |
| `core-module-version-1` | 只接受版本 1 的 Core Module |
| `no-0xfb-instructions` | 函数体不出现 GC 指令前缀 |
| `no-gc-type-forms` | 类型节不出现 rec/sub/struct/array/ref 类型形式 |
| `no-gc-reference-types` | 类型、导入、全局、表、元素段不出现 GC 引用类型 |
| `no-gc-heap-types` | 值类型、表/元素引用类型与 `ref.null` 立即数不出现 GC 抽象堆类型 |

检查位置包括类型节、导入描述、全局类型与初始化表达式、表元素类型、元素段（全部 8 种 flags 形式、偏移表达式与元素表达式）、函数局部声明、函数体指令。元素段与表节按只读方式扫描，原始载荷仍按透传处理，插桩不改变其字节。

### 2.4 Phase C 分析准入 Profile：`gc-restricted-1`

`gc-restricted-1` 在 `gc-restricted-0` 的封闭目录上放行四条转换指令，用于特性层准入分析。目录其余条目仍是未支持状态，不因该 Profile 变为可计量。

| 字段 | 内容 |
| --- | --- |
| Profile 版本 | `gc-restricted-1` |
| 状态 | `defined-analysis` |
| 支持指令 | `ref.test`、`ref.test null`、`ref.cast`、`ref.cast null`（`0xFB 0x14`–`0xFB 0x17`） |
| 支持类型 | `func`（`0x70`）、`extern`（`0x6F`） |
| 成本模型 | `gc-cost-v1` |
| GC 成本状态 | `defined-analysis` |
| 准入状态 | `accepted-analysis`（退出码 0） |

六条模块形状不变量：

| 形状行 | 含义 |
| --- | --- |
| `core-module-version-1` | 只接受版本 1 的 Core Module |
| `gc-casts-func-extern-only` | 只放行四条转换指令，堆类型操作数只接受 `func` / `extern` |
| `no-other-0xfb-instructions` | 其余 `0xFB` 子操作码继续 fail-closed |
| `no-gc-type-forms` | 类型节不出现 rec/sub/struct/array/ref 类型形式 |
| `no-gc-reference-types` | 类型、导入、全局、表、元素段不出现 GC 引用类型 |
| `no-gc-heap-types` | 值类型、表/元素引用类型与 `ref.null` 立即数不出现 GC 抽象堆类型 |

判定只读 `0xFB` 子操作码后的首个堆类型字节：`0x70` / `0x6F` 进入解码，其它字节立即以 `LF-E002` 拒绝。具体 `typeidx` 编码不属于本 Profile。判定不检查操作数栈、局部变量或函数签名中的运行期类型关系；`accepted-analysis` 的 `reason` 明确写出 `feature-level admission only` 与 `stack-type validity is not checked`。

同一模块在默认 Profile（`gc-restricted-0`）下仍以 `GC ref.test` 等名字拒绝，退出码 3；只有显式 `--profile gc-restricted-1` 得到 `accepted-analysis`。因此既有准入结果与 `gc-restricted-0` 的摘要保持不变。

## 3 类型节结构图

`gc-type-graph <module.wasm>` 解析类型节并输出 `gc-type-graph-v1`。它承担 Phase A 的静态分析层：把 rec group、sub/final subtype、func/struct/array 定义、字段存储类型、可变性和引用堆类型重建为结构化图，为后续成本规则和插桩提供稳定输入。解析成功不等于准入；含 GC 构造的模块仍由 `gc-admit` 返回 `LF-E002`。

| 字段 | 内容 |
| --- | --- |
| `status` | `no-gc-types`（类型节只有 Core 函数类型）或 `parsed-unsupported`（观察到 GC 形式或 GC 堆类型） |
| `first_gc_offset` | 首个 GC 构造的模块绝对偏移；`no-gc-types` 时为 `null` |
| `types` | 按模块类型索引排序；每项含 `index`、`rec_group`、`kind`、`is_final`、`supertypes`、`params`、`results`、`fields`、`offset` |
| `fields` | 每项含 `storage`、`mutable`、`offset`；存储类型报告为 `i32`、`i8`、`(ref null any)`、`(ref null type#N)` 等 |
| `graph_sha256` | 结构图规范文本的 SHA-256，绑定模块摘要、状态、首个 GC 偏移与全部类型行 |

解析器校验 rec/subtype 计数上限、元素数量、字段可变性、packed 类型编码、supertype 必须指向已定义的前序类型，以及所有计数和偏移的边界。它本身不判定子类型关系是否合法、不解析调用类型索引、不执行类型等价检查；子类型合法性、指令类型操作数与模块形状类型引用由 §3.1 的二十条规则检查，栈上的运行期类型检查仍不在其中。所有诊断偏移为模块绝对偏移。

### 3.1 类型完整性检查

`gc-type-check <module.wasm>` 在结构图之上执行二十条可独立复算的规则：具体类型索引（渲染文本中的 `type#N`）在界内，且参数、结果与字段中的具体引用不得越过所属 rec group 的末端（普通类型视为长度 1 的隐式组，组内成员互引与自引用合法，指向其后的类型报 `forward-type-reference`）、每个类型至多一个 supertype、supertype 与本类型 kind 一致、supertype 不是 final、字段满足子类型匹配、函数签名满足子类型匹配、代码节 GC 指令的类型操作数有效、`struct.new_default`/`array.new_default` 的字段存储可默认初始化、GC 字段访问指令与存储种类/可变性匹配、`array.copy` 的源元素可赋给目标元素、GC 段索引指令与段声明/存储种类匹配、代码节 Core 指令的类型操作数有效、活动元素段的表索引与声明类型有效、模块形状中的类型引用有效。字段规则先要求可变性一致：mutable 字段按不变、双向子类型比较存储类型，immutable 字段按协变比较。结构体子类型按前缀扩展：子类型至少保留 supertype 的全部字段并逐位满足上述比较，超出的尾部字段为追加字段，可为任意类型；数组恒为单个字段，退化为精确比较。函数规则按参数逆变、结果协变比较，参数个数与结果个数必须相同。GC 指令规则检查每条 GC 指令的 `typeidx` 在界内且与指令种类匹配（`struct.*` 要求 struct、`array.*` 要求 array）、`fieldidx` 不超出该 struct 的字段数、具体 `type#N` 堆类型在界内；`struct.new_default` 与 `array.new_default` 还要求目标类型的字段存储可由默认值初始化（数值、向量、packed 或可空引用），非空引用字段报 `non-defaultable-field`。字段访问规则要求 `struct.get`/`array.get` 读取未 packed 的存储，`struct.get_s`/`struct.get_u`/`array.get_s`/`array.get_u` 读取 packed 存储，`struct.set`/`array.set`/`array.fill` 写入可变字段，`array.copy` 的目标元素必须可变；模式不符报 `field-kind-mismatch`，写入不可变字段报 `immutable-field`。段索引规则要求 `array.new_data`/`array.init_data` 的 `dataidx` 在 DataCount 节声明范围内，`array.new_elem`/`array.init_elem` 的 `elemidx` 在元素段条目数内；前者的元素存储必须是数值或向量，后者必须是引用，且元素段声明的元素类型必须是数组元素类型的子类型（索引式段按非空 `(ref func)`，表达式段按声明的 reftype）。越界报 `data-index-out-of-bounds` 或 `element-index-out-of-bounds`，存储种类不符报 `segment-storage-mismatch`，元素类型不符报 `element-type-mismatch`。`array.copy` 元素规则要求源数组元素类型是目标数组元素类型的子类型：可变字段按不变、不可变字段按协变比较，引用还需空值方向正确（源可空、目标非空不成立）、堆类型沿抽象层次或已声明 supertype 链可上行，结构相同但索引不同的具体类型按结构等价接受（先要求双方 rec group 长度相同、成员位置相同（普通类型视为长度 1 的隐式 rec group），再比较 kind、参数/结果、字段 mutability 与存储、final 声明与 supertype 列表，同一 rec group 的其余成员按对齐位置逐一比较，已访问类型对按成对索引精确去重）；不满足报 `element-type-mismatch`。Core 指令规则检查块类型索引、`call_indirect`/`return_call_indirect` 与 `call_ref`/`return_call_ref` 类型索引在界内且指向 func 类型，`ref.null` 与带类型 `select` 中的具体堆类型索引在界内；带类型 `select` 的结果类型向量必须恰好一个元素，0 个或多个按 `LF-E001` 拒绝。`call`/`return_call` 的函数索引必须在导入函数与函数节组成的函数索引空间内；`global.get`/`global.set` 的全局索引必须在导入全局与全局节组成的全局索引空间内；`memory.init`/`data.drop` 的数据段索引必须在数据计数节声明的范围内。越界分别报 `function-index-out-of-bounds`、`global-index-out-of-bounds` 与 `data-index-out-of-bounds`。`global.set` 还要求目标全局可变（导入与定义全局同样适用），写入不可变全局报 `immutable-global`。需要内存 0 的指令（0x28–0x3E 的加载/存储、`memory.size`/`memory.grow`、`memory.init`/`memory.copy`/`memory.fill`）要求模块至少声明或导入一个内存，活动数据段（flags 0 与 flags 2）的内存索引必须小于内存数；否则报 `memory-index-out-of-bounds`。`data.drop` 只操作数据段，不要求内存。`local.get`/`local.set`/`local.tee` 的局部索引必须小于函数参数个数与该函数体声明局部数之和，越界报 `local-index-out-of-bounds`。导出项的目标索引必须在对应索引空间内：函数、表、内存与全局导出分别对照由导入项与定义节条目组成的函数、表、内存与全局索引空间，越界分别报 `function-index-out-of-bounds`、`table-index-out-of-bounds`、`memory-index-out-of-bounds` 与 `global-index-out-of-bounds`。导出名必须是合法 UTF-8，非法名称以 `LF-E001` 拒绝；导出名必须在导出节内唯一（跨导出种类比较），重复名报 `duplicate-export-name`。函数节条目数必须与代码节函数体数一致，否则在解码阶段以 `LF-E001` 拒绝；代码节缺席时以函数节载荷起点定位，否则以代码节计数定位。`table.get`/`table.set`/`table.grow`/`table.size`/`table.fill` 的表索引必须界内；`table.init` 的表索引与元素段索引必须界内，且段声明类型必须是表元素类型的子类型；`table.copy` 的两侧表索引必须界内，且源表元素类型必须是目标表元素类型的子类型；`elem.drop` 的元素段索引必须界内。越界分别报 `table-index-out-of-bounds` 或 `element-index-out-of-bounds`，类型不符报 `table-type-mismatch`。`ref.func` 规则要求代码节中的函数索引在导入函数与函数节组成的函数索引空间内，且该函数已由函数导出、任一元素段（含被动段、声明段与表达式项）或全局/表初始化表达式引用；越界报 `function-index-out-of-bounds`，未声明报 `function-reference-undeclared`。全局初始化、表初始化与元素表达式中的 `ref.func` 检查界内并声明其目标；start 入口的函数索引不声明函数。索引式元素段（flags 0–3）的函数索引列表同样要求每个条目在函数索引空间内，越界报 `function-index-out-of-bounds`。start 节入口函数索引必须在同一函数索引空间内，且入口函数的类型为 `[] -> []`；索引越界报 `function-index-out-of-bounds`，签名不符报 `function-signature-mismatch`。常量表达式中的 `global.get` 只能引用该位置可见的全局：全局初始化可用导入全局与更早定义的全局，表初始化仅可用导入全局，元素与数据节可用全部全局；索引越界报 `global-index-out-of-bounds`，引用可变全局报 `mutable-global-reference`。常量表达式的结果类型必须匹配位置期望类型：全局初始化按声明类型、表初始化按表元素类型、元素段偏移与数据段偏移按 i32、元素表达式项按段声明类型；表达式必须恰好产生一个值，不匹配报 `constant-expression-type-mismatch`，含 GC 构造指令的表达式不参与该比较。间接调用还要求 `tableidx` 在导入表与定义表组成的表索引空间内，且该表元素类型是 `(ref null func)` 的子类型；越界报 `table-index-out-of-bounds`，元素类型不符（例如 externref 表）报 `table-type-mismatch`。定义表若元素类型不可空（例如 `(ref func)`），必须带 `0x40 0x00` 前缀的初始化表达式；否则报 `non-defaultable-table`。导入表由宿主提供初始内容，不受默认值限制；初始化表达式按常量表达式扫描并记录其中的类型引用。活动元素段还要求目标表索引在表索引空间内，且段声明类型是表元素类型的子类型：索引式段（flags 0–3）按非空 `(ref func)`，表达式段（flags 4）按可空 `(ref null func)`，显式 reftype 段（flags 5–7）按声明的 reftype；越界报 `table-index-out-of-bounds`，类型不符报 `table-type-mismatch`，被动与声明段不参与表匹配。`br_on_cast`/`br_on_cast_fail` 还要求目标引用类型可赋给源引用类型（空值方向、抽象层次、声明 supertype 链，以及含 rec group 长度/成员位置、final 与 supertype 列表的结构等价）；不满足报 `cast-type-mismatch`。模块形状规则扫描导入（函数 `typeidx`、表 `reftype`、全局 `valtype`、标签 `typeidx`）、函数节 `typeidx`、表节 `reftype`、全局类型与初始化表达式、元素段 `reftype` 与元素表达式、函数局部声明；导入函数与函数节中的 `typeidx` 必须指向 func 类型，其余具体堆类型与 `typeidx` 只检查界内，初始化表达式支持 Core 常量指令、`ref.null`/`ref.func` 与 `0xFB` 扩展常量指令。limits 规则检查导入表、导入内存、定义表与定义内存的 limits：flags 是单字节字面量（`0x00`/`0x01` 等），不是 u32 LEB 字段，填充编码（例如 `80 00`）不是合法的 flags 0，准入与分析命令按 `LF-E002` 拒绝；表只接受 flags `0x00`/`0x01`，shared 表（flags `0x02`/`0x03`）与 64 位表（flags `0x04`）属于未支持提案，准入与分析命令按 `LF-E002` 拒绝，内存则接受 shared flags `0x02`/`0x03` 且必须同时声明 max；min 与 max 是任意 u32（可到 `0xFFFFFFFF`），按无符号语义比较；声明 max 时最小值必须不大于最大值，否则报 `table-limit-min-greater-than-max` 或 `memory-limit-min-greater-than-max`（偏移取 limits 标志字节）；未声明 max 与 min 等于 max 合法。32 位内存的 min 与 max 都不得超过 65536 页（4 GiB），越界报 `memory-limit-too-large`（偏移同取 limits 标志字节）；表不受页上限约束。大于 `2^31−1` 的取值以完整 32 位位模式保留，比较与诊断文本均按无符号处理。报告 `gc-type-check-v1` 记录 `type_count`、`supertype_edges`、`concrete_refs`、`runtime_type_uses`（代码节 GC 与 Core 指令的类型操作数总数）、`module_type_uses`（导入、函数节、表、全局、元素段与函数局部中的类型引用总数）、`checks`、`not_checked` 与 `issues`；所有分析扫描器（类型节结构图、GC 指令清单、引用与索引空间、段计数，以及 `gc-type-check` 与 `gc-check-type` 各自的扫描器）在遍历节时独立验证节序与重复节：类型、导入、函数、表、内存、全局、导出、start、元素、数据计数（物理上位于元素与代码之间，秩为 19）、代码、数据必须按 `section_rank` 严格递增；同一非自定义节再次出现与乱序同样以 `LF-E001` 拒绝。id 13 的 tag 节属于异常处理提案，在节序检查前按不支持特性以 `LF-E002` 拒绝（与 `gc-admit` 一致）。DataCount 节载荷必须恰好是一个 u32，声明值必须等于数据节条目数（数据节缺席时按 0 比较）；不一致、空载荷与尾随字节都以 `LF-E001` 拒绝。数据节按 flags 0（内存 0 活动）、1（被动）与 2（显式内存活动）逐段校验，活动段偏移表达式按常量表达式规则跳过，字节向量长度必须落在节载荷内。`gc-admit` 的解码层执行同一规则。导入节逐项校验模块名与字段名的 UTF-8 编码、external kind（0x00–0x03；0x04 的 tag 导入与 shared-everything-threads 的 import groups 编码按不支持特性以 `LF-E002` 拒绝，其余值以 `LF-E001` 拒绝）、描述符（函数 `typeidx`、表 `reftype` 与 limits、内存 limits、全局 `valtype` 与 mutability）以及节尾多余字节；内存节逐条解析 limits，shared 标志未同时声明 max 时以 `LF-E001` 拒绝，保留位（flags > 7）与 memory64 按不支持特性以 `LF-E002` 拒绝。表与内存的 Profile 上限按导入项与定义项的总和计算：导入表、定义表、导入内存与定义内存各自求和，表或内存总数超过 1 时 `gc-admit` 以 `LF-E002` 拒绝（原因分别为 `multiple tables` 与 `multi-memory`），拒绝位置取第二个导入项的 kind 或定义节的节头。`gc-type-graph`、`gc-inventory` 与 `gc-metering-plan` 的扫描器调用同一导入/内存节校验；`gc-type-check` 与 `gc-check-type` 的两侧扫描器独立执行名称与 limits 规则。其余节的载荷同样按结构校验：自定义节校验名称长度与 UTF-8（名称之后的内容不解释），函数节每个 `typeidx` 可解码，表节逐项校验 `reftype` 与 limits，全局节校验 `valtype`、mutability 与初始化表达式，导出节校验名称 UTF-8、kind 0–3、索引与尾随字节（0x04 的 tag 导出按不支持特性以 `LF-E002` 拒绝），start 载荷必须恰好是一个 `u32`，元素段校验 flags 与表达式；这些规则由引用与索引空间扫描器执行，`gc-type-graph`、`gc-inventory` 与 `gc-metering-plan` 在分析前调用它。函数体指令编码由指令扫描器校验，`gc-inventory`、`gc-metering-plan` 与 `gc-type-check` 拒绝未知操作码与未闭合的函数体；`gc-type-graph` 按契约只解析类型节，不因函数体内容失败。`gc-admit` 的代码节解码同样维护控制帧栈：`else` 只允许出现在尚未进入 else 的 `if` 内，内层 `end` 先闭合最近的 block/if/loop 帧，帧栈为空时的 `end` 关闭函数体且其后不得再有字节；函数体必须以该 `end` 结束。未闭合块、多余 `end` 与 `else` 位于块外按 `LF-E001` 拒绝，错误原因与偏移同分析扫描器一致。同一帧栈还约束分支标签：`br`/`br_if`/`br_on_null`/`br_on_non_null` 的 `labelidx` 与 `br_table` 的全部目标及默认目标不得超过当前帧数（函数体自身是隐含标签），越界按 `LF-E001` 拒绝，偏移取指令首字节。`gc-admit` 同步校验导出 kind 与 start 尾随字节。值类型与引用类型字节按同一原则分类：未识别字节（参数、结果、全局、局部、`select` 与表/导入表/元素段 reftype）以 `LF-E001` 拒绝，已定义的 GC/EH 类型以 `LF-E002` 拒绝。块类型首字节同样校验：`0x40`、i32/i64/f32/f64 与 funcref/externref 接受，v128 与 GC 值类型按 `LF-E002` 拒绝，带符号位且无续位的负数 s33 首字节按 `LF-E001` 拒绝。块类型 s33 类型索引按带符号 LEB（最多 5 字节）完整解码，须为非负、可寻址的 32 位索引；负数、超长、位宽溢出或超出 2^31−1 的索引按 `LF-E001` 拒绝。索引是否在类型节界内属于语义层，由 `gc-type-check` 报 `runtime-type-index-out-of-bounds`。任一规则违反即 `invalid`，退出码 3；字节畸形、代码节无法解码或含未知 GC 子操作码与 `gc-inventory` 相同，退出码 2。

`not_checked` 固定列出 `stack-type-validity`：操作数栈与局部变量的运行期类型检查不在本检查内，`valid` 不是完整的 Wasm-GC 或 Core Module 合法性结论。`check_sha256` 由规范文本重算，绑定模块摘要、五项计数、规则清单与全部 issue；`admission_unchanged=true`、`receipt_ready=false`。

### 3.2 类型检查的独立复查

`gc-check-type <module.wasm>` 复用 `gc-check-graph` 的第二类型节解析器（不调用 `@wasm.parse_gc_type_graph`），从原始字节重建类型定义、supertype 与具体引用，并独立扫描代码节与模块形状重建 GC/Core 指令类型操作数与导入、函数、表、全局、元素段、局部类型引用，重新执行二十条规则，再与同一进程内生成的第一份 `gc-type-check-v1` 报告比对。报告 `gc-type-recheck-v1` 记录两侧 `status`、`type_count`、`supertype_edges`、`concrete_refs`、`runtime_type_uses`、`module_type_uses`、`expected_issues`、`actual_issues` 与差异列表；另核对 `schema_version`、`profile_version`、`module_sha256`、`checks` 与 `not_checked` 清单。issue 按 `code`/`type_index`/`offset` 三元组逐项比较，`detail` 措辞不参与比对。

`verified` 表示第一份报告可由第二实现复算，退出码 0，即使 `expected_status=invalid`；任一差异即 `mismatch`，退出码 3；字节畸形或超限退出码 2。`second_sha256` 由公开的 `second_canonical` 规范文本重算，绑定模块摘要、第一份 `check_sha256`、两侧状态与计数以及实际 issue 三元组。

`gc-check-type <module.wasm> --type-check FILE` 读取一份已发布 `gc-type-check-v1` 报告。命令严格解析 JSON、校验字段集合与取值、从报告字段重建规范文本并重算 `check_sha256`；声明摘要与重算值比对，模块摘要、Profile、状态、计数、规则清单与 issue 三元组由第二实现核对。任一不一致即 `mismatch`，退出码 3；畸形 JSON、未知 `schema_version` 或无法解释的 issue code 退出 2。报告输出重算后的 `check_sha256`，不采信声明值，`second_sha256` 也随之按最终报告重算。

## 4 GC 指令清单

`gc-inventory <module.wasm>` 扫描代码节并输出 `gc-instruction-inventory-v1`。它记录每条 `0xFB` 指令的函数体序号、模块绝对偏移、子操作码、规范名称和立即数；Core 指令由共享解码器跳过，以保证函数体长度和后续指令偏移正确。

扫描器同时验证结构化控制流：`block`/`loop`/`if` 逐层入栈，`else` 只能属于尚未带 `else` 的 `if`，`end` 逐层出栈且函数体必须以最后一个 `end` 结束。`br`、`br_if`、`br_table`、`br_on_null`、`br_on_non_null` 与 `br_on_cast`/`br_on_cast_fail` 的 `labelidx` 不得超过当前标签数；函数体自身的隐含标签计入，因此最外层函数标签也可作为分支目标。标签越界、游离或重复 `else`、多余或缺失 `end` 都以 `LF-E001` 中止扫描并给出模块绝对偏移，不产生部分清单。

GC 引用值类型可以出现在 Core 指令的立即数位置，扫描器必须按完整长度跳过：块类型 `0x63`/`0x64` 后跟堆类型（两字节或 s33 类型索引），`select` 的类型向量与 `ref.null` 的堆类型同理。只读首字节会错位后续解码；这些位置本身不是 `0xFB` 指令，不进入清单。`struct.get`、`struct.get_s`、`struct.get_u`、`struct.set` 的立即数是 `typeidx,fieldidx`，与 `struct.new`/`struct.new_default` 的单 `typeidx` 不同。

| 字段 | 内容 |
| --- | --- |
| `status` | `no-gc-instructions` 或 `observed-unsupported` |
| `body_count` | 代码节函数体数量 |
| `instruction_count` | 清单条数，与 `instructions` 长度一致 |
| `instructions` | 每项含 `body_index`（代码节序号，不含导入函数）、`offset`、`subopcode`、`name`、`immediates` |
| `immediates` | 每项含 `kind`、`value`、`offset`；`kind` 为 `typeidx`、`fieldidx`、`dataidx`、`elemidx`、`labelidx`、`castflags`、`u32` 或 `heaptype` |
| `inventory_sha256` | 清单规范文本的 SHA-256，绑定模块摘要、状态、函数体数量和全部指令/立即数 |

未知子操作码、无法解析的 Core 指令、控制结构不配对或截断函数体都会中止扫描并报 `LF-E001`/`LF-E002`，不产生部分清单。清单只描述输入，不改变 `gc-admit` 的结论，也不产生可执行或可计量制品。

## 5 GC 成本规则（评估中）

`gc-cost` 发布 `gc-cost-model-v1`，为 31 条 GC 指令登记独立于 `cost-v1` 的评估成本规则。模型身份是 `gc-cost-v0`，状态 `evaluating`，继承 `cost-v1` 但不改写它的 `rule_sha256`；所有规则的 `receipt_ready` 为 `false`；运行期收据 `gc-receipt-v1` 只记录一次执行，不消费这些规则，Profile 的 `cost_status` 因此保持 `undefined-for-gc`。

`gc-check-cost` 用第二份独立登记的成本规则表复查该模型。第二实现不调用 `gc_cost_rules()` 或第一实现的规范文本构造器，而是逐条重新登记规则，并独立拼装 `gc-cost-model-v1` 规范文本。`--profile gc-restricted-1` 时第二实现重新登记四条转换规则，核对 `gc-cost-v1`；默认仍核对 31 条的 `gc-cost-v0`。不给 `--cost` 时核对当前构建生成的模型；给 `--cost FILE` 时先严格读取已发布 JSON（封闭字段集、重复键拒绝、64 条规则上限），未知 `schema_version` 退出 2，随后从报告字段重算摘要并逐项比较头部计数、账本、宿主观测项与每条规则。差异进入 `mismatches`，状态为 `mismatch` 并退出 3；报告自身以 `gc-cost-recheck-v1` 规范文本绑定 `recheck_sha256`。该命令只验证两份规则表一致和报告绑定，不校准数值，也不签发收据。

| 字段 | 内容 |
| --- | --- |
| 来源 | `static`（固定基价）、`operand-length`（栈上长度/计数）、`immediate-count`（`array.new_fixed` 立即数） |
| 公式 | 静态取 `base`；动态取 `base + per_unit × units`，按 i64 检查乘加溢出 |
| 单位 | `element`；静态规则为 `none` |
| 零长度 | `charge-base`：动态操作长度为 0 仍收基价 |
| Trap 先后 | `precharge-then-trap`：先扣预算，再触发分配失败、越界或转换失败 |
| 账本 | `allocation-failure`、`cast-failure`、`budget-exhaustion` 分别记账 |
| 宿主记录 | `collector-pause`、`heap-peak` 不进入指令成本 |
| `model_sha256` | 规则规范文本的 SHA-256，独立于 Core 规则身份 |

Phase C 的 C2 阶段为 `gc-restricted-1` 发布独立成本身份 `gc-cost-v1`：`gc-cost --profile gc-restricted-1` 只登记四条转换指令，状态 `defined-analysis`，`total_instructions` 仍为 31（目录未变）、`defined_rules=4`、`receipt_ready_rules=0`。规则与 `gc-cost-v0` 中同名的四条数值相同，但规范文本、摘要与 `gc-cost-v0` 分开；`gc-cost-v0` 的 31 条规则文本与摘要保持不变。

规则数值是候选量级（字段访问 1、类型测试/转换 2、分配 3、数组批量 3 + n），不是实测值。`receipt_ready_rules=0` 使任何计量或证明流程都无法消费这些规则；`gc-admit` 在默认 Profile 下仍对 GC 构造返回 `LF-E002`，在 `gc-restricted-1` 下也只返回特性层 `accepted-analysis`。C3 已为四条转换指令落地插桩制品与逐字节擦除等价，但成本数值校准与 GC 指令的运行期语义仍未定义，因此任何规则都不能把 `receipt_ready` 置为 `true`；未来若某条规则给不出定义，必须保持未定义并拒绝使用，不能靠默认值放行。

## 5b GC 静态上界（无循环）

`gc-bound <module.wasm> [--export NAME]` 发布 `gc-bound-v1`。它只对满足全部条件的导出函数给出上界：导出有定义函数体；模块内任何函数体都没有循环或 `try`；直接调用图无环，且没有间接调用、尾调用或导入函数调用；模块没有运行期长度站点；全部 GC 与 Core 指令都能静态定价。

没有 `block`、`if`、分支、`return` 或直接调用时报告 `straight-line-static`；含 `block`、`if`/`else`、`br`、`br_if`、`br_table`、`return`、`br_on_null`、`br_on_non_null`、`br_on_cast*` 或直接调用时报告 `acyclic-static`。无调用时，每条执行路径上每个静态站点最多经过一次，模块全部静态站点成本之和是保守上界。有直接调用时，从导出与 `start` 两个根出发，按调用点重数累加每个函数体的执行次数，再乘函数体静态成本求和；分支只可能让重数偏大，因此结果仍是上界。空路径可跳过站点，所以上界是保守值而不是精确扣费。

其余情况返回 `unbounded` 与原因：`control-flow`（循环或异常控制）、`call-cycle`、`import-call`、`indirect-call`、`call-target`、`cost-overflow`、`runtime-length-site`、`dynamic-core-instruction`、`export-not-found`、`imported-function`。退出码 0 表示有上界，3 表示无上界，2 表示输入错误。

`gc-run` 消费同一分析：直线型导出报告 `bound: straight-line-static-upper = N`，无环分支或调用图导出报告 `bound: acyclic-static-upper = N`，并把完成扣费必须不超过 N 纳入判定；预算低于上界时耗尽记为 `expected-difference`。`script/gc_bound_test.py` 复放 5 个静态夹具、1 个无环分支夹具、3 个直接调用夹具、递归与导入调用拒绝、3 个无上界控制与运行期边界，40/40 通过。探针与语料产物含循环，仍是 `unbounded`。

## 6 GC 计量计划

`gc-metering-plan <module.wasm>` 把 `gc-inventory` 的每条 GC 指令与 `gc-cost-v0` 规则绑定，输出 `gc-metering-plan-v1` 的计量点列表：

| 站点来源 | 检查点 | 静态成本 |
| --- | --- | --- |
| `static` | `precharge` | 规则基价 |
| `immediate-count` | `precharge` | `base + per_unit × units`，`units` 取自 `array.new_fixed` 的 u32 立即数 |
| `operand-length` | `runtime-charge` | 无；记录运行期操作数名 |

`status` 为 `no-gc-instructions`、`planned-static-complete` 或 `planned-incomplete`；只要存在运行期站点就是 `planned-incomplete`，`static_complete=false`。所有站点 `receipt_ready=false`，计划不插桩、不执行、不签发收据，也不改变准入。`static_precharge_total` 只汇总静态与立即数站点；规则缺失、立即数计数畸形或汇总溢出 i64 都 fail-closed，不产生部分计划。计划摘要绑定模块、成本模型、状态、计数与全部站点。

`gc-metering-plan --profile gc-restricted-1` 只接受该 Profile 的四条转换指令与 `func` / `extern` 堆类型；其它指令或堆类型按 `LF-E002` 拒绝，不产生部分计划。四条规则都是静态预扣，因此正例计划为 `planned-static-complete`、`cost_model=gc-cost-v1`，每个站点 2 单位，`receipt_ready=false`。默认 Profile 仍按 `gc-cost-v0` 生成计划，输出与 C1 前逐字节一致。

真实 MoonBit `wasm-gc` 模块 `probe.wasm` 的实测计划是 `planned-incomplete`：36 个站点中 31 个静态、1 个立即数、4 个运行期，静态预扣费合计 41。

## 7 独立计划检查与制品绑定

`gc-check-plan <module.wasm>` 用第二实现从原始字节重建 GC 计量计划，并与第一份 `gc-metering-plan-v1` 逐项比对。第二实现有自己的 LEB128、节遍历、值类型/块类型/堆类型与指令长度解码，不调用 `@wasm.scan_gc_instructions`、`@wasm.Reader` 或 `gc_cost_rule`；它独立重建站点偏移、子操作码、来源、检查点、规则绑定、静态预扣合计与状态。`--profile gc-restricted-1` 时第二实现还核对模块中的 GC 指令都在四条转换指令内，并绑定 `gc-cost-v1` 摘要。

`gc-check-plan <module.wasm> --plan FILE` 检查一份已发布或由另一方生成的计划。命令先严格读取 JSON（封闭字段集、类型、长度上限、重复键拒绝），未知 `schema_version` 按不支持的格式退出 2；随后从报告字段重建规范文本并重算 `plan_sha256`，再核对报告声明的模块摘要、Profile、成本模型 ID 与成本模型摘要是否与本次输入和当前构建一致。绑定检查使用重算值，不信任报告声明；模块、Profile 或成本模型漂移都进入差异列表。最后仍交给第二实现重建站点并比对计数、状态、静态预扣合计、`instruction_count` 与 `receipt_ready`。

报告 `gc-plan-check-v1` 包含两侧摘要、站点数与差异列表。`verified` 要求绑定、站点、计数、状态和静态预扣合计全部一致；任一差异即 `mismatch`，退出码 3。畸形模块字节、畸形计划 JSON 或第二实现不支持的编码退出码 2，不会返回 `verified`。

这仍是分析层的独立检查：它验证已发布计划的读取、绑定、分类与成本绑定，不验证插桩后的 GC 制品，也不签发收据。真实 `probe.wasm` 实测 `verified`，36 个站点一致，计划摘要 `c82c960e…feb9`，第二摘要 `59c7983d…f28ee4`；把 `plan_sha256` 或 `module_sha256` 改成零值后分别得到对应差异，退出码 3。

## 8 独立清单检查

`gc-check-inventory <module.wasm>` 用与 `gc-check-plan` 相同的第二解码器重新扫描代码节，但逐条重建完整清单：函数体序号、绝对偏移、子操作码、名称，以及每个立即数的种类、文本值和绝对偏移。第二实现有自己的 LEB128、值类型/块类型/堆类型读取和立即数分类，不调用 `@wasm.scan_gc_instructions`、共享清单构造函数或第一实现的立即数名称表。`--profile gc-restricted-1` 时清单状态为 `observed-analysis`，Profile 外的指令或堆类型进入差异列表，报告不会返回 `verified`。

报告 `gc-inventory-check-v1` 绑定模块摘要、第一份清单摘要与第二重建摘要，记录两侧函数体、指令和立即数计数以及逐行差异。`verified` 要求计数、状态和指令/立即数行全部一致；`mismatch` 退出 3，畸形字节退出 2。

该检查补上计量计划没有消费的立即数：`struct.get*` / `struct.set` 的字段索引、`array.new_data` / `array.init_data` 的数据索引、`array.new_elem` / `array.init_elem` 的元素索引，以及 `ref.test` / `ref.cast` / `br_on_cast*` 的堆类型文本，都由第二实现独立复核。真实 `probe.wasm` 实测 36 条指令、41 个立即数全部一致，第二摘要 `6ee6c010…6fe11`。它仍不验证 GC 类型合法性、插桩制品或运行期行为。

`gc-check-inventory <module.wasm> --inventory FILE` 读取一份已发布清单。命令严格解析 JSON，从报告字段重建规范文本并重算 `inventory_sha256`；声明摘要与重算值比对，模块摘要、Profile、函数体数、指令数、立即数与逐行内容由第二实现核对，任一不一致即 `mismatch`，退出码 3；畸形 JSON 或未知 `schema_version` 退出 2。报告中的 `inventory_sha256` 输出重算值，不采信声明值。真实 `probe.wasm` 的已发布清单复核为 `verified`，36 条指令、41 个立即数一致，清单摘要 `11d6526b…d0f1`。

## 9 独立结构图检查

`gc-check-graph <module.wasm>` 用第二实现从原始字节重建类型节：rec group、sub/final subtype、func/struct/array comptype、supertypes、参数/结果、字段存储类型、可变性与全部绝对偏移，并与第一份 `gc-type-graph-v1` 逐行比对。第二实现有自己的节遍历、类型向量、值类型/堆类型文本和第一个 GC 偏移计算，不调用 `@wasm.parse_gc_type_graph`。

报告 `gc-graph-check-v1` 绑定模块摘要、第一结构图摘要与第二重建摘要，记录首个 GC 偏移、类型数、字段数与差异列表。`verified` 要求状态、偏移、计数和逐行内容全部一致；`mismatch` 退出 3，畸形字节退出 2。

真实 `probe.wasm` 实测 22 个类型、8 个字段、首个 GC 偏移 11，全部一致，第二摘要 `6e0c022b…8de9`。检查只覆盖类型节结构，不判定子类型合法性、不解析调用类型索引，也不改变准入。

`gc-check-graph <module.wasm> --graph FILE` 读取一份已发布结构图。命令严格解析 JSON，从报告字段重建规范文本并重算 `graph_sha256`；声明摘要与重算值比对，模块摘要、Profile、首个 GC 偏移、类型/字段计数与逐行内容由第二实现核对，任一不一致即 `mismatch`，退出码 3；畸形 JSON 或未知 `schema_version` 退出 2。报告输出重算后的 `graph_sha256`，不采信声明值。真实 `probe.wasm` 的已发布结构图复核为 `verified`，22 个类型、8 个字段、偏移 11 一致，结构图摘要 `b529b9cf…ee6a`。

## 10 GC 插桩、擦除与独立复核

`gc-instrument <module.wasm> --profile gc-restricted-1 -o FILE [--report FILE]` 把每条 `gc-restricted-1` 转换指令与 `gc-cost-v1` 规则绑定，在站点前插入一条 S-EAGER 静态预扣片段，并在模块末尾追加 `gc-metering-layout-v1`。它只接受 `gc-restricted-1`；默认 Profile、Profile 外指令或堆类型、无站点模块、导出名冲突与非规范编码都 fail-closed，不产生部分制品。

输入先按 GC 解码器解码，再重新编码；只有重编码逐字节等于输入才继续，否则报 `LF-E002` 与 `module encoding is not canonical; erase equivalence cannot be proven`。这条前置条件保证擦除结果可以与原模块按字节比较，而不是只按结构比较。模块已有 `__lf_fuel_get`、`__lf_fuel_set` 或 `__lf_status` 导出时按 `LF-E003` 拒绝，退出码 2。

S-EAGER 片段共 10 条指令，栈中性，插入在转换指令之前：

| # | 指令 | 作用 |
| --- | --- | --- |
| 1 | `global.get G_FUEL` | 读当前余额 |
| 2 | `i64.const cost` | 该站点的 `gc-cost-v1` 静态基价 |
| 3 | `i64.sub` | 扣除预扣费 |
| 4 | `global.set G_FUEL` | 写回余额 |
| 5 | `global.get G_FUEL` | 重新读取以判断耗尽 |
| 6 | `i64.const 0` | 比较零 |
| 7 | `i64.lt_s` | 余额是否为负 |
| 8 | `if void` | 耗尽分支 |
| 9 | `call F_EXHAUST` | 置 `G_STATUS=1` 并 `unreachable` |
| 10 | `end` | 结束分支 |

追加布局固定 4 个类型（`()->()`、`()->i64`、`(i64)->()`、`()->i32`）、4 个函数（`F_EXHAUST`、`fuel_get`、`fuel_set`、`status`）、2 个全局（`G_FUEL mut i64` 初值 100000000、`G_STATUS mut i32` 初值 0）和 3 个导出（`__lf_fuel_get`、`__lf_fuel_set`、`__lf_status`）。原有类型、函数、全局与导出索引空间保持不变。辅助函数体固定：`fuel_set` 把输入夹取到 `[0, 2^62−1]` 并清零状态，`fuel_get` 返回余额，`status` 返回状态。布局规范文本与摘要由 `gc_metering_layout_v1_canonical()` / `gc_metering_layout_v1_sha256()` 发布，当前摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e`。

`gc-instrument-v1` 报告绑定原模块摘要、插桩模块摘要、擦除预期摘要、`gc-restricted-1`、`gc-cost-v1` 摘要、布局 ID 与摘要、`start_fuel=100000000`、函数体/指令/站点/检查点计数与静态成本合计；每个站点记录函数体序号、原模块绝对偏移、子操作码、名称与规则基价。`receipt_ready` 固定为 `false`。

`gc-erase <metered.wasm> -o FILE` 解码插桩模块，校验追加布局与四个辅助函数体，再逐函数体扫描 S-EAGER 片段并删除。片段未跟支持的转换指令、转换指令前无片段或片段金额不等于该规则的 `gc-cost-v1` 基价都退出 2，不产生“看起来擦干净”的部分结果。输出不读取原模块；是否逐字节等于原模块由 `gc-check-instrument` 判定。

`gc-check-instrument <original.wasm> <metered.wasm> [--report FILE]` 是 C3 的第二实现。它不读取插桩器内部的计划或片段列表：从原模块独立重建 GC 指令清单与 `gc-cost-v1` 绑定得到期望站点，从插桩模块字节重新扫描片段得到实际站点，校验追加布局与原模块各节前缀保持不变，并擦除片段。擦除结果必须与原模块逐字节相等。报告 `gc-instrument-check-v1` 记录两侧摘要、`erased_bytes_equal`、`report_bound`、期望/实际站点数与差异列表；退出码 0 `verified`、3 `mismatch`、2 输入或解析错误。给出 `--report FILE` 时，报告字段先重算 `report_sha256` 再逐项绑定模块、成本模型、布局与站点；任一不一致即 `mismatch`。

片段扫描记录的是插桩模块偏移，报告绑定使用原模块坐标：只有在擦除字节相等时，原模块的站点偏移才被采用；否则偏移差异进入差异列表，不会返回 `verified`。

## 11 运行期差分与上界

`gc-run <original.wasm> <metered.wasm> --export NAME [--fuel N] [--arg V]... [--engine v8|wasm5|both] [--json] [-o FILE]` 在请求的运行时上执行原模块与插桩模块，分别报告语义、燃料账本、Trap 分类与不可比较项。它先调用 `gc-check-instrument` 的完整复核：站点、布局或 `gc-cost-v1` 绑定任一不一致、或擦除结果不等于原模块，都退出 2，不进入引擎。

引擎能力不同，报告按能力说话：

| 引擎 | 适配器 | 语义 | 账本 | Trap 分类 |
| --- | --- | --- | --- | --- |
| `v8` | 同实例 `set → call → get` | 可比 | 可比 | 可比 |
| `wasm5` | 进程级，每次调用新实例 | 可比 | 不可比 | 不可比 |

`shape` 分四档，`shape_reason` 记录判定原因：

| 形状 | 判定 | 上界 |
| --- | --- | --- |
| `flat` | 模块的全部函数体都不含分支或调用操作码（`block`、`loop`、`if`/`else`、`br`、`br_if`、`br_table`、`return`、`call`、`call_indirect`、尾调用、`call_ref`/`return_call_ref` 与 `br_on_null`/`br_on_non_null`）；原因 `straight-line` | `static-cost-total` = 模块全部站点成本合计 |
| `call-graph` | 从导出函数可达的函数体只含直线代码、直接 `call`（0x10）与目标可枚举的 `call_indirect`（0x11），调用图无环，且不调用导入函数；目标可枚举要求恰有一张本地定义、无初始化表达式且未导出的 funcref 表，元素段全部为活动索引式段并指向表 0，没有 start 节与表写入；不可达函数体不参与判定；原因 `acyclic-calls` | 纯直接调用图为 `reachable-call-cost` = 可达函数体成本按执行次数加权求和（精确）；含可枚举间接目标时为 `reachable-call-upper-bound` = 同一加权和，但每个间接站点连向全部元素段目标，是保守上界 |
| `branch-graph` | 从导出函数可达的函数体只含直线代码、直接 `call` 与不构成回边或回边是规范递减或递增循环的结构化控制流（`block`、`loop`、`if`/`else`、`br`、`br_if`、`br_table`、`return`）；直接调用图无环且不调用导入函数；不可达函数体不参与判定；原因 `acyclic-branches`（无回边）或 `bounded-loop`（规范递减或递增循环） | `branch-upper-bound` = 每个函数体取分支路径的最大站点成本，有界循环按迭代次数乘以循环体最大值，再按调用边加权 |
| `control-flow` | 可达函数体含无法识别为规范递减或递增循环的指向 `loop` 的回边、不可枚举目标的间接/尾/函数引用调用、暂不分析的控制操作码、直接或间接调用出现环、调用导入函数，或导出的是导入函数；原因分别为 `loop-cycle`、`indirect-call`、`control-opcode`、`call-cycle`、`import-call`、`imported-export` | `none` |

`call-graph` 与 `branch-graph` 的执行次数按调用边计数：直接 `call` 与每个目标可枚举的 `call_indirect` 站点都连向被调函数体，间接站点对元素段中的每个目标各连一条边，因此被调函数体按可能入边数量累加；图无环才能得到有限值。`branch-graph` 的单个函数体成本取顺序站点的和，`if` 两支取较大者，`block` 与无回边的 `loop` 取内容，规范递减或递增循环按迭代次数乘以循环体最大值；嵌套有界循环递归相乘。`br` 提前跳过的代码仍按未跳过计入，因此结果是上界而非精确路径成本。加权与分支求和使用受检 `i64` 运算，溢出即拒绝。

`flat`、纯直接 `call-graph` 与 `branch-graph`（含 `bounded-loop`）给出精确扣费或分支上界，含可枚举间接目标的 `call-graph` 与 `branch-graph` 的加权结果只给出上界：

- `expected_charge` 在 `flat`/`call-graph` 是完成路径的扣费（`reachable-call-cost` 精确，`reachable-call-upper-bound` 为保守上界），在 `branch-graph` 是 `branch-upper-bound`；
- `bound_kind` 为 `static-cost-total`/`reachable-call-cost` 时完成扣费必须恰好等于 `expected_charge`；`reachable-call-upper-bound` 与 `branch-upper-bound` 的完成扣费只要求不超过 `expected_charge`，不声明路径成本下限，因此低于上界不判失败；
- 四种形状的 `guest_trap` 扣费都不得高于 `expected_charge`，`precharge_on_trap` 记录 Trap 之前是否已经扣费；
- 预算低于 `expected_charge` 时的 `fuel_exhausted` 记录为 `expected-difference`，退出码 0；四种形状在预算覆盖 `expected_charge` 却耗尽时都按差分失败处理。

`control-flow` 报告 `bound_kind=none`、`bound=0`，可达计数全部为 0，不声明上界；耗尽记为不可归因于预算的预期差异，`incomparable` 列出 `static.bound` 并带形状原因。V8 上原模块没有计量 ABI，`original.trap_class` 不可比，Trap 分类只在插桩侧核对；wasm5 的 `fuel`、`status`、`trap_class` 都列入 `incomparable`。

报告 `gc-run-report-v2` 绑定 `gc-restricted-1`、`gc-cost-v1`、`gc-metering-layout-v1`、原模块/插桩模块/擦除摘要、`instrument_check=verified`、`start_fuel`、预算是否显式、形状与原因、站点与静态成本、`reachable_body_count`/`reachable_site_count`/`call_edge_count`/`max_body_executions`、每个引擎的两侧观测与评估；`run_sha256` 由规范文本重算。`gc-run-report-v1` 保留为 C4 历史格式，CLI 只发布 v2。退出码 0 通过或预期差异、1 差分失败、2 输入或用法错误、3 引擎没有执行。`gc-run` 不签发收据，也不把观测改写成 `receipt_ready`。

## 12 准入报告

`gc-admit <module.wasm>` 对模块做一次常规解码，并把结果映射为四种状态：

| 状态 | 退出码 | 报告字段 | 含义 |
| --- | --- | --- | --- |
| `not-gc` | 0 | `code`、`feature`、`offset` 为 `null` | 未观察到 GC 构造，模块仍受 LFS-1 Core 子集约束 |
| `accepted-analysis` | 0 | `code`、`feature`、`offset` 为 `null` | `gc-restricted-1` 观察到至少一条 `func` / `extern` 转换指令并通过 Core 解码；只做特性层准入，不检查栈类型 |
| `rejected` | 3 | `code=LF-E002`，带 `feature` 与 `offset` | 观察到 Profile 外的 GC 构造，或观察到其它不支持特性 |
| `malformed` | 2 | `code` 为具体 LF-E00x，`feature=null` | 字节畸形、资源超限或其它输入错误 |

`rejected` 的 `reason` 明确写出是 GC 还是 non-GC feature。GC 构造一律不退化为 `LF-E001`；畸形与不支持特性保持分离。准入不产生插桩模块、证书或部分计量结果。

报告绑定两个摘要：`module_sha256` 是输入字节的 SHA-256，`profile_sha256` 是 Profile 规范文本的 SHA-256。后者由目录、成本身份、模块形状与空支持集共同决定，因此新增支持项必然改变 Profile 身份。

## 13 命令

```sh
liwenfuel gc-profile            # gc-restricted-0，人类可读摘要
liwenfuel gc-profile --profile gc-restricted-1   # Phase C 分析准入目录
liwenfuel gc-profile --json     # gc-profile-v1
liwenfuel gc-profile -o FILE    # 原子写入报告，同时打印摘要或 JSON

liwenfuel gc-admit module.wasm            # 默认按 gc-restricted-0 判定
liwenfuel gc-admit module.wasm --profile gc-restricted-1  # 特性层分析准入
liwenfuel gc-admit module.wasm --json     # gc-admission-v1
liwenfuel gc-admit module.wasm -o FILE

liwenfuel gc-type-graph module.wasm            # 类型节结构图摘要
liwenfuel gc-type-graph module.wasm --json     # gc-type-graph-v1
liwenfuel gc-type-graph module.wasm -o FILE

liwenfuel gc-type-check module.wasm            # 类型引用与 supertype 规则检查
liwenfuel gc-type-check module.wasm --json     # gc-type-check-v1
liwenfuel gc-type-check module.wasm -o FILE

liwenfuel gc-check-type module.wasm                  # 第二实现重建并复查类型检查
liwenfuel gc-check-type module.wasm --type-check FILE # 复核已发布报告及其绑定
liwenfuel gc-check-type module.wasm --json           # gc-type-recheck-v1
liwenfuel gc-check-type module.wasm -o FILE

liwenfuel gc-inventory module.wasm             # 代码节 GC 指令清单
liwenfuel gc-inventory module.wasm --profile gc-restricted-1  # 分析清单
liwenfuel gc-inventory module.wasm --json      # gc-instruction-inventory-v1
liwenfuel gc-inventory module.wasm -o FILE

liwenfuel gc-cost          # 评估中的 GC 成本模型摘要
liwenfuel gc-cost --profile gc-restricted-1  # gc-cost-v1 分析模型
liwenfuel gc-cost --json   # gc-cost-model-v1
liwenfuel gc-cost -o FILE

liwenfuel gc-check-cost              # 第二成本表核对当前模型
liwenfuel gc-check-cost --profile gc-restricted-1  # 核对 gc-cost-v1
liwenfuel gc-check-cost --cost FILE  # 复核已发布成本模型及其摘要
liwenfuel gc-check-cost --json       # gc-cost-recheck-v1
liwenfuel gc-check-cost -o FILE

liwenfuel gc-metering-plan module.wasm            # 计量点与预扣费摘要
liwenfuel gc-metering-plan module.wasm --profile gc-restricted-1  # 分析计划
liwenfuel gc-metering-plan module.wasm --json     # gc-metering-plan-v1
liwenfuel gc-metering-plan module.wasm -o FILE

liwenfuel gc-check-plan module.wasm                # 第二实现重建并比对计划
liwenfuel gc-check-plan module.wasm --profile gc-restricted-1  # 比对分析计划
liwenfuel gc-check-plan module.wasm --plan FILE    # 复核已发布计划及其绑定
liwenfuel gc-check-plan module.wasm --json         # gc-plan-check-v1
liwenfuel gc-check-plan module.wasm -o FILE

liwenfuel gc-check-inventory module.wasm                  # 第二实现重建并比对指令清单
liwenfuel gc-check-inventory module.wasm --profile gc-restricted-1  # 比对分析清单
liwenfuel gc-check-inventory module.wasm --inventory FILE  # 复核已发布清单及其绑定
liwenfuel gc-check-inventory module.wasm --json           # gc-inventory-check-v1
liwenfuel gc-check-inventory module.wasm -o FILE

liwenfuel gc-instrument module.wasm --profile gc-restricted-1 -o metered.wasm  # 静态预扣插桩与追加布局
liwenfuel gc-instrument module.wasm -o metered.wasm --report report.json       # 同时写插桩报告
liwenfuel gc-instrument module.wasm -o metered.wasm --json                     # 报告打印到标准输出
liwenfuel gc-erase metered.wasm -o erased.wasm                                 # 擦除片段与追加布局
liwenfuel gc-check-instrument original.wasm metered.wasm                       # 第二实现复核站点、布局与擦除等价
liwenfuel gc-check-instrument original.wasm metered.wasm --report report.json  # 同时绑定插桩报告
liwenfuel gc-check-instrument original.wasm metered.wasm --json                # gc-instrument-check-v1
liwenfuel gc-check-instrument original.wasm metered.wasm -o check.json

liwenfuel gc-run original.wasm metered.wasm --export run                  # V8 与 wasm5 差分
liwenfuel gc-run original.wasm metered.wasm --export run --engine v8      # 同实例账本与 Trap 分类
liwenfuel gc-run original.wasm metered.wasm --export run --fuel 1         # 预算低于静态扣费的预期差异
liwenfuel gc-run original.wasm metered.wasm --export run --json           # gc-run-report-v2
liwenfuel gc-run original.wasm metered.wasm --export run -o report.json

liwenfuel gc-check-graph module.wasm              # 第二实现重建并比对类型图
liwenfuel gc-check-graph module.wasm --graph FILE  # 复核已发布结构图及其绑定
liwenfuel gc-check-graph module.wasm --json       # gc-graph-check-v1
liwenfuel gc-check-graph module.wasm -o FILE
```

`gc-admit`、`gc-type-graph`、`gc-type-check`、`gc-check-type`、`gc-inventory`、`gc-metering-plan`、`gc-check-plan`、`gc-check-inventory`、`gc-check-graph`、`gc-instrument`、`gc-erase`、`gc-check-instrument` 与 `gc-run` 的模块输入可以是普通文件路径或 `-`（标准输入）；`gc-check-plan --plan FILE`、`gc-check-inventory --inventory FILE`、`gc-check-graph --graph FILE`、`gc-check-type --type-check FILE` 与 `gc-check-instrument --report FILE` 的报告输入同样接受 `-`，但不能与模块同时使用标准输入；`gc-instrument` 的模块输出与报告不能同时写标准输出，`gc-check-instrument` 与 `gc-run` 的两个模块也不能同时读标准输入；`gc-profile` 与 `gc-cost` 不接受模块输入。

## 14 Schema 与不变量

| Schema | 用于 |
| --- | --- |
| `docs/schema/gc-profile.schema.json` | `gc-profile --json` / `-o` |
| `docs/schema/gc-admission.schema.json` | `gc-admit --json` / `-o` |
| `docs/schema/gc-type-graph.schema.json` | `gc-type-graph --json` / `-o` |
| `docs/schema/gc-type-check.schema.json` | `gc-type-check --json` / `-o` |
| `docs/schema/gc-type-recheck.schema.json` | `gc-check-type --json` / `-o` |
| `docs/schema/gc-instruction-inventory.schema.json` | `gc-inventory --json` / `-o` |
| `docs/schema/gc-cost-model.schema.json` | `gc-cost --json` / `-o` |
| `docs/schema/gc-metering-plan.schema.json` | `gc-metering-plan --json` / `-o` |
| `docs/schema/gc-plan-check.schema.json` | `gc-check-plan --json` / `-o` |
| `docs/schema/gc-inventory-check.schema.json` | `gc-check-inventory --json` / `-o` |
| `docs/schema/gc-graph-check.schema.json` | `gc-check-graph --json` / `-o` |
| `docs/schema/gc-instrument.schema.json` | `gc-instrument --json` / `-o` |
| `docs/schema/gc-instrument-check.schema.json` | `gc-check-instrument --json` / `-o`；`--report` 的输入 |
| `docs/schema/gc-run-report-v2.schema.json` | `gc-run --json` / `-o` |
| `docs/schema/gc-run-report.schema.json` | C4 历史格式 `gc-run-report-v1` |

十五份 Schema 都是封闭对象：`additionalProperties: false`，版本、状态、成本身份和数组长度固定。`gc-profile.schema.json` 允许 `gc-restricted-0` / `gc-restricted-1` 两个版本，并按 `profile_version` 条件约束状态、支持数组和模块形状行数：`gc-restricted-0` 的支持集为空、模块形状 5 行；`gc-restricted-1` 的支持指令 4 条、支持类型 2 条、模块形状 6 行。准入 Schema 对 `not-gc`、`accepted-analysis`、`rejected`、`malformed` 分别约束字段组合，`accepted-analysis` 与 `not-gc` 都清空 code/feature/offset，`rejected` 必须携带 `LF-E002`、非空 feature 和非负整数 offset；结构图 Schema 按 `kind` 约束字段、参数与结果数组，并要求 `array` 恰好一个字段；类型检查 Schema 固定二十条 `checks` 与一条 `not_checked`，`valid` 时 `issues` 为空、`invalid` 时至少一条，issue code 限定为三十四种已发出的诊断；类型复查 Schema 要求 `verified` 时差异为空、`mismatch` 时至少一条，并把两侧状态与 issue 条数绑定；清单 Schema 按 `profile_version` 约束状态（v0 为 `no-gc-instructions` / `observed-unsupported`，v1 为 `no-gc-instructions` / `observed-analysis`）、条数的一致性、立即数种类和数组长度；成本 Schema 按 `profile_version` 条件约束：v0 固定 31 条 `gc-cost-v0` 规则，v1 固定 4 条 `gc-cost-v1` 规则并要求子操作码与助记符顺序，两者都固定成功/失败账本、宿主记录项与 `receipt_ready=false`；计量计划 Schema 按站点来源约束检查点、`units`、`static_cost` 与运行期操作数，并要求状态、`static_complete` 与 `dynamic_sites` 一致，v1 还要求 `cost_model=gc-cost-v1` 且计划为静态完整；计划检查与清单检查 Schema 的 `profile_version` 接受 v0/v1；成本复查 Schema 按 Profile 绑定 v0/v1 成本模型；计划检查 Schema 要求 `verified` 时差异为空、`mismatch` 时至少一条差异，并绑定两侧摘要；清单检查 Schema 另绑定第一/第二清单摘要、两侧函数体/指令/立即数计数，并采用同一差异规则；结构图检查 Schema 绑定两侧结构图摘要、首个 GC 偏移与类型/字段计数，`verified` 时差异为空；插桩 Schema 固定 `gc-restricted-1`、`gc-cost-v1`、`gc-metering-layout-v1`、`start_fuel=100000000` 与非空站点，站点只接受四条转换指令且 `cost=2`，并要求 `receipt_ready=false`；插桩检查 Schema 要求 `verified` 时 `erased_bytes_equal=true`、期望/实际站点至少 1 且差异为空，`mismatch` 时至少一条差异；运行期差分 Schema 固定 Profile、成本、布局、`instrument_check=verified` 与 `erased_bytes_equal=true`，并按 `shape` 与 `shape_reason` 联合约束：`flat` 对应 `straight-line`、`static-cost-total`、可达函数体 1 且无调用边；`call-graph` 对应 `acyclic-calls`、`reachable-call-cost`、可达函数体至少 2 且调用边至少 1；`branch-graph` 对应 `acyclic-branches`、`branch-upper-bound`、可达函数体至少 1 且最大执行次数至少 1；`control-flow` 对应 `bound=0` 且可达计数全为 0；`bound_kind` 与 `shape` 双向绑定，`static-cost-total` 与 `reachable-call-cost` 的 `bound` 至少 2，`branch-upper-bound` 的 `bound` 至少 0，并把整体状态与引擎评估绑定：`failed` 至少一个 `failed`，`not-executed` 至少一个 `not-executed`，`passed` 不得含 `failed` 或 `not-executed`；每个引擎的 `passed` 与 `expected-difference` 要求 `mismatches` 为空，`failed` 与 `not-executed` 至少一条差异，`expected-difference` 至少一条预期差异。

不变量：

1. `gc-restricted-0` 的 `supported_instructions` 与 `supported_types` 为空；`gc-restricted-1` 只登记四条转换指令与 `func` / `extern` 两种堆类型。加入任一支持项或改变堆类型集合必须发布新的 `profile_version` 与摘要。
2. `gc-restricted-0` 的 `cost_status=undefined-for-gc`；`gc-restricted-1` 的 `cost_status=defined-analysis` 并绑定 `gc-cost-v1`。GC 不进入 `cost-v1`，`gc-cost-v0` 与 `gc-cost-v1` 都不改变现有 Core `rule_sha256`。
3. 默认 Profile 下任何 GC 构造都 fail-closed，错误分类为 `LF-E002`，偏移为模块绝对偏移；`gc-restricted-1` 只对四条转换指令与 `func` / `extern` 堆类型返回 `accepted-analysis`，其余构造保持同一错误分类。
4. `gc-admit` 只做准入分类，不证明类型合法性、不执行、不计量；`accepted-analysis` 不表示取到了操作数栈上的 `ref`，也不表示指令可计费。
5. `gc-type-graph` 只描述类型节；`parsed-unsupported` 不改变准入结论，也不产生可执行制品。
6. `gc-inventory` 只逐条记录 GC 指令与立即数；`observed-unsupported` 不是支持声明，也不改变准入结论。`--profile gc-restricted-1` 只接受四条转换指令与 `func` / `extern` 堆类型，状态为 `observed-analysis`，其余构造按 `LF-E002` 拒绝。
7. `gc-cost` 默认使用独立身份 `gc-cost-v0`；`--profile gc-restricted-1` 使用 `gc-cost-v1`，两者 `receipt_ready_rules=0`，不签发收据，不参与准入或计量。
8. `gc-metering-plan` 只绑定清单与规则；存在运行期站点即为 `planned-incomplete`，所有站点 `receipt_ready=false`，不插桩、不执行。`--profile gc-restricted-1` 只绑定 `gc-cost-v1` 的四条静态规则，Profile 外构造按 `LF-E002` 拒绝。
9. `gc-check-plan` 只重建分析计划；第二实现与第一实现不一致即 `mismatch`，无法重建即错误退出，不返回 `verified`。`--profile gc-restricted-1` 还要求站点都在该 Profile 内并绑定 `gc-cost-v1`。
10. `gc-check-inventory` 只重建指令清单；指令、名称、立即数值或偏移任一不一致即 `mismatch`，不据此改变准入或签发收据。`--profile gc-restricted-1` 的状态为 `observed-analysis`，Profile 外指令同样进入差异列表。
11. `gc-check-graph` 只重建类型节结构；rec group、subtype、字段、值类型或偏移任一不一致即 `mismatch`，不判定类型合法性。
12. `gc-check-plan --plan` 只核对已发布计划与模块、Profile、成本模型的绑定；计划字段不可解释即错误退出，绑定或站点差异即 `mismatch`，摘要由报告字段重算而不是采信声明值。
13. `gc-check-inventory --inventory` 只核对已发布清单与模块、Profile 的绑定；清单字段不可解释即错误退出，摘要、模块或逐行差异即 `mismatch`，清单摘要由报告字段重算。
14. `gc-check-graph --graph` 只核对已发布结构图与模块、Profile 的绑定；结构图字段不可解释即错误退出，摘要、模块、首个 GC 偏移或逐行差异即 `mismatch`，结构图摘要由报告字段重算。
15. `gc-type-check` 只执行报告列出的二十条规则；`valid` 不表示操作数栈与局部变量的运行期类型合法，`not_checked` 列出该排除项，检查不改变准入结论。
16. `gc-check-type` 只复查第一份类型检查报告；状态、计数、规则清单或 issue 三元组任一不一致即 `mismatch`，`detail` 措辞不作为一致性条件，也不改变准入。`--type-check` 只核对已发布报告的摘要与绑定，声明摘要不作真值，报告字段不可解释即错误退出。
17. `gc-instrument` 只接受 `gc-restricted-1`、规范编码与至少一个站点；非规范编码、Profile 外构造、零站点与保留导出名都 fail-closed，不产生部分制品，也不进入 Core `instrument` 流水线。
18. `gc-instrument` 只在站点前插入 S-EAGER 片段并在模块末尾追加 `gc-metering-layout-v1`；`gc-erase` 删除两者，`gc-check-instrument` 的 `verified` 要求擦除结果与原模块逐字节相等，站点由第二实现独立重建。
19. `gc-instrument-v1` 与 `gc-instrument-check-v1` 的摘要由字段重算；报告、模块、`gc-cost-v1` 或布局绑定任一不一致即 `mismatch`。两条命令都不签发收据，`receipt_ready` 保持 `false`，也不声明 GC 指令的运行期语义。
20. `gc-run` 只在 `gc-check-instrument` 复核通过后执行；直线型与纯直接无环调用图声明精确上界，完成扣费必须等于 `expected_charge`；含可枚举间接目标的调用图声明 `reachable-call-upper-bound`，无环结构化分支声明 `branch-upper-bound`，完成扣费不得超过它们；预算低于 `expected_charge` 时的耗尽记为 `expected-difference`。含未识别回边、不可枚举目标的间接调用、调用环或导入调用的模块不声明上界；规范递减或递增循环声明 `branch-upper-bound`；wasm5 的账本、状态与 Trap 分类，以及 V8 原模块的 Trap 分类，都必须列入 `incomparable`。运行观测不改变 `receipt_ready=false`，也不表示 GC 指令获得支持。

## 15 可重复检查

在仓库根执行：

```sh
moon test --target native src/wasm
moon test --target native src/gcprofile
python3 script/gc_profile_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c2_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c2_baseline_test.py
python3 script/gc_phase_c3_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c3_baseline_test.py
python3 script/gc_phase_c4_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c4_baseline_test.py
python3 script/gc_phase_c5_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c5_baseline_test.py
python3 script/gc_phase_c6_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c6_baseline_test.py
```

当前实测：`src/wasm` 单元测试 113/113；`src/gcprofile` 单元测试 946/946，在 `wasm`、`wasm-gc`、`js`、`native` 四后端通过；`gc_profile_test.py` 1122/1122；`gc_phase_c_test.py` 142/142 项通过，其中 9 个正例模块与 `wasm-tools validate` 一致；`gc_phase_c2_test.py` 201/201 项通过，其中 8 个正例模块与 `wasm-tools validate` 一致；`gc_phase_c3_test.py` 117/117 项通过，8 个正例模块的插桩件与擦除件共 18 个模块与 `wasm-tools validate` 一致，单站点夹具的插桩摘要 `ffabdfa6…85e987`、报告摘要 `e7886103…49a4a9` 固定，擦除逐字节等于原模块，篡改片段金额、布局导出或报告字段均退出 3；`gc_phase_c4_test.py` 106/106 项通过，5 个夹具的原模块与插桩模块共 10 个模块与 `wasm-tools validate` 一致，V8 完成扣费等于被调函数体的静态成本（四站点 8、双函数体 2/4），cast 夹具的 `guest_trap` 在 Trap 前扣费 2，`--fuel 1` 得到 `expected-difference`，分支夹具声明分支上界 2（`if` 取较重分支），wasm5 只比较语义，真实 `probe.wasm` 按 `LF-E002` 被拒并记为 C4 阻塞项；`gc_phase_c5_test.py` 134/134 项通过，8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，直接调用链扣费 4、共享被调函数体按两条入边扣费 8、不可达函数体的分支不影响可达调用图上界，调用链预算 1 得到 `expected-difference`，直接调用环与导入调用在单测中判定为无上界；`gc_phase_c6_test.py` 162/162 项通过，9 个夹具的原模块与插桩模块共 18 个模块与 `wasm-tools validate` 一致，`if` 与 `if/else` 声明分支上界 2、`block` 与单次 `loop` 声明上界 2、`br_if` 回边得到 `control-flow`/`loop-cycle`、间接调用得到 `indirect-call`、分支加直接调用扣费 4 且上界 4，分支预算 1 得到 `expected-difference`；`gc_phase_c7_test.py` 106/106 项通过，5 个夹具的原模块与插桩模块共 10 个模块与 `wasm-tools validate` 一致，三次递减循环扣费 6 且上界 6、单次递减循环扣费 2 且上界 2、两层 2×2 递减循环扣费 8 且上界 8，非规范回边仍为 `control-flow`/`loop-cycle`，循环预算 1 得到 `expected-difference`；`gc_phase_c8_test.py` 153/153 项通过，9 个夹具的原模块与插桩模块共 18 个模块与 `wasm-tools validate` 一致，i32/i64 递减与递增循环扣费 6 且上界 6、混合嵌套 2×2 扣费 8 且上界 8，零上界与有符号比较仍为 `control-flow`/`loop-cycle`，循环预算 1 得到 `expected-difference`；`gc_phase_c9_test.py` 118/118 项通过，8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，双目标表声明 `reachable-call-upper-bound` 6 而实际只扣 2、第二个表项扣 4、双站点上界 12 而扣 6，分支目标保持 `branch-upper-bound` 6，被动元素段、`table.grow` 与导入目标分别保持 `indirect-call`/`import-call`，循环内可枚举间接调用按迭代次数加权（见 C11），表元素段被篡改的插桩件退出 2；`gc_phase_c10_test.py` 168/168 项通过，9 个夹具的原模块与插桩模块共 18 个模块与 `wasm-tools validate` 一致，计数 6、步长 2 的 i32/i64 递减与上界 5、步长 2 的递增均按 3 次迭代扣费 6，循环内直接调用与嵌套循环按边权重得 12 与 16、被调循环得 12，入口直线段赋值一次的局部计数得 `bounded-loop` 上界 10（C14 起）、多次写入或控制流后赋值仍保持 `loop-cycle`，不整除或零步长保持 `loop-cycle`；`gc_phase_c11_test.py` 195/195 项通过，10 个夹具的原模块与插桩模块共 20 个模块与 `wasm-tools validate` 一致，循环内可枚举间接调用在索引 0/1 与双站点下报告 `branch-upper-bound` 16/16/28 而实际扣费 8/12/16，被动目标保持 `indirect-call`，直接尾调用报告调用图上界 4 且两个引擎扣费 4，循环内尾调用报告加权上界 8 而实际扣费 4，可枚举 `return_call_indirect` 报告上界 6 而扣费 2，循环内 `return_call_indirect` 与导入尾目标分别保持 `loop-cycle` 与 `import-call`；`gc_phase_c12_test.py` 109/109 项通过，5 个夹具的原模块与插桩模块共 10 个模块与 `wasm-tools validate` 一致，参数递减（实参 6、步长 2）与参数递增（实参 5、步长 2）都报告 `branch-upper-bound` 6 且两个引擎扣费 6，一次迭代边界得上界 2、扣费 2，被写入的参数保持 `loop-cycle` 而实际扣费 14，C11 循环内可枚举间接调用回归上界 16、扣费 8，预算 1 得到 `expected-difference`；`gc_phase_c13_test.py` 195/195 项通过，10 个夹具的原模块与插桩模块共 20 个模块与 `wasm-tools validate` 一致，常量实参传给单 i32 参数被调函数后递减与递增都报告上界 8、扣费 8，同值双调用点得上界 14、扣费 14，异值双调用点自 C17 起取最大叶函数成本得上界 14、扣费 12，导出目标保持 `loop-cycle`，双参数自 C19 起得上界 8、扣费 8，已知局部实参得上界 8，根参数转发得上界 8，尾调用得上界 6，被写入的调用方参数保持 `loop-cycle`；`gc_phase_c14_test.py` 194/194 项通过，10 个夹具的原模块与插桩模块共 20 个模块与 `wasm-tools validate` 一致，根函数入口直线段赋值的局部作为递减初值与递增上界都报告上界 6、扣费 6，根 i32 参数复制到局部后同样得上界 6，被调函数把传播到的参数复制到局部后递减与递增都得上界 8、扣费 8，局部两次写入自 C40 起按最后一次写入得上界 14、扣费 14，控制流之后赋值与被写入参数复制保持 `loop-cycle`；`gc_phase_c15_test.py` 188/188 项通过，10 个夹具的原模块与插桩模块共 20 个模块与 `wasm-tools validate` 一致，根局部实参传给步长二被调函数得上界 8、扣费 8，根参数复制到局部后仍上界 8，同值双调用点上界 14、扣费 14，异值局部自 C17 起得上界 14、扣费 12，两次写入自 C43 起按最后一次写入得上界 16、扣费 16，控制流后赋值、零值局部与导出目标保持 `loop-cycle`，尾调用局部实参上界 6，三函数局部复制链上界 8、可达函数体 3；`gc_phase_c16_test.py` 222/222 项通过，12 个夹具的原模块与插桩模块共 24 个模块与 `wasm-tools validate` 一致，tee 常量实参、tee 写入的入口直线段局部实参与链式 tee 都得 `branch-upper-bound` 8、扣费 8，同值双 tee 调用点上界 14、扣费 14，异值 tee 自 C17 起得上界 14、扣费 12，双写 tee 局部自 C43 起得上界 14、扣费 14，控制流后与零值 tee 局部保持 `loop-cycle`，纯 tee 循环初值与根参数 tee 复制都得上界 6、扣费 6，尾调用 tee 得上界 6，导出 tee 目标保持 `loop-cycle`；`gc_phase_c17_test.py` 179/179 项通过，9 个夹具的原模块与插桩模块共 18 个模块与 `wasm-tools validate` 一致，两个与三个异值常量调用点分别得上界 14/26、扣费 12/20，递增被调、异值局部与异值 tee 都得保守上界 14、扣费 12，同值调用点保持上界 14、扣费 14，混合未知实参自 C43 起得上界 14、扣费 12，非规范有符号循环保持 `loop-cycle`，含调用的被调函数自 C18 起得上界 14、扣费 12；`gc_phase_c18_test.py` 145/145 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，非叶被调、两层非叶链与递增叶函数都得上界 14、扣费 12，参数相关循环的非叶被调得上界 38、扣费 32，同值非叶调用点保持上界 14、扣费 14，混合未知实参自 C43 起得上界 14、扣费 12，非规范叶函数保持 `loop-cycle`；`gc_phase_c19_test.py` 167/167 项通过，8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，异值双参数元组得上界 18、扣费 16，同值元组保持上界 14、扣费 14，入口直线段已知局部元组得上界 18、扣费 16，双参数中转函数把参数传给单参数叶函数得上界 14、扣费 12，双常量尾调用得上界 6、扣费 6，非相邻生产者自 C20 起得上界 8、扣费 8，混合未知元组自 C43 起得上界 14、扣费 14，i64 参数自 C37 起得上界 8、扣费 8；`gc_phase_c20_test.py` 179/179 项通过，9 个夹具的原模块与插桩模块共 18 个模块与 `wasm-tools validate` 一致，单参数与双参数算式实参得上界 8/10、扣费 8/10，`local.set` 窗口与 tee 窗口得上界 8、扣费 8，算式元组经双参数中转函数得上界 6、扣费 6，常量算式尾调用得上界 12、扣费 12，两次写入局部自 C43 起得上界 8、扣费 8，零结果保持 `loop-cycle`，`i32.div_u` 自 C21 起得上界 4、扣费 4；`gc_phase_c21_test.py` 196/196 项通过，10 个夹具的原模块与插桩模块共 20 个模块与 `wasm-tools validate` 一致，位与/或/异或得上界 4/8/6、扣费 4/8/6，左移、掩码移位、右移与循环移位得上界 10/4/4/4、扣费 10/4/4/4，有符号除法与无符号取余的双参数元组得上界 4、扣费 4，两次写入除数自 C43 起得上界 4、扣费 4，异或零结果保持 `loop-cycle`；`gc_phase_c22_test.py` 106/106 项通过，5 个夹具的原模块与插桩模块共 10 个模块与 `wasm-tools validate` 一致，单全局实参、双全局元组与全局加常量算术都得 `branch-upper-bound` 8、扣费 8，可变全局与零值全局保持 `loop-cycle`；`gc_phase_c23_test.py` 89/89 项通过，4 个夹具的原模块与插桩模块共 8 个模块与 `wasm-tools validate` 一致，全局递减初值与全局递增上界都得 `branch-upper-bound` 6、扣费 6，可变全局初值与零值全局上界保持 `loop-cycle`；`gc_phase_c24_test.py` 118/118 项通过，6 个夹具的原模块与插桩模块共 12 个模块与 `wasm-tools validate` 一致，全局加常量初值、全局除法上界与已知局部加上界都得 `branch-upper-bound` 6、扣费 6，可变全局、零值全局与 tee 初值保持 `loop-cycle`；`gc_phase_c41_test.py` 151/151 项通过，8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，void `if`/`else` 两臂同值汇合作为 i32 递推初值/i32 上界/i64 初值/i64 上界得上界 8/4/4/4、扣费 8/4/4/4，两臂异值与循环体内写入四个对照保持 `loop-cycle`；`gc_phase_c42_test.py` 151/151 项通过，8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，无 `else` 与链式同值汇合作为 i32 初值/i32 链/i64 初值/i64 链得上界 8/8/4/4、扣费 8/8/4/4，无 `else` 异值、链式异值、i64 无 `else` 异值与 i64 链式异值四个对照按保留路径或假分支实际扣费 4/8/2/4 并保持 `loop-cycle`；`gc_phase_c43_test.py` 172/172 项通过，9 个夹具的原模块与插桩模块共 18 个模块与 `wasm-tools validate` 一致，入口两臂汇合、无 `else` 合并、两写与链式汇合实参得上界 4/4/6/4、扣费 4/4/6/4，i64 两臂汇合与两写实参得上界 4/6、扣费 4/6，异值汇合、读取后写入与 i64 异值三个对照实际扣费 4/4/4 并保持 `loop-cycle`；`schema_check.py` 86 项、2 个严格结尾负例、0 项未执行。`gc_profile_test.py` 包含 limits flags 的单字节语义（定义内存与导入表/导入内存的填充编码 `80 00` 由准入按 `LF-E002` 退出 3、五条分析命令按 `LF-E002` 退出 2）、节序与重复节（八条分析命令对乱序或重复的类型/导入/函数/表/内存/全局/导出/start/元素/数据计数/代码/数据节均以 `LF-E001` 退出 2）、DataCount 与数据节条目数一致（六条分析命令对不一致、数据节缺失、空载荷与尾随字节退出 2，三种合法形态退出 0）、导入节与内存节结构（六条命令对非法 UTF-8 名称、非法 import kind、缺失 max 的 shared 内存与保留 limits flags 退出 2，tag 导入按 `LF-E002` 拒绝，三种合法形态退出 0）、其余节载荷（表、全局、导出、start、元素与函数节的非法载荷由五条分析命令退出 2，函数体未知指令由清单、计划与类型检查拒绝）、tag 节与 tag 导出（id 13 与导出 kind 4 的模块在六条命令上按 `LF-E002` 退出 2）、未知类型字节与块类型（导入表、表、元素段、`select` 与块类型的未知字节由六条命令按 `LF-E001` 退出 2，GC 块类型准入按 `LF-E002` 拒绝、分析接受）、表与内存总数（两张导入表、导入表加定义表、两张导入内存与导入内存加定义内存由 `gc-admit` 按 `LF-E002` 拒绝，单张导入表加单张导入内存接受）、控制帧配对（未闭合块、多余 `end` 与 `else` 位于块外由准入与五条分析命令按 `LF-E001` 拒绝，配对的 `if`/`else` 结构接受）、分支标签界内（`br`/`br_if`/`br_table`/`br_on_null`/`br_on_non_null` 的越界标签由准入与五条分析命令按 `LF-E001` 拒绝，界内标签接受）、块类型 s33 索引（padded `81 00` 与 canonical `C0 00` 在六条命令接受，负数、超长与 2^31 溢出的多字节形式在准入与五条分析命令按 `LF-E001` 拒绝）、limits 最小值/最大值顺序（定义与导入的表/内存 min>max 由类型检查报 `table-limit-min-greater-than-max` 或 `memory-limit-min-greater-than-max`、退出 3，独立复查 `verified`，准入、结构图、清单与计划仍退出 0；min=max 与未声明 max 的类型检查 `valid`）、limits 完整 u32 取值（表 min 与 max 到 `0xFFFFFFFF` 的合法模块在六条命令接受、类型检查 `valid`，min 0xFFFFFFFF>max 1 按无符号比较报 `table-limit-min-greater-than-max`）、内存页上限（定义与导入内存的 min 或 max 超过 65536 页由类型检查报 `memory-limit-too-large`、退出 3，独立复查 `verified`，准入、结构图、清单与计划仍退出 0；65536 页与 min=max=65536 的类型检查 `valid`，65537 页的表仍 `valid`，max 为 0xFFFFFFFF 时按无符号语义仍超上限）、Profile 摘要重算、GC 成本模型的 31 条规则/来源/摘要重算/确定性、独立成本检查的第二份规则表/规范摘要一致/已发布模型核对/规则与摘要篡改拒绝/未知 schema、GC 计量计划的静态/立即数/运行期站点/摘要重算/确定性、独立计划检查的验证/摘要绑定/确定性/已发布计划绑定（摘要漂移、模块漂移、畸形 JSON、缺参）、独立清单检查的 36 条指令/41 个立即数验证/摘要绑定/核心模块/确定性/畸形输入/已发布清单绑定（摘要漂移、模块漂移、畸形 JSON、缺参）、独立结构图检查的 22 个类型/8 个字段/首个 GC 偏移/摘要绑定/核心模块/确定性/畸形输入/已发布结构图绑定（摘要漂移、模块漂移、畸形 JSON、缺参）、类型完整性检查的二十条规则/摘要重算/确定性/三十四种拒绝诊断/具体类型引用不越过所属 rec group 的末端（含普通类型、rec group 成员、自引用与互递归引用）/间接调用表操作数（表索引界内与表元素类型为 `(ref null func)` 的子类型，含导入表与具体 func 类型表）/定义表的默认值与 `0x40` 初始化表达式（非空元素类型无初始化报 `non-defaultable-table`，导入表不受限）/活动元素段目标表与声明类型（表索引界内且段类型 <: 表元素类型，索引式非空 `(ref func)`、表达式段可空、被动段跳过）/字段可变性与协变/结构体字段前缀扩展（追加字段合法，删去或改写前缀字段被拒）/函数参数逆变与结果协变/GC 与 Core 指令类型操作数（含 `call`/`return_call` 与 `ref.func` 的函数索引界内/导出、元素段、全局与表初始化表达式声明、索引式元素段函数索引列表界内，`call_ref`/`return_call_ref` 的类型索引界内，全局与表初始化的 `ref.func` 同时声明、start 不声明；`global.get`/`global.set` 的全局索引界内、`global.set` 目标全局可变、需内存指令与活动数据段的内存索引界内、`memory.init`/`data.drop` 的数据段索引界内、`local.get`/`local.set`/`local.tee` 的局部索引界内（含参数与多组声明局部）、导出项目标索引界内（函数、表、内存与全局，含导入表计入表索引空间）、导出名合法 UTF-8 且节内唯一（重复名报 `duplicate-export-name`）、函数节与代码节函数体数一致（解码阶段 `LF-E001`）、start 入口的函数索引/`[] -> []` 签名与常量表达式 `global.get` 的可见性/不可变性与结果类型兼容；`table.get`/`set`/`grow`/`size`/`fill`/`init`/`copy` 与 `elem.drop` 的表/元素段索引和元素类型兼容）/默认存储/字段访问的 packed 模式与可变性/`array.copy` 目标元素可变性/`array.copy` 源元素到目标元素的子类型（含声明 supertype、抽象堆类型方向、空值方向与 rec group 对齐的结构等价，已访问对按成对索引精确比较）/`array.new_data` 与 `array.new_elem` 的段索引界内、存储种类与元素段声明类型/`br_on_cast` 与 `br_on_cast_fail` 的 `castflags,labelidx,heaptype,heaptype` 解码（含抽象与具体堆类型操作数、非法 `castflags` fail-closed）与目标引用类型必须可赋给源引用类型的兼容性（含空值方向、声明 supertype 链与结构等价）/模块形状类型引用（导入、函数节、表、全局初始化、元素段与函数局部）/互递归与 forward supertype 解析、类型检查的独立复查/摘要重算/确定性/畸形输入/已发布报告绑定（摘要篡改、计数篡改、模块漂移、未知 schema、缺参）、Core 模块、GC 指令、未知子操作码、7 种类型形式、5 处堆类型位置（函数体、全局初始化、表、元素类型、元素表达式）、类型节结构图（rec group、subtype、字段、摘要重算与确定性）、GC 指令清单（子操作码、立即数、绝对偏移、`struct.get` 双立即数、GC 块类型跳过、分支标签界内、`else`/`end` 配对与摘要重算/确定性）、真实 MoonBit wasm-gc 模块、标准输入、SIMD 拒绝与畸形输入、GC 插桩的单站点/四站点夹具与固定摘要、擦除逐字节等价、第二实现站点与规则绑定、篡改片段金额/布局导出/报告字段/报告摘要的拒绝、零站点/非规范编码/保留导出名/Profile 外指令或堆类型的 fail-closed、18 个插桩/擦除模块的外部差分；`gc_phase_c44_test.py` 104/104 项通过，5 个夹具的 10 个模块与 `wasm-tools validate` 一致；`gc_phase_c45_test.py` 112/112 项通过，5 个夹具的原模块与插桩模块共 10 个模块与 `wasm-tools validate` 一致，i64 与 i32 循环体实参、调用后写入与两次前缀写入得上界 8/8/8/12、扣费 8/8/8/12，读取前分支的对照保持 `loop-cycle` 并扣费 8；`gc_phase_c46_test.py` 125/125 项通过，6 个夹具的原模块与插桩模块共 12 个模块与 `wasm-tools validate` 一致，i64/i32 `if`/`else` 同值汇合与无 `else` 同值合并得上界 8/8、扣费 8/8，汇合后写入得上界 12、扣费 12，异值汇合与无 `else` 异值两个对照实际扣费 8/12 并保持 `loop-cycle`；`gc_phase_c47_test.py` 129/129 项通过，6 个夹具的原模块与插桩模块共 12 个模块与 `wasm-tools validate` 一致，两层、三层、嵌套无 `else` 与外层无 `else` 的 i64 汇合以及 i32 嵌套汇合得上界 8、扣费 8，嵌套异值汇合保持 `loop-cycle` 并扣费 8；`gc_phase_c48_test.py` 168/168 项通过，9 个夹具的原模块与插桩模块共 18 个模块与 `wasm-tools validate` 一致，i64 加法、i32 扩展、`local.tee`、不可变 i64 全局四类纯表达式函数体得上界 4、扣费 4，经扩展的比较得上界 2、扣费 2，未写局部、表达式前指令、函数体内直接调用（被调结果未知）与可变全局四个对照保持 `loop-cycle` 并分别扣费 2/4/2/4；`gc_phase_c49_test.py` 108/108 项通过，5 个夹具的原模块与插桩模块共 10 个模块与 `wasm-tools validate` 一致，常量加已知被调结果、两个已知被调结果相加、两级链三类得上界 4、扣费 4（可达函数体 4/4/5、调用边 3/4/4），被调结果未知与 dead-prefix 被调两个对照保持 `loop-cycle` 并扣费 4/4；`gc_phase_c50_test.py` 121/121 项通过，6 个夹具的原模块与插桩模块共 12 个模块与 `wasm-tools validate` 一致，已知被调结果作为 i64 递减初值、i64 递增上界、上界加常量三类得上界 4/6/6、扣费 4/6/6（可达函数体 2/2/2、调用边 1/1/1），被调结果未知、零值上界与经 `i32.wrap_i64` 消费的 i32 循环三个对照保持 `loop-cycle` 并扣费 2/2/4；`gc_phase_c51_test.py` 172/172 项通过，9 个夹具的原模块与插桩模块共 18 个模块与 `wasm-tools validate` 一致，未写可变 i32 全局作为直接调用实参、i32 递减初值、i32 递增上界、i32 表达式操作数以及可变 i64 初值/上界六类得上界 8/6/6/8/6/6、扣费 8/6/6/8/6/6，被函数体写入、被全局导出与零值直接槽三个对照保持 `loop-cycle` 并扣费 6/6/4；`gc_phase_c52_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，同值 i32 写入实参、i32 递减初值、i32 递增上界与 i64 递减初值四类得上界 8/6/6/6、扣费 8/6/6/6，异值写入、非常量写入与导出同值写入三个对照保持 `loop-cycle` 并扣费 4/6/6；`gc_phase_c53_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，常量折叠求和写入实参、折叠乘积递减初值、折叠减法递增上界与折叠 i64 乘积递减初值四类得上界 8/6/6/6、扣费 8/6/6/6，折叠异值、局部来源与导出同值三个对照保持 `loop-cycle` 并扣费 4/6/6；`gc_phase_c54_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，同段局部写入实参、局部参与算术、tee 写入递增上界与 i64 乘积递减初值四类得上界 8/6/6/6、扣费 8/6/6/6，异值折叠、跨控制流与导出同段同值三个对照保持 `loop-cycle` 并扣费 4/6/6；`gc_phase_c55_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，入口写入跨块实参、入口算术、tee 写入递增上界与 i64 乘积递减初值四类得上界 8/6/6/6、扣费 8/6/6/6，异值入口写入、块内写入与导出入口同值三个对照保持 `loop-cycle` 并扣费 4/6/6；`gc_phase_c56_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，重复入口写入实参、重复入口算术、重复 tee 写入递增上界与 i64 重复入口写入四类得上界 8/6/6/6、扣费 8/6/6/6，异值写入、块内写入与导出重复同值三个对照保持 `loop-cycle` 并扣费 4/6/6；`gc_phase_c57_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，不可变来源实参、不可变来源算术、不可变来源递增上界与 i64 不可变来源四类得上界 8/6/6/6、扣费 8/6/6/6，可变来源、异值不可变来源与导出目标三个对照保持 `loop-cycle` 并扣费 6/4/6；`gc_phase_c58_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，未写可变来源实参、同值写入来源、同值可变循环与 i64 可变来源四类得上界 8/8/8/6、扣费 8/8/8/6，异值写入来源、导出来源与异初值循环三个对照保持 `loop-cycle` 并扣费 4/6/4；`gc_phase_c59_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，return 后不可达写入、块内 br 后不可达写入、then 臂 return 后不可达写入与 i64 不可达写入四类得上界 8/8/8/6、扣费 8/8/8/6，br_if 之后、假 if 之后与 else 臂三个可达写入对照保持 `loop-cycle` 并扣费 8/8/8；`gc_phase_c60_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，假条件 then 臂、真条件 else 臂、嵌套假内臂与 i64 假条件写入四类得上界 8/8/8/6、扣费 8/8/8/6，真条件 then 臂、假条件 else 臂与未知条件两臂三个可达写入对照保持 `loop-cycle` 并扣费 8/8/8；`gc_phase_c61_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，非 0 条件 `br_if`、外层块目标、非 1 条件与 i64 非 0 条件四类得上界 8/8/8/6、扣费 8/8/8/6，0 条件 i32、未知条件 i32 与 0 条件 i64 三个可达写入对照保持 `loop-cycle` 并扣费 8/8/6；`gc_phase_c62_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，假比较 then 臂、真比较 else 臂、假 `eqz` then 臂与真算术 `br_if` 四类得上界 8/8/8/8、扣费 8/8/8/8，未知局部条件、折叠值超出 0..2^31-1 的减法条件与真比较 then 臂三个可达写入对照保持 `loop-cycle` 并扣费 8/8/8；`gc_phase_c63_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，真 i64 比较 else 臂、假 i64 比较 then 臂、真 `i64.eqz` else 臂与扩展比较 else 臂四类得上界 8/8/8/8、扣费 8/8/8/8，i64 下溢、负 i64 常量与真比较 then 臂三个可达写入对照保持 `loop-cycle` 并扣费 8/8/8；`gc_phase_c64_test.py` 138/138 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，不可变假开关 then 臂、不可变真开关 else 臂、不可变真开关 `br_if` 与不可变 i64 零 `eqz` else 臂四类得上界 8/8/8/8、扣费 8/8/8/8，可变零开关、负不可变开关与真开关 then 臂三个可达写入对照保持 `loop-cycle` 并扣费 8/8/8；`gc_phase_c65_test.py` 134/134 项通过，7 个夹具的原模块与插桩模块共 14 个模块与 `wasm-tools validate` 一致，未调用写入者单写入、双写入与分支写入三类得上界 8/8/8、扣费 8/8/8，导出写入者、`start` 写入者、直接调用写入者与表元素段闸门四个对照保持 `control-flow`/`loop-cycle` 并扣费 8/6/6/8；`gc_phase_c66_test.py` 108/108 项通过，5 个夹具的原模块与插桩模块共 10 个模块与 `wasm-tools validate` 一致，未导出表在有/无元素段与分支写入三类得上界 8/8/8、扣费 8/8/8，导出表与 `table.get` 两个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c67_test.py` 108/108 项通过，5 个夹具的原模块与插桩模块共 10 个模块与 `wasm-tools validate` 一致，导出空表、空表 `table.get` 与私有空表三类得上界 8/8/8、扣费 8/8/8，导出元素段表与元素段表 `table.get` 两个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c68_test.py` 108/108 项通过，5 个夹具的原模块与插桩模块共 10 个模块与 `wasm-tools validate` 一致，导出表索引目标、表达式段目标与被动段目标三类得上界 8/8/8、扣费 8/8/8，导出表写入目标与私有表 `table.get` 两个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c69_test.py` 108/108 项通过，5 个夹具的原模块与插桩模块共 10 个模块与 `wasm-tools validate` 一致，私有表索引目标、表达式段目标与被动段目标三类得上界 8/8/8、扣费 8/8/8，私有表写入目标与私有表解析失败两个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c70_test.py` 108/108 项通过，5 个夹具的原模块与插桩模块共 10 个模块与 `wasm-tools validate` 一致，全局 `ref.func` 目标、空引用全局与 `table.get` 根三类得上界 8/8/8、扣费 8/8/8，全局写入目标与 `table.get` 根写入目标两个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c71_test.py` 91/91 项通过，4 个夹具的原模块与插桩模块共 8 个模块与 `wasm-tools validate` 一致，字面索引命中目标向量与越界取默认标签两类得上界 6/6、扣费 6/6，未知选择子与负字面选择子两个对照保持 `control-flow`/`loop-cycle` 并扣费 6/6；`gc_phase_c72_test.py` 121/121 项通过，6 个夹具的原模块与插桩模块共 12 个模块与 `wasm-tools validate` 一致，无写入可变全局与入口常量局部两类得上界 8/8、扣费 8/8，写入与导出可变全局、二次写入与非字面局部四个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c73_test.py` 194/194 项通过，11 个夹具的原模块与插桩模块共 22 个模块与 `wasm-tools validate` 一致，常量表达式零、`local.tee` 零、i64 比较零、i64 加法经 `i64.eqz`、不可变全局叶子五类得上界 8/8、扣费 8/8，非零、负值、参数叶子、其他入口局部叶子、二次写入与已写可变全局叶子六个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c74_test.py` 159/159 项通过（C75 把无入口写的两臂同值夹具、C76 把不可达异值写夹具更新为有界），8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，条件 `if` 后的同值二写、两次同值入口写、汇合两臂同值写、无入口写的两臂同值、循环体同值写与不可达异值写六类得上界 8/8、扣费 8/8，异值二写与参数窗口两个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c75_test.py` 159/159 项通过（C76 把缺 `else` 与两臂异值夹具更新为有界），8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，首个 `if`/`else` 同值汇合、其后同值写、循环体同值写、i64 汇合、已知真条件缺 `else` 与已知真条件两臂异值六类得上界 8/8、扣费 8/8，臂内嵌套控制与汇合前读取两个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c76_test.py` 151/151 项通过，8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，不可达异值写、已知真条件缺 `else`、已知真条件两臂异值与已知假条件两臂异值四类得上界 8/8、扣费 8/8，未知条件缺 `else`、未知条件两臂异值、汇合前读取与循环后可达异值写四个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c77_test.py` 151/151 项通过，8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，入口单写、入口两次同值写、`i32.eqz` 已知真与 i64 入口局部四类得上界 8/8、扣费 8/8，执行臂异值、入口异值写、目标未写读取与参数条件异值臂四个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c78_test.py` 151/151 项通过，8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，入口拷贝、入口算术、两跳拷贝链与 `i32.eqz` 拷贝条件四类得上界 8/8、扣费 8/8，参数局部拷贝、入口异值、裁剪臂后可达异值写与已写全局窗口四个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c79_test.py` 155/155 项通过，8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，零初值首条件、零初值后续条件、i64 零初值首条件、零初值拷贝与 i64 零初值后续条件五类得上界 8/8、扣费 8/8，参数首条件、参数拷贝与后续写入三个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c80_test.py` 151/151 项通过，8 个夹具的原模块与插桩模块共 16 个模块与 `wasm-tools validate` 一致，零写后读、死臂零写、i64 零写与两次同值零写四类得上界 8/8、扣费 8/8，写 1、零写与写 1 冲突、未知窗口与参数零写四个对照保持 `control-flow`/`loop-cycle` 并扣费 8/8；`gc_phase_c81_test.py` 151/151 项通过，8 个夹具的 16 个模块与 `wasm-tools validate` 一致；`gc_phase_c82_test.py` 190/190 项通过，10 个夹具的 20 个模块与 `wasm-tools validate` 一致；`gc_phase_c83_test.py` 163/163 项通过，8 个夹具的 16 个模块与 `wasm-tools validate` 一致；`gc_phase_c84_test.py` 138/138 项通过（C85 起 `i32-wrap-ascend-init` 由对照转为有界），7 个夹具的 14 个模块与 `wasm-tools validate` 一致；`gc_phase_c85_test.py` 159/159 项通过，8 个夹具的 16 个模块与 `wasm-tools validate` 一致；`script/schema_check.py` 在设置 `LIWENFUEL_WASM5` 时验证 86 项、2 个严格结尾负例、0 项未执行。

`script/gc_vector_test.py` 读取 `docs/vectors/gc/vector-pack-v1.json` 的 47 个案例，逐案例复放准入、结构图、类型检查、类型复查、清单、计划与四项独立检查，核对固定的状态、计数和摘要，当前 3605/3605 项检查通过。

`script/gc_type_diff_test.py` 构造 324 个类型/代码模块并与 `wasm-tools validate` 差分：我们的 145 个 `invalid` 与 59 个解析拒绝全部被外部拒绝，112 个双方接受（其中 21 个乱序或重复节模块、6 个 DataCount 不一致模块、3 个非法导入名称或 kind 模块、2 个非法 limits 模块、3 个填充 limits flags 模块与 8 个表/全局/导出/start/元素/函数节非法载荷模块计入解析拒绝，2 个带数据计数的合法模块、3 个 DataCount 合法形态、2 个含合法导入的模块与 1 个 shared 内存模块双方接受，另有 4 个内存页上限非法模块、3 个页上限合法模块、3 个 ref.func 声明来源合法模块、1 个 start 不声明模块、3 个大于 `2^31−1` 的合法 limits 模块、1 个无符号 min>max 非法模块与 1 个 max 为 0xFFFFFFFF 的内存页上限非法模块；8 个按未支持特性拒绝的模块中 6 个外部拒绝、table64 与 import groups 2 个外部接受），其中字段可变性、字段协变、结构体字段前缀扩展（追加字段、删去字段、改写前缀字段）、函数参数逆变与结果协变、字段访问的 packed 模式与可变性、`array.copy` 目标元素可变性与源/目标元素子类型（含声明 supertype、抽象堆类型方向、空值方向与结构等价）、`array.new_data`/`array.new_elem` 的段索引界内、存储种类与元素段声明类型、GC 与 Core 指令类型操作数（含 `call_ref`/`return_call_ref` 与 `ref.func` 的界内/导出、元素段、全局与表初始化表达式声明（start 不声明）、`table.get`/`set`/`grow`/`size`/`fill`/`init`/`copy` 与 `elem.drop` 的索引及元素类型兼容、`call`/`return_call` 的函数索引界内、`global.get`/`global.set` 的全局索引界内、`global.set` 目标全局可变、需内存指令与活动数据段的内存索引界内、`memory.init`/`data.drop` 的数据段索引界内、`local.get`/`local.set`/`local.tee` 的局部索引界内、导出项目标索引界内（函数、表、内存与全局，含导入表）、导出名合法 UTF-8 且唯一、函数节与代码节函数体数一致（解码阶段 `LF-E001`）、start 入口的函数索引与 `[] -> []` 签名）、索引式元素段函数索引列表界内与越界、常量表达式 `global.get` 的可见性、可变性与结果类型兼容、`br_on_cast` 的两种 `castflags` 形状、源/目标引用类型兼容（含 rec group 长度/成员位置、final 与 supertype 列表的结构等价）、分支标签界内与 `else`/`end` 配对、具体类型引用不越过所属 rec group（普通类型、组内成员与组后类型、自引用与互递归）、间接调用表索引与表元素类型（含缺失表、外部引用表、越界索引、具体 func 类型表与 `return_call_indirect`）、定义表默认值与 `0x40 0x00` 初始化编码（含非空表无初始化、带初始化、非法保留字节）、活动元素段目标表与声明类型（索引式/表达式/显式 reftype 段、越界表索引、被动段跳过、非空表）及模块形状类型引用（含导入与定义表/内存 limits 的 min>max，4 个模块）的结论与外部一致；可解析模块的 `gc-check-type` 全部 `verified`，当前 1688/1688 项检查通过。缺少 `WASM_TOOLS` 时脚本退出 77，由 Gate 记为未执行。向量只记录关闭 Profile 的 fail-closed 行为，不表示 GC 支持；摘要漂移即退出 1。完整 Gate 的 4e 阶段运行该脚本并写入 `docs/evidence/gc_vector_test.txt`。

`examples/moonbit_gc/` 提供一个真实 MoonBit `wasm-gc` 模块：`Point` struct、数组运算和可执行入口。固定产物 `probe.wasm`（4053 字节，SHA-256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`）被集成脚本读取，实测 `gc-admit` 在偏移 11 拒绝 `GC (array type)`，`gc-type-graph` 解析 22 个类型，`gc-type-graph` 与 `gc-check-graph` 独立复核 22 个类型、8 个字段与首个 GC 偏移 11，`gc-inventory` 扫描 17 个函数体、36 条 GC 指令，`gc-check-inventory` 独立复核 36 条指令与 41 个立即数，`gc-metering-plan` 得到 31 个静态、1 个立即数、4 个运行期站点与 41 的静态预扣合计，状态 `planned-incomplete`；`gc-type-check` 对同一模块给出 `valid`，22 个类型、0 条 supertype 边、13 个具体引用、43 个指令类型操作数（35 条 GC 指令与 8 条 Core 指令）、28 个模块形状类型引用（18 个函数类型索引，含 17 个函数节条目与 1 个导入函数；8 个局部具体类型；1 个全局类型堆类型与 1 个全局初始化 `typeidx`），检查摘要 `54662008…11cc1`；`gc-check-type` 的独立复查为 `verified`，second 摘要 `2c79ec16…78809`。`sh examples/moonbit_gc/run.sh` 从源码重新构建并复核同一组结论。

`script/gc_real_corpus_test.py` 把同一份真实产物送进 `gc-restricted-2` 的完整计量链：`gc-admit` 返回 `accepted-decode`，`gc-cost-sites` 解析 17 个函数体、36 条 GC 指令，其中 32 个静态站点与 4 个运行期长度站点，状态为 `cost-unresolved`；`gc-instrument` 产生 `instrumented-dynamic` 制品（36 个 GC 站点与 129 个 Core 分段计费点，Core 静态成本和 950），`gc-check-instrument` 以 36/36 与 129/129 复核并逐字节擦除回原模块；`gc-run` 在 V8 上执行原模块与插桩模块，两者都打印 `5`、`6`，插桩侧扣费 595、余额 99999405，无静态上界。组件夹具由 `component-inspect` 读出 1 个 Core 模块、1 个实例、1 个 `lift` 与 `add3` 导出，`component-check` 与自身比较为 `identical`。该脚本共 20 项断言，随 Gate 写入 `docs/evidence/gc_real_corpus_test.txt`。

完整 Gate 的 4e 阶段运行 `gc_profile_test`、`gc_phase_c_test`、`gc_phase_c2_test`、`gc_phase_c3_test`、`gc_phase_c4_test`、`gc_phase_c5_test`、`gc_phase_c6_test`、`gc_phase_c7_test`、`gc_phase_c8_test`、`gc_phase_c9_test`、`gc_phase_c10_test`、`gc_phase_c11_test`、`gc_phase_c12_test`、`gc_phase_c13_test`、`gc_phase_c14_test`、`gc_phase_c15_test`、`gc_phase_c16_test`、`gc_phase_c17_test`、`gc_phase_c18_test`、`gc_phase_c19_test`、`gc_phase_c20_test`、`gc_phase_c21_test`、`gc_phase_c22_test`、`gc_phase_c23_test` 与 `gc_phase_c24_test`，结果写入 `docs/evidence/` 下的同名 `.txt`，失败即阻断；各阶段的 `*_baseline_test.py` 在冻结检查中复算源码、CLI、身份与工具版本身份。

## 16 边界

`gc-restricted-0` 只建立准入层、类型节结构图及其独立重建检查与已发布结构图的绑定核对、类型引用、supertype 形状与模块形状类型检查及其独立复查与已发布报告的绑定核对、GC 指令清单及其独立重建检查与已发布清单的绑定核对、评估中的成本规则、静态计量计划、该计划的独立重建检查与已发布计划的绑定核对。`gc-restricted-1` 在准入层之上增加四条转换指令的特性级接受，并为其发布独立的分析清单、`gc-cost-v1` 成本规则、静态计量计划、S-EAGER 静态预扣插桩与追加布局；第二实现的清单检查、计划检查与插桩检查同样绑定该 Profile，C4 的 `gc-run` 在其上增加 V8/wasm5 运行期差分与直线型静态上界，C5 进一步为无环直接调用图发布加权可达成本上界，C6 为无环结构化分支发布逐函数体最大分支路径成本的分支上界（`branch-upper-bound`），C7 进一步为规范递减计数器循环发布按迭代次数加权的 `bounded-loop` 上界；C8 把循环族扩展到 i64 计数器与 i32/i64 常量上界递增循环；C9 为可枚举 funcref 表的静态目标集发布 `reachable-call-upper-bound`；C10 支持非单位常量步长，并把循环内直接调用按迭代次数加权计入调用边；C11 把直接 `return_call` 与可枚举 `return_call_indirect` 加入调用图，并允许目标可枚举的 `call_indirect` 位于规范循环内按迭代次数加权；C12 允许导出函数自身体内未写入的 i32 参数在该次 `--arg` 调用下充当规范 i32 递减初值或递增上界；C13 把直接调用点的常量或调用方已知 i32 参数传播给恰有一个 i32 参数且不可被导出、元素段或常量 `ref.func` 间接进入的被调函数体；C14 允许入口直线段中赋值一次的 i32 局部（来源为常量、已知参数或已知局部）充当规范递减初值或递增上界，参数被写入、局部多次写入或赋值位于控制流之后时不声明上界；C15 允许同一已知局部作为直接调用实参，全部可达调用点仍须同值；C16 把同一套已知值规则扩展到 `local.tee`：入口直线段单次 tee 写入的已知局部可充当循环初值/上界或调用实参，tee 表达式本身也可直接作为调用实参，链式 tee 逐层透传；C17 允许全部可达直接调用点给出多个已知值，仅当被调函数体不含调用指令时逐个值计算函数体最大成本并取最大者，按调用次数加权为保守上界，未知实参、含调用的被调函数或任一值不满足规范循环时不声明上界。无法识别的回边、循环内 `return_call_indirect`、不可枚举的循环内间接调用、函数引用调用或调用环的模块仍不声明上界。默认 Profile 的输出保持不变。尚未实现：栈上的运行期类型检查（`stack-type-validity`）、段索引规则之外的数据/元素段条目内容与数组元素具体类型等价、成本规则的实验校准与启用、调用结果、块参数与比较运算作为实参来源，以及可变或导入的全局、不整除或零步长、多个回边的带回边循环、`call_ref`/`return_call_ref` 的运行期目标、循环内 `return_call_indirect`、可枚举表之外的间接调用或调用环的函数的运行期上界、真实 MoonBit wasm-gc 产物的插桩与运行期覆盖（`probe.wasm` 含 `struct`/`array` 构造，按 `LF-E002` 拒绝；C4–C12 的差分只覆盖四指令 Profile 内的转换指令夹具，真实产物覆盖仍被 Profile 边界阻断）。`gc-segment-use` 只核对 DataCount 与元素段声明的索引上界，以及数组元素的数值/向量或引用存储分类。成本规则与计划全部不可签发收据；结构图、指令清单、成本规则与计量计划是后续插桩和验证的输入，不是支持声明。上述任一层落地前，`gc-restricted-0` 保持 `defined-unsupported`，任何晋升都需要新的封闭清单、正负向量与新的成本身份。公开向量包只固定当前关闭 Profile 的拒绝、分析与检查结果，晋升时必须新增案例而不是改写旧向量。`identity-manifest-v1` 同时发布 `gc-restricted-0/1/2`、`gc-cost-v0/1/2` 与两代计量布局的摘要，见 `docs/IDENTITY-MANIFEST.md`；`gc-restricted-1` 与 `gc-cost-v1` 的摘要由 `script/gc_phase_c2_test.py`、`script/gc_phase_c2_baseline_test.py` 与 `docs/evidence/gc_phase_c2_baseline.txt` 固定；`gc-metering-layout-v1`、`gc-instrument-v1` 与 `gc-instrument-check-v1` 的摘要由 `script/gc_phase_c3_test.py`、`script/gc_phase_c3_baseline_test.py` 与 `docs/evidence/gc_phase_c3_baseline.txt` 固定；`gc-run-report-v2` 的直线与调用图形状身份由 `script/gc_phase_c5_test.py`、`script/gc_phase_c5_baseline_test.py` 与 `docs/evidence/gc_phase_c5_baseline.txt` 固定，分支形状身份由 `script/gc_phase_c6_test.py`、`script/gc_phase_c6_baseline_test.py` 与 `docs/evidence/gc_phase_c6_baseline.txt` 固定，循环族身份由 `script/gc_phase_c7_test.py`、`script/gc_phase_c7_baseline_test.py` 与 `docs/evidence/gc_phase_c7_baseline.txt`，`script/gc_phase_c8_test.py`、`script/gc_phase_c8_baseline_test.py` 与 `docs/evidence/gc_phase_c8_baseline.txt`，`script/gc_phase_c9_test.py`、`script/gc_phase_c9_baseline_test.py` 与 `docs/evidence/gc_phase_c9_baseline.txt`，以及 `script/gc_phase_c10_test.py`、`script/gc_phase_c10_baseline_test.py` 与 `docs/evidence/gc_phase_c10_baseline.txt` 固定，尾调用与循环内可枚举间接调用身份由 `script/gc_phase_c11_test.py`、`script/gc_phase_c11_baseline_test.py` 与 `docs/evidence/gc_phase_c11_baseline.txt` 固定，参数上界循环身份由 `script/gc_phase_c12_test.py`、`script/gc_phase_c12_baseline_test.py` 与 `docs/evidence/gc_phase_c12_baseline.txt` 固定，被调函数参数传播身份由 `script/gc_phase_c13_test.py`、`script/gc_phase_c13_baseline_test.py` 与 `docs/evidence/gc_phase_c13_baseline.txt` 固定，已知局部循环上界身份由 `script/gc_phase_c14_test.py`、`script/gc_phase_c14_baseline_test.py` 与 `docs/evidence/gc_phase_c14_baseline.txt` 固定，已知局部实参身份由 `script/gc_phase_c15_test.py`、`script/gc_phase_c15_baseline_test.py` 与 `docs/evidence/gc_phase_c15_baseline.txt` 固定，`local.tee` 已知局部与 tee 实参身份由 `script/gc_phase_c16_test.py`、`script/gc_phase_c16_baseline_test.py` 与 `docs/evidence/gc_phase_c16_baseline.txt` 固定，多值叶函数调用点身份由 `script/gc_phase_c17_test.py`、`script/gc_phase_c17_baseline_test.py` 与 `docs/evidence/gc_phase_c17_baseline.txt` 固定，非叶多值传播身份由 `script/gc_phase_c18_test.py`、`script/gc_phase_c18_baseline_test.py` 与 `docs/evidence/gc_phase_c18_baseline.txt` 固定，双参数元组身份由 `script/gc_phase_c19_test.py`、`script/gc_phase_c19_baseline_test.py` 与 `docs/evidence/gc_phase_c19_baseline.txt` 固定，栈窗口实参身份由 `script/gc_phase_c20_test.py`、`script/gc_phase_c20_baseline_test.py` 与 `docs/evidence/gc_phase_c20_baseline.txt` 固定，i32 二元算术窗口身份由 `script/gc_phase_c21_test.py`、`script/gc_phase_c21_baseline_test.py` 与 `docs/evidence/gc_phase_c21_baseline.txt` 固定，已知全局常量实参身份由 `script/gc_phase_c22_test.py`、`script/gc_phase_c22_baseline_test.py` 与 `docs/evidence/gc_phase_c22_baseline.txt` 固定，已知全局循环初值/上界身份由 `script/gc_phase_c23_test.py`、`script/gc_phase_c23_baseline_test.py` 与 `docs/evidence/gc_phase_c23_baseline.txt` 固定，循环初值/上界表达式窗口身份由 `script/gc_phase_c24_test.py`、`script/gc_phase_c24_baseline_test.py` 与 `docs/evidence/gc_phase_c24_baseline.txt` 固定；`gc-run-report-v1` 保留为 C4 历史格式。

## 0.4.0 业务级 Wasm-GC 覆盖（M3.1）

2026-12-11 起，`gc-restricted-2` 的解码范围补到真实 MoonBit 产物的常用形状：

- 函数签名、局部声明与 `select` 结果中的抽象 GC 引用类型（`anyref`、`eqref`、`i31ref`、`structref`、`arrayref`、`none`、`noextern`、`nofunc`）不再在类型节扫描阶段被拒。
- 表节与元素段接受 GC 引用类型与 GC 常量表达式；默认 `decode_module` 仍以 `LF-E002` 拒绝同一模块。
- 常量表达式中的 `0xFB` 只放行构造指令：`struct.new`、`struct.new_default`、`array.new`、`array.new_default`、`array.new_fixed`、`array.new_data`、`array.new_elem` 与 `ref.i31`；读取与转换指令保持 fail-closed。
- `gc-metering-layout-v2` 追加类型时的基址按类型索引空间计数（rec group 展开为组内 subtype 数），不再按类型节原始条目数计数。

覆盖夹具为 `examples/moonbit_gc/business/` 下 5 个程序（Map、enum 分派、闭包捕获、字符串索引、嵌套数组）与 `const_expr.wasm`。`script/gc_business_corpus_test.py` 对每个夹具执行默认 Profile 拒绝、`gc-admit`、`gc-cost-sites`、`gc-instrument`、`gc-check-instrument`、V8 `gc-run` 与擦除等价检查，共 102/102 项。夹具由 `examples/moonbit_gc/build_business.sh` 重新生成；`wasm-tools print | parse` 的规范化步骤是擦除逐字节等价的前提，非规范编码的 MoonBit 产物目前仍以 `module encoding is not canonical` fail-closed。

`receipt_ready` 评估：业务覆盖与常量表达式支持完成后，`gc-cost-v0` 与
`gc-cost-v1` 的静态规则仍保持 `receipt_ready=false`。规则数值是候选量级，尚未用
运行期观测校准；GC 指令的执行语义仍只由 `gc-run` 差分观测，不是可签发收据的
定义；`gc-receipt-v1` 记录一次执行，不消费静态规则。只有某条规则同时具备校准后
数值、已定义的执行语义和独立复核链路时，才逐条把该规则的 `receipt_ready` 置真；
不整体升级，也不把准入放宽或 V8 差分通过当作校准证据。
