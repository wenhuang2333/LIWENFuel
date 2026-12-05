# 示例

## add.wasm（手写 WAT）

`add.wat` 是源码，`add.wasm` 是已编译的 39 字节模块，导出一个
`run: () -> i32`，返回 3。

需要重新生成二进制时（WABT）：

```sh
wat2wasm add.wat -o add.wasm
```

插桩、验证和静态上界的完整命令见仓库根目录 `README.mbt.md` 的“快速开始”。

## moonbit_add（真实 MoonBit 工程）

`moonbit_add/` 是一个独立的 MoonBit 模块，`lib` 包以
`pkgtype(kind: "foreign_library")` 和 `#export_name("add3")` 直接产出
`lib.wasm`，不依赖 WASI。`moonbit_add/run.sh` 依次完成构建、分析、静态上界、
插桩、验证和在 V8 上执行，并断言返回值 6、实际燃料 7 等于静态上界。

```sh
sh examples/moonbit_add/run.sh
```

没有 `node` 时执行步骤会明确标为 `not executed`。
