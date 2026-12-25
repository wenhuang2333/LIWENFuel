// Promise-based client for the bundled LIWENFuel Web core (`vendor/liwenfuel-web.js`).
//
// In a browser the core runs inside a module Web Worker, so governance,
// verification, bound analysis and tamper simulation never block the UI and
// never leave the tab. In Node (unit tests, headless checks) `Worker` is not
// available, so the same API imports the ESM core directly. Both transports
// return the core's JSON plus the measured `elapsedMs`.

const WORKER_URL = new URL("./worker/verifier-worker.js", import.meta.url);
const CORE_URL = new URL("../vendor/liwenfuel-web.js", import.meta.url);

import { parseJson } from "./json.js";

export const TAMPER_ATTACKS = [
  { id: "delete_charge", code: "VF-202", labelKey: "live.attack.delete_charge", detailKey: "live.attack.delete_charge.detail" },
  { id: "forge_witness", code: "VF-402", labelKey: "live.attack.forge_witness", detailKey: "live.attack.forge_witness.detail" },
  { id: "inflate_mem_cap", code: "VF-101", labelKey: "live.attack.inflate_mem_cap", detailKey: "live.attack.inflate_mem_cap.detail" },
  { id: "delete_nan_canon", code: "VF-701", labelKey: "live.attack.delete_nan_canon", detailKey: "live.attack.delete_nan_canon.detail" },
  { id: "delete_stack_epilogue", code: "VF-504", labelKey: "live.attack.delete_stack_epilogue", detailKey: "live.attack.delete_stack_epilogue.detail" },
  { id: "tamper_guest_instr", code: "VF-301", labelKey: "live.attack.tamper_guest_instr", detailKey: "live.attack.tamper_guest_instr.detail" },
];

const DIRECT_OPS = {
  demo_samples: (core) => core.web_demo_samples(),
  govern: (core, [wasm, policy]) => core.web_govern(wasm, policy),
  verify_v2: (core, [metered, original, policy, witness]) => core.web_verify_v2(metered, original, policy, witness),
  bound_v2: (core, [wasm, exportName, params]) => core.web_bound_v2(wasm, exportName, params),
  tamper_mutate: (core, [metered, witness, attack]) => core.web_tamper_mutate(metered, witness, attack),
};

function now() {
  return globalThis.performance?.now?.() ?? Date.now();
}

function paramsJson(params) {
  if (params === undefined || params === null) return "[]";
  return typeof params === "string" ? params : JSON.stringify(params);
}

export function bytesToBase64(bytes) {
  const view = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  if (typeof Buffer !== "undefined") return Buffer.from(view).toString("base64");
  let binary = "";
  const chunk = 0x8000;
  for (let i = 0; i < view.length; i += chunk) {
    binary += String.fromCharCode(...view.subarray(i, i + chunk));
  }
  return btoa(binary);
}

export function base64ToBytes(text) {
  if (typeof Buffer !== "undefined") return new Uint8Array(Buffer.from(String(text ?? ""), "base64"));
  const binary = atob(String(text ?? ""));
  const out = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) out[i] = binary.charCodeAt(i);
  return out;
}

export class WebCoreClient {
  constructor({ worker = undefined } = {}) {
    this.mode = "pending";
    this.worker = null;
    this.core = null;
    this.nextId = 1;
    this.pending = new Map();
    this.forceDirect = worker === false || typeof window === "undefined" || typeof document === "undefined";
  }

  get transport() {
    return this.mode;
  }

  async ensure() {
    if (this.mode !== "pending") return this.mode;
    if (this.forceDirect || typeof Worker === "undefined") {
      this.mode = "direct";
      return this.mode;
    }
    try {
      const worker = new Worker(WORKER_URL, { type: "module" });
      worker.addEventListener("message", (event) => {
        const { id, ok, result, error, app_error: appError, elapsed_ms: elapsedMs } = event.data ?? {};
        const slot = this.pending.get(id);
        if (!slot) return;
        this.pending.delete(id);
        if (ok) slot.resolve({ text: result, elapsedMs: Number(elapsedMs) || 0 });
        else {
          const err = new Error(String(error ?? "web core worker failed"));
          if (appError) err.isWorkerAppError = true;
          slot.reject(err);
        }
      });
      worker.addEventListener("error", (event) => {
        const message = event?.message ?? "web core worker crashed";
        for (const slot of this.pending.values()) slot.reject(new Error(message));
        this.pending.clear();
        this.worker = null;
        this.mode = "direct";
        this.forceDirect = true;
      });
      this.worker = worker;
      this.mode = "worker";
    } catch {
      this.mode = "direct";
    }
    return this.mode;
  }

  async directCore() {
    this.core ??= await import(CORE_URL.href);
    return this.core;
  }

  async call(op, args) {
    await this.ensure();
    if (this.mode === "worker" && this.worker) {
      try {
        return await this.requestWorker(op, args);
      } catch (error) {
        // Re-throw application-level errors without destroying the worker or
        // re-running failing untrusted inputs on the main UI thread.
        if (error?.isWorkerAppError) throw error;
        // A broken worker transport degrades to the direct import.
        this.forceDirect = true;
        this.mode = "direct";
        try {
          this.worker?.terminate();
        } catch {
          /* already gone */
        }
        this.worker = null;
        for (const slot of this.pending.values()) slot.reject(error);
        this.pending.clear();
      }
    }
    if (typeof op !== "string" || !Object.hasOwn(DIRECT_OPS, op)) {
      throw new Error(`unknown web core op: ${String(op)}`);
    }
    const core = await this.directCore();
    const started = now();
    const text = DIRECT_OPS[op](core, args);
    return { text, elapsedMs: now() - started };
  }

  requestWorker(op, args) {
    const id = this.nextId++;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject });
      this.worker.postMessage({ id, op, args });
    });
  }

  parse(response) {
    if (typeof response.text !== "string") throw new Error("web core returned no JSON");
    const value = parseJson(response.text);
    if (value && typeof value === "object") value.elapsedMs = response.elapsedMs;
    return value;
  }

  async getDemoSamples() {
    return this.parse(await this.call("demo_samples", []));
  }

  async govern(wasmBase64, policyJson) {
    return this.parse(await this.call("govern", [String(wasmBase64), String(policyJson ?? "")]));
  }

  async verifyV2(meteredBase64, origBase64, policyJson, witnessJson) {
    return this.parse(
      await this.call("verify_v2", [
        String(meteredBase64),
        String(origBase64 ?? ""),
        String(policyJson ?? ""),
        String(witnessJson ?? ""),
      ]),
    );
  }

  async boundV2(wasmBase64, exportName, params) {
    return this.parse(
      await this.call("bound_v2", [String(wasmBase64), String(exportName ?? ""), paramsJson(params)]),
    );
  }

  async tamperMutate(meteredBase64, witnessJson, attackId) {
    return this.parse(
      await this.call("tamper_mutate", [String(meteredBase64), String(witnessJson ?? ""), String(attackId)]),
    );
  }

  dispose() {
    for (const slot of this.pending.values()) slot.reject(new Error("web core client disposed"));
    this.pending.clear();
    try {
      this.worker?.terminate();
    } catch {
      /* already gone */
    }
    this.worker = null;
    this.mode = "pending";
  }
}

export function createWebCoreClient(options) {
  return new WebCoreClient(options);
}
