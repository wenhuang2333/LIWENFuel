# Wasm-GC Phase B C102 成本站点独立重建基线

本文件冻结 `gc-phase-c102-baseline-1`。远期规划 §3.2 第三条要求“扩展验证器，使其独立重建计量点、检查点和规则绑定，而不是信任插桩器输出的 GC 结构”。C101 已让成本站点可推导；C102 增加第二实现 `gc-check-cost-sites`，从模块字节重新判定每条 GC 指令的成本来源与金额，并与第一份报告逐字段比对。两份报告必须完全一致，否则退出 3。

本阶段不改规则、不改身份：`gc-cost-v2` 的 24 条规则、`gc-restricted-2` 的解码范围、两个摘要与 0 收据状态都保持不变。

## 1 独立性边界

第二实现位于 `src/gcprofile/gccostssecond.mbt`，不调用 `gc_cost_sites_v2`、`gc_site_for` 或 `gc_site_units`。它自行遍历函数体，维护“上一条指令是否为字面 `i32.const`”的状态，自行判定静态、立即数计数与操作数长度三类来源，用自己的负数与 i64 溢出检查求值，并用自己的规范文本计算摘要。两份规范文本必须逐字节一致，摘要相同才算通过。

指令解码仍是共享的 `decode_module_gc_v2`。本检查的对象是成本推导与规则绑定，不是 Wasm 解码；解码层由 C100 的往返测试与 `wasm-tools` 外部差分覆盖。

比对覆盖模块摘要、状态、函数体数、指令数、解析/未解析数、总成本、报告摘要与每个站点的函数体索引、偏移、子操作码、名称、来源、操作数名、单位数、基价、单价、成本与原因。第一处差异即记入 `mismatches`，报告状态为 `mismatch`。

## 2 测量结果

`examples/moonbit_gc/probe.wasm`（4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`）在第二实现下重建 36 个站点，与第一份报告全部一致：状态 `verified`、0 处差异、期望与实际报告摘要都是 `bee58a935e86c1be6428c76a27ef79411ecbab3cd75bf398f44ac15db35e8298`。

C101 的八个 WAT 夹具逐一通过 `gc-check-cost-sites`：包括字面长度 9/4/6/6、零长度基价、非字面长度与负长度的拒绝。每个夹具的期望摘要都与 `gc-cost-sites` 的输出相同。`ref.i31` 模块在第二实现同样按 `LF-E002 GC ref.i31` 拒绝；`--profile gc-restricted-1` 退出 1；缺失输入与坏字节退出 2。

## 3 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c102-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 解码 Profile | `gc-restricted-2`，`defined-decode`；摘要 `40463522ae46b06092f290ee74c4800bc8ac71da318a0aac99a2a4225044e98a`（不变） |
| 成本身份 | `gc-cost-v2`，`defined-decode`；24 条规则，0 条可签发收据；摘要 `50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0`（不变） |
| 真实产物 | `examples/moonbit_gc/probe.wasm`，4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`；`wasm-tools validate` 接受 |
| 第二实现 | 36 个站点全部一致，状态 `verified`、0 差异；期望与实际摘要 `bee58a935e86c1be6428c76a27ef79411ecbab3cd75bf398f44ac15db35e8298` |
| 源码摘要 | `d13a6d27c7d701625c914a822f68d66fe43bc78883abe86933b67e10eda1d525`（318 个文件，按 `script/gc_phase_c102_baseline_test.py` 的口径复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接） |
| 证据文件 | `docs/evidence/gc_phase_c102_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在证据文件 |

源码摘要覆盖 `src/wasm`、`src/gcprofile`、`cmd/liwenfuel/gc_*`、`args.mbt`、`main.mbt`、GC Schema、GC 向量、`script/gc_*.py`、`schema_check.py` 与 `check.sh`。C102 新增 `src/gcprofile/gccostssecond.mbt` 与单元测试、`cmd/liwenfuel/gc_check_cost_sites.mbt`、`docs/schema/gc-cost-sites-check.schema.json`、`script/gc_phase_c102_test.py` 与 `script/gc_phase_c102_baseline_test.py`，并在 `script/check.sh` 的两个 assurance 循环与标题中加入 `gc_phase_c102_test`。文件数从 312 变为 318。

## 4 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 真实产物一致性 | probe 的 36 个站点、状态、计数、总成本与摘要两份实现完全一致，0 差异 | 满足 |
| 摘要绑定 | 期望与实际摘要都等于 C101 的 `bee58a93…` | 满足 |
| 夹具一致性 | 8 个字面/零长度/非字面/负长度夹具逐一 `verified`，摘要与 `gc-cost-sites` 相同 | 满足 |
| 拒绝路径 | 单元测试构造站点成本、站点数与摘要差异，均得到 `mismatch` 与对应字段 | 满足 |
| 解码拒绝 | `ref.i31` 退出 2、`LF-E002 GC ref.i31`；坏字节与缺失输入退出 2 | 满足 |
| 用法拒绝 | `--profile gc-restricted-1` 退出 1 | 满足 |
| 确定性 | 同一模块两次运行的期望/实际摘要相同 | 满足 |
| 身份不改写 | `gc-restricted-2` 与 `gc-cost-v2` 摘要不变；24 条规则仍 0 收据 | 满足 |
| 外部差分 | 10 个模块（probe + 9 个夹具）全部被 `wasm-tools validate` 接受 | 满足 |
| 契约 | `script/gc_phase_c102_test.py` 75/75 项通过 | 满足 |
| Schema | `gc-cost-sites-check-v1` 通过 `schema_check.py`，全日 88 个案例、2 个严格模式负控制、0 未执行 | 满足 |
| 单元测试 | `src/wasm` 112/112 与 `src/gcprofile` 926/926（含 3 项第二实现比对测试），四后端一致 | 满足 |
| 计量与收据 | 未插桩、未计量、未签发收据；第二实现只比对分析报告 | 阻塞（后续阶段） |

## 5 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 第二实现 | `src/gcprofile/gccostssecond.mbt` | 独立遍历、长度来源判定、求值、规范文本、逐字段比对与 JSON |
| CLI | `cmd/liwenfuel/gc_check_cost_sites.mbt`、`main.mbt`、`moon.pkg` | `gc-check-cost-sites` 子命令与帮助；native-only 声明 |
| Schema | `docs/schema/gc-cost-sites-check.schema.json` | 检查报告结构与 `verified` 时 0 差异的约束 |
| 测试 | `script/gc_phase_c102_test.py`、`script/gc_phase_c102_baseline_test.py`、`src/gcprofile/gccostssecond_wbtest.mbt` | 75 项契约、真实产物基线、3 项差异路径单元测试 |
| 门禁 | `script/check.sh` | 两个 assurance 循环纳入 `gc_phase_c102_test`，标题加入 `gc phase c102` |

## 6 边界与后续阶段

C102 只证明两份实现对该输入给出相同报告。它不覆盖：

- 已发布报告的绑定：没有 `--report FILE` 输入，尚未核对第三方保存的报告文件；
- 解码独立性：第二实现仍共享 `decode_module_gc_v2`；
- 执行时长度：第二实现同样只折叠紧邻的字面 `i32.const`；
- 插桩、擦除等价、运行期差分与收据：全部未进入本阶段。

下一步：增加 `--report FILE` 的严格读取与摘要重算，使检查同时绑定外部保存的报告；再为 `array.new` 系列设计动态长度预扣，让擦除等价与运行期差分覆盖这些站点。
