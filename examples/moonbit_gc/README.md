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

## 业务级覆盖夹具（0.4.0 M3.1）

`business/` 下的 5 个包是复杂业务形状的真实 MoonBit `wasm-gc` 程序：

| 包 | 覆盖 |
| --- | --- |
| `business/business_map` | `Map[String, Int]` 词频统计与字符串散列 |
| `business/business_enum` | 带载荷 enum 与模式匹配分派 |
| `business/business_closure` | 闭包捕获与 `Array::map` |
| `business/business_string` | 字符串长度、索引与字符比较 |
| `business/business_nested` | struct 数组、嵌套字符串数组与聚合 |

`business/*.wasm` 是已检入的规范化产物；`const_expr.wasm` 是由
`const_expr.wat` 生成的 GC 常量表达式夹具（`struct.new` /
`array.new_fixed` 全局初始化器、具体引用类型的表与元素段）。

重新生成：

```sh
sh examples/moonbit_gc/build_business.sh
python3 script/gc_business_corpus_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

生成脚本用 `wasm-tools print` 后接 `wasm-tools parse` 规范化 MoonBit
产物；擦除逐字节等价依赖该规范化步骤，非规范编码仍被 `gc-instrument`
以 `module encoding is not canonical` 拒绝。
