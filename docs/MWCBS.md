# MWCBS 真实语料与七维证据

语料覆盖 Binary Validation、Memory Boundary、Control Flow、Trap Semantics、Resource Metering、Performance 和 Differential Testing。通过分母只计实际判定为通过或失败的案例。

## 1 文件与运行链路

| 文件 | 职责 |
| --- | --- |
| `script/corpus.sh` | 独立入口；定位仓库根、检查 CLI 可执行文件，调用报告器并透传参数 |
| `script/corpus_report.py` | 锁定来源与制品摘要、构建真实资产、执行七维观测、生成 JSON/Markdown、运行单测 |
| `script/corpus_pack.py` | 生成、校验、重建和重放独立 ZIP 语料包 |
| `docs/MWCBS-PACK.md` | 随语料包分发的操作说明 |
| `script/version_replay.py` / `docs/VERSION-REPLAY.md` | 旧版与候选版在同一组可移植向量上的回放与分歧分类 |
| `script/tool_divergence.py` / `docs/TOOL-DIVERGENCE.md` | 同一组向量上计量 CLI 与 wasm-tools/WABT 的准入观测与分歧分类 |
| `script/corpus_history.py` / `docs/CORPUS-HISTORY.md` | 两份语料报告按案例的差异、六类兼容性归档，以及平台/工具链/运行时/CLI 环境矩阵 |
| `docs/evidence/corpus.json` | 发布时生成的语料结果，包含逐条来源、构建与运行观测 |
| `docs/evidence/corpus.md` | 从同次 JSON 渲染的人可读摘要、矩阵和固定拒绝资产 |
| `docs/MWCBS.md` | 资产范围、复现方式、状态语义和中期边界 |

运行链路：

1. 对锁定源码逐文件核对 SHA-256；WAT、WAST 首模块和 MoonBit 示例只在临时目录构建，并核对原始 Wasm 制品 SHA-256。
2. 从 `wasm-tools print` 的 WAT 派生 Feature Profile。分别记录 CLI `inspect` 和 `wasm-tools validate` 的结论。对于接受的有效原件，外部验证还覆盖插桩件。
3. 对接受模块执行 `instrument --cert off` 和 `verify --original`，分别记录原始与插桩制品的 SHA-256 和字节数。
4. 只对显式声名的确定性向量执行 `bound` 与运行时调用；没有向量或没有所需导出的模块不强行调用 `run`。
5. V8 在同一实例上设置预算、调用、读取 trap 后状态和燃料账本；wasm5 通过独立进程调用，只比较进程退出与输出。
6. Performance 默认对原始与插桩制品各采样 5 次，按制品大小和工作负载记录 p50、最近秩 p95、样本数、模块字节数和可获得的进程峰值 RSS。`instrument`、`verify` 和 `bound` 分别记录墙钟耗时。
7. 汇总案例级状态和 `runtime / adapter_capability / observation_stage` 矩阵，原子写入报告。临时目录由 Python 上下文管理器清理。

## 2 资产范围与来源

| 资产组 | 数量 | 来源与构建 | 本轮结果 |
| --- | ---: | --- | ---: |
| 原始 wasm5 二进制 | 28 | `.mooncakes/moonbitlang/wasm5/smith` 与 `test/simple`，wasm5 0.1.1，Apache-2.0 | 25 ok + 3 declared-unsupported |
| 上游 WAT 基准 | 7 | `wasm5/bench/wat`，6 份 WAT 与同源的 `matmul.boundary` 向量 | 7 ok |
| 真实 MoonBit 示例 | 1 | `examples/moonbit_add`，随 LIWENFuel 0.2.0 源码交付，Apache-2.0，MoonBit 构建 Wasm | 1 ok |
| 官方 spec 资产首模块 | 2 | wasm5 附带的 `test/reference_tests/unreachable.wast` 与 `type-rec.wast`，源自 WebAssembly spec，Apache-2.0，wasm-tools 1.263.0 构建 | 1 ok + 1 declared-unsupported |
| 合计 | 38 | 新增 10 条 | 34 ok + 4 declared-unsupported + 0 regression |

新增条目为 `bulk-ops`、`counter`、`fib.iterative`、`fib.recursive`、`matmul`、`primes`、`moonbit:example:add3`、`wasm5:spec:unreachable:first-module` 和 `wasm5:spec:type-rec:first-module`。每条 JSON 记录 `upstream`、`origin`、`version`、`license`、`source_path`、源码 SHA-256、原始制品 SHA-256、字节数、Feature Profile、期望和 disposition。

依赖树按全深度 `.wasm` 清单双向核对：期望 28、实见 28，缺失与意外文件均为空。树摘要 SHA-256 为 `8de4050c7054d6cffb5068aba86de9c3fb007b4b34ab80c89205793d7752bffd`。新增资产来自锁定依赖或仓库真实源码；不复制来源不明的二进制，不把随机 fuzz 或自造空模块计为真实语料。

### 2b 特性 Profile 真实资产

GC 与 Component 资产与上面的 38 条 Core 语料分列，不计入 Core 的通过分母：

| 资产 | 来源 | 观测 | 证据 |
| --- | --- | --- | --- |
| `examples/moonbit_gc/probe.wasm`（4053 B，`04ab268b…039493`） | 真实 MoonBit `wasm-gc` 构建，`examples/moonbit_gc/run.sh` 重新生成 | `gc-restricted-2` 解码准入；36 个 GC 站点（32 静态 + 4 运行期长度）与 129 个 Core 分段计费点插桩；独立复查 36/36、129/129 且逐字节擦除；V8 上原模块与插桩模块都打印 `5`、`6`，插桩侧扣费 595；无静态上界 | `docs/evidence/gc_real_corpus_test.txt` |
| `examples/component/moonbit-add.component.wasm`（499 B，`ed5c0fff…425447`） | 真实 MoonBit 组件构建，`examples/component/build.sh` 重新生成 | 组件图读出 1 个 Core 模块、1 个实例、1 个 `lift` 与 `add3` 导出；与自身比较为 `identical` | 同上 |

`script/gc_real_corpus_test.py` 固定两份产物的 SHA-256，重新运行准入、成本站点、插桩、独立复查、V8 差分与组件图比较，共 20 项断言；产物随工具链更新时先重新生成、再更新固定摘要。

## 3 复现

在仓库根执行：

```sh
# 构建 CLI 后运行完整语料；默认写入 docs/evidence/corpus.json 与 corpus.md
sh script/corpus.sh

# 报告器单测
PYTHONDONTWRITEBYTECODE=1 python3 script/corpus_report.py --self-test

# 显式指定报告位置
python3 script/corpus_report.py \
  --out docs/evidence/corpus.json \
  --markdown docs/evidence/corpus.md
```

stdout 摘要保持：

```text
corpus: 34 ok, 4 declared-unsupported, 0 regression (total 38, floor 32)
```

默认成功门槛为 32 个 `instrument + verify` 通过模块，同时强制原始基线仍为 25 ok + 3 declared-unsupported、至少 4 个新增真实模块通过。依赖清单不闭合、必要工具缺失、CLI 身份无法读取、任一案例 regression 都会使脚本退出非零。

| 参数 | 环境变量 | 默认值 |
| --- | --- | --- |
| `--root` | `LIWENFUEL_ROOT` | `.` |
| `--cli` | `LIWENFUEL_BIN` | `_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe` |
| `--out` | `LIWENFUEL_CORPUS_REPORT` | `docs/evidence/corpus.json` |
| `--markdown` | `LIWENFUEL_CORPUS_MARKDOWN` | JSON 路径的同名 `.md` |
| `--min-total` | `LIWENFUEL_CORPUS_MIN` | `32` |
| `--perf-runs` | `LIWENFUEL_CORPUS_PERF_RUNS` | `5` |
| `--fuel` | `LIWENFUEL_CORPUS_FUEL` | `100000000` |
| `--source-root` | `LIWENFUEL_CORPUS_SOURCE_ROOT` | `.mooncakes/moonbitlang/wasm5` |
| `--moon` | `MOON` | `moon` |
| `--wat2wasm` | `WAT2WASM` | `wat2wasm` |
| `--wasm-tools` | `WASM_TOOLS` | `wasm-tools` |
| `--node` | `NODE` | `node` |
| `--wasm5` | `LIWENFUEL_WASM5` | `_build/wasm5/wasm5` |

## 4 七维状态和分母

| 状态 | 是否进入分母 | 含义 |
| --- | --- | --- |
| `pass` | 是 | 已执行，观测满足声明 |
| `fail` | 是 | 已执行，观测不满足声明；案例转为 regression |
| `not_executed` | 否 | 没有确定性向量或运行时未配置，未实测 |
| `not_applicable` | 否 | 该维度不适用于此案例或静态矩阵单元 |
| `unsupported` | 否 | 路径固定的已声明不支持资产 |
| `not_comparable` | 否 | 运行时能力或观测阶段不同，不能形成该项比较 |

执行数为 `pass + fail`；未执行数为 `not_executed`；排除数为 `not_applicable + unsupported + not_comparable`。案例级聚合先保留任一 `fail`，否则保留可比运行时的 `pass`；矩阵逐单元格保留 `not_comparable`。

当次报告记录七维结果、按 Feature Profile 汇总的分母和逐例外部验证。`wasm5:smith:coverage_table` 固定期待 `wasm-tools` 拒绝原件的类型错误，同时保留 LIWENFuel 对该例的结构回归检查。该例的表节使用 `0x40 0x00` 表初始化表达式编码；解码器按规范读取保留字节、引用类型、限制与常量表达式，保留字节非 0 报 `LF-E001`，初始化表达式含 GC 堆类型仍报 `LF-E002`。

## 5 运行时能力矩阵

LIWENFuel 的静态 `instrument_verify` 行记录 Binary Validation。V8 在 `same_instance_post_call` 读取 trap 状态与燃料账本。wasm5 在 `process_exit` 观察出口与输出。完整计数以当次报告的 `matrix` 和 `comparability` 为准。

## 6 固定拒绝资产

| case | source_path | 固定原因 | 稳定错误码 | 当次观测 |
| --- | --- | --- | --- | --- |
| `wasm5:smith:coverage_import_export` | `.mooncakes/moonbitlang/wasm5/smith/coverage_import_export.wasm` | exception handling (tag import) | `LF-E002` | `LF-E002 exception handling (tag import) (at byte 0x24)` |
| `wasm5:smith:coverage_reference` | `.mooncakes/moonbitlang/wasm5/smith/coverage_reference.wasm` | GC (any heap type) | `LF-E002` | `LF-E002 GC (any heap type) (at byte 0x25)` |
| `wasm5:smith:coverage_valtypes` | `.mooncakes/moonbitlang/wasm5/smith/coverage_valtypes.wasm` | GC (rec group) | `LF-E002` | `LF-E002 GC (rec group) (at byte 0xb)` |
| `wasm5:spec:type-rec:first-module` | `.mooncakes/moonbitlang/wasm5/test/reference_tests/type-rec.wast` | GC (ref type) | `LF-E002` | `LF-E002 GC (ref type) (at byte 0xd)` |

只有这四个逐路径固定的原因与错误码可接受。错误码或原因漂移、其它拒绝、插桩或验证失败、运行时语义变化都使 Gate 失败；不把失败改成跳过。`coverage_reference` 的函数体在 `ref.null` 中使用 `any`/`eq`/`i31`/`struct`/`array`/`exn` 等 GC 堆类型；0.2.0 曾接受该模块，候选版按 GC Profile 的 fail-closed 规则拒绝，因此原始基线由 26 ok + 2 declared-unsupported 调整为 25 ok + 3 declared-unsupported。GC 抽象堆类型目录按二进制编码校正为 `0x69` exn、`0x6A` array、`0x6B` struct、`0x6C` i31、`0x6D` eq、`0x6E` any、`0x71` none、`0x72` noextern、`0x73` nofunc、`0x74` noexn。`type-rec` 的固定诊断随解码器更新为 `GC (ref type)`，错误码不变。

本轮与 0.2.0 的兼容性变化按四类归档：

| 变化 | 类别 | 处理 |
| --- | --- | --- |
| `coverage_table` 的 `0x40 0x00` 表初始化编码被拒 | 验证回归：解码器漏读合法表形式 | 修复表节解析，恢复 `ok` |
| `coverage_reference` 由 `ok` 变为拒绝 | LIWENFuel 尚未支持：函数体的 GC 堆类型按 Phase A fail-closed | 加入固定拒绝集合，原始基线 25 ok + 3 declared-unsupported |
| `type-rec` 诊断文本与偏移由 `value type 0x64 (at byte 0x3)` 变为 `GC (ref type) (at byte 0xd)` | 诊断修正：错误码不变，偏移改为模块绝对位置 | 更新固定诊断 |
| `coverage_valtypes` 当次偏移由 `0x1` 变为 `0xb` | 诊断修正：同一错误码的绝对偏移 | 更新当次观测 |

最终计数变化只来自“尚未支持”一项；验证回归已修复并恢复 `ok`，诊断修正只改变同一 `LF-E002` 的文本与偏移，不改变准入结论。

## 7 工具链与身份

- CLI 版本与当次构建摘要见 `docs/evidence/cli-identity.txt`，不在此重复具体值。
- 成本模型：`cost-v1`，rule_id `29c4f2e4f979920a`，rule_sha256 `29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055`。
- `environment` 记录当次平台、工具版本、CLI 和 wasm5 可执行文件 SHA-256。语料包另存编译原件所用的工具身份和 `cost-v1` 规则摘要。
- Windows 使用 `PeakWorkingSetSize`，配置 GNU `time` 的 Linux 使用其最大 RSS。其余环境的 RSS 样本为空。性能 `pass` 表示采样满足既定语义。

## 8 中期边界

显式声明且具备所需导出的确定性向量进入运行阶段。WAST 证据覆盖每个锁定资产的首个模块。旧版与候选版使用 `docs/vectors/version/vector-pack-v1.json` 的 7 个可移植向量回放，分歧分类与原始输出保留见 `docs/VERSION-REPLAY.md`；同一组向量上不同工具的准入分歧另见 `docs/TOOL-DIVERGENCE.md`。两份完整语料报告的逐案例差异、六类归档与平台/工具链/运行时环境差异见 `docs/CORPUS-HISTORY.md`。该回放与历史比较不替代完整 38 条语料、wasm5 资产或运行时矩阵。

V8 的 `same_instance_post_call` 能读取 trap 后状态和燃料账本；wasm5 的 `process_exit` 不能，因此对应单元标记 `not_comparable` 并排除分母。不同 Cost Model 的数值不直接比较。燃料也不替代 CPU、内存或 I/O 的统一度量。

Wasm-GC、Component Model、SIMD、异常处理、多内存、memory64 等仍按当前 Feature Profile 拒绝或未验证。拒绝证据只证明 fail-closed 行为，不表示这些特性已受支持。
