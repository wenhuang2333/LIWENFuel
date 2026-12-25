# 语料历史比较：`corpus-history`

本文件描述 `script/corpus_history.py`、其 Schema 与当次真实记录。它落实远期规划 §5“持续跟踪 MoonBit 工具链、目标后端、Runtime、LIWENFuel 规则和适配器版本，保留历史矩阵”和“对兼容性变化区分上游合法演进、LIWENFuel 尚未支持、验证回归和运行时差异”。`docs/MWCBS.md` 生成单次语料矩阵；本工具比较两次 `mwcb-report-v1` 报告，把逐案例变化归档。

## 1 文件

| 文件 | 职责 |
| --- | --- |
| `script/corpus_history.py` | `compare`：按 `id` 匹配两份 `mwcb-report-v1`，逐字段记录变化并分类 |
| `docs/schema/corpus-history.schema.json` | 记录字段、六类变化、环境差异、快照身份与汇总计数 |
| `script/corpus_history_test.py` | 契约测试；夹具覆盖六类变化、环境差异、缺失环境、增删案例、畸形输入、确定性与只读行为 |
| `docs/evidence/history/corpus-0.2.0.json` | 公开 `0.2.0` 构建的上一份语料报告，作为当次比较的基线；插桩输出的临时工作目录已归一为 `<work>` |
| `docs/evidence/corpus-history.json` | 当次真实比较记录 |
| `docs/evidence/corpus-history.txt` | 当次命令与汇总的可读摘要 |

## 2 命令

```sh
python3 -B script/corpus_history.py \
  --previous docs/evidence/history/corpus-0.2.0.json \
  --current docs/evidence/corpus.json \
  --out docs/evidence/corpus-history.json

python3 -B script/corpus_history_test.py
```

`--root` 默认为当前目录，只影响记录中的路径归一化；`--out` 省略时 JSON 写到标准输出，摘要写到标准错误。退出码 0 表示两份报告没有差异，1 表示存在案例变化、案例增删或环境差异，2 表示输入畸形或输出不可写。`--previous` 与 `--current` 只读，输出原子写入。

## 3 匹配与分类

比较按 `id` 建立案例集合，先记录新增与删除，再对同名案例比较以下字段：

- 身份与上游：`source_path`、`source_sha256`、`original_sha256`、`bytes`、`feature_profile`；
- 结论：`disposition`、`error_code`、`error`；
- 运行语义：两侧都存在的运行时观测中的 `metered.ok`、`result`、`trapped`、`status`、`fuelUsed`、`class`。

每个字段变化归入一类：

| 类别 | 触发条件 |
| --- | --- |
| `upstream-evolution` | 源码摘要、原始制品摘要、字节数或 Feature Profile 变化 |
| `unsupported` | 任一方的 `disposition` 为 `declared-unsupported`，包括进入和离开固定拒绝集合 |
| `verification-regression` | 任一方的 `disposition` 为 `regression` |
| `runtime-difference` | 双方都执行过同一运行时，计量观测的返回值、Trap、状态或燃料不同 |
| `diagnostic-change` | 结论未变、`error_code` 未变，仅拒绝文本或字节偏移变化 |
| `case-identity` | 同一 `id` 的 `source_path` 变化 |

一个案例可以同时命中多个类别；`summary.by_category` 按案例计数，而不是按字段计数。

案例之外，记录还比较一组环境字段，并写入 `environment.differences`：
`platform`、`machine`、`python`、`cli.version`、`cli.sha256`、`cli.cost_model`、
`cli.rule_id`、`cli.rule_sha256`、`tools.moon`、`tools.wat2wasm`、
`tools.wasm-tools`、`tools.node`、`tools.v8`、`tools.wasm5`。这些差异不计入六类，
也不改变案例的 `unchanged`/`changed` 计数；缺少 `environment` 的报告按空对象处理，
对应值记为 `null`。导出列表、预算初值和未执行/不可比维度仍不参与比较。
报告中的 `<external>/name` 表示输入位于 `--root` 之外，不写入本机绝对路径。

## 4 当次结果

上一份报告由公开 `0.2.0` 源码构建的 CLI 生成，当前报告由 `0.5.1` 源码和锁定的 `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9` 构建的 CLI 生成。在仓库根执行上述命令，本机实测：

```
corpus-history: 38 case(s), 33 unchanged, 5 changed, 0 added, 0 removed; environment changes: 4; categories: upstream-evolution=1, unsupported=1, diagnostic-change=3
```

- 38 条案例全部按 `id` 配对，没有新增或删除。
- `moonbit:example:add3`：同一份 MoonBit 源码在新的 `moonc` 下产出不同的 `lib.wasm`，`original_sha256` 由 `4604bc63…` → `1e623b7c…`（`rc2`）→ `c5011e09…`（`rc3`），归为 `upstream-evolution`；`add3(1,2,3)=6` 与 `instrument + verify` 结论不变。
- `wasm5:smith:coverage_reference`：`ok` 变为 `declared-unsupported`，新增 `LF-E002 GC (any heap type) (at byte 0x25)`，归为 `unsupported`。0.2.0 接受该模块，候选版按 GC Profile fail-closed 拒绝；这一项使原始基线由 26 ok + 2 固定拒绝变为 25 ok + 3 固定拒绝。
- `wasm5:smith:coverage_import_export`、`wasm5:smith:coverage_valtypes` 与 `wasm5:spec:type-rec:first-module` 的结论与错误码不变，仅固定诊断的偏移或文本精确化（`0x24`→`0x37`、`0x1`→`0xb`、`value type 0x64`→`GC (ref type)`、`0x3`→`0xd`），归为 `diagnostic-change`。
- 环境段记录 4 项差异：`cli.version` 从 `0.2.0` 变为 `0.4.0`；`cli.sha256` 从 `9237dc27…` 变为 `715929a5…`；`tools.moon` 从 `0.1.20261126` 变为 `0.1.20261207`（`moonc` rc2）；`tools.wasm5` 从 `not configured` 变为 `_build/wasm5/wasm5` 的 `SHA-256 0a886042…`，该引擎随新工具链重建。四项都不进入案例类别。
- 其余 33 条案例在参与比较的字段上完全一致；7 个有 V8 计量观测的向量在 `result`、`fuelUsed`、Trap 与状态上也一致。
- 上一份报告的插桩 `stdout` 含本机临时目录；检入前已把该目录统一替换为 `<work>`，参与比较的字段不受影响，记录绑定的是归一后的文件摘要。
- `script/corpus_history_test.py` 本机 54/54 通过：覆盖一致、六类变化、环境差异、缺失环境、增删、重复 `id`、未知 disposition、畸形 JSON、错误 schema、确定性、只读输入、路径归一化与已检入记录重建。

## 5 边界

- 只比较两份报告的共同字段，不重跑语料、不读取模块、不重算燃料或证明；报告本身由 `script/corpus_report.py` 生成。
- `performance` 的 p50/p95 样本不参与比较：采样受机器负载影响，历史趋势仍需单独的性能基线。数字只有在同一环境、同一采样参数下才可比。
- 引擎版本与 wasm5 可用性进入 `environment.differences`，仍不进入六类；维度 `not_executed`/`not_applicable` 的转换留在原始报告中供复核。
- 分类用于解释差异，不自动接受差异：`unsupported` 只表示声明边界变化，`diagnostic-change` 只说明同一错误码的精确化，二者都不表示新特性受支持。
- 记录不签名、不验证发布者身份；报告摘要绑定的是当次文件内容，不是发布身份。
