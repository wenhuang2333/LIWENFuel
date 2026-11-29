# LIWENFuel 一页项目说明

| 项 | 内容 |
| --- | --- |
| 项目名称 | LIWENFuel——引擎无关、可独立验证的 Wasm 计量基础设施 |
| 参赛者 / 队伍 | 待负责人确认姓名、人数与 GitHub ID；当前附件未提供 |
| 仓库地址 | https://github.com/wenhuang2333/LIWENFuel |
| 开发语言与许可 | MoonBit；Apache-2.0 |
| 方向 | 开发者工具 / WebAssembly 基础设施 / 安全执行 |
| 是否移植 | 否；第三方来源与许可见 `docs/SOURCES.md` |
| 简介 | LIWENFuel 对 Core Wasm 做静态成本分析、二进制插桩、独立验证和跨运行时一致性检验。证书绑定原始模块与完整成本规则，CI 可按显式预算阻断超限模块。 |
| 核心功能 | Analyze、Meter、Verify、Conform 已形成候选链路；Component / Wasm-GC 明确拒绝；Studio 未纳入 |
| 与社区项目的关系 | FuelGuard 已支持 Wasm 二进制插桩、Fuel v2 span 与制品报告验证；LIWENFuel 侧重原始模块绑定、独立重算、规则身份、条件上界和跨运行时核对，二者分层互补 |
| 验证方式 | `script/check.sh`、`docs/evidence/check-summary.md`、`evidence-manifest.json`、五个演示和独立复现指南 |
| 范围与未完成事项 | 公开发布身份、真实外部采用和 FuelGuard 作者共同审阅尚未完成；不支持特性按 `LF-E002` 拒绝，不宣称 GC / Component 支持 |
| 当前交付状态 | 候选工作树正在复测；尚未提交、打新标签或发布，不能作为唯一 SHA 的正式参赛版本 |

正式提交前，负责人必须补齐参赛者信息、报名凭据、发布提交、公开安装回显和外部
复现链接。缺任一项时保留“候选”状态，不把本地测试写成外部验收。
