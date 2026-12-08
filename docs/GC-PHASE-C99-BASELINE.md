# Wasm-GC Phase C C99 真实 MoonBit wasm-gc 产物基线

本文件冻结 `gc-phase-c99-baseline-1`。C90 留下的“真实产物覆盖”一项要求处理 `examples/moonbit_gc/probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物，出口条件为“Profile 扩展或新 Profile 身份，配套正例与负例”。C99 取明确记录保持拒绝的出口：产物继续按 `LF-E002` 拒绝，同时把拒绝链、结构观测计数与受支持子集的正例固定为回归基线，供 Phase B 逐条翻转。

拒绝发生在解码层的第一道边界：`decode_types` 只接受函数类型 0x60，复合类型（0x4E rec group、0x50/0x4F 子类型/终型、0x5F struct、0x5E array）在类型节直接报 `LF-E002`；`read_valtype` 只接受 0x7F/0x7E/0x7D/0x7C/0x70/0x6F，带索引的类型化引用 0x63/0x64 与堆类型保持拒绝；`decode_instr` 在 0xFB 前缀下只放行 0x14–0x17 四条转换指令且堆类型字节限 0x70/0x6F，其余子操作码在 0xFB 字节报 `LF-E002`。probe 的第一个 GC 类型形式是 offset 11 的 array，因此 `gc-restricted-0` 与 `gc-restricted-1` 都在 0xb 拒绝；`gc-instrument` 在 `gc-restricted-1` 下退出 2 且不写输出，`gc-run` 同样退出 2。

分析工具不改变准入，只观测结构：`gc-type-graph` 对 probe 报 `parsed-unsupported`，重建 22 个类型（4 array、2 struct、16 func），`first_gc_offset` 为 11，所有类型无 rec group；`gc-inventory` 报 `observed-unsupported`，清点 17 个函数体、36 条 GC 指令，覆盖九个 0xFB 子操作码：array.set 16、array.get_u 6、struct.get 4、array.new 3、array.get 2、struct.new 2、array.len 1、array.new_data 1、array.new_fixed 1。这些计数是 Phase B 真实产物差分的基准。

四个合成负例把解码边界逐条钉住：array 类型（0xb）、struct 类型（0xb）、类型化引用参数（0x10）与 `ref.i31`（0x23）。四者都是 `wasm-tools validate` 接受的合法 WebAssembly，都在分析前按 `LF-E002` 拒绝且不写输出。受支持子集的正例 `pos-ref-test`（`ref.test null` 与 func 堆类型的直线函数体）仍按 `accepted-analysis` 准入，插桩确定、插桩模块通过外部验证，`gc-run` 报 `flat`/`straight-line`、`passed`、静态 2、期望 2、上界 2、v8 计费 2，证明拒绝特定于未支持的构造，不是整体关闭。

本阶段不改产品代码：`src/wasm`、`src/gcprofile`、`cmd/liwenfuel`、Profile、成本模型、布局与 Schema 均不变，CLI 自描述身份与 C98 相同（`6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`）。改动只有新增的两个契约脚本、`script/check.sh` 的契约清单与文档。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c99-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 真实产物 | `examples/moonbit_gc/probe.wasm`，4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`；`wasm-tools validate` 接受；两个 Profile 均在 offset 11 拒绝 `LF-E002`“GC (array type)” |
| 结构观测 | `gc-type-graph` 22 个类型（4 array、2 struct、16 func），`first_gc_offset` 11，无 rec group；`gc-inventory` 17 个函数体、36 条指令、九个 0xFB 子操作码 |
| 保持拒绝 | 复合类型形式 0x4E/0x50/0x4F/0x5E/0x5F、类型化引用 0x63/0x64、堆类型、0x14–0x17 之外的 0xFB 子操作码、probe 本体 |
| 受支持正例 | `pos-ref-test`（`ref.test null` + func 堆类型）；`accepted-analysis`；插桩确定；`flat`/`straight-line`，静态 2 |
| 源码摘要 | `aef8a0db64bf1433352598fce3958ef58ab7092b2671699dfd4e1f22d972e725`（305 个文件，按本节下文方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c99_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c99_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C99 新增 `script/gc_phase_c99_test.py` 与 `script/gc_phase_c99_baseline_test.py`，并把 `gc_phase_c99_test` 纳入 `script/check.sh` 的两个 4e assurance 循环与标题。`src/wasm`、`src/gcprofile`、`cmd/liwenfuel` 与 Schema 无改动，CLI 自描述身份与 C98 相同。文件数从 303 变为 305，摘要整体变化。复算方式与 C2–C98 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C99 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| C1–C98 契约不回归 | C98 契约 286/286、C97 契约 41/41、C96 契约 177/177、C95 契约 121/121、C94 契约 168/168、C93 契约 236/236、C92 契约 327/327、C91 契约 161/161、C90 契约 257/257 及既有契约；本轮由门禁逐脚本复跑全部退出 0 | 满足 |
| 真实产物拒绝链 | `gc-admit` 在两个 Profile 上退出 3，JSON `status=rejected`、`code=LF-E002`、`feature=GC (array type)`、`offset=11`，模块与 Profile 摘要匹配；`gc-instrument` 退出 2，诊断含 `LF-E002`、`GC (array type)` 与 `at byte 0xb`，不写输出；`gc-run` 退出 2；`wasm-tools validate` 接受原模块 | 满足 |
| 结构观测计数 | `gc-type-graph`：`parsed-unsupported`、22 个类型（4 array、2 struct、16 func）、`first_gc_offset=11`、全部 `rec_group=null`；`gc-inventory`：`observed-unsupported`、17 个函数体、36 条指令、九个 0xFB 子操作码及固定计数 | 满足 |
| 合成负例 | 四个合法模块：array 类型在 0xb、struct 类型在 0xb、类型化引用参数在 0x10、`ref.i31` 在 0x23；`gc-admit` 均退出 3，`gc-instrument` 均退出 2 且无输出，`wasm-tools` 全部接受 | 满足 |
| 受支持正例 | `pos-ref-test` 准入为 `accepted-analysis`；插桩两次字节相同；插桩模块通过 `wasm-tools`；`gc-run` 报 `flat`/`straight-line`、`passed`、静态 2、期望 2、上界 2、站点 1、可达体 1，v8 计费 2，wasm5 通过 | 满足 |
| 外部类型差分 | 7 个模块（probe、四个合成原模块、正例原模块与插桩模块）全部被 `wasm-tools validate` 接受 | 满足 |
| 前 C99 差分 | 以 C98 身份提交 `99117e5` 构建的 CLI 跑同一契约 100/100 项通过，判定、诊断、观测计数与正例运行完全一致；C99 只增加契约与记录，无产品行为变化 | 满足 |
| 单元测试 | `src/wasm` 112/112 与 `src/gcprofile` 923/923 在 wasm、wasm-gc、js、native 四个后端不变；native 全量 1543/1543 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举；C99 契约 `script/gc_phase_c99_test.py` 100/100 项通过（真实产物拒绝链、四个合成负例、一个受支持正例、7 个模块的外部验证） | 满足 |
| 真实产物与运行期 | `probe.wasm` 仍按 `LF-E002` 拒绝；`gc-restricted-1` 仍是 `defined-analysis`，不签发运行期收据 | 阻塞（Phase B） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持既有值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c99_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 契约测试 | `script/gc_phase_c99_test.py` | 100/100 项：真实产物摘要、尺寸、外部有效性与两个 Profile 的拒绝链；type-graph 与 inventory 观测计数；四个合成负例的固定字节、特性与无输出；受支持正例的准入、确定性插桩、外部验证与直线运行；7 个模块的外部差分 |
| 基线复核 | `script/gc_phase_c99_baseline_test.py` | 复算源码摘要、CLI 自描述身份、Profile/成本/布局摘要、probe 摘要与尺寸、六个夹具摘要、观测计数、正例报告与外部差分，并核对契约与记录 |
| 门禁 | `script/check.sh` | 两个 4e assurance 循环纳入 `gc_phase_c99_test`，标题加入 `gc phase c99` |
| 产品代码 | `src/wasm`、`src/gcprofile`、`cmd/liwenfuel`、Profile、成本、布局、Schema | 不变 |
| 文档 | `docs/GC-PHASE-C99-BASELINE.md`、`docs/evidence/gc_phase_c99_baseline.txt` 与索引行 | 记录保持拒绝的边界与 Phase B 入口 |

## 4 边界与后续阶段

C99 只证明真实产物继续在解码层按 `LF-E002` 拒绝，且受支持的 `ref.test`/`ref.cast` 子集不受影响；它不覆盖：

- 复合类型与类型化引用的解码（0x4E/0x50/0x4F/0x5E/0x5F、0x63/0x64、堆类型）：保持 `LF-E002`；
- 0x14–0x17 之外的 0xFB 指令编码与立即数：probe 使用的九个 array/struct 子操作码保持拒绝；
- GC 常量表达式与全局初始化表达式：解析失败回退保持不变；
- GC 指令的静态与动态成本规则：`gc-cost-v1` 仍只有四条转换指令；
- 新的 Profile 与成本身份、独立验证器与上界：均未创建；
- probe 准入、运行期收据与发布标记：分别由 Phase B 与发布身份处理。

Phase B 的六项条件（`doc/LIWENFuel_远期规划.md` §3.2）与当前状态：

| 条件 | 当前状态 |
| --- | --- |
| 版本化 GC 解码（复合类型、类型化引用、堆类型、0xFB 立即数） | 未实现；C99 固定了拒绝边界 |
| 逐指令静态与动态成本规则 | 未实现；`gc-cost-v1` 只有四条转换规则 |
| 独立验证器 | GC 指令未实现独立复核 |
| 上界 | GC 构造未实现上界推导 |
| 真实产物差分 | 已有入口基准（type-graph 与 inventory 计数）；完整差分未实现 |
| 新 Profile 与成本身份 | 未创建；`gc-restricted-1` 保持 `defined-analysis` |

C90 清单至此全部结项：

| 项目 | C90 分类 | 结果 |
| --- | --- | --- |
| 条件窗口中的已知调用 | 分析能力 | C92 实现条件与写入窗口的零参数已知调用 |
| 带参数与多结果的调用结果 | 分析能力 | C98 实现条件窗口单 i64 结果；多结果选择明确保持未知 |
| 步长来自调用结果 | 分析能力 | C94 实现常量来源的零参数单 i64 步长调用 |
| 循环体内同值步长写 | 分析能力 | C93 实现同值写入折叠 |
| i64 递减逐轮刷新 | 分析能力 | C95 实现已知零结果的逐轮刷新 |
| 表初始化与元素表达式扩展 | 解析与准入 | C97 明确保持 `LF-E002` 拒绝 |
| 元素 GC 构造 | 解析与准入 | C96 明确保持解析失败回退 |
| 真实产物覆盖 | 真实产物与发布 | C99 明确保持 `LF-E002` 拒绝，固定 Phase B 入口 |
| 发布身份 | 真实产物与发布 | 停在 candidate；阻塞于发布 tag，按约束不推送 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C99 不得把本基线中的拒绝、结构观测、插桩摘要或外部验证观测当作运行期收据；`gc-restricted-1` 仍为 `defined-analysis`，收据签发保持关闭。
