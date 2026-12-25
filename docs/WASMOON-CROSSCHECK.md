# wasmoon 第二运行时差分

`script/wasmoon_crosscheck_test.py` 把 `gc-restricted-2` 向量包同时放到 V8 与
[`Milky2018/wasmoon`](https://github.com/Milky2018/wasmoon) 上执行。V8 由
`liwenfuel gc-run` 提供燃料账本；wasmoon 提供第二个 Wasm-GC 运行时的语义观测：
stdout、正常完成与 Trap 分类。

这不是第二份燃料账本。wasmoon CLI 不暴露 Fuel 计数，因此账本比较仍只在 V8 内
（original 与 metered 的结果一致、`charged` 由插桩片段记录）。wasmoon 的作用是
排除“只有 V8 能跑”的语义偏差，并为 Component Model 制品提供独立的
解析、校验与调用。

## 安装

```sh
moon install Milky2018/wasmoon/cmd/wasmoon@0.22.0 --bin "$PWD/temp/wasmoon_bin"
export LIWENFUEL_WASMOON="$PWD/temp/wasmoon_bin/wasmoon"
```

wasmoon 是外部工具，不进入 `moon.mod` 依赖，也不参与发布身份。未安装时脚本与
门禁返回 77（not executed），不影响核心门禁。

## 运行

```sh
python3 script/wasmoon_crosscheck_test.py
python3 script/wasmoon_crosscheck_test.py --json
python3 script/wasmoon_crosscheck_test.py --out docs/evidence/wasmoon-crosscheck.txt
```

工具路径来自 `--cli` / `--wasmoon` 或 `LIWENFUEL_WASMOON`，缺省为
`_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe` 与 `PATH` 中的 `wasmoon`。

## 覆盖矩阵

`docs/vectors/gc/vector-pack-v2.json` 的 11 个案例，加上脚本内置的无环分支与
无环直接调用夹具，共 13 个：9 个执行并在两个引擎上一致，4 个按原因跳过。

| 案例 | 结果 | 说明 |
| --- | --- | --- |
| `probe` | agree (text) | 两行 stdout `5`、`6`；V8 charged 615 |
| `corpus` | agree (text) | 两行 stdout `8`、`2`；V8 charged 815 |
| `resolved-array-new` | agree (text) | `5`；charged 11 |
| `resolved-zero` | agree (text) | `0`；charged 6 |
| `resolved-fixed` | agree (typed-ref) | V8 结果为 null，wasmoon 打印 `array:0` |
| `unresolved-new` | agree (text) | 传参 `0`；charged 6 |
| `ref-i31` | agree (typed-ref) | V8 `5`，wasmoon 打印 `i31:5`，数值一致 |
| `resolved-fill` | skipped | 形参是 `(ref $a)`，CLI 无法从 JSON 构造 GC 引用 |
| `unresolved-copy` | skipped | 三个形参均为 GC 引用 |
| `negative-length` | skipped | `gc-instrument` 按 `LF-E002` 拒绝负长度预扣 |
| `no-gc` | skipped | 准入状态 `not-gc` |

## 组件制品

`examples/component/moonbit-add.component.wasm` 由真实 MoonBit `wasm-gc` 产物
（`examples/moonbit_add` 的 `add3`）经 `wasm-tools component embed` 与
`component new` 生成，不是手写字节。`examples/component/build.sh` 可重建：

```sh
WASM_TOOLS=wasm-tools sh examples/component/build.sh
```

当前制品 499 字节，sha256
`ed5c0ffff64f988480f77fc1b5af497548f45161ce2f1ee4956d104dc1425447`。差分脚本检查：

- `wasmoon component --validate` 输出 `component validated ok`；
- `wasmoon component --invoke add3 --arg 1 --arg 2 --arg 3` 返回 `[6]`。

这证明制品是 wasmoon 能解析并执行的合法 Component，但不替代 LIWENFuel 的组件图
检查；`component-inspect` 解析外层图（Core 模块、实例连线、alias、canon 选项与
导出），`component-receipt` 仍只校验 8 字节头并绑定摘要。

## 解释器与 JIT

差分固定使用 `wasmoon run --no-jit`（`wasmoon 0.22.0`）。同一批 GC 模块在 JIT 路径报
`Function '_start' not found in JIT module`（`probe`、`corpus`），而解释器输出
正确。该差异作为上游反馈记录，不改变本仓库的计量语义；等 wasmoon JIT 支持这些
GC 产物后，可在脚本中去掉 `--no-jit` 再跑同一矩阵。

`wasmoon 0.27.0` 移除了 `--no-jit`（改为 `--engine interp`）与内置
`spectest.print_char` 导入：`script/wasmoon_crosscheck_test.py` 会按 `wasmoon run --help`
自动选择 `--engine interp` 或 `--no-jit`，因此在 `0.27.0` 上 `7/9` 执行案例一致且组件校验/调用通过，
仅 `probe`/`corpus` 因缺 `spectest.print_char` 未完成（完整 `9/9` 仍需 `0.22.0`）。
`src/engine/wasmoon.mbt:92` 仍保留 `--no-jit` 以兼容 `0.22.0` 调用方。

## 退出码

- 0：所有执行案例一致，组件校验与调用通过；
- 1：任一案例不一致，或组件校验/调用失败；
- 77：CLI 或 wasmoon 不可用，未执行。

## `src/engine` 适配器（0.4.0 M3.2）

`src/engine/wasmoon.mbt` 提供 `WasmoonEngine`：`invoke` 以
`wasmoon run --no-jit <module> --invoke <export> --arg ...` 执行，语义结果来自
stdout；`invoke_classified` 在非零退出或 `Error:` 输出时返回
`UnclassifiedTrap`。适配器能力声明为
`wasmoon-process-per-call`：`same_instance_execution`、`pre_execution_budget`、
`post_execution_ledger`、`trap_classification`、`memory_limit` 与
`wall_clock_limit` 全为假，与 `capabilities` 命令输出的
`wasmoon_capabilities` 一致。CLI 在设置 `LIWENFUEL_WASMOON` 时把
`wasmoon` 加入 `engines` 列表；跨运行时差分仍由本文件描述的脚本完成，
`WasmoonEngine` 不提供第二份燃料账本。

## 门禁与发布资产的运行时边界

LIA 的 `examples/lia/public-vectors.json` 会把 `capabilities` 观测到的适配器和
引擎原样记录进发布资产。设置 `LIWENFUEL_WASMOON` 会让该文件多出 wasmoon 引擎，
从而在门禁的 release-assets/provenance 阶段留下未提交改动。CI 与发布门禁因此
不设置该变量：`check.sh` 记录 `wasmoon-engine: not executed`，wasmoon 对接由
`script/wasmoon_crosscheck_test.py` 单独验证并写入独立证据。需要在本机重跑
wasmoon 差分时，先提交该脚本生成的向量，再运行门禁，避免把本地运行时差异带入
发布 statement。
