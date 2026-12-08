# Wasm-GC Phase C C82 扩展常量表达式基线

本文件冻结 `gc-phase-c82-baseline-1`。C51–C81 的已知全局与条件窗口只接受 `i32.const`/`i64.const` 字面初始化，或由局部、比较与运算组成的写入窗口。C82 把定义全局的初始化表达式放宽为扩展常量表达式：`i32.add`/`i32.sub`/`i32.mul`（0x6A..0x6C）与 `i64.add`/`i64.sub`/`i64.mul`（0x7C..0x7E），无立即数，按栈从左到右折叠。折叠出的非负整数成为该全局的入口常量，继续参与 C51–C81 的已知值表、条件数组与外层最大不动点。C82 只扩大全局初始化的解析范围；元素段、数据段与表初始化等常量表达式位置保持严格解析，扩展表达式仍按 `LF-E002` 拒绝。

C82 的可靠性：扩展常量表达式的语法与栈效果是确定的，折叠器只解释白名单操作码并要求操作数类型与结果类型匹配；负结果、32 位环绕、i64 溢出、操作数类型不符与尾随字节一律记为未知，而不是猜测值。已知值只来自折叠成功且落在 0..2^31-1（i32）或 0..2^63-1（i64）的表达式，因此不会把“可能不同”的全局当成常量；未知值沿 C81 的规则阻止该全局进入条件数组。范围之外的位置在解码期被拒绝，不进入分析器。C51–C81 的写入窗口、可达图、循环形状、成本、布局与 Schema 均不变。

`gc-phase-c82-baseline-1` 的边界规则如下：

- 来源：类型为可变或不可变 i32/i64 的定义全局，初始化表达式由 `i32.const`、`i64.const` 与 0x6A..0x6C、0x7C..0x7E 组成；`global.get`、`ref.func`、其他数值操作码与尾随指令仍是未知或 `LF-E002`；
- 求值：按栈折叠，每步检查操作数类型（0x6A..0x6C 取两个 i32，0x7C..0x7E 取两个 i64），结果取代两个操作数；只保留非负结果，负数与环绕/溢出记为未知；
- 使用：折叠值进入 `gc_run_global_entry_value`/`gc_run_i64_global_entry_value`，与 C81 的入口常量规则完全相同；可变条目仍须未被导出且外层不动点判定其写入不变；
- 其他位置：元素段偏移、数据段偏移、表初始化与元素表达式使用严格解析器，扩展操作码按 `LF-E002` 拒绝；
- 其他分析：写入窗口、条件可达、入口闭包、循环边界、成本、布局、Schema 与默认 Profile 保持不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C82 夹具。每个夹具沿用 C64/C80 的双函数模块：函数 0（导出 `run`）在站点后读取全局 0 并调用函数 1；函数 1 先把全局 1 折叠写入全局 0，再执行规范递增循环，循环后按全局 2 执行写入全局 1 的 `if`。全局 0 与 1 是可变 i32 6，全局 2 是可变 i32 0；i64 夹具增加全局 3（可变 i64 0）。六个有界正例：全局 1 的入口 `4 + 2` 折叠为 6，入口拷贝写回同一 6；全局 2 的入口与可达写入都经 `4 - 4` 折叠为 0；可达写入 `4 - (2 + 2)` 折叠为 0；不可变全局 2 经 `4 - 4` 折叠为 0，then 臂被收窄排除；i64 全局 3 经 `0 + 0` 折叠为 0；i64 全局 3 经 `2 * 3` 折叠为 6 且条件为 `i64.ne 6`。四个对照：入口 `2 - 4` 折叠为负值保持未知；入口 `(2^31-1) * 2` 环绕保持未知；入口折叠为 6 而可达写入为 0；i64 入口折叠为 0 而可达写入为 1。对照的分析结果保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 8。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c82-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 已知全局来源 | C51–C81 的规则不变；C82 起定义全局的初始化表达式可为扩展常量表达式 `i32.const`/`i64.const` 与 0x6A..0x6C、0x7C..0x7E，折叠出的非负 i32/i64 值作为入口常量；负值、环绕/溢出、操作数类型不符与尾随字节记未知；可变条目仍须未被导出且外层不动点判定写入不变 |
| 常量表达式位置 | 全局初始化接受扩展操作码；元素段偏移、数据段偏移、表初始化与元素表达式保持严格，扩展操作码按 `LF-E002` 拒绝 |
| 源码摘要 | `60dae4d24b887d4797385b5a6d2d6e9eaaecdd3d9c8ee85ea7a51ac16844d49f`（271 个文件，按第 3 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c82_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c82_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C82 修改 `src/wasm/decode_module.mbt`（新增 `skip_const_expr_ext_abs`，全局节放宽，其他位置严格）、`src/proof/second_decode.mbt`（第二解码同步接受）、`src/wasm/gc_shape.mbt` 与 `src/wasm/gc_refs.mbt`（第一套形状扫描接受并维护类型栈）、`src/gcprofile/gcshapescan.mbt`（第二套形状扫描同步）、`src/gcprofile/gcrun.mbt`（新增 `gc_run_const_expr_value` 并接入两个入口值函数）；`src/gcprofile/gcrun_test.mbt` 新增 9 项 C82 单测；`src/wasm/roundtrip_test.mbt` 新增 4 项解码/拒绝测试；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c82_test`；新增 `script/gc_phase_c82_test.py` 与 `script/gc_phase_c82_baseline_test.py`；Schema 文件不变。文件数从 269 变为 271，摘要整体变化。复算方式与 C2–C81 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C82 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C1–C81 契约不回归 | C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C75 契约 159/159、C74 契约 159/159；C2–C81 其余契约逐脚本复跑全部退出 0 | 满足 |
| 扩展入口（i32） | 全局 1 入口 `4 + 2` 折叠为 6，入口拷贝写回同一 6；分析 `branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费都是 8，`static_cost_total=4`、`site_count=2`、可达函数体 2、调用边 1、`max_body_executions=1` | 满足 |
| 扩展条件写 | 全局 2 入口与可达写入都经 `4 - 4` 折叠为 0；结果同上界 8/扣费 8 | 满足 |
| 嵌套扩展写 | 可达写入 `4 - (2 + 2)` 折叠为 0；结果同上 | 满足 |
| 不可变扩展入口 | 不可变全局 2 入口 `4 - 4` 折叠为 0，then 臂被收窄排除；结果同上 | 满足 |
| i64 扩展加法 | 全局 3 入口 `0 + 0` 折叠为 0，条件 `i64.ne 0`，可达写入 `i64.const 0`；结果同上 | 满足 |
| i64 扩展乘法 | 全局 3 入口 `2 * 3` 折叠为 6，条件 `i64.ne 6`，可达写入 6；结果同上 | 满足 |
| 负值折叠对照 | 入口 `2 - 4` 折叠为负值，记为未知；分析保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 8 | 满足 |
| 环绕折叠对照 | 入口 `(2^31-1) * 2` 按 32 位环绕，记为未知；分析与运行期同上，扣费 8 | 满足 |
| 异值写对照 | 入口折叠为 6，可达写入 0；分析与运行期同上，扣费 8 | 满足 |
| i64 异值写对照 | i64 入口折叠为 0，可达写入 1；分析与运行期同上，扣费 8 | 满足 |
| 前后差分 | C81 源码提交 `ff6eebc` 构建的 CLI 对十个夹具全部以 `LF-E002 extended constant expression` 拒绝 `gc-instrument`；C82 构建后六个正例变为 `branch-graph`、上界与扣费 8，四个对照保持 `control-flow`/`loop-cycle`、扣费 8 | 满足 |
| 非白名单操作码 | 全局初始化中的 `i32.div_u`（0x6D）、`i32.rem_u`（0x70）、`i32.shl`（0x74）、`i64.div_s`（0x7F）都由 `gc-instrument` 以 `LF-E002` 拒绝；0x0C 与未知操作码保持拒绝 | 满足 |
| 其他常量位置 | 元素段偏移中的扩展表达式由 `gc-instrument` 以 `LF-E002` 拒绝；该位置不因全局初始化放宽而接受 | 满足 |
| 预算与上界的关系 | 扩展入口正例 `--fuel 1` 低于 `expected_charge=8` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C82 不改变 Schema；C82 契约测试 `script/gc_phase_c82_test.py` 190/190 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 10 个夹具的原模块与插桩模块共 20 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C81 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c82_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 二进制解码 | `src/wasm/decode_module.mbt` | `skip_const_expr_core` 增加 `allow_extended` 参数；`skip_const_expr_ext_abs` 只在 `decode_globals` 放行 0x6A..0x6C、0x7C..0x7E 且无立即数；元素/数据/表位置继续使用严格变体，扩展操作码按 `LF-E002` 拒绝 |
| 第二解码 | `src/proof/second_decode.mbt` | `second_skip_const_expr` 与全局节同步接受六个扩展操作码；0x0C 与其他操作码保持拒绝 |
| 第一套形状扫描 | `src/wasm/gc_shape.mbt`、`src/wasm/gc_refs.mbt` | `shape_scan_const_expr` 接受六个无立即数操作码；`shape_scan_ref_const_expr_typed` 维护 `Array[String]` 类型栈，i32 操作要求两个 i32、i64 操作要求两个 i64，成功后弹二推一、`pushed` 减一、`actual` 置结果类型，类型不符记未知 |
| 第二套形状扫描 | `src/gcprofile/gcshapescan.mbt` | `gc2_shape_const_expr` 与 `gc2_shape_ref_const_expr_typed` 按同一规则接受并维护类型栈，保证两套扫描的清单一致 |
| 入口折叠 | `src/gcprofile/gcrun.mbt` | 新增 `gc_run_const_expr_value(expr, result_kind)`：按栈解释字面常量与六个扩展操作码；`gc_run_global_entry_value`/`gc_run_i64_global_entry_value` 改用它求折叠初始常量 |
| 分析器规则 | `src/gcprofile/gcrun.mbt` | 已知值、条件数组、外层不动点、写入窗口、循环形状、成本、参数传播与布局规则不变 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C82 的扩展初始化折叠、未知条件与其他位置的 `LF-E002` 拒绝 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt`、`src/wasm/roundtrip_test.mbt` | 新增 9 项分析器单测（扩展入口、扩展条件写、嵌套写、不可变入口、i64 加法、i64 乘法、负值、环绕、异值写）与 4 项解码测试（i32/i64 扩展入口接受并往返、0x6D 拒绝、元素偏移保持拒绝）；`src/wasm` 共 102 项、`src/gcprofile` 共 793 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1403 项通过 |
| 契约测试 | `script/gc_phase_c82_test.py`、`script/gc_phase_c82_baseline_test.py` | 复放 10 个 C82 夹具的插桩、6 个有界正例、4 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、非白名单操作码与元素偏移拒绝、外部差分；后者复算基线身份 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c82_test`，输出写入 `docs/evidence/gc_phase_c82_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C82 只证明：在 `gc-restricted-1` 的夹具上，全局初始化中的 i32/i64 add/sub/mul 常量表达式可以被确定地折叠为非负入口常量，折叠值参与 C51–C81 的已知值表与外层不动点，使原本被字面初始化限制的条件收窄与有界循环扩展到这类模块；负值、环绕、类型不符与白名单外操作码保持未知或拒绝。C82 不覆盖：

- 元素段、数据段、表初始化与元素表达式中的扩展常量表达式（继续按 `LF-E002` 拒绝）；
- 初始化表达式中的 `global.get`（导入或先前全局）与 `ref.func`/`ref.null` 组合；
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
| 偏移中的扩展常量表达式 | 元素段、数据段偏移与表初始化的 0x6A..0x6C、0x7C..0x7E | 有逐操作码解析与目标枚举，或明确保持 `LF-E002` 拒绝 |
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

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C82 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
