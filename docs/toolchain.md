# 工具链版本

DOC-09 §9.2 要求记录 `moon version` 的完整输出；任何升级都要重跑 `script/check.sh` 并更新本文件。

## 记录

| 项 | 值 |
| --- | --- |
| 基线 | `moon 0.1.20261218 (6ec65ea 2026-12-18)` |
| 编译器 | `moonc v1.0.0-rc3+59b6157b9 (2026-12-22)` |
| 记录日期 | 2026-12-25 |
| 测试引擎 | wasm5 0.1.1 源码；`script/build_wasm5.sh` 输出 `_build/wasm5/wasm5`，该 CLI 不提供 `--version` |

`moon version --all` 原始输出：

```
moon 0.1.20261218 (6ec65ea 2026-12-18)
moonc v1.0.0-rc3+59b6157b9 (2026-12-22)
moonrun 0.1.20261218 (6ec65ea 2026-12-18)
```

## 依赖

见 `moon.mod`：`moonbitlang/wasm5@0.1.1`、`moonbitlang/x@0.5.6`、`moonbitlang/async@0.22.10`。
MoonBit 核心库为 `1.0.0-rc3+59b6157b9`，随锁定工具链安装。

## 目标

`preferred_target = "native"`，因为模块根包含 native-only 的 CLI 可执行包；库包仍由
CI 与 `script/check.sh` 显式覆盖 `wasm`、`wasm-gc`、`js`、`native` 四个目标。
CLI 与引擎适配器限 native。

## 2026-11-28 工具链迁移

- `moonbitlang/async` 0.20.2 在 0.1.20261126 下无法编译（`impl` 方法未显式
  `extend`），升级到 0.22.10。
- 编译器要求显式转换：`Int64::from_int(x)` → `x.to_int64()`，
  `UInt64::extend_uint(x)` → `x.to_uint64()`；共替换 56 处，覆盖 `src` 与 `cmd`。
- `cmd/liwenfuel` 不再直接依赖 `moonbitlang/async` 包，只保留
  `async/process`、`async/fs`、`async/stdio` 子包。
- 迁移后 `script/check.sh` 全绿；证据见 `docs/evidence/check-summary.md`。

## 2026-12-11 工具链迁移

- 上游 `latest` 归档从 `0.1.20261126` 变为 `0.1.20261207 (454d7df 2026-12-07)`，`moonc` 从 `v1.0.0-rc1+3c0520448` 变为 `v1.0.0-rc2+ca74ebe6d`；版本化归档仍返回 403，无法按版本固定 URL，因此更新 `script/toolchain.lock` 中的三个平台归档与 core 摘要。
- 新工具链的 `[4067]` 正文变为 “Executable packages must define a `fn main` entry point.”；`script/declaration_test.py` 同时接受新旧正文，错误码与包声明边界不变。
- 同一份 `examples/moonbit_add` 源码在新 `moonc` 下产出不同的 `lib.wasm`；制品摘要从 `4604bc63…` 变为 `1e623b7c…`，`script/corpus_report.py` 同步更新该案例，语料回归为 34 ok + 4 declared-unsupported、0 regression。
- 四个后端检查、集成测试、Schema、证明与发布资产在完整门禁中保持不变；证据见 `docs/evidence/check-summary.md`。

## 2026-12-25 工具链迁移

- 上游 `latest` 归档于 2026-12-23 从 `0.1.20261207` 变为 `0.1.20261218 (6ec65ea 2026-12-18)`，`moonc` 从 `v1.0.0-rc2+ca74ebe6d` 变为 `v1.0.0-rc3+59b6157b9`；版本化归档仍返回 403，因此更新 `script/toolchain.lock` 与 `examples/ci_action_demo/toolchain/script/toolchain.lock` 的三个平台归档与 core 摘要。
- 新工具链下 30 个 `pkg.generated.mbti` 的首行生成注释由 `// Generated using \`moon info\`, DON'T EDIT IT` 变为 `// Generated file, DON'T EDIT IT`（无签名差异）。
- 同一份 `examples/moonbit_add` 源码在 `moonc v1.0.0-rc3+59b6157b9` 下产出新的 `lib.wasm`（`1e623b7c…` → `c5011e09…`）；`script/corpus_report.py` 同步更新该制品摘要。

## CI 版本与内容锁定

`script/toolchain.lock` 固定 MoonBit、moonc、core 以及三个支持平台的工具链归档
SHA-256。上游版本化归档仍返回 403，因此安装脚本下载 `latest` 后强制校验锁定摘要；
内容发生变化就失败，不会静默升级。安装后再精确核对 `moon`、`moonc`、`moonrun`
版本，详见 `script/check-toolchain.sh`。

首次安装生成 `$MOON_HOME/.liwenfuel-toolchain.sha256`，记录 `bin` 与 `lib` 下每个
文件和符号链接的 SHA-256。复用安装时重新计算完整清单并逐字节比较；清单缺失、
内容变化或版本不符都会拒绝。没有清单的旧安装应使用新的 `MOON_HOME`，不做无校验迁移。

CI、fuzz 工作流与消费者 Action 都调用 `script/install_moonbit.sh`，使用
`RUNNER_TEMP` 下的独立目录。本地复现可用：

```sh
MOON_HOME="$PWD/_build/moonbit" sh script/install_moonbit.sh
export PATH="$PWD/_build/moonbit/bin:$PATH"
moon update
sh script/check-toolchain.sh
```

`script/toolchain_test.py` 覆盖摘要格式、精确版本拒绝、内容清单缺失、已验证复用、
内容篡改拒绝和非空安装目录保护。

## 外部工具

| 工具 | 版本 | 用途 | 安装 |
| --- | --- | --- | --- |
| wasm-tools | 1.263.0 | 独立解码/校验插桩产物（P0-4） | `cargo install wasm-tools --version 1.263.0 --locked --root temp/tools/cargo-bin` |
| WABT | 1.0.42 | 官方套件 WAT→Wasm 转换、`wasm-validate` 第二校验器 | `brew install wabt` |
| node | 24.15.0 | V8 同实例执行器、C0–C4、基准；`examples/lia/public-vectors.json` 记录 V8 版本，版本不一致会让门禁工作区变脏 | 系统安装；CI 用 `actions/setup-node@v4.4.0` 固定 24.15.0 |
| python3 | 3.12 | schema 校验、证据清单、大规模模块生成 | 系统安装 |
| z3 | 5.3.0 | `moon prove src/proof_lemmas` 形式化引理放电（D-9，3/3 proved） | 系统/Python 安装或 `apt-get install z3` |
| cosign | v3.1.6 | 校验 GitHub Actions 无密钥 OIDC Sigstore bundle（D-3） | 官方 release 锁定二进制（见 `release-sign.yml`） |

`script/external_validate.sh` 依次查找 `WASM_TOOLS`、`temp/tools/cargo-bin/bin/wasm-tools`、
`PATH`；都找不到时退出 77，门禁记为 `not executed`，不记为通过。

## 内嵌 V8 执行器

发布到 mooncakes 的 CLI 只是单个可执行文件，`script/v8_exec.mjs` 不会随包安装。
因此该文件在构建时嵌入 `cmd/liwenfuel/v8_exec_embed.mbt`，运行时始终把内嵌源码写入
本次调用独占的暂存目录再交给 node，不读取当前工作目录下的同名脚本。
`LIWENFUEL_V8_EXEC` 只提供候选源码路径；候选字节必须与内嵌源码的 SHA-256 完全一致，
实际执行仍使用重新写入私有暂存目录的副本，不一致即 fail-closed。
暂存目录权限为 `0700`，模块与执行器文件权限为 `0600`。

修改 `script/v8_exec.mjs` 后必须运行：

```sh
python3 script/embed_v8_exec.py
```

`script/check.sh` 的 1b 步会检查生成文件是否过期。

## wasm5 双运行时

上游 wasm5 0.1.1 声明 `moonbitlang/async@0.20.2`，与当前锁定核心不兼容。
`script/build_wasm5.sh` 把依赖源码复制到临时目录，仅在该隔离副本中将 async 改为
项目已锁定的 0.22.10，x 保持 0.5.6，然后构建独立测试引擎。脚本记录上游源码摘要、
隔离构建输入摘要和实际 CLI 二进制摘要，并用 `const.metered.wasm --invoke run`
做返回值 42 的 smoke。二进制摘要用于标识当次产物，不宣称跨路径 bit-for-bit 可复现。

```sh
sh script/build_wasm5.sh | tee docs/evidence/wasm5-build.txt
LIWENFUEL_WASM5="$PWD/_build/wasm5/wasm5" sh script/check.sh
```

CI 在原生 CLI 后执行同一构建，写入 `docs/evidence/wasm5-build.txt`，并导出
`LIWENFUEL_WASM5`。Gate 要求该路径可执行且 smoke 返回 42，再把路径、SHA-256 和
smoke 结果写入 `docs/evidence/wasm5-engine.txt`。未配置时相关测试明确记为未执行，
不能进入全绿条件。

## Wasmtime 同实例探测

可用 `python3 script/wasmtime_probe.py` 评估第二个 SameInstance Runtime。命令需要已构建的 CLI、Node.js 和 Python `wasmtime`。它用同一份经 original-bound 验证的 LFS-1 插桩制品，对照 V8 与 Wasmtime 的调用结果、Fuel 账本和 trap 后状态。评估走 Wasm 导出的 LFS-1 ABI，结果不计入 Wasmtime 自带的 Fuel 模型。

## 官方套件与 WABT

`script/spec_suite.sh` 默认遍历
`.mooncakes/moonbitlang/wasm5/test/reference_tests` 下全部 98 个 `.wast`，
抽取每个文件的首个模块，用原生 `wat2wasm`（或 `WABT_DIR` 指向的 npm
`wat2wasm.mjs`）转成二进制，再走 `instrument → verify`。结果按 ok、rejected、
wat_rejected、no_module 分类，分类之和必须等于语料数；只有 ok 计入通过。
`LIWENFUEL_SPEC_SEEDS` 可把范围收窄到固定种子集。

`script/external_validate.sh` 在 `wasm-validate` 可用时，对 wasm-tools 已接受的
每个插桩输出再做一次 WABT 校验；WABT 自己就无法接受的原模块记为
`wabt-unsupported-input`，不进入差分，也不冒充通过。

## 升级流程

1. 升级 MoonBit 工具链，记录新的 `moon version` 到本文件。
2. 更新 `script/toolchain.lock` 的工具链归档与 core SHA-256，并重新安装验证。
3. 若 wasm5 或 async 版本变化，重新生成隔离构建并核对源码、构建输入和引擎摘要。
4. 重跑 `script/check.sh`（四后端 check/test、确定性、语料回归、一致性向量）。
5. 若跨后端黄金摘要变化，确认变化来自预期改动后，更新 `docs/evidence/check-summary.md`。

## 关于 `moon fmt`

当前工具链的 `moon fmt` 会做语义迁移（例如把 `Int` 改写为 `Int32`），而不是仅调整空白；在现有代码库上运行会改写数十个文件。因此 DOC-09 §9.5 的 `fmt 后无 diff` 门禁在升级到目标工具链并接受该迁移之前无法通过。建议单独作为一个迁移提交处理，不要与功能改动混提。
