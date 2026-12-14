# add-v3 fixture

`examples/add.wasm` collected with LIWENFuel CLI `0.3.0`. It keeps the
Studio's `report-v1` contracts exercised against the current release line;
the `add` and `add-v2` bundles remain the 0.1.0 / 0.2.0 fixtures.

Generated with:

```sh
node tools/collect.mjs \
  --cli <liwenfuel> \
  --wasm <add.wasm> \
  --out fixtures/add-v3
```

The recorded command arrays replace the local CLI, input and bundle paths
with `<cli>`, `<wasm>` and `<bundle>`; the module bytes and report digests
are the evidence.
