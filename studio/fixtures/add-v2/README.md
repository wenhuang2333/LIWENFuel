# add-v2 fixture

`examples/add.wasm` collected with LIWENFuel CLI `0.2.0`, the current release line. It is used only to keep Studio's contracts exercised against the `schema_version: report-v1` reports. The original `fixtures/add` bundle remains the 0.1.0 fixture so both supported shapes stay tested.

Generated with:

```sh
node tools/collect.mjs \
  --cli <cli> \
  --wasm <wasm> \
  --out fixtures/add-v2
```

The command arrays in `analysis.json` and `manifest.json` replace local machine paths with `<cli>`, `<wasm>`, and `<bundle>`; the reports and module bytes are the evidence.
