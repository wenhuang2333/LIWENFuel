# LIWENFuel

[![CI](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/ci.yml/badge.svg)](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/ci.yml)
[![Studio Pages](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/pages.yml/badge.svg)](https://wenhuang2333.github.io/LIWENFuel/)
[![Mooncakes 0.5.1](https://img.shields.io/badge/Mooncakes-0.5.1-blue.svg)](https://mooncakes.io/docs/#/zhanshishan/liwenfuel/)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)
[![MoonBit](https://img.shields.io/badge/Lang-MoonBit-purple.svg)](https://www.moonbitlang.com/)

[English](#english) | [简体中文](#简体中文)

---

<a id="english"></a>

## English

**Engine-agnostic, independently verifiable WebAssembly execution governance, witness-checked metering optimization, and static worst-case fuel/resource bound platform in pure MoonBit (`LFS-1` & `LFS-2`).**

LIWENFuel rewrites WebAssembly modules with **zero added host imports**—storing fuel, quota, stack, NaN, and trace state in private mutable globals with tail control exports (`__lf_*`). Governed outputs remain standard `.wasm` binaries running under the same frozen ledger rules across engines (`V8` and `wasm5` verified in Gate; `Wasmoon` stdout-only differential check available; `Wasmtime` subprocess adapter present). Unsupported Wasm 3.0 proposals (SIMD, memory64, multi-memory, exception handling, threads/atomics) fail closed.

- **Live Studio v2 (zero install, zero upload)**: [https://wenhuang2333.github.io/LIWENFuel/](https://wenhuang2333.github.io/LIWENFuel/) — 14 views with the compiled MoonBit core running inside a browser Web Worker.
- **Release**: GitHub Release [`v0.5.1`](https://github.com/wenhuang2333/LIWENFuel/releases/tag/v0.5.1) (keyless Sigstore bundle) and Mooncakes `zhanshishan/liwenfuel@0.5.1`.
- **Key features**: `policy-v1` multi-dimensional governance (Strict/BoundedLazy fuel, 64-bit wrap-free memory/table quotas, tail-call-safe stack depth, branchless NaN canonicalization, static import capability gate), `opt-v1` witness-checked optimization, `bound-v2`/`admit-v2` static polynomial bounds, TCB-isolated `verify`/`verify_v2` reverse erasure, `gc-restricted-2` Wasm-GC metering & V5 linear verification, Component Model outer-graph inspect/diff, `trace-v1` CFG digest/edge tracing, reusable GitHub Action with SARIF 2.1.0, and zero-dep Python `receipt_check.py`.

### Quickstart

#### 1. Studio v2 (browser workbench)

Open [https://wenhuang2333.github.io/LIWENFuel/](https://wenhuang2333.github.io/LIWENFuel/) or serve locally:

```sh
node studio/tools/serve.mjs --port 4173
# Open http://127.0.0.1:4173/
```

#### 2. CLI v2 (`govern`, `verify`, `bound`, `admit`, `run`, `trace`, `gc`, `component`)

Install the published binary or build from source (`script/toolchain.lock` pins `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`; also verified locally on `0.1.20261126`):

```sh
moon install zhanshishan/liwenfuel/cmd/liwenfuel@0.5.1
# or from source:
moon update && moon build --target native cmd/liwenfuel
```

Run end-to-end on `examples/add.wasm` (export `run() -> i32`, returns `3`) with the default `policy-v1` (`max_pages: 64`, `max_coalesce_slack: 16`). On `run`, `--mem-pages` sets the runtime quota cap; pass `--policy <file.json>` (and matching flags to `verify --v2`) when governing with a custom policy:

```sh
BIN=./_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe

$BIN govern examples/add.wasm -o /tmp/add.gov.wasm --witness /tmp/add.wit.json

$BIN verify --v2 /tmp/add.gov.wasm \
  --original examples/add.wasm --witness /tmp/add.wit.json
# ok: level=original-bound functions=1 charge_points=5

$BIN run /tmp/add.gov.wasm \
  --original examples/add.wasm --witness /tmp/add.wit.json \
  --invoke run --engine v8 --fuel 1000 --depth 64 --mem-pages 16 --json
# "budget_set": true, "fuel_used": 21, "depth_limit": 64, "mem_pages": 16, "result": "3"
```

Static pre-execution bound & admission, plus per-subcommand help (57 subcommands and `trace`/`gc`/`component` groups):

```sh
$BIN bound --v2 examples/agent_sandbox_demo/plugins/text_transform.wasm \
  --export process --param 0:0:64 --report /tmp/bound.v2.json
$BIN admit --bound /tmp/bound.v2.json \
  --original examples/agent_sandbox_demo/plugins/text_transform.wasm \
  --arg 64 --fuel 1000 --depth 64 --mem-pages 16
$BIN verify --help
```

#### 3. MoonBit library (`zhanshishan/liwenfuel/src/liwenfuel`)

```sh
moon add zhanshishan/liwenfuel@0.5.1
```

```moonbit
let policy = @liwenfuel.default_policy() // or @policy.PolicySpec::default_lfs2().to_identity()
let gov = @liwenfuel.govern(wasm_bytes, policy)
let ver = @liwenfuel.verify_v2(gov.bytes, policy, original=wasm_bytes, witness=gov.witness)
assert_true(ver.ok)
let bound = @liwenfuel.bound_v2(wasm_bytes, "process", [{ param_idx: 0, min: 0L, max: 1024L }])
let admit = @liwenfuel.admit_v2(bound, wasm_bytes, [64L], { fuel: 50000L, depth: 64, mem_pages: 16L })
```

### TCB Isolation & Architecture

`script/check-deps.sh` mechanically enforces that verification and proof packages never depend on planners, optimizers, or rewriters:

| Package | Allowed dependencies | Role |
| --- | --- | --- |
| [`src/verify`](src/verify) | `wasm`, `cost`, `cert` | LFS-1 structural & `original-bound` reverse-erasure verifier |
| [`src/verify_v2`](src/verify_v2) | `wasm`, `cost`, `cert`, `verify` | LFS-2 V1–V5 verifier (`OptWitness`, reverse `Trace → Fuel → Stack → Quota → NaN`, GC linear check) |
| [`src/proof`](src/proof) | `wasm`, `cost`, `cert`, `verify`, `symbolic` (test-only `instrument`) | Coverage & `BoundProofV2` checker |

Repository layout (all non-README prose docs removed; root contains only `moon.mod`, `README.md`, `README.mbt.md`, `LICENSE`, `.gitattributes`, `.gitignore`, `.moonignore`):

| Path | Files | Role |
| --- | ---: | --- |
| [`src/`](src/) | 308 (28 pkgs) | Pure MoonBit core: rewrite, `opt-v1`, `wcet`, `verify`/`verify_v2`, `proof`, `proof_lemmas`, `trace`, `gcprofile` (cohesive split incl. `gc_hardening_wbtest.mbt`), `component`, `web_abi` |
| [`cmd/liwenfuel/`](cmd/liwenfuel/) | 54 | Native CLI (`v1` flat + grouped `v2` commands) |
| [`studio/`](studio/) | 83 | Zero-dependency static HTML/ESM Studio v2 (14 views, vendored `liwenfuel-web.js` Worker core, 87 tests) |
| [`contracts/`](contracts/) | 86 | `schemas/` (79 v1 JSON Schemas) and `v2/` (7 LFS-2 schemas) |
| [`tests/`](tests/) | 59 | Integration tests (incl. `cli_hardening_test.mbt`), `vectors/` (10 JSON packs), and `baselines/` (2 historical baselines) |
| [`examples/`](examples/) | 73 | Wasm, MoonBit, `wasm-gc` corpus, AI-agent sandbox, CI action fixture, LIA vectors, Python `receipt_check.py` |
| [`demo/`](demo/) | 11 | 30-second 4-act demo (`00-killer-30s.sh`) + 7 focused demos (`01`–`07`) |
| [`script/`](script/) | 106 | Toolchain lock, TCB dependency check, conformance/contract/benchmark runners, `check.sh` |
| [`.github/`](.github/) | 13 | 3-OS CI & Gate workflows, GitHub Pages, Sigstore release signing, `liwenfuel-audit` Action |

### Benchmarks

Measured in-process on V8 (`script/benchmark_v2.py` and `script/bench_opt_10m.py`). Missed targets are reported verbatim as **FAIL**.

**Suite B-1..B-6** (macOS Apple M5, Node `v24.15.0`, `moon 0.1.20261218`, release CLI, `wasm5`/`wasmoon`/`wasmtime` available):

| Suite | Measurement | Target | Status |
| --- | --- | --- | --- |
| B-1 hot short calls (1M host calls) | orig `7.658 ms`, Strict `6.563 ms` (`0.86x`), `B=16`+leaf `6.265 ms` (**`0.82x`**) | V8 `<= 1.55x` | **PASS** |
| B-2 numeric micro-loop (historical 100k run; `benchmark_v2.py` updated to `n=10_000_000, warmup=5`) | orig `0.144 ms`, Strict `0.142 ms` (`0.99x`), loop+`B=16` `0.141 ms` (`0.98x`, **`0.0%`** reduction — sub-ms timer floor) | `40%–65%` reduction, `<= 1.45x` | **FAIL** (historical 100k) |
| B-3 NaN canon elision | naive `8` calls vs `opt-v1` `4` calls (**`50.0%`** elided); V8 & `wasm5` bits `0x7fc00000` | `40%–65%` elided | **PASS** |
| B-4 5 MoonBit `wasm-gc` programs (exact coalescing, post-Fix-B `if`/`else` min-cost hoist) | `closure` `1.383x` (`4407→6097` B), `enum` `1.369x` (`4362→5970` B), `map` `1.369x` (`8725→11948` B), `nested` `1.373x` (`4136→5677` B), `string` **`1.426x`** (`3737→5328` B); all `v5_ok=True`, `viols=0`, `receipt_ready=True` | `<= 1.55x`, V5 pass | **PASS** |
| B-5 synthetic 1,070,954 B module | `govern` `249.8 ms` p50, `verify_v2` `153.2 ms` p50, `bound_v2` `27.4 ms` p50, output `1,114,652` B (**`1.041x`**) | `<= 600 / 320 ms`, `<= 1.08x` | **PASS** |
| B-6 Studio web core (50,199 B) | `web_govern` `41.615 ms` + `web_verify_v2` `20.762 ms` = **`62.377 ms`** p50 | `< 80 ms` | **PASS** |

**10M-iteration multi-branch FNV loop** (`multibranch-fnv-loop`, 143 B orig, result `789354082`, `warmup=2, samples=9` on macOS M5 release / `warmup=3, samples=11` on Windows 11 debug):

- **macOS Apple M5** (Node `v24.15.0`, `moon 0.1.20261218`, release CLI): orig `17.58 ms`, `strict` `39.81 ms` (`2.26x`), `bounded_lazy` `38.64 ms` (`-5.25%` overhead), `opt-v1` `21.44 ms` (`1.22x`, **`-82.63%`** overhead vs strict, `-46.14%` runtime), `bounded_lazy+opt-v1` `23.88 ms` (`-71.64%` overhead).
- **Windows 11** (Node `v24.14.0`, `moon 0.1.20261126`, debug CLI, `wasm5`/`wasmoon`/`wasmtime` unavailable): orig `45.37 ms`, `strict` `45.41 ms` (`1.0009x`), `bounded_lazy` `45.43 ms`, `opt-v1` `47.58 ms` (`1.0486x`, charge pts `13→12`, 3 regions coalesced), `bounded_lazy+opt-v1` `45.46 ms` (p95 `45.76 ms`).

### Demos, Examples & Reference Checker

| Workflow | Command |
| --- | --- |
| 30s 4-act demo (all 7 demos `01`–`07`) | `sh demo/00-killer-30s.sh` (`sh script/demo.sh`) |
| Agent sandbox demo (LFS-2) | `sh examples/agent_sandbox_demo/run_demo_ci.sh --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel[.exe]` |
| Facade consumer (`0.5.1`) | `sh examples/facade_consumer/run.sh` (registry: `sh examples/facade_consumer/run_published.sh`) |
| MoonBit Wasm `add3` (`Bounded(7)`) | `sh examples/moonbit_add/run.sh` |
| MoonBit `wasm-gc` & business corpus | `sh examples/moonbit_gc/run.sh` · `sh examples/moonbit_gc/build_business.sh` · `python3 script/gc_business_corpus_test.py --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe` |
| CI action fixture (budget 7 pass / 6 fail) | `bash demo/05-ci-action.sh` |
| Component build / inspect / diff | `WASM_TOOLS=wasm-tools sh examples/component/build.sh` · `liwenfuel component-inspect examples/component/moonbit-add.component.wasm --json` · `liwenfuel component-check GOOD.wasm ACTUAL.wasm --json` |
| LIA 0.1 & policy-v2 vectors | `python3 examples/lia/build_report.py` · `python3 examples/lia/check_policy_vectors_v2.py --cli <liwenfuel>` · `python3 script/lia_test.py` |
| Zero-dep Python checker (`gc-receipt-v1`, `cert-v2`, `admit-v2`) | `python3 examples/reference_checker/receipt_check.py receipt.json original.wasm metered.wasm --json` |
| Collect Studio bundle / rebuild `.wasm` | `node studio/tools/collect.mjs --cli <liwenfuel> --wasm <module.wasm> --out <bundle-dir>` · `wat2wasm examples/add.wat -o examples/add.wasm` |

Optional external tools: `wasm5` (differential engine), `wasm-tools` (component/GC canonicalization), `wat2wasm` (WAT regeneration), `z3` (`moon prove src/proof_lemmas`). Note: `examples/ci_action_demo/toolchain/script/install_moonbit.sh` stays byte-identical to `script/install_moonbit.sh` (enforced by `script/audit_test.py`).

### Protocol & Known Notes

- **`cert_v2.tool = "liwenfuel/1.0.0"`** is an intentional frozen wire constant enforced in `src/verify_v2` and baked into `studio/vendor/liwenfuel-web.js` and published `0.5.1` certificates (not a version mismatch; `cert-v1` emits `liwenfuel@0.5.1`).
- **`gc-cost-v2`** currently emits `receipt_ready: false` while runtime-length sites remain outside receipt issuance.
- **`script/toolchain.lock`** pins `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`; local Windows verification passed on `moon 0.1.20261126` / Node `v24.14.0` / Python `3.12` (`1,117` native debug & release tests, `16/16` `wasm` & `js` facade, `103/103` `wasm-gc` core, `87/87` Studio).

### Build & Test

Run in a Bash/POSIX shell (on Windows use Git Bash, since PowerShell does not glob-expand `src/*`):

```sh
moon check --target wasm --deny-warn src/* tests/integration
moon check --target wasm-gc --deny-warn src/* tests/integration
moon check --target js --deny-warn src/* tests/integration
moon check --target native --deny-warn src/* tests/integration cmd/liwenfuel
moon build --target native cmd/liwenfuel
moon test
moon test --target js src/liwenfuel
cd studio && npm run verify:all
# Resync vendored JS core after modifying src/web_abi:
moon build --target js --release src/web_abi && cd studio && npm run sync:web-core
# Python v2 checks (requires built CLI; jsonschema needed for contract schema check):
python3 script/check_contracts_v2.py
python3 script/reference_v2_test.py
python3 script/cli_group_test.py
python3 script/help_coverage_test.py
```

Licensed under [Apache License 2.0](LICENSE).

---

<a id="简体中文"></a>

## 简体中文

**基于纯 MoonBit 构建的引擎无关、可独立验证的 WebAssembly 执行治理、见证核验插桩优化与静态最坏燃料/资源上界分析平台（`LFS-1` & `LFS-2`）。**

LIWENFuel 以**零新增宿主导入**的方式重写 WebAssembly 二进制：燃料、配额、栈深、NaN 规范化与追踪状态全部保存在模块私有可变全局中，并通过尾部控制导出（`__lf_*`）交互。处理后的模块仍是标准 `.wasm`，跨引擎遵循同一冻结账本口径（Gate 验证 `V8` 与 `wasm5`；另有 `Wasmoon` stdout 差分与 `Wasmtime` 子进程适配器）。不支持的 Wasm 3.0 提案（SIMD、memory64、multi-memory、异常处理、线程/原子操作）均 fail-closed 拒绝。

- **在线 Studio v2（免安装、零上传）**：[https://wenhuang2333.github.io/LIWENFuel/](https://wenhuang2333.github.io/LIWENFuel/) — 14 视图，浏览器 Web Worker 内置编译后的 MoonBit 核心。
- **发布**：GitHub Release [`v0.5.1`](https://github.com/wenhuang2333/LIWENFuel/releases/tag/v0.5.1)（含 Sigstore 签名包）与 Mooncakes `zhanshishan/liwenfuel@0.5.1`。
- **核心能力**：`policy-v1` 多维治理、`opt-v1` 见证核验优化、`bound-v2`/`admit-v2` 静态多项式上界与准入、TCB 隔离的 `verify`/`verify_v2` 逆序擦除、`gc-restricted-2` Wasm-GC 计量与 V5 线扫验证、Component 外层图读取/差异定位、`trace-v1` 控制流追踪、可复用 GitHub Action（含 SARIF 2.1.0）以及零依赖 Python `receipt_check.py`。

### 快速开始

```sh
# 1. Studio v2 本地启动
node studio/tools/serve.mjs --port 4173

# 2. 安装 CLI（或源码构建）
moon install zhanshishan/liwenfuel/cmd/liwenfuel@0.5.1
# moon update && moon build --target native cmd/liwenfuel

# 3. CLI v2 端到端（examples/add.wasm 导出 run() -> i32 = 3；默认策略 max_pages=64）
# 注：run 的 --mem-pages 是运行时配额上限；自定义治理策略请通过 --policy 传入。
BIN=./_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
$BIN govern examples/add.wasm -o /tmp/add.gov.wasm --witness /tmp/add.wit.json
$BIN verify --v2 /tmp/add.gov.wasm --original examples/add.wasm --witness /tmp/add.wit.json
$BIN run /tmp/add.gov.wasm --original examples/add.wasm --witness /tmp/add.wit.json \
  --invoke run --engine v8 --fuel 1000 --depth 64 --mem-pages 16 --json
# result: "3", fuel_used: 21, depth_limit: 64, mem_pages: 16

# 4. 子命令帮助
$BIN verify --help
```

MoonBit 门面库（`moon add zhanshishan/liwenfuel@0.5.1`）：

```moonbit
let policy = @liwenfuel.default_policy() // 或 @policy.PolicySpec::default_lfs2().to_identity()
let gov = @liwenfuel.govern(wasm_bytes, policy)
let ver = @liwenfuel.verify_v2(gov.bytes, policy, original=wasm_bytes, witness=gov.witness)
assert_true(ver.ok)
let bound = @liwenfuel.bound_v2(wasm_bytes, "process", [{ param_idx: 0, min: 0L, max: 1024L }])
let admit = @liwenfuel.admit_v2(bound, wasm_bytes, [64L], { fuel: 50000L, depth: 64, mem_pages: 16L })
```

### TCB 隔离与目录结构

`script/check-deps.sh` 强制校验验证与证明包不依赖规划、优化或重写包：`src/verify` 仅依赖 `wasm`/`cost`/`cert`，`src/verify_v2` 追加 `verify`，`src/proof` 仅在测试依赖 `instrument`。仓库已清理全部非 README 散文文档；根目录仅保留 `moon.mod`、`README.md`、`README.mbt.md`、`LICENSE`、`.gitattributes`、`.gitignore`、`.moonignore`。主要目录：`src/`（308 文件 / 28 包，含 `gcprofile` 模块化拆分与 `gc_hardening_wbtest.mbt`）、`cmd/liwenfuel/`（54）、`studio/`（83，87 项测试）、`contracts/`（86：`schemas/` 79 + `v2/` 7）、`tests/`（59：含 `cli_hardening_test.mbt`、`vectors/` 10 + `baselines/` 2）、`examples/`（73）、`demo/`（11）、`script/`（106）、`.github/`（13）。

### 基准测试摘要

所有未达标项均如实标记 **FAIL**（完整数据见上方英文表格）：

- **B-1..B-6**（B-1/2/3/5/6 为 macOS Apple M5，Node `v24.15.0`，`moon 0.1.20261218`，release CLI；B-4 为修复后本机重建 CLI 实测）：B-1 **PASS**（`0.82x`）、B-2 **FAIL**（历史 100k 微循环受限于亚毫秒计时底噪，`0.0%` / `0.98x`；`script/benchmark_v2.py` 已更新为 `n=10_000_000, warmup=5`）、B-3 **PASS**（消除 `50.0%` NaN 规范化调用）、B-4 **PASS**（Fix-B `if`/`else` 最小开销提升后全部 `<= 1.55x`：`closure` `4407→6097` B / `1.383x`、`enum` `4362→5970` B / `1.369x`、`map` `8725→11948` B / `1.369x`、`nested` `4136→5677` B / `1.373x`、`string` **`3737→5328` B / `1.426x`**，五项全部 `v5_ok=True`、`viols=0`、`receipt_ready=True`）、B-5 **PASS**（1.07 MB 模块 `govern` `249.8 ms` / `verify_v2` `153.2 ms` / `1.041x`）、B-6 **PASS**（Studio Web 核心 `62.4 ms < 80 ms`）。
- **10M 多分支 FNV 循环**：macOS M5 release 下 `opt-v1` `21.44 ms`（`1.22x`，相对 Strict 减少 **`82.63%`** 开销）；`bounded_lazy+opt-v1` `23.88 ms`（`-71.64%`）。Windows 11 debug 下 orig `45.37 ms`、strict `45.41 ms`、opt-v1 `47.58 ms`、`bounded_lazy+opt-v1` `45.46 ms`。

### 演示、示例与协议说明

- 常用演示与测试命令见上方英文表格（`demo/00-killer-30s.sh`、`script/demo.sh`、`examples/agent_sandbox_demo/run_demo_ci.sh`、`examples/facade_consumer/run.sh`、`examples/moonbit_add/run.sh`、`examples/moonbit_gc/run.sh`、`demo/05-ci-action.sh`、`examples/component/build.sh`、`examples/lia/build_report.py`、`examples/reference_checker/receipt_check.py`）。
- `cert_v2.tool = "liwenfuel/1.0.0"` 为冻结的协议常量（与 `studio/vendor/liwenfuel-web.js` 和已发布的 `0.5.1` 证书保持互操作），并非版本错误；`cert-v1` 输出 `liwenfuel@0.5.1`。
- `gc-cost-v2` 当前仍标记 `receipt_ready: false`。
- `script/toolchain.lock` 锁定 `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`；本机 Windows 在 `moon 0.1.20261126` 上完成验证（`1,117` 项原生 debug & release 测试、`wasm`/`js` 门面 `16/16`、`wasm-gc` 核心 `103/103`、Studio `87/87`）。

代码按 [Apache License 2.0](LICENSE) 开源发布。
