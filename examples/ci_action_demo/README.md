# 第三方项目接入示例

`../moonbit_add` 是一个不使用 LIWENFuel 开发的普通 MoonBit 库。把
`.github/workflows/audit.yml` 复制到它的仓库根目录后，每次 push / PR 会：

1. 用 MoonBit 构建 `lib.wasm`；
2. 调用 LIWENFuel Action 对 `add3` 求静态上界、插桩并独立验证；
3. 上界超过 `budget: 7` 或验证失败时以非零退出码阻断合并；
4. 上传 `liwenfuel-audit/` 下的 JSON 报告与插桩模块。

Action 位于本仓库 `.github/actions/liwenfuel-audit/`，通过 mooncakes 安装
`zhanshishan/liwenfuel` CLI。示例引用 `@v0.1.1`；该标签发布前，请改用当前
已发布标签或在本地用 `demo/05-ci-action.sh` 跑同一逻辑。
