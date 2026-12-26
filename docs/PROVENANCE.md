# 发布资产溯源（SLSA / in-toto）

`script/provenance.py` 把 `docs/evidence/release-assets.json` 的 108 个发布资产绑定到
一份 in-toto Statement v1，predicate 使用 `https://slsa.dev/provenance/v1`。清单里的
每个路径都从磁盘重新计算 SHA-256，并与清单声明比对；发布者的签名是覆盖规范化
statement 的 OpenSSH Ed25519 分离签名。签名验证与计量验证相互独立，任一步失败都
不会得到 `verified` 结论。

## Statement 结构

| 字段 | 内容 |
| --- | --- |
| `_type` | `https://in-toto.io/Statement/v1` |
| `subject[]` | `release-assets.json` 中的 `path` 与重算的 `sha256`，按路径排序 |
| `predicateType` | `https://slsa.dev/provenance/v1` |
| `buildDefinition.buildType` | `https://liwenfuel.dev/build/release-gate/v1` |
| `externalParameters` | `gateCommand`、`gateExitCode`、`sourceCommit` |
| `internalParameters` | `assetsSchema`、`assetsSourceDirty`、`toolchainEvidenceSha256` |
| `resolvedDependencies[]` | `moon.mod` 的 `repository`，`git+…` URI 与 `gitCommit` |
| `runDetails.builder.id` | `https://liwenfuel.dev/builder/local-gate` |
| `runDetails.metadata.invocationId` | 对 subjects、源码提交、Gate 命令/退出码与工具链摘要的确定性 SHA-256 |

`invocationId` 不含时间戳，所以同一输入重复 `emit` 得到逐字节相同的 statement。
`emit` 拒绝以下输入并以退出码 2 结束：资产摘要不符、路径重复、路径为绝对路径或含
`..`、资产不是普通文件、清单 Schema 不是 `release-assets-v1`、源码提交不是 40 位
十六进制。

## 规范化与签名

签名对象是 statement 的规范字节：UTF-8、键排序、`separators=(",", ":")`、末尾一个
换行。OpenSSH 命名空间固定为 `liwenfuel-provenance`。

```sh
python3 script/provenance.py emit --root . \
  --assets docs/evidence/release-assets.json --out docs/evidence/provenance.json
python3 script/provenance.py verify --root . \
  --statement docs/evidence/provenance.json
python3 script/provenance.py sign --statement docs/evidence/provenance.json \
  --key KEY --signer NAME --signature docs/evidence/provenance.sig
python3 script/provenance.py verify --root . \
  --statement docs/evidence/provenance.json \
  --signature docs/evidence/provenance.sig \
  --allowed-signers allowed_signers --signer NAME
```

`verify` 在无签名参数时仍逐项检查 108 个 subject 的落盘摘要；带 `--signature` 时再
调用 `ssh-keygen -Y verify`。未知 signer、签名不匹配、签名文件缺失都返回 1；输入
不是合法 JSON 或结构不符返回 2；`ssh-keygen` 不可用返回 77。

## 当前证据

- `docs/evidence/provenance-test.txt`：20 个契约案例通过，覆盖确定性 `emit`、
  未签名摘要复核、资产篡改、错误摘要、重复 subject、路径逃逸、畸形清单字段、
  签名生成与验证、statement 篡改、未知 signer 与签名缺失。
- `docs/evidence/provenance.txt`：最近一次本地 `check.sh` 刷新记录了 `108` 个资产的生成与复核（历史快照对应发布前提交）；`v0.5.1` Release 资产由 `release-sign.yml`（运行 `51912540821`）在标签提交 `9e777c6762c25298701e65bd0f04e6be165fbd8c` 上重新生成并验证（`20,571 B`，`sha256:a6731ceeaea1fcef2294734414821610e190af0fe03daddca05305008a2c8541`，`assetsSourceDirty: false`）。
- `docs/evidence/provenance.json`：仓内保留的最近一次本地未签名 statement；正式签名版请从 [GitHub Release `v0.5.1`](https://github.com/wenhuang2333/LIWENFuel/releases/tag/v0.5.1) 下载 `provenance.json` 与 `provenance.sigstore.json`。

## GitHub Release 无密钥签名

`.github/workflows/release-sign.yml` 在 release published 时（也可由
`workflow_dispatch` 指定一个已有 tag）执行以下步骤：

1. 检出发布 tag，要求 `docs/evidence/check-summary.md`、
   `release-assets.json` 与 `provenance.json` 存在，且摘要不记录 `gate: FAILED`；
2. 从 tag 树重新生成 `release-assets.json`，以 `--require-clean` 复核工作树，再用
   `provenance.py emit` 生成 statement 并 `verify` 逐项复核全部资产摘要；
3. 下载固定版本 cosign `v3.1.6`，校验 SHA-256
   `318a99ade4156a0c4113aa983b46c0a0830fa7896a096c63121ee47b610a94c6`；
4. `cosign sign-blob --yes --bundle provenance.sigstore.json` 用 GitHub Actions
   OIDC 身份做 keyless 签名，bundle 含签名、证书与透明日志证明；
5. `cosign verify-blob` 以本工作流的证书身份
   `https://github.com/<owner>/<repo>/.github/workflows/release-sign.yml@<ref>` 与
   issuer `https://token.actions.githubusercontent.com` 复核 bundle；
6. 把 `provenance.json` 与 `provenance.sigstore.json` 上传到该 Release。

发布消费者按以下顺序复核：

```sh
cosign verify-blob --bundle provenance.sigstore.json \
  --certificate-identity "https://github.com/<owner>/<repo>/.github/workflows/release-sign.yml@refs/tags/<tag>" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  provenance.json
python3 script/provenance.py verify --root . --statement provenance.json
```

第一条命令验证 statement 的签名与签名者身份，第二条命令重算 statement 中每个资产的
SHA-256。两者都通过才得到完整结论。statement 在 tag 树上重新生成，因此
`sourceCommit` 是 tag 指向的提交；`invocationId` 仍由资产、提交、Gate 命令与工具链
摘要决定，不依赖运行时间或 CI 运行编号。

## 边界

- v0.3.0 及以前的签名是本地 OpenSSH Ed25519；cosign keyless、GitHub OIDC 与公开透明
  日志从 0.4.0 开始使用。
- `v0.5.1` Release（`9e777c6762c25298701e65bd0f04e6be165fbd8c`）由 `release-sign.yml`
  运行 `51912540821`（`success`）生成 `provenance.json`（`20,571 B`，
  `sha256:a6731ceeaea1fcef2294734414821610e190af0fe03daddca05305008a2c8541`）与
  `provenance.sigstore.json`（`10,428 B`，
  `sha256:30c74b916178eb668144241e858d4f0712d698e0579b8d66df26d90c1abd20b8`），本地
  `cosign v3.1.6` 验签输出 `Verified OK`（exit `0`）。
- 仓库中 0.3.0 时期的 `docs/evidence/provenance.sig` 只覆盖当时标签树的 statement，
  不覆盖此后重新 emit 的 `provenance.json`；它作为历史证据保留，不再用于当前制品。
- GitHub Release `v0.5.1` 与 Mooncakes `0.5.1`（`2026-12-26T07:18:04Z`，`build_status: "success"`，
  `checksum: 8d9258f8e89417b3dd3f9ae93daea4f018ac05abb49dc837e9b2527dc4c7123f`）均已发布。
  仓内 `docs/evidence/release-identity.json` 仍保留发布前快照（`d8b8858`），未重写，不对该
  历史快照宣称 `release_identity.py --verify --require-released` 通过。
- `release-assets.json` 的 `source.dirty` 反映生成时工作树状态；`emit` 会把它写入
  `internalParameters.assetsSourceDirty`，但不会拒绝脏树。发布门禁另有干净树检查。
