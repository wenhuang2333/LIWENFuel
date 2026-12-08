# Wasm-GC Phase C C97 引用类型常量表达式位置边界基线

本文件冻结 `gc-phase-c97-baseline-1`。C90 留下的“表初始化与元素表达式扩展”一项要求处理 C83 遗留的表初始化表达式与元素表达式向量中的 `i32.add`/`i32.sub`/`i32.mul`（0x6A..0x6C），出口条件为“有逐操作码解析与目标枚举，或明确保持 `LF-E002` 拒绝”。C97 取第二个出口：这两个位置保持严格常量表达式扫描，解码期即按 `LF-E002 extended constant expression` 拒绝，准入与计量行为不变。

C97 的判定依据是位置的类型规则。表初始化表达式必须产出表的 reftype，元素表达式项必须产出段的 reftype；`gc-restricted-1` 的表与元素段只接受 `func`/`extern` 引用，因此这两个位置只接受引用类型表达式。0x6A..0x6C 只产出 i32，含算术的表达式无法通过 WebAssembly 类型检查。`wasm-tools validate` 1.263.0 对六个算术夹具与纯 `i32.const` 同类夹具报同一 `type mismatch: expected funcref, found i32`，说明拒绝原因是结果类型而不是操作码本身；逐操作码解析不会枚举出任何引用目标，目标枚举在此为空。放宽扫描只会扩大结构化解码面，不产生可计量模块，所以保持 fail-closed。

合法类别已在接受集合内。`ref.func` 表初始化表达式与 `ref.func` 元素表达式项都通过 `wasm-tools validate`，`gc-instrument` 接受并产出插桩模块，插桩模块同样通过外部验证；`ref.null` 与 `global.get` 由 C96 记录的同一接受集合覆盖。分析器侧的表达式解析集合与解析失败回退保持 C96 记录，不随本阶段变化。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C97 夹具。十六进制夹具为：表初始化 `40 00 70 00 01 41 04 41 02 <op> 0B`（funcref 表，最小 1）；元素表达式段 flags 4，活动偏移 `i32.const 0`，表达式项 `41 04 41 02 <op>`。六个拒绝夹具在操作码处报 `LF-E002 extended constant expression`（表初始化字节 0x14、元素表达式字节 0x1a），不写输出文件。两个参照夹具各带一个 `ref.test` 站点函数：表初始化 `d2 00` 与元素表达式 `d2 00`，原模块与插桩模块共四个模块全部被 `wasm-tools validate` 接受。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c97-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 表初始化与元素表达式 | 严格常量表达式扫描不变；0x6A..0x6C 按 `LF-E002 extended constant expression` 拒绝；`ref.func`/`ref.null`/`global.get` 保持接受 |
| 源码摘要 | `2f5305c75408826af39192ef04cc3f79b025b8a12afc8848165c95cd08e77565`（301 个文件，按本节下文方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c97_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c97_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C97 修改 `src/wasm/decode_module.mbt` 的 `skip_const_expr_core` 文档注释（记录引用类型位置与类型检查依据，扫描行为不变）、`src/wasm/roundtrip_test.mbt`（新增 6 项 C97 解码/还原测试）、`cmd/liwenfuel/gc_run.mbt` 帮助文本、`script/check.sh`（两个 4e assurance 循环纳入 `gc_phase_c97_test`），新增 `script/gc_phase_c97_test.py` 与 `script/gc_phase_c97_baseline_test.py`。解码器、分析器、Profile、成本模型、布局与 Schema 文件的行为不变，CLI 自描述身份与 C96 相同。文件数从 299 变为 301，摘要整体变化。复算方式与 C2–C96 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C97 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| C1–C96 契约不回归 | C96 契约 177/177、C95 契约 121/121、C94 契约 168/168、C93 契约 236/236、C92 契约 327/327、C91 契约 161/161、C90 契约 257/257、C89 契约 155/155、C88 契约 125/125、C87 契约 155/155、C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C75 契约 159/159、C50 契约 125/125；本轮由门禁逐脚本复跑全部退出 0 | 满足 |
| 表初始化算术拒绝 | `i32.add`/`i32.sub`/`i32.mul`（0x6A/0x6B/0x6C）在 funcref 表初始化表达式中：`gc-instrument` 退出 2，`LF-E002 extended constant expression` 位于字节 0x14，不写输出文件 | 保持 `LF-E002` 拒绝 |
| 元素表达式算术拒绝 | 同三个操作码在 flags 4 元素表达式项中：退出 2，`LF-E002 extended constant expression` 位于字节 0x1a，不写输出文件 | 保持 `LF-E002` 拒绝 |
| 外部类型差分 | 六个算术夹具有 `wasm-tools validate` 报 `type mismatch: expected funcref, found i32`；纯 `i32.const` 同类夹具（C96 解析失败回退夹具与表初始化对照）报同一错误；两类都因结果类型不被接受，与操作码无关 | 满足 |
| 合法类别参照 | `ref.func` 表初始化与 `ref.func` 元素表达式项的原模块被 `wasm-tools validate` 接受；`gc-instrument` 接受并产出插桩模块；两个插桩模块同样被接受；重复插桩逐字节相同 | 满足 |
| 严格接受集合不变 | 解码器只接受 `i32.const`/`i64.const`/`global.get`/`ref.null`（`func`/`extern`）/`ref.func`；0x6A..0x6C 在两个位置保持拒绝；分析器表达式解析集合与解析失败回退保持 C96 记录 | 满足 |
| 无行为变化差分 | 以 C96 源码提交 `ac1d98b` 构建的 CLI 运行同一 `gc_phase_c97_test`：41/41 项通过；拒绝文案、偏移与插桩产物逐字节相同 | 满足 |
| 单元测试 | `src/wasm` 112/112（新增 6 项：两种位置各覆盖 0x6B/0x6C 拒绝，另加 `ref.func` 两种位置解码并逐字节还原），`src/gcprofile` 908/908，在 wasm、wasm-gc、js、native 四个后端通过；native 全量 1528/1528 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C97 不改变 Schema；C97 契约测试 `script/gc_phase_c97_test.py` 41/41 项通过 | 满足 |
| 外部 Validator 差分 | 六个算术原模块与两个 `ref.func` 原模块、两个插桩模块合计 10 个模块逐类对照：6 个被拒绝、4 个被接受，与记录类别一致 | 满足 |
| 真实产物与运行期 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C96 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c97_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 解码层（不变，C97 记录） | `src/wasm/decode_module.mbt` | `skip_const_expr_core` 对表初始化与元素表达式保持严格集合；文档注释记录这两个位置的引用类型规则、0x6A..0x6C 只能产出 i32 与 `wasm-tools` 的同一类型错误 |
| 分析层（不变，C96 记录） | `src/gcprofile/gcrun.mbt` | `gc_run_element_funcs`/`gc_run_table_init_targets` 保持 `ref.func`/`ref.null`/`global.get` 接受集合与解析失败回退；本阶段不触及 |
| 解码单测 | `src/wasm/roundtrip_test.mbt` | 新增 6 项：表初始化与元素表达式的 0x6B/0x6C 拒绝，`ref.func` 两种位置解码并逐字节还原；`src/wasm` 共 112 项 |
| 契约测试 | `script/gc_phase_c97_test.py`、`script/gc_phase_c97_baseline_test.py` | 复放六个拒绝夹具的退出码、文案、操作码偏移与“不写输出文件”，两个 `ref.func` 参照夹具的插桩、外部验证与确定性，以及 10 个模块的逐类外部差分；后者复算基线身份与拒绝类 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明表初始化与元素表达式为引用类型位置，算术保持 `LF-E002`，合法类别仍在接受集合内 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/wasm` / `src/gcprofile` | `src/wasm` 共 112 项、`src/gcprofile` 共 908 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1528 项通过 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c97_test`，输出写入 `docs/evidence/gc_phase_c97_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C97 只证明：表初始化表达式与元素表达式向量在 `gc-restricted-1` 下是引用类型位置，0x6A..0x6C 的算术表达式无法通过 WebAssembly 类型检查，解码器保持 `LF-E002`，合法类别 `ref.func`/`ref.null`/`global.get` 已在接受集合内，且 C97 前后没有行为变化。C97 不覆盖：

- 表初始化与元素表达式中的 `i32.const`/`i64.const` 等结构合法但类型不合法的表达式：解码器按 WebAssembly 1.0 常量表达式语法接受，分析器按解析失败回退（C96 已记录），本阶段不扩大也不收紧；
- 未来 Profile 准入 GC 类型表或 GC 引用类型段时的表达式规则：需要 Profile 扩展或新 Profile 身份，与真实产物阶段一并决定；
- 全局初始化与元素/数据段偏移中的扩展常量表达式：C82/C83 已分别接受，不在本项范围；
- 真实 MoonBit wasm-gc 产物、运行期收据与发布标记：分别由“真实产物与发布”一项与发布身份处理。

C90 清单中的“表初始化与元素表达式扩展”一项到此结束，出口条件取“明确保持 `LF-E002` 拒绝”。C90 清单的其余项保持各自记录：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |
| 发布身份 | `release identity` 停在 candidate | 提供发布 tag；按约束不推送 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C97 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
