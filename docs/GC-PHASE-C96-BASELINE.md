# Wasm-GC Phase C C96 元素表达式 GC 构造边界基线

本文件冻结 `gc-phase-c96-baseline-1`。C90 留下的“元素 GC 构造”一项要求覆盖表达式段中的 GC 构造指令与 `global.get` 之外的引用构造，出口条件为“有逐类解析与目标枚举，或明确保持解析失败回退”。C96 取第二个出口：这些模块在进入分析前就按 `LF-E002` 拒绝，分析器的表达式解析集合与解析失败回退保持不变，本轮不改变任何准入或计量行为。

C96 把边界拆成三层并用夹具与外部验证器逐类固定。第一层是模块解码器：`skip_const_expr_core` 只接受常量、`global.get`、`ref.null`（`func`/`extern`）与 `ref.func`，0xFB 前缀的 GC 构造指令在常量表达式扫描处按 `LF-E002` 拒绝；`check_reftype_byte` 只接受 `funcref`/`externref`，元素段的 GC 引用类型（`ref null`/`ref` 形式）在段类型处拒绝；`ref.null` 的 GC 堆类型在堆类型字节处拒绝；需要 `struct`/`array` 类型的构造在类型节处就被拒绝。第二层是分析器的元素段解析器：表达式项只接受 `ref.func`（收集目标）、`ref.null`（跳过 s33）与 `global.get`（读取索引、不追加目标），其余结构返回 `ok=false`，入口闭包回退为全函数体扫描，回退只会扩大可达集合，不会收紧已发布的判定。第三层是外部验证器的分类：`wasm-tools validate` 证明 GC 类型段与 core 类型 externref 转换表达式是类型合法的 WebAssembly，而 funcref 位置的构造与数值常量是类型不合法的；两类都保持 `LF-E002`。

“逐类解析与目标枚举”没有在本轮实现，理由是可枚举的目标都不改变计量结果。GC 构造只能出现在 GC 引用类型的元素段里（没有任何构造产生 `funcref`），而 Profile 的表只接受 `func`/`extern` 引用，这样的段不能初始化任何被准入的表；它唯一的函数体消费者是 `array.new_elem`/`array.init_elem`，本身就是被拒绝的 GC 构造指令。core 类型 externref 段中的 `ref.i31` 与 any/extern 转换是类型合法的，但产生的值不含函数引用，既不影响入口闭包也不产生站点；接受它们只会扩大准入字节面。真实 MoonBit 产物依赖的是类型节中的 `struct`/`array` 类型与函数体构造，属于“真实产物与发布”一项的 Profile 扩展范围。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C96 夹具。五个表达式段夹具沿用 C83/C91 的三函数形状：函数 0（导出 `run`）执行一次站点序列后调用函数 1，函数 1 读取全局 2 作为循环后的条件，为真时向全局 1 写入 4，循环计数器每轮加 2、与参数比较；函数 2 是元素段目标或写入者。四个有界正例为：导出表的表达式段指向不写条件全局的函数、私有表的表达式段指向写入者（目标不进入口）、导出表的表达式段为 `ref.null`、导出表的表达式段为 funcref 全局的 `global.get`，四者都是 `branch-graph`/`bounded-loop`、上界与扣费 8。一个对照为导出表的表达式段指向写入者，目标成为入口、条件全局未知，保持 `control-flow`/`loop-cycle`、运行期扣费 8。解析失败夹具的表达式项是 `i32.const`，模块可被结构化解码但不满足 WebAssembly 类型规则，分析回退为全函数扫描并判定 `loop-cycle`，V8 拒绝编译、报告 `status=not-executed`。十三个拒绝类夹具覆盖：`struct.new`、`array.new`、`array.new_fixed`（含 `ref.func` 操作数）与带 `array.new_elem` 消费者的 GC 类型模块；GC 引用类型段中的 `ref.i31` 与 `ref.null any`；funcref 段中的 `ref.i31`、`ref.i31; extern.convert_any` 与 `ref.null any`；core 类型 externref 被动段、活动段与表初始化表达式中的 `ref.i31`/`extern.convert_any` 与 any/extern 往返转换。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c96-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 表达式段引用构造 | 只接受 `ref.func`、`ref.null`（`func`/`extern`）与 `global.get`；GC 构造指令、GC 堆类型与 GC 引用类型按 `LF-E002` 拒绝；其他可解码结构回退为全函数体扫描 |
| 循环形状与比较 | 与 C85–C95 完全一致，C96 不改变循环分析 |
| 源码摘要 | `6e629f18a51fc66b894ce4c18baf43e7e6ebc2de4c72a8871f362cdd0ac23881`（299 个文件，按本节下文方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c96_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c96_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C96 不改变解码器与分析器：`src/gcprofile/gcrun.mbt` 只补充 `gc_run_element_funcs`/`gc_run_table_init_targets` 的文档，记录解码层先拒绝与解析失败回退；`src/gcprofile/gcrun_test.mbt` 新增 9 项 C96 单测，`src/gcprofile` 共 908 项；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c96_test`；新增 `script/gc_phase_c96_test.py` 与 `script/gc_phase_c96_baseline_test.py`。`src/wasm` 的解码器、Profile、成本模型、布局与 Schema 文件不变，CLI 自描述身份与 C95 相同。文件数从 297 变为 299，摘要整体变化。复算方式与 C2–C95 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C96 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝 | 满足 |
| C1–C95 契约不回归 | C95 契约 121/121、C94 契约 168/168、C93 契约 236/236、C92 契约 327/327、C91 契约 161/161、C90 契约 257/257、C89 契约 155/155、C88 契约 125/125、C87 契约 155/155、C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C75 契约 159/159、C50 契约 125/125；本轮由门禁逐脚本复跑全部退出 0 | 满足 |
| 表达式段 `ref.func` 目标成为入口 | 导出表、表达式段 `ref.func 2`、函数 2 为写入者：`control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`、运行期扣费 8 | 满足 |
| 私有表目标不进入口 | 私有表且无 `table.get`、表达式段 `ref.func 2`：`branch-graph`/`bounded-loop`、上界与扣费 8 | 满足 |
| 有害目标不改变结果 | 导出表、表达式段 `ref.func 2`、函数 2 不写条件全局：上界与扣费 8；表达式段 `ref.null`：上界与扣费 8；表达式段 `global.get` 读取 funcref 全局：上界与扣费 8 | 满足 |
| 解析失败回退 | 表达式项 `i32.const`：`gc-instrument` 接受结构化解码，分析回退为全函数体扫描并判定 `control-flow`/`loop-cycle`；V8 对原模块与插桩模块都报 `type error in constant expression`，报告 `status=not-executed`、`instrument_check=verified`、擦除摘要等于原模块 | 满足 |
| 类型节 GC 类型拒绝 | `struct.new`、`array.new`、`array.new_fixed`（含 `ref.func` 操作数）与带 `array.new_elem` 消费者的模块：`gc-instrument` 退出 2，`LF-E002 GC (struct type)` 或 `GC (array type)`；四个模块的原模块被 `wasm-tools validate` 接受 | 保持 `LF-E002` 拒绝（见第 4 节） |
| 元素段 GC 引用类型拒绝 | `(ref null i31)` 与 `(ref null any)` 段中的 `ref.i31`/`ref.null any`：`LF-E002 GC (ref null type)`；两个模块的原模块被 `wasm-tools validate` 接受 | 保持 `LF-E002` 拒绝 |
| `ref.null` GC 堆类型拒绝 | funcref 段中的 `ref.null any`：`LF-E002 GC (any heap type)`；外部验证器对同一模块报 `type mismatch`（`funcref` 对 `anyref`） | 保持 `LF-E002` 拒绝 |
| funcref 段构造操作码拒绝 | funcref 段中的 `ref.i31` 与 `ref.i31; extern.convert_any`：`LF-E002 constant expression opcode 0xfb`；外部验证器对同一模块报 `type mismatch`（`funcref` 对 `(ref i31)`/`(ref extern)`） | 保持 `LF-E002` 拒绝 |
| core 类型 externref 转换拒绝 | externref 被动段、活动段与表初始化表达式中的 `ref.i31; extern.convert_any` 与 `ref.null extern; any.convert_extern; extern.convert_any`：四个模块都被 `wasm-tools validate` 接受，`gc-instrument` 仍报 `LF-E002 constant expression opcode 0xfb` | 保持 `LF-E002` 拒绝（未来最小切片，见第 4 节） |
| 唯一消费者本身被拒 | GC 类型段的函数体消费者 `array.new_elem`：模块在数组类型处即被 `LF-E002 GC (array type)` 拒绝；`wasm-tools validate` 接受原模块 | 保持 `LF-E002` 拒绝 |
| 无行为变化差分 | 以 C95 源码提交 `017847e` 构建的 CLI 运行同一 `gc_phase_c96_test`：177/177 项通过；五个表达式段夹具的判定、上界、扣费与解析失败夹具的报告状态全部相同 | 满足 |
| 预算与上界的关系 | 正例 `accept-ref-null` 在 `--fuel 1` 低于 `expected_charge=8` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C96 不改变 Schema；C96 契约测试 `script/gc_phase_c96_test.py` 177/177 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行（门禁环境） | 满足 |
| 外部 Validator 差分 | 6 个执行夹具的原模块与插桩模块共 12 个、13 个拒绝类原模块共 13 个，合计 25 个模块逐类对照：20 个被 `wasm-tools validate` 接受、5 个被拒绝，与记录的类别一致 | 满足 |
| 函数引用调用、多表与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；多表模块按 `LF-E002 multiple tables` 拒绝；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C95 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c96_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 解码层（不变，C96 固定） | `src/wasm/decode_module.mbt` | `skip_const_expr_core` 对表初始化与元素表达式保持严格集合，0xFB 构造按 `LF-E002 constant expression opcode 0xfb` 拒绝；`check_reftype_byte` 只接受 `0x70`/`0x6F`，GC 引用类型按 `GC (...)` 拒绝；`ref.null` 的 GC 堆类型在堆类型字节处拒绝 |
| 解析层（不变，C96 记录） | `src/gcprofile/gcrun.mbt` | `gc_run_element_funcs` 只接受 `ref.func`/`ref.null`/`global.get`，其他表达式返回 `ok=false`，`gc_run_function_entries_are_closed` 记前提失败，入口闭包回退为全函数体扫描；`gc_run_table_init_targets` 保持同一接受集合 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 9 项：表达式段目标成为入口、私有表对照、无害目标、`ref.null`、`global.get`、解析失败回退、funcref 段 GC 构造拒绝、GC 引用类型段拒绝、externref 段常量转换拒绝；`src/gcprofile` 共 908 项 |
| 契约测试 | `script/gc_phase_c96_test.py`、`script/gc_phase_c96_baseline_test.py` | 复放 6 个执行夹具的插桩与判定、13 个拒绝类的精确 `LF-E002` 文案与“不写输出文件”、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、真实产物拒绝，以及 25 个模块的逐类外部差分；后者复算基线身份与 13 个拒绝类 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明元素表达式与表初始化表达式中的 GC 构造保持 `LF-E002` 的分层位置，以及解析器仍只接受三种引用构造 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/wasm` / `src/gcprofile` | `src/wasm` 共 106 项、`src/gcprofile` 共 908 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1522 项通过 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c96_test`，输出写入 `docs/evidence/gc_phase_c96_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C96 只证明：元素表达式与表初始化表达式中的 GC 构造指令、GC 堆类型与 GC 引用类型在被分析之前就按 `LF-E002` 拒绝；分析器的表达式解析集合保持 `ref.func`/`ref.null`/`global.get`，其余可解码表达式回退为全函数体扫描；这两条在 C96 前后没有行为变化。C96 不覆盖：

- GC 类型定义与 GC 引用类型元素段：类型合法，但 Profile 的表只接受 `func`/`extern` 引用，段不能初始化任何被准入的表；唯一函数体消费者 `array.new_elem`/`array.init_elem` 本身是被拒绝的 GC 构造，所以接受段不能放宽任何可计量模块；
- core 类型 externref 段中的 `ref.i31`/`any.convert_extern`/`extern.convert_any`：类型合法，但产生的值不含函数引用，不影响入口闭包、不产生站点；逐类解析需要顺序扫描与 reftype 定向，本轮明确不做，作为 Profile 将来准入 GC 常量表达式时的最小切片；
- `struct.new`/`array.new` 等带 typeidx 的构造与其中的 `ref.func` 操作数：拒绝点在类型节，目标枚举需要 GC 类型与段类型的完整上下文，留给 Profile 扩展；
- funcref 位置的 GC 构造与数值常量：WebAssembly 类型不合法，解码器只做结构检查，分析回退保持保守；
- 真实 MoonBit wasm-gc 产物、运行期收据与发布标记：分别由“真实产物与发布”一项与发布身份处理。

C90 清单中的“元素 GC 构造”一项到此结束，出口条件取“明确保持解析失败回退”。C90 清单的其余项保持各自记录：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |
| 发布身份 | `release identity` 停在 candidate | 提供发布 tag；按约束不推送 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C96 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

后续工作各自发布新身份：带参数与多结果的调用结果需要调用上下文与返回值域；真实产物需要 Profile 扩展或新 Profile 身份，并在同一阶段决定 GC 类型段与 core 类型转换表达式是否进入准入。
