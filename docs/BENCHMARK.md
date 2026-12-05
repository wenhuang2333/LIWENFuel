# 基准方法

基准只用于观察趋势，不构成性能承诺。每次 `script/check.sh` 重新生成
`docs/evidence/benchmark.md`，数字以该文件为准。

## 口径

- 模块：`.mooncakes/moonbitlang/wasm5` 的 `smith/` 与 `test/simple/`，加一个
  由 `tests/large/gen_large.py` 确定性生成的约 1 MiB 模块（合成负载）。
- 样本：每个阶段 9 次，报告 p50/p95；按输入大小分桶。
- 阶段：`instrument`、`verify --original`、`bound`。
- 峰值 RSS：对最大模块用 `/usr/bin/time -l`（macOS）或 `-v`（Linux）。
- 长时漂移：对最大模块连续 40 次 `instrument`，比较前 1/4 与后 1/4 的 p50。
- 环境：记录 OS、CPU、`moon version` 与构建目标；当前为 debug native 构建。

## 复现

```sh
moon build --target native cmd/liwenfuel
sh script/bench.sh
```

1 MiB 合成模块只测量工具随规模的增长，不代表真实工作负载。

## 持久化基线与趋势

`benchmark.md` 是每次 Gate 重新生成的可读报告，不保留历史。需要在版本之间
比较时，用 `script/perf_baseline.py` 写出 `perf-baseline-v1`，再用
`script/perf_trend.py` 比较两份同环境基线；口径、类别与边界见
[PERF-TREND.md](PERF-TREND.md)。两份工具的记录不进入成本表。
