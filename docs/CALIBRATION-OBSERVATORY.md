# 校准观测基线与趋势

`calibration-observatory-v1` 把 Fuel 与 Node/V8 的 wall clock 观察放在同一条记录里，
用于长期观察逻辑成本与实际执行时间的关系。它不评估成本规则是否正确，不自动改写
`cost-v1`，也不改变 `rule_id` 对应的规则身份。

## 文件

- `script/calibrate.py`：生成 Markdown 校准报告；`--json PATH` 同时写出
  `calibration-observatory-v1`。
- `script/calibration_trend.py`：按 workload id 比较两份观测记录，写出
  `calibration-trend-v1`。
- `script/calibration_trend_test.py`：生产者、比较器与真实记录的契约测试。
- `docs/schema/calibration-observatory.schema.json`、`calibration-trend.schema.json`：
  严格 Schema。
- `docs/evidence/calibration-observatory-first.json`、`calibration-observatory.json`：
  本轮两次观测；`calibration-trend.json`、`calibration-trend.txt`：两者的比较。

## 命令

```sh
python3 -B script/calibrate.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --samples 9 \
  --out docs/evidence/calibration.md \
  --json docs/evidence/calibration-observatory.json

python3 -B script/calibration_trend.py \
  --previous docs/evidence/calibration-observatory-first.json \
  --current docs/evidence/calibration-observatory.json \
  --root . \
  --out docs/evidence/calibration-trend.json
```

观测记录包含环境（OS、架构、CPU、Node、Python）、CLI 版本/摘要/构建目标、运行时与
采样设置、`cost-v1` 规则身份，以及每个 workload 的字节数、Fuel、原始时间样本、
p50/p95/p99、overhead 比值与每毫秒 Fuel 比值。趋势记录只保留两次输入的摘要、
逐 workload 的三维比较和分歧分类，不含自己的 `generated_at`，同一输入重复生成
逐字节一致。

## 比较口径

- 环境字段、运行时、观测模式、采样设置、CLI 摘要、构建目标或规则身份任一不同时，
  全部比较记为 `incomparable`；不跨机器、跨构建或跨规则比较。
- Fuel 必须逐一相同：相同记 `fuel-stable`，不同记 `fuel-changed`。`fuel-changed`
  只表示观测差异，不自动成为规则提案。
- 插桩后 wall clock 的 p50 相对变化超过 10% 记 `wall-faster` / `wall-slower`。
- `overhead_p50`（插桩/原始 p50）相对变化超过 10% 记 `overhead-decrease` /
  `overhead-increase`。
- 原始模块或插桩模块字节数变化记 `artifact-changed`，该 workload 的三维比较全部
  阻断；缺失或零值记 `unmeasured`。
- `by_category` 按受影响的 workload 计数，`changed` 按 workload×维度计数。

## 本轮结果

两次采样各 9 次，同一台 Apple M5、同一 CLI 摘要与 `cost-v1` 身份，生成时间相隔
1 秒。11 个 workload 产 33 项比较：22 项在带内，11 项变化；7 个 workload 受影响，
0 增删。

| 类别 | workload 数 |
| --- | --- |
| `overhead-decrease` | 4 |
| `overhead-increase` | 3 |
| `wall-slower` | 3 |
| `wall-faster` | 1 |

11 个 workload 的 Fuel 全部稳定，没有 `fuel-changed`。`wall` 与 `overhead` 的变化
来自同一机器上的两次微基准运行，绝对值落在数百纳秒到数微秒；`table_copy_512`
的 overhead 从 1.4281 降到 0.9085（-36.4%），wall p50 两次都是 417 ns，说明比值
对原始侧 p50 的微小波动敏感。本记录只声明这些观测，不判回归，也不据此调整任何
成本。

## 边界

当前只有一个可观测运行时：Node/V8 同实例既提供 Fuel 账本，也提供进程内
`performance.now`。wasm5 的进程级适配器报告 wall clock 与退出状态，但不暴露 Fuel
账本，因此不进入 Fuel/Wall 比值；跨运行时比较留待适配器提供相同观测能力。

记录不包含 CPU 周期、内存、I/O 或并发成本，也不替代性能基线：`perf-baseline-v1`
比较插桩、验证和求界阶段的墙钟与峰值 RSS，本记录只比较核心函数执行与 Fuel。
校准偏差若需要改变成本规则，仍走 Calibration Report → Cost Model Proposal →
`cost-v2` 设计 → 独立验证 → 新规则身份。
