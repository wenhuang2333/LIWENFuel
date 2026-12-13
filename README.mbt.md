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
公开 Mooncakes 最新包是 `0.4.0`，安装后回显 `liwenfuel 0.4.0 (LFS-1)`，与包版本一致；
历史 `0.2.0` 包回显 `liwenfuel 0.2.0 (LFS-1)`，`0.1.1` 包回显 `liwenfuel 0.1.0 (LFS-1)`，
消费者 Action 对版本不符的包 fail-closed。

从 mooncakes.io 安装固定 CLI 版本：

```sh
moon install zhanshishan/liwenfuel/cmd/liwenfuel@0.4.0
```

在其它 MoonBit 项目中作为库使用：

```sh
moon add zhanshishan/liwenfuel@0.4.0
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

真实 MoonBit `wasm-gc` 工程示例（构建 → 准入 → 类型结构图 → 指令清单）：

```sh
sh examples/moonbit_gc/run.sh
# rejected: LF-E002 GC (array type) at offset 11
# types=22 bodies=17 instructions=36
```

`gc-restricted-2` 把同一份产物接入 GC 站点与 Core 指令的统一预扣：

```sh
$BIN gc-instrument examples/moonbit_gc/probe.wasm \
  --profile gc-restricted-2 -o /tmp/probe.metered.wasm
# instrumented-dynamic sites=36 precharge=161 runtime=4

$BIN gc-check-instrument examples/moonbit_gc/probe.wasm /tmp/probe.metered.wasm \
  --profile gc-restricted-2
# verified expected_sites=36 checked_sites=36 erased_bytes_equal=true (core 129/129)

$BIN gc-run examples/moonbit_gc/probe.wasm /tmp/probe.metered.wasm \
  --profile gc-restricted-2 --export _start --engine v8 --fuel 100000000
# passed; sites=165 static_cost_total=950; printed=5\n6; charged=595; bound: none
```

一键运行四幕 30 秒核心能力演示（符号上界 142/141 准入 → 5 类字节篡改瞬杀 → 真实 `wasm-gc` `Map` 计量与独立 Python 收据复核 → Component 1 字节定位）：

```sh
sh demo/00-killer-30s.sh
```

五份真实 MoonBit `wasm-gc` 业务程序实测（`examples/moonbit_gc/business/*.wasm`）：

| 业务程序 | 原始 → 插桩大小（膨胀） | GC 站点 / Core 分段 | 擦除等价 | V8 实扣 | 独立 Python 收据复核 |
| --- | ---: | ---: | --- | ---: | --- |
| `business_closure.wasm` | 4,407 B → 7,985 B（1.81×） | 49 / 143 | `verified` | 648 | `verified`（56 项） |
| `business_enum.wasm` | 4,362 B → 7,773 B（1.78×） | 45 / 139 | `verified` | 445 | `verified`（56 项） |
| `business_map.wasm` | 8,725 B → 16,794 B（1.92×） | 128 / 326 | `verified` | 3,741 | `verified`（56 项） |
| `business_nested.wasm` | 4,136 B → 7,445 B（1.80×） | 46 / 132 | `verified` | 438 | `verified`（56 项） |
| `business_string.wasm` | 3,737 B → 6,774 B（1.81×） | 34 / 128 | `verified` | 541 | `verified`（56 项） |

Core 计费的验收用例不依赖外部 wasm 工具，直接生成一个含 100 万次 Core 循环
的 Wasm-GC 模块，并要求预算 10 下必须耗尽，同时验证零成本段中的动态 Core 指令拒收：

```sh
python3 script/gc_core_metering_test.py
# gc-core-metering: ok (core sites 4, core cost 13, charged 12 under budget 10,
# class fuel_exhausted, zero-seg dynamic rejected)
```

在真实产物上生成计量计划：

```sh
$BIN gc-metering-plan examples/moonbit_gc/probe.wasm
# sites=36 static=31 immediate=1 dynamic=4
# static_precharge_total=41 static_complete=false

$BIN gc-check-plan examples/moonbit_gc/probe.wasm
# verified, sites expected=36 actual=36, mismatches=0

$BIN gc-check-cost
# verified, rules expected=31 actual=31, mismatches=0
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

## MoonBit 库 API

`zhanshishan/liwenfuel/src/liwenfuel` 是宿主侧门面，只接收和返回 `Bytes` 与
结构化类型，不读文件、不起进程：

```moonbit
let report = @liwenfuel.bound(module_bytes)
let metered = @liwenfuel.instrument_default(module_bytes)
let check = @liwenfuel.verify(metered.bytes, original=module_bytes)
let proof = @liwenfuel.prove_coverage(module_bytes, metered.bytes)
let manifest = @liwenfuel.identity_manifest()
```

| 分组 | 函数 |
| --- | --- |
| 计量与验证 | `default_cost_model`、`default_config`、`instrument`、`instrument_default`、`instrument_checked`、`instrument_checked_default`、`verify`、`rule_id` |
| 静态上界 | `bound`、`analyse` |
| 证明与身份 | `identity_manifest`、`prove_coverage`、`check_coverage` |
| 实验性 GC | `gc_instrument`、`gc_check_instrument`、`gc_core_charge_summary`、`gc_bound` |
| 实验性 Component | `component_graph`、`component_graph_diff` |

独立消费布局见 `examples/facade_consumer/`：它是单独的 `moon.mod`，通过
`moon.work` 把根模块作为工作区成员解析，只导入门面包；发布后可改成
`moon add zhanshishan/liwenfuel@0.4.0`。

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
| `receipt-status` | 分离证书历史记录与当前准入；旧规则证书保留历史记录 |
| `inspect` | 解码并报告结构、分段与成本分布 |
| `cost-table` | 打印成本表与 `rule_id` |
| `bound` | 静态最坏燃料上界 |
| `run` | 经引擎适配器执行 |
| `conform` | 运行一致性向量 |
| `contract-id` | 规范化 WIT 契约身份（C0 原型） |
| `abi-meter` | Canonical ABI 生成物的函数级静态分账（C1 原型） |
| `abi-boundary` | 单次导出调用的可达归属与预算边界检查（C2 原型） |
| `run-context` | 单层 A→B 预算上下文：外层剩余余额传入内层并写回（C3 原型） |
| `component-receipt` | 绑定契约、Canonical ABI、组件制品与两套 Core 收据（C4 原型） |
| `check-component-receipt` | 从作业与制品重算收据并逐字段比对（C4 原型） |
| `run-future` | 单续体 Future 预算：start、多次 poll 与一次 resume 共享预算，可选宿主取消与释放（C5 原型） |
| `run-stream` | 单流 Stream 预算：start 与重复 poll 共享预算，poll 返回待定/项/关闭，可选宿主取消与释放（C5 原型） |
| `gc-profile` | 打印关闭的 `gc-restricted-0` Wasm-GC Phase A 目录与摘要 |
| `gc-admit` | 按关闭 Profile 对模块做 fail-closed 准入分类，GC 构造返回 `LF-E002` 与绝对偏移 |
| `gc-type-graph` | 重建类型节结构图：rec group、subtype、func/struct/array、字段与引用类型（不改变准入） |
| `gc-type-check` | 检查 GC 类型引用界内且不越过所属 rec group、supertype 数量/种类/final、字段子类型（结构体按前缀扩展、数组精确比较）、函数签名、默认存储（`struct.new_default`/`array.new_default`）、字段访问的 packed 模式与可变性（含 `array.copy` 目标元素可变性）、`array.copy` 源/目标元素子类型（含结构等价）、`array.new_data`/`array.new_elem` 的段索引、存储种类与元素段声明类型、GC 与 Core 指令类型操作数、间接调用表索引与表元素类型、`table.get`/`set`/`grow`/`size`/`fill`/`init`/`copy` 与 `elem.drop` 的表/元素段索引和元素类型兼容、定义表默认值、活动元素段目标表与声明类型、`ref.func` 的函数索引界内与导出/元素段/全局/表初始化声明（start 不声明）、模块形状类型引用、表/内存 limits 最小值/最大值顺序（min/max 为任意 u32，按无符号语义比较）与 32 位内存 65536 页上限二十条规则（不改变准入） |
| `gc-check-type` | 用第二实现独立重建类型定义、supertype 与引用并复查类型检查；`--type-check FILE` 复核已发布报告的摘要与绑定（不改变准入） |
| `gc-inventory` | 列出代码节中的 GC 指令、子操作码、立即数与绝对偏移（不改变准入） |
| `gc-cost` | 打印评估中的 `gc-cost-v0` 成本规则、账本与独立摘要（不签发收据） |
| `gc-check-cost` | 用第二份独立规则表重建成本模型并逐项比对；`--cost FILE` 复核已发布模型的摘要与绑定 |
| `gc-metering-plan` | 把 GC 指令清单绑定到成本规则，区分静态预扣与运行期扣费站点（不插桩） |
| `gc-check-plan` | 用第二实现独立重建计量计划并逐项比对；`--plan FILE` 复核已发布计划的摘要与绑定（分析层，不验证插桩制品） |
| `gc-check-inventory` | 用第二实现独立重建 GC 指令、立即数与绝对偏移并逐项比对；`--inventory FILE` 复核已发布清单的摘要与绑定 |
| `gc-check-graph` | 用第二实现独立重建 GC 类型节结构并逐行比对；`--graph FILE` 复核已发布结构图的摘要与绑定 |
| `identity-manifest` | 汇总 Cost Model、Policy、ABI、Layout、Feature Profile、GC 与证明身份，输出 `identity-manifest-v1` |
| `check-identity` | 对照已发布身份向量检查摘要、ID、状态、格式存续与适配器能力变化，输出 `identity-compat-v1` |
| `proof-gate` | 按显式策略准入 Coverage/Bound 证明（CI 门禁） |

## 现状与证据

核心库（`wasm`、`cost`、`plan`、`instrument`、`verify`、`cert`）在
`wasm`、`wasm-gc`、`js`、`native` 四后端通过测试；CLI 与引擎适配器限 native。
同一输入在四后端产出逐字节相同的插桩模块（黄金摘要一致）。

`0.4.0` 发布 Gate 在干净源码提交上运行，使用仓库构建的 wasm5 实际执行引擎级测试，
并覆盖四后端检查、集成测试、Schema、变异、示例、演示、LIA、语料和外部验证；本地
Action 契约已通过。消费者工作流的 Action 引用 `v0.4.0` 标签，CLI 版本取 `0.4.0`。
完整 Gate 的当次判定以 `docs/evidence/check-summary.md` 与
`docs/evidence/release-identity.json` 为准。

- **引擎测试**：集成测试 157/157 执行通过，0 条因缺 wasm5 跳过。
- **T5 / T6**：原始与插桩模块在 wasm5 上返回相同结果；`fuel=N` 通过且余量 0，
  `fuel=N−1` 在调用前耗尽，无限循环在插桩后有界时间 trap。
- **双运行时对照**：`conform` 3/3 向量通过；conformance lab 的 2 个向量在
  wasm5 与 V8 上语义结果一致（2/2 comparable），Trap 与 Fuel Ledger 因观测
  阶段不同单列为 not_comparable。
- **wasmoon 第二运行时**：`script/wasmoon_crosscheck_test.py` 在 V8 与 wasmoon
  0.22.0 解释器上跑 GC 向量包并追加无环分支与无环调用夹具，9 个执行案例 0 分歧、4 个按原因跳过；真实
  MoonBit `wasm-gc` 产物生成的 499 字节组件由 wasmoon 校验并通过
  `add3(1,2,3) -> [6]`。wasmoon 不暴露 Fuel 账本，这一列只对照 stdout、完成与
  Trap，不替代 V8 账本。当次输出见 `docs/evidence/wasmoon-crosscheck.txt`，
  用法与边界见 `docs/WASMOON-CROSSCHECK.md`。
- **Component 外层图**：`component-inspect` 对上述真实组件读出 Core Module
  偏移/长度/摘要、Core Instance 连线、Alias、Canonical `lift` 选项与导出，
  越界实例、重复导出与畸形段 fail-closed；它不执行 Canonical ABI，也不递归
  解析嵌套组件。`component-check` 比较两份组件图并输出
  `component-graph-diff-v1`，把内层模块替换、连线/别名改动、字符串编码或
  `post-return` 选项变化、嵌套组件字节变化定位到具体字段路径；相同退出 0，
  有差异退出 3。`script/component_check_test.py` 21/21 通过。字段与边界见 `docs/COMPONENT-GRAPH.md`。
- **GC 运行期收据**：`gc-run --receipt` 在 V8 执行后签发 `gc-receipt-v1`，
  记录原始/插桩模块摘要、预算、起止 Fuel、扣费、结果、Trap 与引擎版本，并对
  规范正文取 SHA-256；`gc-check-receipt` 从收据独立重放这次执行，逐项核对
  Profile/成本模型/布局绑定、模块摘要与插桩关系、账本算术和运行期观测。
  `script/gc_receipt_test.py` 23/23 通过，覆盖耗尽时 `fuel_after=-2` 的负余额与
  四处字段篡改拒绝。`examples/reference_checker/receipt_check.py` 用 Python
  标准库独立重算同一组不变量（不导入 LIWENFuel），`script/reference_receipt_test.py`
  22/22 通过；它不执行 V8，运行期重放仍由 `gc-check-receipt` 负责。字段见
  `docs/GC-RECEIPT.md`。
- **GC 静态上界**：`gc-bound` 对全模块无循环、无运行期长度站点且全部可静态
  定价的导出函数给出 `gc-bound-v1` 上界；扫描覆盖所有函数体，避免非导出循环
  漏计。无分支、块、`return` 或调用报告 `straight-line-static`；含前向分支或
  无环直接调用图时报告 `acyclic-static`。调用图按调用点重数累加被调函数体，
  递归、间接调用与导入调用 fail-closed。`gc-run` 消费同一结果并报告
  `straight-line-static-upper` 或 `acyclic-static-upper`。5 个静态夹具的上界
  分别为 9、6、11、11、2；无环调用夹具的上界为 9，双重调用夹具为 18，预算
  等于上界时通过、低 1 时判为 `expected-difference`；探针与语料含循环，仍为
  `unbounded`。`script/gc_bound_test.py` 40/40 通过。
- **C0–C4**：在 V8 运行时上 C0 2/2、C1 2/2、C2 1/1、C3 3/3、C4 30/30 全部通过。
- **官方套件**：98 个官方 `.wast` 中 66 个完成 instrument → verify，8 个按
  LF-E002 拒绝，23 个无法由 WABT 转成二进制，1 个抽不出模块，0 失败。
- **消费者审计**：本地 Action 契约与 `audit-v1` Schema 通过；发布 pin 审计拒绝旧提交，
  完整 Gate 因此停止。Action 对安装失败、run 串用、模块快照变化和不完整报告均拒绝并保留本次诊断。
- **Action 证明门禁**：`.github/actions/liwenfuel-audit` 新增可选 `proof` / `proof-policy`
  输入；预算审计通过后从本次 run 目录取 `module.metered.wasm` 并调用 `proof-gate`，
  非 `admitted` 时步骤失败，报告归档为 `proof-gate.json`。CI 还可显式要求
  `required-profile`、`required-rule`、`required-proof-format` 与
  `required-verification-level`；准入后逐项核对，任一不等或格式非法即拒绝；
  `proof_gate_action_test` 106 项通过。公开 `0.4.0` 已提供 `proof-gate`，默认安装路径
  可直接使用，`cli-path` 仍可用于本地候选构建。
- **Action 身份门禁**：同一 Action 新增可选 `identity-vector` 输入；审计后调用
  `check-identity`，要求 `status=compatible` 且三个不兼容计数为零，报告归档为
  `identity-compat.json`；`identity_gate_action_test` 37 项通过。公开 `0.4.0` 已提供
  `check-identity`，默认安装路径可直接使用。
- **Action 版本回放门禁**：同一 Action 新增可选 `version-baseline` 与
  `version-vector-pack` 输入；审计后调用 `version_gate.sh`，用候选 CLI 重放向量包并
  对照历史基线，全部一致输出 `agree`，任一观察分歧或输入畸形即失败，报告归档为
  `version-replay.json`；`version_gate_action_test` 38 项通过。该门禁要求工作区提供
  基线、向量包及其模块，并需要 `node` 供 V8 观测。
- **Action 成本基线门禁**：同一 Action 新增可选 `cost-baseline` 输入；审计后调用
  `cost_gate.sh`，用候选 CLI 的 `spec --json` 与 `cost-table --json` 复放
  `cost-baseline-v1` 的规则身份、燃料声明、4 条动态公式与 209 条操作码成本，
  全部一致输出 `match`，任一漂移或畸形基线即失败，文本报告归档为
  `cost-baseline.txt`；`cost_gate_action_test` 34 项通过。该门禁只读取基线，
  不重算 Fuel，也不自动更新基线。
- **旧收据状态**：`receipt-status` 把证书声明与当前准入分成两个对象；历史一侧固定为
  `recorded-not-reverified`，当前一侧用 `cost-v1` 验证器重算。旧规则证书报告
  `historical-only` 并保留当前 `VF-401` 拒绝，未知成本模型明确报不支持；
  `receipt_status_test` 87 项通过。
- **发布包配对**：`docs/vectors/release/bundle-v1.json` 把 `core-mvp.1` 的规范文本、
  示例字节、7 项预期身份、2 个正向量、6 个反向量与 `cost-v1` 基线绑在一条记录里；
  `release_bundle_check.py` 校验路径、摘要与身份一致，`release_bundle_test` 60 项通过。
- **旧版回放**：`docs/vectors/version/` 固定 7 个可移植 MWCBS 向量与公开 `0.2.0`
  的基线观测；`version_replay.py` 在候选版上用同一向量重放 `instrument`、`verify`
  与 `run`，逐项比较语义投影，把差异归为输入域、规则、观测能力或规范歧义并保留
  双方原始输出；候选版对 0.2.0 基线实测 7/7 一致，`version_replay_test` 59 项通过。
- **跨工具分歧**：`tool_divergence.py` 用同一 7 个可移植向量和 3 个声明不支持的控制模块，
  分别运行 LIWENFuel `instrument`/`verify`、`wasm-tools validate` 与 WABT `wasm-validate`，
  保留每条观测的原始输出，按输入域、规则、观测能力或规范歧义分类；本轮实测 3 条
  `input-domain` 分歧，均为声明特征域与外部接受域的差异，`tool_divergence_test` 85 项通过。
- **LIA 0.1**：18/18 回归通过，0 skipped；4 个向量族、7 个案例生成 7 个 Manifest，
  全部通过 Schema。不同 Cost Model 的燃料值保持不可比较。
- **MWCBS**：38 条真实语料中 34 ok、4 个固定拒绝、0 regression；六维结果和
  runtime / adapter capability / observation stage 矩阵记录在 `docs/MWCBS.md`。
- **语料历史**：`corpus_history.py` 按 `id` 比较两份 `mwcb-report-v1`，把逐案例变化
  归为上游演进、尚未支持、验证回归、运行时差异、诊断修正与案例身份六类；
  `environment.differences` 另记平台、工具链、Node/V8/wasm5、CLI 与规则版本，
  不进入案例类别。0.2.0 与候选版实测 35 不变、3 变化（`unsupported=1`、
  `diagnostic-change=2`）及 2 项环境差异（CLI 摘要、wasm5 可用性），
  `corpus_history_test` 54 项通过。
- **可重放失败向量**：`failure_vector.py record` 从 `mwcb-report-v1` 的
  `regression_assets` 导出 `failure-vector-pack-v1`，只引用相对源路径与摘要；
  `replay` 先核对源/模块摘要，再运行 `inspect` 比较退出码与 `LF-E###`，WAST 向量
  按“首个模块”规则用 `wasm-tools parse` 重建。本轮 4 个向量的 4/4 重放一致，
  `failure_vector_test` 38 项通过。
- **性能基线与趋势**：`perf_baseline.py` 记录环境、构建身份、7 个模块三阶段的
  p50/p95、峰值 RSS 与 40 次长时漂移；`perf_trend.py` 按 10% 报告带比较两份基线，
  环境、构建目标或采样设置不一致时整体记为不可比；本轮 42 项比较中 41 在带内、
  1 项小模块计时越界，0 增删，`perf_trend_test` 63 项通过。
- **校准观测与趋势**：`calibrate.py --json` 写出 `calibration-observatory-v1`，
  保留 11 个 workload 的原始时间样本、p50/p95/p99、Fuel、字节数与 overhead /
  每毫秒 Fuel 比值；`calibration_trend.py` 按 10% 报告带比较两次观测，环境、规则
  身份或采样设置不一致时整体不可比。本轮 33 项比较中 22 在带内、11 项变化（7 个
  workload），11/11 Fuel 稳定，0 增删，`calibration_trend_test` 61 项通过。
- **统一身份清单**：`identity-manifest` 汇总 9 个独立身份与 17 个身份绑定格式，
  摘要由规范文本重算；`check-identity` 对照固定向量拒绝摘要、ID、状态、身份/格式/适配器
  删除与适配器能力位变化，格式的 `purpose` 不参与判定；适配器六位能力与
  `capabilities` 逐字段一致。
- **GC 公开向量**：`docs/vectors/gc/vector-pack-v1.json` 固定 47 个案例的准入、
  结构图、类型检查、类型复查、清单、计划与独立检查结果，`gc_vector_test` 复核
  3605 项状态/计数/摘要；向量描述当前关闭 Profile 的拒绝行为，不表示 GC 受支持。
- **证明公开向量**：`docs/vectors/proof/vector-pack-v1.json` 固定 8 个 Coverage/Bound
  证明案例与检查器假设集合，`proof_vector_test` 复核 290 项退出码、结果、检查项、
  反例码和摘要；正向 2、反例 4、未知格式 2，只描述研究原型检查器。
- **成本基线**：`docs/vectors/cost/baseline-v1.json` 固定 `cost-v1` 的 209 条逐操作码
  成本、燃料声明与 4 条动态公式，`cost_baseline_test` 只读复放；漂移报告规则身份变化
  与具体操作码差异，基线只随有意的成本版本变更更新。
- **GC 类型完整性**：`gc-type-check` 检查类型引用界内且不越过所属 rec group、supertype 数量/种类/final、
  字段子类型（结构体按前缀扩展、数组精确比较）、函数签名、默认存储（`struct.new_default`/`array.new_default`）、
  字段访问的 packed 模式与可变性（含 `array.copy` 目标元素可变性）、`array.new_data`/`array.new_elem` 的段索引、存储种类与元素段声明类型、GC 与 Core 指令类型操作数（含 `call_ref`/`return_call_ref`）、间接调用表索引界内且表元素类型为 `(ref null func)` 的子类型、`table.get`/`set`/`grow`/`size`/`fill`/`init`/`copy` 与 `elem.drop` 的表/元素段索引界内及 `table.init`/`table.copy` 的元素类型兼容、定义表默认值与 `0x40` 初始化表达式、活动元素段目标表与声明类型（索引式非空 `(ref func)`、表达式段可空、被动段跳过）、`ref.func` 的函数索引界内与导出/元素段/全局/表初始化声明（元素表达式与全局/表初始化声明其目标，start 不声明、索引式元素段函数索引列表界内）、`call`/`return_call`、`global.get`/`global.set`、`memory.init`/`data.drop` 的索引空间、`global.set` 目标全局可变（导入与定义全局）、需内存指令与活动数据段的内存存在性、`local.get`/`local.set`/`local.tee` 的局部索引界内（含参数与多组声明局部）、导出项目标索引界内（函数、表、内存与全局，含导入表）、导出名合法 UTF-8 且唯一、节序与重复节（类型/导入/函数/表/内存/全局/导出/start/元素/数据计数/代码/数据严格递增，重复出现同样以 `LF-E001` 拒绝）、DataCount 载荷与数据节条目数一致（不一致、缺失、空载荷与尾随字节均以 `LF-E001` 拒绝）、导入节结构（模块名/字段名 UTF-8、import kind 与描述符，tag 导入按 `LF-E002` 拒绝）与内存 limits（shared 必须声明 max，limits flags 按单字节读取，保留值与填充编码 `80 00` 均 fail-closed，memory64 拒绝）；表与内存总数按导入项与定义项相加，超过 1 由 `gc-admit` 按 `LF-E002` 拒绝、其余节载荷（表、全局、导出、start、元素与函数节的结构校验；导出 kind 与 start 尾随字节在解码阶段同样拒绝；导出 kind 4 的 tag 导出与 id 13 的 tag 节按 `LF-E002` 拒绝；参数、结果、全局、局部、`select`、表、导入表与元素段的未知类型字节按 `LF-E001` 拒绝，块类型 s33 索引按最多 5 字节的带符号 LEB 完整解码，负数、超长、位宽溢出与超出可寻址范围的索引按 `LF-E001`，padded 与 canonical 索引接受，v128 与 GC 块类型按 `LF-E002` 拒绝）、函数节与代码节函数体数一致（解码阶段 `LF-E001`）、start 入口 `[] -> []` 签名与常量表达式 `global.get` 的可见性/不可变性和结果类型兼容、`br_on_cast` 的 `castflags` 解码与源/目标引用类型兼容（含 rec group 长度/成员位置对齐）、代码节控制结构（分支标签界内、`else`/`end` 配对，准入同样拒绝未闭合块、多余 `end`、`else` 位于块外与 `br`/`br_if`/`br_table`/`br_on_null`/`br_on_non_null` 的越界标签）、模块形状类型引用、表/内存 limits 最小值/最大值顺序（min/max 为任意 u32，按无符号语义比较）与 32 位内存 65536 页上限，`gc-check-type` 用第二实现复查并绑定已发布报告；
  `gc_type_diff_test` 在 314 个类型/代码模块上与 `wasm-tools validate` 对照，
  145 个 `invalid` 与 58 个解析拒绝全部被外部拒绝，111 个双方接受；limits 的
  min/max 为任意 u32，按无符号语义比较，flags 按单字节读取，填充编码不是合法
  flags 0。
- **引用类型条件分支**：`br_on_null` / `br_on_non_null` 按 `br_if` 规则终结分段，
  Bound 对块内分支给出有界值、对 loop 回边报 `Loop`；V8 上取分支与落空四条路径
  的实测燃料与执行成本逐一相等，取分支路径不再被预扣未执行后缀。
- **发布资产**：92 个规格、Schema、向量、报告和示例文件形成版本化摘要清单；
  发布身份、证据提交、标签与消费者安装记录由 `docs/RELEASE-INDEX.md` 串联。

可复现的数字由 `script/check.sh` 生成，证据在 `docs/evidence/`：

| 文件 | 内容 |
| --- | --- |
| `check-summary.md` | 门禁摘要与跨后端黄金摘要 |
| `evidence-manifest.json` | 源码 SHA、工具链、依赖摘要、全部证据与目录外发布资产的 SHA-256 |
| `release-assets.json` | 92 个版本化发布资产的角色、字节数与 SHA-256 |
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
| `gc_profile_test.txt` / `gc_vector_test.txt` | GC 集成检查结果与公开向量包复放 |
| `ref_control_test.txt` | 引用类型条件分支的分段、Bound 与逐路径燃料 |
| `gc_type_diff_test.txt` | GC 类型检查与 `wasm-tools validate` 的接受/拒绝差分 |
| `proof_vector_test.txt` | 公开 Coverage/Bound 证明向量包复放 |
| `proof_gate_action_test.txt` | Action 可选证明门禁：覆盖/Bound 准入、run 目录绑定、策略漂移、显式 Profile/规则/格式/等级要求与失败归档 |
| `receipt_status_test.txt` | 旧收据状态：历史记录与当前准入分离、旧规则与未知成本模型拒绝 |
| `release_bundle_test.txt` | 发布包配对：规范/示例/身份/正反向量/基线的摘要与交叉身份检查 |
| `version_replay_test.txt` | 旧版/候选版 MWCBS 回放：同一向量、四类分歧与原始输出保留 |
| `tool-divergence.txt` / `tool-divergence.json` | 同一向量上 LIWENFuel、wasm-tools 与 WABT 的准入观测、原始输出与分歧分类 |
| `tool_divergence_test.txt` | 跨工具分歧契约：四类分类、控制模块、拒绝不级联、原始输出与真实记录 |
| `release_bundle.txt` | 当前 `core-mvp.1` bundle 的 Profile、示例、身份数与向量计数 |
| `identity_gate_action_test.txt` | Action 可选身份门禁：兼容/不兼容向量、漂移、畸形输入与失败归档 |
| `version_gate_action_test.txt` | Action 可选版本回放门禁：一致/分歧、缺失输入、归档与 Action 接线 |
| `cost_gate_action_test.txt` | Action 可选成本基线门禁：一致/漂移、畸形输入、归档与 Action 接线 |
| `cost_baseline_test.txt` | cost-v1 历史成本基线复放（209 操作码、4 条动态公式） |
| `schema-check.txt` | 63 份 Schema 与 66 个 CLI JSON 输出用例、2 个严格结尾负例的校验结果 |
| `runtime.txt` / `levels.txt` | 同次 conform、差分、并发与 C0–C4 分级结果 |
| `moonbit-example.txt` | 真实 MoonBit 工程端到端输出 |
| `lia-test.txt` / `lia-report.txt` | LIA 18 项回归与 4 族 7 案例公开向量报告 |
| `corpus.json` / `corpus.md` | MWCBS 38 条语料、六维状态和运行时矩阵 |
| `corpus-history.json` / `corpus-history.txt` | 0.2.0 与候选版语料差异：35 不变、3 变化、2 项环境差异及六类归档 |
| `corpus_history_test.txt` | 语料历史比较契约：六类变化、环境差异、增删、畸形输入、确定性与真实记录重建 |
| `vector-pack-v1.json`（`docs/vectors/failures/`） | 4 个声明不支持失败向量的相对路径、源/模块摘要与期望拒绝 |
| `failure-vector-replay.json` / `.txt` | 4 个向量的重放：4/4 匹配、五类状态与观测 |
| `failure_vector_test.txt` | 失败向量契约：导出、摘要漂移、缺失、错误期望、WAST 构建失败与检入包重放 |
| `perf-baseline.json` / `perf-baseline.txt` | 机器可读性能基线：7 模块三阶段 p50/p95、峰值 RSS、环境/构建身份与长时漂移 |
| `perf-trend.json` / `perf-trend.txt` | 两份基线的 42 项比较：41 在 10% 带内、1 项小模块计时越界、0 增删 |
| `perf_trend_test.txt` | 性能趋势契约：七类归档、不可比阻断、增删、畸形输入、生产者集成与真实记录重建 |
| `calibration-observatory-first.json` / `calibration-observatory.json` | 两次 Fuel/Wall 观测：11 个 workload、原始时间样本、百分位、字节数与比值 |
| `calibration-trend.json` / `calibration-trend.txt` | 两份观测的 33 项比较：22 在带内、11 项变化、Fuel 全部稳定 |
| `calibration_trend_test.txt` | 校准观测契约：生产者、不可比、三类分类、增删、畸形输入与真实记录重建 |
| `calibration.md` | 成本表校准样本 |
| `bugs.md` | 开发中真实发现并修复的 11 个缺陷 |
| `dynamic-boundary.md` | FR-07 动态成本边界实测 |

## 发布

- 已发布源码版本 0.4.0，Apache-2.0；发布标签、证据提交与受测源码提交记录在
  `docs/evidence/release-identity.json`。
- 发布入口见 `docs/RELEASE-INDEX.md`；身份清单标记 `released` 且无阻断项。
- 公开 Mooncakes `0.4.0` 包安装后回显 `liwenfuel 0.4.0 (LFS-1)`，与当次 Gate 的 CLI 一致。
- GitHub: <https://github.com/wenhuang2333/LIWENFuel>
- mooncakes: <https://mooncakes.io/docs/zhanshishan/liwenfuel>

## 已知边界

- `--emit call`（FR-15）尚未接线：传入会报用法错误，只发射 inline 片段。
- `run --fuel` 在子进程适配器下无法设置预算，会报错退出 4；用 `instrument --start-fuel` 设定初始预算。
- 异常处理、GC、多内存按 `LF-E002` 拒绝（与 `docs/LFS-1.md` §4.10 一致）。
- `abi-meter` 只按外部 `canonical-abi-map-v1` 标注归集静态预扣费；不解析 WIT 或
  Component，不覆盖运行期动态成本，也不声明组件支持（C1 研究原型，见
  `docs/CANONICAL-ABI.md`）。
- `proof-gate` 只把独立检查器已验证的证明对照显式策略；策略不重算证明，也不
  证明发布者身份或 Runtime Adapter 兼容性（见 `docs/PROOF-CARRYING.md` §5）。
- Action 的 `proof`/`proof-policy`、`identity-vector` 与
  `version-baseline`/`version-vector-pack` 输入分别要求 CLI 提供 `proof-gate`、
  `check-identity` 与可重放的 `instrument`/`verify`/`run`；`cost-baseline` 要求
  `spec`/`cost-table`；`required-*` 输入只把 CI 的 Profile、规则、格式和等级要求与
  已准入报告比对，不重算证明。公开 `0.4.0` 已包含这些命令，默认安装路径可直接使用，
  `cli-path` 仍可用于本地候选构建；版本回放另需工作区提供基线、向量包、模块与 `node`。
- `calibration-observatory` 只比较 Node/V8 同实例的 Fuel 与墙钟；wasm5 的进程级
  适配器不暴露 Fuel 账本，因此不参与 Fuel/Wall 比值。校准记录不改变 `cost-v1`，
  也不自动生成成本提案。
- Coverage/Bound 证明的 `checker.assumptions` 记录解析器、整数运算与宿主假设，
  检查器只接受与固定集合逐项相等的声明；检查结果回显同一集合，但不替代宿主
  执行、签名或 GC/Component 证据（见 `docs/PROOF-CARRYING.md` §6）。
- `abi-boundary` 只做静态可达归属与预算覆盖检查；不观测运行期参数、返回或逐段
  扣费，不传播跨组件预算，也不生成组件收据（见 `docs/CANONICAL-ABI.md` §4）。
- `run-context` 是宿主驱动的单层 C3 原型：只支持一个外层调用和一个经声明导入
  的内层模块，不解析组件图、不覆盖 C5 续体，也不生成组件收据（见
  `docs/CANONICAL-ABI.md` §5）。
- `component-receipt` 是单层 C4 原型：组件二进制只校验 8 字节头并做摘要，不重建实例连线，
  不检查 Canonical ABI 选项或运行期逐段扣费；收据绑定制品、契约、ABI 版本与
  两套 Core 收据，不代表组件图整体已验证（见 `docs/CANONICAL-ABI.md` §6）。
- `run-future` 是单续体 C5 原型：只支持一个外层 start、一个内层 poll 模块和
  一次 resume；可按待定轮询计数由宿主取消并在终帧后释放一次，不覆盖多层
  续体、续体迁移或 guest 内部取消；等待、取消与释放只记 0 计费，调度与
  等待成本不进入确定性燃料（见 `docs/FUTURE-CONTEXT.md`）。
- `run-stream` 是单流 C5 原型：只支持一个外层 start、一个内层 poll 模块和
  一个流实例；可按待定轮询计数由宿主取消并释放一次，不覆盖多流、guest
  内部取消或流迁移；等待、取消与释放只记 0 计费，调度成本不进入确定性
  燃料（见 `docs/STREAM-CONTEXT.md`）。
- `gc-profile` / `gc-admit` 只发布并执行 Phase A 的关闭目录：31 条 GC 指令、
  7 种类型形式与 10 种 GC 抽象堆类型全部未支持，GC 构造返回 `LF-E002` 与
  模块绝对偏移；`gc-type-graph` 与 `gc-inventory` 另重建类型节结构与
  指令清单，`gc-type-check` 检查类型引用界内、supertype 数量/种类/final、表与内存 limits 的最小值/最大值顺序（按无符号语义）、
  字段子类型（结构体按前缀扩展、数组精确比较）、函数签名、GC 与 Core 指令类型操作数，`gc-check-type` 用第二实现复查
  同一组规则；导入、全局、表、元素段与函数局部等模块形状的类型合法性不在其内，`valid` 不等于完整
  Wasm-GC 或 Core Module 合法性；这些
  结论都不改变准入；`gc-cost` 只发布评估中的 `gc-cost-v0` 规则（`receipt_ready_rules=0`），
  数值未校准；`gc-check-cost` 用第二份独立规则表核对同一模型及其已发布摘要；
  `gc-metering-plan` 只把清单绑定到规则并标出静态/运行期站点
  （`receipt_ready=false`），不插桩；`gc-check-plan` 用第二实现独立重建该
  计划并可复核已发布计划的绑定，`gc-check-inventory` 复核指令与立即数并可
  核对已发布清单，`gc-check-graph` 复核类型节结构，三者都不验证插桩制品；
  不实现 GC 类型合法性、执行或收据（见 `docs/GC-PROFILE.md`）。
- 引擎执行限 native，经 `LIWENFUEL_WASM5` 指定外部 wasm5。
- `receipt-status` 的历史一侧只回显证书记录，没有为旧规则保留可执行检查器；
  `structural-only` 不构成完整准入，`historical-only` 保留当前验证器的拒绝
  （见 `docs/RECEIPT-STATUS.md`）。
- `release-bundle-v1` 当前只配对 `core-mvp.1`；检查器验证发布资产之间的摘要与
  身份关系，不重放证明、不重算成本表，也不判断当前构建与参考身份是否兼容
  （见 `docs/RELEASE-BUNDLE.md`）。
- 证书只做绑定，不做数字签名（ADR-007）。
