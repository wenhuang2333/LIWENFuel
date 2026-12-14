// B-6: time the bundled Studio core's web_govern + web_verify_v2 in Node.
//
// Usage: node script/bench_web_core.mjs <module.wasm> <policy.json> [samples]
//
// The core is imported directly (the same ESM bundle the browser worker
// loads). Only the core calls are timed; JSON parse/stringify and base64
// encoding happen exactly as the Studio client does them, outside the timer.
import { readFileSync } from "node:fs";

const [wasmPath, policyPath, samplesArg = "9"] = process.argv.slice(2);
if (!wasmPath || !policyPath) {
  console.error("usage: node script/bench_web_core.mjs <module.wasm> <policy.json> [samples]");
  process.exit(2);
}
const core = await import(new URL("../../desktopCode/vendor/liwenfuel-web.js", import.meta.url));
const wasmB64 = readFileSync(wasmPath).toString("base64");
const policy = readFileSync(policyPath, "utf8");
const samples = Number(samplesArg);

const governTimes = [];
const verifyTimes = [];
let last = null;
try {
  for (let s = 0; s < samples + 1; s += 1) {
    const g0 = performance.now();
    const govern = JSON.parse(core.web_govern(wasmB64, policy));
    const g1 = performance.now();
    if (govern.ok !== true) throw new Error("web_govern failed: " + JSON.stringify(govern).slice(0, 300));
    const v = JSON.parse(
      core.web_verify_v2(govern.governed_base64, wasmB64, policy, govern.opt_witness),
    );
    const v1 = performance.now();
    if (v.ok !== true || (v.violations && v.violations.length > 0)) {
      throw new Error("web_verify_v2 failed: " + JSON.stringify(v).slice(0, 300));
    }
    last = { govern, verify: v };
    if (s > 0) {
      governTimes.push(g1 - g0);
      verifyTimes.push(v1 - g1);
    }
  }
} catch (error) {
  console.log(JSON.stringify({ ok: false, error: String(error) }));
  process.exit(1);
}
const pct = (values, q) => {
  const sorted = [...values].sort((a, b) => a - b);
  return sorted[Math.min(sorted.length - 1, Math.floor(q * sorted.length))];
};
console.log(JSON.stringify({
  ok: true,
  samples,
  govern: { p50: pct(governTimes, 0.5), p95: pct(governTimes, 0.95), raw: governTimes },
  verify: { p50: pct(verifyTimes, 0.5), p95: pct(verifyTimes, 0.95), raw: verifyTimes },
  totalP50: pct(governTimes, 0.5) + pct(verifyTimes, 0.5),
  stats: last.govern.stats ?? null,
}));
