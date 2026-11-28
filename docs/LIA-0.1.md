# LIA 0.1：Wasm 计量互操作描述

状态：设计与小规模验证，不是标准，也不代表任何第三方已经采纳。
本文件只定义“如何把不同工具的 Manifest 与验证结果放到同一张表里”，
不要求不同工具采用同一套 Fuel 数值。

## 1. 统一 Manifest

| 字段 | 含义 | 缺失时 |
| --- | --- | --- |
| `lia_version` | 本描述格式版本，当前 `0.1` | 必填 |
| `module.sha256` / `module.bytes` | 被描述模块的字节身份 | 必填 |
| `sources[].tool` | 工具名与版本 | 必填 |
| `sources[].identity.spec` | 该工具自己的规格名；不强行改成 LFS-1 | `null` |
| `sources[].identity.cost_model` | 成本模型 ID | `null` |
| `sources[].identity.rule_id` / `rule_sha256` | 规则身份；由各工具按自身规则计算 | `null` |
| `sources[].verification.tool` / `ok` / `level` | 独立验证结果 | `ok=false` 表示未验证或验证失败 |
| `sources[].coverage` | 覆盖范围（操作码数、计量点、指令数等） | 空对象 |
| `sources[].bound.type` / `value` | 该工具给出的上界；没有就写 `not-provided` | `null` |
| `comparisons[]` | 逐维度结论，见 §3 | 必填 |

字段名统一，语义不统一：`bound.value` 来自不同 `cost_model` 时不可直接比较。

## 2. 已映射的来源

### LIWENFuel（cost-v1）

来自 `liwenfuel spec`、`instrument --json`、`verify --json`、`bound --json`。
`identity.rule_id` 与 `rule_sha256` 是成本表的重算摘要，不是标签。

### wasm-tools 参考计数器（ric-v0）

`examples/lia/lia_adapter.py` 用 `wasm-tools dump` 统计函数体指令条数，
每条指令成本固定为 1。它只用于演示“另一个工具、另一种成本模型如何进入
统一描述”，不是产品，也不主张计量语义与 cost-v1 一致。
`rule_sha256` 是 `ric-v0: 1 per instruction` 的 SHA-256。

## 3. 兼容性结论的四个层次

| 结论 | 含义 |
| --- | --- |
| `parseable` | 双方输出都能解析成统一字段，仅此而已 |
| `rule-identical` | 成本模型与规则摘要一致（同一 `rule_sha256`） |
| `semantically-identical` | 对同一模块的执行语义判定一致（返回、trap、耗尽） |
| `comparable` | 在上述前提下，Fuel 数值可以直接比较 |

`examples/add.wasm` 的实际结果：

| 维度 | 结论 |
| --- | --- |
| format | `parseable` |
| module_identity | `identical`（SHA-256 相同） |
| rule_identity | `different`（cost-v1 vs ric-v0） |
| semantics | `not-assessed`（参考计数器不执行模块） |
| fuel_values | `not-comparable`（成本模型不同） |

LIWENFuel 给出 `Bounded(3)`；参考计数器统计 4 条指令。两者不是“3 vs 4 谁更准”，
而是两个不同成本模型下的两种量。

## 4. 公开测试向量

| 向量 | 来源 | 用途 |
| --- | --- | --- |
| `examples/add.wasm` | 仓库自带 39 字节模块 | 静态上界与指令覆盖的最小对照 |
| `demo/gen_vectors.py` 生成的 `fill.wasm` | 动态 `memory.fill` | 条件上界与动态成本 |
| `tests/lab_vectors/*.metered.wasm` | 引擎执行向量 | 语义与燃料账本（wasm5 与 V8 均已配置） |

## 5. 复现

```sh
python3 examples/lia/lia_adapter.py \
  --module examples/add.wasm \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --wasm-tools temp/tools/cargo-bin/bin/wasm-tools \
  --out docs/evidence/lia-example.json
```

`script/check.sh` 的 5d 步会在安装了 wasm-tools 的环境里生成同一份证据；
缺失时记为 `not executed`。

## 6. 边界

- 不定义新的 Fuel 单位，不把 cost-v1 数值写成通用成本。
- 不声称任何第三方工具已经采用本描述；邀请外部作者评审测试向量是下一步，不是既成事实。
- 参考计数器不做验证，不产生执行结果；`semantics` 一律 `not-assessed`。
