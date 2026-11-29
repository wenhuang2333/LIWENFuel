# 路线图状态

依据 `doc/LIWENFuel_近期规划.md`，本轮（2026-11-29）完成情况：

| 工作包 | 状态 | 证据 |
| --- | --- | --- |
| 工具链迁移与锁定 | 完成：二进制与 core 摘要锁定，安装后精确核对 moon、moonc、moonrun；复用安装时核对逐文件内容清单；CI 与消费者 Action 使用同一安装脚本 | `script/toolchain.lock`、`script/install_moonbit.sh`、`docs/evidence/toolchain-lock.txt`、`docs/evidence/cli-identity.txt` |
| 唯一源码身份与发布 | 完成：候选源码已提交并推送到远端 `main`，`v0.2.0` 标签指向受测源码提交，公开包与 CLI 回显一致；发布身份清单在身份不符时仍 fail-closed | `docs/RELEASE-INDEX.md`、`docs/evidence/release-identity.json`、`docs/evidence/consumer-install.json` |
| 证据清单 | 完成 `evidence-v1` 清单与 SHA-256 校验器；全深度遍历证据目录，复算 LIA/MWCBS 分母，并覆盖发布资产清单中目录外的资产 | `docs/evidence/evidence-manifest.json`、`script/evidence_manifest_test.py` |
| 外部验证器 | wasm-tools 1.263.0 与 WABT 1.0.42；原始模块、插桩模块与负例对照分开记录 | `docs/evidence/external-validator.txt` |
| 官方套件 | 98 个文件分为通过、拒绝、WAT 拒绝和无模块；失败与缺失单列 | `docs/evidence/spec-suite.txt` |
| Fuzz 分级 | PR、nightly、release 使用不同迭代预算；工作流固定工具链与第三方 Action | `docs/evidence/fuzz.txt`、`.github/workflows/` |
| 规模性能 | 1 MiB 合成模块、RSS 与漂移测量；仅作当次环境证据 | `docs/evidence/benchmark.md` |
| 第二执行环境 | 完成：CI 从锁定 wasm5 0.1.1 源码隔离构建测试引擎，使用项目锁定的 async 0.22.10；Gate 记录引擎二进制摘要并执行 smoke | `script/build_wasm5.sh`、`docs/evidence/wasm5-build.txt`、`docs/evidence/wasm5-engine.txt` |
| LFS-1 / JSON Schema | `report-v1` 与严格 `audit-v1`；CLI 契约逐命令校验，缺失位置统一为 `null`，进程级 `conform` 读数显式标记 `fresh_instance` | `docs/schema/`、`docs/evidence/schema-check.txt` |
| Wasm-GC / Component 边界 | 完成 Phase A/B/C Feature Profile 与 DOC-16 技术评审；Component 和 GC 均按 `LF-E002` 拒绝，不宣称支持 | `docs/FEATURE-PROFILES.md`、`docs/evidence/feature-profile.txt` |
| LIA 0.1 | 完成统一 Manifest、Cost Model Metadata、4 个向量族、7 个案例与 18 项回归；格式可解析、规则不同、语义未评估和燃料不可比较分别记录 | `docs/LIA-0.1.md`、`examples/lia/public-vectors.json`、`docs/evidence/lia-test.txt` |
| MWCBS 语料 | 保留 26 ok + 2 固定不支持，新增 9 条真实资产；合计 37 条中 34 ok、3 固定不支持、0 regression，六维与运行时矩阵排除不可比项 | `docs/MWCBS.md`、`docs/evidence/corpus.json`、`docs/evidence/corpus.md` |
| 版本化发布资产 | 37 个文件形成带角色、字节数和 SHA-256 的清单；生成、校验与 10 项反例进入 Gate | `docs/evidence/release-assets.json`、`script/release_assets_test.py` |
| 真实 MoonBit 示例 | `add3` 完成构建、分析、插桩、验证与执行；返回值 6，燃料 7 等于静态上界 | `docs/evidence/moonbit-example.txt` |
| CI Action MVP | 本地复合 Action 契约通过：独立 run 目录、原始快照、完整报告、预算和 `original-bound`；示例 pin 固定已推送的候选提交 `976029d`，公开包版本 `0.2.0`；外部采用仍待完成 | `.github/actions/liwenfuel-audit/`、`examples/ci_action_demo/.github/workflows/audit.yml`、`docs/evidence/audit-contract.txt` |
| 五个演示 | 01–05 可运行；输入、步骤、预期与限制见演示说明 | `demo/`、`docs/evidence/demos.txt` |
| Studio | 未启动；核心发布闭环完成前不纳入交付 | — |

## 当前测试分母

以 `docs/evidence/check-summary.md` 和对应原始日志为准：

- 集成测试：151 total，151 executed and passed，0 not executed；未执行项不进入通过分母。
- CLI JSON Schema：17 个用例通过，0 未执行；2 个尾随换行负例被拒绝；`run-report` 覆盖 V8 同实例与 wasm5 进程级形态。
- 消费者审计：本地 Action 契约与 `audit-v1` Schema 通过；示例 pin 指向已推送的候选提交，第三方工作流尚未验证。
- 特性边界：5 个公开 CLI 用例通过，覆盖 Component 的 inspect/bound/instrument、GC 拒绝和 Core 未知版本负例。
- 工具链：6 项通过，覆盖摘要格式、精确版本、内容清单缺失、已验证复用、篡改拒绝和非破坏性安装保护。
- LIA：18/18 回归通过，0 skipped；公开报告为 4 个向量族、7 个案例、7 个 Manifest，7 个均通过 Schema。
- MWCBS：报告器 9 项单测通过；37 条语料中 34 ok、3 declared-unsupported、0 regression。Binary Validation 分母 34；Control Flow、Resource Metering、Differential Testing 分母各 10，Trap Semantics 分母 1，Performance 分母 9。
- 发布资产：37 个文件摘要一致，10 项反例通过；发布身份 16 项测试通过；证据清单 12 项测试通过。
- 跨后端黄金摘要：wasm、wasm-gc、js、native 四个值相同。
- 公开数字以对应原始日志和最近一次完整 Gate 为准；候选树改动后，旧数字不得当作当次结果。环境跳过、不支持、失败和未执行分别列示。

## 发布状态

1. 历史公开 `0.1.1` 包 CLI 回显为 `liwenfuel 0.1.0`，Action 的精确版本检查拒绝它；`0.2.0` 包回显与包版本一致，公开注册表安装记录见 `docs/evidence/consumer-install.json`。
2. 候选源码已提交并推送到远端 `main`；发布标签 `v0.2.0` 指向本轮受测源码提交，Gate 证据差异单独提交，发布身份由 `script/release_identity.py --require-released` 校验。
3. 消费者示例 pin 固定在远端可解析的候选提交 `976029d692debcc7830ba880cded3e638abe4983`。

## 剩余阻断

1. 独立第三方仓库的真实工作流尚未执行；现有 Action 验收属于项目内消费者契约测试。
2. 分支保护设置与外部处理决定需要独立仓库证据。

## 下一步

1. 在干净候选提交上保存完整 Gate 结果，证据差异单独提交，发布标签指向受测源码提交。
2. 用 `docs/RELEASE-INDEX.md` 的命令校验发布身份，核对包版本、CLI 回显、自描述输出摘要和规则身份。
3. 获得授权后，把 `examples/ci_action_demo` 落到独立第三方仓库并保留真实工作流及处理决定。
4. Studio 仍为条件性功能，本轮未启动。
