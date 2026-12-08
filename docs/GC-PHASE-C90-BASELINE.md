# Wasm-GC Phase C C90 其余有符号递减比较基线

本文件冻结 `gc-phase-c90-baseline-1`。C87 已接受递减后的有符号“大于零”比较 `i32.gt_s`/`i64.gt_s`，迭代次数为 `ceil(初值/步长)`；C89 接受“大于等于零”比较 `i32.ge_s`/`i64.ge_s`，迭代次数为 `floor(初值/步长) + 1`。C90 接受同一规范尾部中其余的有符号比较：`eq`（0x46/0x51）、`ne`（0x47/0x52）、`lt_s`（0x48/0x53）、`le_s`（0x4C/0x57）与字面 0/1 的比较，以及 `gt_s`/`ge_s` 与字面 1 的比较。每个谓词单独证明迭代次数；计数器继续减小而比较恒真的组合按 `loop-cycle` 拒绝。

C90 的可靠性：初值至少为 1，步长沿用 C88 的三类来源且至少为 1，计数器第 k 轮后为 `初值 - k*步长`，严格递减。设比较常量为 K（0 或 1）：

- `gt_s`：停在第一个不大于 K 的值，迭代次数为 `ceil((初值-K)/步长)`；初值不大于 K（仅初值 1、K 为 1）时按 1 次；
- `ge_s`：停在第一个小于 K 的值，迭代次数为 `floor((初值-K)/步长) + 1`；商达到 i64 最大值（步长 1、初值 i64 最大值、K 为 0）时上界溢出，按 `loop-cycle` 拒绝；
- `lt_s`：首轮结果 `初值-步长` 不小于 K 时比较为假，执行 1 次；否则首轮为真，之后计数器继续减小，比较恒真，按 `loop-cycle` 拒绝；
- `le_s`：首轮结果大于 K 时执行 1 次；否则比较恒真，按 `loop-cycle` 拒绝；
- `eq`：序列严格递减，只有首轮结果恰好等于 K 时比较为真并再执行一轮，迭代 2 次；其余 1 次；
- `ne`：只有序列恰好到达 K 时比较为假；要求初值大于 K 且差值整除步长，迭代 `(初值-K)/步长` 次，否则比较恒真，按 `loop-cycle` 拒绝。

所有接受路径的计数器都停留在 `[K - 步长 + 1, K]` 或恰好等于 K，下界不低于 `MIN_SIGNED + 1`，减法不会越出有符号范围，因此不需要额外守卫；上界溢出只出现在 `ge_s` 的商为 i64 最大值时。`lt_s` 与递增形状共用操作码，分析器以 `get`、`sub`、`tee` 三者都指向计数器来区分递减，否则留给递增分支；无符号比较与 2 以上的常量保持 `loop-cycle`。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C90 夹具。每个夹具含两个函数，函数 0（导出 `run`）承载循环，函数 1 不被调用，只用于固定模块形状。十一个正例：i32 初值 6、步长 2 的 `gt_s 1` 执行 3 次，上界与扣费 6；i64 初值 9、步长 4 的 `gt_s 1` 执行 2 次，上界与扣费 4；i32 初值 6、步长 2 的 `ge_s 1` 执行 3 次，上界与扣费 6；i32 初值 2、步长 2 的 `lt_s 0` 与 i64 初值 6、步长 2 的 `lt_s 1`、i32 初值 3、步长 2 的 `le_s 0`、i64 初值 4、步长 2 的 `le_s 1` 各执行 1 次，上界与扣费 2；i32 初值 3、步长 2 的 `eq 1` 与 i64 初值 2、步长 2 的 `eq 0` 各执行 2 次，上界与扣费 4；i32 初值 6、步长 2 的 `ne 0` 执行 3 次，上界与扣费 6；i64 初值 5、步长 2 的 `ne 1` 执行 2 次，上界与扣费 4。三个对照：`gt_s 2`、初值 6、步长 2（分析未知，运行期执行 2 次、扣费 4），`ne 2`、初值 6、步长 2（分析未知，运行期执行 2 次、扣费 4），`eq 0`、初值由未写局部给出（分析未知，运行期初值 0、执行 1 次、扣费 2），三者都保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`。恒真组合（`lt_s`/`le_s` 首轮即为真、`ne` 差值不整除步长）无法在运行期终止，由分析器单测覆盖。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c90-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 递减比较 | 接受 `gt_s`/`ge_s` 与字面 0/1、`lt_s`/`le_s`/`eq`/`ne` 与字面 0/1；按谓词分别计算迭代次数，恒真组合拒绝 |
| 初值与步长 | 初值窗口沿用 C85；步长规则沿用 C88 |
| 等零与递增形状 | 与 C87/C88/C89 完全一致 |
| 源码摘要 | `baa49d9e5dbbecaeb5f9380d7e420becf672c7b0d9fb7610044b911f283df589`（287 个文件，按第 3 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c90_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c90_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C90 修改 `src/gcprofile/gcrun.mbt` 的 `gc_run_loop_trip`：有符号递减分支接受 12 个比较操作码（i32 六个、i64 六个）与 0/1 常量，按谓词计算迭代次数；`lt_s` 与递增形状共用操作码，新增 `get`/`sub`/`tee` 均指向计数器的结构判别；`src/gcprofile/gcrun_test.mbt` 新增 17 项 C90 单测，`src/gcprofile` 共 852 项；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c90_test`；新增 `script/gc_phase_c90_test.py` 与 `script/gc_phase_c90_baseline_test.py`；把 C87/C89 契约的非零比较对照常量从 1 改为 2（C87 的运行期扣费随之从 6 改为 4），C87/C89 契约仍为 155/155。Schema 文件不变。文件数从 285 变为 287，摘要整体变化。复算方式与 C2–C89 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C90 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C1–C89 契约不回归 | C89 契约 155/155、C88 契约 125/125、C87 契约 155/155、C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C75 契约 159/159、C50 契约 125/125；本轮逐脚本复跑全部退出 0 | 满足 |
| `gt_s` 与 1 | i32 初值 6、步长 2：上界与扣费 6（执行 3 次）；i64 初值 9、步长 4：上界与扣费 4（执行 2 次） | 满足 |
| `ge_s` 与 1 | i32 初值 6、步长 2：上界与扣费 6（执行 3 次） | 满足 |
| `lt_s` | i32 初值 2、步长 2 与 i64 初值 6、步长 2：上界与扣费 2（各执行 1 次） | 满足 |
| `le_s` | i32 初值 3、步长 2 与 i64 初值 4、步长 2：上界与扣费 2（各执行 1 次） | 满足 |
| `eq` | i32 初值 3、步长 2、常量 1 与 i64 初值 2、步长 2、常量 0：上界与扣费 4（各执行 2 次） | 满足 |
| `ne` | i32 初值 6、步长 2、常量 0：上界与扣费 6（执行 3 次）；i64 初值 5、步长 2、常量 1：上界与扣费 4（执行 2 次） | 满足 |
| 常量大于 1 对照 | `gt_s 2`、初值 6、步长 2：分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 4 | 满足 |
| `ne` 常量大于 1 对照 | `ne 2`、初值 6、步长 2：分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期扣费 4 | 满足 |
| 未知初值对照 | `eq 0`、初值由未写局部给出：分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期扣费 2 | 满足 |
| 恒真组合守卫 | `lt_s` 首轮即为真、`le_s` 首轮即为真、`ne` 差值不整除步长的 i32/i64 形状：分析器单测判定 `control-flow`/`loop-cycle`，不进入运行期 | 满足（单测） |
| i64 溢出守卫 | i64 最大值、步长 1 的 `ge_s 0`（C89 单测）：分析判定 `control-flow`/`loop-cycle` | 满足（单测） |
| 无环绕证明 | 接受的计数器停在 `[K - 步长 + 1, K]` 或恰好等于 K，下界不低于 `MIN_SIGNED + 1`；分析与运行期都不做额外守卫 | 满足 |
| 前后差分 | C89 源码提交 `2c6dfbc` 构建的 CLI 把十四个夹具全部判为 `control-flow`/`loop-cycle`；C90 构建后十一个正例变为 `branch-graph`/`bounded-loop`（上界与扣费 6/4/6/2/2/2/2/4/4/6/4），三个对照保持（运行期扣费 4/4/2） | 满足 |
| 预算与上界的关系 | 正例 `i32-gt-one` 在 `--fuel 1` 低于 `expected_charge=6` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C90 不改变 Schema；C90 契约测试 `script/gc_phase_c90_test.py` 257/257 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 14 个夹具的原模块与插桩模块共 28 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C89 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c90_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 递减形状分支 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_trip` 的有符号递减分支接受 `eq`/`ne`/`lt_s`/`le_s`/`gt_s`/`ge_s` 的 i32/i64 操作码与 0/1 常量，`lt_s` 通过 `get`/`sub`/`tee` 是否都指向计数器与递增形状区分 |
| 迭代次数 | `src/gcprofile/gcrun.mbt` | 按谓词计算：`gt_s` 向上取整（初值不大于常量时 1 次）、`ge_s` 向下取整加 1（商为 i64 最大值时拒绝）、`lt_s`/`le_s` 仅在首轮可停止时 1 次、`eq` 仅在首轮相等时 2 次、`ne` 仅在差整除步长时 `(初值-K)/步长` |
| 步长与写入 | `src/gcprofile/gcrun.mbt` | 步长来源与循环体写入拒绝沿用 C88；初值至少为 1 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 17 项：四对比较与 0/1 常量、`ge_s` 相等守卫、`gt_s` 相等守卫、常量大于 1、三种恒真组合与 i64 未命中；`src/gcprofile` 共 852 项 |
| 契约测试 | `script/gc_phase_c90_test.py`、`script/gc_phase_c90_baseline_test.py` | 复放 14 个 C90 夹具的插桩、11 个有界正例、3 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、真实产物拒绝与外部差分；后者复算基线身份 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C90 的比较范围与各谓词的迭代次数 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | `src/wasm` 共 106 项、`src/gcprofile` 共 852 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1466 项通过 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c90_test`，输出写入 `docs/evidence/gc_phase_c90_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C90 只证明：在 `gc-restricted-1` 的夹具上，规范递减形状使用 `eq`/`ne`/`lt_s`/`le_s`/`gt_s`/`ge_s` 与字面 0/1 的有符号比较时，只要初值至少为 1、步长满足 C88 的约束，迭代次数与扣费按上表公式计算且与运行期一致；恒真组合、无符号比较、大于 1 的常量与未知初值仍拒绝。C90 不覆盖：

- 无符号比较（`lt_u`/`gt_u`/`le_u`/`ge_u`）与负值域，以及 2 以上的有符号比较常量；
- 初值小于等于 0 的形状（零初值仍按 `loop-cycle` 拒绝）；
- 步长来自表达式或调用结果；
- 循环体内的逐迭代写入、尾调用环、导入调用与间接入口；
- 真实 MoonBit wasm-gc 产物与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 条件窗口中的已知调用 | `if`/`br_if` 条件与写入窗口消费 `i32.wrap_i64` 的已知结果 | 有已知全局/写入不动点的求值顺序，或明确保持未知 |
| 步长来自调用结果 | 零参数直接调用或包裹结果作为步长 | 有非零、至少为 1 与写入证明，或明确保持拒绝 |
| 循环体内同值步长写 | 步长局部在循环体内被写入但每轮折叠为同一已知值 | 有逐轮写入的值域证明，或明确保持 `loop-cycle` |
| i64 递减逐轮刷新 | 循环体内重新调用并由已知结果刷新计数器 | 有逐轮调用的值域与终止证明，或明确保持 `loop-cycle` |
| 表初始化与元素表达式扩展 | 表初始化表达式与元素表达式向量的 0x6A..0x6C（C83 遗留） | 有逐操作码解析与目标枚举，或明确保持 `LF-E002` 拒绝 |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C90 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
