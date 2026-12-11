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
- `docs/evidence/provenance.txt`：对 `release-assets.json` 的 108 个资产生成并复核
  statement，源码提交 `f78b0b35e56a435e2eaf6a5218ea554f8ceafe0a`。
- `docs/evidence/provenance.json`：本轮生成的未签名 statement。它引用当前工作树，
  不包含发布者身份。

## 边界

- 已实现的是本地 OpenSSH 签名与 SLSA/in-toto 结构验证；cosign keyless、GitHub OIDC
  或任何公开透明日志尚未执行，签名密钥没有发布。
- `v0.3.0` 已推送并创建发布标签，statement 绑定的是该标签指向的受测源码提交；
  发布身份以 `docs/evidence/release-identity.json` 的 `released` 状态为准。
- `release-assets.json` 的 `source.dirty` 反映生成时工作树状态；`emit` 会把它写入
  `internalParameters.assetsSourceDirty`，但不会拒绝脏树。发布门禁另有干净树检查。
