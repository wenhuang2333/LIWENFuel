# LIWENFuel

[![CI](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/ci.yml/badge.svg)](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/ci.yml)

> 把 Wasm 的燃料计量从“某个运行时的内部机制”，变成一份有规格、可移植、
> 能被第三方验算的“模块变换 + 验证器 + 静态上界分析”，用纯 MoonBit 实现。

LIWENFuel 是引擎无关（engine-agnostic）的 WebAssembly 指令级燃料计量内核。
它输出标准 Wasm 模块，不要求引擎提供任何计量钩子；同一模块在已配置适配器的运行时（当前为 wasm5 与 V8）上按同一规则计量。

- **引擎无关**：输出标准 Wasm，计量以可变全局 + 内联片段实现，不新增 import。
- **可独立验证**：验证器只依赖解码器与成本表，用擦除等价证明“去掉计量代码后
  恰好得到原模块”，且每条被执行的指令都被预先计费。
- **可静态求上界**：对无循环、无递归、无间接调用的导出函数给出可证明的最坏燃料。
- **规格化**：LFS-1 把成本模型、ABI、语义与验证规则写成规格（见 `docs/LFS-1.md`）。

## 安装

需要锁定版本的 MoonBit 工具链；源码仓库可用 `script/install_moonbit.sh` 安装并校验摘要。
公开 Mooncakes `0.2.0` 包实测回显 `liwenfuel 0.2.0 (LFS-1)`，与包版本一致；历史 `0.1.1`
包回显 `0.1.0`，消费者 Action 对它 fail-closed。

从 mooncakes.io 安装固定 CLI 版本：

```sh
moon install zhanshishan/liwenfuel/cmd/liwenfuel@0.2.0
```

在其它 MoonBit 项目中作为库使用：

```sh
moon add zhanshishan/liwenfuel@0.2.0
```

## 快速开始

```sh
# 从源码构建 CLI
moon build cmd/liwenfuel --target native
BIN=_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe

# 仓库自带的最小模块：examples/add.wasm（源码 examples/add.wat）
$BIN instrument examples/add.wasm -o /tmp/add.metered.wasm --report /tmp/add.report.json
$BIN verify /tmp/add.metered.wasm --original examples/add.wasm
$BIN bound examples/add.wasm --export run
$BIN inspect /tmp/add.metered.wasm
$BIN cost-table
```

预期输出（节选）：

```
instrumented examples/add.wasm -> /tmp/add.metered.wasm
  rule_id=29c4f2e4f979920a
  charge_points=1 max_segment_cost=3
ok: 1 functions, 1 charge points, max_segment_cost=3
  verification_level=original-bound
run: Bounded(3)
```

在真实引擎上执行（V8 适配器不需要 wasm5；执行器已内嵌在 CLI 中）：

```sh
$BIN run /tmp/add.metered.wasm --invoke run --engine v8 --fuel 100
```

真实 MoonBit 工程示例（构建 → 分析 → 插桩 → 验证 → 执行）：

```sh
sh examples/moonbit_add/run.sh
# add3: Bounded(7)
# "fuel_used": 7, "result": "6"
```

需要 wasm5 时，可由仓库脚本构建独立测试引擎：

```sh
sh script/build_wasm5.sh
export LIWENFUEL_WASM5="$PWD/_build/wasm5/wasm5"
$BIN run /tmp/add.metered.wasm --invoke run --fuel 100
```

宿主侧的使用约定：每次调用导出函数前先 `__lf_fuel_set(budget)`；
调用返回后用 `budget − __lf_fuel_get()` 读取实际消耗；捕获 trap 后读
`__lf_status`，为 1 即耗尽，并丢弃该实例。

## 完整门禁

```sh
MOON_HOME="$PWD/_build/moonbit" sh script/install_moonbit.sh
export PATH="$PWD/_build/moonbit/bin:$PATH"
moon update
sh script/build_wasm5.sh | tee docs/evidence/wasm5-build.txt
LIWENFUEL_WASM5="$PWD/_build/wasm5/wasm5" sh script/check.sh
```

安装脚本校验工具链归档与 core 摘要，并为 `bin`、`lib` 生成逐文件内容清单；重复安装必须同时通过内容清单和精确版本检查。wasm5 构建在临时副本中使用项目锁定的 async 0.22.10，记录源码、构建输入和引擎二进制摘要。

## 子命令

| 子命令 | 用途 |
| --- | --- |
| `instrument` | 注入计量，输出插桩模块与 JSON 报告 |
| `verify` | 独立验证；给定原模块时做完整擦除等价 |
| `inspect` | 解码并报告结构、分段与成本分布 |
| `cost-table` | 打印成本表与 `rule_id` |
| `bound` | 静态最坏燃料上界 |
| `run` | 经引擎适配器执行 |
| `conform` | 运行一致性向量 |

## 现状与证据

核心库（`wasm`、`cost`、`plan`、`instrument`、`verify`、`cert`）在
`wasm`、`wasm-gc`、`js`、`native` 四后端通过测试；CLI 与引擎适配器限 native。
同一输入在四后端产出逐字节相同的插桩模块（黄金摘要一致）。

2026-11-29 的候选树验证使用仓库构建的 wasm5 实际执行了引擎级测试。
候选树验证已通过四后端检查、151 项集成、16 项 Schema、变异、示例、演示、LIA、
语料和外部验证；本地 Action 契约已通过。消费者工作流的 Action pin 固定在已推送的候选提交
`976029d692debcc7830ba880cded3e638abe4983`，CLI 版本取 `0.2.0`。完整 Gate 的当次判定以
`docs/evidence/check-summary.md` 与 `docs/evidence/release-identity.json` 为准。

- **引擎测试**：集成测试 151/151 执行通过，0 条因缺 wasm5 跳过。
- **T5 / T6**：原始与插桩模块在 wasm5 上返回相同结果；`fuel=N` 通过且余量 0，
  `fuel=N−1` 在调用前耗尽，无限循环在插桩后有界时间 trap。
- **双运行时对照**：`conform` 3/3 向量通过；conformance lab 的 2 个向量在
  wasm5 与 V8 上语义结果一致（2/2 comparable），Trap 与 Fuel Ledger 因观测
  阶段不同单列为 not_comparable。
- **C0–C4**：在 V8 运行时上 C0 2/2、C1 2/2、C2 1/1、C3 3/3、C4 30/30 全部通过。
- **官方套件**：98 个官方 `.wast` 中 65 个完成 instrument → verify，9 个按
  LF-E002 拒绝，23 个无法由 WABT 转成二进制，1 个抽不出模块，0 失败。
- **消费者审计**：本地 Action 契约与 `audit-v1` Schema 通过；发布 pin 审计拒绝旧提交，
  完整 Gate 因此停止。Action 对安装失败、run 串用、模块快照变化和不完整报告均拒绝并保留本次诊断。
- **LIA 0.1**：18/18 回归通过，0 skipped；4 个向量族、7 个案例生成 7 个 Manifest，
  全部通过 Schema。不同 Cost Model 的燃料值保持不可比较。
- **MWCBS**：37 条真实语料中 34 ok、3 个固定拒绝、0 regression；六维结果和
  runtime / adapter capability / observation stage 矩阵记录在 `docs/MWCBS.md`。
- **发布资产**：37 个规格、Schema、向量、报告和示例文件形成版本化摘要清单；
  发布身份、证据提交、标签与消费者安装记录由 `docs/RELEASE-INDEX.md` 串联。

可复现的数字由 `script/check.sh` 生成，证据在 `docs/evidence/`：

| 文件 | 内容 |
| --- | --- |
| `check-summary.md` | 门禁摘要与跨后端黄金摘要 |
| `evidence-manifest.json` | 源码 SHA、工具链、依赖摘要、全部证据与目录外发布资产的 SHA-256 |
| `release-assets.json` | 37 个版本化发布资产的角色、字节数与 SHA-256 |
| `release-identity.json` | 受测源码、证据提交、标签、包、CLI、工具链、依赖和命令状态；未发布时明确阻断 |
| `cli-identity.txt` | 候选 CLI 版本、路径、实际二进制 SHA-256 与自描述输出摘要 |
| `public-install.txt` / `consumer-install.json` | 公开包安装回显、自描述摘要与可执行文件摘要 |
| `wasm5-build.txt` / `wasm5-engine.txt` | wasm5 隔离构建输入与实际引擎摘要、smoke 结果 |
| `audit-contract.txt` | 消费者 Action 的 run 身份、快照、报告契约和失败归档回归 |
| `mutation-report.md` | M01–M27 变异杀伤报告 |
| `fuzz.txt` / `fuzz-nightly.txt` / `fuzz-release.txt` | 当次 Gate 执行 PR 400 次；夜间 10,000、发布 20,000 为工作流预算，本次未执行 |
| `benchmark.md` | 27 个模块（含 1 MiB）的 instrument / verify / bound 延迟、RSS 与长时漂移 |
| `external-validator.txt` | wasm-tools 与 WABT `wasm-validate` 对原模块与插桩制品的独立校验 |
| `spec-suite.txt` | 98 个官方 `.wast` 的分类统计与失败数 |
| `schema-check.txt` | 17 条 CLI JSON 契约与 2 个严格结尾负例的 schema 校验结果 |
| `runtime.txt` / `levels.txt` | 同次 conform、差分、并发与 C0–C4 分级结果 |
| `moonbit-example.txt` | 真实 MoonBit 工程端到端输出 |
| `lia-test.txt` / `lia-report.txt` | LIA 18 项回归与 4 族 7 案例公开向量报告 |
| `corpus.json` / `corpus.md` | MWCBS 37 条语料、六维状态和运行时矩阵 |
| `calibration.md` | 成本表校准样本 |
| `bugs.md` | 开发中真实发现并修复的 11 个缺陷 |
| `dynamic-boundary.md` | FR-07 动态成本边界实测 |

## 发布

- 发布源码版本 0.2.0，Apache-2.0；发布标签、证据提交与受测源码提交记录在
  `docs/evidence/release-identity.json`。
- 发布入口见 `docs/RELEASE-INDEX.md`；身份清单未标记 `released` 时不能当作正式发布。
- 公开 Mooncakes `0.2.0` 包安装后回显 `liwenfuel 0.2.0 (LFS-1)`，与候选 CLI 一致。
- GitHub: <https://github.com/wenhuang2333/LIWENFuel>
- mooncakes: <https://mooncakes.io/docs/zhanshishan/liwenfuel>

## 已知边界

- `--emit call`（FR-15）尚未接线：传入会报用法错误，只发射 inline 片段。
- `run --fuel` 在子进程适配器下无法设置预算，会报错退出 4；用 `instrument --start-fuel` 设定初始预算。
- 异常处理、GC、多内存按 `LF-E002` 拒绝（与 `docs/LFS-1.md` §4.10 一致）。
- 引擎执行限 native，经 `LIWENFUEL_WASM5` 指定外部 wasm5。
- 证书只做绑定，不做数字签名（ADR-007）。
