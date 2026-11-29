# 最终提交索引

本索引把规划中的发布、证据、演示和参赛交接映射到具体入口。状态以本轮实际文件与
命令输出为准；未完成项不预填。

## 身份与安装

| 项 | 当前值 / 入口 | 状态 |
| --- | --- | --- |
| 候选基线提交 | `fd2b2c1b0cfe00f588a750f514850b41645ee2dd` | 已有；不含本轮未提交修复 |
| 本轮候选源码 | `worktree-fix-d01-d13`，包含本轮修复 | 以 `docs/evidence/release-identity.json` 的 `source.tested_commit` 为受测身份 |
| 现有 `v0.1.1` 解引用 | `b64d439145a9d5b0df49fccfbea34c1b6c2218b3` | 已有；不是本轮候选修复 |
| 新发布标签 | 无 | 待授权提交与发布 |
| 公开包 | `zhanshishan/liwenfuel/cmd/liwenfuel@0.1.1` | 安装成功，但 CLI 回显 `0.1.0`；记录见 `docs/evidence/public-install.txt` 与 `consumer-install.json` |
| 候选 CLI 身份 | `docs/evidence/cli-identity.txt` | 当次构建版本 `0.1.1`，含路径与 SHA-256 |
| 工具链与依赖 | `script/toolchain.lock`、`moon.mod`、`docs/evidence/toolchain-lock.txt` | 已锁定并验证 |
| 发布身份 | `docs/RELEASE-INDEX.md`、`docs/evidence/release-identity.json` | 清单已建立；候选 `blocked`，未发布 |
| 发布资产 | `docs/evidence/release-assets.json` | 37 个文件，10 项反例通过 |
| 安装说明 | `README.mbt.md`、`docs/REPRODUCIBILITY.md` | 已提供；公开重取仍阻断 |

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
| 语料与运行时矩阵 | `docs/MWCBS.md`、`docs/evidence/corpus.json`、`docs/evidence/corpus.md`；37 条中 34 ok、3 固定不支持 |
| 性能、变异、fuzz | `docs/evidence/benchmark.md`、`calibration.md`、`fuzz.txt`、`docs/evidence/check-summary.md` |
| AI 辅助记录 | `docs/ai-log.md` |
| 来源与许可 | `docs/SOURCES.md` |

## 示例、演示与评审

- 真实 MoonBit 示例：`examples/moonbit_add/`、`docs/evidence/moonbit-example.txt`。
- 五个演示：`demo/README.md`、`demo/01-instrument-verify.sh` 至 `demo/05-ci-action.sh`。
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
| 报名表与截止日截图 | 附件未提供，待负责人确认 |
| 一页说明最终格式 | 已有草案；队伍信息与官方格式待确认 |
| 赛事群昵称 | 待负责人确认 |

## 晋级条件

1. 获得授权后提交本轮修复，在干净提交上重跑完整 Gate，记录受测源码提交。
2. 将证据差异提交为独立证据提交，用发布标签指向受测源码提交，并保存公开消费者安装记录。
3. 用 `docs/RELEASE-INDEX.md` 生成并校验发布身份；身份不一致时停止发布。
4. 从公开入口重新安装并核对版本、回显和二进制摘要；失败则保留旧版并发布修复版。
5. 在独立第三方仓库运行固定 Action，保留公开日志、分支保护和处理决定。
6. 邀请 FuelGuard 作者审阅 LIA 向量，按实际回复更新合作状态。
7. 补齐报名、队伍和截止日证据后，才把本索引标为正式提交。
