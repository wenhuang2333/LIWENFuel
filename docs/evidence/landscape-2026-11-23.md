# 生态基线与防撞车

初稿日期为 2026-11-23；2026-11-29 按官方 Mooncakes 页面和 FuelGuard 官方 README
复核并修订。矩阵区分“有公开实现”“据我们所知”和“未复核”，不使用“生态唯一”等表述。

## 基线矩阵

| 项目 | 类型 | 指令级 fuel | 输入 / 引擎关系 | 验证能力 | 静态上界 |
| --- | --- | --- | --- | --- | --- |
| wasm5（官方） | 解释器 | 无内置指令 fuel | 自身运行时 | — | — |
| wasmoon | JIT + 解释器 | `ResourceBudget`（逻辑预算，非指令级） | 绑定自身 | 无独立计量验证器（历史调研） | 无（历史调研） |
| capwasm / aegisrun / moonjail | 沙箱宿主 | 多数无 | 宿主策略 | 无独立计量验证器（历史调研） | 无（历史调研） |
| moonwasm-fuelguard 0.2.1 / 0.2.2 | 构建期 Wasm 插桩与资源防护 | 有，Fuel v2 weighted spans | 可直接处理 `moon build --target wasm` 模块；宿主无需 fuel API | 可验证交付 Wasm 与报告对；不是 LIWENFuel 的原始模块擦除比较 | 未在官方 README 中声称 |
| Rust `wasm-instrument` | 注入式 gas 计量 | 有 | 引擎无关模块变换 | 据我们所知无随附独立验证器 | 据我们所知无 |
| **LIWENFuel** | 模块变换 + 独立验证 + 分析 | 有，`cost-v1` | 引擎无关 Core Wasm 子集 | `original-bound`、擦除等价、规则身份重算 | 有（受限类与条件式） |

## 与 FuelGuard 的关系

官方 README 明确说明 FuelGuard 可对普通 MoonBit Wasm 构建模块插桩，提供 Fuel、
memory/table growth、stack units 和 call depth 防护；Fuel v2 使用加权 span 与动态
成本，并可验证交付模块和报告对。因此不能把它描述为“仅源码路径”或“没有验证”。

LIWENFuel 的差异化放在同一输入上的原始模块绑定、独立擦除比较、完整规则摘要、
条件预算契约和跨运行时观测分层。两者可以互补；本规划没有完成共同环境下的适配
对照，不比较绝对 Fuel 数值，也不做缺共同环境的性能排名。

## 与其他项目的边界

- **wasmoon ResourceBudget**：历史文档将其描述为运行时内部逻辑预算；LIWENFuel 在
  引擎外做指令级计量，二者可叠加。当前未重新复核 wasmoon 源码。
- **wasm-instrument**：思路同源；据我们所知它不随附 LIWENFuel 这种原始模块绑定
  验证器。当前未重新复核其最新发行版。
- **Fuel 不是统一资源度量**：不把 Fuel 写成 CPU 时间、内存或 I/O 的替代。

## 复核来源与状态

- Mooncakes 包页确认 `moonwasm-fuelguard@0.2.1` 为 Apache-2.0，描述为 MoonBit
  WebAssembly 构建期 fuel 计量与资源防护；页面显示最新版为 0.2.2。
  <https://mooncakes.io/docs/Atman-Angle/moonwasm-fuelguard%400.2.1>
- FuelGuard 官方 README（2026-11-29 读取，默认分支 `main`）确认 Wasm 二进制输入、
  Fuel v2 weighted spans、交付模块/报告验证和不支持特性清单。
  <https://github.com/Atman-Angle/moonwasm-fuelguard>
- capwasm、aegisrun、moonjail、wasmoon 与 wasm-instrument 保留 DOC-02 的历史调研
  标记，未在本轮逐行复核；提交前如需更新结论，必须另留复核日期与来源。
- FuelGuard 作者共同审阅尚未发生；不把本矩阵写成合作或采用成果。
