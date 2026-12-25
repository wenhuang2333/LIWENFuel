///|
/// `gc-run`：`gc-restricted-1` 的运行期差分。
///
/// 先要求插桩模块通过 `gc-check-instrument` 的完整复核（站点、布局、
/// `gc-cost-v1` 绑定与逐字节擦除等价），再在请求的引擎上执行原模块与
/// 插桩模块，分别报告语义、燃料账本、Trap 分类与不可比较项。
///
/// - `--engine v8`：同实例 `set → call → get`，账本与 Trap 分类可比；
/// - `--engine wasm5`：进程级，只能比较语义；
/// - `--engine both`（默认）：两个运行时都执行。
///
/// 上界在直线型、无环调用图（含静态可枚举的 `call_indirect`、
/// `return_call_indirect` 目标与直接 `return_call`）、无环结构化分支与规范
/// 递减/递增循环上声明；循环支持非单位常量步长，规范 i32 循环的初值或递增
/// 上界还可以取自 `--arg` 提供的导出函数 i32 参数（0..2^31-1，函数体不写
/// 该参数），由直接调用点前实参窗口内可静态求值的整型元组传播给至少一个
/// 且全部为整型（i32 或 i64）参数、不可被导出、元素段或常量 `ref.func`
/// 间接进入的被调函数体（C37 起 i64 与混合 i32/i64 元组同样传播），或取自
/// 入口直线段中的已知 i32 局部（`local.set` 或 `local.tee`；C40 起同一
/// 局部可以在控制流之前多次写入，最后一个控制流之前的已知写入生效；C41
/// 起首个 void `if`/`else` 两臂为直线型且臂末同值写入时，汇合值也生效；C42
/// 起无 `else` 的 void `if` 在条件为假时保留汇合前的值，只有 then 臂写入该
/// 相同已知值才合并，且首个循环前连续的 void `if`/`else` 汇合可以链式生效），或
/// 直接取自 `global.get` 读取的已知 i32 全局常量；
/// 该位置也接受由 `i32.const`、已知 `local.get`、已知 `global.get`、全部
/// i32 二元运算与 i32 比较（`i32.eqz` 与 `i32.eq` 到 `i32.ge_u`；比较为真
/// 得 1，为假得 0，`i32.eqz` 对已知 0 得 1、对已知正数得 0）组成的纯 i32
/// 表达式窗口（不读计数器；C39 起可以写入非计数器局部：`local.set` 弹出
/// 写入值，`local.tee` 保留下方值并写入栈顶，写入的已知值在窗口内重建，
/// 后续同窗口的 `local.get` 优先读取窗口内写入值，结果须在 0..2^31-1）；
/// 写入循环计数器、局部类型不符或读取窗口内写入的未知值时窗口保持未知。
/// 此时上界只对这次调用成立。规范 i64 循环的初值或
/// 递增上界可取自 `i64.const` 常量、已知 i64 全局的 `global.get`，
/// 或由 `i64.const`、`i32.const`、已知 i64/i32 全局、入口直线段中的已知
/// i64/i32 局部（C40 起可多次写入，最后一个控制流之前的已知写入生效；
/// C41 起首个 void `if`/`else` 的两臂同值汇合也生效；C42 起无 `else` 的
/// void `if` 仅在其 then 臂写入汇合前相同已知值时合并，链式汇合同样生效）、
/// 已知 i32/i64 参数（i32 取 0..2^31-1、i64 取
/// 0..2^63-1；`--arg` 或调用点传播，函数体不写）与 `i64.add` 到
/// `i64.rotr` 的 i64 二元运算组成的纯 i64 表达式窗口，并接受 i64 比较
/// （`i64.eqz` 与 `i64.eq` 到 `i64.ge_u`）、i32 比较（`i32.eqz` 与
/// `i32.eq` 到 `i32.ge_u`）、`i64.extend_i32_s`/`i64.extend_i32_u` 与
/// `i64.extend8_s`/`i64.extend16_s`/`i64.extend32_s`（低 8/16/32 位符号
/// 扩展，结果须在 0..2^63-1）：i32 叶子可先经 `i32.add` 到
/// `i32.rotr` 的 i32 二元运算（32 位环绕，只保留 0..2^31-1），再经 i32
/// 比较或扩展；i32 叶子、i32 运算与两种比较结果都以 i32 入栈，须经扩展
/// 回到 i64；i64 与 i32 比较为真都得 1、为假都得 0，`i64.eqz` 与
/// `i32.eqz` 对已知 0 得 1、对已知正数得 0，i32 叶子与运算结果须在
/// 0..2^31-1。C39 起 i32 与 i64 窗口可以包含对非计数器局部的
/// `local.set`/`local.tee`：写入的已知值在窗口内按局部类型重建，写入
/// 循环计数器、局部类型不符或读取窗口内写入的未知值时窗口保持未知；i64 旋转
/// （`i64.rotl`/`i64.rotr`）按 64 位环绕折叠，结果须在 0..2^63-1；参数、
/// 多次写入、控制流之后的赋值、跨类型局部以及负值与溢出结果保持未知，
/// 除数为 0 的除法/取余结果保持未知。0 可以参与比较、算术与直接调用点的
/// 元组传播，但规范循环的初值或递增上界仍须落在 1..2^31-1（i32）或
/// 1..2^63-1（i64），0 落在这些位置时按 `loop-cycle` 拒绝。C40 起入口
/// 直线段的已知局部可以多次写入，未知写入可被其后的已知写入恢复；
/// C41 起首个 void `if`/`else` 两臂为直线型且臂末同值写入时，汇合值可作为
/// 已知值，汇合后到首个循环前的直线段继续更新；C42 起无 `else` 的 void `if`
/// 在条件为假时保留汇合前的值，只有 then 臂写入该相同已知值才合并，且首个
/// 循环前连续的 void `if`/`else` 汇合可以链式生效；首个循环及其之后的写入、
/// 未被恢复的未知写入与无法同值证明的汇合仍使该局部未知。
/// 实参窗口从调用指令向前按栈效果累计实参个数，按被调函数的参数类型求值
/// 类型化栈槽：i32 槽位解释 `i32.const`、调用方已知的 i32 `local.get`、
/// 已知 i32 全局的 `global.get`、全部 i32 二元运算（`i32.add` 到
/// `i32.rotr`，含除法、取余、位运算、移位与循环移位，32 位环绕）与 i32
/// 比较；i64 槽位解释 `i64.const`、已知 i64 `local.get`、已知 i64
/// 全局、`i64.add` 到 `i64.rotr` 的 i64 二元运算与 `i64.eq` 到 `i64.ge_u`
/// 的 i64 比较，以及 `i64.extend_i32_s/u` 与 `i64.extend8_s` 到
/// `i64.extend32_s` 的扩展；`local.set`/`local.tee` 按槽位弹出与压回。
/// C43 起非参数局部的 `local.get` 只要求该局部的最后一次写入位于读取之前：
/// 入口直线段的多次写入与 C41/C42 分支汇合值都可以作为直接调用实参；直接
/// `call`（0x10）不改变调用方局部，入口扫描按直线型穿过它；读取之后仍有
/// 写入、异值汇合、尾调用/间接调用/函数引用调用或其他控制流仍使该元组
/// 保持未观测。C44 起零参数、结果类型恰为一个 `i64` 且函数体恰为
/// `i64.const C`（C ≥ 0）的直接 `call`，其结果可以作为 i64 表达式窗口与
/// 直接调用实参槽的已知生产者；C48 起函数体放宽为一条覆盖全体的纯 i64
/// 表达式：常量、已知 i32/i64 全局、窗口内 `local.set`/`local.tee`
/// 写入、i32/i64 二元运算与比较、`i64.extend_i32_s/u` 与有符号扩展都可
/// 折叠，结果须非负；C49 起函数体内的直接调用可以引用其他函数体的已知
/// 结果，按最小不动点逐轮解析：每轮只对仍未知的函数体求值，一次成功的
/// 求值把一个函数体固定为已知值，自递归与互相调用保持未知；表达式之外的
/// 指令、未写局部、带参数、多结果、非 i64 结果或负结果保持未观测。C50 起
/// 该已知结果可以作为规范循环的 i64 初值或 i64 上界表达式：递减形状的调用
/// 在循环前执行一次，递增形状的调用每轮执行一次但结果是常量；C84 起 i32
/// 初值/上界窗口还可以消费该已知 i64 结果的 `i32.wrap_i64`（32 位环绕，只
/// 保留非负结果），裸调用、未知结果或环绕为负时窗口保持未知。C85 起规范递增
/// 循环的初值窗口可为已知非零值：迭代次数按（上界 - 初值）除以步长向上取整，
/// 初值不小于上界时按一次执行计；初值仍须至少为 1。C86 起规范递增形状也接受
/// `i32.lt_s`/`i64.lt_s`，前提是已知上界不超过类型最大值减去步长（计数器在
/// 比较前不会越过有符号最大值）；越界时仍按 `loop-cycle` 拒绝，循环步长仍只
/// 接收字面量。C87 起规范递减形状也接受 `i32.gt_s`/`i64.gt_s` 与字面零的比较
/// （`get, const 步长, sub, tee, const 0, gt_s, br_if`），初值至少为 1 时迭代
/// 次数按初值除以步长向上取整；零初值、非零比较常量与未知初值仍按
/// `loop-cycle` 拒绝。C88 起四种规范形状的循环步长可以来自循环前已知的
/// 非计数器局部（`local.get`）或已知全局（`global.get`，含 C51 起按写入
/// 扫描证明写入不改变初始化值的可变全局）：步长局部在循环体内不得被写入，
/// 步长不得是计数器本身；步长值仍须至少为 1，等零递减形状仍要求初值整除
/// 步长，有符号递减与递增形状仍按向上取整。C89 起规范递减形状还接受
/// `i32.ge_s`/`i64.ge_s` 与字面零的比较（`get, 步长, sub, tee, const 0,
/// ge_s, br_if`）：循环在计数器非负时继续，迭代次数按初值整除步长向下
/// 取整再加 1；初值仍至少为 1，商达到 i64 最大值时上界溢出，按
/// `loop-cycle` 拒绝。C90 起同一规范递减尾部还接受 `i32`/`i64` 的
/// `eq`、`ne`、`lt_s`、`le_s` 与字面 0/1 的比较，以及 `gt_s`/`ge_s`
/// 与 1 的比较：`gt_s` 按（初值-常量）除以步长向上取整、初值不大于
/// 常量时 1 次；`ge_s` 按向下取整加 1；`lt_s`/`le_s` 只在首轮结果已
/// 使比较为假时执行 1 次；`eq` 只在首轮结果恰好等于常量时执行 2 次，
/// 否则 1 次；`ne` 只在初值大于常量且差整除步长时执行差值除以步长次。
/// 其余组合的计数器继续减小且比较恒真，无符号比较与 2 以上的常量同样
/// 按 `loop-cycle` 拒绝。C51 起定义的可变全局在初始化为常量、未被
/// 全局导出且任何函数体都不执行 `global.set` 时同样视为已知常量；写入扫描覆盖
/// 不可达函数体，导入全局保持未知。C52 起紧邻 `global.set` 之前的同类型同值
/// 常量写入不阻止全局，异值或非常量写入仍阻止；C53 起写入者可以是由常量、
/// 加减乘、位运算、移位与比较构成的纯表达式，只要折叠值与初始化值相等；
/// C54 起该表达式中的 `local.get` 可读取同一直线段内最近一次
/// `local.set`/`local.tee` 写入的折叠值；C55 起还可读取入口直线段内最早
/// 一次写入的折叠值，C56 起该局部的每一次写入都须折叠出同一值，跨控制流
/// 读取仍然保持未知。C57 起该表达式中的 `global.get` 可读取常量初始化的
/// 不可变定义全局，其值不随写入扫描变化；C58 起未导出的可变定义全局先按
/// 初始化值假定为常量，再按最大不动点移除写入不能折叠回初始化值的条目，
/// 剩余条目同样可由 `global.get` 读取；导出、导入、非常量初始化的来源保持未知。
/// C59 起写入扫描跳过函数体内确定不可达的指令（`return`、`br`、`br_table`、
/// 尾调用等之后的同层指令），可达写入仍全部计入；C60 起 `if` 条件为已知
/// 常量时，未执行的那一臂同样跳过；C61 起 `br_if` 条件为已知非 0 常量时，
/// 分支之后的同层指令也跳过；C62 起条件可以是 `i32.eqz`、i32 比较或
/// i32 二元运算折叠出的字面常量表达式；C63 起字面窗口还接受 i64 常量、
/// `i64.eqz`、i64 比较、i64 二元运算与 i32/i64 类型扩展组成的 i64 子表达式；
/// C64 起字面窗口还可读取不可变、字面初始化定义全局的 `global.get` 值，
/// 可变定义全局与导入全局仍使条件未知。C65 起函数入口闭包从函数导出与
/// `start` 出发沿直接调用展开，未进入闭包的定义函数体不再参与写入扫描；
/// 模块含表、元素段、`ref.func` 或间接/函数引用调用时回退为全函数体扫描。
/// C66 起未导出、未导入且模块内不执行 `table.get` 的定义表与元素段不再使
/// 前提失败，元素段中的函数索引保持非入口；表导出、表导入、`table.get`
/// 与间接/函数引用调用仍回退为全函数体扫描。C67 起没有元素段时表本身是
/// 惰性的，表导出、表导入与 `table.get` 也不再使前提失败；含元素段的模块
/// 保持 C66 的表约束，间接/函数引用调用与 `ref.func` 始终回退。C68 起
/// 元素段存在且至少一张表被导出或导入时，元素段中的函数索引成为入口，
/// 宿主可经该表读取并调用它们，表导出、表导入与 `table.get` 不再使前提
/// 失败。C69 起元素段存在、没有可访问表但函数体执行 `table.get` 时，
/// 元素段中的函数索引同样成为入口：模块能读到的本模块函数引用只能是
/// 元素段目标，`table.get` 读出的其余引用只能是空引用或宿主提供的引用。
/// C70 起定义全局初始化表达式中的 `ref.func` 目标成为入口（宿主可经导出的
/// funcref 全局或返回 funcref 的导出函数调用它们），元素表达式段中的
/// `global.get` 不再使前提失败：其值只能是已作为入口的全局 `ref.func`
/// 目标、空引用或宿主提供的引用；全局初始化无法精确解析、函数体出现间接/
/// 函数引用调用或 `ref.func` 时仍回退为全函数体扫描。C91 起带初始化表达式的
/// 定义表，其初始化表达式中的 `ref.func` 目标与元素段目标同等对待：表被
/// 导出或导入，或任何函数体执行 `table.get` 时，这些目标成为入口，其对条件
/// 全局的写入参与判定；表保持私有且未被读取时目标不进入闭包，循环上界不变。
/// C71 起 `br_table` 的选择子为紧邻的非负 `i32.const` 字面值时只采用被选中的
/// 标签（索引小于目标向量长度取对应项，否则取默认标签），未命中的标签不再
/// 构成回边；
/// 选择子未知或为负字面值时仍记录全部目标，命中循环标签的 `br_table`
/// 仍按非规范回边拒绝。C72 起条件窗口还可读取未被导出的可变定义全局（以其
/// 折叠初始常量），以及本函数入口直线段内恰有一次非负字面写入的入口常量
/// 局部；C81 起该全局的写入判定改为外层最大不动点：每轮按当前 blocked 集
/// 重建条件数组并重算可达图，可达写入折叠回初始常量、或被条件收窄证明
/// 不可达时都不阻止该全局，任一可达异值写入阻止它并在下一轮移出条件数组。
/// C82 起定义全局的初始化表达式可以是扩展常量表达式：`i32.const`/
/// `i64.const` 与 i32/i64 的 add/sub/mul（0x6A..0x6C、0x7C..0x7E）按栈
/// 折叠，折叠出的非负结果参与已知值；负结果、环绕与操作数类型不符记
/// 未知；C83 起元素段与数据段的偏移表达式也接受同一组 i32 add/sub/mul
/// 扩展表达式（元素段 flags 0/2/4/6、数据段 flags 0/2 的活动偏移），
/// 表初始化表达式与元素表达式向量仍按 LF-E002 拒绝：这两个位置的结果类型是
/// 引用，add/sub/mul 只产生数值，`gc-instrument` 与外部验证器对同一模块都
/// 报类型不合法，不存在需要放行的合法模块。
/// C92 起条件窗口与 `global.set` 写入窗口还能消费常量来源的零参数 i64 直接
/// 调用结果：被调函数体须是一条覆盖全体的纯 i64 表达式，只读取字面常量、
/// 不可变定义全局与其他常量来源被调函数，不读取任何可变全局，因此结果在
/// 整个分析中是常量，不参与写入不动点；结果未知、带参数、多结果或读取
/// 可变全局的调用仍使窗口未知。同一批次修正字面窗口的操作码映射：
/// `i32.wrap_i64`（0xA7）此前不在许可表，`i64.extend_i32_u`（0xAD）此前
/// 按 i64 到 i32 包裹处理；两者现在分别是包裹与 i32 到 i64 扩展，
/// `global.set` 写入窗口也接受 0xA7。
/// C93 起循环步长还可以来自循环体内的同值写入：入口值未知的步长局部，
/// 从步长读取处向前扫描到循环头，最近的同类型 `local.set`/`local.tee`
/// 须由空局部表上的纯窗口求值（只读常量、条件全局与常量来源调用结果），
/// 回扫遇到控制、分支、跳转或尾调用即停止；入口前缀内对该局部的每次写入
/// 还须折叠为同一个值，结体扫描要求体内其余写入同样折叠为该值。入口与
/// 体内写入值不同（如入口 2、体内 1）仍按 `loop-cycle` 拒绝，条件分支内
/// 的步长写入保持未知。C94 起 i64 递减（`eqz` 与有符号比较）与 i64 递增
/// 形状的步长槽位可以是常量来源的零参数单 i64 直接调用：被调函数读取的
/// 全局须在已知全局数组中（不可变全局与全程序写入不变的可变全局），结果
/// 在整个分析中为常量且至少为 1；i32 形状的包裹结果占两个槽位，
/// 尾部位置不变式未重构，保持 `loop-cycle`。C95 起 i64 递减尾部还可以
/// 是 `call, local.set 计数器, local.get 计数器, i64.eqz, i32.eqz,
/// br_if`：被调者的已知零结果每轮把计数器刷新为 0，首轮刷新后条件即
/// 退出，循环恰执行一轮；结果未知或非零保持 `loop-cycle`。
/// C96 起元素表达式与表初始化表达式中的 GC 构造指令保持 LF-E002：需要
/// struct/array 类型的构造在类型节处拒绝，GC reftype 段在元素段类型处
/// 拒绝，`ref.null` 的 GC 堆类型在堆类型字节处拒绝，funcref 段中的构造
/// 操作码在常量表达式扫描处拒绝；core 类型 externref 段中的 `ref.i31` 与
/// any/extern 转换表达式同样保持拒绝。解析器仍只接受 `ref.func`、
/// `ref.null` 与 `global.get`，其余可解码表达式回退为全函数体扫描。
/// C97 起表初始化表达式与元素表达式向量中的 `i32.add`/`i32.sub`/`i32.mul`
/// （0x6A..0x6C）保持 LF-E002：这两个位置只接受引用类型表达式，算术结果
/// 只会是 i32，无法通过 WebAssembly 类型检查（`wasm-tools` 对算术与纯
/// `i32.const` 报同一 `type mismatch`）；严格解码集合不变，合法类别
/// `ref.func`/`ref.null`/`global.get` 仍在接受集合内。
/// C98 起条件窗口里的直接调用可以带已知实参：被调函数须是定义函数、参数
/// 全部为 i32/i64、恰返回一个 i64、函数体为单表达式，实参取自窗口类型化
/// 栈上的已知非负值并与参数类型逐位核对；函数体按实参种子逐调用求值，
/// 非参数局部保持未知，全局读取使用本轮条件数组并由 C81 外层最大不动点
/// 复核。返回多个结果、非 i64 结果、非整数参数、嵌套带参数调用、写入窗口
/// 与循环上界窗口中的带参数调用保持未知。
/// C73 起该局部写入的值可由紧邻写入的纯常量表达式窗口求出，
/// 与条件窗口使用同一类型化求值规则：窗口可含字面常量、纯数值运算与已知
/// 全局，但不读取其他局部。C74 起条件局部不再要求全函数单写：入口直线段
/// 内至少有一次写入，且全函数每次写入都求值出同一非负常量与同一类型即可；
/// 分支两臂与循环体内的同值写入不再使局部未知，没有入口写入或写入窗口
/// 未知时仍保持未知。C75 起没有入口写入的条件局部还可由首个控制流 void
/// `if`/`else` 的两臂同值写入建立：两臂均为直线型且都写入该局部、该局部
/// 全部 `local.get` 位于该 `if` 的 `end` 之后时，汇合点常量在所有条件读取
/// 处有效；缺少 `else`、臂内嵌套控制、两臂异值或 `end` 之前读取仍保持未知。
/// C76 起写入扫描只统计条件可达映射为真的写入，且首分支按已知条件（0、1
/// 或未知）只要求实际执行路径上的同值写入：未执行臂中的异值写与未知窗口写
/// 不参与判定，未知条件仍要求两臂都写入。C77 起首个控制流指令的条件还可
/// 读取入口直线段建立的常量局部：该局部在入口内每一次写入都须求值出同一
/// 非负常量与同一类型，首个条件因此可折叠为 0 或 1 并选择实际执行臂；
/// 入口写入异值、首个条件读取未写局部或读取晚于写入时仍按未知处理。
/// C78 起入口窗口的 `local.get` 叶子可读取入口内较早写入的常量局部：求值
/// 按入口指令顺序推进，读取最近一次已执行写入的值；尚未写入或写入未知的
/// 局部保持未知。
/// C79 起非参数且声明为 i32/i64 的局部以零初值开始：入口窗口在首次写入
/// 之前读取它时得到 0，首个控制流指令的条件读取没有入口写入的此类局部
/// 时也得到 0；函数体内从未写入的此类局部在任何后续条件读取中都是 0。
/// 参数局部与非整数局部保持未知；函数体内任意位置出现写入后，后续条件
/// 的稳定判定不再使用零初值。
/// C80 起条件可达的写入不再使零初值失效：只要每一次条件可达的写入都折叠
/// 出同一非负常量 0，或针对该局部的写入全部条件不可达，它在任何后续条件
/// 读取中仍是 0；任一可达写入未知、异值或类型不符时保持未知。
/// C81 起条件窗口读取的可变全局不再要求语法上无写入：未导出的常量初始化
/// 可变全局先按初始常量参与条件收窄，写入判定与可达图按最大不动点逐轮
/// 重建，条件收窄排除的写入与折叠回初始值的写入都不阻止该全局；条件收窄
/// 后仍可达的异值、未知或非初始常量写入阻止它，下一轮该全局退出条件数组。
/// C82 起定义全局的初始化表达式可以是扩展常量表达式：`i32.const`/
/// `i64.const` 与 i32/i64 的 add/sub/mul（0x6A..0x6C、0x7C..0x7E）按栈
/// 折叠，折叠出的非负结果参与已知值；负结果、环绕与操作数类型不符记
/// 未知；C83 起元素段与数据段的偏移表达式也接受同一组 i32 add/sub/mul
/// 扩展表达式（元素段 flags 0/2/4/6、数据段 flags 0/2 的活动偏移），
/// 表初始化表达式与元素表达式向量仍按 LF-E002 拒绝：这两个位置的结果类型是
/// 引用，add/sub/mul 只产生数值，`gc-instrument` 与外部验证器对同一模块都
/// 报类型不合法，不存在需要放行的合法模块。
/// C92 起条件窗口与 `global.set` 写入窗口还能消费常量来源的零参数 i64 直接
/// 调用结果：被调函数体须是一条覆盖全体的纯 i64 表达式，只读取字面常量、
/// 不可变定义全局与其他常量来源被调函数，不读取任何可变全局，因此结果在
/// 整个分析中是常量，不参与写入不动点；结果未知、带参数、多结果或读取
/// 可变全局的调用仍使窗口未知。同一批次修正字面窗口的操作码映射：
/// `i32.wrap_i64`（0xA7）此前不在许可表，`i64.extend_i32_u`（0xAD）此前
/// 按 i64 到 i32 包裹处理；两者现在分别是包裹与 i32 到 i64 扩展，
/// `global.set` 写入窗口也接受 0xA7。
/// C93 起循环步长还可以来自循环体内的同值写入：入口值未知的步长局部，
/// 从步长读取处向前扫描到循环头，最近的同类型 `local.set`/`local.tee`
/// 须由空局部表上的纯窗口求值（只读常量、条件全局与常量来源调用结果），
/// 回扫遇到控制、分支、跳转或尾调用即停止；入口前缀内对该局部的每次写入
/// 还须折叠为同一个值，结体扫描要求体内其余写入同样折叠为该值。入口与
/// 体内写入值不同（如入口 2、体内 1）仍按 `loop-cycle` 拒绝，条件分支内
/// 的步长写入保持未知。C94 起 i64 递减（`eqz` 与有符号比较）与 i64 递增
/// 形状的步长槽位可以是常量来源的零参数单 i64 直接调用：被调函数读取的
/// 全局须在已知全局数组中（不可变全局与全程序写入不变的可变全局），结果
/// 在整个分析中为常量且至少为 1；i32 形状的包裹结果占两个槽位，
/// 尾部位置不变式未重构，保持 `loop-cycle`。C95 起 i64 递减尾部还可以
/// 是 `call, local.set 计数器, local.get 计数器, i64.eqz, i32.eqz,
/// br_if`：被调者的已知零结果每轮把计数器刷新为 0，首轮刷新后条件即
/// 退出，循环恰执行一轮；结果未知或非零保持 `loop-cycle`。
/// C96 起元素表达式与表初始化表达式中的 GC 构造指令保持 LF-E002：需要
/// struct/array 类型的构造在类型节处拒绝，GC reftype 段在元素段类型处
/// 拒绝，`ref.null` 的 GC 堆类型在堆类型字节处拒绝，funcref 段中的构造
/// 操作码在常量表达式扫描处拒绝；core 类型 externref 段中的 `ref.i31` 与
/// any/extern 转换表达式同样保持拒绝。解析器仍只接受 `ref.func`、
/// `ref.null` 与 `global.get`，其余可解码表达式回退为全函数体扫描。
/// C97 起表初始化表达式与元素表达式向量中的 `i32.add`/`i32.sub`/`i32.mul`
/// （0x6A..0x6C）保持 LF-E002：这两个位置只接受引用类型表达式，算术结果
/// 只会是 i32，无法通过 WebAssembly 类型检查（`wasm-tools` 对算术与纯
/// `i32.const` 报同一 `type mismatch`）；严格解码集合不变，合法类别
/// `ref.func`/`ref.null`/`global.get` 仍在接受集合内。
/// C98 起条件窗口里的直接调用可以带已知实参：被调函数须是定义函数、参数
/// 全部为 i32/i64、恰返回一个 i64、函数体为单表达式，实参取自窗口类型化
/// 栈上的已知非负值并与参数类型逐位核对；函数体按实参种子逐调用求值，
/// 非参数局部保持未知，全局读取使用本轮条件数组并由 C81 外层最大不动点
/// 复核。返回多个结果、非 i64 结果、非整数参数、嵌套带参数调用、写入窗口
/// 与循环上界窗口中的带参数调用保持未知。
/// C45 起直接 `call` 位于规范 `loop` 体内时，从最内层
/// 循环头到调用的直线前缀内、在读取之前最后一次写入的 i32/i64 非参数局部
/// 可以作为实参：前缀内不得出现结构化控制、分支、跳转、`end` 或尾调用/
/// 间接调用/函数引用调用；循环体任意位置写入的局部先按跨迭代失效（含外层
/// 循环体），再由前缀写入重新建立；前缀写过的参数保持未知，调用之后的写入
/// 不使读取失效，因为前缀写入每轮重新执行；读取前出现分支时实参保持未知。
/// C46 起该前缀可以包含 void `if`/`else` 汇合：两臂均直线型且臂末对同一
/// 局部写入相同已知值时，汇合点采用该值；无 `else` 的 void `if` 在条件为假
/// 时保留汇合前的值，只有 then 臂写入该相同值才合并；臂内嵌套控制、异值
/// 汇合与读取前分支仍使实参保持未知。C47 起汇合可以嵌套：臂内继续出现
/// void `if`/`else` 时按同样规则逐层合并，多层同值汇合都可以把已知值带到
/// 调用点；嵌套深度超过 64 层或臂内出现其他结构控制时保持未知。
/// 单参数、多参数与 i32/i64 混合元组共用同一窗口，槽位类型须与参数类型
/// 一致；窗口内的其他操作码、未知值或负结果不传播，除数为 0 的
/// 除法/取余保持未知。多个
/// 调用点给出不同已知元组时，对每个观测到的不同元组分别重建被调函数体的
/// 已知局部、验证规范循环并计算函数体最大站点成本，取最大者按调用次数
/// 加权为保守上界；被调函数体可以继续包含直接/尾调用，其调用点按候选元组
/// 下的最大迭代次数加权，并把每个候选元组继续传给下游。
/// 循环内的直接调用、直接尾调用与
/// 可枚举目标间接调用按迭代次数加权计入调用边；不可枚举的表与
/// `call_ref`/`return_call_ref` 保持 `indirect-call`。
/// 退出码：0 通过或文档化的预期差异、1 差分失败、2 输入或用法错误、
/// 3 引擎没有执行。

///|
async fn cmd_gc_run(argv : Array[String]) -> Int32 {
  let opts = parse_opts(argv, 2) catch {
    e => {
      eprintln(describe_usage(e))
      return 1
    }
  }
  if opts.positional.length() != 2 {
    eprintln(
      "usage: liwenfuel gc-run <original.wasm> <metered.wasm> --export NAME [--fuel N] [--arg V]... [--engine v8|wasm5|both] [--receipt FILE] [--json] [-o FILE]",
    )
    return 1
  }
  let original_path = opts.positional[0]
  let metered_path = opts.positional[1]
  if original_path == "-" && metered_path == "-" {
    eprintln("original and metered modules cannot both read standard input")
    return 1
  }
  let export_name = match opts.export_name {
    Some(value) => value
    None => {
      eprintln("missing --export NAME")
      return 1
    }
  }
  let engine = opts.engine.unwrap_or("both")
  if engine != "v8" && engine != "wasm5" && engine != "both" {
    eprintln("unknown --engine '" + engine + "'; supported: v8, wasm5, both")
    return 1
  }
  let mut budget_explicit = false
  match opts.fuel {
    Some(value) =>
      if value < 0L {
        eprintln("--fuel must be non-negative")
        return 1
      } else if (opts.receipt is Some(_)) && value > 9007199254740991L {
        // `gc-receipt-v1` 用 JSON number 承载余额；超过 2^53-1 的值无法无损
        // 往返，签发出来的收据必然无法被独立检查器解析。
        eprintln(
          "--fuel exceeds the gc-receipt-v1 exact integer maximum 9007199254740991",
        )
        return 1
      } else if value > 4611686018427387903L {
        eprintln(
          "--fuel exceeds the gc-metering-layout-v1 maximum 4611686018427387903",
        )
        return 1
      } else {
        budget_explicit = true
      }
    None => ()
  }
  let budget = match opts.fuel {
    Some(value) => value
    None => @gcprofile.GC_INSTRUMENT_START_FUEL
  }
  let original = match read_input_or_stdin(original_path) {
    Some(value) => value
    None => return 2
  }
  let metered = match read_input_or_stdin(metered_path) {
    Some(value) => value
    None => return 2
  }
  if opts.profile == Some("gc-restricted-2") {
    let check = try @gcprofile.gc_instrument_check_v2(original, metered) catch {
      error => {
        eprintln("gc-run: " + error.describe())
        return 2
      }
    } noraise {
      value => value
    }
    if check.status != "verified" || !check.erased_bytes_equal {
      eprintln(
        "gc-run: the metered module is not the verified instrumented form of the original",
      )
      for mismatch in check.mismatches {
        eprintln("  " + mismatch)
      }
      return 2
    }
    let decoded = try @wasm.decode_module_gc_v2(original) catch {
      error => {
        eprintln("gc-run: " + error.describe())
        return 2
      }
    } noraise {
      value => value
    }
    let costs = try @gcprofile.gc_cost_sites_v2(original) catch {
      error => {
        eprintln("gc-run: " + error.describe())
        return 2
      }
    } noraise {
      value => value
    }
    let (core_sites, core_total) = try @gcprofile.gc_core_charge_summary_v2(original) catch {
      error => {
        eprintln("gc-run: " + error.describe())
        return 2
      }
    } noraise {
      value => value
    }
    let gc_total = match costs.total_cost {
      Some(value) => value
      None => 0L
    }
    let bound_info = try @gcprofile.gc_bound_v2(
      original,
      export_name=export_name,
    ) catch {
      _ => None
    } noraise {
      value => Some(value)
    }
    let mut run_bound_kind = @gcprofile.GC_RUN_BOUND_NONE
    let mut run_bound = 0L
    let mut run_expected = 0L
    let mut run_reason = "gc-restricted-2 metering; no static shape analysis"
    match bound_info {
      Some(value) =>
        match value.kind {
          "straight-line-static" => {
            run_bound_kind = @gcprofile.GC_RUN_BOUND_STRAIGHT_LINE_UPPER
            run_bound = value.bound.unwrap_or(0L)
            run_expected = run_bound
            run_reason = @gcprofile.GC_RUN_BOUND_STRAIGHT_LINE_UPPER
          }
          "acyclic-static" => {
            run_bound_kind = @gcprofile.GC_RUN_BOUND_ACYCLIC_UPPER
            run_bound = value.bound.unwrap_or(0L)
            run_expected = run_bound
            run_reason = @gcprofile.GC_RUN_BOUND_ACYCLIC_UPPER
          }
          _ => ()
        }
      None => ()
    }
    let shape : @gcprofile.GcRunShape = {
      export_name,
      func_index: -1,
      body_index: -1,
      shape: @gcprofile.GC_RUN_SHAPE_CONTROL_FLOW,
      shape_reason: run_reason,
      body_count: decoded.codes.length(),
      site_count: costs.gc_instruction_count + core_sites,
      static_cost_total: gc_total + core_total,
      expected_charge: run_expected,
      bound_kind: run_bound_kind,
      bound: run_bound,
      reachable_body_count: 0,
      reachable_site_count: 0,
      call_edge_count: 0,
      max_body_executions: 0L,
      control_flow_opcodes: [],
    }
    let mut v2_param_kinds : Array[Byte] = []
    for e in decoded.exports {
      if e.kind == 0x00 && e.name == export_name {
        match (try @wasm.func_type_of(decoded, e.index) catch { _ => None } noraise { t => t }) {
          Some(ft) => v2_param_kinds = ft.params
          None => ()
        }
        break
      }
    }
    let v2_v8_args : Array[String] = []
    let mut v2_arg_index = 0
    while v2_arg_index < opts.args.length() {
      let argument = opts.args[v2_arg_index]
      if v2_arg_index < v2_param_kinds.length() &&
        v2_param_kinds[v2_arg_index] == 0x7e &&
        !argument.has_prefix("i64:") {
        v2_v8_args.push("i64:" + argument)
      } else {
        v2_v8_args.push(argument)
      }
      v2_arg_index = v2_arg_index + 1
    }
    let engines : Array[@gcprofile.GcRunEngineReport] = []
    let incomparable : Array[@gcprofile.GcRunIncomparable] = []
    if engine == "v8" || engine == "both" {
      let (original_side, original_version) = gc_run_v8_side(
        original, export_name, v2_v8_args, -1L, false,
      )
      let (metered_side, metered_version) = gc_run_v8_side(
        metered,
        export_name,
        v2_v8_args,
        (if budget_explicit { budget } else { -1L }),
        budget_explicit,
      )
      let version = if original_version != "unknown" {
        original_version
      } else {
        metered_version
      }
      let ledger = metered_side.executed && metered_side.fuel_before != "null" &&
        metered_side.fuel_after != "null"
      let trap_class = metered_side.executed && metered_side.status != "null"
      engines.push(
        @gcprofile.gc_run_assess(
          shape,
          budget,
          "v8",
          version,
          original_side,
          metered_side,
          @gcprofile.GcRunComparability::{
            semantics: true,
            ledger,
            trap_class,
          },
        ),
      )
      if original_side.executed && original_side.status == "null" {
        incomparable.push(
          @gcprofile.GcRunIncomparable::{
            engine: "v8",
            field: "original.trap_class",
            reason: "original module does not export the metering ABI; the trap class is compared on the metered side only",
          },
        )
      }
    }
    if engine == "wasm5" || engine == "both" {
      let (original_side, original_version) = gc_run_wasm5_side(
        original, export_name, opts.args,
      )
      let (metered_side, metered_version) = gc_run_wasm5_side(
        metered, export_name, opts.args,
      )
      let version = if original_version != "unknown" {
        original_version
      } else {
        metered_version
      }
      engines.push(
        @gcprofile.gc_run_assess(
          shape,
          budget,
          "wasm5",
          version,
          original_side,
          metered_side,
          @gcprofile.GcRunComparability::{
            semantics: true,
            ledger: false,
            trap_class: false,
          },
        ),
      )
      incomparable.push(
        @gcprofile.GcRunIncomparable::{
          engine: "wasm5",
          field: "fuel",
          reason: "process-per-call adapter cannot observe the ledger",
        },
      )
      incomparable.push(
        @gcprofile.GcRunIncomparable::{
          engine: "wasm5",
          field: "status",
          reason: "process-per-call adapter reads a fresh instance after a trap",
        },
      )
      incomparable.push(
        @gcprofile.GcRunIncomparable::{
          engine: "wasm5",
          field: "trap_class",
          reason: "process-per-call adapter cannot classify the trapping instance",
        },
      )
    }
    if run_bound_kind == @gcprofile.GC_RUN_BOUND_NONE {
      incomparable.push(
        @gcprofile.GcRunIncomparable::{
          engine: "static",
          field: "bound",
          reason: "this export has no conservative static upper bound",
        },
      )
    }
    let report = @gcprofile.gc_run_report_build_v2(
      shape,
      opts.args,
      budget,
      budget_explicit,
      @cert.sha256_hex(original),
      @cert.sha256_hex(metered),
      check.erased_sha256,
      check.erased_bytes_equal,
      check.status,
      engines,
      incomparable,
    )
    match opts.receipt {
      Some(path) => {
        if path == "-" {
          eprintln("--receipt must be a file path; the report already uses stdout")
          return 1
        }
        let mut v8 : @gcprofile.GcRunEngineReport? = None
        for entry in report.engines {
          if entry.engine == "v8" {
            v8 = Some(entry)
          }
        }
        let engine = match v8 {
          Some(entry) => entry
          None => {
            eprintln("--receipt needs --engine v8 or both")
            return 2
          }
        }
        let receipt = try
          @gcprofile.gc_receipt_build(
            report.profile_version,
            report.cost_model,
            report.cost_model_sha256,
            report.layout_id,
            report.layout_sha256,
            report.original_sha256,
            report.metered_sha256,
            report.erased_sha256,
            report.erased_bytes_equal,
            report.instrument_check,
            report.export_name,
            report.arguments,
            report.budget,
            report.budget_explicit,
            report.start_fuel,
            engine.engine_version,
            engine.metered,
            report.status,
          )
        catch {
          error => {
            eprintln("gc-run: cannot build the GC receipt: " + error.describe())
            return 2
          }
        } noraise {
          value => value
        }
        if !write_text_atomic(path, receipt.to_json()) {
          eprintln("cannot write the GC receipt")
          return 2
        }
        eprintln("receipt: " + path + " sha256=" + receipt.receipt_sha256)
      }
      None => ()
    }
    let text = report.to_json()
    let to_stdout = match opts.output {
      Some("-") => true
      _ => false
    }
    match opts.output {
      Some(path) if path != "-" => {
        if !write_text_atomic(path, text) {
          eprintln("cannot write the GC run report")
          return 2
        }
        if opts.json {
          println(text)
        } else {
          print_gc_run_summary(report)
        }
      }
      _ =>
        if opts.json || to_stdout {
          println(text)
        } else {
          print_gc_run_summary(report)
        }
    }
    match report.status {
      "failed" => return 1
      "not-executed" => return 3
      _ => return 0
    }
  }
  match opts.profile {
    None | Some("gc-restricted-1") => ()
    Some(other) => {
      eprintln(
        "gc-run supports gc-restricted-1 or gc-restricted-2, got " + other,
      )
      return 1
    }
  }
  match opts.receipt {
    Some(_) => {
      eprintln(
        "gc-run: --receipt is only supported with --profile gc-restricted-2",
      )
      return 1
    }
    None => ()
  }
  let check = try
    @gcprofile_legacy.gc_instrument_check_v1(original, metered, None)
  catch {
    error => {
      eprintln("gc-run: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  if check.status != "verified" || !check.erased_bytes_equal {
    eprintln(
      "gc-run: the metered module is not the verified instrumented form of the original",
    )
    for mismatch in check.mismatches {
      eprintln("  " + mismatch)
    }
    return 2
  }
  let shape = try @gcprofile_legacy.gc_run_shape_with_args(
    original, export_name, opts.args,
  ) catch {
    error => {
      eprintln("gc-run: " + error.describe())
      return 2
    }
  } noraise {
    value => gc_run_shape_from_legacy(value)
  }
  let export_param_kinds = try
    @gcprofile_legacy.gc_run_export_param_kinds(original, export_name)
  catch {
    error => {
      eprintln("gc-run: " + error.describe())
      return 2
    }
  } noraise {
    value => value
  }
  let v8_args : Array[String] = []
  let mut v8_arg_index = 0
  while v8_arg_index < opts.args.length() {
    let argument = opts.args[v8_arg_index]
    if v8_arg_index < export_param_kinds.length() &&
      export_param_kinds[v8_arg_index] == 0x7e {
      v8_args.push("i64:" + argument)
    } else {
      v8_args.push(argument)
    }
    v8_arg_index = v8_arg_index + 1
  }
  let engines : Array[@gcprofile.GcRunEngineReport] = []
  let incomparable : Array[@gcprofile.GcRunIncomparable] = []
  if engine == "v8" || engine == "both" {
    let (original_side, original_version) = gc_run_v8_side(
      original, export_name, v8_args, -1L, false,
    )
    let (metered_side, metered_version) = gc_run_v8_side(
      metered,
      export_name,
      v8_args,
      (if budget_explicit { budget } else { -1L }),
      budget_explicit,
    )
    let version = if original_version != "unknown" {
      original_version
    } else {
      metered_version
    }
    let ledger = metered_side.executed && metered_side.fuel_before != "null" &&
      metered_side.fuel_after != "null"
    let trap_class = metered_side.executed && metered_side.status != "null"
    engines.push(
      @gcprofile.gc_run_assess(
        shape,
        budget,
        "v8",
        version,
        original_side,
        metered_side,
        @gcprofile.GcRunComparability::{
          semantics: true,
          ledger,
          trap_class,
        },
      ),
    )
    if original_side.executed && original_side.status == "null" {
      incomparable.push(
        @gcprofile.GcRunIncomparable::{
          engine: "v8",
          field: "original.trap_class",
          reason: "original module does not export the metering ABI; the trap class is compared on the metered side only",
        },
      )
    }
  }
  if engine == "wasm5" || engine == "both" {
    let (original_side, original_version) = gc_run_wasm5_side(
      original, export_name, opts.args,
    )
    let (metered_side, metered_version) = gc_run_wasm5_side(
      metered, export_name, opts.args,
    )
    let version = if original_version != "unknown" {
      original_version
    } else {
      metered_version
    }
    engines.push(
      @gcprofile.gc_run_assess(
        shape,
        budget,
        "wasm5",
        version,
        original_side,
        metered_side,
        @gcprofile.GcRunComparability::{
          semantics: true,
          ledger: false,
          trap_class: false,
        },
      ),
    )
    incomparable.push(
      @gcprofile.GcRunIncomparable::{
        engine: "wasm5",
        field: "fuel",
        reason: "process-per-call adapter cannot observe the ledger",
      },
    )
    incomparable.push(
      @gcprofile.GcRunIncomparable::{
        engine: "wasm5",
        field: "status",
        reason: "process-per-call adapter reads a fresh instance after a trap",
      },
    )
    incomparable.push(
      @gcprofile.GcRunIncomparable::{
        engine: "wasm5",
        field: "trap_class",
        reason: "process-per-call adapter cannot classify the trapping instance",
      },
    )
  }
  if shape.shape == @gcprofile.GC_RUN_SHAPE_CONTROL_FLOW {
    incomparable.push(
      @gcprofile.GcRunIncomparable::{
        engine: "static",
        field: "bound",
        reason: "shape " +
          shape.shape +
          " (" +
          shape.shape_reason +
          "): no static upper bound is claimed",
      },
    )
  }
  let report = @gcprofile.gc_run_report_build(
    shape,
    opts.args,
    budget,
    budget_explicit,
    @cert.sha256_hex(original),
    @cert.sha256_hex(metered),
    check.erased_sha256,
    check.erased_bytes_equal,
    check.status,
    engines,
    incomparable,
  )
  let text = report.to_json()
  let to_stdout = match opts.output {
    Some("-") => true
    _ => false
  }
  match opts.output {
    Some(path) if path != "-" => {
      if !write_text_atomic(path, text) {
        eprintln("cannot write the GC run report")
        return 2
      }
      if opts.json {
        println(text)
      } else {
        print_gc_run_summary(report)
      }
    }
    _ =>
      if opts.json || to_stdout {
        println(text)
      } else {
        print_gc_run_summary(report)
      }
  }
  match report.status {
    "failed" => 1
    "not-executed" => 3
    _ => 0
  }
}

///|
/// 在 V8 上执行一次并构造观测。`budget < 0` 表示不设置预算，
/// 使用模块自带的 `G_FUEL` 初值。
async fn gc_run_v8_side(
  bytes : Bytes,
  export_name : String,
  args : Array[String],
  budget : Int64,
  require_budget : Bool,
) -> (@gcprofile.GcRunSide, String) {
  let (code, text) = run_v8_exec(
    bytes,
    export_name,
    args,
    budget,
    Some(@gcprofile.GC_INSTRUMENT_START_FUEL),
    None,
    None,
    None,
    false,
  )
  if code != 0 {
    return (
      @gcprofile.gc_run_side_not_executed("node exited " + code.to_string()),
      "unknown",
    )
  }
  let version = extract_scalar(text, "engineVersion")
  let ok = json_get_bool(text, "ok").unwrap_or(false)
  if !ok {
    let error = match json_get_string(text, "error") {
      Some(value) => value
      None => "v8 executor error"
    }
    return (@gcprofile.gc_run_side_not_executed(error), version)
  }
  if require_budget && !json_get_bool(text, "budgetSet").unwrap_or(false) {
    return (
      @gcprofile.gc_run_side_not_executed(
        "budget was requested but the executor did not set it",
      ),
      version,
    )
  }
  let trapped = json_get_bool(text, "trapped").unwrap_or(false)
  let error = match json_get_string(text, "error") {
    Some(value) => value
    None => ""
  }
  let side = @gcprofile.gc_run_side_observed(
    extract_scalar(text, "class"),
    trapped,
    extract_scalar(text, "result"),
    gc_run_printed(text),
    extract_scalar(text, "status"),
    extract_scalar(text, "fuelBefore"),
    extract_scalar(text, "fuel"),
    error,
  )
  (side, version)
}

///|
/// 在 wasm5（进程级）上执行一次并构造观测。账本与状态不可得。
async fn gc_run_wasm5_side(
  bytes : Bytes,
  export_name : String,
  args : Array[String],
) -> (@gcprofile.GcRunSide, String) {
  let exe = match @env.get_env_var("LIWENFUEL_WASM5") {
    Some(value) => value
    None =>
      return (
        @gcprofile.gc_run_side_not_executed(
          "engine not configured: set LIWENFUEL_WASM5",
        ),
        "unknown",
      )
  }
  let stage_dir = make_stage_dir("liwenfuel-gcrun")
  if stage_dir == "" {
    return (
      @gcprofile.gc_run_side_not_executed(
        "cannot stage the module for wasm5: no unique temporary directory",
      ),
      "unknown",
    )
  }
  let staged = stage_dir + "/module.wasm"
  if !write_output_atomic(staged, bytes, permission=0o600) {
    drop_file(staged)
    drop_stage_dir(stage_dir)
    return (
      @gcprofile.gc_run_side_not_executed(
        "cannot write the staged module for wasm5",
      ),
      "unknown",
    )
  }
  let eng = @engine.ProcessEngine::new(exe)
  let obs = eng.invoke_classified(staged, export_name, args)
  drop_file(staged)
  drop_stage_dir(stage_dir)
  let version = eng.info().version
  let class_name = obs.class.name()
  let trimmed = gc_run_trim(obs.stdout)
  let completed = class_name == "completed"
  let result = if completed && trimmed != "" { trimmed } else { "null" }
  let side = @gcprofile.gc_run_side_observed(
    class_name, !completed, result, trimmed, "null", "null", "null", "",
  )
  (side, version)
}

///|
/// 把 `gc-restricted-1` 遗留包的形状结果转换为现行运行报告类型。
fn gc_run_shape_from_legacy(
  shape : @gcprofile_legacy.GcRunShape,
) -> @gcprofile.GcRunShape {
  {
    export_name: shape.export_name,
    func_index: shape.func_index,
    body_index: shape.body_index,
    shape: shape.shape,
    shape_reason: shape.shape_reason,
    body_count: shape.body_count,
    site_count: shape.site_count,
    static_cost_total: shape.static_cost_total,
    expected_charge: shape.expected_charge,
    bound_kind: shape.bound_kind,
    bound: shape.bound,
    reachable_body_count: shape.reachable_body_count,
    reachable_site_count: shape.reachable_site_count,
    call_edge_count: shape.call_edge_count,
    max_body_executions: shape.max_body_executions,
    control_flow_opcodes: shape.control_flow_opcodes,
  }
}

///|
/// 去掉首尾空白。
fn gc_run_trim(s : String) -> String {
  let mut start = 0
  let mut end = s.length()
  while start < end && gc_run_ws(s[start].to_int()) {
    start = start + 1
  }
  while end > start && gc_run_ws(s[end - 1].to_int()) {
    end = end - 1
  }
  s[start:end].to_owned()
}

///|
fn gc_run_ws(c : Int) -> Bool {
  c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D
}

///|
/// 人类可读摘要。
fn print_gc_run_summary(report : @gcprofile.GcRunReport) -> Unit {
  println("gc-run: " + report.status + " (" + report.profile_version + ")")
  println(
    "  export=" +
    report.export_name +
    " shape=" +
    report.shape +
    " (" +
    report.shape_reason +
    ")" +
    " reachable=" +
    report.reachable_body_count.to_string() +
    "/" +
    report.reachable_site_count.to_string() +
    "/" +
    report.call_edge_count.to_string() +
    "/" +
    report.max_body_executions.to_string() +
    " sites=" +
    report.site_count.to_string() +
    " static_cost_total=" +
    report.static_cost_total.to_string() +
    " expected_charge=" +
    report.expected_charge.to_string(),
  )
  println(
    "  budget=" +
    report.budget.to_string() +
    (if report.budget_explicit {
      " (explicit)"
    } else {
      " (instrument start_fuel)"
    }),
  )
  if report.bound_kind == @gcprofile.GC_RUN_BOUND_NONE {
    println("  bound: none")
  } else {
    println(
      "  bound: " + report.bound_kind + " = " + report.bound.to_string(),
    )
  }
  for engine in report.engines {
    println(
      "  " +
      engine.engine +
      " " +
      engine.engine_version +
      ": original " +
      gc_run_side_text(engine.original) +
      "; metered " +
      gc_run_side_text(engine.metered) +
      "; charged=" +
      engine.metered.charged_text() +
      " -> " +
      engine.assessment,
    )
    for mismatch in engine.mismatches {
      println("    mismatch: " + mismatch)
    }
    for difference in engine.expected_differences {
      println("    expected: " + difference)
    }
  }
  for item in report.incomparable {
    println(
      "  not comparable: " +
      item.engine +
      "." +
      item.field +
      " (" +
      item.reason +
      ")",
    )
  }
  println("  run_sha256=" + report.run_sha256)
}

///|
fn gc_run_side_text(side : @gcprofile.GcRunSide) -> String {
  let trapped = if side.trapped { "/trapped" } else { "" }
  side.class_name + trapped + " result=" + side.result + " printed=" + side.printed
}

///|
/// 从 V8 输出还原打印流的原始字节。执行器以十六进制 UTF-8 传输打印流，
/// 避免 JSON 字符串转义把控制字符或引号混入 `result` 的单字段编码。
fn gc_run_printed(text : String) -> String {
  let hex = extract_scalar(text, "printed_hex")
  if hex == "null" || hex.length() % 2 != 0 {
    return "null"
  }
  let out : Array[Byte] = []
  let mut i = 0
  let mut valid = true
  while i + 1 < hex.length() {
    let hi = gc_run_hex_digit(hex[i])
    let lo = gc_run_hex_digit(hex[i + 1])
    if hi < 0 || lo < 0 {
      valid = false
      break
    }
    out.push((hi * 16 + lo).to_byte())
    i = i + 2
  }
  if !valid {
    "null"
  } else {
    @utf8.decode_lossy(Bytes::from_array(out))
  }
}

///|
fn gc_run_hex_digit(c : UInt16) -> Int {
  let code = c.to_int()
  if code >= 0x30 && code <= 0x39 {
    code - 0x30
  } else if code >= 0x61 && code <= 0x66 {
    code - 0x61 + 10
  } else if code >= 0x41 && code <= 0x46 {
    code - 0x41 + 10
  } else {
    -1
  }
}
