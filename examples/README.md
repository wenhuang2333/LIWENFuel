# 最小示例

`add.wat` 是源码，`add.wasm` 是已编译的 39 字节模块，导出一个
`run: () -> i32`，返回 3。

需要重新生成二进制时（WABT）：

```sh
wat2wasm add.wat -o add.wasm
```

插桩、验证和静态上界的完整命令见仓库根目录 `README.mbt.md` 的“快速开始”。
