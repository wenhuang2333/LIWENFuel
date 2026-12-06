# Wasm-GC Phase C C4 运行期差分基线

本文件冻结 `gc-phase-c4-baseline-1`：在 C3 的 S-EAGER 插桩、`gc-metering-layout-v1` 追加布局与逐字节擦除等价之上，为 `gc-restricted-1` 发布运行期差分。`gc-run` 先要求 `gc-check-instrument` 复核通过，再在 V8（同实例）与 wasm5（进程级）上分别执行原模块与插桩模块，按语义、燃料账本、Trap 分类与不可比较项分别报告；只有不含分支与调用的直线型函数体声明静态上界。C4 仍不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c3-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。`gc-phase-c5-baseline-1` 发布后，本文件保留为历史测量；当前运行报告格式与调用图上界以 C5 基线与 `gc-run-report-v2` 为准。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c4-baseline-1` |
| 冻结日期 | 2026-12-06 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 运行报告 | `gc-run-report-v1`，27 个字段；状态 `passed` / `failed` / `expected-difference` / `not-executed` |
| 起始燃料 | `100000000`（`start_fuel`，i64）；未显式 `--fuel` 时预算等于起始燃料 |
| 引擎 | `v8`（Node 进程内同实例 `__lf_fuel_set`→调用→`__lf_fuel_get`）；`wasm5`（每次调用独立进程） |
| 源码摘要 | `5aa1b5efc1d906c14e272bdea00f09e2ca8536a23605fa1be5e62b1f105313c6`（114 个文件，按第 5 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c4_test.txt`、`docs/evidence/gc_phase_c4_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c4_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。复算方式与 C2/C3 基线一致：对排序后的相对路径逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256；相对路径使摘要不依赖本机绝对路径。

## 2 C4 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 插桩复核前置 | `gc-run` 先调用 `gc-instrument-check-v1`；未插桩、外来模块、篡改片段金额、未知导出或未知引擎均在执行前退出 2，报告只在复核 `verified` 且 `erased_bytes_equal=true` 时绑定差分 | 满足 |
| 直线型静态上界 | 单站点夹具（`ref.test`）报告 `shape=flat`、`site_count=1`、`static_cost_total=2`、`expected_charge=2`、`bound_kind=static-cost-total`、`bound=2`；完成调用扣费 2，等于上界 | 满足 |
| 直线型上界的多站点覆盖 | 四站点夹具完成扣费 8；双函数体夹具只执行导出体，`expected_charge=2`、`static_cost_total=4`；未执行体的站点只进入静态总额，不进入完成扣费 | 满足 |
| Trap 前扣费 | `ref.cast` 夹具在 V8 上以 `guest_trap` 结束，扣费 2，`precharge_on_trap=true`；扣费不超过 `expected_charge` 与预算 | 满足 |
| 预算耗尽分类 | 单站点夹具 `--fuel 1` 在 V8 上报告 `fuel_exhausted`、扣费 2、状态 `expected-difference`；预算足以完成却出现耗尽时判 `failed` | 满足 |
| 控制流不声明上界 | 含 `if` 与控制流操作码的夹具报告 `shape=control-flow`、`bound_kind=none`、`bound=0`，并记录控制流操作码；该形状的耗尽记为 `expected-difference`，不归属于静态上界 | 满足 |
| 多运行时不可比较项 | V8 报告语义、账本与 Trap 分类可比；wasm5 只报告语义可比，`ledger=false`、`trap_class=false`，逐项原因写入 `incomparable`；原模块没有计量 ABI，`original.trap_class` 列为不可比较 | 满足 |
| Schema 与契约 | `gc-run-report.schema.json` 接受正例报告并拒绝身份借用、状态与引擎评估不一致；`script/gc_phase_c4_test.py` 106/106 项通过；`script/schema_check.py` 82 项、2 个严格结尾负例、0 项未执行 | 满足 |
| 外部 Validator 差分 | 5 个夹具的原模块与插桩模块共 10 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 真实 MoonBit `wasm-gc` 产物 | `examples/moonbit_gc/probe.wasm` 含 `struct`/`array` 构造，按 `LF-E002` 被 `gc-restricted-1` 拒绝；C4 差分只覆盖四指令 Profile 内的夹具，真实产物覆盖记为阻塞项 | 阻塞 |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C3 值；`gc-run` 不接受默认 Profile | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 退出 0；证据清单 source 为当次源码提交、dirty=false；release identity 为 candidate（未提供发布 tag）；逐项数字见第 5 节与 `docs/evidence/gc_phase_c4_baseline.txt` | 满足 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 形状扫描与成本绑定 | `src/gcprofile/gcrun.mbt` | `gc_run_shape` 按导出名定位函数体，扫描全部定义函数体并记录控制流操作码；直线型（无 `0x02`–`0x05`、`0x0C`–`0x15`、`0xD5`、`0xD6`）取全部站点静态成本为上界，否则 `bound_kind=none`；评估顺序固定为耗尽、语义、账本、Trap |
| 报告与摘要 | `src/gcprofile/gcrun.mbt` | 构造 `gc-run-report-v1` 的 27 个字段；`canonical()` 生成规范文本，`run_sha256` 由规范文本重算；引擎版本参与摘要，因此摘要不作为跨版本基线条件 |
| CLI | `cmd/liwenfuel/gc_run.mbt`、`main.mbt` | `gc-run original metered --export NAME [--fuel N] [--arg V]… [--engine v8|wasm5|both] [--json] [-o FILE]`；V8 以同实例执行并读回燃料与状态，wasm5 以进程级调用；退出码 0 通过或预期差异、1 差分失败、2 输入或用法错误、3 引擎没有执行 |
| Schema | `docs/schema/gc-run-report.schema.json` | 封闭 27 个字段；固定 Profile、成本、布局、起始燃料与 `instrument_check=verified`；状态与引擎评估、预算与上界、不可比较字段逐项约束 |
| 单元测试 | `src/gcprofile/gcrun_test.mbt` | 18 项：直线型/控制流形状、导出缺失、完成扣费相等与不等、结果不符、Trap 前扣费、预算耗尽、控制流耗尽、wasm5 仅语义、未执行、未分类 Trap、报告摘要绑定 |
| 契约测试 | `script/gc_phase_c4_test.py`、`script/gc_phase_c4_baseline_test.py` | 前者复放 5 个夹具的插桩、双引擎差分、预期差异与负例，并固定身份摘要；后者复算基线身份并重放直线型、Trap 与预算耗尽三个夹具 |
| 门禁 | `script/check.sh` | 4e assurance 阶段纳入 `gc_phase_c4_test`，输出写入 `docs/evidence/gc_phase_c4_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C4 只证明：在 `gc-restricted-1` 的四条转换指令夹具上，插桩模块可在两个运行时上执行；V8 的完成扣费与 Trap 前扣费可被读取并按静态成本核对；直线型函数体的 `static_cost_total` 可作为完成扣费的上界；wasm5 的语义可与 V8 对照，账本、状态与 Trap 分类明确列为不可比较。它不检查操作数栈上的值确实是该堆类型的引用，不为含分支或调用的函数体声明上界，不覆盖真实 MoonBit `wasm-gc` 产物，也不签发收据。

后续工作各自发布新身份：

| 项目 | 范围 | 出口条件 |
| --- | --- | --- |
| 控制流函数上界 | 分支、循环与调用的路径记账 | 能声明上界或明确不声明，并与分支覆盖夹具对照 |
| 真实产物覆盖 | `probe.wasm` 等含 `struct`/`array` 构造的 MoonBit `wasm-gc` 产物 | Profile 扩展或新 Profile 身份，配套正例与负例 |

`gc-run-report-v1` 的字段与枚举只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C4 不得把 C3 的插桩报告、擦除摘要或本基线中的差分观测当作运行期收据。

## 5 复现

```sh
export MOON_HOME="$PWD/temp/gate_moon"
export LIWENFUEL_WASM5="$HOME/.moon/bin/wasm5"
export WASM_TOOLS="$(command -v wasm-tools)"

moon test --target native src/wasm
moon test --target native src/gcprofile
python3 script/gc_phase_c4_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c4_baseline_test.py
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c4_test.py` 只写临时目录；`gc_phase_c4_baseline_test.py` 只读源码、CLI 与证据文件，并把直线型、`ref.cast` 与预算耗尽夹具写入临时目录。缺少 CLI、Node、`LIWENFUEL_WASM5`、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。

## 6 冻结的失效条件

以下任一变化使 `gc-phase-c4-baseline-1` 失效，需要发布新的基线编号并重跑第 5 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C4 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 直线型夹具、`ref.cast` 夹具或预算耗尽夹具的原模块/插桩模块摘要，或差分观测（形状、扣费、上界、Trap 分类、评估状态）变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- `run_sha256` 不使基线失效；引擎版本（Node、wasm5）参与该摘要，跨版本比较应重跑差分而不是比对摘要。

## 7 与 C3 基线的关系

`gc-phase-c3-baseline-1` 冻结的是插桩、布局、擦除等价与第二实现复核。C4 新增了形状扫描、运行期差分与 `gc-run` 源码，并修改 `main.mbt`、`moon.pkg`、`script/check.sh` 与 `script/schema_check.py`，因此 C3 的源码摘要不再对应当前树；C3 文档与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c4_baseline.txt` 为准。

C4 不重跑 Phase B 的 3438 个变异体，也不声称差分改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。
