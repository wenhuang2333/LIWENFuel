# Wasm-GC Phase C C3 插桩基线

本文件冻结 `gc-phase-c3-baseline-1`：在 C2 的分析成本身份、清单与静态计量计划之上，为 `gc-restricted-1` 的四条转换指令发布 S-EAGER 静态预扣插桩、`gc-metering-layout-v1` 追加布局、`gc-erase` 擦除与第二实现 `gc-check-instrument` 独立复核；擦除后的模块必须与原模块逐字节相等。C3 不执行 GC 指令、不签发收据，默认 `gc-restricted-0` 的目录、摘要与输出保持不变。

这里的 “Phase C” 是承接 `gc-phase-c2-baseline-1` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c3-baseline-1` |
| 冻结日期 | 2026-12-06 |
| 状态 | `frozen` |
| 默认 Profile | `gc-restricted-0`，`defined-unsupported`；摘要 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 分析 Profile | `gc-restricted-1`，`defined-analysis`；摘要 `14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc` |
| 默认成本身份 | `gc-cost-v0`，`evaluating`；摘要 `ed44393322f24a14647a1392fbb846de4e9e16eb7015f0227f376bea8a4599d1` |
| 分析成本身份 | `gc-cost-v1`，`defined-analysis`；摘要 `82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559` |
| GC 布局身份 | `gc-metering-layout-v1`，摘要 `28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e` |
| 插桩报告 | `gc-instrument-v1`（`instrumented-static`，`receipt_ready=false`） |
| 复核报告 | `gc-instrument-check-v1`（`verified` / `mismatch`） |
| 起始燃料 | `100000000`（`start_fuel`，i64） |
| 源码摘要 | `d6e5b30cff0c677d9ff9e39801751b05a512f1b4746dcb988494581ec6333295`（108 个文件，按第 5 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c3_test.txt`、`docs/evidence/gc_phase_c3_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c3_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。复算方式与 C2 基线一致：对排序后的文件逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256。

## 2 C3 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 静态预扣与追加布局落地 | 8 个正例模块与四站点夹具通过 `gc-instrument --profile gc-restricted-1`；每个站点插入 10 条 S-EAGER 指令，每条 `cost=2`，四站点合计 8；单站点夹具原模块摘要 `5db1571d…4dae7f`、插桩摘要 `ffabdfa6…85e987`、报告摘要 `e7886103…49a4a9` | 满足 |
| 擦除后逐字节等价 | `gc-erase` 对 8 个正例与四站点夹具的输出均与对应原模块逐字节相等；`gc-check-instrument` 报告 `erased_bytes_equal=true`、`erased_sha256` 等于原模块摘要 | 满足 |
| 第二实现复核站点与规则绑定 | `gc-check-instrument` 带 `--report` 与不带报告均为 `verified`，`report_bound=true`；站点由原模块独立重建，子操作码与 `gc-cost-v1` 基价逐项比对；篡改片段金额、布局导出名、报告成本、报告摘要或更换原模块均退出 3，篡改片段金额的 `gc-erase` 退出 2 | 满足 |
| fail-closed | 非规范编码、零站点、`struct.new`、`array.new`、`array.get`、`i31.get_s`、`any` / `struct` / `exn` / `eq` / `typeidx` 堆类型退出 2；保留导出名冲突按 `LF-E003` 退出 2；非 `gc-restricted-1` Profile 退出 1；畸形模块退出 2 | 满足 |
| 默认 Profile 输出不变 | `gc-restricted-0` 的 Profile 摘要与 `gc-cost-v0` 摘要保持 C2 值；默认 Profile 的清单、计划与成本输出未进入 C3 插桩路径 | 满足 |
| 外部 Validator 差分 | 8 个正例的插桩件与擦除件、单站点夹具的插桩件与擦除件共 18 个模块全部被 `wasm-tools validate` 接受 | 满足 |
| 契约与 Schema | `script/gc_phase_c3_test.py` 117/117；`gc-instrument.schema.json` 与 `gc-instrument-check.schema.json` 接受正例报告并拒绝身份借用；`script/schema_check.py` 79 项、2 个严格负例 | 满足 |
| 证据链闭合 | 完整门禁 `sh script/check.sh` 退出 0；证据清单 source 为当次源码提交、dirty=false；release identity 为 candidate（未提供发布 tag）；逐项数字见第 5 节与 `docs/evidence/gc_phase_c3_baseline.txt` | 满足 |

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 插桩、布局与擦除 | `src/gcprofile/gcinst.mbt` | `gc_instrument_v1` 校验规范编码、保留导出名与站点集，插入 S-EAGER 片段并追加 `gc-metering-layout-v1`；`gc_erase_v1` 校验布局与片段金额后擦除；`gc_metering_layout_v1_canonical()` / `gc_metering_layout_v1_sha256()` 发布布局身份 |
| 独立复核 | `src/gcprofile/gcinstcheck.mbt` | `gc_instrument_check_v1` 从原模块重建期望站点、从插桩模块重新扫描片段、校验追加布局与前缀，擦除后与原模块逐字节比较，并绑定已发布报告 |
| 报告解析 | `src/gcprofile/gcinstreport.mbt` | `parse_gc_instrument_report` 严格解析 19 个字段与站点行，未知 `schema_version` 退出 2 |
| CLI | `cmd/liwenfuel/gc_instrument.mbt`、`gc_erase.mbt`、`gc_check_instrument.mbt`、`main.mbt` | 三条命令与退出码 0/1/2/3；`--report`、`--json` 与 `-o` 组合；模块与报告不能同时占用标准输出 |
| Schema | `docs/schema/gc-instrument.schema.json`、`gc-instrument-check.schema.json` | 插桩报告固定 Profile、成本、布局、起始燃料与站点集合；复核报告要求 `verified` 时逐字节相等且差异为空 |
| 单元测试 | `src/gcprofile/gcinst_test.mbt` | 单站点/四站点插桩、擦除、复核、零站点与 Profile 外拒绝、片段/导出/报告篡改 |
| 契约测试 | `script/gc_phase_c3_test.py`、`script/gc_phase_c3_baseline_test.py` | 前者复放正例、负例、篡改拒绝、外部差分与 Schema；后者复算基线身份并重放单站点夹具 |
| 门禁 | `script/check.sh` | 4e assurance 阶段纳入 `gc_phase_c3_test`，输出写入 `docs/evidence/gc_phase_c3_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C3 只证明 `gc-restricted-1` 的四条转换指令可以进入静态预扣插桩，站点与规则绑定能由第二实现独立重建，且擦除结果与原模块逐字节相等。它不证明操作数栈上的值确实是该堆类型的引用，不执行 GC 指令，不验证运行期语义、Trap、燃料账本或上界；插桩制品不能签发收据，`receipt_ready` 在报告、规则与站点上保持 `false`。

后续阶段各自发布新身份：

| 阶段 | 范围 | 出口条件 |
| --- | --- | --- |
| C4 | 运行期差分与上界 | 多运行时语义、账本、Trap 与不可比较项分别报告；真实 MoonBit `wasm-gc` 产物覆盖 |

`gc-metering-layout-v1`、`gc-instrument-v1` 与 `gc-instrument-check-v1` 的文本只增不改；默认 Profile 的关闭目录、公开向量与既有摘要保持原样。C4 不得把 C3 的插桩报告或擦除摘要当作运行期收据。

## 5 复现

```sh
export MOON_HOME="$PWD/temp/gate_moon"
export LIWENFUEL_WASM5="$HOME/.moon/bin/wasm5"
export WASM_TOOLS="$(command -v wasm-tools)"

moon test --target native src/wasm
moon test --target native src/gcprofile
python3 script/gc_phase_c3_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
python3 script/gc_phase_c3_baseline_test.py
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c3_test.py` 只写临时目录；`gc_phase_c3_baseline_test.py` 只读源码、CLI 与证据文件，并把单站点夹具写入临时目录。缺少 CLI、`wasm-tools` 或证据文件时基线检查退出 77，由调用方记为依赖缺失。

## 6 冻结的失效条件

以下任一变化使 `gc-phase-c3-baseline-1` 失效，需要发布新的基线编号并重跑第 5 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 C3 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0`、`gc-restricted-1`、`gc-cost-v0`、`gc-cost-v1` 或 `gc-metering-layout-v1` 的规范化文本、规则集、状态或摘要变化；
- 单站点夹具的原模块、插桩模块或报告摘要变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- 冻结证据中的正例/负例数量、外部差分结果或门禁结论变化。

原生二进制 sha256 与构建路径不使基线失效；它们不是身份条件。

## 7 与 C2 基线的关系

`gc-phase-c2-baseline-1` 冻结的是 `gc-restricted-1` 的 `gc-cost-v1`、分析清单与静态计量计划。C3 新增了插桩、布局与擦除源码，并修改 `main.mbt`、`moon.pkg`、`script/check.sh` 与 `script/schema_check.py`，因此 C2 的源码摘要不再对应当前树；C2 文档与证据保留为历史测量。当前身份以本文件与 `docs/evidence/gc_phase_c3_baseline.txt` 为准。

C3 不重跑 Phase B 的 3438 个变异体，也不声称插桩改变了默认 Profile 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。
