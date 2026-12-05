# 性能基线与趋势：`perf-baseline` / `perf-trend`

本文件描述 `script/perf_baseline.py`、`script/perf_trend.py`、两份 Schema 与当次记录。它落实远期规划 §5“性能观测可以扩展到长期趋势、模块规模和真实业务工作负载，但 Fuel 与 Wall Clock、内存、I/O 仍分别报告”。`docs/BENCHMARK.md` 描述一次性 `benchmark.md` 采集；本工具把同一类观测写成机器可读基线，并按模块、阶段和维度比较两次采集。

## 1 文件

| 文件 | 职责 |
| --- | --- |
| `script/perf_baseline.py` | 采集 `perf-baseline-v1`：环境与工具身份、逐模块逐阶段的 Wall Clock 样本、峰值 RSS 与长时漂移 |
| `script/perf_trend.py` | 比较两份基线，按模块和阶段归档 `faster` / `slower` / `rss-increase` / `rss-decrease` / `artifact-changed` / `incomparable` / `unmeasured` |
| `docs/schema/perf-baseline.schema.json` | 基线字段、身份、样本与摘要约束 |
| `docs/schema/perf-trend.schema.json` | 趋势记录、比较带、类别计数与不可比原因 |
| `script/perf_trend_test.py` | 契约测试：类别、增删、不可比、畸形输入、确定性、只读输入、生产者集成与已检入记录重建 |
| `docs/evidence/history/perf-baseline-first.json` | 第一份基线，作为当次比较的 previous |
| `docs/evidence/perf-baseline.json` | 第二份基线，作为 current |
| `docs/evidence/perf-trend.json` | 当次真实比较记录 |
| `docs/evidence/perf-baseline.txt` / `perf-trend.txt` | 可读摘要 |
| `docs/evidence/perf_trend_test.txt` | 契约测试输出 |

## 2 命令

```sh
python3 -B script/perf_baseline.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --out docs/evidence/perf-baseline.json

python3 -B script/perf_trend.py \
  --previous docs/evidence/history/perf-baseline-first.json \
  --current docs/evidence/perf-baseline.json \
  --out docs/evidence/perf-trend.json

python3 -B script/perf_trend_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

`--cli` 缺省读 `LIWENFUEL_BIN`，再回退到 `_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe`；`--module ID=PATH` 可替换默认模块集；`--no-scale` 跳过生成规模模块；`--samples`、`--warmup`、`--long-run` 控制采样。`--out` 省略时 JSON 写到标准输出，摘要写到标准错误。比较器 `--tolerance` 缺省 0.10，只影响报告带，不写入任何成本规则。

## 3 采集口径

- 模块：`docs/vectors/version/vector-pack-v1.json` 中去重后的 4 个可执行向量（`examples/add.wasm`、`examples/lia/vectors/{fill,loop,trap}.wasm`），加 `tests/large/gen_large.py` 确定性生成的 3 个规模模块。生成参数与摘要写入基线，模块本身不检入。
- 阶段：`instrument`、`verify --original`、`bound`；每阶段预热 1 次、采样 9 次，报告 p50 与最近秩 p95，保留原始样本。
- 峰值 RSS：每阶段用 `/usr/bin/time -l`（macOS，字节）或 `-v`（Linux，KiB 换算为字节）采集；不可用记为 `null`。
- 长时漂移：对最大模块连续 40 次 `instrument`，比较前 1/4 与后 1/4 的 p50。
- 身份：OS、架构、CPU、`moon version`、Python 版本，以及 CLI 版本、可执行文件 SHA-256 与构建目标（`debug` / `release` / `unknown`）。
- 不含 Fuel。Fuel 是确定性的逻辑成本，由 `version_replay` 与 `corpus_history` 比较；本记录不读取模块、不重算燃料，也不改写 `cost-v1`。I/O 不在当前 CLI 阶段中单独观测，因此不报告。

## 4 比较规则

两份基线按模块 `id` 配对；`sha256` 或 `bytes` 变化记 `artifact-changed`，该模块的计时不再判断快慢。环境（OS、架构、CPU、moon、Python）、构建目标或采样设置（`samples`、`warmup`、`stages`）不一致时，整份记录标记 `comparable: false`，每个计时比较记 `incomparable`，并列出逐字段差异。

| 类别 | 触发条件 |
| --- | --- |
| `faster` / `slower` | p50 相对变化超出容差；p95 只作上下文 |
| `rss-increase` / `rss-decrease` | 峰值 RSS 相对变化超出容差 |
| `artifact-changed` | 同一模块的摘要或字节数变化 |
| `incomparable` | 环境、构建目标或采样设置不一致 |
| `unmeasured` | 任一侧 RSS 为 `null` |

`summary.comparisons` 只统计双方都存在的模块；`summary.unchanged` / `changed` 按模块×阶段×维度计数；`by_category` 按受影响的模块计数，一个模块的多个阶段只计一次。长时漂移只并列展示，不进入类别：单次漂移样本无法区分噪声与回归。

## 5 当次结果

两次采集相隔 39 秒，环境、构建目标和采样设置一致：

```
perf-trend: 7 module(s), 42 comparison(s), 41 unchanged, 1 changed, 0 added, 0 removed; comparable; categories: slower=1
```

- 7 个模块全部配对，0 增删。
- 41 项比较在 10% 带内，包括全部峰值 RSS 与 6 个模块的全部阶段。
- 唯一越界项为 `vector:loop` 的 `instrument` p50：3.369 ms → 3.862 ms（+14.6%，绝对差 0.49 ms），p95 同向 +10.9%。记录只声明该次观测越出报告带；3 ms 量级的小模块受进程启动和宿主负载影响，不能据此推断代码回归。
- 长时漂移：40 次对 40 次，`scale:large` 前/后四分之一 p50 漂移 +0.7% 对 -0.3%，差 -1.0 个百分点。
- `script/perf_trend_test.py` 本机 63/63 通过，含真实记录逐字节重建。

## 6 边界

- 基线是宿主观测，不是性能承诺；跨机器、跨构建目标、跨采样次数的数字不比较。
- 容差是报告带，不是发布门禁；越界项需要重复采集或更大样本才能判定回归。
- 规模模块是合成负载，只测量工具随字节数的增长，不代表真实业务工作负载。
- 比较器只读基线，不重跑 CLI、不读取模块、不重算 Fuel，也不更新成本表。
- 记录不签名；摘要绑定文件内容，不绑定发布身份。
