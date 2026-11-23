// 第二运行时（V8/Node）执行器——供跨运行时差分与 in-process 预算分类使用。
//
// 为什么需要它：进程级 wasm5 适配器每次新起实例，trap 后读到的 `__lf_status`
// 属于新实例，无法区分 `fuel_exhausted` 与 `guest_trap`（路线图 R-02）。V8 能在
// **同一实例**上 trap 后读状态，因此可以产出真实的四态分类，并作为第二引擎参与
// 差分执行（路线图 T3）。
//
// 用法：node v8_exec.mjs <module.wasm> <invoke> [arg...]
// 环境变量：LF_BUDGET（默认 100000000）——调用前 __lf_fuel_set 的预算。
// 输出：一行 JSON，字段见下方 out。
import fs from "node:fs";

const [, , wasmPath, invoke, ...argStrs] = process.argv;
const budget = BigInt(process.env.LF_BUDGET || "100000000");
const out = { engine: "v8", ok: false };

let inst;
try {
  const bytes = fs.readFileSync(wasmPath);
  const mod = await WebAssembly.compile(bytes);
  inst = await WebAssembly.instantiate(mod, {});
} catch (e) {
  out.stage = "instantiate";
  out.error = String(e);
  console.log(JSON.stringify(out));
  process.exit(0);
}
out.ok = true;
out.exported = Object.keys(inst.exports);

if (typeof inst.exports.__lf_fuel_set === "function") {
  try { inst.exports.__lf_fuel_set(budget); } catch (e) {}
}

let trapped = false;
let result = null;
try {
  const fn = inst.exports[invoke];
  if (typeof fn !== "function") {
    out.ok = false;
    out.error = "export not found: " + invoke;
    console.log(JSON.stringify(out));
    process.exit(0);
  }
  result = fn(...argStrs.map((a) => Number(a)));
} catch (e) {
  trapped = true;
  out.error = String(e);
}

// trap 后在同一实例上读状态与剩余燃料——进程级适配器做不到这一点。
let status = null;
let fuel = null;
try { if (typeof inst.exports.__lf_status === "function") status = inst.exports.__lf_status(); } catch (e) {}
try { if (typeof inst.exports.__lf_fuel_get === "function") fuel = String(inst.exports.__lf_fuel_get()); } catch (e) {}

out.trapped = trapped;
out.result = result;
out.status = status;
out.fuel = fuel;
out.class =
  !trapped ? "completed" :
  status === 1 ? "fuel_exhausted" :
  status === 0 ? "guest_trap" : "unclassified_trap";
console.log(JSON.stringify(out));
