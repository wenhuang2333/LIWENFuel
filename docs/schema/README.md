# CLI JSON 契约

`liwenfuel` 的机器可读输出以本目录的 JSON Schema（Draft 2020-12）为准。
第三方接入只应依赖这里定义的字段，不应解析人类可读的终端文本。

| Schema | 命令 | 说明 |
| --- | --- | --- |
| `instrument-report.schema.json` | `instrument --json` | 插桩结果、规则身份、分段计划 |
| `verify-report.schema.json` | `verify --json` | V1–V4 判定、违规列表、擦除后摘要 |
| `bound-report.schema.json` | `bound --json` | `Bounded` / `Unbounded` / 条件上界三种互斥形态 |
| `inspect-report.schema.json` | `inspect --json` | 模块结构与计量计划，不写产物 |
| `cost-table.schema.json` | `cost-table --json` | 逐操作码静态成本与分段成本 |
| `spec.schema.json` | `spec` | 规则规格（动态公式、检查策略、支持范围） |
| `capabilities.schema.json` | `capabilities` | 适配器能力位、成本模型状态、分级矩阵 |
| `run-report.schema.json` | `run --json` | V8 同实例与 wasm5 进程级两种互斥报告形态 |
| `conform-report.schema.json` | `conform --json` | 逐向量一致性结果 |
| `conformance-report.schema.json` | `conformance --json` | 跨运行时对照，含观测阶段 |
| `conformance-levels.schema.json` | `conformance-levels --json` | C0–C4 分级判定 |

## 版本

所有报告携带 `schema_version`，当前为 `report-v1`。规则身份另由
`rule_id` / `rule_sha256` 重算校验；两者是不同层次：

- `schema_version`：字段集合与类型。新增可选字段不改变版本；删除、改义、改类型才升版本。
- `spec` / `cost_model` / `rule_id`：计量语义与成本表身份。`cost-v1` 冻结后数值不变。

报告对象关闭 `additionalProperties`；解析方应拒绝未知字段，而不是静默接受。
`spec` 与 `capabilities` 显式允许扩展字段。`run-report` 通过 `oneOf` 区分
V8 的 `same_instance` 报告与 wasm5 的 `process_per_call` 报告；后者没有同实例
Fuel/status 读数，相关字段必须为 `null`，原始进程输出放在 `stdout`。

## 校验

```sh
moon build --target native cmd/liwenfuel
python3 script/schema_check.py
```

脚本先对每个 schema 做 Draft 2020-12 元校验，再对真实命令输出逐项校验。
标识符、SHA-256 与违规码模式使用严格结尾；门禁拒绝回退到 `$`，并验证
`erased_sha256` 和 VF 原因码的尾随换行负例。
缺少 `node` / `wasm5` 的用例记为 `not executed`，不计为通过。
`script/check.sh` 的 4d 步会在门禁里运行同一份检查，并把结果写入
`docs/evidence/schema-check.txt`。
