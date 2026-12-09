# Wasm-GC Phase B C105 预扣检查点基线

本文件冻结 `gc-phase-c105-baseline-1`。`gc-cost-v2` 的规则已经写明零长度口径、溢出口径与扣费次序，但 `gc-cost-sites` 只输出金额，运行期站点仍是一个未解析的空洞。C105 增加 `gc-precharge-plan`，把规则口径展开到每个站点：可静态结算的进 `precharge` 检查点，长度来自运行期的进 `runtime-precharge` 检查点，并显式给出 `zero_length`、`overflow`、`trap_order` 与运行期操作数。

本阶段不改规则、不改身份：`gc-cost-v2` 的 24 条规则、`gc-restricted-2` 的解码范围、两个摘要与 0 收据状态都保持不变。

## 1 检查点语义

`precharge` 站点有确定金额：静态规则取基价，`array.new_fixed` 取立即数计数，紧邻字面 `i32.const` 的数组长度按 `base + per_unit × units` 求值。它们的 `units` 为静态计数（静态规则为 `null`），`runtime_operand` 为 `null`。

`runtime-precharge` 站点没有金额：`runtime_operand` 为 `length`，插桩时读取栈顶 `i32` 长度，按同一公式做 `checked-i64` 求值，并在分配前扣费。规则字段固定为：

- `zero_length = charge-base`：长度 0 仍收基价，不短路为 0；
- `overflow = checked-i64`：加乘溢出即拒绝，不环绕；
- `trap_order = precharge-then-trap`：先扣费，再执行越界等 Trap。

存在 `runtime-precharge` 站点时 `precharge_total` 为 `null`、状态为 `precharge-deferred`；全部可静态结算时为 `precharge-complete` 并给出总额；没有 GC 指令时为 `no-gc-instructions`。无成本规则的指令直接拒绝，计划不编造检查点。

计划的金额、基价与单价与 `gc-cost-sites` 逐站点相同；C105 在契约里对两份真实产物做交叉核对。

## 2 测量结果

`probe.wasm`：36 个站点，32 个 `precharge`、4 个 `runtime-precharge`（三个 `array.new`、一个 `array.new_data`），状态 `precharge-deferred`、总额 `null`、计划摘要 `abeacd0a079c702dbd31d4fc2bfd0c319fe883c830de5c88fe3adadf120ab158`。

`corpus.wasm`：44 个站点，39 个 `precharge`、5 个 `runtime-precharge`（三个 `array.new`、一个 `array.new_default`、一个 `array.new_data`），状态 `precharge-deferred`、总额 `null`、计划摘要 `c075f3ba20c3f9b176d00f768d3ab592b635c3155d0515a7bcc0f0d990cbd1fa`。

C101 的夹具给出完整的状态覆盖：字面长度 9/4/6/6 的四个模块 `precharge-complete` 且总额与 `gc-cost-sites` 相同；非字面长度、负长度与非字面批量复制模块 `precharge-deferred`；无 GC 模块 `no-gc-instructions`；`ref.i31` 仍退出 2。

## 3 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c105-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 解码 Profile | `gc-restricted-2`，`defined-decode`；摘要 `40463522ae46b06092f290ee74c4800bc8ac71da318a0aac99a2a4225044e98a`（不变） |
| 成本身份 | `gc-cost-v2`，`defined-decode`；24 条规则，0 条可签发收据；摘要 `50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0`（不变） |
| 真实产物 1 | `probe.wasm`，4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`；32 预扣 / 4 运行期 |
| 真实产物 2 | `corpus.wasm`，4439 字节，sha256 `6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f`；39 预扣 / 5 运行期 |
| 计划摘要 | probe `abeacd0a079c…`、corpus `c075f3ba20c3…` |
| 源码摘要 | `388731d5c9b411eb6a09142a60cc66faed6906b83fe3882cc261f29b5f4ed9a9`（339 个文件，按 `script/gc_phase_c105_baseline_test.py` 的口径复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（不变） |
| 证据文件 | `docs/evidence/gc_phase_c105_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在证据文件 |

文件数从 334 变为 339：新增 `src/gcprofile/gcprecharge.mbt`、`cmd/liwenfuel/gc_precharge_plan.mbt`、`docs/schema/gc-precharge-plan.schema.json`、`script/gc_phase_c105_test.py` 与 `script/gc_phase_c105_baseline_test.py`。

## 4 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 检查点划分 | probe 32/4、corpus 39/5，与 `gc-cost-sites` 的解析/未解析计数一致 | 满足 |
| 运行期口径 | 所有运行期站点 `runtime_operand=length`、`zero_length=charge-base`、`overflow=checked-i64`、`trap_order=precharge-then-trap` | 满足 |
| 金额一致 | 两份真实产物的每个站点在成本、基价与单价上与 `gc-cost-sites` 相同 | 满足 |
| 状态覆盖 | 四个字面长度夹具 `precharge-complete`、三个运行期夹具 `precharge-deferred`、无 GC 夹具 `no-gc-instructions` | 满足 |
| 总额边界 | 延迟计划总额为 `null`；完整计划总额等于 `gc-cost-sites` 的总成本 | 满足 |
| 拒绝路径 | `ref.i31` 退出 2；v1 Profile 退出 1；缺失输入与坏字节退出 2 | 满足 |
| 确定性 | 同一模块两次生成的计划摘要相同 | 满足 |
| 身份不改写 | `gc-restricted-2` 与 `gc-cost-v2` 摘要不变；24 条规则仍 0 收据 | 满足 |
| 外部差分 | probe、corpus 与 9 个夹具共 11 个模块被 `wasm-tools validate` 接受 | 满足 |
| 契约 | `script/gc_phase_c105_test.py` 98/98 项通过 | 满足 |
| Schema | `gc-precharge-plan-v1` 通过严格 schema，全日 89 个案例、2 个严格模式负控制、0 未执行 | 满足 |
| 单元测试 | `src/wasm` 112/112 与 `src/gcprofile` 929/929，四后端一致 | 满足 |
| 计量与收据 | 仍未插桩、未计量、未签发收据；计划只描述检查点 | 阻塞（后续阶段） |

## 5 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 计划 | `src/gcprofile/gcprecharge.mbt` | 逐站点展开检查点、规则口径、总额与规范摘要 |
| CLI | `cmd/liwenfuel/gc_precharge_plan.mbt`、`main.mbt`、`moon.pkg` | `gc-precharge-plan` 子命令与帮助；native-only 声明 |
| Schema | `docs/schema/gc-precharge-plan.schema.json` | 站点与状态的严格约束 |
| 测试 | `script/gc_phase_c105_test.py`、`script/gc_phase_c105_baseline_test.py` | 98 项契约、计划冻结与逐站点交叉核对 |
| 门禁 | `script/check.sh`、`script/schema_check.py` | assurance 循环与 schema 案例纳入 C105 |

## 6 边界与后续阶段

C105 只把规则口径变成可检查的计划。它不覆盖：

- 插桩：没有把 `runtime-precharge` 变成模块内的长度读取与燃料扣减；
- 擦除等价与 v8/wasm5 运行期差分：没有执行任何预扣；
- 收据：24 条规则仍不可签发。

下一步：为 `runtime-precharge` 站点生成插桩片段（读取长度、`checked-i64` 求值、`precharge-then-trap`），用擦除等价验证插桩可逆，再让两份真实产物在 v8 与 wasm5 下跑同一差分。
