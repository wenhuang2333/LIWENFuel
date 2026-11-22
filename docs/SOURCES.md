# 参考来源与合规声明

LIWENFuel **未复制任何第三方源代码**。下表列出设计参考、测试数据来源与许可。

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

## 第三方依赖

运行时依赖仅 `moonbitlang/core`（核心库）。引擎测试经 `LIWENFUEL_WASM5`
调用外部 wasm5 CLI，不把其代码包含进本项目产物。

## 声明

本项目按 Apache-2.0 发布，见仓库根目录 `LICENSE`。
