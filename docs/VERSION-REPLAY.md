# 旧版与候选版回放：`version-replay`

本文件描述 `script/version_replay.py`、`docs/vectors/version/vector-pack-v1.json` 与 `docs/vectors/version/baseline-0.2.0.json`。它落实远期规划 §6.3“MWCBS 用同一条向量回放旧版与候选版”的代码层部分：同一组可移植 MWCBS 向量先在旧版 CLI 上记录，再由候选版回放；分歧保留双方原始输出，并按输入域、规则、观测能力或规范歧义分类。

## 1 文件

| 文件 | 职责 |
| --- | --- |
| `docs/vectors/version/vector-pack-v1.json` | 7 个可移植向量：`add`、`fill-n0`、`fill-n8`、`fill-n9`、`fill-n1024`、`loop-budget-20`、`unreachable`；每个绑定模块 SHA-256、字节数、导出、实参与燃料预算 |
| `docs/vectors/version/baseline-0.2.0.json` | 用公开 `0.2.0` 源码构建的 CLI 记录的基线；包含工具身份、规则身份、逐项退出码与原始输出 |
| `script/version_replay.py` | `record` 记录基线；`compare` 回放候选版并分类分歧 |
| `docs/schema/version-vector-pack.schema.json` | 向量包字段、摘要、路径与预算约束 |
| `docs/schema/version-replay-record.schema.json` | 基线记录字段 |
| `docs/schema/version-replay-comparison.schema.json` | 比较报告字段、结果与四类分歧 |
| `script/version_replay_test.py` | 契约测试；真实基线结构与候选版回放 |

## 2 命令

```sh
# 记录基线：任意 CLI 版本
python3 script/version_replay.py record \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --pack docs/vectors/version/vector-pack-v1.json \
  --out /tmp/baseline.json

# 回放候选版：退出 0 全部一致，1 存在分歧，2 输入或 CLI 畸形
python3 script/version_replay.py compare \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --pack docs/vectors/version/vector-pack-v1.json \
  --baseline docs/vectors/version/baseline-0.2.0.json \
  --out /tmp/comparison.json
```

`--root` 默认为当前目录，向量包里的模块路径相对于它解析；`--engine` 默认为 `v8`。`--out` 省略时 JSON 写到标准输出，摘要写到标准错误。

## 3 观测与比较

每个向量执行三步：

1. `instrument`：记录退出码、插桩件 SHA-256 与字节数；
2. `verify --original --json`：记录退出码与解析后的报告；
3. `run --invoke --fuel --engine v8 --json`（有实参时逐个 `--arg`）：记录退出码与解析后的报告。

比较只使用固定的语义投影，避免引擎补丁版本引起的噪声：

- verify：`schema_version`、`ok`、`verification_level`、`erased_sha256`、`violations`、`stats`；
- run：`schema_version`、`engine`、`adapter_capability`、`instance_lifecycle`、`budget_set`、`fuel_before`、`fuel_after`、`fuel_used`、`status`、`class`、`trapped`、`result`；
- 工具级：`spec` 的 `cost_model`、`rule_id`、`rule_sha256`。

插桩件摘要不同不单独构成语义分歧：版本间指令布局可以合法变化，但会保存在两侧观测中供复核。插桩接受/拒绝不同时，后续缺失的 verify/run 视为同一原因，不重复列为独立分歧。两个版本的工具身份（版本字符串与二进制 SHA-256）分别记录，不要求相等。

`<root>` 与 `<work>` 会在保存原始输出时替换探针使用的临时根目录和工作目录，避免把本机绝对路径写入基线，并使重复记录逐字节一致；退出码、解析报告和摘要都不经过替换。

## 4 分歧分类

| 类别 | 触发条件 |
| --- | --- |
| `input-domain` | 一侧拒绝模块（含 `LF-E002`、`unsupported`、`cannot read`、`malformed`），另一侧接受 |
| `rule` | 两侧 `spec` 的 `cost_model`、`rule_id` 或 `rule_sha256` 不同 |
| `observation-capability` | 命令、选项或 JSON 报告缺失，或一侧超时/无法观察；包括 `unknown option`、`unknown command`、`not configured` |
| `specification-ambiguity` | 两侧都执行且没有上述原因，但投影字段不同；等待结论，不自动更新向量 |

比较报告对每个向量给出 `result=agree|diverge`，列出逐字段分歧；每个分歧带 `case`、`command`、`field`、双方值与类别。工具级身份分歧的 `case` 为 `null`。报告保留基线与候选两侧的完整观测对象（含原始 `stdout`/`stderr`），因此复核分歧不需要再次运行旧版。

## 5 当前结果

基线由公开 `0.2.0` 源码包构建：

```
unzip ~/.moon/registry/cache/zhanshishan/liwenfuel/0.2.0.zip -d <dir>
cd <dir> && moon build --target native cmd/liwenfuel
```

在仓库根执行：

```sh
python3 -B script/version_replay_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 -B script/version_replay.py compare \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --pack docs/vectors/version/vector-pack-v1.json \
  --baseline docs/vectors/version/baseline-0.2.0.json
```

当前实测：

```
version-replay: 7 case(s), 7 agree, 0 diverge; identity agree
```

- `version-replay: 59/59 checks passed`：覆盖记录、一致回放、语义分歧、规则身份分歧、缺少运行能力、输入拒绝、包/模块摘要漂移、路径逃逸、缺失模块、畸形与重复键、未知 schema、确定性与只读行为，并在 `node` 可用时用真实候选版回放 0.2.0 基线。
- 0.2.0 与候选版在 7 个向量上的 verify 投影全部相同；`add`、`fill` 的 `result` 与 `fuel_used` 相同，`loop-budget-20` 都为 `fuel_exhausted`（退出 20），`unreachable` 都为 `guest_trap`（退出 21）。
- 两侧 `rule_id` 都是 `29c4f2e4f979920a`，`rule_sha256` 都是 `29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055`；成本模型都是 `cost-v1`。
- 基线记录与重复记录的字节相同；比较不会改写基线。Gate 4e 的两个脚本循环都运行 `version_replay_test.py`，结果写入 `docs/evidence/version_replay_test.txt`。

## 6 边界

- 向量包是 7 个可移植 MWCBS/LIA 向量，不是完整 38 条语料；wasm5 资产、真实运行时矩阵和性能维度仍由 `script/corpus_report.py` 处理。
- 运行时比较只覆盖 `v8` 同实例适配器；wasm5 进程级适配器不支持调用前预算，不能形成同一套 `run` 观测。
- 基线是一次历史记录，不是签名；工具身份来自本地构建，二进制 SHA-256 随构建环境变化。比较不验证发布者身份，也不重算成本表或证明。
- 不自动接受分歧：出现 `specification-ambiguity` 时保留双方输出，由维护者判断是修复候选版还是更新向量或基线；`compare` 不会改写任一输入。
- 本文件比较同一工具的两个版本；同一向量上不同工具（LIWENFuel、wasm-tools、WABT）的准入分歧由 `docs/TOOL-DIVERGENCE.md` 记录。
