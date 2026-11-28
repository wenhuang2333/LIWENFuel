# 五个评审演示

按规划 §6 的五个场景组织。每个脚本都打印输入、步骤、实际输出和限制说明，
失败时以非零退出码结束。`script/check.sh` 的 5c 步会依次运行它们，结果写入
`docs/evidence/demos.txt`。

| 演示 | 场景 | 预期 |
| --- | --- | --- |
| `01-instrument-verify.sh` | 普通插桩与独立验证 | `Bounded(3)`，验证通过，V8 实际燃料 3 |
| `02-tamper-detect.sh` | 恶意篡改检测 | 扣费、业务指令、规则摘要、燃料初值四类篡改均以 VF 码拒绝（exit 3） |
| `03-conditional-bound.sh` | 条件预算 | `(14 + ceil_div(n0, 8))`；预算 142 完成，预算 141 执行前拒绝（exit 20） |
| `04-multiruntime.sh` | 多运行时对照 | 有 wasm5 时跑双运行时矩阵；否则只跑 C0–C4 并标注 wasm5 未执行 |
| `05-ci-action.sh` | 第三方 CI 接入 | 预算 7 通过，预算 6 阻断合并 |

## 限制

- 演示 2 的“删除计量点”和“修改动态成本 Helper”由变异套件 M01–M27 覆盖，
  不在字节级演示里重复实现。
- 演示 4 在没有 wasm5 的环境里不是双运行时结论；脚本会明确标注未执行项。
- 演示 5 使用仓库内的审计脚本模拟 Action；真实工作流见
  `examples/ci_action_demo/.github/workflows/audit.yml`。
