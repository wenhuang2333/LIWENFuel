# Wasm-GC Phase B 校验基线

本文件冻结 Wasm-GC 远期规划的 Phase B 校验基线：连续多轮探针与变异未再发现 fail-open，六条命令与外部 Validator 的差分案例全部落在预期结果上，证据文件清单可复核。当前基线为 `gc-phase-b-baseline-2`；基线以内容摘要标识，不以提交号标识。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-b-baseline-2` |
| 冻结日期 | 2026-12-05 |
| 状态 | `frozen` |
| Profile | `gc-restricted-0` |
| 源码位置 | git HEAD `91fafbd40f0ad6104fe323a1ed4730fe290ea3b1`，工作树未提交 |
| 源码摘要 | `118718dbba73e73d63288317c6a7da216378506d1dd0cb5a7f66fa62f2dc5808`（110 个文件） |
| CLI | `_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe`，sha256 `a01ef01ef6792b67fff7a8ceb336f893c2f4538d92d086e76424492c2d1d78c7` |
| 外部 Validator | `wasm-tools` 1.263.0 |
| GC smith 配置 | `docs/vectors/gc/smith-gc-config-v1.json`，sha256 `232c26433e40d8477279a929ed1a2b7284f6625ffb3c5e53a534e1dd9aa56e92` |
| 证据清单 | `docs/evidence/evidence-manifest.json`，87 个证据文件与 90 个发布工件 sha256 复核通过 |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`src/proof/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 与 `script/gc_*.py`（110 个文件）：对排序后的文件逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256。任一文件改动都会使摘要失效。

## 2 冻结条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 连续多轮探针与变异不再发现 fail-open | 3 轮随机变异 × 1000（3000 个变异体）与 146 个种子 × 3 个结构变异（438 个变异体）；fail-open 0，admission gap 0，detection gap 0，taxonomy mismatch 0 | 满足 |
| 六条命令与外部 Validator 的差分案例一致 | `gc-type-diff` 1688/1688 检查通过，覆盖 324 个模块；每个模块的外部结果与六条命令的状态均与用例声明的期望值一致 | 满足 |
| 证据链闭合 | `python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json` 返回 0：87 个证据文件与 90 个发布工件的 sha256 与大小一致 | 满足 |

差分口径有两条声明边界，不计作差分失配：

- Stack 类型有效性是固定排除项 `not_checked: stack-type-validity`。外部以类型栈错误拒绝、六条命令未检查的变异体计入 `stack-not-checked`，不计入 fail-open。
- `table64` 与 shared-everything-threads import groups 被 `wasm-tools` 1.263.0 接受，但不在 `gc-restricted-0` 内：六条命令全部以 `LF-E002` 拒绝。差分期望值按 declared unsupported 编码，这是 fail-closed 策略，不是漏检。

## 3 已修复的 fail-open 缺口

基线前的探针发现四个缺口，修复后重新跑完上述全部检查：

| 缺口 | 修复前 | 修复后 |
| --- | --- | --- |
| 表 limits 的 shared 标记（flags 2 或 3） | `gc-admit` 接受共享表，外部拒绝 | 表只接受 flags 0/1；全部六条命令报 `LF-E002`，与 `shape_read_table_limits` 同一分类 |
| typed select 的结果类型数量 | 0 个或 2 个类型被六条命令接受，外部报 `invalid result arity` | 三个解码器统一要求 arity 为 1，报 `LF-E001` |
| Custom section 名称 | 准入拒绝截断或非法 UTF-8 名称，分析命令跳过 custom section 返回 valid | 七个扫描入口统一校验名称结构，全部命令报 `LF-E001` 或 `LF-E002` |
| Import kind 为值类型字节 | 报 `LF-E001 bad import kind` | 识别为 shared-everything-threads import groups，报 `LF-E002 import groups (shared-everything-threads)` |

每个缺口都有单元测试与 `gc_profile_test` / `gc_type_diff_test` 回归用例，失败样例保留在对应测试文件中。

## 4 测试与探针结果

| 检查 | 结果 |
| --- | --- |
| `gc-profile` | 1122/1122 cases passed |
| `gc-type-diff` | 1688/1688 checks passed（324 modules，our-invalid 145） |
| `gc-vector` | 3605/3605 checks passed（47 cases，sha256 bound） |
| native 测试 | 863/863 passed |
| wasm 目标 | wasm 95/95、gcprofile 260/260、proof 70/70 |
| wasm-gc 目标 | wasm 95/95、gcprofile 260/260、proof 70/70 |
| js 目标 | wasm 95/95、gcprofile 260/260、proof 70/70 |

探针的两个批次：

- `gc_phase_b_probe.py`：3 轮 × 1000 个字节变异，种子 `202612040`，46 个公开向量 hex 种子加 100 个确定性 GC smith 种子。外部接受 239；准入拒绝 2730；type-check invalid 17；stack-not-checked 14；admission gap 0；fail-open 0。
- `gc_phase_b_mutate.py`：146 个种子 × 3 个 `wasm-tools mutate` 种子，生成 438 个变异体，93 个 mutate 失败不计入分类。外部接受 310；准入拒绝 4；type-check invalid 25；stack-not-checked 6；admission gap 0；fail-open 0；detection gap 0；taxonomy mismatch 0。

本轮探针共 3438 个变异体，fail-open、admission gap、detection gap 与 taxonomy mismatch 均为 0。

### 4.1 语料构成

基线 1 的 300 个默认 smith 模块中，251 个是 shared-everything-threads import groups 拒绝、5 个 table64 拒绝、44 个 not-gc，GC 构造为 0；探针的零缺口主要来自重复的 import groups 分支。基线 2 改为显式的分层语料：

- 46 个公开向量 hex 种子中，外部接受 11 个、拒绝 35 个；`gc-admit` 拒绝 18 个 GC 特性模块、27 个 not-gc、1 个 malformed；`gc-type-graph` 解析 12 个 GC 类型图（func 9、struct 15、array 7 个类型），34 个 no-gc-types（另有 24 个 Core func 类型条目不属于 GC 图）。
- 100 个 GC smith 种子全部被 `wasm-tools validate` 接受；`gc-admit` 拒绝 44 个 GC 堆类型模块（nofunc 22、noextern 10、array 10、eq 2），56 个 not-gc；`gc-type-graph` 对 100 个模块均为 no-gc-types，因为这些生成物只使用抽象堆类型，没有定义 rec group、struct 或 array 类型。结构类型覆盖来自公开向量 hex 种子，而不是 smith 生成物。

`script/gc_phase_b_corpus.py` 用同一组种子重放上述分类；它只读公开向量包并在临时目录生成 smith 模块，输出每个类别的计数。`script/gc_phase_b_baseline_test.py` 复算源码摘要、CLI sha256、smith 配置摘要与 wasm-tools 版本，不运行变异；任一值与记录不符即退出 1。两个探针脚本默认要求 `wasm-tools` 1.263.0；`--smith-config` 指定上述固定配置，`--wasm-tools-version any` 只用于临时调查，不进入本基线。

## 5 复现

```sh
export LIWENFUEL_WASM5="$HOME/.moon/bin/wasm5"
export WASM_TOOLS="$(command -v wasm-tools)"
python3 script/gc_phase_b_baseline_test.py
python3 script/gc_phase_b_corpus.py --smith-seeds 100
python3 script/gc_phase_b_probe.py --rounds 3 --mutants 1000 --seed 202612040 --smith-seeds 100 --smith-config docs/vectors/gc/smith-gc-config-v1.json
python3 script/gc_phase_b_mutate.py --per-seed 3 --smith-seeds 100 --smith-config docs/vectors/gc/smith-gc-config-v1.json
python3 script/gc_profile_test.py
python3 script/gc_type_diff_test.py
python3 script/gc_vector_test.py
moon test --target native
for target in wasm wasm-gc js; do
  for package in wasm gcprofile proof; do
    moon test --target "$target" -p "zhanshishan/liwenfuel/$package"
  done
done
```

两个探针脚本只读公开向量包和临时生成的模块，不写入 `docs/`；退出码非零表示发现候选缺口。环境变量 `WASM_TOOLS` 指向的二进制必须是 1.263.0，版本不符时脚本在运行任何变异前退出。本轮输出记录在 `docs/evidence/gc_phase_b_baseline.txt`，三项测试输出在同目录的 `gc_profile_test.txt`、`gc_type_diff_test.txt`、`gc_vector_test.txt`。

## 6 冻结的失效条件与边界

以下任一变化使本基线失效，需要重跑第 5 节并更新证据清单：

- 源码摘要覆盖的任一文件改动，包括 `smith-gc-config-v1.json`；
- CLI 重新构建后二进制 sha256 变化；
- `moon`、`moonc` 或 `wasm-tools` 版本变化；
- 公开向量包、Schema 或 `gc-restricted-0` Profile 版本变化。

边界：

- 工作树未提交。基线身份由源码摘要与二进制 sha256 固定；提交后应重新生成 `evidence-manifest.json`，使 `source.dirty` 反映干净工作树。
- 完整 `script/check.sh` 未重跑。现有 `docs/evidence/check-summary.md` 记录 2026-12-03 的 gate FAILED（exit 1，consumer audit failure contract），证据清单如实记录 `--gate-exit 1`，未把历史通过记录当作当前证据。
- 本基线证明六条 GC 命令在声明的检查范围内保持 fail-closed；不证明 stack 类型有效性，也不把 `gc-restricted-0` 之外的提案当作支持能力。
- `.github/workflows/gc-nightly.yml` 以较小预算每日运行同一组探针（800 个字节变异体与 100 个结构变异种子），只作为回归哨兵；完整 3438 个变异体的冻结测量以第 5 节命令为准。
- GC smith 种子只覆盖抽象堆类型，不覆盖 rec group、struct 与 array 定义；这些形状由公开向量 hex 种子覆盖。探针未使用真实 MoonBit `wasm-gc` 产物作为种子，真实产物只由 `gc_profile_test` 的固定案例覆盖。

## 7 历史基线

`gc-phase-b-baseline-1` 于 2026-12-04 冻结，源码摘要 `d9121897ef21c557354d82e539f113d41bdf7eb5d624e6d8967bcedb2c7a859b`（107 个文件），CLI sha256 与当前相同，探针为 3000 个字节变异体与 1038 个结构变异体，合计 4038 个变异体，四类缺口均为 0。基线 2 取代基线 1，原因是探针脚本新增了 wasm-tools 版本断言与 `--smith-config`，且基线 1 的默认 smith 语料没有 GC 构造；基线 1 的测量值保留在 `docs/ai-log.md` 的冻结记录中，不再作为当前证据。
