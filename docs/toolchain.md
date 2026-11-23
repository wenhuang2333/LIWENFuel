# 工具链版本

DOC-09 §9.2 要求记录 `moon version` 的完整输出；任何升级都要重跑 `script/check.sh` 并更新本文件。

## 记录

| 项 | 值 |
| --- | --- |
| 基线 | `moon 0.1.20261016 (1af328f 2026-10-16)` |
| 特征开关 | `rr_moon_mod`、`rr_moon_pkg` |
| 记录日期 | 2026-11-24 |
| 引擎 | wasm5 `0.1.1`，由 `.mooncakes/moonbitlang/wasm5` 本地构建 |

`moon version` 原始输出：

```
moon 0.1.20261016 (1af328f 2026-10-16)

Feature flags enabled: rr_moon_mod,rr_moon_pkg
```

## 依赖

见 `moon.mod`：`moonbitlang/wasm5@0.1.1`、`moonbitlang/x@0.5.6`、`moonbitlang/async@0.20.2`。

## 目标

`preferred_target = "wasm"`；CI 与 `script/check.sh` 显式覆盖 `wasm`、`wasm-gc`、`js`、`native` 四个目标。CLI 与引擎适配器限 native。

## 升级流程

1. 升级 MoonBit 工具链，记录新的 `moon version` 到本文件。
2. 重跑 `script/check.sh`（四后端 check/test、确定性、语料回归、一致性向量）。
3. 若跨后端黄金摘要变化，确认变化来自预期改动后，更新 `docs/evidence/check-summary.md`。

## 关于 `moon fmt`

当前工具链的 `moon fmt` 会做语义迁移（例如把 `Int` 改写为 `Int32`），而不是仅调整空白；在现有代码库上运行会改写数十个文件。因此 DOC-09 §9.5 的 `fmt 后无 diff` 门禁在升级到目标工具链并接受该迁移之前无法通过。建议单独作为一个迁移提交处理，不要与功能改动混提。
