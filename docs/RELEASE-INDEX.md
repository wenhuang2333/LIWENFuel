# 发布索引

本索引连接源码身份、证据提交、发布标签、公开包和消费者安装记录。发布身份清单记录
各项当前值与阻断原因；本索引只引用清单，不重复记录摘要，也不对清单自身做哈希。

## 清单入口

| 清单 | 作用 |
| --- | --- |
| [发布身份清单](evidence/release-identity.json) | 分别记录受测源码提交、证据提交、标签解引用提交、包名版本、CLI 摘要、工具链、依赖和命令状态 |
| [发布资产清单](evidence/release-assets.json) | 记录 LFS-1、JSON Schema、特性矩阵、LIA 向量、MWCBS 报告、旧版/候选版回放向量和示例文件的字节数与 SHA-256 |
| [发布包配对](vectors/release/bundle-v1.json) | 把 `core-mvp.1` 的规范文本、示例字节、7 项预期身份、正反向量和成本基线绑成一条记录 |
| [旧版回放基线](vectors/version/baseline-0.2.0.json) | 记录 7 个可移植 MWCBS 向量在公开 `0.2.0` 上的插桩、验证与运行观测，供候选版回放比较 |
| [证据清单](evidence/evidence-manifest.json) | 记录当次 Gate、源码状态、工具链、依赖、执行分母及全部证据与发布资产的 SHA-256 |
| [当次 Gate 摘要](evidence/check-summary.md) | 列示通过、失败、未执行和不支持状态 |
| [公开包安装记录](evidence/consumer-install.json) | 固定包版本、实际 CLI 回显、自描述输出摘要、可执行文件摘要与公开注册表来源 |
| [最终提交索引](SUBMISSION.md) | 映射发布、演示和参赛交接入口 |

## 当前发布状态

受测源码提交、证据提交和发布标签分别记录在发布身份清单与 Release 资产中。GitHub Release
[`v0.5.1`](https://github.com/wenhuang2333/LIWENFuel/releases/tag/v0.5.1)（附注标签
`0c5056ddefcc06e88757e9e5f72548a19154ca6d` → `9e777c6762c25298701e65bd0f04e6be165fbd8c`，
`2026-12-26T07:00:01Z`）已通过 [`ci.yml` `51911487093`](https://github.com/wenhuang2333/LIWENFuel/actions/runs/51911487093)、
[`ci.yml` `51911491096`](https://github.com/wenhuang2333/LIWENFuel/actions/runs/51911491096)、
[`pages.yml` `51910431793`](https://github.com/wenhuang2333/LIWENFuel/actions/runs/51910431793)
与 [`release-sign.yml` `51912540821`](https://github.com/wenhuang2333/LIWENFuel/actions/runs/51912540821)，
并附 `provenance.json`（`20,571 B`，`sha256:a6731cee...`，`108` subjects，
`assetsSourceDirty: false`）与 `provenance.sigstore.json`（`10,428 B`，`sha256:30c74b91...`），
本地 `cosign v3.1.6` 验签输出 `Verified OK`。Mooncakes `0.5.1` 已于
`2026-12-26T07:18:04Z` 自标签提交 `9e777c67` 发布（`build_status: "success"`，
`yanked: false`，`checksum: 8d9258f8e89417b3dd3f9ae93daea4f018ac05abb49dc837e9b2527dc4c7123f`），
隔离安装 `moon install zhanshishan/liwenfuel/cmd/liwenfuel@0.5.1` 退出 `0` 并回显
`liwenfuel 0.5.1 (LFS-1/LFS-2)`。仓内 `evidence/release-identity.json` 仍保留
`v0.5.1` 发布前候选快照（`d8b8858`），`evidence/consumer-install.json` 保留历史 `0.5.0`
记录（未重写，不对该历史快照宣称 `--require-released` 通过），
历史 `evidence/provenance.sig` 为早期本地 OpenSSH Ed25519 归档。历史 `0.5.0`、`0.4.0`、
`0.3.0`、`0.2.0` 与 `0.1.1` 包保留为回放入口；`0.1.1` 包回显 `0.1.0`，`v0.1.1` 标签指向
`b64d439145a9d5b0df49fccfbea34c1b6c2218b3`。

可执行文件字节随构建目录变化，本机实测同源二进制相差 128 字节，差异落在 Mach-O 段长度
字段，所以消费者身份比较使用 `cost-table` 与 `spec` 合成摘要。该摘要与构建路径、优化级别
和 `capabilities` 的宿主引擎探测无关，同时内嵌工具版本与 `rule_sha256`，可区分工具版本。
`executable_sha256` 仍记录在案，只作装机留痕，不参与等值判定。

## 发布顺序

1. 在干净源码提交上运行完整 Gate，并记录受测源码提交。
2. 将证据差异提交为独立证据提交；该提交只能改动 `docs/evidence/`。
3. 从实际公开入口安装候选包，保存 `consumer-install-v2` 记录，核对包名、版本、CLI 回显和自描述输出摘要。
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
清单与消费者记录和当前文件逐字节一致、消费者包名版本与 CLI 回显和自描述摘要一致
且所有 Gate 状态为 `ok` 时才成功。候选树的内部测试通过不改变其发布状态。
