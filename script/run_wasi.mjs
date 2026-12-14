// Run a MoonBit wasm (WASI) executable on Node's V8 with a minimal fd_write
// shim. Only `fd_write` is imported by these executables; nothing else is
// provided, so a module that needs more fails loudly instead of being emulated.
import { readFileSync } from "node:fs";

if (process.argv.length < 3) {
  console.error("usage: node script/run_wasi.mjs <module.wasm>");
  process.exit(2);
}
const bytes = readFileSync(process.argv[2]);
const chunks = [];
let instance = null;
const imports = {
  wasi_snapshot_preview1: {
    fd_write(fd, iovs, iovsLen, nwritten) {
      const memory = instance.exports.memory;
      const view = new DataView(memory.buffer);
      let total = 0;
      for (let i = 0; i < iovsLen; i += 1) {
        const ptr = view.getUint32(iovs + i * 8, true);
        const len = view.getUint32(iovs + i * 8 + 4, true);
        chunks.push(Buffer.from(new Uint8Array(memory.buffer, ptr, len)));
        total += len;
      }
      if (nwritten) view.setUint32(nwritten, total, true);
      return 0;
    },
    proc_exit(code) {
      throw new Error("proc_exit " + code);
    },
  },
};
({ instance } = await WebAssembly.instantiate(bytes, imports));
if (typeof instance.exports._start !== "function") {
  console.error("module does not export _start");
  process.exit(2);
}
instance.exports._start();
process.stdout.write(Buffer.concat(chunks).toString("utf8"));
