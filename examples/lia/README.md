# LIA 0.1 参考适配器与公开向量

`lia_adapter.py` 把 LIWENFuel 的实际 CLI 报告与基于 `wasm-tools dump` 的 ric-v0
静态指令计数器映射到同一份 Manifest。它记录每个外部命令的状态、退出码、stderr、
原始 stdout 和未修改的 JSON 报告；内部故障、缺字段或 JSON 畸形均 fail-closed。

```sh
python3 examples/lia/lia_adapter.py --module examples/add.wasm \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --wasm-tools temp/tools/cargo-bin/bin/wasm-tools \
  --out /tmp/lia.json --export /tmp/lia-raw \
  --bound-export run --invoke run --fuel 100
```

Manifest Schema 是 `docs/schema/lia-manifest.schema.json`，Cost Model Metadata 的独立定义是
`$defs.costModelMetadata`。退出码 0 表示完整报告，2 表示 Unbounded/不支持，3 表示 verify
拒绝，20 表示燃料耗尽，21/22 表示 trap，70 表示内部错误；预期非零结果也会写出诚实报告。

`build_report.py` 生成并运行 add、memory.fill、loop、trap 四个向量族，输出：

- `public-vectors.json`：7 个案例的完整 Manifest、原始命令输出和逐维度结论；
- `public-vectors.md`：覆盖、动态成本、循环边界、异常路径、验证和限制汇总；
- `vectors/*.wasm`：确定性生成模块。

```sh
python3 examples/lia/build_report.py
python3 script/lia_test.py
```

RIC 不执行模块，跨工具 semantics 保持 `not-assessed`；cost-v1 Fuel 与 ric-v0 指令条数
永远不可直接比较。设计、复现命令和每向量限制见 `docs/LIA-0.1.md`。
