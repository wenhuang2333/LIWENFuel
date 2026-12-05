# 跨工具分歧记录：`tool-divergence`

本文件描述 `script/tool_divergence.py`、`script/tool_divergence_test.py`、其 Schema 与当次记录。它落实远期规划 §6.3“不同工具对同一向量出现分歧时保留原始输出，将原因归为输入域、规则、观测能力或规范歧义，待结论形成再更新向量版本”。`docs/VERSION-REPLAY.md` 比较同一工具的两个版本；本记录比较同一向量上的不同工具，两者互补。

## 1 文件

| 文件 | 职责 |
| --- | --- |
| `docs/vectors/version/vector-pack-v1.json` | 复用的 7 个可移植向量；记录不另建向量包 |
| `script/tool_divergence.py` | `record`：对同一模块运行计量 CLI 与独立校验器，逐项保留退出码、准入与原始输出，并分类分歧 |
| `docs/schema/tool-divergence-record.schema.json` | 记录字段、工具身份、观测状态、四类分歧与汇总计数 |
| `script/tool_divergence_test.py` | 契约测试；假工具覆盖四类分歧，真实工具可时生成并核对真实记录 |
| `docs/evidence/tool-divergence.json` | 当次真实记录，含每条观测的原始 stdout/stderr |
| `docs/evidence/tool-divergence.txt` | 当次命令、工具身份与汇总的可读摘要 |

## 2 命令

```sh
# 7 个可移植向量 + 3 个声明不支持的控制模块
python3 -B script/tool_divergence.py record \
  --pack docs/vectors/version/vector-pack-v1.json \
  --liwenfuel _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --wasm-tools wasm-tools --wabt wasm-validate \
  --control wasm5-import-export=.mooncakes/moonbitlang/wasm5/smith/coverage_import_export.wasm \
  --control wasm5-valtypes=.mooncakes/moonbitlang/wasm5/smith/coverage_valtypes.wasm \
  --control moonbit-gc-probe=examples/moonbit_gc/probe.wasm \
  --out docs/evidence/tool-divergence.json

# 契约测试
python3 -B script/tool_divergence_test.py
```

`--out` 省略时记录写到标准输出，摘要写到标准错误。退出码 0 表示无分歧，1 表示记录到至少一条分歧，2 表示输入畸形或参考 CLI 不可用。`--timeout` 控制单条命令超时；`--rule-cli NAME=COMMAND` 可追加只读 `spec` 的另一规则提供者；`--control NAME=PATH` 追加控制模块，名称须唯一且路径相对仓库根。

## 3 观测与两个阶段

每个案例先由 LIWENFuel `instrument` 原模块；随后所有工具检查同一份插桩制品：

1. `original`：LIWENFuel `instrument`、`wasm-tools validate`、WABT `wasm-validate` 对原模块的准入；
2. `metered`：LIWENFuel `verify --original --json`、两个校验器对同一插桩制品的准入。

每条观测记录 `tool`、`status`、`exit`、`admission` 与原始 `stdout`/`stderr`。`status` 为 `observed`、`not_executed`（工具缺失、超时或无法启动）或 `not_applicable`（计量 CLI 已拒绝原模块，没有插桩制品）。计量 CLI 拒绝原模块时，`metered` 阶段整体记为 `not_observed`，不把同一输入原因重复算成三条工具分歧。

工具身份记录版本与二进制 SHA-256；`liwenfuel` 必须回显 `(LFS-1)`。记录内的路径用 `<root>`/`<work>` 归一化，重复记录逐字节一致。

## 4 分类

| 类别 | 触发条件 | 当次是否出现 |
| --- | --- | --- |
| `input-domain` | 准入分裂，且拒绝侧输出命名了特征域或输入边界（`LF-E002`、`unsupported`、`unexpected type form` 等） | 是，3 条 |
| `rule` | 参考 CLI 与 `--rule-cli` 的 `cost_model`、`rule_id` 或 `rule_sha256` 不同 | 否；规则身份只记录 LIWENFuel，测试覆盖 |
| `observation-capability` | 工具未安装、超时或未产出观测，而其它工具已执行 | 否；测试覆盖 |
| `specification-ambiguity` | 准入分裂，但拒绝侧没有域或特征标记，需人工结论 | 否；测试覆盖 |

每条分歧记录 `case`、`stage`、双方的 `accepting`/`rejecting`/`unobserved` 工具集与 `detail`。分歧不自动改写向量包或基线；`input-domain` 只说明外部工具的接受域更宽，不表示被拒绝特性已受支持。

## 5 当前结果

在仓库根执行上述命令，本机（macOS、候选构建）实测：

```
tool-divergence: 10 case(s), 51 observed, 0 not-executed, 9 not-applicable, 3 divergence(s); categories: input-domain=3
```

- 10 个案例 = 7 个可移植向量 + 3 个声明不支持的控制模块；20 个阶段、60 条观测，其中 51 条实测、9 条因原模块被拒为 `not_applicable`。
- 7 个可移植向量的原模块与插桩制品都被三个工具接受，没有分歧；计量 CLI 的 `verify` 在 7 个插桩制品上全部通过。
- 3 条分歧都在 `original` 阶段，均为 `input-domain`：
  - `wasm5-import-export`：`wasm-tools` 与 WABT 接受 tag/exception handling，LIWENFuel 以 `LF-E002 exception handling (tag import)` 拒绝；
  - `wasm5-valtypes`：`wasm-tools` 接受 rec group，WABT 报 `unexpected type form`，LIWENFuel 以 `LF-E002 GC (rec group)` 拒绝；
  - `moonbit-gc-probe`：`wasm-tools` 接受 array type，WABT 报 `unexpected type form`，LIWENFuel 以 `LF-E002 GC (array type)` 拒绝。
- 三条都归为 `input-domain`：拒绝侧输出直接命名了各自的特征域；这符合 `core-mvp.1` 的声明边界，不需要更新向量版本，也不能据此宣称 GC 或异常处理受支持。
- 工具身份：LIWENFuel `0.2.0 (LFS-1)`、`wasm-tools 1.263.0`、WABT `1.0.42`；逐二进制 SHA-256 见 `docs/evidence/tool-divergence.txt`。规则身份为 `cost-v1`、`rule_id=29c4f2e4f979920a`、`rule_sha256=29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055`。
- `script/tool_divergence_test.py` 本机 85/85 通过（真实 CLI 与两个校验器可用）：覆盖一致准入、`input-domain`、`rule`、`observation-capability`、`specification-ambiguity`、原始输出保留、控制模块、拒绝不级联、超时、缺失工具、摘要守恒、畸形/漂移/逃逸输入、确定性和只读行为；真实工具可用时另生成 7 向量无分歧记录和 1 条控制分歧记录。外部工具缺失时该真实分支跳过，假工具契约仍全部执行。
- `script/schema_check.py` 元校验 63 份 Schema；本机 66 个 CLI 用例通过、2 个严格结尾负例被拒绝、0 个未执行。

## 6 边界

- 校验器只判定二进制准入，不执行模块、不读取燃料账本，也不比较 `cost-v1` 数值；运行时语义仍由 `docs/VERSION-REPLAY.md` 与 MWCBS 语料负责。
- 3 个控制模块是已声明的固定拒绝资产，不是新支持的特性；记录只证明外部工具与 LIWENFuel 的输入域不同。
- 工具版本与二进制摘要属于当次环境；换机器或升级工具后应重新记录，不把旧摘要当作当前构建身份。
- `record` 只读向量包与模块，原子写入新记录；不签名、不验证发布者身份、不自动更新向量或基线。出现 `specification-ambiguity` 时保留双方原始输出，由维护者形成结论后再更新向量。
