# add-v2 fixture

`examples/add.wasm` collected with LIWENFuel CLI `0.2.0`, the current release line. It is used only to keep Studio's contracts exercised against the `schema_version: report-v1` reports. The original `fixtures/add` bundle remains the 0.1.0 fixture so both supported shapes stay tested.

Generated with:

```sh
node tools/collect.mjs \
  --cli ../code/.claude/worktrees/fix-d01-d13/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --wasm ../code/.claude/worktrees/fix-d01-d13/examples/add.wasm \
  --out fixtures/add-v2
```

The command array in `manifest.json` records the absolute paths used by the collector; the reports and module bytes are the evidence.
