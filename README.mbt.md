# LIWENFuel

> 把 Wasm 的燃料计量从“某个运行时的内部机制”，变成一份有规格、可移植、
> 能被第三方验算的“模块变换 + 验证器 + 静态上界分析”，用纯 MoonBit 实现。

LIWENFuel 是引擎无关（engine-agnostic）的 WebAssembly 指令级燃料计量内核。
它输出标准 Wasm 模块，不要求引擎提供任何计量钩子；同一模块在 wasm5、
wasmoon、V8、Wasmtime 上燃料读数一致。

- **引擎无关**：输出标准 Wasm，计量以可变全局 + 内联片段实现，不新增 import。
- **可独立验证**：验证器只依赖解码器与成本表，用擦除等价证明“去掉计量代码后
  恰好得到原模块”，且每条被执行的指令都被预先计费。
- **可静态求上界**：对无循环、无递归、无间接调用的导出函数给出可证明的最坏燃料。
- **规格化**：LFS-1 把成本模型、ABI、语义与验证规则写成规格（见 `docs/LFS-1.md`）。

## 快速开始

```sh
moon build cmd/liwenfuel --target native
BIN=_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe

$BIN instrument plugin.wasm -o plugin.metered.wasm --report report.json
$BIN verify plugin.metered.wasm --original plugin.wasm
$BIN bound plugin.wasm --export run
$BIN inspect plugin.metered.wasm
$BIN cost-table
```

在真实引擎上执行（任选其一）：

```sh
export LIWENFUEL_WASM5=/path/to/wasm5
$BIN run plugin.metered.wasm --invoke run --fuel 1000000
```

宿主侧的使用约定：每次调用导出函数前先 `__lf_fuel_set(budget)`；
调用返回后用 `budget − __lf_fuel_get()` 读取实际消耗；捕获 trap 后读
`__lf_status`，为 1 即耗尽，并丢弃该实例。

## 子命令

| 子命令 | 用途 |
| --- | --- |
| `instrument` | 注入计量，输出插桩模块与 JSON 报告 |
| `verify` | 独立验证；给定原模块时做完整擦除等价 |
| `inspect` | 解码并报告结构、分段与成本分布 |
| `cost-table` | 打印成本表与 `rule_id` |
| `bound` | 静态最坏燃料上界 |
| `run` | 经引擎适配器执行 |
| `conform` | 运行一致性向量 |

## 现状与证据

核心库（`wasm`、`cost`、`plan`、`instrument`、`verify`、`cert`）在
`wasm`、`wasm-gc`、`js`、`native` 四后端通过测试；CLI 与引擎适配器限 native。

可复现的数字由 `script/check.sh` 生成，证据在 `docs/evidence/`。
