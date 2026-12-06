# Wasm-GC Phase C C2 分析成本基线

本文件冻结 `gc-phase-c2-baseline-1`：在 `gc-restricted-1` 的特性层准入之上，为四条转换指令发布独立的分析成本身份、指令清单和静态计量计划，并让两份独立检查绑定同一 Profile。C2 仍不插桩、不执行、不签发收据；默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-b-baseline-3` 与 `gc-phase-c-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c2-baseline-1` |
| 冻结日期 | 2026-12-06 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| 分析支持指令 | `ref.test`、`ref.test null`、`ref.cast`、`ref.cast null`（`0xFB 0x14`–`0xFB 0x17`） |
| 分析支持堆类型 | `func`（`0x70`）、`extern`（`0x6F`） |
| 源码摘要 | `61c517f8440adeb1446b846a813b597806a9c282eb9f4977423875a8892fd7ea`（97 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c2_test.txt`、`docs/evidence/gc_phase_c2_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c2_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。复算方式与 Phase B 基线一致：对排序后的文件逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256。

## 2 C2 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 四条转换指令有独立成本身份 | `gc-cost --profile gc-restricted-1` 返回 `gc-cost-v1` / `defined-analysis`，31 条目录、4 条规则、`receipt_ready_rules=0`；四条规则均为 `static`、基价 2；`gc-cost-v0` 的 31 条规则与摘要不变 | 满足 |
| 正例模块可重建站点 | 8 个正例模块在 `gc-inventory --profile gc-restricted-1` 下为 `observed-analysis`，在 `gc-metering-plan --profile gc-restricted-1` 下为 `planned-static-complete`；每个站点 `source=static`、`checkpoint=precharge`、`static_cost=2`、`receipt_ready=false` | 满足 |
| 每条规则标明静态/动态来源 | `gc-cost-v1` 四条规则 `source=static`；计划站点继承规则来源；本阶段没有运行期站点 | 满足 |
| 第二实现可独立复核 | `gc-check-cost`、`gc-check-inventory`、`gc-check-plan` 带 `--profile gc-restricted-1` 均为 `verified`；篡改成本规则、清单摘要或计划成本摘要均退出 3 | 满足 |
| Profile 外构造继续 fail-closed | `struct.new`、`array.new`、`array.get`、`any.convert_extern`、`i31.get_s`、未知子操作码与 `any` / `struct` / `exn` / `eq` / `typeidx` 堆类型在分析清单与分析计划上退出 2；畸形模块退出 2 | 满足 |
| 默认 Profile 输出不变 | `gc-inventory` / `gc-metering-plan` / `gc-cost` 对同一模块的 v0 摘要与 C1 前记录一致（`15331ee7…`、`f207f333…`、`ed443933…`） | 满足 |
| 外部 Validator 差分 | 8 个正例模块全部被 `wasm-tools validate` 接受 | 满足 |
| 契约与 Schema | `script/gc_phase_c2_test.py` 201/201；`gc-profile.schema.json` 等 7 份 Schema 接受 v1 报告，并拒绝 v1 绑定 v0 身份；`script/schema_check.py` 76 项、2 个严格负例 | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 退出 0；证据清单 source 为当次源码提交、dirty=false，91 个证据文件与 90 个发布工件复核通过；release identity 为 candidate（未提供发布 tag 与证据提交）；见第 5 节与 `docs/evidence/gc_phase_c2_baseline.txt` | 满足 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| Profile | `src/gcprofile/gcprofile.mbt` | `gc-restricted-1` 绑定 `gc-cost-v1` 与 `defined-analysis`；v0 规范文本与摘要不变 |
| 成本模型 | `src/gcprofile/gccost.mbt` | 新增 `gc_cost_rules_v1()`、`gc_cost_model_report_v1()` 与按 Profile 选择的入口；规范化文本头部参数化，v0 输出逐字节不变 |
| 清单 | `src/gcprofile/gcinventory.mbt` | `gc_instruction_inventory_report_for()` 按 Profile 建报告；v1 只接受四条转换指令与 `func` / `extern`，状态 `observed-analysis`，其余按 `LF-E002` 拒绝 |
| 计量计划 | `src/gcprofile/gcmeter.mbt` | `gc_metering_plan_for()` 绑定所选成本模型；v1 复用同一 fail-closed 指令集检查，站点全部静态预扣 |
| 计划检查 | `src/gcprofile/gcsecond.mbt`、`src/gcprofile/gcplanreport.mbt` | `gc_plan_check_for()` 与 `gc_plan_report_check_for()` 按 Profile 重建站点、核对成本摘要并报告 Profile 外指令 |
| 清单检查 | `src/gcprofile/gcinvcheck.mbt`、`src/gcprofile/gcinvreport.mbt` | `gc_inventory_check_for()` 与 `gc_inventory_report_check_for()` 按 Profile 重建状态、行与绑定，Profile 外指令进入差异列表 |
| 成本检查 | `src/gcprofile/gccostcheck.mbt` | 第二份规则表新增 4 条 v1 静态规则；按 Profile 重算 `gc-cost-v1` 摘要 |
| CLI | `cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/main.mbt` | `gc-inventory`、`gc-cost`、`gc-check-cost`、`gc-metering-plan`、`gc-check-plan`、`gc-check-inventory` 接受 `--profile`；未知版本退出 1；默认仍是 `gc-restricted-0` |
| Schema | `docs/schema/gc-*.schema.json` | Profile、成本模型、清单、计划、成本复查、计划检查与清单检查按 `profile_version` 条件约束 v0/v1 组合 |
| 契约测试 | `script/gc_phase_c2_test.py`、`script/gc_phase_c2_baseline_test.py` | 前者复放正例、负例、独立检查、篡改拒绝、外部差分与 Schema；后者复算基线身份，不运行变异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段纳入 `gc_phase_c2_test`，输出写入 `docs/evidence/gc_phase_c2_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C2 只证明四条转换指令可以进入分析清单、成本规则和静态计量计划，且两份独立实现能重建同一结果。它不证明操作数栈上的值确实是该堆类型的引用，不证明分配、字段、数组或类型定义可用，不插桩、不执行、不签发收据；`receipt_ready` 在模型与全部站点上保持 `false`。

后续阶段各自发布新身份：

| 阶段 | 范围 | 出口条件 |
| --- | --- | --- |
| C3 | 插桩、独立验证与原始模块绑定 | 擦除后逐字节等价；第二实现复核站点与规则绑定 |
| C4 | 运行期差分与上界 | 多运行时语义、账本、Trap 与不可比较项分别报告；真实 MoonBit `wasm-gc` 产物覆盖 |

`gc-cost-v1` 与 `gc-restricted-1` 的文本只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C3 起需要新的插桩制品身份与擦除规则，不得把 C2 的计划摘要当作收据。

## 5 复现

```sh
export MOON_HOME="$PWD/temp/gate_moon"
export LIWENFUEL_WASM5="$HOME/.moon/bin/wasm5"
export WASM_TOOLS="$(command -v wasm-tools)"

moon test --target native src/wasm
moon test --target native src/gcprofile
python3 script/gc_profile_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c2_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c2_baseline_test.py
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c2_test.py` 只写临时目录；`gc_phase_c2_baseline_test.py` 只读源码、CLI 与证据文件。缺少 CLI、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。

## 6 冻结的失效条件

以下任一变化使 `gc-phase-c2-baseline-1` 失效，需要发布新的基线编号并重跑第 5 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C2 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0` 或 `gc-cost-v1` 的规范化文本、规则集、状态或摘要变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- 冻结证据中的正例/负例数量、外部差分结果或门禁结论变化。

原生二进制 sha256 与构建路径不使基线失效；它们不是身份条件。

## 7 与 C1 / Phase B 基线的关系

`gc-phase-c-baseline-1` 冻结的是 `gc-restricted-1` 的特性层准入。C2 修改了 Profile 的成本字段与相关源码，因此 C1 的 Profile 摘要与源码摘要不再对应当前树；C1 文档与证据保留为历史测量。`gc-phase-b-baseline-3` 继续保留为 `gc-restricted-0` 探针与差分的历史基线。当前身份以本文件与 `docs/evidence/gc_phase_c2_baseline.txt` 为准。

C2 不重跑 Phase B 的 3438 个变异体，也不声称分析准入改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。
