# Wasm-GC Phase C C89 有符号非负递减比较基线

本文件冻结 `gc-phase-c89-baseline-1`。C87 已接受递减后的有符号“大于零”比较 `i32.gt_s`/`i64.gt_s`：循环停在第一个非正计数器，迭代次数为 `ceil(初值/步长)`。C89 接受同一规范尾部中的有符号“大于等于零”比较 `i32.ge_s`（0x4E）/`i64.ge_s`（0x59）：循环在计数器非负时继续，停在第一个负值，迭代次数为 `floor(初值/步长) + 1`。该形状使不可整除的初值也能有界：初值 5、步长 2 执行 3 次，而等零递减形状因缺少精确零点仍必须拒绝。

C89 的可靠性：初值至少为 1，步长沿用 C88 的三类来源且至少为 1；第 k 次迭代后计数器为 `初值 - k*步长`，循环在第 `floor(初值/步长) + 1` 次后停在负值，计数器落在 `[-步长, -1]`，下界不低于 `MIN_SIGNED + 1`，减法不会越出有符号范围，因此不需要额外守卫。迭代次数为 `商 + 1`，当商达到 i64 最大值（步长 1、初值为 i64 最大值）时上界无法表示，按 `loop-cycle` 拒绝。比较的操作数固定为计数器和字面零，操作码固定为 `ge_s`；零初值、非零比较常量、未知初值与越界初值都不执行、不计算上界。

`gc-phase-c89-baseline-1` 的边界规则如下：

- 非负递减形状：`local.get`、步长（字面量或 C88 的已知局部/全局）、`i32.sub`/`i64.sub`、`local.tee`、`i32.const 0`/`i64.const 0`、`i32.ge_s`/`i64.ge_s`、`br_if`，计数器局部在循环内只由该 `local.tee` 写入；
- 初值与步长：初值窗口沿用 C85 的已知值规则且至少为 1；步长规则与 C88 完全一致（至少为 1、局部不得是计数器且循环体内不得写入）；
- 迭代次数：`floor(初值 / 步长) + 1`；商为 i64 最大值时上界溢出，按 `loop-cycle` 拒绝；
- 等零与大于零递减形状：接受范围与 C87/C88 完全一致；
- 递增形状：接受范围与 C86/C88 完全一致；
- 其他分析：入口闭包、已知值、条件数组、外层不动点、成本、布局、Schema 与默认 Profile 保持不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C89 夹具。每个夹具含两个函数，函数 0（导出 `run`）承载循环，函数 1 不被调用，只用于固定模块形状。i32 初值 6、步长 2 执行 4 次，上界与扣费 8；i32 初值 5、步长 2 的不可整除循环执行 3 次，上界与扣费 6；i64 初值 6、步长 2 执行 4 次，上界与扣费 8；i64 初值 9、步长 4 的不可整除循环执行 3 次，上界与扣费 6；局部步长 2、i32 初值 6 的循环执行 4 次，上界与扣费 8。三个对照：零初值、步长 1（分析未知，运行期执行 1 次），比较常量为 1、初值 6、步长 2（分析未知，运行期执行 3 次），初值由未写局部给出（分析未知，运行期初值 0、执行 1 次），三者都保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费分别是 2、6、2。上界溢出路径（i64 最大值、步长 1）无法在运行期驱动，由分析器单测覆盖。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c89-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 递减比较 | 接受 `i32.gt_s`/`i64.gt_s` 与 `i32.ge_s`/`i64.ge_s` 与字面零；非负形状按 `floor(初值/步长) + 1` |
| 初值与步长 | 初值窗口沿用 C85；步长规则沿用 C88 |
| 等零与递增形状 | 与 C87/C88 完全一致 |
| 源码摘要 | `034643f085109eb3d7f25ec2e7cdaac2906b2a6577aa731cff4706d098edea6d`（285 个文件，按第 3 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c89_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c89_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C89 修改 `src/gcprofile/gcrun.mbt` 的 `gc_run_loop_trip`：递减分支的尾部操作码从 0x4A/0x55 扩展到 0x4E/0x59，i32/i64 分组与零常量校验按新操作码识别，迭代次数改为 `floor(初值/步长) + 1` 并新增商为 i64 最大值的溢出拒绝；`src/gcprofile/gcrun_test.mbt` 新增 9 项 C89 单测，`src/gcprofile` 共 835 项；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c89_test`；新增 `script/gc_phase_c89_test.py` 与 `script/gc_phase_c89_baseline_test.py`；Schema 文件不变。文件数从 283 变为 285，摘要整体变化。复算方式与 C2–C88 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C89 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C1–C88 契约不回归 | C88 契约 125/125、C87 契约 155/155、C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C25 契约 118/118、C16 契约 222/222、C15 契约 188/188、C50 契约 125/125；C2–C88 其余契约逐脚本复跑全部退出 0 | 满足 |
| 常量初值 | 初值 6、步长 2：`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费 8，`static_cost_total=2`、`site_count=1`、可达函数体 1、调用边 0 | 满足 |
| 不可整除初值 | 初值 5、步长 2：上界与扣费 6，运行期扣费 6（执行 3 次） | 满足 |
| i64 常量初值 | i64 初值 6、步长 2：上界与扣费 8；i64 初值 9、步长 4：上界与扣费 6 | 满足 |
| 局部步长 | 步长局部 2、i32 初值 6：上界与扣费 8（C88 步长来源与 C89 形状组合） | 满足 |
| 零初值对照 | 初值 0、步长 1：分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 2 | 满足 |
| 非零比较常量对照 | 比较常量为 1、初值 6、步长 2：分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期扣费 6 | 满足 |
| 未知初值对照 | 初值由未写局部给出：分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期扣费 2 | 满足 |
| 上界溢出守卫 | i64 最大值、步长 1：分析器单测判定 `control-flow`/`loop-cycle`，不进入运行期 | 满足（单测） |
| 无环绕证明 | 计数器停在 `[-步长, -1]`，下界不低于 `MIN_SIGNED + 1`；分析与运行期都不做额外守卫 | 满足 |
| 前后差分 | C88 源码提交 `d1c3559` 构建的 CLI 把八个夹具全部判为 `control-flow`/`loop-cycle`；C89 构建后五个正例变为 `branch-graph`/`bounded-loop`（上界与扣费 8/6/8/6/8），三个对照保持 | 满足 |
| 预算与上界的关系 | 正例 `--fuel 1` 低于 `expected_charge=8` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C89 不改变 Schema；C89 契约测试 `script/gc_phase_c89_test.py` 155/155 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 8 个夹具的原模块与插桩模块共 16 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C88 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c89_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 递减形状分支 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_trip` 的递减尾部接受 0x4A/0x55（`gt_s`）与 0x4E/0x59（`ge_s`），i32/i64 分组按操作码识别 |
| 迭代次数 | `src/gcprofile/gcrun.mbt` | `gt_s` 保持 `ceil(初值/步长)`；`ge_s` 使用 `floor(初值/步长) + 1`，商为 i64 最大值时按 `loop-cycle` 拒绝 |
| 步长与写入 | `src/gcprofile/gcrun.mbt` | 步长来源与循环体写入拒绝沿用 C88；初值至少为 1 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 9 项：i32/i64 常量与不可整除、局部步长、零初值、非零比较常量、未知初值、i64 最大值溢出；`src/gcprofile` 共 835 项 |
| 契约测试 | `script/gc_phase_c89_test.py`、`script/gc_phase_c89_baseline_test.py` | 复放 8 个 C89 夹具的插桩、5 个有界正例、3 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、真实产物拒绝与外部差分；后者复算基线身份 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C89 的非负递减接受范围与迭代次数公式 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | `src/wasm` 共 106 项、`src/gcprofile` 共 835 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1449 项通过 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c89_test`，输出写入 `docs/evidence/gc_phase_c89_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C89 只证明：在 `gc-restricted-1` 的夹具上，规范递减形状使用与字面零的有符号非负比较时，只要初值至少为 1、步长满足 C88 的约束，迭代次数与扣费按 `floor(初值/步长) + 1` 计算且与运行期一致；零初值、非零比较常量、未知初值与上界溢出仍拒绝。C89 不覆盖：

- 递减比较使用 `le_s`、与 1 或不等于零的比较，以及无符号比较的负值域；
- 初值小于等于 0 的形状（零初值仍按 `loop-cycle` 拒绝）；
- 步长来自表达式或调用结果；
- 循环体内的逐迭代写入、尾调用环、导入调用与间接入口；
- 真实 MoonBit wasm-gc 产物与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 条件窗口中的已知调用 | `if`/`br_if` 条件与写入窗口消费 `i32.wrap_i64` 的已知结果 | 有已知全局/写入不动点的求值顺序，或明确保持未知 |
| 递减形状的其余比较 | `le_s`、与 1 比较、不等于零等形式 | 有等号与环绕证明，或明确保持拒绝 |
| 步长来自调用结果 | 零参数直接调用或包裹结果作为步长 | 有非零、至少为 1 与写入证明，或明确保持拒绝 |
| 循环体内同值步长写 | 步长局部在循环体内被写入但每轮折叠为同一已知值 | 有逐轮写入的值域证明，或明确保持 `loop-cycle` |
| i64 递减逐轮刷新 | 循环体内重新调用并由已知结果刷新计数器 | 有逐轮调用的值域与终止证明，或明确保持 `loop-cycle` |
| 表初始化与元素表达式扩展 | 表初始化表达式与元素表达式向量的 0x6A..0x6C（C83 遗留） | 有逐操作码解析与目标枚举，或明确保持 `LF-E002` 拒绝 |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C89 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
