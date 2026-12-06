# Wasm-GC Phase C 分析准入基线

本文件冻结 GC 准入层的第三段代码基线 `gc-phase-c-baseline-1`：在保持 `gc-restricted-0` 关闭目录不变的前提下，新增 `gc-restricted-1`，只对四条 Core 堆类型的转换指令做特性层准入分析。这里的 “Phase C” 是承接 `gc-phase-b-baseline-3` 的代码基线编号，不是远期规划 §3.3 的 Component Model Phase C；组件阶段在 `docs/FEATURE-PROFILES.md` 中仍写作 C0–C5。

状态：自 2026-12-06 起为历史基线。C2 为 `gc-restricted-1` 发布了独立的 `gc-cost-v1` 成本身份并修改了 Profile 的成本字段与相关源码，`gc-phase-c-baseline-1` 的 Profile 摘要与源码摘要不再对应当前树；`script/gc_phase_c_baseline_test.py` 会按设计报告 stale。当前身份见 `docs/GC-PHASE-C2-BASELINE.md` 与 `docs/evidence/gc_phase_c2_baseline.txt`。

## 1 冻结状态

| 字段 | 内容 |
| --- | --- |
| 基线 ID | `gc-phase-c-baseline-1` |
| 冻结日期 | 2026-12-05 |
| 状态 | `frozen` |
| 分析 Profile | `gc-restricted-1`，状态 `defined-analysis` |
| 分析 Profile 摘要 | `026a0feb588bbae8b06a7f191bb3f641858e1f32dbd0698d64f9500474c3a68f` |
| 默认 Profile | `gc-restricted-0`，状态 `defined-unsupported`；摘要保持 `e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd` |
| 支持指令 | `ref.test`、`ref.test null`、`ref.cast`、`ref.cast null` |
| 支持堆类型 | `func`、`extern` |
| 成本身份 | `cost-v1`；GC 成本状态仍为 `undefined-for-gc`，`receipt_ready_rules=0` |
| 源码摘要 | `22740653a77ce133ea84a1abc268b41f081f2a7cc6e02cd753cc2d8eb3dc9445`（95 个文件，按第 6 节方式复算） |
| CLI | 自描述身份 sha256 `6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9`（`cost-table` 与 `spec` stdout 拼接）；原生二进制字节不作身份条件 |
| 外部 Validator | `wasm-tools` 1.263.0 |
| 证据文件 | `docs/evidence/gc_phase_c_test.txt`、`docs/evidence/gc_phase_c_baseline.txt` |
| 完整门禁 | `sh script/check.sh`；结果记录在 `docs/evidence/gc_phase_c_baseline.txt` |

源码摘要覆盖 `src/wasm/*.mbt`、`src/gcprofile/*.mbt`、`cmd/liwenfuel/gc_*.mbt`、`cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/main.mbt`、`docs/schema/gc-*.schema.json`、`docs/vectors/gc/*`、`script/gc_*.py`、`script/schema_check.py` 与 `script/check.sh`。复算方式与 Phase B 基线一致：对排序后的文件逐个取 sha256，再按 `path\0sha256(file)\n` 拼接取 sha256。

## 2 C1 验收条件与结果

| 条件 | 本轮测量 | 结果 |
| --- | --- | --- |
| 四条转换指令 × 两种堆类型的正例被 `gc-restricted-1` 接受 | 8 个模块均返回 `accepted-analysis`、退出码 0，`code`/`feature`/`offset` 全为 `null`，报告写明只做特性层准入、不检查栈类型 | 满足 |
| 同一模块在默认 Profile 下仍 fail-closed | 8 个模块均返回 `rejected`、`LF-E002`、`GC <助记符>` 与 `0xFB` 前缀绝对偏移；显式 `--profile gc-restricted-0` 与默认输出一致 | 满足 |
| Profile 外的 GC 构造继续拒绝 | `struct.new`、`array.new`、`br_on_cast`、`br_on_cast_fail`、`any.convert_extern`、`extern.convert_any`、`ref.i31`、`i31.get_s`、`i31.get_u` 与未知子操作码全部返回 `rejected`；`any` / `struct` / `exn` / `eq` 堆类型与 `typeidx` 形式的转换拒绝；5 种 GC 类型形式、`ref.null any`、`anyref` 表继续拒绝 | 满足 |
| 非 GC 与畸形输入分类不变 | SIMD 仍以 `GC` 之前的 `SIMD` 特性拒绝；畸形字节仍为 `malformed` / `LF-E001` / 退出码 2 | 满足 |
| Profile 身份、确定性与 Schema | 摘要由规范文本重算并与固定值一致；重复运行逐字节一致；`gc-profile` 与 `gc-admit` 的 v0/v1 JSON 均通过 `gc-profile.schema.json` / `gc-admission.schema.json`；`gc_phase_c_test.py` 142/142 项 | 满足 |
| 外部 Validator 差分 | 8 个正例模块与 1 个 Profile 外 `ref.test any` 模块共 9 个被 `wasm-tools validate` 接受；调用与 Profile 拒绝不混同为畸形 | 满足 |
| 证据链闭合 | 完整门禁、证据清单与 release identity 复核；见第 5 节与 `docs/evidence/gc_phase_c_baseline.txt` | 满足 |

`gc_phase_c_test.py` 的 142 项检查包括 Profile 字段与摘要重算、8 个正例 × 默认/v1 两个 Profile、附加计数、9 类其余 `0xFB` 指令、5 个 Profile 外堆类型、5 种 GC 类型形式、`ref.null any`、`anyref` 表、SIMD、畸形输入、标准输入、未知 Profile 与输出文件。每个正例还核对模块摘要、Profile 摘要、reason 边界文本与 wc 计数。

## 3 实现构成

| 层 | 文件 | 行为 |
| --- | --- | --- |
| 解码模式 | `src/wasm/decode_instr.mbt`、`src/wasm/decode_module.mbt` | `InstrDecoder::new_gc_casts()` 在 `0xFB 0x14`–`0x17` 读取一个堆类型字节；`0x70` / `0x6F` 生成 `opcode=0xFB00+sub`、`Imm::RefType`；其它字节或子操作码仍 raise `LF-E002`。默认解码器不变 |
| 重编码 | `src/wasm/encode_instr.mbt` | `0xFB00`–`0xFBFF` 按 `0xFB` 前缀加 uleb 子操作码重编码；`Imm::RefType` 恢复堆类型字节。`src/wasm/roundtrip_test.mbt` 对 8 个形状做解码/重编码逐字节比较 |
| Profile | `src/gcprofile/gcprofile.mbt` | 新增 `gc_profile_v1()`、`gc_profile_v1_sha256()`、六条模块形状；v0 规范文本与摘要保持原样 |
| 准入 | `src/gcprofile/gcprofile.mbt` | `admit_gc_v1()` 用分析解码器；成功且观察到至少一条 `0xFB14`–`0xFB17` 时返回 `accepted-analysis`，零条时为 `not-gc`；拒绝路径复用同一错误分类与绝对偏移 |
| CLI | `cmd/liwenfuel/args.mbt`、`cmd/liwenfuel/gc_profile.mbt`、`cmd/liwenfuel/main.mbt` | `gc-profile` / `gc-admit` 接受 `--profile gc-restricted-0` / `gc-restricted-1`；未知版本退出 1；默认仍是 `gc-restricted-0` |
| Schema | `docs/schema/gc-profile.schema.json`、`docs/schema/gc-admission.schema.json` | Profile Schema 按版本条件约束状态、支持集与模块形状行数；准入 Schema 增加 `accepted-analysis` 并要求 code/feature/offset 为 null |
| 契约测试 | `script/gc_phase_c_test.py`、`script/gc_phase_c_baseline_test.py` | 前者复放正例、负例、Schema 与外部差分；后者复算基线身份，不运行变异 |
| 门禁 | `script/check.sh` | 4e assurance 阶段纳入 `gc_phase_c_test`，输出写入 `docs/evidence/gc_phase_c_test.txt`，失败即阻断 |

## 4 边界与后续阶段

C1 只证明特性层准入：解码器看到了受支持的子操作码与 `func` / `extern` 堆类型，没有证明操作数栈上的值确实是该堆类型的引用，也没有证明类型索引、局部变量或函数签名成立。`accepted-analysis` 不是支持声明，不进入 `cost-v1`，不产生收据，也不改变默认 Profile 的 GC 成本状态 `undefined-for-gc`。C2 随后为 `gc-restricted-1` 发布独立成本身份 `gc-cost-v1`，见 `docs/GC-PHASE-C2-BASELINE.md`。

后续阶段各自发布新身份，不复用 C1 的摘要：

| 阶段 | 范围 | 出口条件 |
| --- | --- | --- |
| C2 | 四条转换指令的指令清单、成本规则与计量计划 | 正例模块可重建站点；每条规则标明静态/动态来源；仍不插桩、不签发收据 |
| C3 | 插桩、独立验证与原始模块绑定 | 擦除后逐字节等价；第二实现复核站点与规则绑定 |
| C4 | 运行期差分与上界 | 多运行时语义、账本、Trap 与不可比较项分别报告；真实 MoonBit `wasm-gc` 产物覆盖 |

C2 起必须为 GC 成本发布新的成本身份，不得静默改写 `cost-v1` 或 `gc-cost-v0` 的历史含义。默认 Profile 的关闭目录、公开向量与既有摘要保持只增不改：新能力使用新 Profile 案例，不改写旧案例的期望值。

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
python3 script/gc_phase_c_baseline_test.py
python3 script/schema_check.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
sh script/check.sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

`gc_phase_c_test.py` 只写临时目录；`gc_phase_c_baseline_test.py` 只读源码、CLI 与证据文件。缺少 CLI 或 `wasm-tools` 时基线检查退出 77，由调用方记为依赖缺失。

## 6 冻结的失效条件

以下任一变化使 `gc-phase-c-baseline-1` 失效，需要发布新的基线编号并重跑第 5 节：

- 第 1 节列出的源码摘要覆盖文件任一改动，包括 `script/check.sh` 与两个 Phase C 脚本；
- CLI 的 `cost-table` + `spec` 自描述身份变化；
- `gc-restricted-0` 或 `gc-restricted-1` 的规范化文本、支持集、模块形状或摘要变化；
- `docs/schema/gc-*.schema.json`、`docs/vectors/gc/*` 或 `wasm-tools` 版本变化；
- 冻结证据中的正例/负例数量、外部差分结果或门禁结论变化。

原生二进制 sha256 与构建路径不使基线失效；它们不是身份条件。

## 7 与 Phase B 基线的关系

`gc-phase-b-baseline-3` 冻结的是 `gc-restricted-0` 关闭目录下的探针、差分与证据链。C1 修改了 `src/wasm`、`src/gcprofile` 与 CLI 源码，因此 Phase B 的源码摘要不再对应当前树；Phase B 文档与证据保留为历史测量，当前身份以本文件与 `docs/evidence/gc_phase_c_baseline.txt` 为准。C1 不重跑 Phase B 的 3438 个变异体，也不声称 C1 的 `accepted-analysis` 改变了 Phase B 的 fail-closed 结论；默认 Profile 的拒绝行为与 Phase B 测量一致。
