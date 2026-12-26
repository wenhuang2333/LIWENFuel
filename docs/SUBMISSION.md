# 最终提交索引

本索引把规划中的发布、证据、演示和参赛交接映射到具体入口。状态以本轮实际文件与
命令输出为准；未完成项不预填。

## 身份与安装

| 项 | 当前值 / 入口 | 状态 |
| --- | --- | --- |
| 受测源码提交 | `9e777c6762c25298701e65bd0f04e6be165fbd8c`（`v0.5.1` 标签与 CI 实测）；仓库内 `docs/evidence/evidence-manifest.json` 对应 `d8b8858`（`v0.5.1` 发布前证据快照） | 已推送到 `origin/main` 与 `origin/v0.5.1`；CI `51911487093`、`51911491096` 通过 |
| 现有 `v0.1.1` 解引用 | `b64d439145a9d5b0df49fccfbea34c1b6c2218b3` | 已有；不是本轮修复 |
| 新发布标签 | `v0.5.1`（附注标签 `0c5056ddefcc06e88757e9e5f72548a19154ca6d` → `9e777c6762c25298701e65bd0f04e6be165fbd8c`） | [GitHub Release `v0.5.1`](https://github.com/wenhuang2333/LIWENFuel/releases/tag/v0.5.1)（`2026-12-26T07:00:01Z`）已附 `provenance.json` + `provenance.sigstore.json`（`cosign verify-blob` `Verified OK`） |
| 公开包 | `zhanshishan/liwenfuel/cmd/liwenfuel@0.5.1`（已发布） | 自 `9e777c67` 发布至 Mooncakes（`2026-12-26T07:18:04Z`，`build_status: "success"`，`yanked: false`，`checksum: 8d9258f8e89417b3dd3f9ae93daea4f018ac05abb49dc837e9b2527dc4c7123f`）；隔离安装回显 `liwenfuel 0.5.1 (LFS-1/LFS-2)`；仓内 `docs/evidence/consumer-install.json` 保留历史 `0.5.0` 记录 |
| 候选 CLI 身份 | `docs/evidence/cli-identity.txt` | 当次构建版本（`liwenfuel 0.5.1 (LFS-1/LFS-2)`）、路径、可执行文件 SHA-256 与自描述输出摘要 |
| 工具链与依赖 | `script/toolchain.lock`、`moon.mod`、`docs/evidence/toolchain-lock.txt` | 锁定 `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`（macOS `z3 5.3.0`，Ubuntu CI `z3 4.13.3-1build1`，`cosign v3.1.6`） |
| 发布身份 | `docs/RELEASE-INDEX.md`、`docs/evidence/release-identity.json` | GitHub Release `v0.5.1` 与 Mooncakes `0.5.1` 均已发布；仓内 `docs/evidence/release-identity.json` 仍保留发布前快照（`d8b8858`），未重写故不宣称对其 `--require-released` 通过 |
| 发布资产 | `docs/evidence/release-assets.json` 与 Release `provenance.json` | Release `provenance.json`（`20,571 B`，`108` subjects，`assetsSourceDirty: false`）与 `provenance.sigstore.json`（`10,428 B`）已通过 `cosign v3.1.6` 验证 |
| 安装说明 | `README.md`、`README.mbt.md`、`docs/REPRODUCIBILITY.md` | 已更新至 GitHub Release `v0.5.1` 与 Mooncakes `0.5.1` 已发布状态 |

## 证据与规格

| 交付物 | 入口 |
| --- | --- |
| LFS-1 | `docs/LFS-1.md` |
| CLI JSON Schemas | `docs/schema/`、`docs/evidence/schema-check.txt` |
| Action 汇总 Schema | `docs/schema/audit-summary.schema.json` |
| LIA Manifest / Cost Model Metadata | `docs/LIA-0.1.md`、`docs/schema/lia-manifest.schema.json`、`examples/lia/public-vectors.json`；4 族 7 案例、18 项回归通过 |
| Feature Profiles | `docs/FEATURE-PROFILES.md`、`docs/evidence/feature-profile.txt` |
| 当次 Gate 摘要 | `docs/evidence/check-summary.md` |
| 证据清单 | `docs/evidence/evidence-manifest.json` |
| 成功与拒绝日志 | `docs/evidence/demos.txt`、`docs/evidence/audit-contract.txt` |
| 外部 Validator | `docs/evidence/external-validator.txt` |
| 语料与运行时矩阵 | `docs/MWCBS.md`、`docs/evidence/corpus.json`、`docs/evidence/corpus.md`；38 条中 34 ok、4 固定不支持 |
| 语料历史比较 | `docs/CORPUS-HISTORY.md`、`docs/evidence/corpus-history.json`；0.2.0 到候选版 38 条中 35 不变、3 变化（1 条尚未支持、2 条诊断修正），另记 2 项环境差异 |
| 可重放失败向量 | `docs/FAILURE-VECTORS.md`、`docs/vectors/failures/vector-pack-v1.json`、`docs/evidence/failure-vector-replay.json`；4 个声明不支持向量 4/4 重放一致 |
| 性能基线与趋势 | `docs/PERF-TREND.md`、`docs/evidence/perf-baseline.json`、`docs/evidence/perf-trend.json`；7 模块三阶段共 42 项比较，41 在 10% 带内、1 项小模块计时越界，0 增删 |
| 校准观测与趋势 | `docs/CALIBRATION-OBSERVATORY.md`、`docs/evidence/calibration-observatory.json`、`docs/evidence/calibration-trend.json`；11 个 workload 共 33 项比较，22 在带内、11 项变化，Fuel 11/11 稳定 |
| C5 Future/Stream 生命周期 | `docs/FUTURE-CONTEXT.md`、`docs/STREAM-CONTEXT.md`、`docs/evidence/schema-check.txt`；两条路径都按待定轮询计数由宿主取消并在终帧后释放一次，CV-506/507 与 SV-606/607 复核；Future 单测 32/32、集成 64/64；Stream 单测 30/30、集成 68/68；Schema 67 项 |
| 独立收据参考检查器 | `examples/reference_checker/receipt_check.py`、`docs/evidence/reference_receipt_test.txt`；Python 标准库实现，24/24 |
| 真实 GC / Component 资产 | `examples/moonbit_gc/probe.wasm`、`examples/component/moonbit-add.component.wasm`、`script/gc_real_corpus_test.py`、`docs/evidence/gc_real_corpus_test.txt`；真实产物计量、独立复查与组件图比较，20 项 |
| 发布溯源与形式化证明 | `docs/PROVENANCE.md`、`script/provenance.py`、[`release-sign.yml` `51912540821`](https://github.com/wenhuang2333/LIWENFuel/actions/runs/51912540821)；`v0.5.1` Release 附 `provenance.json`（`108` subjects、`assetsSourceDirty: false`、`sha256:a6731cee...`）与 `provenance.sigstore.json`（`sha256:30c74b91...`），`cosign v3.1.6` 输出 `Verified OK`；`moon prove src/proof_lemmas` 阻断门禁 `3/3` goals proved |
| 性能、变异、fuzz | `docs/evidence/benchmark.md`、`calibration.md`、`fuzz.txt`、`docs/evidence/check-summary.md` |
| AI 辅助记录 | `docs/ai-log.md` |
| 来源与许可 | `docs/SOURCES.md` |

## 示例、演示与评审

- 真实 MoonBit 示例：`examples/moonbit_add/`、`docs/evidence/moonbit-example.txt`。
- 门面库消费示例：`examples/facade_consumer/`、`docs/evidence/facade-consumer.txt`；独立模块只导入门面包。
- 评审演示：`demo/00-killer-30s.sh`（30 秒四幕汇总）、`demo/README.md`、`demo/01-instrument-verify.sh` 至 `demo/07-component-graph.sh`。
- LFS-2 交付物：`policy-v1` / `opt-v1` / `bound-v2` / `admit-v2` / `trace-v1`、`contracts/v2/`、`examples/agent_sandbox_demo/`、`studio/`（Studio v2，14 视图，Apache-2.0，`npm run verify:all` `pass 85`，已由 [`pages.yml` `51910431793`](https://github.com/wenhuang2333/LIWENFuel/actions/runs/51910431793) 部署至 [GitHub Pages](https://wenhuang2333.github.io/LIWENFuel/)）、`docs/evidence/benchmark-v2.md`（Apple M5 release CLI）与 `docs/evidence/benchmark-v2-10m.json`（10M 迭代：`opt-v1` `1.2197×`、`-82.63%` 相对 strict 开销）。
- 独立消费者夹具：`examples/ci_action_demo/`；真实本地预算 7 通过、6 阻断。
- 技术贡献：`docs/TECHNICAL-CONTRIBUTIONS.md`。
- 一页说明：`docs/ONE-PAGE.md`。
- 独立复现：`docs/REPRODUCIBILITY.md`。

## 外部与参赛交接

| 要求 | 状态 / 证据 |
| --- | --- |
| 独立第三方仓库真实工作流 | 未执行；当前仅为项目内独立消费者夹具 |
| 分支保护将失败检查设为合并条件 | 未提供外部仓库设置证据 |
| FuelGuard 作者共同审阅 | 未发出邀请、未收到回复，不写成合作成果 |
| 外部复现运行链接 | 无 |
| 官方报名与截止日 | 官方页面当前为十一月赛，报名与验收截止时间“以赛事官方通知为准”，未公布具体日期；2026-11-29 核对 |
| 队伍与赛事群 | 官方要求每队不超过 3 人，由队长确认队员 GitHub ID；选手必须加入赛事群并将昵称改为 GitHub ID。实际队伍与入群记录待负责人提供 |
| 报名表与截止日截图 | 报名入口已核实；实际提交记录未提供。官方页面未公布固定截止日，待官方通知后补截图 |
| 一页说明最终格式 | 已有草案；队伍信息与官方格式待确认 |
| 赛事群昵称 | 官方要求改为参赛者 GitHub ID；实际修改记录待提供 |

## 官方参赛要求（2026-11-29 核对）

- 报名需提交参赛信息、公开仓库与一页项目说明；开发过程保留公开提交、Issues、PR 与更新记录。
- 验收要求 MoonBit 为主要实现语言，提供清晰 README、可运行示例与必要测试；已有项目须体现本期实质新增工作，并说明来源与许可证。
- AI 可辅助开发，但参赛者必须能够解释技术选择并对最终质量负责。
- 官方入口：[赛事页面](https://moonbitlang.github.io/Hackathon2026/)、[报名表](https://bxup9uklfcb.feishu.cn/share/base/form/shrcnWUMlgpbwHaXgzV7HmNhNhg)、[赛事群](https://work.weixin.qq.com/gm/5b6b92c8677d0555f3fb6a3f1a081399)、[赛事小助手](https://u.weixin.qq.com/EA2rUlkjobqjS4EeOCKuKdY)、[赛事章程](https://bxup9uklfcb.feishu.cn/wiki/Dx4Bwd6D1i3GfHkajQCcF7SznEd)。
- 当前缺少实际报名提交、队伍名单、入群记录、公开仓库链接、官方最终格式和截止日通知；官方未公布固定截止日，因此不补写推测日期。

## 晋级条件

1. 在干净候选提交上重跑完整 Gate，记录受测源码提交。
2. 将证据差异提交为独立证据提交，用发布标签指向受测源码提交，并保存公开消费者安装记录。
3. 用 `docs/RELEASE-INDEX.md` 生成并校验发布身份；身份不一致时停止发布。
4. 从公开入口重新安装并核对版本、回显和自描述输出摘要；失败则保留旧版并发布修复版。
5. 在独立第三方仓库运行固定 Action，保留公开日志、分支保护和处理决定。
6. 邀请 FuelGuard 作者审阅 LIA 向量，按实际回复更新合作状态。
7. 补齐报名、队伍和截止日证据后，才把本索引标为正式提交。
