# LIWENFuel

[![CI](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/ci.yml/badge.svg)](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/ci.yml)
[![Studio Pages](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/pages.yml/badge.svg)](https://wenhuang2333.github.io/LIWENFuel/)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)

[English](#english) | [简体中文](#简体中文)

---

<a id="english"></a>

## English

**Engine-agnostic, independently verifiable WebAssembly execution governance, witness-checked metering optimization, and static worst-case fuel/resource bound platform in pure MoonBit (`LFS-1` & `LFS-2`).**

LIWENFuel turns WebAssembly resource metering and safety guardrails into portable binary rewriting with **zero added host imports**, paired with a TCB-isolated verifier and pre-execution static analysis over supported Core Wasm (`LFS-1`/`LFS-2`) and `gc-restricted-2` profiles. Instrumented modules remain standard `.wasm` binaries and follow the same frozen fuel ledger rules across engines (`V8` and `wasm5` verified in CI; `Wasmoon` stdout-only crosscheck available separately; `Wasmtime` subprocess adapter present but unmeasured in the checked-in benchmark). Unsupported Wasm 3.0 proposals (SIMD, memory64, multi-memory, exception handling, threads/atomics) fail closed.

### Capabilities

- **Multi-Dimensional Governance (`policy-v1`)**: Enforces CPU Fuel (`Strict` / `BoundedLazy`), 64-bit wrap-free Memory & Table quotas, tail-call-safe Stack depth guards (`UnitDepth` / `WeightedFrame`), branchless IEEE-754 NaN canonicalization, and static import capability auditing (opt-in `allow_modules` allowlist; when empty, denies explicit `deny_modules`/`deny_patterns` and default nondeterministic imports).
- **Witness-Checked Optimization (`opt-v1`)**: Reduces instrumentation overhead via bounded-slack acyclic coalescing, loop check consolidation, leaf-function stack guard elision, and float-lattice NaN elision, emitting an `OptWitness` for linear-time translation validation. (Note: checked-in `docs/evidence/benchmark-v2.md` honestly records B-2 at 0.0% V8 speedup on its 100k-iter micro-loop and B-4 `string` exact inflation at 1.563× vs the 1.55× target.)
- **Pre-Execution Static Fuel/Resource Bounds (`bound-v2` / `admit-v2`)**: Derives polynomial fuel, stack-depth, and memory-page upper bounds (not hardware wall-clock WCET) before execution, and rejects out-of-budget calls or unprovable loops fail-closed with actionable diagnostics.
- **Isolated Verification & Cross-Language Check (`verify` / `verify_v2`)**: Independently audits ABI templates, `OptWitness`, reverse erasure to `orig_sha256`, `cert-v2` hash bindings, and Wasm-GC invariants without depending on planner or optimizer packages (`src/verify_v2` shares `src/wasm` and `src/cost`), alongside a standalone Python `receipt_check.py`.
- **Wasm-GC, Component Model, Tracing & Studio v2**: Supports `gc-restricted-2` instrumentation and independent verification (`gc-cost-v2` keeps `receipt_ready=false` until runtime-length sites are closed), Component Model outer-graph inspection/diff, deterministic control-flow tracing (`trace-v1`), reusable GitHub Action CI gating (with optional SARIF 2.1.0 output), and **LIWENFuel Studio v2**—a zero-upload static browser workbench running the compiled MoonBit core in a Web Worker.

### Algorithms & How It Works

1. **Zero-Import Binary Rewrite**: All metering, quota, stack, NaN, and trace state resides in private mutable globals with tail control exports (`__lf_*`). Because no host imports are added, governed modules run across engines without custom runtime hooks.
2. **Proof-Carrying Optimization**: Using structured WebAssembly control-flow region trees and Tarjan SCC call graphs, the optimizer hoists fuel debits within an explicit slack budget (`B_max >= 0`) and prunes redundant stack/NaN checks while preserving termination and worst-case accounting.
3. **TCB-Isolated Reverse Erasure**: `src/verify` and `src/verify_v2` are mechanically isolated from rewriting and optimization packages (`script/check-deps.sh`). Verification validates templates and `OptWitness` in linear time, strips governance instructions in reverse order (`Trace → Fuel → Stack → Quota → NaN`), and confirms the erased bytes match the original module digest.
4. **Static Affine & Interprocedural Analysis**: Uses overflow-checked non-negative monotone polynomials (`PolyExpr`), wrap-free affine loop bound inference, and bottom-up Tarjan SCC propagation to compute sound bounds without running a guest instruction or calling an external SMT solver.

### Installation & Entrypoints

- **Live Browser Workbench (Zero Install)**: [https://wenhuang2333.github.io/LIWENFuel/](https://wenhuang2333.github.io/LIWENFuel/) or run locally:
  ```sh
  node studio/tools/serve.mjs --port 4173
  ```
- **Mooncakes CLI & Library** (CI lock in `script/toolchain.lock`: `moonc v1.0.0-rc3+59b6157b9`; GitHub Release `v0.5.1` is published with Sigstore bundle at [`releases/tag/v0.5.1`](https://github.com/wenhuang2333/LIWENFuel/releases/tag/v0.5.1), while Mooncakes registry still serves `0.5.0` until `moon publish` runs; checklist in [`docs/V0.5.1-RELEASE-CHECKLIST.md`](docs/V0.5.1-RELEASE-CHECKLIST.md)):
  ```sh
  moon install zhanshishan/liwenfuel/cmd/liwenfuel@0.5.0   # 0.5.1 pending moon publish
  moon add zhanshishan/liwenfuel@0.5.0
  ```
- **Build from Source**:
  ```sh
  git clone https://github.com/wenhuang2333/LIWENFuel.git
  cd LIWENFuel
  moon update
  moon build --target native cmd/liwenfuel
  ```
- **CLI v2 Quickstart** (`govern`, `verify`, `bound`, `admit`, `run`, `trace`, `gc`, `component`):
  ```sh
  BIN=./_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe

  $BIN govern examples/add.wasm -o /tmp/add.gov.wasm \
    --mem-pages 16 --opt-slack 16 --witness /tmp/add.wit.json --json

  $BIN verify --v2 /tmp/add.gov.wasm \
    --original examples/add.wasm --witness /tmp/add.wit.json --json

  $BIN bound --v2 examples/agent_sandbox_demo/plugins/text_transform.wasm \
    --export process --param 0:0:64 --report /tmp/bound.v2.json

  $BIN admit --bound /tmp/bound.v2.json \
    --original examples/agent_sandbox_demo/plugins/text_transform.wasm \
    --arg 64 --fuel 1000 --depth 64 --mem-pages 16

  $BIN run /tmp/add.gov.wasm --original examples/add.wasm --witness /tmp/add.wit.json --invoke run --engine v8 --fuel 1000 --depth 64 --mem-pages 16 --json
  ```
- **MoonBit Library Facade (`zhanshishan/liwenfuel/src/liwenfuel`)**:
  ```moonbit
  let policy = @cost.PolicyIdentity::default_lfs2()
  let gov = @liwenfuel.govern(wasm_bytes, policy)
  let ver = @liwenfuel.verify_v2(gov.bytes, policy, original=wasm_bytes, witness=gov.witness)
  assert_true(ver.ok)
  let bound = @liwenfuel.bound_v2(wasm_bytes, "process", [{ param_idx: 0, min: 0L, max: 1024L }])
  ```

### Source & License

| Path | Role |
| --- | --- |
| `cmd/liwenfuel/` | Native CLI (`v1` & grouped `v2` commands) |
| `src/` | Pure MoonBit packages (rewriting, optimization, WCET, isolated TCB verification, tracing, GC, Component, Web ABI) |
| `studio/` | Zero-dependency static HTML/ESM Studio v2 with in-browser Web Worker core |
| `contracts/` | Versioned JSON Schemas (`v1` & `v2`) |
| `examples/` | Runnable Wasm/MoonBit/AI-Agent sandbox demos and Python `receipt_check.py` |
| `script/` & `tests/` | Dependency isolation, 4-backend determinism, fuzzing, and conformance suites |

Original pure MoonBit implementation; design references and third-party package attributions are listed in [`docs/SOURCES.md`](docs/SOURCES.md). Licensed under [Apache License 2.0](LICENSE).

---

<a id="简体中文"></a>

## 简体中文

**基于纯 MoonBit 构建的引擎无关、可独立验证的 WebAssembly 执行治理、见证核验插桩优化与静态最坏燃料/资源上界分析平台（支持 `LFS-1` 与 `LFS-2`）。**

LIWENFuel 将 WebAssembly 的资源计量与安全护栏转化为**零新增宿主导入**的标准二进制重写，并配套可信根机械隔离的独立验证器与执行前静态分析引擎。处理后的模块仍是标准 `.wasm`，在受支持子集内按同一冻结账本口径运行（`V8` 与 `wasm5` 已在 Gate 验证；`Wasmoon` 另有仅比对 stdout 的差分脚本；`Wasmtime` 子进程适配器已提供但未在当前基准记录中实测）。不支持的 Wasm 3.0 提案（SIMD、memory64、multi-memory、异常处理、线程/原子操作）均 fail-closed 拒绝。

### 可实现功能

- **多维执行治理（`policy-v1`）**：统一施加 CPU Fuel（`Strict` / `BoundedLazy`）、64 位无回绕内存与表配额、支持尾调用的调用栈深度守卫（`UnitDepth` / `WeightedFrame`）、IEEE-754 无分支 NaN 规范化以及静态导入能力审计（配置 `allow_modules` 时为白名单模式；留空时仅拒绝 `deny_modules`/`deny_patterns` 与默认非确定性导入）。
- **见证核验插桩优化（`opt-v1`）**：通过有界松弛无环合并、循环检查精简、叶函数栈守卫消除与浮点三值格 NaN 消除压低运行开销，并生成供线性时间翻译验证核验的 `OptWitness`。（`docs/evidence/benchmark-v2.md` 如实记录：B-2 微循环在 V8 上相对 Strict 的加速为 0.0%，B-4 `string` 精确合并膨胀比为 1.563×，略高于 1.55× 目标。）
- **执行前静态燃料/资源上界与准入（`bound-v2` / `admit-v2`）**：在执行前推导多项式燃料、栈深与内存页上界（非硬件时钟 WCET），对超预算调用或不可证明有界的循环采取保守拒收并给出可定位诊断。
- **隔离验证与跨语言复核（`verify` / `verify_v2`）**：验证器不依赖规划、插桩与优化包（`src/verify_v2` 仍共享 `src/wasm` 与 `src/cost`），独立校验 ABI 模板、`OptWitness`、逆序擦除还原原件摘要、`cert-v2` 哈希绑定及 Wasm-GC 约束，并配套零依赖 Python 检查器 `receipt_check.py`。
- **Wasm-GC、Component、追踪与 Studio v2**：支持 `gc-restricted-2` 计量与独立线扫验证（`gc-cost-v2` 仍标记 `receipt_ready=false`）、Component 外层结构读取与字段差异定位、控制流追踪（`trace-v1`）、可复用 GitHub Action 门禁（支持可选 SARIF 2.1.0 输出），以及基于浏览器 Web Worker 本地零上传验真的 **LIWENFuel Studio v2**。

### 算法与运行原理

1. **零导入二进制重写**：所有计量、配额、栈深、NaN 与追踪状态全部保存在模块私有可变全局中，并通过尾部控制导出（`__lf_*`）与宿主交互，无需改动运行时接口。
2. **证明守恒优化**：利用 WebAssembly 结构化区域树与 Tarjan SCC 调用图，在声明的松弛上界（`B_max >= 0`）内向上合并无环扣费并消除冗余栈/NaN 检查，同时保证停机性与最坏记账严格守恒。
3. **TCB 隔离与逆序擦除**：`src/verify` 与 `src/verify_v2` 在依赖上与插桩/优化代码完全隔离（由 `script/check-deps.sh` 强制检查）；验证时先线性核验模板与 `OptWitness`，再按 `Trace → Fuel → Stack → Quota → NaN` 逆序剥离插桩并核对还原后的原件 SHA-256。
4. **静态仿射与跨过程分析**：采用带溢出保护的非负单调多项式（`PolyExpr`）、四条件无回绕仿射循环上界推理与自底向上 Tarjan SCC 传播，无需启动运行时或外部 SMT 求解器即可完成执行前准入裁决。

### 安装渠道与命令入口

- **在线演示工作台（免安装）**：[https://wenhuang2333.github.io/LIWENFuel/](https://wenhuang2333.github.io/LIWENFuel/)，或本地启动：
  ```sh
  node studio/tools/serve.mjs --port 4173
  ```
- **通过 Mooncakes 安装 CLI 与库**（CI 锁定版本见 `script/toolchain.lock`：`moonc v1.0.0-rc3+59b6157b9`；GitHub Release `v0.5.1` 已发布并附 Sigstore 签名包，见 [`releases/tag/v0.5.1`](https://github.com/wenhuang2333/LIWENFuel/releases/tag/v0.5.1)；Mooncakes 注册表当前仍提供 `0.5.0`，待执行 `moon publish`，详见 [`docs/V0.5.1-RELEASE-CHECKLIST.md`](docs/V0.5.1-RELEASE-CHECKLIST.md)）：
  ```sh
  moon install zhanshishan/liwenfuel/cmd/liwenfuel@0.5.0   # 0.5.1 待执行 moon publish
  moon add zhanshishan/liwenfuel@0.5.0
  ```
- **源码构建**：
  ```sh
  git clone https://github.com/wenhuang2333/LIWENFuel.git
  cd LIWENFuel
  moon update
  moon build --target native cmd/liwenfuel
  ```
- **CLI v2 核心命令入口**（`govern`、`verify`、`bound`、`admit`、`run`、`trace`、`gc`、`component`）：
  ```sh
  BIN=./_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe

  $BIN govern examples/add.wasm -o /tmp/add.gov.wasm \
    --mem-pages 16 --opt-slack 16 --witness /tmp/add.wit.json --json

  $BIN verify --v2 /tmp/add.gov.wasm \
    --original examples/add.wasm --witness /tmp/add.wit.json --json

  $BIN bound --v2 examples/agent_sandbox_demo/plugins/text_transform.wasm \
    --export process --param 0:0:64 --report /tmp/bound.v2.json

  $BIN admit --bound /tmp/bound.v2.json \
    --original examples/agent_sandbox_demo/plugins/text_transform.wasm \
    --arg 64 --fuel 1000 --depth 64 --mem-pages 16

  $BIN run /tmp/add.gov.wasm --original examples/add.wasm --witness /tmp/add.wit.json --invoke run --engine v8 --fuel 1000 --depth 64 --mem-pages 16 --json
  ```
- **MoonBit 库门面接口（`zhanshishan/liwenfuel/src/liwenfuel`）**：
  ```moonbit
  let policy = @cost.PolicyIdentity::default_lfs2()
  let gov = @liwenfuel.govern(wasm_bytes, policy)
  let ver = @liwenfuel.verify_v2(gov.bytes, policy, original=wasm_bytes, witness=gov.witness)
  assert_true(ver.ok)
  let bound = @liwenfuel.bound_v2(wasm_bytes, "process", [{ param_idx: 0, min: 0L, max: 1024L }])
  ```

### 源码结构与许可

| 目录 | 说明 |
| --- | --- |
| `cmd/liwenfuel/` | 原生 CLI（兼容 `v1` 与分组 `v2` 命令） |
| `src/` | 纯 MoonBit 核心包（治理重写、证明守恒优化、静态 WCET、隔离 TCB 验证、追踪、GC、Component、Web ABI） |
| `studio/` | 零依赖静态网页工作台 Studio v2（内嵌浏览器 Web Worker 核心） |
| `contracts/` | 版本化 JSON Schema 契约（`v1` 与 `v2`） |
| `examples/` | Wasm / MoonBit / AI Agent 沙箱示例与 Python 独立检查器 `receipt_check.py` |
| `script/` 与 `tests/` | 依赖隔离检查、四后端一致性、模糊测试与契约集成测试 |

本项目为纯 MoonBit 原创实现；设计参考思路与第三方依赖许可见 [`docs/SOURCES.md`](docs/SOURCES.md)。代码按 [Apache License 2.0](LICENSE) 开源发布。
