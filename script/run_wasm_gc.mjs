// Run a MoonBit wasm-gc executable on Node's V8.
//
// A wasm-gc executable built by moonc imports `spectest.print_char` and exports
// `_start`; its stdout is the character stream passed to that import. Node's
// WebAssembly engine implements the GC proposal, so this is a genuine
// wasm-gc execution path (unlike wasm5 0.1.1, which rejects the type section).
import { readFileSync } from "node:fs";

if (process.argv.length < 3) {
  console.error("usage: node script/run_wasm_gc.mjs <module.wasm>");
  process.exit(2);
}
const bytes = readFileSync(process.argv[2]);
const chars = [];
const imports = {
  spectest: {
    print_char: (code) => chars.push(code & 0xff),
  },
};
const { instance } = await WebAssembly.instantiate(bytes, imports);
if (typeof instance.exports._start !== "function") {
  console.error("module does not export _start");
  process.exit(2);
}
instance.exports._start();
process.stdout.write(Buffer.from(chars).toString("utf8"));
