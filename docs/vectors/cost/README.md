# 成本基线 v1

`baseline-v1.json` 固定 `cost-v1` 的逐操作码成本与燃料声明，供 CI 和第三方复放：

- 规则身份：`cost_model`、`rule_id`、`rule_sha256`；
- 燃料与调用：`fuel`、`import_call_cost`、`opcodes_covered`；
- 动态公式：`memory.grow`、`memory.fill|copy`、`memory.init|table.init|table.copy`、
  `table.grow|fill` 四条；
- 逐操作码：209 条 `opcode`、`name`、`cost`、`segment_cost`；
- `baseline_sha256`：除自身外全部字段的规范 JSON（键排序、无空格）摘要。

基线只固定确定性 Fuel 数值，不是性能或 Wall Clock 基线。

## 复放

```sh
python3 -B script/cost_baseline_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

脚本是只读的：先校验基线自洽与摘要，再校验 `spec --json`、`cost-table --json`
的 Schema 和规则身份，最后逐操作码比较。成功输出
`cost-baseline: 658/658 checks passed (209 entries, rule 29c4f2e4f979920a, 4 dynamic formulas)`。

漂移时退出 1，打印机械原因（哪个身份字段变化）和最多 20 条具体操作码差异；
它不推断人工原因。缺失、额外与变化的条目分开计数。

## Action 门禁

审计 Action 以可选的 `cost-baseline` 输入接受同一文件。`cost_gate.sh` 用候选 CLI
运行上述复放，把文本报告写入本次 run 目录的 `cost-baseline.txt`；全部一致时输出
`cost-decision=match`，任一漂移、畸形基线或缺失输入使步骤失败。该门禁不更新基线，
也不把复放结果当作 Fuel 或性能结论。

## 更新

```sh
python3 -B script/gen_cost_baseline.py
```

生成器先核对成本表名、规则 ID、条目数与操作码排序，再写文件；同一输入重复
生成逐字节一致。基线只随有意的成本模型版本变更更新，不能用当前输出自动覆盖。
