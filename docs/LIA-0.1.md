# LIA 0.1：Wasm 计量互操作描述

状态：设计与小规模验证，不是标准，也不代表任何第三方已经采纳。
本文件定义如何把不同工具的 Manifest、成本模型和验证结果放到同一张表里，
不要求不同工具采用同一套 Fuel 数值。

## 1. Manifest 与 Schema

机器可读契约见 [`docs/schema/lia-manifest.schema.json`](schema/lia-manifest.schema.json)，
Schema 版本为 `lia-manifest-v1`。顶层、来源、命令记录、执行观测和比较结论均禁止额外字段；
缺失观测使用 `null` 或 `unavailable`，不回填为成功值。

`examples/lia/lia_adapter.py --out FILE` 输出符合该 Schema 的 Manifest。每个实际执行的
外部命令在 `commands[]` 中记录 `name`、`argv`、`status`、`exit_code`、`stderr`、
原始 `stdout`、stdout SHA-256，以及未修改的解析后 CLI `report`。默认 `argv` 保留真实路径；
公开向量生成器使用 `--stable-argv`，把工具和私有快照记为稳定逻辑名，避免本机绝对路径进入
版本化资产。公开向量生成还移除 `LIWENFUEL_WASM5`，避免可选引擎发现随 Gate 环境变化；
直接运行适配器保留调用者环境。使用 `--export DIR` 还会把原始 stdout/stderr 和插桩模块写到该目录。命令超时、
进程启动失败、缺字段、JSON 畸形或身份不一致均 fail-closed。

### Cost Model Metadata

每个来源都有严格的 `cost_model_metadata`，Schema 中的独立定义为
`$defs.costModelMetadata`（anchor `costModelMetadata`）：

| 字段 | 含义 |
| --- | --- |
| `model_id` | 成本模型 ID，例如 `cost-v1`、`ric-v0` |
| `spec_identity` | 来源自己的规格身份，不强行改写为 LFS-1 |
| `rule_id` / `rule_sha256` | 规则 ID 与完整规则摘要 |
| `unit` | 数值单位；LIWENFuel 为 `fuel`，RIC 为 `instructions` |
| `scope` | 计量范围；LIWENFuel 保留 `host_work=excluded` |
| `version` | 来源报告的 `schema_version`；成本模型版本由 `model_id` 表达 |
| `status` | 来自 capabilities 的模型状态；RIC 为 `reference` |

### Adapter 退出码

| 退出码 | 含义 |
| ---: | --- |
| 0 | 所需报告完整，未出现拒绝、Unbounded、trap 或耗尽 |
| 2 | 输入不支持或静态上界为 `Unbounded` |
| 3 | `verify` 给出有效拒绝报告 |
| 20 | 实际执行燃料耗尽 |
| 21 / 22 | 实际执行业务 trap / 未分类 trap |
| 70 | 内部工具故障、JSON/报告畸形、身份不一致或执行语义不一致 |

预期的非零结果仍写出 Schema 合规 Manifest。循环案例同时出现 `Unbounded` 与燃料耗尽时，
保留执行事实并返回 20；trap 案例返回两端较严重的 22。

## 2. 已映射的来源

### LIWENFuel（cost-v1）

Adapter 原样调用 `spec`、`bound --json`、`capabilities`、`instrument --json` 和
`verify --json`。`--bound-export` 选择 bound 的导出；`--param idx:lo:hi` 启用条件上界。
提供 `--invoke` 时，Adapter 还在 V8 上执行原始模块和插桩模块；`--fuel` 只设置插桩
模块的调用前预算。`--no-original-run` 用于不执行无界原始模块的情况。

规则身份、模块 SHA、计量点、动态点、上界、验证级别和执行读数都来自实际命令输出。
Adapter 交叉检查 spec/capabilities/instrument 身份、instrument 输入摘要、输出大小、
verify 统计和条件上界绑定。

### wasm-tools 参考计数器（ric-v0）

Adapter 调用 `wasm-tools validate` 和 `wasm-tools dump`，统计函数体静态指令条数，
每条指令成本固定为 1。规则摘要为
`SHA-256("ric-v0: 1 per instruction") = 31f333970264056859aeb7c1b4da6711bc07f4a1b15edde7599648904217383d`。
RIC 不执行模块，只提供静态覆盖和二进制验证，不是产品，也不主张与 cost-v1 的计量语义一致。

## 3. 兼容性结论

| 维度 | 判定依据 |
| --- | --- |
| `format` | 所需 CLI JSON 报告均可解析，且 wasm-tools validate/dump 成功 |
| `module_identity` | 比较两端实际字节的 SHA-256；快照被改写时记 `not-assessed` |
| `rule_identity` | 比较 model id、spec identity、rule id 和 rule SHA-256 |
| `semantics` | 只有两端都实际执行时才比较返回、trap 和耗尽；RIC 不执行，故为 `not-assessed` |
| `fuel_values` | 不同 model id 或单位永远 `not-comparable`；同模型同规则且两端都有实测值才可能 `comparable` |

`execution.instrumentation_semantics` 是另一项观测：只比较同一向量的原始模块与插桩模块。
它不会把 RIC 的静态计数描述成执行语义。本批 7 个案例中，6 个两端执行案例均为
`semantically-identical`；循环案例只执行插桩模块，保持 `not-assessed`。

## 4. 公开测试向量与实测结果

完整机器可读结果见 [`examples/lia/public-vectors.json`](../examples/lia/public-vectors.json)，
Markdown 汇总见 [`examples/lia/public-vectors.md`](../examples/lia/public-vectors.md)。
实测分母为 **4 个向量族、7 个案例、7 份通过 Schema 的 Manifest**。

| 向量 | 来源 | 字节 | SHA-256 |
| --- | --- | ---: | --- |
| `add` | `examples/add.wasm` | 39 | `f647d8f693ebda29eedfdcb54da1451651a6c79d207866937cd4bb4aa61b8d18` |
| `memory.fill` | `demo/gen_vectors.py::fill` | 51 | `9eaee64f03152d3cd3c19c5ef742ba63e6794d4ce6c35c5bfc5920a6c5641984` |
| `loop` | `demo/gen_vectors.py::loop` | 41 | `2e45e8f775cfe3fd8bffb43879f8b61843df68edac8b9e38db191fcf0d448262` |
| `trap` | `examples/lia/build_report.py::trap_module` | 37 | `3d02ed928cb526a2d05bc5675f29c349a3344be8e59c58d64203e009d0818900` |

生成模块保存在 `examples/lia/vectors/`。所有读数来自本轮的 `run --json`，不是按公式填入的常量。

| 案例 | 计量覆盖 | 动态成本/上界 | 循环边界 | 异常路径 | 验证 |
| --- | --- | --- | --- | --- | --- |
| `add` | LF 209 opcodes、1 点；RIC 4 条 | `Bounded(3)`，实测 3 | 不适用 | 两端 completed | LF original-bound；RIC validate |
| `fill n=0` | LF 209 opcodes、1 点、bulk8=1；RIC 6 条 | `(14 + ceil_div(n0, 8))`，实测 14 | 不适用 | 两端 completed | 同上 |
| `fill n=8` | 同上 | 实测 15 | 不适用 | 两端 completed | 同上 |
| `fill n=9` | 同上 | 实测 16 | 不适用 | 两端 completed | 同上 |
| `fill n=1024` | 同上 | 实测 142 | 不适用 | 两端 completed | 同上 |
| `loop` | LF 209 opcodes、2 点；RIC 5 条 | `Unbounded(Loop)`；预算 20，实测 22、余额 -2 | 静态无界，运行耗尽 | 原始未执行；插桩 fuel_exhausted | 同上 |
| `trap` | LF 209 opcodes、1 点；RIC 3 条 | `Bounded(1)`，实测 1 | 不适用 | 原始 unclassified_trap；插桩 guest_trap | 同上 |

7 个案例的比较结论均为 `format=parseable`、`module_identity=identical`、
`rule_identity=different`、`semantics=not-assessed`、`fuel_values=not-comparable`。
这不是通过率：它只说明两种描述可解析、同一模块的身份可对齐，而规则和数值不可混比。

### 每向量限制

- `add` 只覆盖直线代码和最小静态上界，不覆盖动态指令、循环或 trap。
- `memory.fill` 只覆盖单内存、非负 `n in [0,1024]` 的 bulk8 路径；0、8、9 用于检查取整边界，
  不覆盖 memory.grow、bulk1、越界或 trap。
- `loop` 只证明静态 `Unbounded(Loop)` 和插桩后的耗尽路径；无界原始模块不执行，
  预算 20 与用量 22 的差异保留分段预扣事实。
- `trap` 使用核心 Wasm `unreachable`，不是 exception handling 向量；spec 仍把后者列为不支持。
- 本轮执行只使用 V8 同实例适配器，不据此宣称 wasm5 的后置账本或 trap 分类能力。

## 5. 复现与测试分母

在仓库根目录运行：

```sh
python3 examples/lia/build_report.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --wasm-tools temp/tools/cargo-bin/bin/wasm-tools

python3 script/lia_test.py
```

单向量适配器示例：

```sh
python3 examples/lia/lia_adapter.py \
  --module examples/add.wasm \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --wasm-tools temp/tools/cargo-bin/bin/wasm-tools \
  --out /tmp/lia-add.json \
  --export /tmp/lia-add-raw \
  --bound-export run --invoke run --fuel 100
```

`script/lia_test.py` 本轮实测 **18/18 通过，0 跳过，18 个发现用例**。覆盖成功、命令失败、
JSON 畸形、缺字段、Unbounded、不支持、verify reject、不同模型不可比、快照/身份不一致、
执行语义差异、等价 trap、燃料耗尽、RIC 验证失败、Schema 严格字段和真实 add.wasm smoke。
分母由 unittest 实际运行结果计算并打印；跳过用例不计入通过数。

## 6. 边界

- 不定义新的 Fuel 单位，不把 cost-v1 数值写成通用成本。
- 不声称任何第三方工具已经采用本描述；邀请外部作者评审测试向量尚未完成，不是既成事实。
- 参考计数器不做执行，不产生动态 Fuel；跨工具 semantics 保持 `not-assessed`。
- 本文件与报告由 `script/check.sh` 调用真实 CLI、wasm-tools 和 Node 重新生成；回归结果写入 `docs/evidence/lia-test.txt`，公开向量写入 `examples/lia/public-vectors.json` 与 `.md`。
