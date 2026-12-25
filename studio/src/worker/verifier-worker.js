// Module Web Worker hosting the bundled LIWENFuel Web core.
//
// Every operation is local: the core receives Base64/JSON strings and returns
// JSON. `performance.now()` brackets the core call so the Studio can show the
// exact in-browser latency (B-6 target: govern + verify < 80 ms).

import * as core from "../../vendor/liwenfuel-web.js";

const OPS = {
  demo_samples: (args) => core.web_demo_samples(),
  govern: ([wasm, policy]) => core.web_govern(wasm, policy),
  verify_v2: ([metered, original, policy, witness]) => core.web_verify_v2(metered, original, policy, witness),
  bound_v2: ([wasm, exportName, params]) => core.web_bound_v2(wasm, exportName, params),
  tamper_mutate: ([metered, witness, attack]) => core.web_tamper_mutate(metered, witness, attack),
};

function clock() {
  return globalThis.performance?.now?.() ?? Date.now();
}

self.addEventListener("message", (event) => {
  const { id, op, args } = event.data ?? {};
  if (typeof op !== "string" || !Object.hasOwn(OPS, op)) {
    self.postMessage({ id, ok: false, app_error: true, error: `unknown web core op: ${String(op)}`, elapsed_ms: 0 });
    return;
  }
  const run = OPS[op];
  const started = clock();
  try {
    const result = run(Array.isArray(args) ? args : []);
    self.postMessage({ id, ok: true, result, elapsed_ms: clock() - started });
  } catch (error) {
    self.postMessage({
      id,
      ok: false,
      app_error: true,
      error: String(error?.stack ?? error?.message ?? error),
      elapsed_ms: clock() - started,
    });
  }
});
