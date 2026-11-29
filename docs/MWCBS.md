# MWCBS 真实语料与六维证据

本目录把 LIWENFuel 的 WebAssembly 语料回归接到可复现的来源锁定、六维观测和运行时能力矩阵上。语料覆盖 Binary Validation、Control Flow、Trap Semantics、Resource Metering、Performance、Differential Testing；不能实测或不能跨运行时比较的项目保留明确状态，不进入通过分母。

## 1 文件与运行链路

| 文件 | 职责 |
| --- | --- |
| `script/corpus.sh` | 独立入口；定位仓库根、检查 CLI 可执行文件，调用报告器并透传参数 |
| `script/corpus_report.py` | 锁定来源与制品摘要、构建真实资产、执行六维观测、生成 JSON/Markdown、运行单测 |
| `docs/evidence/corpus.json` | 逐条来源、构建、命令观测、六维状态、矩阵、工具链身份和 Gate 结果 |
| `docs/evidence/corpus.md` | 从同次 JSON 渲染的人可读摘要、矩阵和固定拒绝资产 |
| `docs/MWCBS.md` | 资产范围、复现方式、状态语义和中期边界 |

运行链路：

1. 对锁定源码逐文件核对 SHA-256；WAT、WAST 首模块和 MoonBit 示例只在临时目录构建，并核对原始 Wasm 制品 SHA-256。
2. 用 `wasm-tools print` 的规范化 WAT 派生 Feature Profile；CLI `inspect` 是接受权威。
3. 对接受模块执行 `instrument --cert off` 和 `verify --original`，分别记录原始与插桩制品的 SHA-256 和字节数。
4. 只对显式声名的确定性向量执行 `bound` 与运行时调用；没有向量或没有所需导出的模块不强行调用 `run`。
5. V8 在同一实例上设置预算、调用、读取 trap 后状态和燃料账本；wasm5 通过独立进程调用，只比较进程退出与输出。
6. Performance 对原始与插桩制品各采样 5 次，记录进程启动、实例化和调用耗时中位数；不设速度阈值。
7. 汇总案例级六维状态和 `runtime / adapter_capability / observation_stage` 矩阵，原子写入报告。临时目录由 Python 上下文管理器清理。

## 2 资产范围与来源

| 资产组 | 数量 | 来源与构建 | 本轮结果 |
| --- | ---: | --- | ---: |
| 原始 wasm5 二进制 | 28 | `.mooncakes/moonbitlang/wasm5/smith` 与 `test/simple`，wasm5 0.1.1，Apache-2.0 | 26 ok + 2 declared-unsupported |
| 上游 WAT 基准 | 6 | `wasm5/bench/wat`，WABT 1.0.42 构建 | 6 ok |
| 真实 MoonBit 示例 | 1 | `examples/moonbit_add`，0.1.1，Apache-2.0，MoonBit 构建 Wasm | 1 ok |
| 官方 spec 资产首模块 | 2 | wasm5 附带的 `test/reference_tests/unreachable.wast` 与 `type-rec.wast`，源自 WebAssembly spec，Apache-2.0，wasm-tools 1.263.0 构建 | 1 ok + 1 declared-unsupported |
| 合计 | 37 | 新增 9 条 | 34 ok + 3 declared-unsupported + 0 regression |

新增条目为 `bulk-ops`、`counter`、`fib.iterative`、`fib.recursive`、`matmul`、`primes`、`moonbit:example:add3`、`wasm5:spec:unreachable:first-module` 和 `wasm5:spec:type-rec:first-module`。每条 JSON 记录 `upstream`、`origin`、`version`、`license`、`source_path`、源码 SHA-256、原始制品 SHA-256、字节数、Feature Profile、期望和 disposition。

依赖树按全深度 `.wasm` 清单双向核对：期望 28、实见 28，缺失与意外文件均为空。树摘要 SHA-256 为 `8de4050c7054d6cffb5068aba86de9c3fb007b4b34ab80c89205793d7752bffd`。新增资产来自锁定依赖或仓库真实源码；不复制来源不明的二进制，不把随机 fuzz 或自造空模块计为真实语料。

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
corpus: 34 ok, 3 declared-unsupported, 0 regression (total 37, floor 32)
```

默认成功门槛为 32 个 `instrument + verify` 通过模块，同时强制原始基线仍为 26 ok + 2 declared-unsupported、至少 4 个新增真实模块通过。依赖清单不闭合、必要工具缺失、CLI 身份无法读取、任一案例 regression 都会使脚本退出非零。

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

## 4 六维状态与同轮结果

| 状态 | 是否进入分母 | 含义 |
| --- | --- | --- |
| `pass` | 是 | 已执行，观测满足声明 |
| `fail` | 是 | 已执行，观测不满足声明；案例转为 regression |
| `not_executed` | 否 | 没有确定性向量或运行时未配置，未实测 |
| `not_applicable` | 否 | 该维度不适用于此案例或静态矩阵单元 |
| `unsupported` | 否 | 路径固定的已声明不支持资产 |
| `not_comparable` | 否 | 运行时能力或观测阶段不同，不能形成该项比较 |

执行数为 `pass + fail`；未执行数为 `not_executed`；排除数为 `not_applicable + unsupported + not_comparable`。案例级聚合先保留任一 `fail`，否则保留可比运行时的 `pass`；矩阵逐单元格保留 `not_comparable`。

报告器 9 个单测全部通过。当次生成时间、工具链身份和原始命令观测以 `docs/evidence/corpus.json` 为准。

| 维度 | pass | fail | not_executed | not_applicable | unsupported | not_comparable | 执行数 | 未执行数 | 排除数 | 分母 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Binary Validation | 34 | 0 | 0 | 0 | 3 | 0 | 34 | 0 | 3 | 34 |
| Control Flow | 10 | 0 | 24 | 0 | 3 | 0 | 10 | 24 | 3 | 10 |
| Trap Semantics | 1 | 0 | 24 | 9 | 3 | 0 | 1 | 24 | 12 | 1 |
| Resource Metering | 10 | 0 | 24 | 0 | 3 | 0 | 10 | 24 | 3 | 10 |
| Performance | 9 | 0 | 24 | 1 | 3 | 0 | 9 | 24 | 4 | 9 |
| Differential Testing | 10 | 0 | 24 | 0 | 3 | 0 | 10 | 24 | 3 | 10 |

Binary Validation 的最终分母为 34。Performance 的 `pass` 只表示采样完成且语义不变，不表示达到性能目标。

## 5 运行时能力矩阵

| runtime | adapter_capability | observation_stage | 维度 | pass | fail | not_executed | not_applicable | unsupported | not_comparable | 分母 |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| liwenfuel | static | instrument_verify | Binary Validation | 34 | 0 | 0 | 0 | 3 | 0 | 34 |
| liwenfuel | static | instrument_verify | 其余五维 | 0 | 0 | 0 | 37 | 0 | 0 | 0 |
| v8 | same_instance | same_instance_post_call | Control Flow | 10 | 0 | 24 | 0 | 3 | 0 | 10 |
| v8 | same_instance | same_instance_post_call | Trap Semantics | 1 | 0 | 24 | 9 | 3 | 0 | 1 |
| v8 | same_instance | same_instance_post_call | Resource Metering | 10 | 0 | 24 | 0 | 3 | 0 | 10 |
| v8 | same_instance | same_instance_post_call | Performance | 9 | 0 | 24 | 1 | 3 | 0 | 9 |
| v8 | same_instance | same_instance_post_call | Differential Testing | 10 | 0 | 24 | 0 | 3 | 0 | 10 |
| wasm5 | process_per_call | process_exit | Control Flow | 10 | 0 | 24 | 0 | 3 | 0 | 10 |
| wasm5 | process_per_call | process_exit | Trap Semantics | 0 | 0 | 24 | 9 | 3 | 1 | 0 |
| wasm5 | process_per_call | process_exit | Resource Metering | 0 | 0 | 24 | 0 | 3 | 10 | 0 |
| wasm5 | process_per_call | process_exit | Performance | 9 | 0 | 24 | 1 | 3 | 0 | 9 |
| wasm5 | process_per_call | process_exit | Differential Testing | 10 | 0 | 24 | 0 | 3 | 0 | 10 |

V8 与 wasm5 的 Binary Validation 单元均为 `not_applicable=37`，因为该维度由 LIWENFuel 静态 `instrument_verify` 行记录。9 个正常完成向量的返回值跨运行时一致；1 个 trap 向量的分类和 10 个插桩向量的燃料账本跨运行时比较分母均为 0，状态为 `not_comparable`。

## 6 固定拒绝资产

| case | source_path | 固定原因 | 稳定错误码 | 当次观测 |
| --- | --- | --- | --- | --- |
| `wasm5:smith:coverage_import_export` | `.mooncakes/moonbitlang/wasm5/smith/coverage_import_export.wasm` | exception handling (tag import) | `LF-E002` | `LF-E002 exception handling (tag import) (at byte 0x24)` |
| `wasm5:smith:coverage_valtypes` | `.mooncakes/moonbitlang/wasm5/smith/coverage_valtypes.wasm` | GC (rec group) | `LF-E002` | `LF-E002 GC (rec group) (at byte 0x1)` |
| `wasm5:spec:type-rec:first-module` | `.mooncakes/moonbitlang/wasm5/test/reference_tests/type-rec.wast` | GC typed function reference (value type 0x64) | `LF-E002` | `LF-E002 value type 0x64 (at byte 0x3)` |

只有这三个逐路径固定的原因与错误码可接受。错误码或原因漂移、其它拒绝、插桩或验证失败、运行时语义变化都使 Gate 失败；不把失败改成跳过。

## 7 工具链与身份

- CLI：`liwenfuel 0.1.1 (LFS-1)`，SHA-256 `40d2a63c94f31c922f8ecfe85d89a327ba87d03d84b0ad70025e273aa422b296`。
- 成本模型：`cost-v1`，rule_id `29c4f2e4f979920a`，rule_sha256 `29c4f2e4f979920a1ea6f38ee4a2006b3bbed27e9aff6fe7ecf1e13c75fd1055`。
- MoonBit：`0.1.20261126 (ccd306a 2026-11-26)`；WABT：`1.0.42`；wasm-tools：`1.263.0`。
- Node：`v24.15.0`；V8：`13.6.233.17-node.48`；wasm5：`0.1.1`。
- 平台：macOS 26.5.1 arm64；Python：3.12.6。

## 8 中期边界

本轮形成可继承的真实语料与证据格式，不建设完整 MWCBS 平台。37 条中只有 10 条声明确定性执行向量，其余 24 条保留 `not_executed`；没有所需导出的模块不强行执行。WAST 证据只覆盖锁定的首个模块，不代表完整官方 spec 套件。

V8 的 `same_instance_post_call` 能读取 trap 后状态和燃料账本；wasm5 的 `process_exit` 不能，因此对应单元标记 `not_comparable` 并排除分母。不同 Cost Model 的数值不直接比较。燃料也不替代 CPU、内存或 I/O 的统一度量。

Wasm-GC、Component Model、SIMD、异常处理、多内存、memory64 等仍按当前 Feature Profile 拒绝或未验证。拒绝证据只证明 fail-closed 行为，不表示这些特性已受支持。
