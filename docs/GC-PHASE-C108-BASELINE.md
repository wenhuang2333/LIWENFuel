# Wasm-GC Phase B C108 可重放向量基线

本文件冻结 `gc-phase-c108-baseline-1`。C107 已把 `gc-restricted-2` 的插桩、擦除等价与运行期差分落到真实产物；C108 把这些行为固定成公开、可离线复放的向量包，使第三实现可以只凭 CLI 与向量数据重放同一组断言。

本阶段不改 `gc-restricted-2` 解码范围、`gc-cost-v2` 规则与 `gc-metering-layout-v2`。24 条规则仍 `receipt_ready=false`，不签发收据。

## 1 向量包语义

`docs/vectors/gc/vector-pack-v2.json`（`gc-vector-pack-v2`）绑定 11 个案例：两个真实 MoonBit 产物用仓库相对路径引用，九个夹具把模块字节内嵌为十六进制。每个案例固定模块摘要，以及适用的准入、成本站点、预扣计划、插桩报告、独立复查与擦除字段；拒绝案例固定命令、退出码、错误码与拒绝标记。

复放器 `script/gc_vector_v2_test.py` 只在临时目录写入模块副本与插桩产物，逐案例运行 `gc-admit`、`gc-cost-sites`、`gc-precharge-plan`、`gc-instrument`、`gc-check-instrument` 与 `gc-erase`。摘要由 CLI 重算后与向量比对；任一状态、计数或摘要漂移即退出 1。向量自身也校验模块 SHA-256、字段集合、十六进制、仓库相对路径边界与案例名唯一性。

向量是数据，不是支持声明：它记录 `gc-restricted-2` 当前的解码、成本、插桩与擦除行为，不表示运行期收据可签发。

## 2 测量结果

向量包摘要 `483fa925cd7be8fd9116e0fbbdb260d2396dd2259407baee3ed8bbbb57d7e28e`，11 个案例，复放 `652/652` 项检查通过，`wasm-tools validate 11/11`。

真实产物：`probe.wasm` 准入 36 指令 / 6 类型，成本 32 解析 / 4 未解析，插桩 `instrumented-dynamic` 32/4，报告摘要 `b20ef5f6d9f6e6571bb610ea9b8e6c8b884fb59931325d95bd97c07f3d3fb670`，插桩摘要 `77d2554a0003a98c76f1560aab497dcf8af50aaeb9b41d56b579ed10991ec1ef`；`corpus.wasm` 准入 44 指令 / 7 类型，成本 39/5，插桩 39/5，报告摘要 `bf03882746bce4dac90dc744ee8ba31a3cb6cd91c3f9be512ea315d50fd9d022`，插桩摘要 `856909f81f0e6b43ea11b5cfd9ae79d7ff213c506c0c4219c5adae31546d2936`。两者复查 `verified`、0 差异，擦除逐字节相等。

夹具：字面与立即数模块 `instrumented-static`（`array.new` 5 元素总额 9、0 元素总额 4、`array.new_fixed` 3 元素总额 6、`array.fill` 3 计数总额 6）；非字面 `array.new` 为 1 解析 / 1 未解析、`array.copy` 为 0 解析 / 1 未解析，均 `instrumented-dynamic`。负长度、无 GC 与 `ref.i31` 在插桩前拒绝；`ref.i31` 准入本身在偏移 36 被 `LF-E002` 拒绝。

## 3 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c108-baseline-1` |
| 冻结日期 | 2026-12-09 |
| 状态 | `frozen` |
| 解码 Profile | `gc-restricted-2`，`defined-decode`；摘要 `40463522ae46b06092f290ee74c4800bc8ac71da318a0aac99a2a4225044e98a`（不变） |
| 成本身份 | `gc-cost-v2`，`defined-decode`；24 条规则，0 条可签发收据；摘要 `50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0`（不变） |
| 布局 | `gc-metering-layout-v2`；摘要 `309fe98320c39916c0086168082af654ff781b5ab48bf26356b9efc26c603f81`（不变） |
| 向量包 | `gc-vector-pack-v2`；11 个案例；摘要 `483fa925cd7be8fd9116e0fbbdb260d2396dd2259407baee3ed8bbbb57d7e28e` |
| 复放契约 | `script/gc_phase_c108_test.py` 57/57；向量复放 652/652 |
| 源码摘要 | `d55080dcb1dd4e934c4fc3e5069cd1cff3448cad598ddee64c89936b25ba819b`（359 个文件，按 `script/gc_phase_c108_baseline_test.py` 的口径复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（不变） |
| 证据文件 | `docs/evidence/gc_phase_c108_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在证据文件 |

文件数从 355 变为 359：新增 `docs/vectors/gc/vector-pack-v2.json`、`script/gc_vector_v2_test.py`、`script/gc_phase_c108_test.py`、`script/gc_phase_c108_baseline_test.py`；`docs/vectors/gc/README.md`、`script/check.sh`、`docs/ai-log.md`、`docs/README.md`、`docs/ROADMAP.md` 与 `docs/FEATURE-PROFILES.md` 同步更新。

## 4 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 真实产物可重放 | probe 32/4、corpus 39/5 的准入、成本、计划、插桩、复查与擦除全部固定 | 满足 |
| 夹具覆盖 | 6 个正例静态/运行期分流、3 个拒绝路径 | 满足 |
| 拒绝路径 | 负长度、无 GC、`ref.i31` 固定退出码与错误码 | 满足 |
| 独立复放 | `script/gc_vector_v2_test.py` 652/652，仅依赖 CLI 与向量数据 | 满足 |
| 摘要绑定 | 模块、报告、插桩、复查、擦除摘要均由 CLI 重算比对 | 满足 |
| 确定性 | probe 与 corpus 重复插桩得到相同报告与相同制品字节 | 满足 |
| 外部差分 | 11 个模块均被 `wasm-tools validate` 接受 | 满足 |
| 契约 | `script/gc_phase_c108_test.py` 57/57 项通过 | 满足 |
| 身份边界 | 解码、成本、布局摘要不变；24 条规则仍 `receipt_ready=false` | 满足 |
| 运行期收据 | 仍未签发收据；向量只证明语义、账本与擦除一致 | 阻塞（后续阶段） |

## 5 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 向量数据 | `docs/vectors/gc/vector-pack-v2.json` | 11 个案例的源、摘要与命令期望 |
| 复放器 | `script/gc_vector_v2_test.py` | 临时目录内物化，逐命令重算并比对；漂移退出 1 |
| 契约 | `script/gc_phase_c108_test.py` | 校验包结构、真实产物集合、确定性、复放计数与外部校验 |
| 冻结 | `script/gc_phase_c108_baseline_test.py` | 包摘要、源码摘要、自描述身份与真实产物摘要复核 |
| 门禁 | `script/check.sh` | 两个 assurance 循环加入 `gc_phase_c108_test` |

## 6 边界与后续阶段

C108 只把已有 `gc-restricted-2` 行为固定成可重放向量。它不覆盖：

- 运行期收据：账本可观察，但规则仍不可签发；
- 静态上界：向量不声明 `bound`，只比较语义与扣费；
- 外部实现采用：向量可被第三方复放，但尚无外部仓库记录；
- 其他运行时：向量复放不调用 v8 或 wasm5，运行期差分仍在 C107 契约中。

下一步：把 v8 账本、擦除等价与站点绑定组合成可签发的运行期收据，再让收据检查独立重建预算、扣费与 Trap 分类。
