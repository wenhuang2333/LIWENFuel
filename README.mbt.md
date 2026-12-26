# zhanshishan/liwenfuel

Engine-agnostic, independently verifiable WebAssembly execution governance, witness-checked metering optimization, and static worst-case fuel/resource bound platform in pure MoonBit (`LFS-1` & `LFS-2`).

- **Zero added host imports**: Metering, quota, stack, NaN determinism, and trace state live in private mutable globals with tail control exports (`__lf_*`).
- **TCB isolation**: `src/verify` and `src/verify_v2` depend only on `src/wasm`, `src/cost`, `src/cert` (and `src/verify` for `verify_v2`), never on planners, optimizers, or rewriters.
- **Four-backend determinism**: Pure MoonBit core packages target `wasm`, `wasm-gc`, `js`, and `native` deterministically.

## Installation

```sh
# GitHub Release v0.5.1 is published (Sigstore verified); Mooncakes registry
# still serves 0.5.0 until `moon publish` is run.
moon install zhanshishan/liwenfuel/cmd/liwenfuel@0.5.0

# Add library dependency
moon add zhanshishan/liwenfuel@0.5.0
```

Requires CI-locked toolchain in `script/toolchain.lock` (`moonc v1.0.0-rc3+59b6157b9`).

## Library API (`zhanshishan/liwenfuel/src/liwenfuel`)

```moonbit
// LFS-1
let report = @liwenfuel.bound(module_bytes)
let metered = @liwenfuel.instrument_default(module_bytes)
let check = @liwenfuel.verify(metered.bytes, original=module_bytes)

// LFS-2
let policy = @cost.PolicyIdentity::default_lfs2()
let gov = @liwenfuel.govern(module_bytes, policy)
let ver2 = @liwenfuel.verify_v2(gov.bytes, policy, original=module_bytes, witness=gov.witness)
assert_true(ver2.ok)

let bound2 = @liwenfuel.bound_v2(module_bytes, "process", [{ param_idx: 0, min: 0L, max: 1024L }])
let admit = @liwenfuel.admit_v2(bound2, module_bytes, [64L], {
  fuel: 50000L,
  depth: 64,
  mem_pages: 16L,
})
```

## CLI Quickstart

```sh
moon build --target native cmd/liwenfuel
BIN=_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe

$BIN govern examples/add.wasm -o /tmp/add.gov.wasm --mem-pages 16 --opt-slack 16 --witness /tmp/add.wit.json
$BIN verify --v2 /tmp/add.gov.wasm --original examples/add.wasm --witness /tmp/add.wit.json
$BIN bound --v2 examples/agent_sandbox_demo/plugins/text_transform.wasm --export process --param 0:0:64 --report /tmp/bound.json
$BIN admit --bound /tmp/bound.json --original examples/agent_sandbox_demo/plugins/text_transform.wasm --arg 64 --fuel 1000 --depth 64 --mem-pages 16
node studio/tools/serve.mjs --port 4173
```

## License

Apache-2.0 — see [LICENSE](LICENSE) and [docs/SOURCES.md](docs/SOURCES.md).
