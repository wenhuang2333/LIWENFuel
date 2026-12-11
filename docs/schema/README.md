# CLI JSON 契约

`liwenfuel` 的机器可读输出以本目录的 JSON Schema（Draft 2020-12）为准。
第三方接入只应依赖这里定义的字段，不应解析人类可读的终端文本。

| Schema | 命令 | 说明 |
| --- | --- | --- |
| `instrument-report.schema.json` | `instrument --json` | 插桩结果、规则身份、分段计划 |
| `verify-report.schema.json` | `verify --json` | V1–V4 判定、违规列表、擦除后摘要 |
| `receipt-status.schema.json` | `receipt-status --json` / `-o` | 证书声明、当前规则身份、历史记录标记与当前准入判定；`historical-only`、`structural-only`、`rejected`、`admitted` 各自约束证据组合 |
| `release-bundle.schema.json` | `script/release_bundle_check.py` 的输入 | 发布包配对：Profile、规范文本、示例字节、预期身份、正反向量与成本基线的路径和摘要 |
| `version-vector-pack.schema.json` | `script/version_replay.py` 的输入 | 旧版与候选版共用的可移植 MWCBS 向量：模块摘要、导出、实参与燃料预算 |
| `version-replay-record.schema.json` | `script/version_replay.py record` 的输出 | 单个 CLI 版本的基线观测：工具身份、规则身份、逐项退出码与原始输出 |
| `version-replay-comparison.schema.json` | `script/version_replay.py compare` 的输出 | 候选版对基线的逐项比较、四类分歧原因与双方原始观测 |
| `tool-divergence-record.schema.json` | `script/tool_divergence.py record` 的输出 | 同一向量上计量 CLI 与独立校验器的准入、原始输出与四类分歧记录 |
| `corpus-history.schema.json` | `script/corpus_history.py` 的输出 | 两份语料报告的逐案例差异、六类兼容性归档与增删计数 |
| `perf-baseline.schema.json` | `script/perf_baseline.py` 的输出 | 一次性能采集：环境与工具身份、逐模块逐阶段 p50/p95、峰值 RSS 与长时漂移 |
| `perf-trend.schema.json` | `script/perf_trend.py` 的输出 | 两份基线的逐模块逐阶段趋势、报告带、类别计数与不可比原因 |
| `calibration-observatory.schema.json` | `script/calibrate.py --json` 的输出 | 一次 Fuel/Wall 观测：环境与规则身份、原始时间样本、百分位、字节数与比值 |
| `calibration-trend.schema.json` | `script/calibration_trend.py` 的输出 | 两份观测的逐 workload Fuel/墙钟/overhead 比较、报告带与不可比原因 |
| `failure-vector-pack.schema.json` | `script/failure_vector.py record` 的输出 | 声明不支持向量的相对源路径、源/模块摘要、WAST 构建规则与期望拒绝 |
| `failure-vector-replay.schema.json` | `script/failure_vector.py replay` 的输出 | 逐向量的 exit/错误码观测、五种状态与汇总 |
| `bound-report.schema.json` | `bound --json` | `Bounded` / `Unbounded` / 条件上界三种互斥形态 |
| `bound-admission.schema.json` | `run --under-bound --admission-only --json` | 原件、插桩件、规则、表达式、参数域和单组调用实参的准入证据 |
| `inspect-report.schema.json` | `inspect --json` 或 `inspect --analysis --json` | 模块结构、可选的 Strict 计量点和每函数上界 |
| `cost-table.schema.json` | `cost-table --json` | 逐操作码静态成本与分段成本 |
| `spec.schema.json` | `spec` | 规则规格（动态公式、检查策略、支持范围） |
| `capabilities.schema.json` | `capabilities` | 适配器能力位、成本模型状态、分级矩阵 |
| `run-report.schema.json` | `run --json` | V8 同实例与 wasm5 进程级两种互斥报告形态 |
| `conform-report.schema.json` | `conform --json` | 逐向量一致性结果 |
| `conformance-report.schema.json` | `conformance --json` | 跨运行时对照，含观测阶段 |
| `conformance-levels.schema.json` | `conformance-levels --json` | C0–C4 分级判定 |
| `coverage-proof.schema.json` | `prove` | Coverage Proof v1：制品/规则绑定与逐函数覆盖见证 |
| `bound-proof.schema.json` | `prove-bound` | Bound Proof v1：制品/规则绑定、表达式、参数域与倒计时循环证明 |
| `contract-description.schema.json` | `contract-id` | C0 规范化 WIT 契约描述，由外部工具按 `wit-canonical-v1` 输出 |
| `contract-report.schema.json` | `contract-id --json` | 契约身份报告；不含 Core `rule_sha256` |
| `proof-check.schema.json` | `check-proof`、`check-bound-proof` | 证明检查结果：已验证、反例、未知格式、资源不足、畸形，以及检查器假设集合 |
| `proof-gate-policy.schema.json` | `proof-gate` 的第 1 个输入 | CI 准入策略：命题、可接受格式、规则/Profile/ABI 身份 |
| `proof-gate-report.schema.json` | `proof-gate --json` / `-o` | 准入决定、策略与证明摘要、独立检查项与检查器假设、逐字段身份不一致 |
| `proof-gate-error.schema.json` | `proof-gate --json` 的策略解析错误 | 策略畸形、未知格式或资源上限；证明失败仍输出完整准入报告 |
| `canonical-abi-map.schema.json` | `abi-meter` 的第 4 个输入 | C1 外部函数标注：契约、原件与 ABI 版本绑定，逐函数角色 |
| `canonical-abi-report.schema.json` | `abi-meter --json` / `-o` | C1 函数级静态归属：角色账本、未标注函数、宿主导入与检查结果 |
| `canonical-abi-error.schema.json` | `abi-meter`、`abi-boundary` 的畸形/未知格式/资源上限输出 | 解析级错误；被拒绝的分析仍输出完整报告 |
| `canonical-abi-boundary.schema.json` | `abi-boundary --json` / `-o` | C2 静态导出检查点：可达归属、转换函数、invocation id 与预算覆盖 |
| `invocation-context-report.schema.json` | `run-context --json` / `-o` | C3 单层预算上下文：帧余额、预算链、归属守恒、账本完整性与 CT 检查 |
| `invocation-context-error.schema.json` | `run-context --json` 的解析、验证或执行失败 | 作业/模块/执行器错误对象；已执行但账本不完整的上下文仍输出完整报告 |
| `component-receipt.schema.json` | `component-receipt --json` / `-o` | C4 单层组件收据：契约、ABI 版本、组件制品、两套 Core 收据、接线与 CR 检查 |
| `component-receipt-check.schema.json` | `check-component-receipt --json` | 收据摘要与逐字段重算结果；`verified` 要求绑定一致且双方均为 `complete` |
| `component-receipt-error.schema.json` | `component-receipt`、`check-component-receipt` 的输入错误 | 作业/收据/契约/模块解析错误；被拒绝但可计算的收据仍输出完整对象 |
| `component-graph.schema.json` | `component-inspect --json` | Component 外层图：Core Module 摘要与偏移、Core Instance 连线、Alias、Canon lift/lower 选项、导出与嵌套组件字节摘要 |
| `component-graph-diff.schema.json` | `component-check --json` | 两份组件图的逐字段差异；路径定位到模块、连线、选项、导出或嵌套组件 |
| `gc-bound.schema.json` | `gc-bound --json` | 直线型导出的保守静态上界，或无上界原因；`bound` 在 `unbounded` 时为 `null` |
| `gc-receipt.schema.json` | `gc-run --receipt FILE` | 首个 Wasm-GC 运行期收据：Profile/成本/布局身份、三个模块摘要、运行期分类与燃料账本 |
| `gc-receipt-check.schema.json` | `gc-check-receipt --json` | 重放检查：身份、模块绑定、余额算术与重跑观测的分类计数 |
| `future-context-job.schema.json` | `run-future` 的输入 | C5 作业：预算、轮询上限、外层 start/resume、内层 poll、可选取消阈值与释放 |
| `future-context-report.schema.json` | `run-future --json` / `-o` | C5 单续体报告：帧余额、就绪值、取消/释放、宿主等待、归属与 CV 检查 |
| `future-context-error.schema.json` | `run-future --json` 的解析、验证或执行失败 | 作业/模块/执行器错误对象；账本不完整仍输出完整报告 |
| `stream-context-job.schema.json` | `run-stream` 的输入 | C5 Stream 作业：预算、轮询上限、外层 start、内层 poll、可选取消阈值与释放 |
| `stream-context-report.schema.json` | `run-stream --json` / `-o` | C5 单流报告：帧余额、轮询结果、项计数、关闭/取消/释放、宿主等待、归属与 SV 检查 |
| `stream-context-error.schema.json` | `run-stream --json` 的解析、验证或执行失败 | 作业/模块/执行器错误对象；账本不完整仍输出完整报告 |
| `gc-profile.schema.json` | `gc-profile --json` / `-o` | `gc-restricted-0` 关闭目录与 `gc-restricted-1` 分析准入 Profile：31 条指令、7 种类型形式；按版本条件约束空/四条支持指令、0/2 种堆类型、5/6 条模块形状、`cost-v1` / `gc-cost-v1` 成本身份与规范摘要 |
| `gc-admission.schema.json` | `gc-admit --json` / `-o` | 准入状态、`LF-E002` 特性与模块绝对偏移、模块/Profile 摘要；`not-gc`、`accepted-analysis`、`rejected`、`malformed` 四种状态分别约束字段组合 |
| `gc-type-graph.schema.json` | `gc-type-graph --json` / `-o` | 类型节结构图：rec group、subtype、func/struct/array 定义、字段存储类型与绝对偏移；按 kind 约束字段形状 |
| `gc-type-check.schema.json` | `gc-type-check --json` / `-o`；`gc-check-type --type-check` 的输入 | 类型完整性检查：单字节 limits flags（填充编码按 `LF-E002` 拒绝）、类型索引界内、supertype 数量/种类/final、字段子类型（结构体按前缀扩展、数组精确比较）、函数签名、GC 指令类型操作数、默认存储（`struct.new_default`/`array.new_default`）、字段访问的 packed 模式与可变性（含 `array.copy` 目标元素可变性）、`array.copy` 源/目标元素子类型、`br_on_cast`/`br_on_cast_fail` 源/目标引用类型兼容（含 rec group 长度/成员位置对齐）、`array.new_data`/`array.new_elem` 的段索引、存储种类与元素段声明类型、代码节控制结构（分支标签界内、`else`/`end` 配对）的解码前置拒绝、具体类型引用不得越过当前 rec group、Core 指令类型操作数、间接调用表索引与表元素类型、`table.get`/`set`/`grow`/`size`/`fill`/`init`/`copy` 与 `elem.drop` 的表/元素段索引与元素类型兼容、定义表默认值与初始化表达式、活动元素段目标表与声明类型（表索引界内且段类型 <: 表元素类型）、`ref.func` 的函数索引界内与导出/元素段/全局/表初始化声明（start 不声明）、索引式元素段函数索引列表界内、`call`/`return_call`、`global.get`/`global.set`、`memory.init`/`data.drop` 的索引空间、`global.set` 目标全局可变（导入与定义全局）、需内存指令与活动数据段的内存存在性、`local.get`/`local.set`/`local.tee` 的局部索引界内、导出项目标索引界内（函数、表、内存与全局）、导出名合法 UTF-8 且节内唯一（重复名报 `duplicate-export-name`）、函数节与代码节函数体数一致（解码阶段 `LF-E001`）、start 入口签名、常量表达式 `global.get` 的可见性/不可变性与结果类型兼容、模块形状类型引用、表/内存 limits 最小值/最大值顺序（min/max 为任意 u32，按无符号语义比较）与 32 位内存 65536 页上限二十条规则、一条排除项与 issue 列表；`valid` 时 issues 为空、`invalid` 时至少一条 |
| `gc-type-recheck.schema.json` | `gc-check-type --json` / `-o` | 类型检查的独立复查：两侧状态、类型/supertype/具体引用计数、实际 issue 三元组与差异列表；`verified` 时差异为空、`mismatch` 时至少一条；`--type-check` 时重算已发布报告摘要并核对模块/Profile/计数绑定 |
| `gc-instruction-inventory.schema.json` | `gc-inventory --json` / `-o` | 代码节 GC 指令清单：函数体序号、子操作码、名称、立即数种类/值/绝对偏移与状态一致性；v0 状态为 `observed-unsupported`，v1 为 `observed-analysis` |
| `gc-cost-model.schema.json` | `gc-cost --json` / `-o` | GC 成本模型：v0 的 31 条 `gc-cost-v0` 规则或 v1 的 4 条 `gc-cost-v1` 规则，逐条约束来源/基价/增量/零长度/溢出/Trap 先后、独立账本与宿主记录项、`receipt_ready=false` 与规范摘要 |
| `gc-cost-recheck.schema.json` | `gc-check-cost --json` / `-o` | GC 成本模型的独立复查：两侧模型摘要、规则数与 `receipt_ready` 计数、`verified`/`mismatch` 与差异列表；v0/v1 分别绑定 `gc-cost-v0` / `gc-cost-v1`；`--cost` 时重算已发布模型摘要并逐条核对规则、账本与宿主观测项；`verified` 要求差异为空 |
| `gc-metering-plan.schema.json` | `gc-metering-plan --json` / `-o` | GC 计量计划：静态/立即数/运行期站点、检查点、静态预扣合计、状态与 `static_complete` 一致性、`receipt_ready=false` 与规范摘要；v1 要求 `gc-cost-v1` 且静态完整 |
| `gc-plan-check.schema.json` | `gc-check-plan --json` / `-o` | 独立计划检查：两侧摘要、站点数、`verified`/`mismatch` 与差异列表；`profile_version` 接受 v0/v1，`--plan` 时重算已发布计划摘要并核对模块/Profile/成本模型绑定；`verified` 要求差异为空 |
| `gc-inventory-check.schema.json` | `gc-check-inventory --json` / `-o` | 独立清单检查：模块/第一/第二摘要、两侧函数体/指令/立即数计数、`verified`/`mismatch` 与差异列表；`profile_version` 接受 v0/v1，`--inventory` 时重算已发布清单摘要并核对绑定 |
| `gc-graph-check.schema.json` | `gc-check-graph --json` / `-o` | 独立结构图检查：两侧结构图摘要、首个 GC 偏移、类型/字段计数、`verified`/`mismatch` 与差异列表；`--graph` 时重算已发布结构图摘要并核对绑定 |
| `gc-instrument.schema.json` | `gc-instrument --json` / `-o`；`gc-check-instrument --report` 的输入 | GC 插桩报告：绑定 `gc-restricted-1`、`gc-cost-v1`、`gc-metering-layout-v1`、原模块/插桩模块/擦除摘要与 `start_fuel=100000000`；站点只接受四条转换指令且 `cost=2`，`receipt_ready=false` |
| `gc-instrument-check.schema.json` | `gc-check-instrument --json` / `-o` | GC 插桩独立复核：两侧模块摘要、`erased_bytes_equal`、`report_bound`、期望/实际站点数与差异列表；`verified` 要求逐字节擦除相等且差异为空，`mismatch` 至少一条差异 |
| `gc-run-report-v2.schema.json` | `gc-run --json` / `-o` | GC 运行期差分：绑定 `gc-restricted-1`、`gc-cost-v1`、`gc-metering-layout-v1`、原模块/插桩模块/擦除摘要与 `instrument_check=verified`；`shape`（`flat`/`call-graph`/`branch-graph`/`control-flow`）与 `shape_reason` 联合约束 `bound_kind`、`bound` 与可达函数体/站点/调用边/最大执行次数，`call-graph` 允许 `reachable-call-cost`（纯直接调用图，精确）与 `reachable-call-upper-bound`（元素段可枚举的 `call_indirect` 目标集，保守上界），`branch-graph` 绑定 `branch-upper-bound`，其 `shape_reason` 为 `acyclic-branches` 或 `bounded-loop`（规范递减或递增循环），`loop-cycle`/`indirect-call` 等无上界原因归入 `control-flow`；每个引擎记录两侧观测、可比性、`precharge_on_trap`、评估与差异列表，整体状态与引擎评估一致 |
| `gc-run-report.schema.json` | C4 历史格式 | `gc-run-report-v1`：C5 之前的直线型/控制流两档形状；保留用于复核 C4 证据，CLI 不再发布该版本 |
| `identity-manifest.schema.json` | `identity-manifest --json` / `-o` | 统一身份清单：9 个独立身份的摘要与状态、17 个身份绑定格式、V1–V4、Coverage/Bound 证据、适配器六位能力、观测阶段与不可比较类别 |
| `identity-compat.schema.json` | `check-identity --json` / `-o` | 身份兼容性：参考/当前清单摘要、逐身份变化码、格式存续、适配器能力位变化、不兼容计数与 `compatible`/`incompatible` 判定；新增侧与删除侧的字段组合 |

## 版本

`inspect --analysis --json` 以原件 SHA-256 绑定计量计划。段和动态 Helper 的偏移都是模块内零起点字节偏移。函数上界包含可证明的最大 Fuel 或分析拒绝原因。段检查点对应默认 Strict 策略。

`bound --symbolic` 使用 `symbolic-v2` 计算条件上界。倒计时规则 `i32-u32-countdown-v1` 识别先检查零值、再对无符号 i32 参数减一的循环。计数器在整个函数中只能由递减指令写入，循环主体为固定成本的直线代码。报告保存循环偏移、迭代次数表达式、域内最大迭代次数、检查成本和每轮成本。报告中的 `parameters` 是求值范围。

`run --under-bound` 验证原件和插桩件，核对参数个数、i32 类型和约束，然后从原件重新推导并用实参求值。若重算结果高于声明上界，调用前以退出码 3 拒绝。预算不足时退出 20。`--admission-only --json` 在实例化前返回，报告绑定的是这一组实参。真实调用仍通过 `run --under-bound` 执行并核对实测 Fuel。

`contract-id` 对 `contract-description-v1` 输入做严格校验、数组排序和长度前缀规范编码，再求 SHA-256。契约身份只绑定规范化契约；它不读取成本模型，不进入 `rule_id` / `rule_sha256`，也不表示 Component Model 已受支持。

`abi-meter` 读取外部 `canonical-abi-map-v1` 标注，把已插桩、`original-bound` 验证的 guest Core 模块按业务、lift、lower、分配和 post-return 分账。报告绑定 C0 契约身份、原件/插桩件摘要、规则集与证书身份；`precharged_fuel` 只表示静态预扣费，动态站点只计数。未标注函数进入 `unattributed_functions`，`host-work` 不能标注 guest 定义函数。该命令是 C1 研究原型，不解析 WIT 或 Component，也不声明组件支持。

`abi-boundary` 把一次导出调用当作预算决策点，沿直接调用计算可达 guest 函数，要求它们全部落在 C1 标注内且没有可达的间接调用，并核对预算覆盖静态预扣费。报告只做静态归属；运行期参数、返回和逐段扣费观测仍需宿主记录。

`run-context` 读取 `invocation-context-v1` 作业，验证外层与可选内层插桩模块，并在 V8 同一进程内通过声明的导入把外层剩余余额交给内层、再把结算余额写回。报告按帧记录入口/出口/结算余额、状态、类别和自身归属，CT-301–CT-305 复核不重置预算、帧关闭、终止位置、总量守恒和账本完整性。`incomplete` 或检查失败的报告不允许 `total-consumption` 声明。该原型只支持单层内层调用，不解析组件图，也不覆盖 C5 续体。

`component-receipt` 读取 `component-receipt-job-v1` 作业，对组件交付字节求摘要，从契约描述重算 C0 身份，要求两个 Core 模块都达到 `original-bound`，并把证书规范字节摘要、规则/Profile/ABI 身份和外层导入点写入 `component-receipt-v1`。`check-component-receipt` 不信任声明收据：它用同一作业和制品重建收据，逐字段比对并重算规范编码摘要。`receipt_sha256` 覆盖固定字段顺序、两空格缩进的规范编码（不含自身），因此 JSON 键顺序和空白不影响重算。该原型只做单层绑定，组件二进制不作结构解析；结构读取由独立的 `component-inspect` 提供，收据尚未消费组件图。

`run-future` 读取 `future-context-v1` 作业，验证外层与内层插桩模块，并在 V8 同一进程内让 start、多次 poll 和一次 resume 共享同一预算。待定轮询之后记录一条计费为 0 的宿主等待；轮询和恢复都按 `cost-v1` 独立扣费。作业可声明在第 K 个待定轮询后由宿主取消，并在终止后释放一次；取消和释放各记录一条 0 计费事件。报告按帧记录角色、轮询序号、余额、状态、类别和就绪值，CV-501–CV-507 复核预算链、帧关闭、唯一就绪轮询与一次恢复、守恒、等待计费、取消因果和释放唯一性。该原型只支持单续体、单层，取消由宿主发起，不覆盖续体迁移或 guest 内部取消；Stream 见下一条。

`run-stream` 读取 `stream-context-v1` 作业，验证外层与内层插桩模块，并在 V8 同一进程内让 start 和重复 poll 共享同一预算。poll 返回 0 待定、1 交付一项、2 关闭；待定轮询之后记录一条计费为 0 的宿主等待，交付与关闭轮询之后不记录等待。作业可声明在第 K 个待定轮询后由宿主取消，并在终止后释放一次；取消和释放各记录一条 0 计费事件。报告按帧记录角色、轮询序号、余额、状态、类别和轮询结果，SV-601–SV-607 复核预算链、帧关闭、唯一关闭、守恒、等待计费、取消因果和释放唯一性。该原型只支持单流、单层，取消由宿主发起，不覆盖多流或 guest 内部取消。

`prove` / `check-proof` 使用 `coverage-v1` 证明对象。证明的 `checker.assumptions` 记录解析器、整数运算与宿主假设；检查器只接受与自身固定集合逐项相等的声明，差异按 `unknown-format`（`PF-001`）、缺块或空项按畸形（`PF-003`）拒绝，检查结果对象的 `assumptions` 字段回显本次检查使用的集合。`check-proof` 的成功检查项为 `PB-101` 至 `PB-106`。

`proof-gate` 先调用证明包里的独立检查器，再把证明 `artifact` 的规则、规则集、Profile、ABI 与插桩策略逐项对照 `proof-gate-policy-v1`。只有检查结果为 `verified` 且全部身份一致才输出 `admitted`；`unknown-format`、资源不足、畸形输入和身份漂移都不构成准入。报告同时回显独立检查器已通过的 `proof_checks` 与 `assumptions`；解析失败时 `proof_checks` 为空，假设集合仍按命题固定。策略摘要绑定策略原始字节；CI 应使用已登记的身份，而不是从待检查证明回填。

`prove-bound` / `check-bound-proof` 使用 `bound-v1` 证明对象。`claim.precondition_enforced` 固定为 `false`，宿主必须在调用前强制参数域；Bound 检查器用独立第二解码器构造分析输入，再用独立第二成本表和第二形态分析器、第二表达式/约束/参数域实现从原始模块重算形态与成本，逐项核对表达式、约束、参数域、`i32-u32-countdown-v1` 循环证明和可达直接调用点；第二解码器无法解析时结果为 `unknown-format`。第二分析器无法分析时结果为 `unknown-format`（`PF-004`），不判为通过或反例。检查结果与 Coverage Proof 共用 `proof-check.schema.json`，`proposition` 为 `bound`，成功检查项为 `PB-201` 至 `PB-206`。Bound 的 `checker.assumptions` 与 Coverage 同构，整数运算组另含 `i64-expression-evaluation` 与 `overflow-rejected`，宿主组以 `parameter-domain-enforced` 对应 `precondition_enforced=false`。

所有报告携带 `schema_version`，当前为 `report-v1`。规则身份另由
`rule_id` / `rule_sha256` 重算校验；两者是不同层次：

- `schema_version`：字段集合与类型。新增可选字段不改变版本；删除、改义、改类型才升版本。
- `spec` / `cost_model` / `rule_id`：计量语义与成本表身份。`cost-v1` 冻结后数值不变。

报告对象关闭 `additionalProperties`；解析方应拒绝未知字段，而不是静默接受。
`spec` 与 `capabilities` 显式允许扩展字段。`run-report` 通过 `oneOf` 区分
V8 的 `same_instance` 报告与 wasm5 的 `process_per_call` 报告；后者没有同实例
Fuel/status 读数，相关字段必须为 `null`，原始进程输出放在 `stdout`。

## 校验

```sh
moon build --target native cmd/liwenfuel
python3 script/schema_check.py
```

脚本先对每个 schema 做 Draft 2020-12 元校验，再对真实命令输出逐项校验。
标识符、SHA-256 与违规码模式使用严格结尾；门禁拒绝回退到 `$`，并验证
`erased_sha256` 和 VF 原因码的尾随换行负例。
缺少 `node` / `wasm5` 的用例记为 `not executed`，不计为通过。
`script/check.sh` 的 4d 步会在门禁里运行同一份检查，并把结果写入
`docs/evidence/schema-check.txt`。
