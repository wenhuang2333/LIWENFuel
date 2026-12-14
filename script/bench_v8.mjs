// In-process V8 timing harness for the B-1..B-3 runtime benchmarks.
//
// Usage:
//   node script/bench_v8.mjs <module.wasm> <export> <args-json> \
//        [--iters N] [--samples N] [--warmup N]
//
// Prints JSON: per-sample milliseconds, p50/p95, the final return value and
// whether a metered module's fuel ledger was available for resetting between
// samples. Timing covers only the exported call(s), not instantiation.
import { readFileSync } from "node:fs";

const [modulePath, exportName, argsJson = "[]"] = process.argv.slice(2);
if (!modulePath || !exportName) {
  console.error("usage: node script/bench_v8.mjs <module.wasm> <export> <args-json> [--iters N] [--samples N] [--warmup N]");
  process.exit(2);
}
const opts = { iters: 1, samples: 9, warmup: 1 };
for (let i = 3; i < process.argv.length; i += 1) {
  const key = process.argv[i];
  const value = Number(process.argv[i + 1]);
  if (key === "--iters") opts.iters = value;
  else if (key === "--samples") opts.samples = value;
  else if (key === "--warmup") opts.warmup = value;
  else continue;
  i += 1;
}
const args = JSON.parse(argsJson);
const bytes = readFileSync(modulePath);
const { instance } = await WebAssembly.instantiate(bytes, {});
const fn = instance.exports[exportName];
if (typeof fn !== "function") {
  console.error("export not found: " + exportName);
  process.exit(2);
}
const fuelGet = instance.exports.__lf_fuel_get;
const fuelSet = instance.exports.__lf_fuel_set;
const initialFuel = typeof fuelGet === "function" ? fuelGet() : null;
const resetFuel = () => {
  if (initialFuel !== null && typeof fuelSet === "function") fuelSet(initialFuel);
};

let result;
const call = () => {
  result = fn(...args);
};
const timed = [];
try {
  for (let w = 0; w < opts.warmup; w += 1) {
    resetFuel();
    call();
  }
  for (let s = 0; s < opts.samples; s += 1) {
    resetFuel();
    const t0 = performance.now();
    for (let i = 0; i < opts.iters; i += 1) call();
    timed.push(performance.now() - t0);
  }
} catch (error) {
  console.log(JSON.stringify({ ok: false, error: String(error) }));
  process.exit(1);
}
const sorted = [...timed].sort((a, b) => a - b);
const at = (q) => sorted[Math.min(sorted.length - 1, Math.floor(q * sorted.length))];
console.log(JSON.stringify({
  ok: true,
  module: modulePath,
  export: exportName,
  iters: opts.iters,
  samples: timed,
  p50: at(0.5),
  p95: at(0.95),
  result: typeof result === "bigint" ? result.toString() : result,
  fuelLedger: initialFuel !== null,
}));
