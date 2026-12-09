# Wasm-GC Phase B C104 真实语料基线

本文件冻结 `gc-phase-c104-baseline-1`。1209 评审要求把"真实产物"从单一 probe 扩展到可复算的语料。C104 增加第二个真实 MoonBit wasm-gc 产物 `examples/moonbit_gc/corpus.wasm`：数组长度来自运行期参数 `Array::make(n, v)`，结构体经函数交换字段。该产物让解码、清单、成本推导与报告绑定在另一份真实字节上重复，并使五个运行期长度站点进入未解析路径。

本阶段不改规则、不改身份：`gc-cost-v2` 的 24 条规则、`gc-restricted-2` 的解码范围、两个摘要与 0 收据状态都保持不变。

## 1 语料构成

`examples/moonbit_gc/corpus/corpus.mbt` 与 `examples/moonbit_gc/main_corpus/main.mbt` 是新增源码；`corpus.wasm` 由 `moon build --target wasm-gc main_corpus` 在记录的工具链下生成，作为固定字节夹具提交，重跑门禁不重新编译。源码与产物都进入 C104 基线摘要的口径。

产物为 4439 字节，sha256 `6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f`。它解码出 19 个函数体、44 条 GC 指令与 7 个 GC 类型条目；`wasm-tools validate` 接受。10 类指令的计数为 `array.set` 17、`struct.get` 8、`array.get_u` 6、`struct.new` 4、`array.new` 3、`array.get` 2、`array.len` 1、`array.new_data` 1、`struct.set` 1、`array.new_default` 1。相比 probe 新增 `struct.set` 与 `array.new_default`。

## 2 测量结果

- `gc-admit --profile gc-restricted-2`：`accepted-decode`，理由行报告 44 条指令与 7 个类型条目，退出 0。
- `gc-restricted-0` 与 `gc-restricted-1`：同一产物仍按 `LF-E002 GC (array type)` 在 offset 12 拒绝，退出 3。
- `gc-type-graph`：`parsed-unsupported`，首个 GC 偏移 12，结构图摘要 `c09306a192c9586d2cc6f3c768cf94f8489150c0a56ee73a8a335bb6954709d6`。
- `gc-inventory`：19 个函数体、44 条指令。
- `gc-cost-sites`：44 条指令中 39 条解析、5 条未解析；未解析的是三个 `array.new`（子操作码 6）、一个 `array.new_default`（7）与一个 `array.new_data`（9），原因均为 `operand-length-not-literal`；状态 `cost-unresolved`、总成本 `null`、报告摘要 `c6c33d2d957297c7cb1481b1cc6917ed0a1fa48d766c1d77082d0ab67469419a`。
- `gc-check-cost-sites --report`：发布报告绑定回模块后 `verified`、0 差异；编辑任一站点成本后退出 3。
- probe 回归：`bee58a93…` 不变。

## 3 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c104-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 解码 Profile | `gc-restricted-2`，`defined-decode`；摘要 `40463522ae46b06092f290ee74c4800bc8ac71da318a0aac99a2a4225044e98a`（不变） |
| 成本身份 | `gc-cost-v2`，`defined-decode`；24 条规则，0 条可签发收据；摘要 `50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0`（不变） |
| 真实产物 1 | `examples/moonbit_gc/probe.wasm`，4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493` |
| 真实产物 2 | `examples/moonbit_gc/corpus.wasm`，4439 字节，sha256 `6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f` |
| 语料结果 | 44 条指令、19 个函数体、7 个类型条目；39 解析 / 5 未解析；报告摘要 `c6c33d2d…`；绑定 `verified` |
| 源码摘要 | `b5b70644c4e6ff11f04c9f317f5a564c07593ea11f871e24add505d4ef557b7e`（334 个文件，按 `script/gc_phase_c104_baseline_test.py` 的口径复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接） |
| 证据文件 | `docs/evidence/gc_phase_c104_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在证据文件 |

C104 的摘要口径在 C103 的基础上加入 `examples/moonbit_gc/*.wasm`、`examples/moonbit_gc/*/*.mbt` 与 `examples/moonbit_gc/*/moon.pkg`，因此两个真实产物、其源码与包声明都受摘要保护。文件数从 322 变为 334。

## 4 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 真实产物 | 第二个 MoonBit wasm-gc 产物字节固定，摘要与大小可复算 | 满足 |
| 解码准入 | `gc-restricted-2` 对其返回 `accepted-decode`，44 条指令、7 个类型条目 | 满足 |
| 拒绝路径 | 两个封闭 Profile 在 offset 12 按 `LF-E002 GC (array type)` 拒绝 | 满足 |
| 结构图与清单 | 首个 GC 偏移 12；19 个函数体、44 条指令 | 满足 |
| 成本推导 | 39 解析 / 5 未解析；四个数组族运行期长度站点与一个 `array.new_default` 明确拒绝而非猜测 | 满足 |
| 报告绑定 | 发布报告 `verified`、0 差异；篡改后退出 3 | 满足 |
| 真实语料差分 | probe 与 corpus 两份真实字节、两种站点组合 | 满足 |
| 身份不改写 | `gc-restricted-2` 与 `gc-cost-v2` 摘要不变；24 条规则仍 0 收据 | 满足 |
| 外部差分 | 2 个真实模块全部被 `wasm-tools validate` 接受 | 满足 |
| 契约 | `script/gc_phase_c104_test.py` 54/54 项通过 | 满足 |
| Schema | 本阶段不新增报告形状；全日 88 个案例、2 个严格模式负控制、0 未执行 | 满足 |
| 单元测试 | `src/wasm` 112/112 与 `src/gcprofile` 929/929，四后端一致 | 满足 |
| 计量与收据 | 未插桩、未计量、未签发收据 | 阻塞（后续阶段） |

## 5 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 语料源码 | `examples/moonbit_gc/corpus/corpus.mbt`、`examples/moonbit_gc/main_corpus/main.mbt`、两个 `moon.pkg` | 运行期长度 `Array::make` 与字段交换结构体 |
| 语料产物 | `examples/moonbit_gc/corpus.wasm` | 4439 字节固定夹具，由记录的工具链生成 |
| 测试 | `script/gc_phase_c104_test.py`、`script/gc_phase_c104_baseline_test.py` | 54 项端到端契约、真实语料冻结与复算 |
| 门禁 | `script/check.sh` | 两个 assurance 循环纳入 `gc_phase_c104_test`，标题加入 `gc phase c104` |

## 6 边界与后续阶段

C104 只把现有解码、清单、成本与绑定结论复现在第二份真实字节上。它不覆盖：

- 运行期预扣：五个未解析站点仍只被标记，没有运行期读长度、溢出检查或预扣顺序；
- 插桩与擦除等价：`gc-instrument` 仍拒绝 `gc-restricted-2`；
- v8/wasm5 运行期差分与收据：全部未进入本阶段。

下一步：为 `array.new` / `array.new_default` / `array.new_data` 定义运行期预扣（读长度、负长度与 `checked-i64` 溢出、先扣费后分配），并让两份真实产物在擦除等价与 v8/wasm5 差分下覆盖这些站点。
