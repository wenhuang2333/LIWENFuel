# Wasm-GC Phase C C85 非零递增初值基线

本文件冻结 `gc-phase-c85-baseline-1`。C12 起导出函数未写入的 i32 参数可作为规范递增循环的上界，C14/C24 起 i32 初值窗口可折叠常量表达式，C84 起该窗口还可消费 `i32.wrap_i64` 的已知 i64 调用结果；但规范递增循环的初值此前恒须为字面 0，已知非零初值一律按 `loop-cycle` 拒绝。C85 解除该限制：递增初值窗口可以折叠出已知非零值，迭代次数按剩余区间计算——初值不小于上界时按一次执行计，否则按（上界 - 初值）除以步长向上取整。初值仍须至少为 1，步长仍只接受字面量，比较形状仍是 `i32.lt_u`/`i64.lt_u`，二进制解码层不变。

C85 的可靠性：初值与上界都来自 C25/C26/C48/C84 已证明非负的已知值域，无符号比较与算术在非负区间一致；剩余区间用减法与除法计算，除法前先比较上界与初值，避免减法为负；规范递增循环在循环体之后测试条件，因此任何初值都至少执行一次，公式取最大值 1 与运行期一致。初值表达式含未知值、负值、类型不符、写计数器或控制流时窗口仍失败；步长窗口含调用或非常量时仍按 `loop-cycle` 拒绝。

`gc-phase-c85-baseline-1` 的边界规则如下：

- 递增形状：初值窗口接受已知非零 i32/i64 值（`i32.const`/`i64.const`、已知局部、已知全局、已知调用结果与 C84 的 `i32.wrap_i64`），初值须在 1..2^31-1（i32）或 1..2^63-1（i64）；
- 迭代次数：初值不小于上界时为 1；否则为 ceil((上界 - 初值) / 步长)，步长仍为 1..上界范围内的字面量；
- 比较与回边：仍要求 `local.get`、`i32.add`/`i64.add`、`local.tee` 与 `i32.lt_u`/`i64.lt_u`，形状识别不变；
- 递减形状：C7/C8 的递减初值规则不变；
- 其他分析：入口闭包、已知值、条件数组、外层不动点、成本、布局、Schema 与默认 Profile 保持不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C85 夹具。每个夹具含两个函数：函数 0（导出 `run`）的递增循环初值窗口写入 i32/i64 计数器，函数 1（`()->i64`）作为可选的已知调用来源。零初值回归从 0 递增到上界 6、步长 2，迭代 3 次，上界与扣费 6；字面初值 2 的区间为 4，迭代 2 次，上界与扣费 4；初值 6 与上界 6 相等、初值 8 大于上界，二者都只执行一次，上界与扣费 2；包裹调用初值 4 与上界 6 同区间，迭代一次，上界与扣费 2，调用边 1；i64 初值 2 与上界 6 迭代 2 次，上界与扣费 4。两个对照：上界由读取未写 i64 局部的被调函数给出（结果未知，运行期返回 2），初值由未写 i32 局部给出（分析未知，运行期初值 0、上界 6 执行 3 次），两者都保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费分别是 2 与 6。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c85-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 递增初值 | 初值窗口接受已知非零 i32/i64 值；初值不小于上界时按一次执行计；初值仍须至少为 1 |
| 迭代次数 | 初值小于上界时为 ceil((上界 - 初值) / 步长)；步长仍为字面量 |
| 递减形状 | 维持 C7/C8 与 C84 的递减初值/步长规则 |
| 源码摘要 | `0967deee764dc1a706881e8d8dfe9518b015ffad66bc3d39ac130daaa8d92d3f`（277 个文件，按第 3 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c85_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c85_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C85 修改 `src/gcprofile/gcrun.mbt` 的 `gc_run_loop_trip`：递增分支不再要求初值为 0，改按初值与上界计算迭代次数（初值不小于上界取 1，否则对剩余区间做除法并向上取整）；`src/gcprofile/gcrun_test.mbt` 新增 6 项 C85 单测；`script/gc_phase_c84_test.py` 把 `i32-wrap-ascend-init` 改判有界（138/138）；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c85_test`；新增 `script/gc_phase_c85_test.py` 与 `script/gc_phase_c85_baseline_test.py`；Schema 文件不变。C85 更正 C84 基线文档中把 i32 窗口完整整数运算列为后续项的两处表述：0x6D..0x78 自 C25/C26 起已在初值/上界窗口内接受。文件数从 275 变为 277，摘要整体变化。复算方式与 C2–C84 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C85 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C1–C84 契约不回归 | C84 契约 138/138、C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C75 契约 159/159、C50 契约 125/125；C2–C84 其余契约逐脚本复跑全部退出 0 | 满足 |
| 零初值回归 | 初值字面 0、上界 6、步长 2：`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费 6，`static_cost_total=2`、`site_count=1`、可达函数体 1、调用边 0 | 满足 |
| 非零字面初值 | 初值 2、上界 6：声明的上界与扣费 4，`max_body_executions=1`（调用图计数），运行期扣费 4 | 满足 |
| 初值不小于上界 | 初值 6 或 8、上界 6：上界与扣费 2，运行期扣费 2，证明公式取一次执行 | 满足 |
| 包裹调用初值 | `call; i32.wrap_i64` 初值 4、上界 6：上界与扣费 2，可达函数体 2、调用边 1，运行期扣费 2 | 满足 |
| i64 计数 | i64 初值 2、上界 6、步长 2：上界与扣费 4，运行期扣费 4 | 满足 |
| 未知上界对照 | 上界由读取未写 i64 局部的被调函数给出：分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 2 | 满足 |
| 未知初值对照 | 初值由未写 i32 局部给出：分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期初值 0、扣费 6 | 满足 |
| 前后差分 | C84 身份提交 `72aa073` 构建的 CLI：零初值回归已是 `branch-graph`/`bounded-loop`，五个非零正例与两个对照全部为 `control-flow`/`loop-cycle`；C85 构建后五个非零正例变为有界，两个对照保持 | 满足 |
| 预算与上界的关系 | 正例 `--fuel 1` 低于 `expected_charge=4` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C85 不改变 Schema；C85 契约测试 `script/gc_phase_c85_test.py` 159/159 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 8 个夹具的原模块与插桩模块共 16 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C84 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c85_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 递增迭代计算 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_trip` 的 i32/i64 递增分支去掉初值必须为 0 的前置拒绝；初值不小于上界时 `trip=1`，否则 `span = 上界 - 初值`，`trip = span / step`，余数非零再加一 |
| 初值窗口 | `src/gcprofile/gcrun.mbt` | i32 初值用 `gc_run_loop_expression_value`（含 C84 的 `i32.wrap_i64`），i64 初值用 `gc_run_i64_expression_value`；负值、零与未知值仍由窗口拒绝，递减形状不变 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 6 项：非零 i32 初值、初值小于上界、初值等于或大于上界、包裹调用初值、非零 i64 初值、未知初值；`src/gcprofile` 共 810 项 |
| 契约更新 | `script/gc_phase_c84_test.py` | `i32-wrap-ascend-init` 从 `loop-cycle` 对照改判有界（上界与扣费 2、可达函数体 2、调用边 2），共 138/138 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C85 的递增初值接受范围与迭代次数公式 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | `src/wasm` 共 106 项、`src/gcprofile` 共 810 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1424 项通过 |
| 契约测试 | `script/gc_phase_c85_test.py`、`script/gc_phase_c85_baseline_test.py` | 复放 8 个 C85 夹具的插桩、6 个有界正例、2 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、真实产物拒绝与外部差分；后者复算基线身份 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c85_test`，输出写入 `docs/evidence/gc_phase_c85_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C85 只证明：在 `gc-restricted-1` 的夹具上，规范递增循环的初值窗口可由已知非零值填充，迭代次数按剩余区间计算，且零初值路径、未知初值/上界与步长规则不变。C85 不覆盖：

- 负初值或环绕初值（仍记未知并按 `loop-cycle` 拒绝）；
- 初值窗口中的除法、取余、移位等运算的白名单外操作码与未知操作数；
- 步长来自表达式、局部或调用结果（仍只接受字面量）；
- 计数器的有符号比较（规范形状仍为 `lt_u`）；
- 递减形状的初值区间计算（递减按 `init / step` 整除规则）；
- 循环体内的逐迭代写入、尾调用环、导入调用与间接入口；
- 真实 MoonBit wasm-gc 产物与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 跨类型转换窗口 | `i64.extend_i32_s/u` 与有符号扩展进入 i32/i64 窗口 | 有类型栈与值域规则，或明确拒绝 |
| 递减初值区间 | 非整除递减初值与剩余迭代计算 | 有整除或有界步长证明，或明确保持 `loop-cycle` |
| 步长来源 | 步长来自已知局部、全局或调用结果 | 有非零与整除证明，或明确保持字面量要求 |
| 有符号递增比较 | `i32.lt_s`/`i64.lt_s` 的规范递增形状与负值域 | 有值域与终止证明，或明确保持 `lt_u` |
| i64 递减逐轮刷新 | 循环体内重新调用并由已知结果刷新计数器 | 有逐轮调用的值域与终止证明，或明确保持 `loop-cycle` |
| 表初始化与元素表达式扩展 | 表初始化表达式与元素表达式向量的 0x6A..0x6C（C83 遗留） | 有逐操作码解析与目标枚举，或明确保持 `LF-E002` 拒绝 |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C85 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
