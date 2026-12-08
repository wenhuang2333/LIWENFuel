# Wasm-GC Phase C C83 段偏移扩展常量表达式基线

本文件冻结 `gc-phase-c83-baseline-1`。C82 已把定义全局的初始化表达式放宽为扩展常量表达式，但元素段偏移、数据段偏移、表初始化与元素表达式仍按严格解析器处理。C83 把同一组扩展表达式放宽到元素段与数据段的活动偏移：i32 的 `i32.add`/`i32.sub`/`i32.mul`（0x6A..0x6C）与 `i32.const`、`global.get` 一起按栈结构跳过。表初始化表达式与元素表达式向量保持严格解析，扩展操作码仍按 `LF-E002` 拒绝。C83 不改变入口闭包与已知全局规则：偏移表达式只决定段如何被声明，不产生新的入口，也不产生新的已知值。

C83 的可靠性：偏移解析只接受白名单内的无立即数操作码，其他操作码由 `gc-instrument` 在解码期拒绝；解析不解释结果、不猜测段布局，失败一律记 `LF-E002`。分析器侧的 `gc_run_skip_element_offset` 用同一白名单结构化跳过，遇到未知操作码或截断即失败；它不改变元素段目标枚举，也不改变 C66/C68/C69 的入口判定。元素段写入者是否成为入口仍只由表的导出状态与 `table.get` 决定：私有表下写入者不是入口，循环保持有界；导出表或 `table.get` 使写入者成为入口，条件全局保持未知。数据段偏移不参与入口闭包，接受扩展偏移只改变解码准入。

`gc-phase-c83-baseline-1` 的边界规则如下：

- 元素段偏移：flags 0、2、4、6 的活动偏移接受 `i32.const`、`global.get` 与 0x6A..0x6C 组成的表达式，以 `end` 结束；0x6D 及其他非白名单操作码按 `LF-E002` 拒绝；
- 数据段偏移：flags 0 与 2 的活动偏移接受同一组操作码；被动段（flags 1）没有偏移；
- 表初始化与元素表达式：继续使用严格解析器，扩展操作码按 `LF-E002` 拒绝；
- 全局初始化：维持 C82 的扩展表达式接受规则；
- 其他分析：入口闭包、已知值、条件数组、外层不动点、循环边界、成本、布局、Schema 与默认 Profile 保持不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C83 夹具。每个夹具含三个函数：函数 0（导出 `run`）执行四站点序列后调用函数 1；函数 1 读取全局 2 作为条件，为真时向全局 1 写入 4，循环后写入者再向全局 2 写入 1；函数 2 是元素段目标与写入者，写入全局 2=1。全局 0 与 1 是可变 i32 6，全局 2 是可变 i32 0。私有表最小 7，元素段活动偏移 `4 + 2` 落到表索引 6，目标为函数 2；偏移不改变可达函数图。五个正例：flags 0 元素偏移、flags 4 元素表达式段偏移、flags 2 显式表索引元素偏移、flags 0 数据偏移与 flags 2 显式内存索引数据偏移，分析都保持 `branch-graph`/`bounded-loop`、上界 8、扣费 8。三个对照：导出表使元素目标函数 2 成为入口，`table.get` 使私有表的目标成为入口，两者写入全局 2=1 后条件全局未知；数据偏移正例把循环后的写入改为 1，条件仍未知。三个对照都保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 8。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c83-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 常量表达式位置 | 全局初始化接受扩展操作码；元素段与数据段的活动偏移接受同一组 0x6A..0x6C；表初始化与元素表达式保持严格，扩展操作码按 `LF-E002` 拒绝 |
| 入口闭包 | C66/C68/C69 规则不变：私有表的元素目标不是入口；导出表或 `table.get` 使目标成为入口；扩展偏移不改变目标枚举 |
| 源码摘要 | `02b1b3895e528109db52dfa3ce442268ec79656453dc14bb11a7765625fd9363`（273 个文件，按第 3 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c83_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c83_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C83 修改 `src/wasm/decode_module.mbt`（新增公开入口 `skip_const_expr_ext_at`，`validate_elements` 的 flags 0/2/4/6 改用扩展解析，表初始化与元素表达式向量保持严格）、`src/wasm/gc_segments.mbt`（数据节 flags 0/2 的偏移改用扩展解析）、`src/wasm/gc_shape.mbt` 与 `src/wasm/gc_refs.mbt`（第一套形状扫描接受六个无立即数操作码）、`src/gcprofile/gcshapescan.mbt`（第二套形状扫描同步）、`src/gcprofile/gcrun.mbt`（`gc_run_skip_element_offset` 结构化接受 `i32.const`、`global.get` 与 0x6A..0x6C）；`src/gcprofile/gcrun_test.mbt` 新增 5 项 C83 单测；`src/wasm/roundtrip_test.mbt` 新增 5 项解码/拒绝测试并删除被取代的 C82 元素偏移拒绝测试；`script/gc_phase_c82_test.py` 把边界负例从元素偏移改为表初始化（仍 190/190）；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c83_test`；新增 `script/gc_phase_c83_test.py` 与 `script/gc_phase_c83_baseline_test.py`；Schema 文件不变。文件数从 271 变为 273，摘要整体变化。复算方式与 C2–C82 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C83 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C1–C82 契约不回归 | C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C75 契约 159/159；C2–C82 其余契约逐脚本复跑全部退出 0 | 满足 |
| flags 0 元素偏移 | 私有表最小 7，活动偏移 `4 + 2` 落到索引 6，目标函数 2 不是入口；分析 `branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 8，`static_cost_total=4`、`site_count=2`、可达函数体 2、调用边 1、`max_body_executions=1` | 满足 |
| flags 4 元素表达式偏移 | 扩展偏移后跟 `ref.func` 表达式项；结果同上界 8/扣费 8 | 满足 |
| flags 2 元素偏移 | 显式表索引 0 与扩展偏移；结果同上 | 满足 |
| flags 0 数据偏移 | 数据段活动偏移 `4 + 2`，段内容为空；入口闭包与条件不受影响；结果同上 | 满足 |
| flags 2 数据偏移 | 显式内存索引 0 与扩展偏移；结果同上 | 满足 |
| 导出表对照 | 导出表使元素目标函数 2 成为入口，写入者写全局 2=1；分析保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 8 | 满足 |
| `table.get` 对照 | 私有表上的 `table.get` 使目标成为入口；分析与运行期同上，扣费 8 | 满足 |
| 扩展数据偏移异值写对照 | 扩展数据偏移正例把循环后的写入改为 1，全局 2 保持未知；分析与运行期同上，扣费 8 | 满足 |
| 前后差分 | C82 源码提交 `3420c70` 构建的 CLI 对八个夹具全部以 `LF-E002 extended constant expression` 拒绝 `gc-instrument`；C83 构建后五个正例变为 `branch-graph`、上界与扣费 8，三个对照保持 `control-flow`/`loop-cycle`、扣费 8 | 满足 |
| 非白名单操作码 | 元素偏移与数据偏移中的 `i32.rem_u`（0x6D）由 `gc-instrument` 以 `LF-E002` 拒绝；全局初始化中的 0x6D、0x70、0x74、0x7F 保持拒绝 | 满足 |
| 严格常量位置 | 表初始化表达式与元素表达式向量中的扩展表达式由 `gc-instrument` 以 `LF-E002` 拒绝；这两个位置不因元素/数据偏移放宽而接受 | 满足 |
| 预算与上界的关系 | 正例 `--fuel 1` 低于 `expected_charge=8` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C83 不改变 Schema；C83 契约测试 `script/gc_phase_c83_test.py` 163/163 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 8 个夹具的原模块与插桩模块共 16 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C82 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c83_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 二进制解码 | `src/wasm/decode_module.mbt` | 新增公开入口 `skip_const_expr_ext_at`；`validate_elements` 的 flags 0/2/4/6 用扩展解析跳过活动偏移，`read_expr_vec` 与表初始化继续使用严格变体；0x6A..0x6C 以外的操作码按 `LF-E002` 拒绝 |
| 段布局 | `src/wasm/gc_segments.mbt` | `scan_data_section_layout` 的 flags 0/2 偏移改用 `skip_const_expr_ext_at`；DataCount 一致性与节内尾随字节检查不变 |
| 第一套形状扫描 | `src/wasm/gc_shape.mbt`、`src/wasm/gc_refs.mbt` | `shape_scan_const_expr` 与 `shape_scan_ref_const_expr_typed` 接受六个无立即数操作码；类型化扫描维护 `Array[String]` 类型栈，i32 操作要求两个 i32，成功后弹二推一，类型不符记未知 |
| 第二套形状扫描 | `src/gcprofile/gcshapescan.mbt` | `gc2_shape_const_expr` 与 `gc2_shape_ref_const_expr_typed` 按同一规则接受并维护类型栈，保证两套扫描的清单一致 |
| 分析器偏移跳过 | `src/gcprofile/gcrun.mbt` | `gc_run_skip_element_offset` 按操作码结构跳过 `i32.const`、`global.get` 与 0x6A..0x6C，遇到其他操作码或截断即失败；入口闭包与已知值规则不变 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C83 的段偏移接受范围与表初始化/元素表达式的 `LF-E002` 拒绝 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt`、`src/wasm/roundtrip_test.mbt` | 新增 5 项分析器单测（私有表元素偏移有界、导出表对照、`table.get` 对照、数据偏移有界、数据偏移异值写对照）与 5 项解码测试（i32 元素偏移与数据偏移接受并往返、0x6D 拒绝、表初始化拒绝、元素表达式拒绝）；`src/wasm` 共 106 项、`src/gcprofile` 共 798 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1412 项通过 |
| 契约测试 | `script/gc_phase_c83_test.py`、`script/gc_phase_c83_baseline_test.py` | 复放 8 个 C83 夹具的插桩、5 个有界正例、3 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、偏移非白名单操作码与严格位置拒绝、外部差分；后者复算基线身份 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c83_test`，输出写入 `docs/evidence/gc_phase_c83_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C83 只证明：在 `gc-restricted-1` 的夹具上，元素段与数据段的活动偏移可以由 0x6A..0x6C 组成的扩展常量表达式声明，解码器与两套形状扫描一致接受，分析器的结构化跳过不改变入口闭包、条件窗口与有界循环结论。C83 不覆盖：

- 表初始化表达式与元素表达式向量中的扩展常量表达式（继续按 `LF-E002` 拒绝）；
- 初始化或偏移表达式中的 `global.get`（导入或先前全局）与 `ref.func`/`ref.null` 组合；
- 扩展常量表达式中的除法、取余、位运算、移位、旋转与浮点运算（白名单外，`LF-E002`）；
- 负值或环绕结果作为已知值（一律记未知，即使运行期语义确定）；
- f32/f64/v128/引用类型全局的扩展初始化；
- 跨 64 位边界的 i64 折叠细节（溢出记未知）与多结果常量表达式；
- 导入全局的初始化来源与宿主写入约束；
- 导出全局的宿主写入或导出后只读链接契约；
- 循环体内的逐迭代写入判定、可变边界循环、尾调用环与导入调用；
- 元素 GC 构造、间接入口与真实 MoonBit wasm-gc 产物；
- 逐调用边绑定权重与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 表初始化与元素表达式中的扩展常量表达式 | 表初始化表达式与元素表达式向量的 0x6A..0x6C | 有逐操作码解析与目标枚举，或明确保持 `LF-E002` 拒绝 |
| 扩展表达式中的 `global.get` | 导入不可变全局与先前定义的常量全局参与折叠 | 有导入值域或模块链接契约，或明确保持未知 |
| 扩展表达式中的完整整数运算 | 0x6D..0x78 与 0x7F..0x8A 的除法、位运算与移位 | 有除零、溢出与环绕值域，或明确保持 `LF-E002` 拒绝 |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 逐迭代可达写入 | 循环体内仅在部分迭代执行的分支写入 | 有逐迭代谓词与终止度量，或明确保持阻止 |
| 导出全局约束 | 宿主写入或导出后只读的模块链接契约 | 有宿主约束或明确拒绝 |
| 全局跨模块 | 导入全局的初始化来源与宿主约束 | 有导入值域或模块链接契约，或明确拒绝 |
| 非整数全局条件 | f32/f64/v128/引用类型全局的已知值域与条件读取 | 有各类型规范化规则，或明确拒绝 |
| 非初始常量假设 | 写入折叠为同一非 0 常量时把该常量作为条件值 | 有不经过零初值的自洽性证明，或明确保持未知 |
| 支配汇合局部来源 | 非首个分支的汇合、异值汇合或循环携带局部在读取处的支配与同值证明 | 有支配关系与逐迭代证明，或明确保持未知 |
| 非局部来源等价 | 参数值、调用结果或内存加载与初始化值相等的证明 | 有调用点值域或加载值域，或明确保持未知 |
| 路径敏感条件（扩展） | 首条件之外的稳定局部、参数、调用结果与内存加载路径选择 | 有逐指令条件窗口或路径谓词，或明确保持两边要求 |
| i64 调用结果（扩展） | 带参数、多结果、间接/尾/函数引用调用的返回值 | 有返回值域、带参数传播与调用上下文证明，或明确保持 `loop-cycle` |
| 间接入口 | 导出、元素段、`ref.func` 目标与 `call_ref` | 有入口实参域约束或明确拒绝 |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C83 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
