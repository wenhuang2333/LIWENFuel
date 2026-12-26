# 独立复现指南

本指南面向首次接触 LIWENFuel 的评审者。目标是让他人从源码身份出发，重建工具链、
运行完整 Gate，并用自己的原始模块复核预算决定，而不是只阅读仓库中的历史数字。

## 1. 前置条件

- macOS arm64、Linux x86_64 或 Linux arm64；当前实测宿主为 macOS 26.5.1 arm64。
- Git、Python 3、Node.js、`shasum`/`sha256sum`、`curl`、`tar` 和 POSIX shell。
- 可访问 MoonBit 官方下载入口、Mooncakes 与 GitHub；离线环境必须预先准备锁定依赖。
- 全新 `MOON_HOME`。安装脚本拒绝覆盖非空且无内容清单的目录。

工具链与 core 摘要固定在 `script/toolchain.lock`；声明依赖固定在 `moon.mod`。
wasm5 的隔离兼容构建记录在 `script/build_wasm5.sh`，它不修改依赖源码。

## 2. 从唯一源码提交开始

发布后使用 `docs/SUBMISSION.md` 中的受测提交，不使用浮动分支；发布身份与资产入口见
`docs/RELEASE-INDEX.md`：

```sh
git clone https://github.com/wenhuang2333/LIWENFuel.git
cd LIWENFuel
git checkout --detach "$SOURCE_SHA"
test "$(git rev-parse HEAD)" = "$SOURCE_SHA"
test -z "$(git status --porcelain)"
```

`v0.5.1` 附注标签指向受测源码提交 `9e777c6762c25298701e65bd0f04e6be165fbd8c` 并已推送到公开远端；`v0.5.0` 与 `v0.2.0` 为历史公开包标签。受测 SHA 以
GitHub Release `v0.5.1` 的 `provenance.json` 与仓库内
`docs/evidence/evidence-manifest.json`（发布前本地快照 `d8b8858`）为准。

## 3. 固定工具链、依赖和第二执行环境

```sh
MOON_HOME="$PWD/_build/moonbit" sh script/install_moonbit.sh
export PATH="$PWD/_build/moonbit/bin:$PATH"
sh script/check-toolchain.sh
moon update
sh script/build_wasm5.sh
export LIWENFUEL_WASM5="$PWD/_build/wasm5/wasm5"
```

预期看到锁定的 `moon`、`moonc`、`moonrun` 精确版本、wasm5 `smoke=42`，以及源码、
构建输入和引擎二进制 SHA-256。二进制摘要用于本次执行身份，不宣称跨路径 bit-for-bit
复现；跨后端插桩黄金摘要才用于逐字节确定性判定。

## 4. 完整 Gate

```sh
set -o pipefail
LIWENFUEL_WASM5="$PWD/_build/wasm5/wasm5" \
  sh script/check.sh 2>&1 | tee _build/reproduce-gate.log
```

Gate 覆盖四后端检查与测试、native 集成、JSON Schema、变异、fuzz、官方套件、外部
Validator、语料、LIA、七个演示、wasm5/V8 一致性、规模与校准，最后生成并核验
`docs/evidence/evidence-manifest.json` 与候选发布身份。任一 Gate 阻断项失败或未执行
即停止；benchmark 与 calibration 是 evidence-only，其失败单独记录，不改变核心 Gate
判定。环境缺失项必须显示 `not executed`，不能进入通过分母。核心 Gate 全绿与发布身份
`released` 是不同判定。

## 5. 核对当次产物

```sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
python3 script/release_identity.py --verify
cat docs/evidence/cli-identity.txt
cat docs/evidence/check-summary.md
```

验收条件：

1. `evidence-manifest.json` 的 `source.dirty` 为 `false`，`source.git_sha` 等于
   `SOURCE_SHA`；每个证据文件 SHA-256 匹配。
2. `cli-identity.txt` 的版本等于 `moon.mod` 的版本，路径来自本次构建。
3. `check-summary.md` 的每个数字能在对应原始日志中找到，并分别列出执行、未执行、
   不支持、拒绝和失败。
4. 四后端黄金摘要相同；集成测试的 `not executed` 为零才可写成全量执行。
5. `demos.txt` 含 01–07 的真实输出；`moonbit-example.txt` 含构建、分析、插桩、验证和执行。
6. `release-assets.json` 的 108 个文件摘要一致；证据清单同时覆盖目录外发布资产。
7. 发布验收还必须让 `release-identity.json` 成为 `released`；候选树的 `blocked` 或
   `candidate` 不能作为发布完成证据。

## 6. 用自己的模块复核

```sh
BIN="$PWD/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
"$BIN" bound /path/to/input.wasm --export ENTRY --json > bound.json
"$BIN" instrument /path/to/input.wasm -o metered.wasm --json > instrument.json
"$BIN" verify metered.wasm --original /path/to/input.wasm --json > verify.json
sh .github/actions/liwenfuel-audit/audit.sh \
  --module /path/to/input.wasm --export ENTRY --budget N \
  --cli "$BIN" --out /path/to/new-output-directory
```

准入要求是 `verify.ok=true`、`verification_level=original-bound`，且静态上界不超过
显式预算。只通过 `structural`、Unbounded、条件上界未核对参数，或工具/输入错误，都
不能当作预算准入。每次审计使用新输出目录；失败归档只保留本次诊断。

## 7. 公开制品重取

发布后从公开入口重新安装 Action 指定的包版本，记录包名、版本、CLI 回显、自描述输出
摘要和可执行文件摘要，再与发布索引逐项比较。身份不符时停止晋级，不用放宽版本检查掩盖差异。
公开 Mooncakes `0.5.1`（`build_status: "success"`）与 GitHub Release `v0.5.1`
均回显 `liwenfuel 0.5.1 (LFS-1/LFS-2)`，`cost-table` 与 `spec` 合成摘要与
当次 Gate 的 CLI 一致；历史 `0.5.0` 回显 `liwenfuel 0.5.0 (LFS-1)`；可执行文件字节因构建目录不同而不做等值比较。

## 8. 记录模板

复现记录至少包含：源码 SHA、标签解引用、平台、工具链版本、依赖摘要、Gate 日志、
证据清单摘要、CLI 回显与 SHA-256、七个演示结果、自有模块 SHA-256、预算与处理决定。
缺少外部运行链接时，只能写成项目内复现，不能写成第三方采用。
