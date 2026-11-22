# FR-07 动态成本边界证据

用 wasm5 引擎实测 `memory.grow(Δ)` 的扣费是否恰为 `200 + 8192×Δ`（LFS-1 §4.5 K6）。

## 测试模块

`run() -> i32 { i32.const 1 ; memory.grow 0 }`，`Δ = 1`。

分段静态成本：`i32.const 1` = 1。动态成本：`200 + 8192×1 = 8392`。
总扣费应为 `1 + 8392 = 8393`。

## 结果（`$W5 grow.wasm --invoke run`）

| `--start-fuel` | 结果 |
| --- | --- |
| 8393 | `1`（成功，`memory.grow` 返回新页数 1） |
| 8392 | trap（`Unreachable`，即 `F_EXHAUST`） |

复现：

```sh
BIN=_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
$BIN instrument grow.wasm -o grow_f8393.wasm --start-fuel 8393
$BIN instrument grow.wasm -o grow_f8392.wasm --start-fuel 8392
$W5 grow_f8393.wasm --invoke run   # 1
$W5 grow_f8392.wasm --invoke run   # trap
```

结论：扣费量精确等于 `200 + 8192×Δ + 静态成本`，与 LFS-1 公式一致。
