# LIA 0.1 参考适配器

`lia_adapter.py` 把 LIWENFuel 的报告与一个基于 `wasm-tools dump` 的参考指令
计数器映射到同一份 Manifest，并逐维度给出 `parseable` / `rule-identical` /
`semantically-identical` / `comparable` 结论。设计与边界见 `docs/LIA-0.1.md`。

```sh
python3 examples/lia/lia_adapter.py --module examples/add.wasm \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --wasm-tools temp/tools/cargo-bin/bin/wasm-tools \
  --out /tmp/lia.json
```
