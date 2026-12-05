# C0 契约身份（WIT Contract）

本文件对应远期规划 §3.3 的 C0：为规范化 WIT 契约与导出生成稳定标识。实现范围只有身份计算，不包含 Component 二进制解析、Canonical ABI 计量、invocation id 或组件级收据。

## 1 命令

```sh
liwenfuel contract-id contract.json
liwenfuel contract-id contract.json --json
liwenfuel contract-id - < contract.json
```

纯文本输出一行 `contract_sha256=<hex>`；`--json` 输出 `contract-report-v1` 报告。

退出码：0 成功，1 用法错误，2 契约畸形，6 未知格式或规范化版本，7 输入超过资源上限。

## 2 输入

输入是外部 WIT 工具按 `wit-canonical-v1` 输出的 `contract-description-v1` JSON。LIWENFuel 不建设 WIT 解析器，只负责字段校验、排序和摘要。Schema 见 `docs/schema/contract-description.schema.json`。

顶层字段固定为：

| 字段 | 内容 |
| --- | --- |
| `schema_version` | `contract-description-v1` |
| `canonicalization` | `wit-canonical-v1` |
| `package` | `namespace`、`name`、`version` |
| `types` | 传递类型：`name`、`definition` |
| `dependencies` | 依赖契约：`name`、`contract_sha256` |
| `worlds` | 每个 world 的 `name`、`imports`、`exports`；每个 item 有 `name`、`signature` |

所有字符串非空、不含 ASCII 控制字符，单字段不超过 8 KiB。world 名称、类型名称、依赖名称以及同一 world 内的 import/export 名称必须唯一；重复即拒绝。世界数组不能为空。

`signature` 与 `definition` 是外部工具的规范化文本。LIWENFuel 不重新解释 WIT 语法；`canonicalization` 字段标识这套规范化规则，当前只接受 `wit-canonical-v1`。

## 3 规范编码与身份

`ContractDescription::canonical_body` 生成长度前缀文本：

- 首行域分隔 `lf-contract-v1`；
- 每个字段写成 `<tag>:<UTF-8 字节长度>:<值>`；
- `package` 依次编码 namespace、name、version；
- `types`、`dependencies`、`worlds` 按名称的 UTF-8 字节序排序，同一 world 的 imports/exports 也按名称排序；
- 每个数组带元素个数，world 的 imports/exports 各自带个数。

`contract_sha256` 是这份规范编码的 SHA-256。输入 JSON 的键顺序、数组顺序和空白不改变身份；导出签名、类型定义、依赖身份、包版本等语义字段变化会改变身份。

契约身份与 Core 规则身份分层：`contract-id` 不读取成本模型，输出不含 `rule_id` 或 `rule_sha256`，也不修改 `cost-v1` 的身份。

## 4 边界

- 不解析 WIT、Component 二进制或 Canonical ABI；输入必须已经由外部工具规范化。
- 不生成 invocation id，不绑定组件制品、实例连线或 Canonical ABI 版本。
- 不提供组件级收据，也不改变 `inspect`、`bound`、`instrument` 对 Component header 的 `LF-E002` 拒绝。
- 身份不是签名，不证明发布者。

## 5 可重复检查

```sh
moon test --target native -p zhanshishan/liwenfuel/src/contract
python3 -B script/contract_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

MoonBit 单测覆盖：输入顺序/空白不变量、导出签名变化、依赖身份变化、重复导出名、未知字段、未知规范化版本和控制字符。集成脚本另覆盖类型定义变化、包版本变化、畸形 JSON、输入上限和报告 Schema；当前 12 项通过。
