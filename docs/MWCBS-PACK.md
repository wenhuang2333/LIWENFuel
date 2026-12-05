# MWCBS portable corpus

The archive contains the original Wasm modules, pinned source inputs, invocation vectors, license files and a Python runner. `manifest.json` records the source and artifact digests, the expected outcomes and the tools used to build the modules.

## Verify the ZIP

Keep the original ZIP for verification and replay. Use the trusted project copy of the runner and the separately distributed archive checksum when available.

```sh
python runner/corpus_pack.py verify mwcbs.zip --sha256 EXPECTED_SHA256
```

Verification checks the files in both directions against the scoped inventory, the case expectations pinned in the runner, and each source and module digest.

## Replay the matrix

Extract the two files in `runner/` to a trusted directory and run them with Python, a local LIWENFuel CLI, wasm-tools, Node.js and wasm5. The runner reads the original modules from the verified ZIP and instruments them again with the selected CLI.

```sh
python runner/corpus_pack.py replay mwcbs.zip --cli ./liwenfuel \
  --wasm-tools wasm-tools --node node --wasm5 ./wasm5 \
  --out replay.json --markdown replay.md
```

The report records the archive, manifest and corpus SHA-256 alongside the replay toolchain, rule identity and runtime observations.

## Rebuild the original modules

```sh
python runner/corpus_pack.py verify mwcbs.zip --rebuild \
  --moon moon --wat2wasm wat2wasm --wasm-tools wasm-tools
```

Use the tool versions in `manifest.json` to reproduce the compiled artifacts. Rebuild reads the exact packaged source inputs in a temporary directory and compares every rebuilt original byte for byte.

The wasm5 0.1.1 inputs carry `licenses/wasm5/LICENSE` and `licenses/wasm5/NOTICE`, including the attribution for the WebAssembly specification tests. The LIWENFuel runner and MoonBit example carry `licenses/liwenfuel/LICENSE`.
