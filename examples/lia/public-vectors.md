# LIA 0.1 公开向量实测汇总

本文件由 `examples/lia/build_report.py` 调用真实 CLI 与 wasm-tools 生成；每个案例的完整 Manifest、原始 stdout/stderr、退出码和未修改的 CLI JSON 报告见 `examples/lia/public-vectors.json`。

实测分母：4 个向量族、7 个案例、7 份通过 Schema 的 Manifest。

## 向量来源与字节身份

| 向量 | 来源 | 生成物 | 字节 | SHA-256 |
 --- | --- | --- | ---: | --- |
| `add` | examples/add.wasm | `examples/add.wasm` | 39 | `f647d8f693ebda29eedfdcb54da1451651a6c79d207866937cd4bb4aa61b8d18` |
| `memory.fill` | demo/gen_vectors.py::fill | `examples/lia/vectors/fill.wasm` | 51 | `9eaee64f03152d3cd3c19c5ef742ba63e6794d4ce6c35c5bfc5920a6c5641984` |
| `loop` | demo/gen_vectors.py::loop | `examples/lia/vectors/loop.wasm` | 41 | `2e45e8f775cfe3fd8bffb43879f8b61843df68edac8b9e38db191fcf0d448262` |
| `trap` | examples/lia/build_report.py::trap_module | `examples/lia/vectors/trap.wasm` | 37 | `3d02ed928cb526a2d05bc5675f29c349a3344be8e59c58d64203e009d0818900` |

WAT 是生成字节的可读来源；`fill.wasm` 与 `loop.wasm` 直接复用 `demo/gen_vectors.py`，`trap.wasm` 由 `build_report.py::trap_module` 确定性生成。

## 逐案例观测

| 向量/案例 | 参数；预算 | 计量覆盖 | 动态成本/上界 | 循环边界 | 异常路径 | 验证 | adapter 退出 |
 | --- | --- | --- | --- | --- | --- | ---: |
| `add/add` | 无参数；100 | LF opcodes=209, funcs=1, points=1, dyn(grow/bulk8/bulk1)=0/0/0; RIC instructions=4 | Bounded(3)；实测 3 | 不适用 | original=completed；metered=completed；semantically-identical | LF original-bound ok=True；RIC binary-validation ok=True | 0 |
| `memory.fill/fill-n0` | 0；1000 | LF opcodes=209, funcs=1, points=1, dyn(grow/bulk8/bulk1)=0/1/0; RIC instructions=6 | (14 + ceil_div(n0, 8))；实测 14 | 不适用 | original=completed；metered=completed；semantically-identical | LF original-bound ok=True；RIC binary-validation ok=True | 0 |
| `memory.fill/fill-n8` | 8；1000 | LF opcodes=209, funcs=1, points=1, dyn(grow/bulk8/bulk1)=0/1/0; RIC instructions=6 | (14 + ceil_div(n0, 8))；实测 15 | 不适用 | original=completed；metered=completed；semantically-identical | LF original-bound ok=True；RIC binary-validation ok=True | 0 |
| `memory.fill/fill-n9` | 9；1000 | LF opcodes=209, funcs=1, points=1, dyn(grow/bulk8/bulk1)=0/1/0; RIC instructions=6 | (14 + ceil_div(n0, 8))；实测 16 | 不适用 | original=completed；metered=completed；semantically-identical | LF original-bound ok=True；RIC binary-validation ok=True | 0 |
| `memory.fill/fill-n1024` | 1024；1000 | LF opcodes=209, funcs=1, points=1, dyn(grow/bulk8/bulk1)=0/1/0; RIC instructions=6 | (14 + ceil_div(n0, 8))；实测 142 | 不适用 | original=completed；metered=completed；semantically-identical | LF original-bound ok=True；RIC binary-validation ok=True | 0 |
| `loop/loop-budget-20` | 无参数；20 | LF opcodes=209, funcs=1, points=2, dyn(grow/bulk8/bulk1)=0/0/0; RIC instructions=5 | Unbounded(Loop)；实测 22 | Unbounded(Loop)；预算 20，用量 22，余额 -2，fuel_exhausted | original=未测；metered=fuel_exhausted；not-assessed | LF original-bound ok=True；RIC binary-validation ok=True | 20 |
| `trap/unreachable` | 无参数；100 | LF opcodes=209, funcs=1, points=1, dyn(grow/bulk8/bulk1)=0/0/0; RIC instructions=3 | Bounded(1)；实测 1 | 不适用 | original=unclassified_trap；metered=guest_trap；semantically-identical | LF original-bound ok=True；RIC binary-validation ok=True | 22 |

## 四级结论

| 向量/案例 | format | module identity | rule identity | semantics | fuel values |
 | --- | --- | --- | --- | --- |
| `add/add` | `parseable` | `identical` | `different` | `not-assessed` | `not-comparable` |
| `memory.fill/fill-n0` | `parseable` | `identical` | `different` | `not-assessed` | `not-comparable` |
| `memory.fill/fill-n8` | `parseable` | `identical` | `different` | `not-assessed` | `not-comparable` |
| `memory.fill/fill-n9` | `parseable` | `identical` | `different` | `not-assessed` | `not-comparable` |
| `memory.fill/fill-n1024` | `parseable` | `identical` | `different` | `not-assessed` | `not-comparable` |
| `loop/loop-budget-20` | `parseable` | `identical` | `different` | `not-assessed` | `not-comparable` |
| `trap/unreachable` | `parseable` | `identical` | `different` | `not-assessed` | `not-comparable` |

## 边界

- RIC 只做静态指令计数与二进制验证，不执行模块；跨工具 `semantics` 保持 `not-assessed`。
- 公开向量固定 V8 子环境，不把可选 wasm5 引擎发现写入版本化报告。
- `execution.instrumentation_semantics` 只比较同一向量原始模块与插桩模块的实际返回、trap 和耗尽结果。
- cost-v1 的 Fuel 与 ric-v0 的指令条数单位不同，`fuel_values` 永远 `not-comparable`。
- 循环案例只执行插桩模块；预算 20 是调用前写入值，实测用量 22 保留分段预扣造成的超支。
- 异常路径使用核心 Wasm `unreachable`；spec 仍把 exception handling 列为不支持。
- 邀请外部工具作者审阅向量尚未完成，本报告不是合作或第三方采纳成果。

## 复现

```sh
python3 examples/lia/build_report.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --wasm-tools temp/tools/cargo-bin/bin/wasm-tools
python3 script/lia_test.py
```
