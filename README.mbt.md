# zhanshishan/liwenfuel

Engine-agnostic, independently verifiable WebAssembly execution governance, proof-carrying metering optimization, and static WCET platform in pure MoonBit (`LFS-1` & `LFS-2`).

- **Zero new host imports (`ADR-002` / `ADR-102`)**: All metering, quota, stack, NaN determinism, and trace state lives in private mutable globals with tail control exports (`__lf_*`).
- **TCB isolation (`Red Line 4`)**: `src/verify` and `src/verify_v2` depend only on `src/wasm`, `src/cost`, `src/cert` (and `src/verify` for `verify_v2`) — never on planners, optimizers, or rewriters.
- **Four-backend determinism**: Pure MoonBit packages compile cleanly with `--deny-warn` and produce identical SHA-256 digests across `wasm`, `wasm-gc`, `js`, and `native`.

## Installation

```sh
# Install CLI binary
moon install zhanshishan/liwenfuel/cmd/liwenfuel@0.5.0

# Add library dependency
moon add zhanshishan/liwenfuel@0.5.0
```

Requires `moonc >= v1.0.0-rc1`.

## Library API (`zhanshishan/liwenfuel/src/liwenfuel`)

```moonbit
// LFS-1 (frozen Core metering)
let report = @liwenfuel.bound(module_bytes)
let metered = @liwenfuel.instrument_default(module_bytes)
let check = @liwenfuel.verify(metered.bytes, original=module_bytes)

// LFS-2 (multi-dimensional governance + proof-carrying optimization + bound-v2)
let policy = @cost.PolicyIdentity::default_lfs2()
let gov = @liwenfuel.govern(module_bytes, policy)
let ver2 = @liwenfuel.verify_v2(gov.bytes, policy, original=module_bytes, witness=gov.witness)
assert_true(ver2.ok)

let bound2 = @liwenfuel.bound_v2(module_bytes, "run", [{ param_idx: 0, min: 0L, max: 1024L }])
let admit = @liwenfuel.admit_v2(bound2, module_bytes, [1024L], {
  fuel: 50000L,
  depth: 64,
  mem_pages: 16L,
})
```

## CLI Quickstart

```sh
moon build --target native cmd/liwenfuel
BIN=_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe

# Govern + optimize + self-verify
$BIN govern examples/add.wasm -o /tmp/add.gov.wasm --stack-depth 64 --mem-pages 16 --nan --opt-slack 16

# Independent verification (cert-v1 or cert-v2)
$BIN verify /tmp/add.gov.wasm --original examples/add.wasm

# Static WCET & 0-instruction admission (exit 20 when rejected)
$BIN bound examples/agent_sandbox_demo/plugins/text_transform.wasm --v2 --export run --param 0:0:64 --report /tmp/bound.json
$BIN admit --bound /tmp/bound.json --original examples/agent_sandbox_demo/plugins/text_transform.wasm --arg 64 --fuel 1000 --depth 64 --mem-pages 16

# Interactive static HTML Studio v2 (zero-upload Web Worker live verifier)
node studio/tools/serve.mjs --port 4173
```

## Key Packages

| Package | Role |
| --- | --- |
| `src/liwenfuel` | 4-backend pure-`Bytes` facade (`LFS-1` & `LFS-2`) |
| `src/policy` | Capability gate, IEEE-754 NaN sanitizer, 64-bit Mem/Table quotas, tail-call-safe Stack depth |
| `src/cfg` & `src/opt` | $O(N)$ structured region tree, Tarjan SCC, bounded-slack coalescing, leaf stack & NaN lattice elision, `OptWitness` |
| `src/wcet` | Pure integer `PolyExpr`, wrap-free affine loops, interprocedural bounds & `admit-v2` |
| `src/verify` & `src/verify_v2` | Zero-trust V1–V5 verifiers (reverse-order erasure, $O(N)$ witness audit, V5 independent GC linear scan) |
| `src/trace` | `trace-v1` zero-memory SplitMix64 digest & edge bitmap LCOV coverage |
| `src/gcprofile` & `src/component` | `gc-restricted-2` V5/Exact Coalescing & C3/C4 cross-component budget receipts |
| `src/web_abi` | Browser JS ESM core powering `studio/` |

## License

Apache-2.0 — see [LICENSE](LICENSE).
