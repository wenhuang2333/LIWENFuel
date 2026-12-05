# 旧收据状态：历史记录与当前准入

本文件描述 `receipt-status`：从插桩模块的 `liwenfuel.cert` 自定义节读取签发时的声明，把**历史记录**与**当前准入**分成两个对象报告。它落实远期规划 §6.3 中“旧收据选择其声明版本的检查器；对不再接受的规则分别显示历史验证结果和当前准入决定”的代码层部分。

当前仓库只有 `cert-v1` 一个收据格式，没有为旧规则保留可执行的旧检查器。因此历史一侧不改写、不重放，固定报告 `recorded-not-reverified`；当前一侧始终用本构建的 `cost-v1` 规则与验证器重新计算。两者不合并成一个“有效/无效”布尔值。

## 1 命令与输入

```sh
liwenfuel receipt-status <metered.wasm|-> [--original in.wasm] [--json] [-o FILE]
```

- 输入必须是可解码的 Wasm 模块，且恰有一个 `liwenfuel.cert` 自定义节。
- 证书按 `cert-v1` 严格解析：字段封闭、键序与规范编码一致、摘要长度为 64 位十六进制。解析失败、证书缺失或重复证书节都退出 2。
- `--original` 可选。提供时执行完整擦除等价与原件摘要绑定；不提供时只做结构验证，当前准入不会升为 `admitted`。
- `-o FILE` 原子写入 JSON 报告；同时加 `--json` 时标准输出仍打印同一份 JSON。人类摘要只打印 `historical`、`current` 和判定，不打印完整字段。

## 2 报告 `receipt-status-v1`

| 字段 | 含义 |
| --- | --- |
| `artifact_sha256` | 本次读取的插桩模块字节摘要；证书本身不绑定插桩模块字节，此字段把报告钉在本次制品上 |
| `declared` | 证书 24 个字段中的 23 个原样回显，含 `tool`、`cost_model_id`、`support_profile`、`abi_version`、规则子摘要、策略、初始燃料、记录的操作码覆盖与计量点计数、`orig_sha256`、`erased_sha256`；固定的 `spec` 由顶层 `spec` 回显 |
| `current` | 本构建的 `@cost.ruleset(cost-v1)`：成本模型、Profile、ABI、`rule_id` 与规则集摘要 |
| `declared_cost_model_supported` | `@cost.verifier_supports(declared.cost_model_id)`；只有 `cost-v1` 为真 |
| `declared_rule_is_current` | 声明身份与当前规则集逐字段一致，且声明的成本模型受支持 |
| `mismatches` | 逐字段差异，字段名限定为 `cost_model_id`、`rule_id`、`rule_sha256`、`dynamic_cost_sha256`、`policy_sha256`、`support_profile_sha256`、`abi_sha256`、`ruleset_sha256`、`support_profile`、`abi_version` |
| `historical` | 固定 `{ "checker": "cert-v1", "result": "recorded-not-reverified" }` |
| `current_admission` | 当前验证器与当前规则的判定：`decision`、`original_checked`、`verification_level`、`check_ok`、`reasons`、`violations` |

`docs/schema/receipt-status.schema.json` 封闭字段集，并约束判定与证据的一致性：`admitted` 必须 `declared_rule_is_current=true`、`original_checked=true`、`check_ok=true`；`historical-only` 必须 `declared_rule_is_current=false`；`structural-only` 必须规则为当前、未提供原模块且结构检查通过；`rejected` 必须规则为当前且至少一条违规。

## 3 当前准入判定

| decision | 条件 | 退出码 |
| --- | --- | --- |
| `admitted` | 声明身份是当前规则，提供了 `--original`，完整验证通过 | 0 |
| `structural-only` | 声明身份是当前规则，未提供 `--original`，结构验证通过 | 3 |
| `rejected` | 声明身份是当前规则，但当前验证器报告违规 | 3 |
| `historical-only` | 声明身份不再是当前规则，或声明的成本模型不受本验证器支持 | 3 |

`structural-only` 检查了 ABI、覆盖率、计量点、证书字段绑定与 `declared.erased_sha256` 是否等于当前模块的擦除摘要，但没有把擦除结果与原件逐指令比较，也没有核对 `declared.orig_sha256` 与原件字节。它不是完整准入，CI 不应把它当作通过。

`historical-only` 仍会运行当前验证器，`current_admission.violations` 会显示它为何拒绝旧证书；`historical` 保持证书签发时的记录。这样一次运行同时回答两个问题：“当时记录了什么”和“现在是否接受”。

## 4 旧规则证书的行为

`cert-v1` 是严格格式；同一个 `cert-v1` 载荷里可以出现旧规则的摘要值。`receipt-status` 不会因为摘要与当前规则不同而拒绝解析，而是：

1. 在 `declared` 中回显旧规则摘要；
2. 在 `mismatches` 中列出差异；
3. 在 `historical` 中标记 `recorded-not-reverified`；
4. 在 `current_admission` 中给出 `historical-only`，并保留当前验证器的 `VF-401` 违规。

如果 `cost_model_id` 是未知或未支持的版本（例如 `cost-v9`），命令不会按当前规则解释剩余字段；`declared_cost_model_supported=false`，原因明确写出该 ID 与 `@cost.support_status` 的返回值，当前验证器也会给出“unsupported by this verifier”。

模块内的证书不提供数字签名（ADR-007），因此“历史记录”只表示模块内确实带有这份声明，不表示签发者身份。

## 5 与 `verify` 的分工

`verify` 是当前准入的权威计算：它重算成本表、Profile、ABI、策略、模块摘要、计量点与超额上界，任何不一致即 `VF-401`。`receipt-status` 复用同一个验证器，不实现第二套准入规则；它的新增工作只是把证书声明、当前身份和验证结果组织成两个时间维度的报告。

旧规则真正需要“选择其声明版本的检查器”时，仓库还缺少第二个可执行的检查器版本。当前实现把该缺口如实暴露为 `recorded-not-reverified`，而不是把当前检查器的拒绝伪装成历史结论。

## 6 可重复检查

在仓库根执行：

```sh
moon build cmd/liwenfuel --target native
python3 script/receipt_status_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

当前实测：

- `script/receipt_status_test.py` 87/87。覆盖结构判定、原件绑定准入、错误原件导致的 `rejected`、`-o` 与标准输出一致、确定性、旧规则摘要改写后的 `historical-only`、未知成本模型的明确拒绝、无证书、畸形证书、重复证书节、截断模块、缺失原模块、用法错误与五份报告 Schema 校验。
- `script/schema_check.py` 66 个用例通过、0 个未执行、2 个严格结尾负例被拒绝；Schema 共 63 份，其中 `receipt-status.schema.json` 支撑 `receipt-status --json`。
- 在 `examples/add.wasm` 上：结构判定为 `structural-only`（退出 3），加 `--original` 后为 `admitted`（退出 0）；两次报告的 `artifact_sha256=b6c1149b…f2f25b`，`declared` 与 `current` 均为 `cost-v1 rule_id=29c4f2e4f979920a`，规则集摘要 `4176a305…206792`。

Gate 4e 的两个脚本循环都运行 `receipt_status_test.py`，结果写入 `docs/evidence/receipt_status_test.txt`，失败即阻断。

## 7 边界

- 只支持 Core `cost-v1` 的 `cert-v1`；GC 与 Component 的收据由各自命令与报告处理，不进入本报告。
- 历史一侧没有重放：报告不声称旧规则当时“验证通过”，只声称模块内记录了这些值。
- 当前准入只覆盖本构建的 `cost-v1`；声明为 `cost-v2` 或未知版本的收据按不支持处理，不按当前口径重解释。
- 不验证签名、发布者身份、Runtime Adapter 兼容性或供应链来源。
- 不是历史矩阵：没有为多个 CLI 版本、规则版本或时间点保存可执行检查器与语料；这些属于 §6.3 尚未完成的发布治理部分。
