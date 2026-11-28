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

## 外部工具

| 工具 | 版本 | 用途 | 安装 |
| --- | --- | --- | --- |
| wasm-tools | 1.263.0 | 独立解码/校验插桩产物（P0-4） | `cargo install wasm-tools --version 1.263.0 --locked --root temp/tools/cargo-bin` |
| node | 24.x | V8 同实例执行器、C0–C4、基准 | 系统安装 |
| python3 | 3.12 | schema 校验、证据清单、大规模模块生成 | 系统安装 |

`script/external_validate.sh` 依次查找 `WASM_TOOLS`、`temp/tools/cargo-bin/bin/wasm-tools`、
`PATH`；都找不到时退出 77，门禁记为 `not executed`，不记为通过。

## 内嵌 V8 执行器

发布到 mooncakes 的 CLI 只是单个可执行文件，`script/v8_exec.mjs` 不会随包安装。
因此该文件在构建时嵌入 `cmd/liwenfuel/v8_exec_embed.mbt`，运行时若当前目录没有
`script/v8_exec.mjs`，就把内嵌源码写入本次调用独占的暂存目录再交给 node。
`LIWENFUEL_V8_EXEC` 可显式覆盖路径。

修改 `script/v8_exec.mjs` 后必须运行：

```sh
python3 script/embed_v8_exec.py
```

`script/check.sh` 的 1b 步会检查生成文件是否过期。

## 升级流程

1. 升级 MoonBit 工具链，记录新的 `moon version` 到本文件。
2. 重跑 `script/check.sh`（四后端 check/test、确定性、语料回归、一致性向量）。
3. 若跨后端黄金摘要变化，确认变化来自预期改动后，更新 `docs/evidence/check-summary.md`。

## 关于 `moon fmt`

当前工具链的 `moon fmt` 会做语义迁移（例如把 `Int` 改写为 `Int32`），而不是仅调整空白；在现有代码库上运行会改写数十个文件。因此 DOC-09 §9.5 的 `fmt 后无 diff` 门禁在升级到目标工具链并接受该迁移之前无法通过。建议单独作为一个迁移提交处理，不要与功能改动混提。
