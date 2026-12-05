# moonbit_gc（真实 MoonBit wasm-gc 工程）

`lib/` 是纯 MoonBit 源码，包含一个 GC 管理的 struct（`Point`）和数组运算；
`main/` 生成可执行模块。用 MoonBit 编译到 `wasm-gc` 后，产物会包含
struct/array 类型与 `0xFB` 指令，是 `gc-admit`、`gc-type-graph` 与
`gc-inventory` 的真实输入。

`probe.wasm` 是当前工具链的已编译产物（4053 字节，
SHA-256 `04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493`），
供集成测试作为固定字节夹具读取。它只用于 Phase A 的拒绝路径回归，不是受支持制品。

重新生成并复核：

```sh
sh examples/moonbit_gc/run.sh
```

需要 `moon` 与仓库根构建的 native CLI；`run.sh` 打印实测的模块摘要、
首个 GC 偏移、类型数、函数体数与 GC 指令数，并断言三个命令都按
`gc-restricted-0` 的 fail-closed 结论处理。
