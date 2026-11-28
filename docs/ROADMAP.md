# 路线图状态

依据 `doc/LIWENFuel_近期规划.md`，本轮（2026-11-28）完成情况：

| 工作包 | 状态 | 证据 |
| --- | --- | --- |
| 工具链迁移与锁定 | 完成迁移；CI 仍安装最新版并打印版本 | `docs/toolchain.md` |
| 唯一源码身份与发布 | v0.1.1 已发布；本批修复只在本地，待新标签 | GitHub release |
| 证据清单 | 完成 `evidence-manifest.json` 与校验器 | `docs/evidence/` |
| 外部验证器 | wasm-tools 1.263.0 与 WABT 1.0.42，0 mismatch | `external-validator.txt` |
| 官方套件 | 98 个 `.wast`：65 通过、9 不支持、23 转换失败、1 无模块、0 失败 | `spec-suite.txt` |
| Fuzz 分级 | PR 400、nightly 10,000、release 20,000；夜间/发布排程 | `fuzz-*.txt`、workflows |
| 规模性能 | 1 MiB 合成模块 + RSS + 40 次漂移 | `benchmark.md` |
| 第二执行环境 | wasm5 已配置；集成 142/142；双运行时 lab 2/2 | `check-summary.md` |
| LFS-1 / JSON Schema | 8 条命令 schema + 校验脚本 | `docs/schema/` |
| LIA 0.1 | 设计 + 参考适配器 | `docs/LIA-0.1.md` |
| 真实 MoonBit 示例 | `add3` 端到端，燃料 7 = 上界 7 | `moonbit-example.txt` |
| CI Action MVP | 复合 Action + 本地演示；独立示例仓库待授权 | `.github/actions/` |
| 五个演示 | 01–05 全部可运行 | `demo/`、`demos.txt` |
| Studio | 未启动（条件性） | — |

## 下一步

1. 在获得授权后发布新标签与 mooncakes 版本，使 Action 的 `@v0.1.x` 引用可用。
2. 在获得授权后，把 `examples/ci_action_demo` 落到独立的第三方仓库并跑通。
3. Studio 仍为条件性功能，本轮未启动。
