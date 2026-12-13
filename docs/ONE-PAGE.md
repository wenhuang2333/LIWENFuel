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
| 核心功能 | Analyze、Meter、Verify、Conform 已形成候选链路；Wasm-GC 提供解码准入、成本/计划/插桩/运行期差分与无循环静态上界（直线、无环分支与无环直接调用图），Component 提供外层图读取与字段差异；Core 模块入口仍对二者 fail-closed；Studio 未纳入 |
| 与社区项目的关系 | FuelGuard 已支持 Wasm 二进制插桩、Fuel v2 span 与制品报告验证；LIWENFuel 侧重原始模块绑定、独立重算、规则身份、条件上界和跨运行时核对，二者分层互补 |
| 验证方式 | `script/check.sh`、`docs/evidence/check-summary.md`、`evidence-manifest.json`、发布资产的 in-toto/SLSA statement 与签名复核、30 秒四幕汇总演示（`demo/00-killer-30s.sh`）与七个分项演示、独立复现指南 |
| 范围与未完成事项 | 真实外部采用和 FuelGuard 作者共同审阅尚未完成；Wasm-GC 只覆盖 `gc-restricted-2` 无循环导出的静态上界（含无环分支与无环直接调用图），循环、间接/导入调用与递归仍无上界，Component 只比较外层图；`0.4.0` 起发布 provenance 由 cosign keyless 工作流签名，v0.3.0 及以前为本地 OpenSSH Ed25519；`v0.4.0` 已发布，当前树含赛前安全加固待切新标签，见 `docs/RELEASE-INDEX.md` |
| 当前交付状态 | `0.4.0` 已发布到 Mooncakes 与 GitHub Release（`docs/evidence/consumer-install.json`）；当前工作树在此之后补充了安全加固与演示更新，实时状态见 `docs/evidence/release-identity.json` |

正式提交前，负责人必须补齐参赛者信息、报名凭据、赛事群昵称和外部复现链接。
本地测试通过不替代外部验收，缺少报名凭据时不写成正式提交。
