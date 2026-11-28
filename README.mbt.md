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

需要 MoonBit 工具链（`moonc` 1.0.0-rc1 或更新）。从 mooncakes.io 安装 CLI：

```sh
moon install zhanshishan/liwenfuel/cmd/liwenfuel
```

在其它 MoonBit 项目中作为库使用：

```sh
moon add zhanshishan/liwenfuel@0.1.1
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

需要 wasm5 时：

```sh
export LIWENFUEL_WASM5=/path/to/wasm5
$BIN run /tmp/add.metered.wasm --invoke run --fuel 100
```

宿主侧的使用约定：每次调用导出函数前先 `__lf_fuel_set(budget)`；
调用返回后用 `budget − __lf_fuel_get()` 读取实际消耗；捕获 trap 后读
`__lf_status`，为 1 即耗尽，并丢弃该实例。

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

2026-11-28 的本轮门禁在配置了 wasm5 的环境实际执行了引擎级测试，
`check-summary.md` 中“未执行项”为空：

- **引擎测试**：集成测试 142/142 执行通过，0 条因缺 wasm5 跳过。
- **T5 / T6**：原始与插桩模块在 wasm5 上返回相同结果；`fuel=N` 通过且余量 0，
  `fuel=N−1` 在调用前耗尽，无限循环在插桩后有界时间 trap。
- **双运行时对照**：`conform` 3/3 向量通过；conformance lab 的 2 个向量在
  wasm5 与 V8 上语义结果一致（2/2 comparable），Trap 与 Fuel Ledger 因观测
  阶段不同单列为 not_comparable。
- **C0–C4**：在 V8 运行时上 C0 2/2、C1 2/2、C2 1/1、C3 3/3、C4 30/30 全部通过。
- **官方套件**：98 个官方 `.wast` 中 65 个完成 instrument → verify，9 个按
  LF-E002 拒绝，23 个无法由 WABT 转成二进制，1 个抽不出模块，0 失败。

可复现的数字由 `script/check.sh` 生成，证据在 `docs/evidence/`：

| 文件 | 内容 |
| --- | --- |
| `check-summary.md` | 门禁摘要与跨后端黄金摘要 |
| `evidence-manifest.json` | 源码 SHA、工具链、依赖摘要与每个证据文件的 SHA-256 |
| `mutation-report.md` | M01–M27 变异杀伤报告 |
| `fuzz.txt` / `fuzz-nightly.txt` / `fuzz-release.txt` | PR 400、夜间 10,000、发布 20,000 次 fuzz |
| `benchmark.md` | 27 个模块（含 1 MiB）的 instrument / verify / bound 延迟、RSS 与长时漂移 |
| `external-validator.txt` | wasm-tools 与 WABT `wasm-validate` 对原模块与插桩产物的独立校验 |
| `spec-suite.txt` | 98 个官方 `.wast` 的分类统计与失败数 |
| `schema-check.txt` | 13 条 CLI JSON 契约的 schema 校验结果 |
| `moonbit-example.txt` | 真实 MoonBit 工程端到端输出 |
| `calibration.md` | 成本表校准样本 |
| `bugs.md` | 开发中真实发现并修复的 10 个缺陷 |
| `dynamic-boundary.md` | FR-07 动态成本边界实测 |

## 发布

- 版本 0.1.1，Apache-2.0。
- GitHub: <https://github.com/wenhuang2333/LIWENFuel>
- mooncakes: <https://mooncakes.io/docs/zhanshishan/liwenfuel>

## 已知边界

- `--emit call`（FR-15）尚未接线：传入会报用法错误，只发射 inline 片段。
- `run --fuel` 在子进程适配器下无法设置预算，会报错退出 4；用 `instrument --start-fuel` 设定初始预算。
- 异常处理、GC、多内存按 `LF-E002` 拒绝（与 `docs/LFS-1.md` §4.10 一致）。
- 引擎执行限 native，经 `LIWENFUEL_WASM5` 指定外部 wasm5。
- 证书只做绑定，不做数字签名（ADR-007）。
