# Wasm-GC 与 Component Model Feature Profiles

本文件落实近期规划 §4.7 的近期边界。为便于跟踪，本文件将近期规划中的阶段定义为：

- GC Phase A：Core Module 的受限 Wasm-GC 子集。
- Phase B（近期规划）：Canonical ABI 生成物中的 Core 指令计量。
- Component C0–C5（近期规划的 Phase C）：Component 容器、WIT Contract、单层跨组件 invocation 预算、组件级收据与 Future/Stream 续体预算原型。

这里的 Phase B 是 Canonical ABI 阶段，不是远期规划 §3 的 GC Phase B；远期规划中的 GC 阶段写作 “GC Phase A/B”，组件阶段写作 “Component C0–C5”。这是阶段命名，不表示实现已经发生。功能状态分为**支持**、**不支持**、**实验原型**；验证状态分为**已验证**、**未验证**。实验原型表示存在可运行实现，但不进入支持等级。“已验证拒绝”只证明 fail-closed 行为正确，不表示该特性已受支持。

## 1 当前特性矩阵

| 特性 | 功能状态 | 验证状态 | 当前行为与证据 |
| --- | --- | --- | --- |
| LFS-1 Core Module 子集 | 支持 | 部分已验证 | 范围见 `docs/LFS-1.md` §4.10；四后端检查、官方套件、语料和外部 Validator 覆盖已执行部分；引用类型条件分支 `br_on_null` / `br_on_non_null` 的分段、Bound 与逐路径燃料由 `script/ref_control_test.py` 覆盖 |
| Wasm-GC 指令前缀 `0xFB`（默认 Profile） | 不支持 | 已验证拒绝 | `gc-restricted-0` 列出 31 条标准子操作码；`gc-admit` 按助记符返回 `LF-E002` 与绝对偏移；`src/wasm/roundtrip_test.mbt` 断言 `LF-E002` |
| Wasm-GC 四条转换指令（`gc-restricted-1`） | 实验原型：特性层分析准入与静态插桩 | 部分已验证 | `ref.test`、`ref.test null`、`ref.cast`、`ref.cast null` 在 `func` / `extern` 堆类型上返回 `accepted-analysis`；独立的 `gc-cost-v1` 为四条指令登记静态规则，清单、计量计划及两份独立检查均绑定该 Profile；默认 Profile 仍拒绝同一模块；不检查栈类型、不签发收据。C3 的 `gc-instrument` 在每条站点前插入 S-EAGER 静态预扣片段并追加 `gc-metering-layout-v1`，`gc-erase` 删除两者，`gc-check-instrument` 用第二实现重建站点并要求擦除后逐字节等于原模块；篡改片段金额、布局导出或报告字段均退出 3，非规范编码与 Profile 外构造退出 2；`script/gc_phase_c_test.py` 142/142、`script/gc_phase_c2_test.py` 201/201、`script/gc_phase_c3_test.py` 117/117 项通过，后者的 18 个插桩/擦除模块与 `wasm-tools validate` 一致。C4 的 `gc-run` 在 V8 同实例上核对语义、燃料账本与 Trap 分类：直线型模块的完成扣费必须等于被调函数体的静态成本，Trap 记账 `precharge_on_trap`，预算低于静态扣费的耗尽记为 `expected-difference`；wasm5 只比较语义，账本/状态/Trap 分类列入不可比较项；`script/gc_phase_c4_test.py` 106/106 项通过，5 个夹具的 10 个模块与 `wasm-tools validate` 一致。C5 的 `gc-run` 发布 `gc-run-report-v2` 与 `shape_reason`，把形状从 `flat` 扩展为 `flat` / `call-graph` / `control-flow`：无环直接调用图按每个函数体的执行次数加权求和，共享被调函数体按入边累加；当时的可达函数体分支、间接调用、导入调用与调用环不声明上界；`script/gc_phase_c5_test.py` 134/134 项通过，8 个夹具的 16 个模块与 `wasm-tools validate` 一致。C6 的 `gc-run` 增加 `branch-graph` 形状与 `branch-upper-bound` 上界：无回边的 `block`/`loop`/`if`/`else`/`br`/`br_if`/`br_table`/`return` 结构按每个函数体取最大分支路径成本，再按直接调用边加权；`br_if` 回边、间接调用与调用环仍记为 `control-flow`/`loop-cycle`、`indirect-call` 与不声明上界；`script/gc_phase_c6_test.py` 162/162 项通过，9 个夹具的 18 个模块与 `wasm-tools validate` 一致。C7 在 C6 分支图上识别规范递减计数器循环：`i32.const C; local.set L; loop … local.get L; i32.const 1; i32.sub; local.tee L; br_if 0`，C ≥ 1 时循环体执行 C 次，上界按迭代次数乘以循环体最大值；嵌套有界循环递归相乘；循环体内的直接调用、额外计数器写入、零次初值与其它回边仍记为 `control-flow`/`loop-cycle`；`script/gc_phase_c7_test.py` 106/106 项通过，5 个夹具的 10 个模块与 `wasm-tools validate` 一致。C8 再把规范循环扩展到 i64 计数器与 i32/i64 的常量上界递增形状：i64 递减使用 `i64.eqz; i32.eqz` 产生条件，i32/i64 递增使用 `lt_u` 比较；循环体执行 C 次，上界按迭代次数乘以每轮最大值，混合嵌套递归相乘；零上界、有符号比较、非单位步长与计数器类型不匹配仍记为 `control-flow`/`loop-cycle`；`script/gc_phase_c8_test.py` 153/153 项通过，9 个夹具的 18 个模块与 `wasm-tools validate` 一致。C9 在单一本地 funcref 表、全部活动索引式元素段、无 start 节、表未导出且无表写入时，把元素段函数集合作为每个 `call_indirect` 的调用边加入无环调用图；全部目标集是保守上界，完成扣费只要求不超过 `reachable-call-upper-bound`；被动/声明/表达式元素段、可增长或导入表与导入目标仍记为 `control-flow`，循环内可枚举间接调用按 C11 加权；`script/gc_phase_c9_test.py` 118/118 项通过，8 个夹具的 16 个模块与 `wasm-tools validate` 一致。C10 在规范循环上允许非单位常量步长：递减要求 `C % S == 0` 并按 `C/S` 迭代，递增按 `ceil(C/S)` 迭代；循环内直接调用按外侧各层迭代次数的乘积作为边权重计入目标体执行次数，`max_body_executions` 报告加权次数；局部计数的单次入口直线段赋值自 C14 起可界，不整除或零步长仍记为 `control-flow`/`loop-cycle`；`script/gc_phase_c10_test.py` 168/168 项通过，9 个夹具的 18 个模块与 `wasm-tools validate` 一致。C11 把直接 `return_call` 与可枚举 `return_call_indirect` 加入调用图，允许目标可枚举的 `call_indirect` 位于规范循环内按迭代次数加权；`call_ref`/`return_call_ref`、循环内 `return_call_indirect`、不可枚举的循环内间接调用与调用环仍不声明上界；两个引擎都执行尾调用夹具；`script/gc_phase_c11_test.py` 195/195 项通过，10 个夹具的 20 个模块与 `wasm-tools validate` 一致。C12 允许导出函数自身体内未写入的 i32 参数在该次 `--arg` 调用下充当规范 i32 递减初值或递增上界，被调函数体仍无已知参数；`script/gc_phase_c12_test.py` 109/109 项通过，5 个夹具的 10 个模块与 `wasm-tools validate` 一致。C13 把直接调用点的常量、调用方已知 i32 参数或已知局部传播给恰有一个 i32 参数且不可被间接进入的被调函数体；`script/gc_phase_c13_test.py` 191/191 项通过，10 个夹具的 20 个模块与 `wasm-tools validate` 一致。C14 允许入口直线段中赋值一次的 i32 局部作为规范递减初值或递增上界，参数被写入、局部多次写入或赋值位于控制流之后时仍不声明上界；`script/gc_phase_c14_test.py` 189/189 项通过，10 个夹具的 20 个模块与 `wasm-tools validate` 一致。C15 允许同一已知局部作为直接调用实参，全部可达调用点同值并经单 i32 参数被调函数传播；C16 再允许 `local.tee` 写入入口直线段已知局部或直接作为调用实参，链式 tee 透传同一已知值；C17 允许不同调用点传入多个已知值，对被调叶函数逐个值求最大成本并取最大者；`script/gc_phase_c15_test.py` 183/183 项通过，10 个夹具的 20 个模块与 `wasm-tools validate` 一致，`script/gc_phase_c16_test.py` 217/217 项通过，12 个夹具的 24 个模块与 `wasm-tools validate` 一致，`script/gc_phase_c17_test.py` 169/169 项通过，9 个夹具的 18 个模块与 `wasm-tools validate` 一致 |
| GC 类型形式、GC 堆类型、异常处理（tag import/section/export） | 不支持 | 已验证拒绝 | `gc-restricted-0` 列出 7 种类型形式与 10 种 GC 抽象堆类型；类型、导入、全局、表、元素段与 `ref.null` 立即数均 fail-closed；`src/wasm/roundtrip_test.mbt` 的 D09 用例覆盖 tag import；分析扫描器把 tag 节与 tag 导出统一归入 `LF-E002` |
| Component 二进制容器 | 不支持 | 已验证拒绝 | 标准 Component header 在 `inspect`、`bound`、`instrument` 均返回退出码 2 与 `LF-E002 component model` |
| Canonical ABI 生成物的函数级归属（C1） | 实验原型 | 部分已验证 | `abi-meter` 消费外部 `canonical-abi-map-v1` 标注，对已插桩、验证的 guest Core 模块按业务/lift/lower/分配/post-return 分账；只覆盖静态预扣费，不解析 WIT 或组件，不折算运行期动态成本 |
| WIT Contract 摘要（C0） | 实验原型 | 部分已验证 | `contract-id` 对规范化 WIT 描述求稳定 SHA-256；不解析 WIT、不绑定组件制品 |
| Canonical ABI 调用边界检查点（C2） | 实验原型 | 部分已验证 | `abi-boundary` 沿直接调用计算导出可达函数，要求 C1 标注完整、拒绝可达间接调用并核对预算覆盖静态预扣费；invocation id 只做静态绑定，不观测运行期参数/返回 |
| 跨组件 Invocation Budget Context（C3） | 实验原型 | 部分已验证 | `run-context` 经宿主桥接在 V8 同一进程内把外层剩余余额传给内层并写回结算余额；CT-301–CT-305 检查预算链、帧关闭、终止位置、归属守恒和账本完整性；只支持单层内层调用，不覆盖 Future/Stream、组件图连线或组件收据 |
| 组件级收据与独立验证（C4） | 实验原型 | 部分已验证 | `component-receipt` 绑定 C0 契约摘要、Canonical ABI 版本、组件制品摘要、两套 original-bound Core 收据与导入/导出接线；`check-component-receipt` 从制品重算并逐字段比对；组件二进制只校验 8 字节头并做摘要，不解析组件图或 Canonical ABI 选项 |
| Future/Stream 续体预算传播（C5） | 实验原型 | 部分已验证 | `run-future` 让外层 start、内层多次 poll 和外层 resume 共享同一预算；`run-stream` 让外层 start 和重复 poll 共享预算，poll 返回 0 待定、1 交付一项、2 关闭；两条路径的待定轮询之间都记录 0 燃料宿主等待，轮询与恢复按 `cost-v1` 计费；CV-501–CV-507 与 SV-601–SV-607 分别检查预算链、帧关闭、唯一就绪/关闭、守恒、等待计费、宿主取消因果和释放唯一性；`run-future` 和 `run-stream` 都支持按待定轮询计数取消并在终帧后释放一次，只支持单续体、单流、单层，多流与 guest 内部取消仍未覆盖 |

Core 子集中的支持结论不等价于完整 WebAssembly 规范支持。SIMD、原子与线程、异常处理、多内存、memory64 和扩展常量表达式仍按 `docs/LFS-1.md` §4.10 拒绝。

## 2 GC Phase A：受限 Wasm-GC Core 子集

| 字段 | 内容 |
| --- | --- |
| 目标 | 只定义后续可实现的 GC Core 指令、类型和验证子集，不扩展 Component 容器 |
| 当前状态 | 关闭目录已定义：`gc-restricted-0`，状态 `defined-unsupported`，支持指令与支持类型均为空，成本规则为 `gc-cost-v0` 评估中；另有分析准入 Profile `gc-restricted-1`，状态 `defined-analysis`，只放行四条 `func` / `extern` 转换指令，并绑定独立分析成本身份 `gc-cost-v1`（`defined-analysis`）；两者 `receipt_ready_rules=0`；C4 已发布 `gc-run-report-v1` 运行期差分，只在直线型模块上声明静态上界；C5 发布 `gc-run-report-v2`，把上界扩展到无环直接调用图并记录形状原因与可达调用图计数；C6 在同一报告增加 `branch-graph` 与 `branch-upper-bound`，为无环结构化分支发布逐函数体最大分支路径加权上界；C7 为规范递减计数器循环增加 `bounded-loop` 原因，按迭代次数乘以循环体最大值；C8 扩展为 i32/i64 递减与 i32/i64 递增循环族，同样绑定 `bounded-loop` 与 `branch-upper-bound`；C9 把可枚举 funcref 表的 `call_indirect` 目标集加入无环调用图并发布 `reachable-call-upper-bound`；C10 支持非单位常量步长与循环内直接调用的边权重，仍绑定 `bounded-loop` 与 `branch-upper-bound`；C11 把直接尾调用与可枚举 `return_call_indirect` 加入调用图，并允许循环内可枚举间接调用按迭代次数加权，仍使用 `reachable-call-cost`/`reachable-call-upper-bound` 或 `bounded-loop`/`branch-upper-bound`；C12 允许导出函数自身的未写入 i32 参数在该次 `--arg` 调用下作为规范循环初值或递增上界，仍使用 `bounded-loop`/`branch-upper-bound`；C13 把直接调用点的常量或调用方已知 i32 参数传播给单 i32 参数被调函数，仍使用 `bounded-loop`/`branch-upper-bound`；C14 允许入口直线段单次赋值的 i32 局部作为规范循环初值或递增上界，仍使用 `bounded-loop`/`branch-upper-bound`；C15 把同一已知局部作为直接调用实参，仍使用 `bounded-loop`/`branch-upper-bound` |
| 已验证 | 31 条标准 GC 指令、7 种 GC 类型形式、10 种 GC 抽象堆类型全部拒绝；五条模块形状不变量分别在类型、导入、全局、表、元素段、函数局部与函数体中检查；`gc-admit` 对 GC 构造返回 `LF-E002` 与模块绝对偏移，不退化为 `LF-E001`；`gc-type-graph` 重建 rec group、subtype、func/struct/array 与字段结构，`gc-inventory` 逐条记录代码节 GC 指令与立即数，并验证分支标签界内与 `else`/`end` 配对，两者都报告绝对偏移与独立摘要；`gc-cost` 发布 31 条评估成本规则，来源/单位/零长度/溢出/Trap 先后固定，`receipt_ready_rules=0`；`gc-check-cost` 用第二份独立登记的规则表重建规范文本与摘要，并可用 `--cost` 复核已发布模型的计数、账本与逐条规则；`gc-metering-plan` 把清单绑定到规则，区分静态预扣、立即数预扣与运行期扣费，真实 wasm-gc 模块得到 31 静态 + 1 立即数 + 4 运行期站点；`gc-check-plan` 用独立第二实现重建站点与规则绑定，真实模块 36 个站点全部一致，并可用 `--plan` 复核已发布计划的摘要、模块、Profile 与成本模型绑定；`gc-check-inventory` 用第二实现复核 36 条指令、41 个立即数与绝对偏移，并可用 `--inventory` 核对已发布清单的摘要与模块绑定；`gc-check-graph` 复核 22 个类型、8 个字段与首个 GC 偏移，并可用 `--graph` 核对已发布结构图的摘要与模块绑定；`gc-type-check` 检查类型索引界内、supertype 数量/种类/final、字段子类型（结构体按前缀扩展、数组精确比较）、函数签名、GC 指令类型操作数、默认存储（`struct.new_default`/`array.new_default`）、字段访问的 packed 模式与可变性（含 `array.copy` 目标元素可变性）、Core 指令类型操作数（含 `call_ref`/`return_call_ref`）、`array.copy` 源/目标元素子类型（含声明 supertype、抽象堆类型方向、空值方向与结构等价）、`br_on_cast`/`br_on_cast_fail` 源/目标引用类型兼容（含 rec group 长度/成员位置、final 与 supertype 列表的结构等价）、`array.new_data`/`array.new_elem` 的段索引界内、数值/引用存储匹配与元素段声明类型兼容、具体类型引用不越过所属 rec group 的末端（普通类型视为长度 1 的隐式组）、间接调用表索引与表元素类型兼容、`table.get`/`set`/`grow`/`size`/`fill`/`init`/`copy` 与 `elem.drop` 的表/元素段索引与元素类型兼容、定义表默认值（非空元素类型需 `0x40` 初始化表达式）、活动元素段目标表与声明类型（表索引界内且段类型 <: 表元素类型，索引式非空 `(ref func)`、表达式段可空、被动段跳过）/`ref.func` 的函数索引界内与导出、元素段、全局/表初始化表达式声明（元素表达式与全局/表初始化的 `ref.func` 声明其目标，start 不声明）、模块形状类型引用、表/内存 limits 最小值/最大值顺序（min/max 为任意 u32，按无符号语义比较）与 32 位内存 65536 页上限二十条规则，真实模块给出 `valid`（22 个类型、0 条 supertype 边、13 个具体引用、43 个指令类型操作数、28 个模块形状类型引用），并把栈上的运行期类型检查列为排除项；`gc-check-type` 用第二类型节解析器、独立代码扫描与独立模块形状扫描复查同一组规则，真实模块 `verified`，第二摘要 `a3f267…a7d75`，并可用 `--type-check` 核对已发布报告的摘要与模块/Profile/计数绑定；与 `wasm-tools validate` 的 324 模块差分中 145 个 `invalid` 与 59 个解析拒绝全部一致，112 个双方接受（含表 limits 到 `0xFFFFFFFF` 的合法模块、无符号 min>max 的拒绝与填充 limits flags 的拒绝）；另有 8 个按未支持特性拒绝的模块，其中 6 个外部同样拒绝，table64 与 import groups 2 个外部接受；Profile、成本模型、结构图、清单、计划与检查摘要均可重算；C3 的 `gc-instrument` 只接受 `gc-restricted-1` 与规范编码，8 个正例模块与四站点夹具完成插桩、擦除与第二实现复核，擦除结果逐字节等于原模块，插桩摘要绑定原模块、成本模型与 `gc-metering-layout-v1`（`28729867…d572e`），单站点夹具插桩摘要 `ffabdfa6…85e987`、报告摘要 `e7886103…49a4a9` 固定，18 个插桩/擦除模块被 `wasm-tools validate` 接受，篡改片段金额/布局导出/报告字段/报告摘要均退出 3，零站点/非规范编码/保留导出名/Profile 外构造退出 2；C4 的 `gc-run` 先要求 `gc-check-instrument` 复核通过，再在 V8 同实例上核对完成扣费等于被调函数体静态成本（四站点夹具 8、双函数体夹具 2/4）与 Trap 前扣费，`--fuel 1` 得到 `expected-difference`，分支夹具声明上界 2（`if` 取较重分支），wasm5 只比较语义并列出三项不可比较字段，10 个夹具模块与 `wasm-tools validate` 一致，真实 `probe.wasm` 按 `LF-E002` 被拒并记为 C4 阻塞项；C5 的形状扫描区分 `flat`、`call-graph` 与 `control-flow`，直接调用链扣费 4、共享被调函数体按两条入边扣费 8、不可达函数体的分支不影响可达调用图上界，调用链预算 1 得到 `expected-difference`，16 个夹具模块与 `wasm-tools validate` 一致；C6 增加 `branch-graph`，`if` 与 `if/else` 上界 2、`block` 与单次 `loop` 上界 2、`br_if` 回边得到 `control-flow`/`loop-cycle`、间接调用得到 `indirect-call`、分支加直接调用扣费 4 上界 4，18 个夹具模块与 `wasm-tools validate` 一致；C7 的三次递减循环扣费 6 上界 6、单次递减循环扣费 2 上界 2、两层 2×2 递减循环扣费 8 上界 8，非规范回边仍为 `loop-cycle`，10 个夹具模块与 `wasm-tools validate` 一致；C8 的 i32/i64 递减与递增循环扣费 6 上界 6、混合嵌套 2×2 扣费 8 上界 8，零上界与有符号比较仍为 `loop-cycle`，18 个夹具模块与 `wasm-tools validate` 一致；C9 的双目标表声明 `reachable-call-upper-bound` 6 而实扣 2、双站点上界 12 而扣 6，16 个模块与 `wasm-tools validate` 一致；C10 的步长二递减与递增各扣 6 上界 6、循环内调用与嵌套调用扣 12/16 上界相同、被调循环扣 12 上界 12，入口直线段单次赋值的局部计数自 C14 起得上界 10、扣费 10，18 个模块与 `wasm-tools validate` 一致；C11 的循环内可枚举间接调用声明上界 16/16/28 而扣费 8/12/16，直接尾调用扣 4 上界 4，循环内尾调用扣 4 上界 8，可枚举 `return_call_indirect` 扣 2 上界 6，循环内 `return_call_indirect` 与导入尾目标仍为 `loop-cycle`/`import-call`，20 个模块与 `wasm-tools validate` 一致；C12 的参数递减与参数递增都得上界 6、扣费 6，一次迭代边界得上界 2、扣费 2，被写入参数保持 `loop-cycle` 而扣费 14，C11 回归上界 16、扣费 8，10 个模块与 `wasm-tools validate` 一致；C13 的常量实参传播使被调递减/递增循环都上界 8、扣费 8，同值双调用点上界 14、扣费 14，异值双调用点自 C17 起得上界 14、扣费 12，导出目标、双参数与未知局部保持 `loop-cycle`，根参数转发上界 8，尾调用上界 6，被写入调用方参数保持 `loop-cycle`，20 个模块与 `wasm-tools validate` 一致；C14 的根局部初值与递增上界都得 6、扣 6，根参数复制到局部后仍得 6，被调函数复制传播参数后递增/递减都得 8、扣 8，多次写入、控制流后赋值与被写入参数复制保持 `loop-cycle`，20 个模块与 `wasm-tools validate` 一致；C15 的根局部实参上界 8、扣 8，根参数复制局部实参上界 8，同值双调用点上界 14、扣 14，异值局部自 C17 起得上界 14、扣 12，两次写入、控制流后赋值、零值局部与导出目标保持 `loop-cycle`，尾调用局部实参上界 6，三函数局部复制链上界 8、可达函数体 3，20 个模块与 `wasm-tools validate` 一致；C16 的 tee 常量实参、tee 局部实参与链式 tee 都得 8、扣 8，同值双 tee 调用点上界 14、扣 14，异值 tee 自 C17 起得上界 14、扣 12，双写/控制流后/零值 tee 局部与导出 tee 目标保持 `loop-cycle`，tee 循环初值与根参数 tee 复制都得上界 6、扣 6，尾调用 tee 上界 6，24 个模块与 `wasm-tools validate` 一致；C17 的两个与三个异值常量调用点得上界 14/26、扣 12/20，递增被调、异值局部与异值 tee 都得 14、扣 12，同值调用点保持 14/14，混合未知实参、含调用的被调函数与非规范有符号循环保持 `loop-cycle`，18 个模块与 `wasm-tools validate` 一致 |
| 未验证 | 栈上的运行期类型检查（`stack-type-validity`）、成本校准与收据、多参数被调函数、异值调用点或表达式实参、不整除或零步长、多个回边的带回边循环、不可枚举的循环内间接调用、`call_ref`/`return_call_ref` 的运行期目标、循环内 `return_call_indirect`、不可枚举目标表的间接调用、可枚举目标表中的导入目标或调用环的运行期上界、真实 MoonBit wasm-gc 产物的运行期覆盖（`probe.wasm` 含 `struct`/`array` 构造，按 `LF-E002` 拒绝）；C3 的插桩只插入静态预扣片段并证明擦除等价与站点/规则绑定，C4–C15 的差分只覆盖四指令 Profile 内的转换指令夹具，不检查栈类型、不签发收据，也不表示 `gc-restricted-1` 模块获得支持；结构图、类型检查、成本模型、计量计划、插桩检查与运行期差分不改变准入 |
| 晋级门槛 | 在现有封闭目录与正负向量上逐层实现解码、成本、插桩、原始模块绑定和外部差分；每层独立验收并发布新的 Profile 身份。Phase C 的 C1（特性层准入）已冻结为 `gc-phase-c-baseline-1`，C2（成本规则、清单与计划）已冻结为 `gc-phase-c2-baseline-1`，C3（插桩、布局、擦除等价与独立复核）已冻结为 `gc-phase-c3-baseline-1`，C4（运行期差分与直线型上界）已冻结为 `gc-phase-c4-baseline-1`，C5（无环调用图上界与形状原因）已冻结为 `gc-phase-c5-baseline-1`，C6（无环结构化分支上界）已冻结为 `gc-phase-c6-baseline-1`，C7（规范递减循环上界）已冻结为 `gc-phase-c7-baseline-1`，C8（i32/i64 递减与递增循环族）已冻结为 `gc-phase-c8-baseline-1`，C9（可枚举目标的间接调用上界）已冻结为 `gc-phase-c9-baseline-1`，C10（非单位常量步长与循环内调用边权重）已冻结为 `gc-phase-c10-baseline-1`，C11（尾调用与循环内可枚举间接调用）已冻结为 `gc-phase-c11-baseline-1`，C12（导出函数参数的循环初值与递增上界）已冻结为 `gc-phase-c12-baseline-1`，C13（直接调用点实参向单 i32 参数被调函数的传播）已冻结为 `gc-phase-c13-baseline-1`，C14（入口直线段单次赋值 i32 局部的循环初值与递增上界）已冻结为 `gc-phase-c14-baseline-1`，C15（已知局部作为直接调用实参）已冻结为 `gc-phase-c15-baseline-1`；四条转换指令仍不签发收据 |
| 成本身份 | `gc-cost-v0` 是独立评估身份，不进入 `cost-v1` 的 `rule_sha256`；成本规则启用前必须完成校准并发布新的收据身份，不得静默改变 `cost-v1` |

Profile 文本、准入状态、Schema 与逐项检查见 `docs/GC-PROFILE.md`。

## 3 Phase B（近期规划）：Canonical ABI 生成物计量

| 字段 | 内容 |
| --- | --- |
| 目标 | 计量 WIT 工具链生成的 lift/lower Core 指令，不另建组件成本货币 |
| 当前状态 | C1 实验原型：`abi-meter` 按外部函数标注把预扣费分成业务与 ABI 账本；不解析 WIT/Component，未接入真实 `record`/`string` 绑定生成物 |
| 已验证 | 四函数 guest 形状（分配器、lower、业务、post-return）完成插桩、`original-bound` 验证与分账；契约、原件、插桩件、规则与证书身份绑定，44 项正反例通过 |
| 未验证 | 真实 WIT 工具链生成的 `record`、`string`、`list`、`variant`、`result` glue 覆盖；运行期动态复制成本归属；标注本身正确性 |
| 晋级门槛 | 固定 WIT 与生成工具版本，公开生成物原始摘要，完成构建、分析、插桩、验证、执行和外部参考计数 |
| 信任边界 | Host 内部分配、调度与等待时间不计入确定性燃料；生成的 Core 指令按实际 `cost-v1` 计费 |

## 4 Component C0–C5：组件与 invocation 预算

| 字段 | 内容 |
| --- | --- |
| 目标 | Component 边界只增加调用点和预算上下文，不重置预算 |
| 当前状态 | C0 契约身份、C1 函数级归属、C2 静态边界检查点、C3 单层宿主预算上下文、C4 单层组件收据与 C5 单续体/单流预算传播原型已实现；Component 容器仍不支持，header 返回 `LF-E002` |
| 已验证 | Component 不是 Core Module，公开 CLI 不会把它当普通模块继续处理；`contract-id` 的输入顺序/空白不变量由本地测试覆盖；C2 对可达归属缺失、可达间接调用和预算不足 fail-closed；C3 在嵌套耗尽、零预算、内层/外层 trap 和两次嵌套调用上核对预算链与帧归属；C4 对组件制品、契约、模块、证书或接线的替换与改写逐项拒绝，第三方可从规范编码重算收据摘要；C5 在完成、精确预算、三段耗尽、零预算、三阶段 trap、轮询上限、非法轮询状态、宿主取消和终帧释放上核对预算链、唯一就绪轮询、一次恢复、取消因果、释放唯一性与等待计费；Stream 在完成、精确预算、关闭轮询耗尽、首轮耗尽、零预算、立即关闭、两阶段 trap、轮询上限、非法轮询结果、宿主取消和终帧释放上核对预算链、唯一关闭、项计数、取消因果、释放唯一性与等待计费 |
| 未验证 | WIT 解析、Canonical ABI 选项语义、运行期参数/返回观测、多层嵌套、多流、guest 内部取消与续体迁移、真实组件图连线、组件二进制内部结构、宿主调度与等待成本归属 |
| 晋级门槛 | 先完成 Phase B（近期规划，Canonical ABI），再实现 invocation 上下文；A→B 调用共享预算，耗尽在边界可观察且可分类 |
| 身份边界 | `rule_sha256` 仍只描述 Core 成本；contract 摘要与 ABI 版本使用另一组身份 |

## 5 DOC-16 技术评审结论

本文件已对照 `doc/DOC-16 组件层计量设计基线.md` 核对以下边界；这是代码侧技术评审，不记录外部批准或合作结论。

1. 计量层留在 Core 指令和 Canonical ABI glue，不把 WIT 类型变成第二套成本表。
2. 组件边界不重新给满预算；invocation 的剩余燃料必须沿调用传播。
3. `rule_sha256`、contract 摘要和 Canonical ABI 版本分层绑定，不修改当前 `cost-v1` 身份。
4. Host 函数内部工作、分配器物理内存、调度与等待时间不进入确定性燃料。
5. DOC-16 阶段 2 是 Canonical ABI 可运行证据的分水岭；当前未达到该阶段。阶段 3 的单层宿主预算上下文与阶段 4 的单层组件收据已实现原型；阶段 4 仍不重建组件图或校验 Canonical ABI 选项。C5 按异步扩展单独发布 Profile，单续体原型见 `docs/FUTURE-CONTEXT.md`，单流原型见 `docs/STREAM-CONTEXT.md`。
6. 当前不解析 Component、WIT 或 Canonical ABI；C0 只消费外部规范化描述并计算契约身份，不宣称支持 Component Model。

## 6 可重复检查

在仓库根执行：

```sh
python3 script/feature_profile_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

脚本使用临时目录，检查 Component 的 `inspect`、`bound`、`instrument`，GC 指令拒绝，以及 Core Module 未知版本仍为 `LF-E001` 的负例。完整 Gate 将结果写入 `docs/evidence/feature-profile.txt`；退出码非零时阻断 Gate。

C0–C5 原型另有独立契约检查：

```sh
python3 script/contract_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/abi_meter_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/abi_boundary_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/invocation_context_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/component_receipt_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/future_context_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/stream_context_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_profile_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_vector_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/ref_control_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/identity_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
moon test --target native -p zhanshishan/liwenfuel/src/abi
moon test --target native -p zhanshishan/liwenfuel/src/invocation
moon test --target native -p zhanshishan/liwenfuel/src/component
moon test --target native -p zhanshishan/liwenfuel/src/future
moon test --target native -p zhanshishan/liwenfuel/src/stream
moon test --target native -p zhanshishan/liwenfuel/src/gcprofile
```

`abi_meter_test.py` 构建四函数 guest 形状，完成插桩、验证、契约身份、函数标注与分账，并对 map/report 做 Schema 校验；`invocation_context_test.py` 用带导入的外层模块与内层模块覆盖预算传递、嵌套耗尽和 trap，并对 context report 做 Schema 校验；`component_receipt_test.py` 覆盖组件制品/契约/模块/证书/接线替换、空/截断/Core/错误 layer 组件头、摘要篡改、规范编码重算和错误路径，并对三种收据 JSON 做 Schema 校验；`future_context_test.py` 用带可变计数器的内层轮询模块覆盖完成、精确预算、三段耗尽、trap、轮询上限、非法轮询状态、原件绑定、宿主取消、终帧释放和错误路径，并对报告与错误 JSON 做 Schema 校验；`stream_context_test.py` 用按 `0,1,0,1,2` 脚本轮询的内层模块覆盖完成、精确预算、关闭轮询耗尽、首轮耗尽、立即关闭、两阶段 trap、轮询上限、非法轮询结果、原件绑定、宿主取消、终帧释放和错误路径，并对流报告与错误 JSON 做 Schema 校验；`gc_profile_test.py` 覆盖 `gc-restricted-0` 的摘要重算、Core 模块准入、GC 指令与类型形式拒绝、函数体/全局/表/元素段中的 GC 堆类型拒绝、`gc-type-graph` 的 rec group/subtype/字段结构与摘要重算、`gc-type-check` 的二十条规则/三十四种拒绝诊断/具体类型引用不越过所属 rec group 的末端（含普通类型、组内成员与组后类型）/间接调用表操作数（表索引界内与元素类型为 `(ref null func)` 的子类型）/定义表默认值（非空元素类型无初始化报 `non-defaultable-table`，导入表不受限）/活动元素段目标表与声明类型（表索引界内且段类型 <: 表元素类型，索引式非空 `(ref func)`、表达式段可空、被动段跳过）/`ref.func` 的函数索引界内与导出、元素段、全局/表初始化表达式声明（元素表达式与全局/表初始化的 `ref.func` 声明其目标，start 不声明、索引式元素段函数索引列表界内）/`call`/`return_call`、`global.get`/`global.set`、`memory.init`/`data.drop` 的索引空间、`global.set` 目标全局可变（导入与定义全局）、需内存指令与活动数据段的内存存在性、`local.get`/`local.set`/`local.tee` 的局部索引界内（含参数与多组声明局部）、导出项目标索引界内（函数、表、内存与全局，含导入表计入表索引空间）、导出名合法 UTF-8 且节内唯一（重复名报 `duplicate-export-name`）、节序与重复节（八条分析命令对乱序或重复的类型/导入/函数/表/内存/全局/导出/start/元素/数据计数/代码/数据节均以 `LF-E001` 退出 2）、DataCount 与数据节条目数一致（六条分析命令对不一致、数据节缺失、空载荷与尾随字节退出 2，三种合法形态退出 0）、导入节与内存节结构（名称 UTF-8、import kind 与描述符、shared 内存必须声明 max、单字节 limits flags 的保留值与填充编码 `80 00`；六条命令拒绝非法形态，tag 导入按 `LF-E002`）、表与内存总数（导入项与定义项相加，超过 1 由 `gc-admit` 按 `LF-E002` 拒绝，单张导入表加单张导入内存接受）、其余节载荷（表、全局、导出、start、元素与函数节的非法载荷由五条分析命令拒绝；函数体未知指令由清单、计划与类型检查拒绝，类型图按契约不解析函数体；未闭合块、多余 `end` 与 `else` 位于块外由准入与五条分析命令按 `LF-E001` 拒绝；`br`/`br_if`/`br_table`/`br_on_null`/`br_on_non_null` 的分支标签越界同样按 `LF-E001` 拒绝）、tag 节与 tag 导出（id 13 与导出 kind 4 由六条命令按 `LF-E002` 拒绝）、未知类型字节与块类型（参数、结果、全局、局部、`select`、表、导入表与元素段的未知 reftype 由准入与分析命令按 `LF-E001` 拒绝，GC 值类型仍由准入按 `LF-E002` 拒绝、由分析接受；块类型 s33 索引按最多 5 字节的带符号 LEB 完整解码，负数、超长、位宽溢出与超出可寻址范围的索引按 `LF-E001`，padded 与 canonical 索引接受；v128 与 GC 块类型准入按 `LF-E002`）、函数节与代码节函数体数一致（解码阶段 `LF-E001`）、start 入口 `[] -> []` 签名与常量表达式 `global.get` 的可见性/不可变性和结果类型兼容/字段可变性与协变/结构体字段前缀扩展（追加字段合法，删去或改写前缀字段被拒）/函数参数逆变与结果协变/GC 与 Core 指令类型操作数（含 `call_ref`/`return_call_ref` 与 `ref.func` 的函数索引界内、导出/元素段/全局/表初始化声明（start 不声明），以及 `table.get`/`set`/`grow`/`size`/`fill`/`init`/`copy` 与 `elem.drop` 的表/元素段索引和元素类型兼容）/默认存储（`struct.new_default`/`array.new_default`）/字段访问的 packed 模式与可变性/`array.copy` 目标元素可变性/`array.copy` 源元素到目标元素的子类型（含声明 supertype、抽象堆类型方向、空值方向与结构等价）/`array.new_data` 与 `array.new_elem` 的段索引界内、存储种类与元素段声明类型/`br_on_cast` 与 `br_on_cast_fail` 的 `castflags,labelidx,heaptype,heaptype` 解码、非法 `castflags` fail-closed 与源/目标引用类型兼容（含 rec group 长度/成员位置、final 与 supertype 列表的结构等价）/模块形状类型引用（导入、函数节、表、全局初始化、元素段与函数局部）/互递归与 forward supertype 解析/摘要重算与确定性、`gc-check-type` 的第二实现复查/摘要重算/确定性/畸形输入/已发布报告绑定（摘要篡改、计数篡改、模块漂移、未知 schema、缺参）、`gc-inventory` 的指令/立即数/偏移/GC 块类型跳过/分支标签界内/`else` 与 `end` 配对/摘要重算、`gc-check-inventory` 的已发布清单绑定与漂移拒绝、`gc-check-graph` 的已发布结构图绑定与漂移拒绝、`gc-cost` 的 31 条规则/来源/摘要重算、`gc-check-cost` 的第二份规则表/摘要一致/已发布模型核对/规则与摘要篡改拒绝/未知 schema、`gc-metering-plan` 的静态/立即数/运行期站点与摘要重算、`gc-check-plan` 的第二实现一致性/摘要绑定/确定性/已发布计划绑定与漂移拒绝、`examples/moonbit_gc/probe.wasm` 真实 MoonBit 产物的拒绝/结构图/清单计数、SIMD 与畸形分类，并对 Profile、成本模型、成本复查、计量计划、计划检查、准入、结构图和清单 JSON 做 Schema 校验。它们的结果不改变 Component header 的 `LF-E002` 拒绝，也不表示真实 WIT 生成物或组件图已通过。`gc_vector_test.py` 复放 `docs/vectors/gc/vector-pack-v1.json` 的 47 个案例，核对固定的准入、结构图、类型检查、类型复查、清单、计划与独立检查状态、计数和摘要；向量是拒绝与分析证据，不是支持声明。`gc_type_diff_test.py` 用 324 个类型/代码模块与 `wasm-tools validate` 差分：145 个 `invalid` 与 59 个解析拒绝全部一致、112 个双方接受（含 21 个乱序或重复节模块、6 个 DataCount 不一致模块、3 个非法导入名称或 kind 模块、2 个非法 limits 模块、3 个填充 limits flags 模块、8 个表/全局/导出/start/元素/函数节非法载荷模块、5 个 DataCount 合法形态、2 个含合法导入的模块与 1 个 shared 内存模块，以及 4 个表/内存 limits min>max 模块、2 个 min=max 合法模块、4 个内存页上限非法模块、3 个页上限合法模块、3 个 ref.func 声明来源合法模块、1 个 start 不声明模块、3 个大于 `2^31−1` 的合法 limits 模块、1 个无符号 min>max 非法模块与 1 个 max 为 0xFFFFFFFF 的内存页上限非法模块；8 个按未支持特性拒绝的模块中 6 个外部拒绝、table64 与 import groups 2 个外部接受）；缺少外部工具时退出 77。`ref_control_test.py` 构造四个合法模块，让导出函数分别以空引用或非空引用到达 `br_on_null` / `br_on_non_null`，核对分段点与 `max_segment_cost`、Bound、擦除等价，并在 V8 上核对取分支/落空路径的实测燃料（4/11/7/6）；取分支路径若被预扣未执行后缀会立即失败。
