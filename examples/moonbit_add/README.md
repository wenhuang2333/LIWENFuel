# 真实 MoonBit 示例：add3

`lib/lib.mbt` 是一个普通 MoonBit 函数，通过 `#export_name("add3")` 导出为
Wasm 名字。包类型为 `foreign_library`，因此 `moon build --target wasm lib`
直接产出 `lib.wasm`，不需要 WASI 或 JS 胶水代码。

```sh
# 1. 在仓库根目录构建 CLI
moon build --target native cmd/liwenfuel

# 2. 跑完整链路
sh examples/moonbit_add/run.sh
```

预期输出要点：

```
== static bound for add3 (3 + 4 + 0 implicit ops) ==
  add3: Bounded(7)
== instrument + verify ==
  ok: ...
== execute on V8 with a 100-fuel budget ==
  "fuel_used": 7,
  "result": "6"
  ok: result 6, fuel used 7 = static bound
```

`add3(1,2,3)` 的实际燃料消耗等于静态上界 7，说明这条路径上静态分析与
运行时计费一致。没有 `node` 时执行步骤记为 `not executed`，不会被当成通过。
