# Wasm-GC Phase B C103 成本站点报告绑定基线

本文件冻结 `gc-phase-c103-baseline-1`。C102 的第二实现只比对两份当场生成的报告；远期规划 §3.2 第三条要求验证器独立重建并核对规则绑定，因此 C103 让 `gc-check-cost-sites --report FILE` 读取外部保存的 `gc-cost-sites-v1` 报告：严格重建规范文本与 `report_sha256`，再与从模块字节重建的第二实现逐字段比对。

本阶段不改规则、不改身份：`gc-cost-v2` 的 24 条规则、`gc-restricted-2` 的解码范围、两个摘要与 0 收据状态都保持不变。

## 1 读取与绑定语义

读取器位于 `src/gcprofile/gccostsreport.mbt`，使用与 `gc-check-plan` 相同的严格 JSON 入口：`reject_duplicate_keys=true`、字段集合精确匹配、类型与取值范围校验、1 MiB 上限。未知 `schema_version` 按不支持的格式拒绝，不猜测字段含义。

读取器不信任报告里的任何声明值：

- `report_sha256` 由字段重建的规范文本重新计算，与声明值不一致时记录 `report_sha256.recomputed`；
- `profile_version`、`cost_model`、`cost_model_sha256` 与第二实现当前身份逐项比对；
- 模块摘要、状态、函数体数、指令数、解析/未解析数、总成本、报告摘要与每个站点字段由 `gc_cost_sites_compare` 比对。

任何一项不同，检查状态为 `mismatch` 并退出 3。读取器同时接受"篡改字段后重新计算摘要"的报告：自摘要只会与篡改后的规范文本一致，站点比对仍会拒绝它。总成本不在规范文本里，所以只改总成本并重新签名的报告同样由字段比对拒绝。

畸形报告——缺字段、重复键、非法 JSON、未知格式——在进入比对前退出 2。模块与 `--report` 不能同时读标准输入，否则退出 1。

## 2 测量结果

`examples/moonbit_gc/probe.wasm`（4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`）发布的报告有 36 个站点、摘要 `bee58a935e86c1be6428c76a27ef79411ecbab3cd75bf398f44ac15db35e8298`；`--report` 绑定回同一模块后状态 `verified`、0 差异、期望与实际摘要相同。

C101 的八个 WAT 夹具与零长度、非字面长度、无 GC 模块各自发布报告并绑定成功，摘要与 `gc-cost-sites` 输出一致。`ref.i31` 在发布阶段即按 `LF-E002 GC ref.i31` 退出 2。

篡改路径逐一构造：站点成本、总成本、模块摘要、报告摘要、状态、Profile、成本模型与成本模型摘要、站点名称被编辑后都退出 3，差异字段与编辑位置对应；其中站点成本、总成本、状态、Profile、成本模型与模型摘要的用例先按篡改后的规范文本重算并写回 `report_sha256`，证明结论不依赖声明的自摘要。缺字段、未知格式、重复键、非法 JSON 退出 2；双标准输入退出 1。

## 3 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c103-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 解码 Profile | `gc-restricted-2`，`defined-decode`；摘要 `40463522ae46b06092f290ee74c4800bc8ac71da318a0aac99a2a4225044e98a`（不变） |
| 成本身份 | `gc-cost-v2`，`defined-decode`；24 条规则，0 条可签发收据；摘要 `50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0`（不变） |
| 真实产物 | `examples/moonbit_gc/probe.wasm`，4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`；`wasm-tools validate` 接受 |
| 报告绑定 | 发布报告的 36 个站点与第二实现全部一致，状态 `verified`、0 差异；摘要 `bee58a935e86c1be6428c76a27ef79411ecbab3cd75bf398f44ac15db35e8298` |
| 源码摘要 | `e8cd7d951ce5cfdb6f8ce0599e66078993cca2b901244a33fed17f84e861b23d`（322 个文件，按 `script/gc_phase_c103_baseline_test.py` 的口径复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接） |
| 证据文件 | `docs/evidence/gc_phase_c103_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在证据文件 |

源码摘要覆盖 `src/wasm`、`src/gcprofile`、`cmd/liwenfuel/gc_*`、`args.mbt`、`main.mbt`、GC Schema、GC 向量、`script/gc_*.py`、`schema_check.py` 与 `check.sh`。C103 新增 `src/gcprofile/gccostsreport.mbt` 与 3 项单元测试、`script/gc_phase_c103_test.py` 与 `script/gc_phase_c103_baseline_test.py`，并在 `script/check.sh` 的两个 assurance 循环与标题中加入 `gc_phase_c103_test`。文件数从 318 变为 322。

## 4 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 真实产物绑定 | probe 的发布报告绑定回模块后 36 个站点、状态、计数、总成本与摘要全部一致，0 差异 | 满足 |
| 摘要重算 | 读取器从字段重建规范文本，重算值等于发布摘要 `bee58a93…` | 满足 |
| 夹具绑定 | 8 个夹具逐一发布并绑定，摘要与 `gc-cost-sites` 相同 | 满足 |
| 拒绝路径 | 站点成本、总成本、模块摘要、报告摘要、状态、Profile、成本模型、模型摘要、站点名称被编辑后均退出 3，差异字段对应 | 满足 |
| 重签名拒绝 | 篡改字段并重算 `report_sha256` 后仍退出 3；总成本这类不在规范文本中的字段同样被字段比对拒绝 | 满足 |
| 格式拒绝 | 缺字段、未知 `schema_version`、重复键、非法 JSON 退出 2；缺失报告文件退出 2 | 满足 |
| 用法拒绝 | 模块与报告同时读标准输入退出 1；`--profile gc-restricted-1` 退出 1 | 满足 |
| 无报告回归 | 不带 `--report` 时仍对同一模块给出 `verified` | 满足 |
| 身份不改写 | `gc-restricted-2` 与 `gc-cost-v2` 摘要不变；24 条规则仍 0 收据 | 满足 |
| 外部差分 | 10 个模块（probe + 9 个夹具）全部被 `wasm-tools validate` 接受 | 满足 |
| 契约 | `script/gc_phase_c103_test.py` 125/125 项通过 | 满足 |
| Schema | `gc-cost-sites-check-v1` 输出形状不变，全日 88 个案例、2 个严格模式负控制、0 未执行 | 满足 |
| 单元测试 | `src/wasm` 112/112 与 `src/gcprofile` 929/929（含 3 项报告读取与摘要重算测试），四后端一致 | 满足 |
| 计量与收据 | 未插桩、未计量、未签发收据；绑定只核对分析报告 | 阻塞（后续阶段） |

## 5 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 读取与绑定 | `src/gcprofile/gccostsreport.mbt` | 严格读取报告、重建规范文本、重算摘要、Profile/成本模型绑定、与第二实现比对 |
| CLI | `cmd/liwenfuel/gc_check_cost_sites.mbt`、`main.mbt` | `--report FILE` 输入、双标准输入拒绝、帮助文本 |
| 测试 | `script/gc_phase_c103_test.py`、`script/gc_phase_c103_baseline_test.py`、`src/gcprofile/gccostsreport_wbtest.mbt` | 125 项契约、发布-绑定基线、3 项读取/重签名单元测试 |
| 门禁 | `script/check.sh` | 两个 assurance 循环纳入 `gc_phase_c103_test`，标题加入 `gc phase c103` |

## 6 边界与后续阶段

C103 只证明外部报告与模块、身份和字段一致。它不覆盖：

- 解码独立性：读取与第二实现仍共享 `decode_module_gc_v2`；
- 执行时长度：长度仍只折叠紧邻的字面 `i32.const`，没有运行期预扣；
- 擦除等价与 v8/wasm5 差分：全部未进入本阶段；
- 插桩、计量与收据：全部未进入本阶段。

下一步：为 `array.new` 系列设计动态长度预扣，把站点成本接到插桩布局；再让擦除等价与 v8/wasm5 运行期差分覆盖这些站点。

`docs/evidence/gc_phase_c103_baseline.txt` 由门禁日志生成，记录源码摘要、身份、契约与外部差分；`python3 script/gc_phase_c103_baseline_test.py` 重算这些值并核对，只读。
