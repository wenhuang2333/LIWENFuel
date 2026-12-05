# 产品定位

LIWENFuel 是面向 MoonBit 与通用 WebAssembly 生态的可验证执行成本计量基础设施。
它回答三个问题：

1. 一个 Wasm 模块的最坏执行成本是多少（Analyze）；
2. 插桩后的模块还能不能被独立验证为“只增加了计量”（Meter + Verify）；
3. 同一模块在不同运行时上的语义、燃料与 trap 是否一致（Conform）。

## 能力边界

| 能力 | 已实现 | 不承诺 |
| --- | --- | --- |
| Analyze | 无条件上界、条件上界（参数区间）、拒绝原因与调用链 | 对不可证明的程序给伪估算 |
| Meter | 分段预扣费、`cost-v1`、严格与 bounded-lazy 两种检查策略 | 把 Fuel 当作 CPU 时间/内存/IO 的统一替代 |
| Verify | V1–V4、原始模块绑定、规则摘要重算、证书校验 | 替代 Wasm 类型检查器或沙箱 |
| Conform | V8 同实例、wasm5 进程适配器、C0–C4 分级矩阵 | 对不可比观测凑成通过 |

## 与 MoonWasm FuelGuard 的关系

FuelGuard 侧重 MoonBit Wasm 构建期资源防护；LIWENFuel 侧重二进制级计量、
原始模块绑定、规则身份重算、静态成本契约和跨运行时验证。两者可以分层互补，
本项目不声称生态中没有同类工具。

## 已知限制

见 `README.mbt.md` 的“已知边界”与 `docs/evidence/check-summary.md` 的“未执行项”。
