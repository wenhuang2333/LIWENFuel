# Wasm-GC Phase C C86 有符号递增比较基线

本文件冻结 `gc-phase-c86-baseline-1`。C25/C26 的规范递增形状只接受无符号比较 `i32.lt_u`/`i64.lt_u`；有符号比较会改变零上界与环绕计数器的语义，因此一直被按 `loop-cycle` 拒绝。C86 接受 `i32.lt_s`/`i64.lt_s`，前提是已知上界不超过该类型有符号最大值减去步长：在该区间内，计数器在比较前不会越过有符号最大值，无符号与有符号的顺序对全部参与比较的值一致，迭代次数公式与运行期扣费不变。越过上限时仍按 `loop-cycle` 拒绝，解码层、初值与步长规则不变。

C86 的可靠性：守卫 `bound ≤ MAX_SIGNED - (step - 1)` 保证每个比较前的计数器值不超过 `bound + step - 1`，从而落在 0..MAX_SIGNED；C25/C26 已保证初值、上界与步长非负且步长非零，减法仅在 `step ≥ 1` 时使用，不会下溢。守卫不通过时不执行、不计算上界，直接按未知拒绝。无符号形状的既有路径不变，仍接受全部原有用例。

`gc-phase-c86-baseline-1` 的边界规则如下：

- 有符号递增形状：`local.get`、`i32.add`/`i64.add`、`local.tee`、初值/上界表达式与 `i32.lt_s`/`i64.lt_s`，初值与上界按 C85 的已知值规则求值；
- 无环绕守卫：i32 上界不超过 `2147483647 - (step - 1)`；i64 上界不超过 `9223372036854775807 - (step - 1)`；
- 初值与步长：初值仍须至少为 1，步长仍只接受字面量；
- 无符号形状：`i32.lt_u`/`i64.lt_u` 的接受范围与 C85 完全一致；
- 其他分析：入口闭包、已知值、条件数组、外层不动点、成本、布局、Schema 与默认 Profile 保持不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C86 夹具。每个夹具含两个函数：函数 0（导出 `run`）的规范递增循环使用 `i32.lt_s` 或 `i64.lt_s` 比较，函数 1（`()->i64`）作为可选的已知调用来源。零初值、上界 6、步长 2 的有符号递增循环迭代 3 次，上界与扣费 6；初值 2 的剩余区间为 4，迭代 2 次，上界与扣费 4；初值 6 与上界 6 相等，只执行一次，上界与扣费 2；包裹调用初值 4 与上界 6 执行一次，调用边 1，上界与扣费 2；i64 有符号初值 2 与上界 6 迭代 2 次，上界与扣费 4。两个对照：上界由读取未写 i64 局部的被调函数给出（未知，运行期返回 2），初值由未写 i32 局部给出（分析未知，运行期初值 0、上界 6 执行 3 次），两者都保持 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费分别是 2 与 6。接近有符号最大值、会越过守卫的上界只在分析器单测中构造，不执行长循环。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c86-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 递增比较 | 接受 `i32.lt_s`/`i64.lt_s`；已知上界不超过 `MAX_SIGNED - (step - 1)`，否则按 `loop-cycle` 拒绝 |
| 初值与步长 | 初值至少为 1；步长为 1..上界范围内的字面量；迭代次数按 C85 的剩余区间公式 |
| 无符号形状 | `i32.lt_u`/`i64.lt_u` 与 C85 完全一致 |
| 源码摘要 | `e3951cdcce65d04fdd833162c667618850b1d6878d0c5a4a677f54c3a91068b6`（279 个文件，按第 3 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c86_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c86_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C86 修改 `src/gcprofile/gcrun.mbt` 的 `gc_run_loop_trip`：递增分支的方式标识接受 0x48/0x53，比较操作码校验接受 `i32.lt_s`/`i64.lt_s`，并在求得上界后加入 `MAX_SIGNED - (step - 1)` 守卫；`src/gcprofile/gcrun_test.mbt` 新增 4 项 C86 单测并把 C8 的有符号拒绝单测改为有界，`src/gcprofile` 共 814 项；`script/gc_phase_c8_test.py` 把 `ascending-signed` 从拒绝列表移入有界正例（159/159）；`script/gc_phase_c17_test.py` 与 `script/gc_phase_c18_test.py` 把 `diff-noncanonical` 与 `nonleaf-noncanonical` 从 `control-flow`/`loop-cycle` 对照改判有界（184/184、150/150）；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c86_test`；新增 `script/gc_phase_c86_test.py` 与 `script/gc_phase_c86_baseline_test.py`；Schema 文件不变。文件数从 277 变为 279，摘要整体变化。复算方式与 C2–C85 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C86 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C1–C85 契约不回归 | C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C75 契约 159/159、C50 契约 125/125、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184；C2–C85 其余契约逐脚本复跑全部退出 0 | 满足 |
| 有符号零初值 | 初值 0、上界 6、步长 2、`i32.lt_s`：`branch-graph`/`bounded-loop`/`branch-upper-bound`，上界与扣费 6，`static_cost_total=2`、`site_count=1`、可达函数体 1、调用边 0 | 满足 |
| 有符号非零初值 | 初值 2、上界 6：上界与扣费 4，运行期扣费 4 | 满足 |
| 初值等于上界 | 初值 6、上界 6：上界与扣费 2，运行期扣费 2 | 满足 |
| 包裹调用初值 | `call; i32.wrap_i64` 初值 4、上界 6：上界与扣费 2，可达函数体 2、调用边 1 | 满足 |
| i64 有符号计数 | i64 初值 2、上界 6、步长 2、`i64.lt_s`：上界与扣费 4，运行期扣费 4 | 满足 |
| 未知上界对照 | 上界由读取未写 i64 局部的被调函数给出：分析 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`，运行期扣费 2 | 满足 |
| 未知初值对照 | 初值由未写 i32 局部给出：分析保持 `control-flow`/`loop-cycle`、`expected_charge=2`，运行期扣费 6 | 满足 |
| 无环绕守卫 | 分析器单测以步长 8、上界 `2147483642` 构造 `i32.lt_s` 递增循环，`bound + step - 1` 越过有符号最大值，形状保持 `control-flow`/`loop-cycle`；该夹具不进入运行期契约 | 满足 |
| 前后差分 | C85 身份提交 `802fa33` 构建的 CLI 把七个夹具全部判为 `control-flow`/`loop-cycle`；C86 构建后五个正例变为 `branch-graph`/`bounded-loop`（上界与扣费 6/4/2/2/4），两个对照保持 | 满足 |
| 预算与上界的关系 | 正例 `--fuel 1` 低于 `expected_charge=4` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C86 不改变 Schema；C86 契约测试 `script/gc_phase_c86_test.py` 142/142 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 7 个夹具的原模块与插桩模块共 14 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C85 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c86_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 递增形状分支 | `src/gcprofile/gcrun.mbt` | `gc_run_loop_trip` 的尾部识别把 0x48（`i32.lt_s`）与 0x53（`i64.lt_s`）并入 i32/i64 递增分支 |
| 比较校验 | `src/gcprofile/gcrun.mbt` | i32 分支接受 0x49/0x48 与 0x6A，i64 分支接受 0x54/0x53 与 0x7C |
| 无环绕守卫 | `src/gcprofile/gcrun.mbt` | 有符号比较要求上界不超过 `2147483647 - (step - 1)`（i32）或 `9223372036854775807 - (step - 1)`（i64），否则按 `loop-cycle` 拒绝 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 4 项：有符号 i32 零/非零初值、有符号 i64 初值、有符号守卫拒绝、未知初值；C8 的有符号拒绝单测改为有界；`src/gcprofile` 共 814 项 |
| 契约更新 | `script/gc_phase_c8_test.py` | `ascending-signed` 从拒绝列表移入有界正例（初值 0、上界 3、步长 1），共 159/159 |
| 契约更新 | `script/gc_phase_c17_test.py`、`script/gc_phase_c18_test.py` | `diff-noncanonical` 与 `nonleaf-noncanonical` 的 `i32.lt_s` 循环由 `control-flow`/`loop-cycle` 对照改判 `branch-graph`/`bounded-loop`（上界与扣费 6），共 184/184、150/150 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C86 的有符号接受范围与守卫 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | `src/wasm` 共 106 项、`src/gcprofile` 共 814 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1428 项通过 |
| 契约测试 | `script/gc_phase_c86_test.py`、`script/gc_phase_c86_baseline_test.py` | 复放 7 个 C86 夹具的插桩、5 个有界正例、2 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、真实产物拒绝与外部差分；后者复算基线身份 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c86_test`，输出写入 `docs/evidence/gc_phase_c86_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C86 只证明：在 `gc-restricted-1` 的夹具上，规范递增形状使用有符号比较时，只要已知上界留有步长余量、计数器不会越过有符号最大值，迭代次数与扣费与无符号形状一致；越界守卫、未知初值/上界与步长规则仍拒绝。C86 不覆盖：

- 上界接近或超过 `MAX_SIGNED - (step - 1)` 的有符号循环（守卫拒绝）；
- 无符号比较的负值域与环绕计数器；
- 初值或上界来自运行时值、未知局部或间接调用；
- 步长来自表达式、局部或调用结果；
- 递减形状的有符号比较（递减仍只接受规范无符号形状）；
- 循环体内的逐迭代写入、尾调用环、导入调用与间接入口；
- 真实 MoonBit wasm-gc 产物与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 条件窗口中的已知调用 | `if`/`br_if` 条件与写入窗口消费 `i32.wrap_i64` 的已知结果 | 有已知全局/写入不动点的求值顺序，或明确保持未知 |
| 递减有符号比较 | 规范递减形状的 `i64.lt_s`/有符号零判断 | 有等号与环绕证明，或明确保持拒绝 |
| 步长来源 | 步长来自已知局部、全局或调用结果 | 有非零与整除证明，或明确保持字面量要求 |
| i64 递减逐轮刷新 | 循环体内重新调用并由已知结果刷新计数器 | 有逐轮调用的值域与终止证明，或明确保持 `loop-cycle` |
| 表初始化与元素表达式扩展 | 表初始化表达式与元素表达式向量的 0x6A..0x6C（C83 遗留） | 有逐操作码解析与目标枚举，或明确保持 `LF-E002` 拒绝 |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C86 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
