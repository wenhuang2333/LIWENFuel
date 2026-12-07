# Wasm-GC Phase C C35 i64 参数基线

本文件冻结 `gc-phase-c35-baseline-1`：导出函数的 i64 参数由 `--arg` 绑定（1..2^63-1）后，作为已知 i64 叶子进入 C33/C34 的 i64 表达式窗口。i64 循环的递减初值或递增上界可以直接读取该参数，也可以与该参数做 0x7C..0x8A 的 i64 二元运算后使用。函数体写入该参数、缺失参数、零值与超出 1..2^63-1 的参数值保持未知。C8/C10 的 i64 循环形状、步长与比较操作码不变：

- i64 递减：`<已知 i64 参数 | 已知 i32 参数经扩展 | i32 叶子表达式 | i64.const C | global.get G | local.get L>; local.set L0; loop … local.get L0; i64.const S; i64.sub; local.tee L0; i64.eqz; i32.eqz; br_if 0; end`；
- i64 递增：`i64.const 0; local.set L0; loop … local.get L0; i64.const S; i64.add; local.tee L0; <已知 i64 参数表达式 | 已知 i32 参数表达式 | i64 旋转表达式>; i64.lt_u; br_if 0; end`；
- i32 递减与递增仍按 C7–C34 的常量、已知局部、`global.get`、表达式窗口与比较窗口规则；
- i64 步长仍只接受常量，i64 窗口不写局部、不读循环计数器。

参数传播的边界与 C33/C34 相同：i32 参数可经 `--arg` 绑定，或在被调函数上由 C13–C19 的已知元组传播；被调函数的 i64 参数不参与 C13–C19 的传播（传播仍要求全部参数为 i32），因此 i64 参数叶子只来自导出函数的 `--arg` 绑定。i64 参数以 i64 入栈，可以继续参与 i64 二元运算、i64 比较、i32 比较或扩展；i32 叶子、i32 运算与 i32/i64 比较结果仍以 i32 入栈，须经比较或扩展回到 i64。函数体写入参数时，参数值与由它派生的入口直线段局部一起失效。

`gc-run` 的位置实参按导出签名逐槽传递：i64 槽位的值在交给 V8 执行器时加上 `i64:` 前缀，内嵌脚本把它转换为 `BigInt`；wasm5 直接接收十进制文本。i32 槽位不加前缀，因此 C12–C34 的 i32 参数夹具行为不变。报告仍为 `gc-run-report-v2` 的 32 个字段，形状仍区分 `flat`、`call-graph`、`branch-graph` 与 `control-flow`。C35 的边界规则如下：

- i64 初值/上界接受字面 `i64.const`、已知 i64/i32 全局的 `global.get`、已知 i64/i32 局部的 `local.get`、已知 i32/i64 参数的 `local.get`、`i32.const`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较与 0xAC/0xAD 的 i32-to-i64 扩展；
- 已知 i64 参数须为 1..2^63-1，且函数体内没有对该参数的写入；零值、负值与缺失参数保持未知；
- 已知 i32 参数仍须为 1..2^31-1 且函数体不写；两种参数叶子都须经比较或扩展回到 i64；
- 参数叶子、i32 算术结果、i32 比较结果都必须经比较或扩展回到 i64；i64 比较结果同样须扩展；
- 窗口内不允许 `local.set`/`local.tee`、计数器读取或其他操作码；
- 循环步长仍只接受常量，计数器写入、间接调用与边权重规则沿用 C7–C34；
- 报告字段、枚举与默认 Profile 的关闭目录不变。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行参数夹具。C35 契约在 V8 上核对实际扣费等于声明的上界，在 wasm5 上只比较语义；两个引擎的 `run_sha256` 仍参与既有确定性规则。混合签名夹具 `run(i32, i64)` 同时验证逐槽前缀只作用于 i64 位置。写入参数夹具先写入字面 6 再计数，零参数夹具的上界是 `0 + 1 = 1`，两者运行时都会终止，因此可以直接核对 fail-closed 形状下的实际扣费。

C35 只改分析器对 i64 参数的绑定、CLI 的逐槽实参前缀与帮助文本，不改变插桩布局、成本模型、Profile 或 Schema；C35 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c34-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

本文件记录 C35 冻结时的测量，自 2026-12-07 起取代 `gc-phase-c34-baseline-1`。C34 的 i64 旋转、C33 的 i32 参数叶子、C32 的 i32 二元算术、C31 的 i32 比较、C30 的 i32 叶子、C29 的 i64 比较窗口、C28 的已知 i64 局部来源、C27 的纯 i64 表达式窗口、C26 的 i64 全局来源、C25 的比较窗口、C24 的纯 i32 表达式窗口、C23 的 i32 全局循环边界、C22 的已知全局值、C20/C21 的全部 i32 二元算术、C19 的元组传播与 C7–C18 的循环族保持不变；C35 只补上 i64 参数作为已知 i64 叶子。C34 的源码摘要不再表示当前行为，C34 文档与证据保留为历史测量。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c35-baseline-1` |
| 冻结日期 | 2026-12-07 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 形状原因 | `straight-line`、`acyclic-calls`、`acyclic-branches`、`bounded-loop`、`control-opcode`、`loop-cycle`、`indirect-call`、`call-cycle`、`import-call`、`imported-export` |
| 有界循环形状 | C10 的四种规范形状；i32 递减初值与 i32 递增上界可按 C12–C34 的实参、局部、i32 全局常量、表达式窗口与比较窗口取得；i64 递减初值与 i64 递增上界可取自 `i64.const`、`i32.const`、已知不可变 i64/i32 全局、入口直线段单次赋值的已知 i64/i32 局部、已知 i32 参数（`--arg` 或调用点传播）、已知 i64 参数（`--arg`，1..2^63-1）、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较与 0xAC/0xAD 的扩展组成的纯 i64 表达式窗口；多值/多参数时逐个候选元组独立计算 |
| 参数传播 | 被调函数至少有一个参数、全部参数为 i32、不在函数导出/元素段/常量 `ref.func` 声明集合中；实参由调用指令前的栈窗口求值：白名单 `i32.const`/`local.get`/已知不可变 i32 全局的 `global.get`/`local.set`/`local.tee`、0x6A..0x78 的全部 i32 二元运算与 0x45..0x4F 的比较，32 位环绕后只记录 1..2^31-1；比较为真得 1，为假与 `i32.eqz` 保持未知；同值元组按单值传播；异值元组对每个去重后的候选元组计算函数体最大成本与循环边权重，候选元组继续传给下游；i64 参数不参与该传播 |
| 局部传播 | 非参数 i32 局部在首个控制流指令前恰好一次 `local.set` 或 `local.tee`，来源为 1..2^31-1 常量、已知参数/局部、已知的链式 tee、真值比较或 i32 二元算术；参数被写入、局部多次写入或赋值位于控制流之后时不声明上界 |
| i64 表达式窗口 | 白名单 `i64.const`、`i32.const`、已知 i64 局部与已知 i32/i64 局部/i32/i64 参数（i32 来自 C12 的 `--arg` 绑定或 C13–C19 的已知元组传播，i64 来自 C35 的 `--arg` 绑定）的 `local.get`、已知不可变 i64/i32 全局的 `global.get`、0x7C..0x8A 的 i64 二元运算、0x6A..0x78 的 i32 二元运算、0x45..0x5A 的 i32/i64 比较与 0xAC/0xAD 的 i32-to-i64 扩展；求值维护 i32/i64 类型，i32 叶子、i32 算术与 i32/i64 比较产生 i32，扩展转回 i64，i64 二元运算只取 i64；i32 操作数与结果须在 1..2^31-1 且按 32 位环绕，i64 操作数与结果须在 1..2^63-1，加法/乘法先检查溢出，移位与旋转量取低 6 位，旋转结果按 64 位环绕；参数写入、多次写入、控制流之后的赋值、计数器读取、零值 i32/i64 叶子与参数、零/负/溢出 i32 运算结果、假比较、`i32.eqz`、`i64.eqz`、未比较或未扩展的 i32 结果、`local.set`/`local.tee`、移入符号位的旋转与其他操作码保持未知 |
| 参数实参协议 | 位置实参与导出签名逐槽对应；i64 槽位在 V8 执行器前加 `i64:` 前缀并转换为 `BigInt`，wasm5 接收十进制文本；i32 槽位不加前缀 |
| 调用操作码 | 直接 `call`（0x10）与直接 `return_call`（0x12）连直接边；`call_indirect`（0x11）与 `return_call_indirect`（0x13）在 C9 枚举条件成立时连全部目标边；`call_ref`（0x14）与 `return_call_ref`（0x15）为 `indirect-call` |
| 循环内调用 | 0x10、0x12 与可枚举 0x11 按外侧迭代次数加权；多值/多参数函数体按每个候选元组的迭代次数取最大；不可枚举 0x11、0x13、0x14、0x15 使循环保持 `loop-cycle` 或 `indirect-call` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程，仅语义可比） |
| 源码摘要 | `5be8cc41bea670a7603d5e952b7054c8eb4b335976b40202c734ee4364e3aaf0`（177 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c35_test.txt`（门禁输出）、`docs/evidence/gc_phase_c35_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c35_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C35 在 `gc_run_known_params` 增加 i64 参数绑定，在 `gc_run_known_i64_local_values` 用真实参数元组播种 i64 参数并让参数写入失效，把函数体的参数元组从边权重层传到 i64 局部层，新增 `gc_run_export_indices`/`gc_run_export_param_kinds` 供 CLI 判断逐槽类型；`cmd/liwenfuel/gc_run.mbt` 按导出签名给 i64 位置加 `i64:` 前缀，`cmd/liwenfuel/v8_exec_embed.mbt` 把它转换为 `BigInt`；`script/check.sh` 纳入新契约，并新增 `script/gc_phase_c35_test.py` 与 `script/gc_phase_c35_baseline_test.py`；Schema 文件、C34 契约与其余脚本不变。文件数从 175 变为 177，摘要整体变化。复算方式与 C2–C34 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C35 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| C4–C34 契约不回归 | 完整门禁中 C34 契约 106/106、C33 契约 132/132、C32 契约 106/106、C31 契约 106/106、C30 契约 111/111、C29 契约 106/106、C28 契约 106/106、C27 契约 111/111、C26 契约 89/89、C25 契约 118/118、C24 契约 118/118、C23 契约 89/89、C22 契约 106/106、C21 契约 191/191、C20 契约 174/174、C19 契约 157/157、C18 契约 140/140、C17 契约 174/174、C16 契约 217/217、C15 契约 183/183、C14 契约 189/189、C13 契约 195/195、C12 契约 109/109、C11 契约 195/195、C10 契约 168/168、C9 契约 118/118、C8 契约 153/153、C7 契约 106/106、C6 契约 162/162、C5 契约 134/134、C4 契约 106/106 项通过 | 满足 |
| i64 参数递减初值 | `run(i64)` 的局部 1 从参数复制，`--arg 6`、步长 2；报告 `branch-graph`/`bounded-loop`，上界 6，`static_cost_total=2`，V8 实际扣费 6 且 `status=passed` | 满足 |
| i64 参数递增上界 | 上界窗口 `local.get 0; i64.const 1; i64.add` 在 `--arg 5` 下得 6，步长 2；3 次迭代得上界 6；实际扣费 6 | 满足 |
| i64 参数算术上界 | 上界窗口 `local.get 0; i64.const 3; i64.add` 在 `--arg 5` 下得 8，步长 2；4 次迭代得上界 8；实际扣费 8 | 满足 |
| 写入的 i64 参数 | 函数体先 `i64.const 6; local.set 0`，再把参数复制到计数器；参数值失效，报告 `control-flow`/`loop-cycle`、`expected_charge=2`；运行时从 6 递减，实际扣费 6 | 满足 |
| 零值 i64 参数 | 同一递增夹具给 `--arg 0`；零值不在 1..2^63-1，窗口保持未知，报告 `control-flow`/`loop-cycle`；运行时上界 `0 + 1 = 1`，循环执行 1 次，实际扣费 2 | 满足 |
| 混合签名逐槽前缀 | `run(i32, i64)` 以 `--arg 3 --arg 6` 调用，i32 槽位不加前缀、i64 槽位加 `i64:`；i64 参数作为递减初值得上界 6，实际扣费 6 | 满足 |
| 预算与上界的关系 | 递减夹具 `--fuel 1` 低于 `static_cost_total=2` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 递增夹具 `--engine both` 同时产出 v8 与 wasm5，两者都执行；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C35 不改变 Schema；C35 契约测试 `script/gc_phase_c35_test.py` 123/123 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 6 个夹具的原模块与插桩模块共 12 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 函数引用调用与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C34 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c35_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见第 6 节 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 分析器规则 | `src/gcprofile/gcrun.mbt` | `gc_run_known_params` 同时绑定 i32（1..2^31-1）与 i64（1..2^63-1）参数；`gc_run_known_i64_local_values` 增加 `param_kinds`/`param_values` 参数并用真实参数元组播种 i64 参数，任何参数写入使其失效；`gc_run_apply_edge_weights` 接收每个函数体的参数元组，上下文改为 `(known_values, param_values)`；新增 `gc_run_export_indices` 与 `gc_run_export_param_kinds` 按导出名解析函数索引与参数类型 |
| CLI | `cmd/liwenfuel/gc_run.mbt`、`cmd/liwenfuel/v8_exec_embed.mbt` | `gc-run` 读取导出参数类型，把 i64 位置的实参加上 `i64:` 前缀后交给 V8 执行器，wasm5 保持原始十进制文本；内嵌脚本把带前缀实参转换为 `BigInt`，其余转换为 `Number`；帮助文本说明 i64 参数叶子 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | C12 的 i64 参数计数测试改为 C35 有界期望；新增 6 项：参数递减初值、参数递增上界、参数算术上界、写入参数、缺失参数、零参数；`src/gcprofile` 共 523 项，在 native、wasm、wasm-gc、js 四个后端通过 |
| 契约测试 | `script/gc_phase_c35_test.py`、`script/gc_phase_c35_baseline_test.py` | 前者复放 6 个夹具的插桩、参数递减/递增/算术、写入参数、零参数、混合签名、预算差异、双引擎、确定性、`-o`、Schema、负例与外部差分；后者复算基线身份并重放全部 6 个夹具与预算差异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c35_test`，输出写入 `docs/evidence/gc_phase_c35_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C35 只证明：在 `gc-restricted-1` 的转换指令夹具上，导出函数的 i64 参数可以经 `--arg` 进入 i64 表达式窗口，并按 C8/C10 的循环规则计算上界。C35 不覆盖：

- 假 i32 比较、`i32.eqz` 与已知 0 的表示；
- i64 参数在被调函数上的元组传播（传播仍只覆盖全 i32 参数）；
- i64 窗口内的 `local.set`/`local.tee`、计数器读取与调用结果；
- 多次写入但各次同值的局部、支配关系与分支汇合后的已知值；
- 循环步长的表达式（步长仍只接受常量）；
- 零值、负值与溢出结果的已知表示；
- 导入全局、可变全局、`global.get` 或 `ref.*` 初始化的全局；
- i32 循环的 i64 窗口或 i64 循环的 i32 窗口；
- 内存加载、块参数或栈上更早的值作为循环条件或实参来源；
- 被导出、出现在元素段或被常量 `ref.func` 引用的函数体作为参数传播目标；
- f32/f64/引用类型参数与混合类型元组；
- 调用环、递归、导入调用、不可枚举间接调用、`call_ref`/`return_call_ref` 与真实 MoonBit `wasm-gc` 产物；
- 逐调用边绑定权重与收据签发。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 零值与比较 | 已知 0 的表示、假比较与 `i32.eqz`/`i64.eqz` 作为 0/1 值 | 已知值域能同时表达 0 与 1，且不把 0 当作循环上界 |
| 旋转零操作数 | 0 作为 `i64.rotl`/`i64.rotr` 的操作数或旋转量 | 已知值域能表达 0 且不把 0 当作上界，或明确保持 `loop-cycle` |
| i64 元组传播 | 被调函数的 i64/f32/f64/引用类型参数逐槽传播 | 有各类型的已知值域与规范化规则，或明确拒绝 |
| 局部写入窗口 | 窗口内的 `local.set`/`local.tee` 与非计数器局部写入 | 有写入后的已知值重建规则与支配关系，或明确保持 `loop-cycle` |
| 支配关系 | 多次写入、分支汇合与循环体内写入后的已知值 | 有支配关系与执行顺序证明，或明确保持 `loop-cycle` |
| 其余 i64 运算 | i64 调用结果与其他转换 | 有环绕语义与值域证明，或明确保持 `loop-cycle` |
| 混合类型元组 | i64/f32/f64/引用类型参数的逐槽已知值 | 有各类型的已知值域与规范化规则，或明确拒绝 |
| 间接入口 | 导出、元素段、`ref.func` 目标与 `call_ref` | 有入口实参域约束或明确拒绝 |
| 可变边界循环 | 上界来自任意局部、非整除或零步长、多个互斥回边 | 能给出终止度量与每轮成本，或明确保持 `loop-cycle` |
| 函数引用调用 | `call_ref`、`return_call_ref` 的可枚举或成本身份目标 | Profile 放行具体引用类型且目标可枚举，或明确保持 `indirect-call` |
| 尾调用环 | `return_call` 互递归或自递归的终止度量 | 有终止证明或继续 `call-cycle`，并与有燃料上限的递归夹具对照 |
| 导入调用 | 跨模块直接调用与导入函数成本 | 导入函数有成本身份或明确拒绝，并与跨模块夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C35 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 与 C34 基线的关系

`gc-phase-c34-baseline-1` 冻结的是 i64 旋转窗口、175 个源文件与源码摘要 `49fd011c…`。C35 补上 i64 参数作为已知 i64 叶子，新增 C35 契约与基线脚本，因此 C34 的源码摘要不再对应当前树；C34 文档、契约与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c35_baseline.txt` 为准。

C7–C34 的四种规范循环形状、非单位步长、循环内直接/尾调用与可枚举间接调用边权重、根参数上界、单值/元组参数传播、逐候选最大成本、`local.set`/`local.tee` 实参窗口、全部 i32 二元算术、已知 i32 全局值域、纯 i32 表达式窗口、比较窗口、已知 i64 全局来源、纯 i64 表达式窗口、已知 i64 局部、i64 比较、i32 叶子、i32 比较、i32 二元算术、i32 参数叶子与 i64 旋转保持不变。C35 不重跑 Phase B 的 3438 个变异体，也不声称参数改变默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。

## 6 复现

```sh
export MOON_HOME="$PWD/temp/gate_moon"
export LIWENFUEL_WASM5="$HOME/.moon/bin/wasm5"
export WASM_TOOLS="$(command -v wasm-tools)"

moon test --target native src/wasm
moon test --target native src/gcprofile
moon test --target wasm src/gcprofile
moon test --target wasm-gc src/gcprofile
moon test --target js src/gcprofile
python3 script/gc_phase_c35_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c35_baseline_test.py
python3 script/gc_phase_c34_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c35_test.py` 与 `gc_phase_c35_baseline_test.py` 只写临时目录；基线脚本只读源码、CLI 与证据文件。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。C35 契约的写入参数夹具使用字面 6，零参数夹具的上界为 1，循环必然终止。

## 7 冻结的失效条件

以下任一变化使 `gc-phase-c35-baseline-1` 失效，需要发布新的基线编号并重跑第 6 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C35 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 参数递减、参数递增、参数算术、写入参数、零参数、混合签名夹具的原模块或插桩模块摘要，或差分观测（形状、原因、可达计数、上界、扣费、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。
