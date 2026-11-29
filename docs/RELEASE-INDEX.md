# 发布索引

本索引连接源码身份、证据提交、发布标签、公开包和消费者安装记录。发布身份清单记录
各项当前值与阻断原因；本索引只引用清单，不重复记录摘要，也不对清单自身做哈希。

## 清单入口

| 清单 | 作用 |
| --- | --- |
| [发布身份清单](evidence/release-identity.json) | 分别记录受测源码提交、证据提交、标签解引用提交、包名版本、CLI 摘要、工具链、依赖和命令状态 |
| [发布资产清单](evidence/release-assets.json) | 记录 LFS-1、JSON Schema、特性矩阵、LIA 向量、MWCBS 报告和示例文件的字节数与 SHA-256 |
| [证据清单](evidence/evidence-manifest.json) | 记录当次 Gate、源码状态、工具链、依赖、执行分母及全部证据与发布资产的 SHA-256 |
| [当次 Gate 摘要](evidence/check-summary.md) | 列示通过、失败、未执行和不支持状态 |
| [公开包安装记录](evidence/consumer-install.json) | 固定包版本、实际 CLI 回显、二进制摘要与公开注册表来源 |
| [最终提交索引](SUBMISSION.md) | 映射发布、演示和参赛交接入口 |

## 当前候选状态

候选包含本轮源码修复；受测源码提交、证据提交和发布标签分别记录在发布身份清单中。
在上述身份尚未闭合前，发布状态保持 `candidate`。公开 `0.1.1` 包已实际安装，但 CLI
回显为 `0.1.0`，与候选 `0.1.1` 身份不符；记录见 `evidence/consumer-install.json`。
现有 `v0.1.1` 标签与公开包不属于本候选修复。

## 发布顺序

1. 在干净源码提交上运行完整 Gate，并记录受测源码提交。
2. 将证据差异提交为独立证据提交；该提交只能改动 `docs/evidence/`。
3. 从实际公开入口安装候选包，保存 `consumer-install-v1` 记录，核对包名、版本、CLI 回显和二进制摘要。
4. 创建指向受测源码提交的标签，再用标签、证据提交和消费者记录生成并校验发布身份。
5. 身份不一致时停止发布，保留旧版入口与失败记录。

候选身份命令：

```sh
python3 script/release_identity.py \
  --consumer-evidence docs/evidence/consumer-install.json
python3 script/release_identity.py --verify
```

完成发布身份所需参数后执行：

```sh
python3 script/release_identity.py \
  --tag <release-tag> \
  --evidence-commit <evidence-sha> \
  --consumer-evidence docs/evidence/consumer-install.json \
  --require-released
python3 script/release_identity.py --verify --require-released
```

`--require-released` 只有在标签指向受测源码提交、证据提交仅含证据差异且其中的
清单与消费者记录和当前文件逐字节一致、消费者包与 CLI 身份一致且所有 Gate 状态为
`ok` 时才成功。候选树的内部测试通过不改变其发布状态。
