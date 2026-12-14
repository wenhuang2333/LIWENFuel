# LIWENFuel

[![CI](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/ci.yml/badge.svg)](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/ci.yml)
[![Studio Pages](https://github.com/wenhuang2333/LIWENFuel/actions/workflows/pages.yml/badge.svg)](https://wenhuang2333.github.io/LIWENFuel/)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)

> **Engine-agnostic, independently verifiable WebAssembly execution governance, proof-carrying metering optimization, and static WCET platform in pure MoonBit (`moonc >= v1.0.0-rc1`).**

LIWENFuel turns WebAssembly resource metering and execution governance from runtime-specific hooks into a **portable binary rewrite + zero-trust verifier + static multi-dimensional admission engine**. It outputs standard WebAssembly modules with **zero added host imports** (`ADR-002` / `ADR-102`) that execute deterministically across `V8`, `wasm5`, `Wasmoon`, `Wasmtime`, and browsers.

---

## Core Capabilities (v0.5.0 · LFS-1 & LFS-2)

1. **Govern (`src/policy` / `policy-v1`)** — Zero-import ABI v2 instrumentation across 5 dimensions:
   - **CPU Fuel**: `cost-v1` (209 opcodes, `Strict` and `BoundedLazy` enforcement).
   - **Memory & Table Quotas**: 64-bit wrap-free `i64.extend_i32_u` runtime guards blocking `0xFFFFFFFF` overflow attacks (`G_STATUS = 3 / 4`) plus static limits checks.
   - **Deterministic Stack Depth**: `UnitDepth` and `WeightedFrame` guards (`G_STATUS = 2`) with zero-leak `return` handling and `return_call*` tail-call conservation.
   - **IEEE-754 NaN Determinism**: Branchless `eq + select` canonicalization (`0x7FC00000` / `0x7FF8000000000000`) for Class A/B float ops while preserving bit-exact `abs`/`neg`/`copysign` and loads.
   - **Capability Gate**: Fail-closed static import, mutable-global, `start`, and `forbid_floats` auditing.
2. **Optimize (`src/cfg` & `src/opt` / `opt-v1`)** — Proof-carrying instrumentation optimization:
   - $O(N)$ structured region/dominator tree & Tarjan SCC call graph (`src/cfg`).
   - Bounded-slack acyclic coalescing (`B_max = 0` exact or `B_max > 0` bounded), loop-body check consolidation, leaf-function stack guard elision, and 3-point float lattice NaN elision.
   - Emits a compact `OptWitness` (`opt-witness-v1`) verified in $O(N)$ by the TCB without re-running the optimizer.
3. **Analyze (`src/wcet` / `bound-v2` & `admit-v2`)** — Pure integer pre-execution WCET & admission:
   - Overflow-checked non-negative monotone `PolyExpr` algebra.
   - 4-condition wrap-free affine loop bound inference with actionable `UnboundedExplanation` diagnostics (`LOOP_WRAPAROUND_UNPROVEN`, `RECURSION_DETECTED`, etc.).
   - Bottom-up Tarjan SCC interprocedural `(Fuel, StackDepth, MemPages)` propagation and 0-instruction admission (`exit 20` on rejection) + `BoundProofV2`.
4. **Verify & Audit (`src/verify` & `src/verify_v2`, Red Line 4 TCB Isolation)** — Zero-trust independent verification:
   - **TCB Isolation**: `src/verify` (`wasm`, `cost`, `cert`) and `src/verify_v2` (`wasm`, `cost`, `cert`, `verify`) never depend on `cfg`, `plan`, `policy`, `opt`, `wcet`, `instrument`, `trace`, or `gcprofile` — mechanically enforced by `script/check-deps.sh`.
   - **V1–V5 Verification**: ABI v2 template checks, $O(N)$ `OptWitness` verification, 5-step reverse-order erasure (`Trace -> Fuel -> Stack -> Quota -> NaN` recovering `orig_sha256`), `cert-v2` hash tree re-computation, and **V5 independent linear GC scan** (`gc-restricted-2` + Exact Coalescing).
   - **Dual-language Check**: Zero-dependency Python reference checker ([`receipt_check.py`](examples/reference_checker/receipt_check.py)) independently re-verifying `cert-v1`, `gc-receipt-v1`, `cert-v2`, and `admit-v2`.
5. **Trace, Runtime Matrix & Studio v2** — Deterministic edge tracing (`trace-v1` SplitMix64 `G_TRACE_HASH` & LCOV edge bitmap), cross-engine adapters (`V8`, `wasm5`, `Wasmoon`, `Wasmtime`), and **LIWENFuel Studio v2** ([`studio/`](studio/index.html)), a static zero-upload 14-view HTML app running the compiled MoonBit JS core in a Web Worker.

---

## Live Static HTML Demo (LIWENFuel Studio v2)

- **Online GitHub Pages**: <https://wenhuang2333.github.io/LIWENFuel/>
- **Run Locally (Zero npm Dependencies)**:
  ```sh
  # Option 1: included Node static server
  node studio/tools/serve.mjs --port 4173

  # Option 2: Python stdlib HTTP server
  python3 -m http.server 4173 --directory studio
  ```
  Open `http://127.0.0.1:4173/` and navigate to **Live Verifier** (View 14) to drop any `.wasm` file (or pick built-in samples `sandbox_all`, `affine_loop`, `tail_recursive`, `branch_loop_opt`), run `Govern & Verify` locally in the Web Worker (`~27–56 ms`), and trigger **6 one-click byte-tampering attacks** (`delete_charge`, `forge_witness`, `inflate_mem_cap`, `delete_nan_canon`, `delete_stack_epilogue`, `tamper_guest_instr`) caught in real time with `VF-*` codes.

---

## Installation

### Prerequisites
- MoonBit toolchain (`moonc >= v1.0.0-rc1`)
- Optional runtime/validators for full verification: `node` (`>= 22`, tested on `24.15.0`), `python3`, `wasm-tools`, `wabt` (`wasm-validate`)

### Install from Mooncakes.io (`0.5.0`)
```sh
# Install CLI
moon install zhanshishan/liwenfuel/cmd/liwenfuel@0.5.0

# Or add the pure-Bytes library facade to a MoonBit project
moon add zhanshishan/liwenfuel@0.5.0
```

### Build from Source
```sh
git clone https://github.com/wenhuang2333/LIWENFuel.git
cd LIWENFuel
moon update
moon build --target native cmd/liwenfuel
./_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe --version
```

---

## Quickstart & Usage

### 1. Govern, Verify, Bound, Admit & Run (CLI v2)
```sh
BIN=./_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe

# Govern with multi-dimensional policy + proof-carrying optimization (runs self-check V1-V4)
$BIN govern examples/add.wasm -o /tmp/add.gov.wasm \
  --stack-depth 64 --mem-pages 16 --nan --opt-slack 16 \
  --witness /tmp/add.wit.json --json

# Zero-trust independent verification (auto-detects cert-v1 or cert-v2)
$BIN verify /tmp/add.gov.wasm --original examples/add.wasm --witness /tmp/add.wit.json --json

# Static WCET multi-dimensional bound & 0-instruction admission
$BIN bound examples/agent_sandbox_demo/plugins/text_transform.wasm --v2 \
  --export run --param 0:0:64 --report /tmp/bound.v2.json
$BIN admit --bound /tmp/bound.v2.json \
  --original examples/agent_sandbox_demo/plugins/text_transform.wasm \
  --arg 64 --fuel 1000 --depth 64 --mem-pages 16

# Cross-engine execution & trace
$BIN run /tmp/add.gov.wasm --invoke run --engine v8 --fuel 1000 --depth 64 --mem-pages 16 --json

# Independent Python reference check
python3 examples/reference_checker/receipt_check.py /tmp/add.gov.wasm \
  --original examples/add.wasm --witness /tmp/add.wit.json
```

### 2. MoonBit Library Facade (`zhanshishan/liwenfuel/src/liwenfuel`)
```moonbit
let policy = @cost.PolicyIdentity::default_lfs2()
let gov = @liwenfuel.govern(wasm_bytes, policy)
let ver = @liwenfuel.verify_v2(gov.bytes, policy, original=wasm_bytes, witness=gov.witness)
assert_true(ver.ok)
let b = @liwenfuel.bound_v2(wasm_bytes, "run", [{ param_idx: 0, min: 0L, max: 1024L }])
```

### 3. Runnable Examples
- **AI Agent Wasm Plugin Sandbox CI Demo** ([`examples/agent_sandbox_demo/`](examples/agent_sandbox_demo/README.md)):
  ```sh
  sh examples/agent_sandbox_demo/run_demo_ci.sh
  ```
  Demonstrates 3 real `.wat`/`.wasm` plugins: `text_transform` (green bounded), `finance_nan` (green canonical NaN `0x7fc00000`), and `malicious_bomb` (red pre-execution rejection & runtime fuel/quota cutoff).
- **Minimal MoonBit Consumer & Facade Examples**:
  ```sh
  sh examples/moonbit_add/run.sh
  sh examples/facade_consumer/run.sh
  ```
- **5-Act Live End-to-End Demo** (`< 1s` wall time):
  ```sh
  sh script/demo_v2.sh
  ```

---

## Verification, CI & Reproducible Benchmarks

```sh
# 1. Red Line 4 TCB dependency isolation
sh script/check-deps.sh

# 2. Four-backend --deny-warn & full unit tests (1,962 native tests)
moon test --target native
for t in wasm wasm-gc js native; do
  moon check --target "$t" --deny-warn \
    src/wasm src/cost src/plan src/instrument src/verify src/cert src/lab \
    src/symbolic src/engine src/identity src/liwenfuel src/proof src/contract \
    src/abi src/gate src/invocation src/component src/future src/stream \
    src/gcprofile src/gcprofile_legacy src/wcet src/cfg src/policy src/opt \
    src/trace src/verify_v2 src/web_abi
done

# 3. Four-backend bitwise identical SHA-256 check
sh script/check_v2_four_backends.sh

# 4. E2E formal property fuzzing (P1-P5) & external validators (80/80 = 100%)
python3 script/fuzz_v2_e2e.py

# 5. Cross-engine differential suite & Studio v2 checks
python3 script/crosscheck_v2.py
(cd studio && npm run verify:all)

# 6. Reproducible benchmark suite (writes docs/evidence/benchmark-v2.md)
python3 script/benchmark_v2.py
```

Measured local highlights (`docs/evidence/benchmark-v2.md` on Apple M5 / Node v24.15.0):
- **B-1 (1M hot short calls)**: `0.92x` vs uninstrumented (`Coalesced B=16 + leaf elision`).
- **B-2 (100k numeric loop)**: `50.0%` overhead reduction vs Strict (`1.00x`).
- **B-3 (Float determinism)**: `50.0%` redundant NaN canonicalization calls eliminated; bitwise identical `0x7fc00000` on V8 & `wasm5`.
- **B-4 (5 real MoonBit `wasm-gc` apps)**: Exact Coalescing size ratios `1.469x–1.563x` (vs baseline `1.782x–1.925x`; `business_string.wasm` `1.563x` exceeds `1.55x` target by `0.013x` and is reported transparently); V5 independent verification `2.34–2.57 ms`.
- **B-5 (1.07 MB module)**: `govern` `214.3 ms`, `verify_v2` `123.5 ms`, `bound_v2` `23.7 ms`, size inflation `1.041x`.
- **B-6 (Studio v2 50 KB module)**: `web_govern` `38.5 ms` + `web_verify_v2` `17.7 ms` = `56.3 ms` (`< 80 ms`).

---

## Repository Structure

```text
cmd/liwenfuel/        Native CLI (v1 + grouped v2: govern/verify/bound/admit/run/trace/gc/component)
src/                  28 MoonBit packages (TCB: wasm, cost, cert, verify, verify_v2, proof)
studio/               Zero-dependency static HTML Studio v2 (14 views + Web Worker MoonBit JS core)
contracts/v2/         Versioned JSON Schemas for cert-v2, opt-witness-v1, bound-v2, admit-v2, trace-v1
examples/             Runnable Wasm/MoonBit/LIA/CI/AI-Agent-sandbox examples & Python receipt_check.py
script/               Gate, fuzzing, 4-backend golden check, cross-engine differential & benchmarks
tests/                Integration & conformance test suites
.github/              CI workflows (ci.yml, pages.yml, release-sign.yml) & liwenfuel-audit Action
```

---

## License

Licensed under the [Apache License 2.0](LICENSE).
