# GC 运行期收据（`gc-receipt-v1`）

`gc-run --receipt FILE` 为一次 `gc-restricted-2` 的 V8 同实例调用签发
`gc-receipt-v1`。`gc-check-receipt` 重算摘要、核对身份与模块绑定，并重跑同一次
调用后逐字段比较观测。它不改变 `receipt_ready`：24 条 `gc-cost-v2` 规则仍为
`receipt_ready=false`，收据只覆盖**这一次运行**，不声明 GC 静态上界或逐站点
预扣的可证明性。

## 签发

```sh
liwenfuel gc-instrument module.wasm --profile gc-restricted-2 -o module.metered.wasm
liwenfuel gc-run module.wasm module.metered.wasm --profile gc-restricted-2 \
  --export _start --engine v8 --receipt module.receipt.json --json
```

收据绑定：

- `gc-restricted-2`、`gc-cost-v2` 与 `gc-metering-layout-v2` 的当前摘要；
- 原件、插桩件与擦除件的 SHA-256，`erased_bytes_equal=true`，`instrument_check=verified`；
- 导出名、实参、预算、是否显式 `--fuel` 与插桩起始燃料；
- V8 引擎版本、`class`、`trapped`、`result`、`printed`、`status`、`fuel_before`、`fuel_after` 与 `charged`；
- 规范编码的 `receipt_sha256`。

样本（`examples/moonbit_gc/probe.wasm`，预算 10）：

| 字段 | 值 |
| --- | --- |
| `class` | `fuel_exhausted` |
| `result` / `printed` | `null` / `""` |
| `fuel_before` / `fuel_after` | `10` / `-21` |
| `charged` | `31` |
| `run_status` | `expected-difference` |

`fuel_after` 为负是 strict 预扣的真实超额：收据不截断它，`charged` 仍等于
`fuel_before - fuel_after`。检查器把负余额原样比较。

## 检查

```sh
liwenfuel gc-check-receipt module.receipt.json module.wasm module.metered.wasm --json
```

检查分四类，任一失败输出 `status=rejected`、退出码 3：

| 类别 | 内容 |
| --- | --- |
| `identity` | Profile、成本模型、布局 ID 与摘要等于当前构建 |
| `modules` | 原件/插桩件摘要、`instrument_check`、擦除摘要与逐字节相等 |
| `ledger` | `charged = before - after`；显式预算时 `before = budget`，否则 `before = start_fuel` |
| `replay` | `receipt_sha256` 重算一致；V8 重跑的引擎版本、分类、`result`、`printed`、状态与余额逐字段一致 |

`result` 与 `printed` 分开记录：`result` 是导出函数的返回值（无返回值为
`null`），`printed` 是打印流的原始 UTF-8 文本（无输出为空串）。二者各自参与
重放比较，打印流不再被塞进 `result`。

`script/gc_receipt_test.py` 覆盖 24 项：有效收据、确定性重签、耗尽超额、五类篡改
（`charged`、`result`、`printed`、`metered_sha256`、`receipt_sha256`）与错误插桩件。

## 独立参考检查器

`examples/reference_checker/receipt_check.py` 是只依赖 Python 标准库的第二份
实现，不导入 LIWENFuel 的任何代码。它从本规范和
`docs/schema/gc-receipt.schema.json` 重算身份常量、原件/插桩件摘要、擦除绑定、
账本算术与规范正文封口：

```sh
python3 examples/reference_checker/receipt_check.py \
  module.receipt.json module.wasm module.metered.wasm --json
```

输出 `gc-reference-receipt-check-v1`；`status=verified` 退出 0，任一字段不符
`status=rejected` 退出 3。可选 `--cost-model-sha256` 与 `--layout-sha256`
把身份摘要钉到发布清单；不给定时只核对收据内部一致性。检查器不执行 V8，
因此 `replay=not-executed`，运行期重放仍由 `gc-check-receipt` 完成，两者不能
互相替代。

`script/reference_receipt_test.py` 用真实探针收据覆盖有效收据、七类字段篡改、
额外字段、错误原件与成本模型摘要钉：24/24 通过。

## 边界

- 只支持 `gc-restricted-2` 的 V8 同实例路径；wasm5 进程级适配器没有账本，不能签发。
- 重放要求同一 V8 版本；引擎版本变化按 `replay` 失败处理，这是有意的环境绑定。
- 收据不替代 `gc-check-instrument`：后者证明插桩结构，前者证明一次运行。
- wasmoon 的语义差分在 `script/wasmoon_crosscheck_test.py`，不参与本收据的账本。
