# LIWENFuel 一页项目说明

| 项 | 内容 |
| --- | --- |
| 项目名称 | LIWENFuel——引擎无关、可独立验证的 Wasm 计量基础设施 |
| 参赛者 / 队伍 | 待负责人确认姓名、人数与 GitHub ID；当前附件未提供 |
| 仓库地址 | https://github.com/wenhuang2333/LIWENFuel |
| 开发语言与许可 | MoonBit；Apache-2.0 |
| 方向 | 开发者工具 / WebAssembly 基础设施 / 安全执行 |
| 是否移植 | 否；第三方来源与许可见 `docs/SOURCES.md` |
| 简介 | LIWENFuel（`LFS-1` & `LFS-2`、`v0.5.1`）对受支持 Core Wasm 与 `gc-restricted-2` 模块做零新增宿主导入的资源计量与治理重写、见证核验优化、静态最坏燃料/资源上界分析、隔离验证和跨运行时一致性检验，并提供静态浏览器工作台 Studio v2。 |
| 核心功能 | `govern`、`verify`/`verify --v2`、`bound`/`bound --v2`、`admit`、`trace` 与 `conform` 形成端到端链路；Wasm-GC（`gc-restricted-2`）提供计量、独立验证与无循环静态上界；Component 提供外层图读取与字段差异定位；不支持的 Wasm 3.0 特性 fail-closed；`studio/`（14 视图、Apache-2.0）已合入仓库并运行 compiled MoonBit `web_abi` Worker |
| 与社区项目的关系 | FuelGuard 已支持 Wasm 二进制插桩、Fuel v2 span 与制品报告验证；LIWENFuel 侧重原始模块绑定、独立重算、规则身份、条件上界和跨运行时核对，二者分层互补 |
| 验证方式 | `script/check.sh`、`docs/evidence/check-summary.md`、`evidence-manifest.json`、发布资产的 in-toto/SLSA statement 与签名复核、30 秒四幕汇总演示（`demo/00-killer-30s.sh`）与七个分项演示、独立复现指南 |
| 范围与未完成事项 | 真实外部采用（独立第三方仓库 CI）和 FuelGuard 作者共同审阅尚未完成；Wasm-GC 只覆盖 `gc-restricted-2`（`gc-cost-v2` 仍保持 `receipt_ready=false`），Component 只比较外层图；`benchmark-v2.md` 如实记录 B-2（100k）相对 Strict 加速为 `0.0%`（`0.98×`）、B-4 `string` 精确膨胀为 `1.563×`（目标 `1.55×`），补充 10M 迭代基准（`benchmark-v2-10m.json`）实测 `opt-v1` 为 `1.2197×`（相对 strict 开销 `-82.63%`）；`wasmoon 0.27.0` 因移除 `spectest.print_char` 为 `7/9`（`0.22.0` 为 `9/9`） |
| 当前交付状态 | GitHub Release `v0.5.1`（`9e777c6`）已发布并附 Sigstore 无密钥签名包（`cosign v3.1.6` `Verified OK`），Mooncakes `0.5.1` 已发布（`build_status: "success"`，隔离安装回显 `liwenfuel 0.5.1 (LFS-1/LFS-2)`），`moon prove src/proof_lemmas` 阻断门禁 `3/3` 通过，Studio v2 已部署 GitHub Pages；详见 `docs/RELEASE-INDEX.md` |

正式提交前，负责人必须补齐参赛者信息、报名凭据、赛事群昵称和外部复现链接。
本地测试通过不替代外部验收，缺少报名凭据时不写成正式提交。
