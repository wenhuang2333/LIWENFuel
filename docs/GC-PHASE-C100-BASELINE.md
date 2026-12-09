# Wasm-GC Phase B C100 类型层与 array/struct 解码基线

本文件冻结 `gc-phase-c100-baseline-1`。1209 评审把“GC 覆盖为零”列为 P0 阻断项，并建议主线只开一个研究项：GC Phase B 的最小可用切片。远期规划 §3.2 第一步是“建立 GC 指令、引用类型、递归组和结构化控制流的版本化解码与成本规则”。C100 只做这一步的解码与身份层：真实 MoonBit `wasm-gc` 产物 `examples/moonbit_gc/probe.wasm` 首次在解码路径下完整走通，`gc-restricted-2` 返回 `accepted-decode`；插桩、计量与运行期收据仍关闭，留给后续阶段。

C100 不改写既有身份。`gc-restricted-0`（`defined-unsupported`）、`gc-restricted-1`（`defined-analysis`）、`gc-cost-v0`、`gc-cost-v1` 与 `gc-metering-layout-v1` 的摘要保持不变；新身份是 `gc-restricted-2`（`defined-decode`，摘要 `40463522ae46b06092f290ee74c4800bc8ac71da318a0aac99a2a4225044e98a`）与 `gc-cost-v2`（`defined-decode`，摘要 `50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0`）。CLI 自描述身份与 C99 相同（`6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`），因为 `cost-table` 与 `spec` 的输出未变。

## 1 解码层的新增能力

类型节现在接受 0x4E rec group、0x50 sub、0x4F final sub、0x5F struct、0x5E array，字段存储类型接受 i8/i16 packed 形式；值类型接受类型化引用 0x63/0x64，其 heap type 可以是单字节抽象类型或正数 s33 类型索引。函数签名、导入全局、定义全局、局部变量声明与多字节 blocktype 都走同一套类型化引用解码。类型节在解码结束时核对前向引用：heap type 索引必须落在最终类型索引范围内，supertype 必须出现在其 subtype 之前，两者违约按 `LF-E001` 报告。

函数体接受 `0xFB 0x00`–`0x13` 的 array/struct 指令：`struct.new`、`struct.new_default`、`struct.get`、`struct.get_s`、`struct.get_u`、`struct.set`、`array.new`、`array.new_default`、`array.new_fixed`、`array.new_data`、`array.new_elem`、`array.get`、`array.get_s`、`array.get_u`、`array.set`、`array.len`、`array.fill`、`array.copy`、`array.init_data`、`array.init_elem`；0x14–0x17 的四条转换指令接受抽象或具体 heap type。`ref.null` 的 heap type 同样接受具体类型索引。全局初始化表达式可以包含 0xFB 指令，按同一立即数形状跳过，不进入插桩。

解码后的模块逐字节往返：probe 的 17 个函数体、36 条 GC 指令、22 个类型索引在 `decode_module_gc_v2` + `encode_module` 后与原字节相同（`tests/integration/gc_phase_b_decode_test.mbt`）。追加布局使用类型索引个数而非类型条目数，因为一个 rec group 条目贡献多个类型索引。

## 2 身份与边界

`gc-restricted-2` 发布 24 条受支持指令名（0x00–0x13 与四条转换）与 13 个受支持堆类型名（func、extern、struct、array、i31、eq、any、none、nofunc、noextern、exn、noexn、type-index）。`gc-cost-v2` 为这 24 条指令登记候选成本规则，数值沿用 `gc-cost-v0` 的候选量级；所有规则的 `receipt_ready` 为 `false`，模型状态是 `defined-decode`，不能用于计量或证明。

`gc-admit --profile gc-restricted-2` 的结论是 `accepted-decode`，reason 明确写出解码的 GC 指令数与类型条目数，并声明“metering and runtime receipts are not enabled”。`gc-instrument` 仍只接受 `gc-restricted-1` 并退出 1，不写输出；`gc-run`、独立复核与运行期差分没有进入 Phase B 路径。probe 在 `gc-restricted-0` / `gc-restricted-1` 下的拒绝仍固定在 offset 11 的 `LF-E002`“GC (array type)”。

## 3 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c100-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 解码 Profile | `gc-restricted-2`，`defined-decode`；摘要 `40463522ae46b06092f290ee74c4800bc8ac71da318a0aac99a2a4225044e98a` |
| 解码成本身份 | `gc-cost-v2`，`defined-decode`；24 条规则，0 条可签发收据；摘要 `50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0` |
| 既有 Profile | `gc-restricted-0` `e3b483bd…` / `gc-restricted-1` `14d52844…`，状态与摘要不变 |
| 既有成本 | `gc-cost-v0` `ed443933…` / `gc-cost-v1` `82e36e0f…`，摘要不变 |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 真实产物 | `examples/moonbit_gc/probe.wasm`，4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`；`wasm-tools validate` 接受 |
| 产物解码 | `gc-restricted-2`：`accepted-decode`，17 个函数体、36 条 GC 指令、6 个 GC 类型条目、22 个类型索引；默认与 `gc-restricted-1` 仍在 offset 11 拒绝 |
| 外部差分 | `wasm-tools` 1.263.0 对 8 个合法模块接受、对 2 个边界违约模块拒绝 |
| 源码摘要 | `2dd9ce704d2e8049f888e9b307e3a60476dbdce7faf6016ceb6a1cedbeff0cab`（307 个文件，按 `script/gc_phase_c100_baseline_test.py` 的口径复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接） |
| 证据文件 | `docs/evidence/gc_phase_c100_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在证据文件 |

源码摘要覆盖 `src/wasm`、`src/gcprofile`、`cmd/liwenfuel/gc_*`、`args.mbt`、`main.mbt`、GC Schema、GC 向量、`script/gc_*.py`、`schema_check.py` 与 `check.sh`。C100 新增 `script/gc_phase_c100_test.py`、`script/gc_phase_c100_baseline_test.py` 与 `tests/integration/gc_phase_b_decode_test.mbt`，并在 `script/check.sh` 的两个 assurance 循环与标题中加入 `gc_phase_c100_test`。文件数从 305 变为 307。

## 4 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| C1–C99 契约不回归 | C99 100/100、C98 286/286、C97 41/41、C96 177/177、C95 121/121、C94 168/168、C93 236/236、C92 327/327、C91 161/161、C90 257/257；门禁逐脚本复跑退出 0 | 满足 |
| 真实产物解码 | `gc-admit probe --profile gc-restricted-2` 退出 0，`status=accepted-decode`，reason 为 36 条指令与 6 个类型条目；`wasm-tools validate` 接受原模块 | 满足 |
| 封闭 Profile 不回归 | `gc-restricted-0` 与 `gc-restricted-1` 对 probe 仍退出 3，`LF-E002`“GC (array type)” offset 11，模块与 Profile 摘要匹配 | 满足 |
| 类型层正例 | 四个 WAT 夹具（struct/array 字段与类型化引用、递归组、八个 probe 指令、`struct.set` 与 `array.get_u`）全部由 `wasm-tools validate` 接受，并在 v2 下 `accepted-decode`，计数分别为 0/2、0/1、8/2、4/2 | 满足 |
| 解码边界负例 | 类型化引用表（`GC (ref null type)` at 25）与 `ref.i31`（`GC ref.i31` at 37）虽被 wasm-tools 接受，仍按 `LF-E002` 拒绝 | 满足 |
| 解码器自身校验 | 越界类型索引（`type index out of range` at 23）与 supertype 前向引用（`supertype must precede the subtype` at 13）按 `LF-E001` 拒绝；wasm-tools 同样拒绝 | 满足 |
| 身份 | `gc-restricted-2` / `gc-cost-v2` 摘要与规则顺序固定；`gc-restricted-0/1` 与 `gc-cost-v0/v1` 摘要不变；CLI 自描述身份不变 | 满足 |
| 解码不等于计量 | `gc-instrument --profile gc-restricted-2` 退出 1 且不写输出；成本模型 24 条规则全部 `receipt_ready=false` | 满足 |
| 往返 | probe 的 `decode_module_gc_v2` + `encode_module` 与原字节相同；integration native 155/155 | 满足 |
| 外部差分 | 8 个合法模块、2 个违约模块的判定与 `wasm-tools` 一致 | 满足 |
| 单元测试 | `src/wasm` 与 `src/gcprofile` 1035/1035 在 wasm、wasm-gc、js、native 四个后端不变 | 满足 |
| 契约 | `script/gc_phase_c100_test.py` 68/68 项通过 | 满足 |
| 运行期收据 | 未进入 Phase B 计量；`gc-restricted-1` 仍是唯一可插桩 Profile，收据签发保持关闭 | 阻塞（后续阶段） |

## 5 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 解码器 | `src/wasm/decode_module.mbt`、`decode_instr.mbt`、`ir.mbt`、`encode_instr.mbt`、`encode_module.mbt`、`bytes.mbt` | GC 类型形式、类型化引用、堆类型、0xFB 0x00–0x17 立即数、GC 常量表达式、类型索引上界与 supertype 顺序校验、多字节局部与 blocktype 往返 |
| Profile / 成本 | `src/gcprofile/gcprofile.mbt`、`gccost.mbt` | `gc-restricted-2`（24 指令、13 类型、`defined-decode`）与 `gc-cost-v2`（24 条候选规则、0 收据）；既有身份不变 |
| CLI | `cmd/liwenfuel/gc_profile.mbt`、`gc_cost.mbt` | `gc-profile` / `gc-admit` / `gc-cost` 接受 `gc-restricted-2` |
| 测试 | `script/gc_phase_c100_test.py`、`script/gc_phase_c100_baseline_test.py`、`tests/integration/gc_phase_b_decode_test.mbt` | 68 项契约、基线复算与真实产物逐字节往返 |
| 门禁 | `script/check.sh` | 两个 assurance 循环纳入 `gc_phase_c100_test`，标题加入 `gc phase c100` |

## 6 边界与后续阶段

C100 只证明解码。它不覆盖：

- 插桩与计量：array/struct 指令没有 S-EAGER 片段或动态长度预扣，`gc-instrument` 拒绝 v2；
- 擦除等价与独立复核：没有针对 v2 的 `gc-erase` / `gc-check-instrument` 路径；
- 运行期差分：v8 能编译 probe，但 wasm5 不支持 GC，多运行时差分需要新的适配器或明确的不可比较记录；
- 栈类型合法性与字段索引：解码不执行 WebAssembly 验证，字段索引、数据/元素索引也有待结构分析与外部 Validator 覆盖；
- 表初始化与元素表达式中的 GC 构造：保持 `LF-E002`；
- 算法指令 0x18–0x1E：保持 `LF-E002`。

下一阶段按远期规划 §3.2 第 2–6 条推进：先为 v2 的静态指令定义可执行预扣，再为 `array.new` / `array.new_data` 设计动态长度公式与“预扣先于越界 Trap”的次序，随后做擦除等价、独立复核、运行期差分与新 Profile 身份晋级。每一步都继续以 probe 及更多真实产物为语料。
