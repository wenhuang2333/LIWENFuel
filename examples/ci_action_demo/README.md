# 独立消费者接入夹具

本目录是一个可单独复制到其他 MoonBit 仓库的最小消费者项目：它不导入
LIWENFuel 的 MoonBit 包，只提供 `add3` 导出和 GitHub Actions 工作流。
`toolchain/script/` 随夹具保存安装器、精确版本检查器和版本锁，三个文件必须与
LIWENFuel 源码树中的同名文件逐字节一致；`script/audit_test.py` 会检查这一点。

## 本地复核

在 LIWENFuel 候选源码树中运行：

```sh
bash demo/05-ci-action.sh
```

脚本在本目录构建 `lib.wasm`，调用候选 Action 的同一审计入口。预算 7 应通过，
预算 6 应以退出码 1 阻断，并保留本次 `audit-v1` 诊断。

工作流可以通过 `max-growth-permille` 限制插桩体积与原件的比值，通过 `baseline` 读取已验收提交的审计摘要。`require-baseline: "true"` 将规则身份、导出或策略不一致的基线阻断在准入阶段。基线由已通过的工作流提供，PR 候选只提供当次制品。

`symbolic-params` 接收逗号分隔的参数区间，例如 `0:0:1024`。同时提供 `invoke-args-json: "[1024]"` 时，Action 在独立验证后调用 `run --under-bound --admission-only`，归档表达式、参数域、实参和值，判定仅覆盖这次调用。执行入口使用 `run --under-bound --original` 复查同一约束。仅有条件上界报告时，Action 保留诊断并阻断准入。

本地候选构建可通过受信工作流的 `cli-path` 指向已构建的 CLI。Action 会检查 CLI 版本，再使用该路径执行审计。配置条件准入时，CLI 须支持 `--admission-only`。

审计后还可选启用版本回放门禁：`version-baseline` 指向已验收 CLI 的 `version-replay-record-v1`，`version-vector-pack` 指向同一 `version-vector-pack-v1`；工作区须能按包内相对路径读取模块，并安装 `node` 供 V8 观测。Action 用候选 CLI 重放 `instrument`、`verify` 与 `run`，全部一致时输出 `agree`，任一观察分歧、缺失输入或畸形报告都会失败，比较记录归档为 run 目录下的 `version-replay.json`。

成本基线门禁独立于版本回放：`cost-baseline` 指向已验收 CLI 的 `cost-baseline-v1`，Action 用候选 CLI 的 `spec --json` 与 `cost-table --json` 复放规则身份、燃料声明、动态公式和逐操作码成本。全部一致时输出 `match`，任一漂移则失败，文本报告归档为 run 目录下的 `cost-baseline.txt`。该门禁不需要 `node` 或工作区模块。

只复核随夹具分发的锁定工具链时，可使用已有安装目录：

```sh
MOON_HOME="$PWD/_build/toolchain-content-test" sh examples/ci_action_demo/toolchain/script/install_moonbit.sh
```

## GitHub 工作流

`.github/workflows/audit.yml` 将 checkout 固定在完整提交，Action 引用固定提交
`2dedcad7e799940e808f218a90fb2afd7b3212b1`，不使用浮动分支。工具链由夹具内的锁定脚本安装，
归档 SHA-256、core SHA-256、精确版本和逐文件内容清单任一不符都会失败。Action 的默认 CLI 版本已推进到 `0.5.1` 候选；本夹具的 `.github/workflows/audit.yml`
因受 `docs/evidence/provenance.json`（由 `provenance.sig` 签名）SHA-256 追踪，仍保持
`v0.5.0`（`zhanshishan/liwenfuel/cmd/liwenfuel@0.5.0`），待 `v0.5.1` 标签发布与重签时一并升级
（见 `docs/V0.5.1-RELEASE-CHECKLIST.md`）。

## 状态与限制

- 这是项目内的独立消费者布局和真实本地审计，不是外部团队已经采用的记录。
- 公开 `0.5.0` 包安装后回显 `liwenfuel 0.5.0 (LFS-1)`；历史 `0.1.1` 包回显 `0.1.0`，
  Action 的精确版本检查会拒绝它。外部仓库的真实运行链接仍待产生。
- 真实外部采用需要独立仓库、公开运行链接、分支保护和处理决定；本目录不预填这些证据。
