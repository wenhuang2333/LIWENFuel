# 路线图状态

依据 `doc/LIWENFuel_近期规划.md`，本轮（2026-11-28）完成情况：

| 工作包 | 状态 | 证据 |
| --- | --- | --- |
| 工具链迁移与锁定 | 完成迁移；CI 仍安装最新版并打印版本 | `docs/toolchain.md` |
| 唯一源码身份与发布 | v0.1.0 已发布；本批改动待新标签 | GitHub release |
| 证据清单 | 完成 `evidence-manifest.json` 与校验器 | `docs/evidence/` |
| 外部验证器 | wasm-tools 1.263.0 差分，0 mismatch | `external-validator.txt` |
| Fuzz 分级 | PR 400、nightly 10,000、release 20,000；夜间/发布排程 | `fuzz-*.txt`、workflows |
| 规模性能 | 1 MiB 合成模块 + RSS + 40 次漂移 | `benchmark.md` |
| 第二执行环境 | V8 已复现；wasm5 本轮未配置 | `check-summary.md` |
| LFS-1 / JSON Schema | 8 条命令 schema + 校验脚本 | `docs/schema/` |
| LIA 0.1 | 设计 + 参考适配器 | `docs/LIA-0.1.md` |
| 真实 MoonBit 示例 | `add3` 端到端，燃料 7 = 上界 7 | `moonbit-example.txt` |
| CI Action MVP | 复合 Action + 本地演示；独立示例仓库待授权 | `.github/actions/` |
| 五个演示 | 01–05 全部可运行 | `demo/`、`demos.txt` |
| Studio | 未启动（条件性） | — |

## 下一步

1. 配置 wasm5 与 WABT，恢复双运行时与官方套件结论。
2. 发布新标签与 mooncakes 版本，使 Action 的 `@v0.1.x` 引用可用。
3. 在获得授权后，把 `examples/ci_action_demo` 落到独立的第三方仓库并跑通。
