# Wasm-GC Phase B C106 预扣计划独立重建基线

本文件冻结 `gc-phase-c106-baseline-1`。C105 的 `gc-precharge-plan` 与 `gc-cost-sites` 出自同一套推导函数，能证明内部一致，但不能独立证明计划本身正确。C106 增加 `gc-check-precharge-plan`：第二实现从独立重建的成本站点出发，自行判定检查点、单位、规则字段与总额，再逐字段比对。

本阶段不改规则、不改身份：`gc-cost-v2` 的 24 条规则、`gc-restricted-2` 的解码范围、C105 的计划摘要与 0 收据状态都保持不变。

## 1 独立重建语义

第二实现不调用第一实现的计划构造，也不复用其检查点判定。它调用独立的成本站点重建，得到每个指令的规则、金额与操作数来源，然后自行完成：

- 检查点：`cost` 有值进 `precharge`，无值进 `runtime-precharge`；
- 单位：静态与立即数规则为 `null`，字面长度规则取计数，运行期规则取 `null`；
- 运行期操作数与原因：运行期站点固定为 `length` 与 `operand-length-not-literal`；
- 口径：复制 `zero_length`、`overflow`、`trap_order`；
- 状态与总额：有运行期站点时 `precharge-deferred`、总额 `null`；全部静态时 `precharge-complete` 并给出总额；无 GC 指令时 `no-gc-instructions`；
- 规范摘要：按第二实现自己的序列化重算。

比对覆盖模块摘要、状态、函数体数、指令数、预扣/运行期计数、总额、计划摘要，以及每个站点的 17 个字段。任何一项不同即 `mismatch`，CLI 退出 3。

## 2 测量结果

`probe.wasm`：`verified`，36 个站点，预期与实际摘要同为 `abeacd0a079c702dbd31d4fc2bfd0c319fe883c830de5c88fe3adadf120ab158`，0 差异。

`corpus.wasm`：`verified`，44 个站点，预期与实际摘要同为 `c075f3ba20c3f9b176d00f768d3ab592b635c3155d0515a7bcc0f0d990cbd1fa`，0 差异。

C101 的 9 个夹具全部验证通过：四个字面长度模块为 `precharge-complete`，三个运行期模块为 `precharge-deferred`，无 GC 模块为 `no-gc-instructions`；每个夹具的检查摘要等于其自身计划摘要。`ref.i31` 仍退出 2，封闭 Profile 退出 1。

差异路径由单元测试覆盖：成本不同时报 `sites[0].cost`、`precharge_total` 与 `plan_sha256`；站点数不同时报 `sites.length` 与 `instruction_count`。

## 3 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c106-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 解码 Profile | `gc-restricted-2`，`defined-decode`；摘要 `40463522ae46b06092f290ee74c4800bc8ac71da318a0aac99a2a4225044e98a`（不变） |
| 成本身份 | `gc-cost-v2`，`defined-decode`；24 条规则，0 条可签发收据；摘要 `50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0`（不变） |
| 真实产物 1 | `probe.wasm`，4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`；检查 36/36，0 差异 |
| 真实产物 2 | `corpus.wasm`，4439 字节，sha256 `6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f`；检查 44/44，0 差异 |
| 计划摘要 | probe `abeacd0a079c…`、corpus `c075f3ba20c3…`（与 C105 相同，预期与实际一致） |
| 检查 Schema | `gc-precharge-check-v1` |
| 源码摘要 | `6d978fbf786c6aa9f4ea20e374ed59d8f7930692c7a549d45c9964fbbda3bbe7`（345 个文件，按 `script/gc_phase_c106_baseline_test.py` 的口径复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（不变） |
| 证据文件 | `docs/evidence/gc_phase_c106_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在证据文件 |

文件数从 339 变为 345：新增 `src/gcprofile/gcprecheck.mbt`、`src/gcprofile/gcprecheck_wbtest.mbt`、`cmd/liwenfuel/gc_check_precharge_plan.mbt`、`docs/schema/gc-precharge-check.schema.json`、`script/gc_phase_c106_test.py` 与 `script/gc_phase_c106_baseline_test.py`。

## 4 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 真实产物验证 | probe 与 corpus 均为 `verified`，0 差异 | 满足 |
| 摘要一致 | 两份产物的预期摘要、实际摘要与 C105 计划摘要三方相同 | 满足 |
| 独立来源 | 第二实现只调用独立成本站点重建，不调用第一实现计划构造 | 满足 |
| 站点逐字段 | 每个站点的 17 个字段、计数、状态与总额全部比对 | 满足 |
| 夹具覆盖 | 8 个非 `ref.i31` 夹具全部 `verified`，检查摘要等于计划摘要；`ref.i31` 退出 2 | 满足 |
| 差异路径 | 单元测试分别命中成本、总额、计划摘要、站点数与指令数字段 | 满足 |
| 拒绝路径 | 封闭 Profile 退出 1；缺失输入与坏字节退出 2 | 满足 |
| 确定性 | 同一模块两次检查的实际摘要相同 | 满足 |
| 身份不改写 | `gc-restricted-2`、`gc-cost-v2` 与 C105 计划摘要不变；24 条规则仍 0 收据 | 满足 |
| 外部差分 | probe、corpus 与 9 个夹具共 11 个模块被 `wasm-tools validate` 接受 | 满足 |
| 契约 | `script/gc_phase_c106_test.py` 84/84 项通过 | 满足 |
| Schema | `gc-precharge-check-v1` 通过严格 schema，全日 90 个案例、2 个严格模式负控制、0 未执行 | 满足 |
| 单元测试 | `src/wasm` 112/112 与 `src/gcprofile` 932/932，四后端一致；integration native 155/155 | 满足 |
| 计量与收据 | 仍未插桩、未计量、未签发收据；检查只比对计划 | 阻塞（后续阶段） |

## 5 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 第二实现 | `src/gcprofile/gcprecheck.mbt` | 从独立成本站点重建计划，自行判定检查点与总额，逐字段比对 |
| CLI | `cmd/liwenfuel/gc_check_precharge_plan.mbt`、`main.mbt`、`moon.pkg` | `gc-check-precharge-plan` 子命令、摘要输出与退出码；native-only 声明 |
| Schema | `docs/schema/gc-precharge-check.schema.json` | `verified` 时差异数组为空、摘要为 64 位十六进制的严格约束 |
| 测试 | `src/gcprofile/gcprecheck_wbtest.mbt`、`script/gc_phase_c106_test.py`、`script/gc_phase_c106_baseline_test.py` | 差异路径单元测试、84 项契约与冻结 |
| 门禁 | `script/check.sh`、`script/schema_check.py` | assurance 循环与 schema 案例纳入 C106 |

## 6 边界与后续阶段

C106 只独立校验计划。它不覆盖：

- 插桩：没有把 `runtime-precharge` 变成模块内的长度读取与燃料扣减；
- 擦除等价与 v8/wasm5 运行期差分：没有执行任何预扣；
- 收据：24 条规则仍不可签发。

下一步：为 `runtime-precharge` 站点生成插桩片段（读取长度、`checked-i64` 求值、`precharge-then-trap`），用擦除等价验证插桩可逆，再让两份真实产物在 v8 与 wasm5 下跑同一差分。
