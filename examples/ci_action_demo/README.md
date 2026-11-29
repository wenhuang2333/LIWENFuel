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

只复核随夹具分发的锁定工具链时，可使用已有安装目录：

```sh
MOON_HOME="$PWD/_build/toolchain-content-test" sh examples/ci_action_demo/toolchain/script/install_moonbit.sh
```

## GitHub 工作流

`.github/workflows/audit.yml` 将 checkout 和 Action 固定在完整提交，不使用浮动标签。
工具链由夹具内的锁定脚本安装，归档 SHA-256、core SHA-256、精确版本和逐文件内容清单
任一不符都会失败。当前 Action 引用 `fd2b2c1b0cfe00f588a750f514850b41645ee2dd`，
它是候选基线，不是本轮尚未提交的修复；发布新版本后必须改用经复核的发布提交，并重新
从公开入口安装核验 CLI 身份。

## 状态与限制

- 这是项目内的独立消费者布局和真实本地审计，不是外部团队已经采用的记录。
- 当前公开 Mooncakes `0.1.1` 的 CLI 回显仍为 `liwenfuel 0.1.0`，因此不能把该工作流写成
  已通过的公开安装证明。
- 真实外部采用需要独立仓库、公开运行链接、分支保护和处理决定；本目录不预填这些证据。
