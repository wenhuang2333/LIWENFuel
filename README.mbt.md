# zhanshishan/liwenfuel

Engine-agnostic, independently verifiable WebAssembly execution governance, witness-checked metering optimization, and static worst-case fuel/resource bound platform in pure MoonBit (`LFS-1` & `LFS-2`).

- **Zero added host imports**: Metering, quota, stack, NaN determinism, and trace state live in private mutable globals with tail control exports (`__lf_*`).
- **TCB isolation**: `src/verify` and `src/verify_v2` depend only on `src/wasm`, `src/cost`, `src/cert` (and `src/verify` for `verify_v2`), never on planners, optimizers, or rewriters (`script/check-deps.sh`).
- **Four-backend determinism**: Pure MoonBit core packages target `wasm`, `wasm-gc`, `js`, and `native`.
- **Live Studio v2**: [https://wenhuang2333.github.io/LIWENFuel/](https://wenhuang2333.github.io/LIWENFuel/) (zero-upload Web Worker workbench).

## Installation

```sh
# CLI binary (0.5.1 published on GitHub Release and Mooncakes)
moon install zhanshishan/liwenfuel/cmd/liwenfuel@0.5.1

# Library dependency
moon add zhanshishan/liwenfuel@0.5.1
```

CI toolchain lock (`script/toolchain.lock`): `moon 0.1.20261218` / `moonc v1.0.0-rc3+59b6157b9`.

## Library API (`zhanshishan/liwenfuel/src/liwenfuel`)

```moonbit
test "lfs1 and lfs2 facade quickstart" {
  // Minimal 39-byte core Wasm module (examples/add.wasm): run() -> i32 = 1 + 2
  let wasm : Bytes = b"\x00\x61\x73\x6d\x01\x00\x00\x00\x01\x05\x01\x60\x00\x01\x7f\x03\x02\x01\x00\x07\x07\x01\x03\x72\x75\x6e\x00\x00\x0a\x09\x01\x07\x00\x41\x01\x41\x02\x6a\x0b"

  // LFS-1
  let metered = @liwenfuel.instrument_default(wasm)
  let v1 = @liwenfuel.verify(metered.bytes, original=wasm)
  assert_true(v1.ok)

  // LFS-2
  let policy = @liwenfuel.default_policy()
  let gov = @liwenfuel.govern(wasm, policy)
  let v2 = @liwenfuel.verify_v2(
    gov.bytes,
    policy,
    original=wasm,
    witness=gov.witness,
  )
  assert_true(v2.ok)

  let b2 = @liwenfuel.bound_v2(wasm, "run", [])
  assert_eq(b2.status, "bounded")
  let admit = @liwenfuel.admit_v2(b2, wasm, [], {
    fuel: 1000L,
    depth: 64,
    mem_pages: 16L,
  })
  assert_eq(admit.decision, "admit")
}
```

## CLI Quickstart

```sh
moon build --target native cmd/liwenfuel
BIN=_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe

$BIN govern examples/add.wasm -o /tmp/add.gov.wasm --witness /tmp/add.wit.json
$BIN verify --v2 /tmp/add.gov.wasm --original examples/add.wasm --witness /tmp/add.wit.json
$BIN run /tmp/add.gov.wasm --original examples/add.wasm --witness /tmp/add.wit.json --invoke run --engine v8 --fuel 1000 --depth 64 --mem-pages 16 --json
# Note: on `run`, `--mem-pages` is the runtime quota cap; pass `--policy <file.json>` for custom govern policies.
$BIN bound --v2 examples/agent_sandbox_demo/plugins/text_transform.wasm --export process --param 0:0:64 --report /tmp/bound.json
$BIN admit --bound /tmp/bound.json --original examples/agent_sandbox_demo/plugins/text_transform.wasm --arg 64 --fuel 1000 --depth 64 --mem-pages 16
$BIN verify --help
node studio/tools/serve.mjs --port 4173
```

## Notes & License

- `cert_v2.tool = "liwenfuel/1.0.0"` is a frozen wire constant shared with `studio/vendor/liwenfuel-web.js` and published `0.5.1` certificates (`cert-v1` emits `liwenfuel@0.5.1`).
- `gc-cost-v2` currently reports `receipt_ready: false`.
- Licensed under [Apache-2.0](LICENSE).
