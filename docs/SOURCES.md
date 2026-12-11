# 参考来源与合规声明

LIWENFuel 的计量、验证和静态上界实现由本项目编写。第三方实现通过 MoonBit 包依赖使用，
没有复制为 `src/` 或 `cmd/` 中的项目源码；wasm5 的隔离兼容构建只在临时目录复制依赖源码。
下表列出设计参考、测试数据来源、依赖与许可。

## 设计参考（不复制代码）

| 来源 | 使用方式 | 许可 |
| --- | --- | --- |
| Rust `wasm-instrument`（crates.io） | 注入式 gas 计量的整体思路；分段预扣费的启发 | MIT |
| Wasmtime / Wasmer / wasmi 的 fuel 语义 | “燃料为非负整数、耗尽即 trap”的语义约定 | Apache-2.0 / MIT |
| wasmoon PR #540 资源预算 | 界定差异化边界（它是运行时内部预算，不是指令级 fuel） | Apache-2.0 |
| ozgb/byte-tactics-moddable | “全局计数器 + 导出 get/set、追加式索引”的做法 | 见仓库 |
| Wasm 规范（core spec） | 指令编码、LEB128、节序 | W3C 规范，无代码许可负担 |
| FIPS 180-4 | SHA-256 算法与常量 | 美国政府公开标准 |

## 测试数据

- NIST SHA-256 测试向量：公开标准文档，非代码。
- 手工构造的 Wasm 模块测试夹具：本项目自写。
- wasm5 `test/reference_tests`：来自 `moonbitlang/wasm5@0.1.1`，用于官方套件回归。

## 第三方依赖

| 包 | 版本 | 用途 | 许可 |
| --- | --- | --- | --- |
| `moonbitlang/core` | `1.0.0-rc2+ca74ebe6d` | 锁定工具链核心库 | Apache-2.0 |
| `moonbitlang/async` | 0.22.10 | 进程、文件与标准输入输出 | Apache-2.0 |
| `moonbitlang/x` | 0.5.6 | 项目与 wasm5 使用的扩展包 | Apache-2.0 |
| `moonbitlang/wasm5` | 0.1.1 | 第二执行环境、官方测试语料与独立测试引擎 | Apache-2.0 |

依赖源码由 MoonBit 包管理器解析到 `.mooncakes/`，各包保留自己的许可。
`script/build_wasm5.sh` 生成的是独立测试 CLI，不把 wasm5 源码加入 LIWENFuel 的
`src/` 或 `cmd/`；发布 CLI 通过 `LIWENFUEL_WASM5` 调用外部引擎。

## 声明

本项目按 Apache-2.0 发布，见仓库根目录 `LICENSE`。
