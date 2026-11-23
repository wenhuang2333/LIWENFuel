// 在单个 V8 进程内重复调用，隔离掉进程启动开销，测插桩相对开销。
// 用法：node v8_bench.mjs <module.wasm> <invoke> <n-calls> [arg]
import fs from "node:fs";
const [, , wasmPath, invoke, nStr, arg] = process.argv;
const n = Number(nStr || "100000");
const bytes = fs.readFileSync(wasmPath);
const mod = await WebAssembly.compile(bytes);
const inst = await WebAssembly.instantiate(mod, {});
const fn = inst.exports[invoke];
if (typeof fn !== "function") {
  console.log(JSON.stringify({ ok: false, error: "export not found" }));
  process.exit(0);
}
const budget = BigInt(process.env.LF_BUDGET || "100000000");
const hasSet = typeof inst.exports.__lf_fuel_set === "function";
const args = arg === undefined ? [] : [Number(arg)];
// 预热
for (let i = 0; i < 1000; i++) { if (hasSet) inst.exports.__lf_fuel_set(budget); fn(...args); }
const t0 = process.hrtime.bigint();
for (let i = 0; i < n; i++) {
  // 每轮重设预算，使“预算足够”恒定，只测计量指令本身的开销
  if (hasSet) inst.exports.__lf_fuel_set(budget);
  fn(...args);
}
const t1 = process.hrtime.bigint();
console.log(JSON.stringify({ ok: true, calls: n, ms: Number(t1 - t0) / 1e6 }));
