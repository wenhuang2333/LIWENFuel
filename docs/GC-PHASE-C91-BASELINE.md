# Wasm-GC Phase C C91 表初始化表达式入口闭包基线

本文件冻结 `gc-phase-c91-baseline-1`。C65 起函数入口闭包从函数导出与 `start` 出发沿直接调用展开，未进入闭包的定义函数体不参与条件全局的写入扫描。C68/C69 让元素段中的函数索引在表可访问或被 `table.get` 读取时成为入口，C70 让定义全局初始化表达式中的 `ref.func` 目标成为入口。带初始化表达式的定义表是函数引用进入表的第二个来源，C90 及之前的分析器没有读取表节：初始化表达式放入表的函数即使宿主可以经导出表调用，也不进入入口闭包，其 `global.set` 不参与条件判定。C91 把表初始化表达式中的 `ref.func` 目标与元素段目标同等对待。

C91 的可靠性依赖三个结构事实。第一，带初始化表达式的表按 `0x40 0x00`、元素类型、limits、初始化表达式的顺序编码，分析器按同一结构跳过表项，只接受与元素段解析相同的元素类型与 limits（flags 0 或 1）。第二，初始化表达式里的 `global.get` 只能引用导入全局，定义全局在该位置不可见（`wasm-tools validate` 对 `(global $g funcref (ref.func $w))` 加 `(table 1 funcref (global.get $g))` 报 `unknown global`），所以经 `global.get` 进入表的引用不可能是本模块函数；本模块函数进入定义表只有 `ref.func` 一种写法，C91 全部枚举。第三，`gc-restricted-1` 只接受单表模块，多表模块按 `LF-E002 multiple tables` 拒绝，私有表的初始化引用无法经 `table.copy` 进入导出表。表既未导出也未导入、且任何函数体都不执行 `table.get`（0x25，扫描覆盖不可达函数体）时，表的内容模块读不到、宿主也拿不到，初始化目标不进入闭包。

C91 只收紧，不放宽：目标成为入口后，入口集合只增不减，条件全局的写入扫描范围只增不减。C91 之前被判为 `loop-cycle` 的模块在 C91 之后仍被判为 `loop-cycle`。

本环境（Node 24.15.0 / V8、wasm5 0.1.1）执行 C91 夹具。每个夹具含三个函数：函数 0（导出 `run`）执行一次站点序列后调用函数 1；函数 1 读取全局 2 作为循环后的条件，为真时向全局 1 写入 4，循环计数器每轮加 2、与参数比较；函数 2 是表初始化或元素段的目标，向全局 2 写入 1。全局 0 与 1 是可变 i32 6，全局 2 是可变 i32 0。表节只在带初始化表达式与普通表之间变化。四个有界正例：私有表初始化 `ref.func 2`、导出表初始化 `ref.func 2` 且函数 2 不写全局、导出表初始化 `ref.null`、私有普通表加元素段目标 2，四者都是 `branch-graph`/`bounded-loop`、上界与扣费 8、可达函数体 2。四个对照：导出表初始化 `ref.func 2`、私有表初始化 `ref.func 2` 加 `table.get`、导出表初始化指向函数 1、导出普通表加元素段目标 2，四者都是 `control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`、可达函数体 0，运行期扣费 8。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c91-baseline-1` |
| 冻结日期 | 2026-12-08 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v2`，32 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 形状与上界 | `flat` → `static-cost-total`；`call-graph` → `reachable-call-cost` 或 `reachable-call-upper-bound`；`branch-graph` → `branch-upper-bound`；`control-flow` → `none` |
| 表初始化入口 | 表被导出或导入，或任何函数体执行 `table.get` 时，带初始化表达式的定义表中 `ref.func` 目标成为入口；表私有且未被读取时目标不进入闭包 |
| 循环形状与比较 | 与 C85–C90 完全一致 |
| 源码摘要 | `eb77a36c665277195d6d3a571e0d2458d8b971e6d5a5608cfc06385e00735f3b`（289 个文件，按本节下文方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c91_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c91_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。C91 修改 `src/gcprofile/gcrun.mbt`：新增 `gc_run_table_ref_targets` 扫描表节并收集带初始化表达式的表中 `ref.func` 索引，`gc_run_table_init_targets` 跳过初始化表达式，`gc_run_skip_table_limits` 读取 limits；`gc_run_function_entries_are_closed` 在表可访问或被读取时把表节解析失败记为前提失败；`gc_run_reachable_functions` 在同样条件下把初始化目标加入入口。`src/gcprofile/gcrun_test.mbt` 新增 6 项 C91 单测，`src/gcprofile` 共 858 项；`cmd/liwenfuel/gc_run.mbt` 更新帮助文本；`script/check.sh` 在两个 4e assurance 循环中纳入 `gc_phase_c91_test`；新增 `script/gc_phase_c91_test.py` 与 `script/gc_phase_c91_baseline_test.py`。`src/wasm` 的解码器没有改动。Profile、成本模型、布局与 Schema 文件不变，CLI 自描述身份与 C90 相同。文件数从 287 变为 289，摘要整体变化。复算方式与 C2–C90 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C91 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、未知导出或未知引擎均在执行前拒绝 | 满足 |
| C1–C90 契约不回归 | C90 契约 257/257、C89 契约 155/155、C88 契约 125/125、C87 契约 155/155、C86 契约 142/142、C85 契约 159/159、C84 契约 138/138、C83 契约 163/163、C82 契约 190/190、C81 契约 151/151、C80 契约 151/151、C79 契约 155/155、C78 契约 151/151、C77 契约 151/151、C76 契约 151/151、C8 契约 159/159、C18 契约 150/150、C17 契约 184/184、C75 契约 159/159、C50 契约 125/125；本轮逐脚本复跑全部退出 0 | 满足 |
| 导出表使初始化目标成为入口 | 表导出、初始化 `ref.func 2`：`control-flow`/`loop-cycle`、`bound_kind=none`、`bound=0`、`expected_charge=2`、可达函数体 0，运行期扣费 8 | 满足 |
| `table.get` 使初始化目标成为入口 | 表私有、初始化 `ref.func 2`、函数 2 执行 `table.get`：同上 | 满足 |
| 私有表保持有界 | 表私有且无 `table.get`、初始化 `ref.func 2`：`branch-graph`/`bounded-loop`，上界与扣费 8 | 满足 |
| 多余入口不改变结果 | 导出表、初始化指向不写全局的函数：上界与扣费 8；初始化 `ref.null`：上界与扣费 8；初始化指向导出的根函数 0（探针，见第 4 节）：上界与扣费 8 | 满足 |
| 与元素段行为一致 | 导出表加元素段目标 2 保持 `loop-cycle`、扣费 8；私有普通表加元素段目标 2 保持有界 8；C91 前后四个元素段类夹具的判定不变 | 满足 |
| 只收紧 | C90 源码提交 `21cbc3a` 构建的 CLI 与 C91 构建逐夹具比较：八个夹具中两个从 `branch-graph`/`bounded-loop`（上界与扣费 8）变为 `control-flow`/`loop-cycle`，其余六个判定、上界、可达函数体数与扣费完全相同；`moon test --target native -v src/gcprofile` 两次运行的逐测试差分中，按文件、行号与测试名比较，既有 852 项的判定全部不变，新增的 6 行都是 C91 单测 | 满足 |
| 预算与上界的关系 | 正例 `table-init-private` 在 `--fuel 1` 低于 `expected_charge=8` 时报告 `status=expected-difference`、引擎 `assessment=expected-difference`、计量 `class=fuel_exhausted`、扣费 2，并记录一条预期差异 | 满足 |
| 双引擎与确定性 | 正例 `--engine both` 同时产出 v8 与 wasm5；wasm5 只比语义（`semantics=true`、`ledger=false`、`trap_class=false`），`fuel_before=null`；两次相同调用的 `run_sha256` 相同；`-o FILE` 写出同一报告 | 满足 |
| Schema 与契约 | `gc-run-report-v2.schema.json` 保持 32 个字段与既有枚举，C91 不改变 Schema；C91 契约测试 `script/gc_phase_c91_test.py` 161/161 项通过；`script/schema_check.py` 86 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 8 个夹具的原模块与插桩模块共 16 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 0x6A..0x6C 在表初始化与元素表达式中的位置 | 五个模块（表初始化的 add/sub/mul、元素表达式的 add/mul）：`gc-instrument` 退出 2 并报 `LF-E002 extended constant expression`；`wasm-tools validate` 对同一模块报 `type mismatch: expected funcref, found i32` | 保持 `LF-E002` 拒绝（见第 4 节） |
| 函数引用调用、多表与真实产物 | `call_ref`/`return_call_ref` 的既有运行期阻塞不变；多表模块按 `LF-E002 multiple tables` 拒绝；`examples/moonbit_gc/probe.wasm` 仍按 `LF-E002` 被 `gc-restricted-1` 拒绝 | 阻塞（运行期） |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2–C90 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 在实现提交上退出 0，结果写入 `docs/evidence/gc_phase_c91_baseline.txt`；release identity 为 candidate（未提供发布 tag） | 见证据文件 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 表节扫描 | `src/gcprofile/gcrun.mbt` | `gc_run_table_ref_targets` 遍历表节：首字节为 `0x40` 时是带初始化表达式的表（`0x40`、保留字节 0、元素类型、limits、初始化表达式），否则首字节是元素类型；结构不符合时 `ok=false` |
| 初始化表达式 | `src/gcprofile/gcrun.mbt` | `gc_run_table_init_targets` 接受 `end`、各类型常量、`global.get`、`ref.null` 与 `ref.func`，收集 `ref.func` 索引；`global.get` 只能引用导入全局，不追加函数索引；其他操作码（含带块类型的 `block`/`loop`/`if` 与 0x6A..0x6C）返回 `false`，前提失败 |
| 入口闭包 | `src/gcprofile/gcrun.mbt` | `gc_run_function_entries_are_closed` 在表可访问或被读取时把表节解析失败记为前提失败；`gc_run_reachable_functions` 在同样条件下把初始化目标加入入口 |
| 分析器单测 | `src/gcprofile/gcrun_test.mbt` | 新增 6 项：私有表初始化有界、导出表对照、`table.get` 对照、无害目标有界、`ref.null` 初始化有界、无初始化表达式的导出普通表有界；`src/gcprofile` 共 858 项 |
| 契约测试 | `script/gc_phase_c91_test.py`、`script/gc_phase_c91_baseline_test.py` | 复放 8 个 C91 夹具的插桩、4 个有界正例、4 个 `control-flow` 对照、预算差异、双引擎、确定性、`-o`、Schema、复核拒绝、五个类型不合法位置的拒绝、真实产物拒绝与外部差分；后者复算基线身份 |
| CLI | `cmd/liwenfuel/gc_run.mbt` | 命令与参数不变；帮助文本说明 C91 的入口条件，以及表初始化与元素表达式保持 `LF-E002` 的原因 |
| Schema | `docs/schema/gc-run-report-v2.schema.json` | 不改变 32 个字段与枚举 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | `src/wasm` 共 106 项、`src/gcprofile` 共 858 项，在 native、wasm、wasm-gc、js 四个后端通过；native 全量 1472 项通过 |
| 门禁 | `script/check.sh` | 4e assurance 阶段在两个循环中纳入 `gc_phase_c91_test`，输出写入 `docs/evidence/gc_phase_c91_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C91 只证明：在 `gc-restricted-1` 的夹具上，带初始化表达式的定义表被导出或导入，或任何函数体执行 `table.get` 时，初始化表达式中的 `ref.func` 目标必须进入入口闭包；表私有且未被读取时目标不进入闭包，循环上界不变。C91 不覆盖：

- 多表模块：`gc-instrument` 按 `LF-E002 multiple tables` 拒绝，私有表与导出表之间的 `table.copy`/`table.init` 不进入分析；
- 导入表的初始化内容与 `table.grow`/`table.set`/`table.fill` 写入的引用：这些引用只能来自 `ref.null`、`table.get`、`ref.func` 或元素段，后三者已在入口闭包内或使前提失败；
- 元素段中的 GC 构造（`struct.new`/`array.new` 等）与 `global.get` 之外的引用构造：仍按解析失败回退；
- 循环体内除 `local.tee` 外的逐迭代写入、尾调用环、导入调用与间接入口；
- 真实 MoonBit wasm-gc 产物与收据签发。

C90 清单中的“表初始化与元素表达式扩展”一项到此结束，出口条件取“明确保持 `LF-E002` 拒绝”。C83 把 0x6A..0x6C 放宽到元素段与数据段的活动偏移，是因为偏移的结果类型是 i32；表初始化表达式与元素表达式的结果类型是引用，add/sub/mul 只产生数值，扩展常量表达式提案没有产生引用的运算符。本轮用 `wasm-tools validate` 确认：在表初始化表达式或元素表达式里写 `i32.const 4; i32.const 2; i32.add` 的五个模块全部报 `type mismatch: expected funcref, found i32`。这两个位置不存在类型合法而 `gc-instrument` 拒绝的模块，“逐操作码解析与目标枚举”没有可放行的对象。C82 与 C83 契约中固定这一拒绝的两个夹具使用同一类形状，它们断言的行为（模块被拒）仍然成立，C91 没有改动它们。

C91 清单之外的入口来源仍按原样处理：定义全局初始化表达式中的 `ref.func`（C70）与元素段目标（C68/C69）已进入闭包；导入表的内容由宿主提供，不是本模块函数。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 带参数与多结果的调用结果 | 已知实参元组下的 i64 返回值与多结果选择 | 有调用上下文与返回值域证明，或明确保持未知 |
| 条件窗口中的已知调用 | `if`/`br_if` 条件与写入窗口消费 `i32.wrap_i64` 的已知结果 | 有已知全局/写入不动点的求值顺序，或明确保持未知 |
| 步长来自调用结果 | 零参数直接调用或包裹结果作为步长 | 有非零、至少为 1 与写入证明，或明确保持拒绝 |
| 循环体内同值步长写 | 步长局部在循环体内被写入但每轮折叠为同一已知值 | 有逐轮写入的值域证明，或明确保持 `loop-cycle` |
| i64 递减逐轮刷新 | 循环体内重新调用并由已知结果刷新计数器 | 有逐轮调用的值域与终止证明，或明确保持 `loop-cycle` |
| 元素 GC 构造 | 表达式段中的 GC 构造指令与 `global.get` 之外的引用构造 | 有逐类解析与目标枚举，或明确保持解析失败回退 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v2` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C91 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。
