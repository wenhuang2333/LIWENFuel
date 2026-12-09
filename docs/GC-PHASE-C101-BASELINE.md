# Wasm-GC Phase B C101 成本站点推导基线

本文件冻结 `gc-phase-c101-baseline-1`。1209 评审把 Phase B 的第二步定为“为九个 `0xFB` 子操作码定义静态或动态成本（含 `array.new_data` / `array.new_fixed` 的长度公式与溢出、零长度基价、预扣与越界 Trap 的先后）”。C101 把 `gc-cost-v2` 的候选规则变成可执行推导：`gc-cost-sites` 逐条绑定解码后的 GC 指令，能静态确定长度时给出站点成本与总成本，不能确定时明确拒绝并让总成本为 `null`。本阶段不新增成本规则，也不新增 Profile 或成本身份：规则数值、`gc-cost-v2` 摘要与 `gc-restricted-2` 摘要保持不变，所有规则仍不可签发收据。

## 1 推导规则

`gc-cost-sites <module.wasm> [--profile gc-restricted-2]` 先按 `gc-restricted-2` 解码，再对每条 `0xFB 0x00`–`0x17` 指令取 `gc-cost-v2` 规则：

| 类别 | 指令 | 成本来源 | 求值 |
| --- | --- | --- | --- |
| 静态 | `struct.new`、`struct.new_default`、`struct.get/_s/_u`、`struct.set`、`array.get/_s/_u`、`array.set`、`array.len`、四条 `ref.test` / `ref.cast` | 基价 | 直接取 `base` |
| 立即数计数 | `array.new_fixed` | 立即数的元素个数 | `base + per_unit × count`，计数来自第二立即数 |
| 操作数长度 | `array.new`、`array.new_default`、`array.new_data`、`array.new_elem`、`array.fill`、`array.copy`、`array.init_data`、`array.init_elem` | 栈顶长度/计数 | 紧邻指令恰为 `i32.const n` 时取 n；否则未解析 |

九个真实产物中出现的子操作码全部落在这张表内。动态规则满足：零长度仍收基价（`charge-base`）；`base + per_unit × units` 按 `checked-i64` 检查，负数长度与求值溢出都返回未解析；扣费次序固定为 `precharge-then-trap`，即先按请求长度预扣，再执行越界检查。这些口径来自 `gc-cost-v2` 的规则字段，本命令不重新定义。

`i32.const` 是唯一被折叠的长度来源。经局部、全局、调用或算术得到的长度不追溯，站点标记 `operand-length-not-literal`。全局初始化表达式中的 GC 构造不属于函数体计量范围，不进入站点清单。

## 2 测量结果

`examples/moonbit_gc/probe.wasm`（4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`）解码出 17 个函数体、36 条 GC 指令。其中 32 条解析成功、4 条未解析：三条 `array.new` 与一条 `array.new_data` 的长度来自参数或计算值，紧邻指令不是 `i32.const`。唯一的 `array.new_fixed` 以立即数 3 求值为 `3 + 1 × 3 = 6`。报告状态是 `cost-unresolved`，`total_cost` 为 `null`，报告摘要 `bee58a935e86c1be6428c76a27ef79411ecbab3cd75bf398f44ac15db35e8298`。

合成夹具由 `wasm-tools parse` 生成并被 `wasm-tools validate` 接受：

| 夹具 | 站点 | 结果 |
| --- | --- | --- |
| `resolved-array-new` | `i32.const 5` 后的 `array.new`，`array.len` | 2 个解析，总成本 8 + 1 = 9 |
| `resolved-zero` | `i32.const 0` 后的 `array.new`，`array.len` | 2 个解析，总成本 3 + 1 = 4（零长度仍收基价 3） |
| `resolved-fixed` | `array.new_fixed $a 3` | 1 个解析，3 + 1 × 3 = 6 |
| `resolved-fill` | `i32.const 3` 后的 `array.fill` | 1 个解析，3 + 1 × 3 = 6 |
| `unresolved-new` | `local.get $n` 后的 `array.new`，`array.len` | 1 解析 / 1 未解析，总成本 `null` |
| `negative-length` | `i32.const -1` 后的 `array.new` | 未解析，原因 `negative-length` |
| `unresolved-copy` | `local.get $n` 后的 `array.copy` | 未解析，原因 `operand-length-not-literal` |
| `no-gc` | 纯 Core 模块 | 0 站点，状态 `no-gc-instructions` |

## 3 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c101-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 解码 Profile | `gc-restricted-2`，`defined-decode`；摘要 `40463522ae46b06092f290ee74c4800bc8ac71da318a0aac99a2a4225044e98a`（不变） |
| 成本身份 | `gc-cost-v2`，`defined-decode`；24 条规则，0 条可签发收据；摘要 `50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0`（不变） |
| 真实产物 | `examples/moonbit_gc/probe.wasm`，4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`；`wasm-tools validate` 接受 |
| 产物成本 | 36 条 GC 指令，32 条解析、4 条未解析，状态 `cost-unresolved`，总成本 `null`；报告摘要 `bee58a935e86c1be6428c76a27ef79411ecbab3cd75bf398f44ac15db35e8298` |
| 源码摘要 | `2381147c63f4c09b7ae96d733414356a05a76b61a829d352489f9940b0d98338`（312 个文件，按 `script/gc_phase_c101_baseline_test.py` 的口径复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接，C100 起不变） |
| 证据文件 | `docs/evidence/gc_phase_c101_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在证据文件 |

源码摘要覆盖 `src/wasm`、`src/gcprofile`、`cmd/liwenfuel/gc_*`、`args.mbt`、`main.mbt`、GC Schema、GC 向量、`script/gc_*.py`、`schema_check.py` 与 `check.sh`。C101 新增 `src/gcprofile/gccostsites.mbt`、`cmd/liwenfuel/gc_cost_sites.mbt`、`docs/schema/gc-cost-sites.schema.json`、`script/gc_phase_c101_test.py` 与 `script/gc_phase_c101_baseline_test.py`，并在 `script/check.sh` 的两个 assurance 循环与标题中加入 `gc_phase_c101_test`。文件数从 307 变为 312。

## 4 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 长度公式 | 四个正例总成本 9、4、6、6；`array.new_fixed` 按立即数 3 求值为 6 | 满足 |
| 零长度基价 | `i32.const 0` 的 `array.new` 收 3，不因长度为 0 归零 | 满足 |
| 非字面长度 | `unresolved-new`、`unresolved-copy` 状态 `cost-unresolved`，总成本 `null` | 满足 |
| 负长度 | `negative-length` 原因 `negative-length`，成本 `null` | 满足 |
| 真实产物 | 36 条指令、32 解析、4 未解析、总成本 `null`；报告摘要固定 | 满足 |
| 确定性 | 同一模块两次运行报告摘要相同 | 满足 |
| 身份不改写 | `gc-restricted-2` 与 `gc-cost-v2` 摘要不变；24 条规则全部 `receipt_ready=false` | 满足 |
| 解码拒绝 | `ref.i31` 模块退出 2、`LF-E002 GC ref.i31`；非字面长度的站点不被猜测 | 满足 |
| 用法拒绝 | `--profile gc-restricted-1` 退出 1；缺失输入与坏字节退出 2 | 满足 |
| 外部差分 | 10 个模块（probe + 9 个夹具）全部被 `wasm-tools validate` 接受 | 满足 |
| 契约 | `script/gc_phase_c101_test.py` 109/109 项通过 | 满足 |
| Schema | `gc-cost-sites-v1` 通过 `schema_check.py`，全日 87 个案例、2 个严格模式负控制、0 未执行 | 满足 |
| 既有契约 | C90–C100 复跑通过；单元测试与集成测试不变 | 满足 |
| 计量与收据 | 未插桩、未计量、未签发收据；`gc-instrument` 仍拒绝 `gc-restricted-2` | 阻塞（后续阶段） |

## 5 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 推导 | `src/gcprofile/gccostsites.mbt` | 解码、规则绑定、长度来源判定、`checked-i64` 求值、规范文本与摘要、JSON |
| CLI | `cmd/liwenfuel/gc_cost_sites.mbt`、`main.mbt`、`moon.pkg` | `gc-cost-sites` 子命令与帮助；native-only 声明 |
| Schema | `docs/schema/gc-cost-sites.schema.json` | 报告结构、状态与解析/未解析的一致性约束 |
| 测试 | `script/gc_phase_c101_test.py`、`script/gc_phase_c101_baseline_test.py` | 109 项契约、WAT 夹具、真实产物基线 |
| 门禁 | `script/check.sh` | 两个 assurance 循环纳入 `gc_phase_c101_test`，标题加入 `gc phase c101` |

## 6 边界与后续阶段

C101 只证明“静态可确定的长度按公式计价，静态不可确定的长度明确拒绝”。它不覆盖：

- 执行时长度：长度来自局部、全局、调用或算术时不折叠，即使入口常量分析能求出；
- 数据/元素段边界：`array.new_data` / `array.new_elem` 的段长与越界 Trap 尚未建模；
- 分配失败与转换失败账本：报告只给指令成本，不产生运行期分类；
- 插桩与独立复核：没有 S-EAGER 片段、擦除等价或第二实现重建站点；
- 收据：`receipt_ready` 仍为 `false`。

下一步按远期规划 §3.2 第 3 条：扩展验证器，独立重建成本站点与规则绑定，而不是信任推导器输出；随后为 `array.new` 系列引入动态长度预扣，并让擦除等价与运行期差分覆盖这些站点。
