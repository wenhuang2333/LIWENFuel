# Wasm-GC Phase B C107 运行期预扣插桩基线

本文件冻结 `gc-phase-c107-baseline-1`。C105、C106 只把规则展开成计划并独立校验计划，运行期站点仍是模块外的空洞。C107 为 `gc-restricted-2` 落地 `gc-metering-layout-v2`：静态、立即数与字面长度站点在指令前扣固定金额；运行期长度站点读取栈顶 `i32`，按 `checked-i64` 求值并扣费，再把操作数放回栈顶，随后执行原指令。

本阶段不改 `gc-cost-v2` 规则与 `gc-restricted-2` 解码范围；24 条规则仍 `receipt_ready=false`，不签发收据。

## 1 运行期片段语义

运行期片段按以下顺序执行：

1. `global.set G_LEN` 保存栈顶长度；
2. `i64.extend_i32_u` 后与规则阈值比较，超过即调用 `F_OVERFLOW`（`checked-i64`）；
3. 计算 `base + per_unit × length`，从 `G_FUEL` 扣减；
4. 余额为负时调用 `F_EXHAUST`；
5. `global.get G_LEN` 把长度放回栈顶，原指令看到的数据不变。

零长度按 `charge-base` 收基价。扣费发生在原指令之前（`precharge-then-trap`），因此分配失败、越界或转换失败时燃料已经扣除。字面长度站点不进入运行期片段，直接按同一公式静态求值。

擦除要求追加块与片段逐指令匹配：静态片段金额必须等于规则成本，运行期片段的基价、单价与阈值必须等于规则值；擦除结果与原模块逐字节相等。

## 2 测量结果

`probe.wasm`：36 个站点，32 `precharge` / 4 `runtime-precharge`，状态 `instrumented-dynamic`，`static_cost_total=null`；插桩摘要 `77d2554a0003a98c76f1560aab497dcf8af50aaeb9b41d56b579ed10991ec1ef`，报告摘要 `b20ef5f6d9f6e6571bb610ea9b8e6c8b884fb59931325d95bd97c07f3d3fb670`。v8 完成执行并扣费 39，wasm5 语义一致。

`corpus.wasm`：44 个站点，39 / 5，状态 `instrumented-dynamic`；插桩摘要 `856909f81f0e6b43ea11b5cfd9ae79d7ff213c506c0c4219c5adae31546d2936`，报告摘要 `bf03882746bce4dac90dc744ee8ba31a3cb6cd91c3f9be512ea315d50fd9d022`。v8 扣费 67，wasm5 语义一致。

两个产物的擦除结果都与原模块逐字节相等，`gc-check-instrument --profile gc-restricted-2` 均 `verified`，0 差异。

夹具：字面长度与立即数模块 `instrumented-static`（`array.new` 5 元素 8、0 元素 3、`array.new_fixed` 3 元素 6、`array.fill` 3 计数 6）；非字面 `array.new` 与非字面 `array.copy` 为 `instrumented-dynamic`；负长度、无 GC 与 `ref.i31` 在插桩前拒绝。

## 3 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c107-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 解码 Profile | `gc-restricted-2`，`defined-decode`；摘要 `40463522ae46b06092f290ee74c4800bc8ac71da318a0aac99a2a4225044e98a`（不变） |
| 成本身份 | `gc-cost-v2`，`defined-decode`；24 条规则，0 条可签发收据；摘要 `50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0`（不变） |
| 布局 | `gc-metering-layout-v2`；摘要 `309fe98320c39916c0086168082af654ff781b5ab48bf26356b9efc26c603f81` |
| 真实产物 1 | `probe.wasm`，4053 字节，sha256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`；32 + 4，v8 扣费 39 |
| 真实产物 2 | `corpus.wasm`，4439 字节，sha256 `6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f`；39 + 5，v8 扣费 67 |
| 源码摘要 | `34b36024d679709517fedf3b1a0555375432efdb8f74eb4825d2bd5f36f0a144`（355 个文件，按 `script/gc_phase_c107_baseline_test.py` 的口径复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（不变） |
| 证据文件 | `docs/evidence/gc_phase_c107_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在证据文件 |

文件数从 345 变为 355：新增 `src/gcprofile/gcinst2.mbt`、`src/gcprofile/gcinst2_wbtest.mbt`、三份 v2 Schema、`script/gc_phase_c107_test.py`、`script/gc_phase_c107_baseline_test.py`；源码摘要口径同时纳入 `cmd/liwenfuel/v8_exec_embed.mbt`、`script/v8_exec.mjs` 与 `script/embed_v8_exec.py`。

## 4 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 真实产物插桩 | probe 32/4、corpus 39/5，状态 `instrumented-dynamic` | 满足 |
| 静态与运行期分流 | 字面与立即数站点 `precharge`，非字面长度站点 `runtime-precharge` | 满足 |
| 运行期口径 | 运行期站点 `cost=null`、`units=null`、`runtime_operand` 为规则操作数、`charge-base`、`checked-i64`、`precharge-then-trap` | 满足 |
| 擦除等价 | 两份产物擦除后与原模块逐字节相等，`gc-check-instrument` `verified`、0 差异 | 满足 |
| 运行期差分 | v8 与 wasm5 均执行完成且语义一致；v8 分别扣费 39 与 67 | 满足 |
| 夹具覆盖 | 字面与立即数静态、非字面 `array.new`/`array.copy` 运行期 | 满足 |
| 拒绝路径 | 负长度、无 GC 与 `ref.i31` 退出 2；封闭 Profile 退出 1；缺失输入退出 2 | 满足 |
| 确定性 | 同一模块重复插桩得到相同制品与报告摘要 | 满足 |
| 收据边界 | 24 条规则仍 `receipt_ready=false`；报告固定 `false` | 满足 |
| 外部差分 | probe、corpus 与 9 个夹具共 11 个模块被 `wasm-tools validate` 接受；插桩制品同样通过 | 满足 |
| 契约 | `script/gc_phase_c107_test.py` 159/159 项通过 | 满足 |
| Schema | 三份 v2 Schema 通过严格校验，全日 93 个案例、2 个严格模式负控制、0 未执行 | 满足 |
| 单元测试 | `src/wasm` 112/112 与 `src/gcprofile` 935/935，四后端一致；integration native 155/155 | 满足 |
| 运行期收据 | 仍未签发收据；差分只证明语义与账本一致 | 阻塞（后续阶段） |

## 5 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 插桩与擦除 | `src/gcprofile/gcinst2.mbt` | `gc-metering-layout-v2`、暂存全局、溢出入口、运行期片段、逐字段擦除 |
| 复核 | `src/gcprofile/gcinst2.mbt` | 第二实现从独立成本站点重建期望，擦除字节与原模块比较 |
| CLI | `cmd/liwenfuel/gc_instrument.mbt`、`gc_erase.mbt`、`gc_check_instrument.mbt`、`gc_run.mbt` | `--profile gc-restricted-2` 路径与 v2 报告、运行期差分 |
| 引擎宿主 | `script/v8_exec.mjs`、`cmd/liwenfuel/v8_exec_embed.mbt` | v8 实例化提供 `spectest` 打印桩，供真实 MoonBit 产物导入 |
| Schema | `docs/schema/gc-instrument-v2.schema.json`、`gc-instrument-check-v2.schema.json`、`gc-run-report-v3.schema.json` | 站点、状态与运行期口径的严格约束 |
| 测试 | `src/gcprofile/gcinst2_wbtest.mbt`、`script/gc_phase_c107_test.py`、`script/gc_phase_c107_baseline_test.py` | 3 项单测、159 项契约与冻结 |

## 6 边界与后续阶段

C107 只覆盖 `gc-restricted-2` 的插桩、擦除等价与运行期差分。它不覆盖：

- 运行期收据：账本可观察，但规则仍不可签发；
- 静态上界：v2 差分不声明 `bound`，只比较语义与扣费；
- 其他运行时：只验证 v8 与 wasm5。

下一步：把 v8 账本、擦除等价与站点绑定组合成可签发的运行期收据，再让收据检查独立重建预算、扣费与 Trap 分类。
