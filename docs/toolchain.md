# 工具链版本

DOC-09 §9.2 要求记录 `moon version` 的完整输出；任何升级都要重跑 `script/check.sh` 并更新本文件。

## 记录

| 项 | 值 |
| --- | --- |
| 基线 | `moon 0.1.20261126 (ccd306a 2026-11-26)` |
| 编译器 | `moonc v1.0.0-rc1+3c0520448 (2026-11-26)` |
| 记录日期 | 2026-11-28 |
| 引擎 | wasm5 `0.1.1`，由 `.mooncakes/moonbitlang/wasm5` 本地构建 |

`moon version --all` 原始输出：

```
moon 0.1.20261126 (ccd306a 2026-11-26)
moonc v1.0.0-rc1+3c0520448 (2026-11-26)
moonrun 0.1.20261126 (ccd306a 2026-11-26)
```

## 依赖

见 `moon.mod`：`moonbitlang/wasm5@0.1.1`、`moonbitlang/x@0.5.6`、`moonbitlang/async@0.22.10`。

## 目标

`preferred_target = "native"`，因为模块根包含 native-only 的 CLI 可执行包；库包仍由
CI 与 `script/check.sh` 显式覆盖 `wasm`、`wasm-gc`、`js`、`native` 四个目标。
CLI 与引擎适配器限 native。

## 2026-11-28 工具链迁移

- `moonbitlang/async` 0.20.2 在 0.1.20261126 下无法编译（`impl` 方法未显式
  `extend`），升级到 0.22.10。
- 编译器要求显式转换：`Int64::from_int(x)` → `x.to_int64()`，
  `UInt64::extend_uint(x)` → `x.to_uint64()`；共替换 56 处，覆盖 `src` 与 `cmd`。
- `cmd/liwenfuel` 不再直接依赖 `moonbitlang/async` 包，只保留
  `async/process`、`async/fs`、`async/stdio` 子包。
- 迁移后 `script/check.sh` 全绿；证据见 `docs/evidence/check-summary.md`。

## 升级流程

1. 升级 MoonBit 工具链，记录新的 `moon version` 到本文件。
2. 重跑 `script/check.sh`（四后端 check/test、确定性、语料回归、一致性向量）。
3. 若跨后端黄金摘要变化，确认变化来自预期改动后，更新 `docs/evidence/check-summary.md`。

## 关于 `moon fmt`

当前工具链的 `moon fmt` 会做语义迁移（例如把 `Int` 改写为 `Int32`），而不是仅调整空白；在现有代码库上运行会改写数十个文件。因此 DOC-09 §9.5 的 `fmt 后无 diff` 门禁在升级到目标工具链并接受该迁移之前无法通过。建议单独作为一个迁移提交处理，不要与功能改动混提。
