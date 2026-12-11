# LIWENFuel

[![CI](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/ci.yml/badge.svg)](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/ci.yml)

引擎无关的 WebAssembly 指令级燃料计量内核，用纯 MoonBit 实现。它输出标准 Wasm
模块，不要求运行时提供计量钩子；插桩结果可以被独立验证，可界导出函数有可复算的
静态最坏燃料上界。

## 能做什么

- **可移植插桩**：计量以可变全局和内联片段实现，不新增 import；同一插桩模块在
  wasm5、V8 和 wasmoon 上执行。
- **可独立验算**：验证器只依赖解码器与成本表，用擦除等价检查“去掉计量代码后恰好
  还原原模块”，并检查每条被执行的指令都已预先计费。
- **可静态上界**：`bound` 对无循环的导出给出最坏燃料；`gc-bound` 覆盖直线型、
  无环分支和无环直接调用图，执行前即可核对预算。
- **可携带证据**：覆盖证明、运行期收据、身份清单与 JSON Schema 都有独立检查和
  重放脚本；GC 与 Component 路径按实验原型标注边界。

## 五分钟路径

从源码构建并运行七个评审演示：

```sh
MOON_HOME="$PWD/_build/moonbit" sh script/install_moonbit.sh
export PATH="$PWD/_build/moonbit/bin:$PATH"
moon update
sh script/build_wasm5.sh
export LIWENFUEL_WASM5="$PWD/_build/wasm5/wasm5"
moon build --target native cmd/liwenfuel
sh script/demo.sh
```

完整 Gate（四后端、集成、Schema、变异、语料、外部 Validator、wasm5/V8/wasmoon
差分与演示）见 [`README.mbt.md`](README.mbt.md#完整门禁) 与
[`docs/REPRODUCIBILITY.md`](docs/REPRODUCIBILITY.md)。当次数字以
[`docs/evidence/check-summary.md`](docs/evidence/check-summary.md) 为准。

最小 CLI 用法：

```sh
BIN=_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
$BIN bound examples/add.wasm
$BIN instrument examples/add.wasm -o /tmp/add.metered.wasm
$BIN verify /tmp/add.metered.wasm --original examples/add.wasm
```

库入口是 `zhanshishan/liwenfuel/src/liwenfuel`，只接收和返回 `Bytes` 与结构化类型：

```moonbit
let report = @liwenfuel.bound(module_bytes)
let metered = @liwenfuel.instrument_default(module_bytes)
let check = @liwenfuel.verify(metered.bytes, original=module_bytes)
```

[`examples/facade_consumer/`](examples/facade_consumer/) 是一个独立 MoonBit 模块，
只导入门面包即可完成上界、插桩、验证与身份清单读取；运行
`sh examples/facade_consumer/run.sh` 查看输出。

## 证据入口

| 入口 | 内容 |
| --- | --- |
| [`docs/ONE-PAGE.md`](docs/ONE-PAGE.md) | 一页项目说明与差异化定位 |
| [`docs/TECHNICAL-CONTRIBUTIONS.md`](docs/TECHNICAL-CONTRIBUTIONS.md) | 技术贡献与可复算数字 |
| [`docs/LFS-1.md`](docs/LFS-1.md) | 成本模型、ABI 与验证规则 |
| [`docs/evidence/check-summary.md`](docs/evidence/check-summary.md) | 当次 Gate 摘要与全部检查计数 |
| [`docs/evidence/evidence-manifest.json`](docs/evidence/evidence-manifest.json) | 证据清单与源码身份 |
| [`docs/PROVENANCE.md`](docs/PROVENANCE.md) | 发布资产的 in-toto/SLSA statement 与签名复核 |
| [`docs/evidence/demos.txt`](docs/evidence/demos.txt) | 七个演示的实际输出 |
| [`docs/MWCBS.md`](docs/MWCBS.md) | 38 条真实语料的七维证据 |
| [`docs/WASMOON-CROSSCHECK.md`](docs/WASMOON-CROSSCHECK.md) | V8 与 wasmoon 的 GC/Component 差分 |
| [`docs/SUBMISSION.md`](docs/SUBMISSION.md) | 发布、证据与参赛交接状态 |

## 仓库结构

| 路径 | 用途 |
| --- | --- |
| `cmd/liwenfuel/` | native CLI 与 50 个子命令 |
| `src/` | 20 个库包：解码、成本、插桩、验证、证明、身份、GC、Component 等 |
| `docs/` | 规格、架构、ADR、Schema、证据与评审入口 |
| `demo/` | 01–07 可执行演示与确定性向量生成器 |
| `examples/` | 真实 MoonBit 示例、组件制品、LIA 向量、独立收据检查器 |
| `script/` | Gate、差分、独立检查、发布身份与复现脚本 |
| `tests/` | 四后端集成向量 |

## 当前状态

`0.3.0` 已作为源码标签、Mooncakes 包与 GitHub Release 发布，发布身份清单由当次 Gate
证据、公开注册表安装记录和标签共同生成。独立外部仓库采用仍尚未发生，按
[`docs/SUBMISSION.md`](docs/SUBMISSION.md) 和
[`docs/evidence/release-identity.json`](docs/evidence/release-identity.json) 的原样
记录呈现，不把仓库内消费者示例写成外部采用。

## 许可

Apache-2.0，见 [`LICENSE`](LICENSE)。
