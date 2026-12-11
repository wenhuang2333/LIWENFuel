# CLI 目标声明与工作区检查边界

`cmd/liwenfuel` 是仅 native 构建的可执行包：它导入 `moonbitlang/x/fs`、`moonbitlang/async` 与本地 `sys`，运行期入口读取 `@env.args` 并调用 `@sys.exit`。包内每个 `.mbt` 文件必须在 `cmd/liwenfuel/moon.pkg` 的 `targets` 映射里显式声明为 `[ "native" ]`，否则非 native 目标会按默认包含该文件并推断出跨目标失败。

## 2026-12-09 修正

此前有 5 个文件未声明：`gc_check_cost.mbt`、`gc_check_type.mbt`、`gc_type_check.mbt`、`v8_exec_embed.mbt`、`v8_script.mbt`。本轮把它们加入 `targets`，文件数从 40 个声明补齐到 45 个，与磁盘上的 45 个 `.mbt` 双向一致。

修正前后，从仓库根运行工作区级检查：

| 目标 | 修正前错误数 | 修正后错误数 | 修正后唯一错误 |
| --- | --- | --- | --- |
| `wasm` | 12 | 1 | `[4067]` `Executable packages must define a fn main entry point.` |
| `wasm-gc` | 15 | 1 | 同上 |
| `js` | 15 | 1 | 同上 |
| `native`（`cmd/liwenfuel`） | 0 | 0 | 无 |

计数口径是 `moon check --target <t>` 输出中匹配 `^Error: \[` 的行数；上述 2026-12-09 的数值在 `moon 0.1.20261126 (ccd306a 2026-11-26)` 上实测。

2026-12-11 工具链升级到 `moon 0.1.20261207 (454d7df 2026-12-07)` / `moonc v1.0.0-rc2+ca74ebe6d` 后，`[4067]` 的正文由 `Missing main function in the main package.` 改为 `Executable packages must define a fn main entry point.`；错误码、每个目标的错误数和包级边界都不变，`script/declaration_test.py` 同时接受两种正文。

## 剩余错误的边界

`[4067]` 不是遗漏的声明，而是包级事实：`pkgtype(kind: "executable")` 要求存在 `fn main`，而 `main.mbt` 本身仅在 native 编译。把 `main.mbt` 放开到非 native 会带入 47 个跨目标错误；给 `pkgtype` 增加 `targets` 过滤不会改变判定。项目门禁因此按包级范围检查：库包在四个后端检查，CLI 只在 native 检查。

## 复现

```sh
moon check --target wasm
moon check --target wasm-gc
moon check --target js
moon check --target native --deny-warn cmd/liwenfuel
python3 script/declaration_test.py
```

`script/declaration_test.py` 校验 45 个文件的双向映射、三条非 native 检查各自只有一条 `[4067]` 且在 `moon.pkg` 的 `pkgtype` 行、以及 native CLI 检查通过。它已加入 `script/check.sh` 的两个 assurance 循环。
