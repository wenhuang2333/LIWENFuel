// LIWENFuel Studio application shell.
//
// All work happens in this browser tab: files are read with the File API,
// decoded locally and never sent anywhere. Reports are the only source of
// Fuel and verification claims; the app never recomputes either.

import { decodeModule } from "./wasm.js";
import { classifyReport } from "./reports.js";
import { parseJson } from "./json.js";
import { esc } from "./format.js";
import { getLang, langTag, setLang, t } from "./i18n.js";
import { ROUTES, ROUTE_KEYS, renderView } from "./views/index.js";
import { reportKindShort, reportKindText } from "./views/shared.js";
import { WebCoreClient, TAMPER_ATTACKS, base64ToBytes, bytesToBase64 } from "./web-core-client.js";
import { buildLivePolicy, optionsFromPolicy, DEFAULT_LIVE_OPTIONS } from "./views/live_verifier.js";
import { generateShowcaseFiles, SHOWCASE_DEFAULT_ID, SHOWCASE_SAMPLE_IDS } from "./showcase.js";

const THEME_KEY = "liwenfuel-studio-theme";
const LANG_KEY = "liwenfuel-studio-lang";
const SAMPLE_BASE = "./fixtures/add/";
const SAMPLE_MANIFEST = "manifest.json";

const state = {
  artifacts: [],
  activeId: null,
  view: "overview",
  selectedFunction: 0,
  selectedExport: null,
  instructionQuery: "",
  costQuery: "",
  compareLeft: null,
  compareRight: null,
  importGeneration: 0,
  status: null,
  statusError: false,
  lang: "zh",
  live: null,
  liveInput: null,
  liveOptions: { ...DEFAULT_LIVE_OPTIONS },
  liveBusy: false,
  liveError: "",
  liveTransport: "pending",
  demoSamples: null,
  demoLoading: false,
  cfgToggles: { worst: true, coalesced: true, trace: true },
  liveBoundExport: null,
  liveBoundMin: 0,
  liveBoundMax: 1024,
  liveAdmitBudget: 15000,
  liveCertTab: "cert",
  liveSweep: null,
  policyCapFilter: "all",
  optSort: "savings",
  optOnlyChanged: false,
  selectedRegion: null,
  cfgFilter: "all",
  cfgCollapsed: false,
  instrClassFilter: "all",
  costSort: "uses",
  boundSimParam: 256,
  showcaseId: SHOWCASE_DEFAULT_ID,
  selectedInstrIndex: null,
  compareDiffOnly: false,
  cmdkOpen: false,
  cmdkQuery: "",
  cmdkActive: 0,
  pendingViewAnim: false,
};

const ui = {
  nav: document.querySelector("#nav"),
  artifacts: document.querySelector("#artifact-list"),
  artifactCount: document.querySelector("#artifact-count"),
  view: document.querySelector("#view"),
  statusText: document.querySelector("#status-text"),
  statusRule: document.querySelector("#status-rule"),
  fileInput: document.querySelector("#file-input"),
  overlay: document.querySelector("#drop-overlay"),
  themeToggle: document.querySelector("#theme-toggle"),
  sampleSelect: document.querySelector("#sample-select"),
  cmdkBackdrop: document.querySelector("#cmdk-backdrop"),
  cmdkInput: document.querySelector("#cmdk-input"),
  cmdkResults: document.querySelector("#cmdk-results"),
  toastHost: document.querySelector("#toast-host"),
};

// ---------------------------------------------------------------- utilities

function randomId() {
  return globalThis.crypto?.randomUUID?.() ?? `a-${Date.now()}-${Math.random().toString(16).slice(2)}`;
}

async function sha256Hex(bytes) {
  const buf = await crypto.subtle.digest("SHA-256", bytes);
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// ---------------------------------------------------------------- live core

let webCore = null;

function coreClient() {
  if (!webCore) webCore = new WebCoreClient();
  return webCore;
}

async function ensureDemoSamples() {
  if (state.demoSamples || state.demoLoading) return state.demoSamples;
  state.demoLoading = true;
  render();
  try {
    const client = coreClient();
    state.demoSamples = await client.getDemoSamples();
    state.liveTransport = client.transport;
  } catch (error) {
    state.liveError = error.message;
  } finally {
    state.demoLoading = false;
    render();
  }
  return state.demoSamples;
}

function boundParamsFor(module, exportEntry, min = 0, max = 1024) {
  if (!module || !exportEntry) return [[0, min, max]];
  const fn = module.definedFunctions.find((f) => f.index === exportEntry.index);
  const type = fn ? module.types[fn.typeIndex] : null;
  const params = type?.params ?? [];
  if (params.length === 0) return [];
  return params.map((_, i) => [i, min, max]);
}

const POLICY_PRESETS = {
  balanced: { fuel: 1000000, maxSegmentCost: 8, coalesce: true, slack: 16, maxDepth: 256, elideLeaf: true, maxPages: 64, canonicalNan: true, trace: false },
  exact: { fuel: 1000000, maxSegmentCost: 8, coalesce: true, slack: 0, maxDepth: 256, elideLeaf: true, maxPages: 64, canonicalNan: true, trace: false },
  strict: { fuel: 1000000, maxSegmentCost: 8, coalesce: false, slack: 0, maxDepth: 256, elideLeaf: false, maxPages: 64, canonicalNan: false, trace: false },
  trace: { fuel: 1000000, maxSegmentCost: 8, coalesce: true, slack: 16, maxDepth: 256, elideLeaf: true, maxPages: 64, canonicalNan: true, trace: true },
};

function parseWitness(text) {
  try {
    return parseJson(text);
  } catch {
    return null;
  }
}

async function runGovernRequest({ base64, name, source, policy, sampleId = null }) {
  if (state.liveBusy) return;
  state.liveBusy = true;
  state.liveError = "";
  setStatus("app.status.liveRunning", { name });
  render();
  const client = coreClient();
  const started = performance.now();
  try {
    const policyJson = JSON.stringify(policy);
    const govern = await client.govern(base64, policyJson);
    if (!govern.ok) throw new Error(govern.error ?? "web_govern failed");
    const verify = await client.verifyV2(govern.governed_base64, base64, policyJson, govern.opt_witness);
    if (verify.ok === undefined) throw new Error(verify.error ?? "web_verify_v2 failed");
    let module = null;
    try {
      module = decodeModule(base64ToBytes(base64));
    } catch {
      module = null;
    }
    let bound = null;
    let boundMs = 0;
    const exports = module?.exports?.filter((e) => e.kind === 0) ?? [];
    const exportEntry = exports.find((e) => e.name === state.liveBoundExport) ?? exports[0] ?? null;
    const bMin = Number.isFinite(Number(state.liveBoundMin)) ? Number(state.liveBoundMin) : 0;
    const bMax = Math.max(bMin, Number.isFinite(Number(state.liveBoundMax)) ? Number(state.liveBoundMax) : 1024);
    if (exportEntry) {
      const result = await client.boundV2(base64, exportEntry.name, boundParamsFor(module, exportEntry, bMin, bMax));
      bound = result;
      boundMs = result.elapsedMs;
      state.liveBoundExport = exportEntry.name;
      if ((typeof result.fuel_upper === "bigint" && result.fuel_upper > 0n) ||
          (Number.isFinite(result.fuel_upper) && result.fuel_upper > 0)) {
        state.liveAdmitBudget = result.fuel_upper;
      }
    }
    const governedBytes = base64ToBytes(govern.governed_base64);
    const total = performance.now() - started;
    state.liveSweep = null;
    state.selectedRegion = null;
    state.live = {
      status: "ready",
      source,
      sampleId,
      name,
      originalBase64: base64,
      governedBase64: govern.governed_base64,
      originalBytes: base64ToBytes(base64).length,
      governedBytes: governedBytes.length,
      policy,
      policyJson,
      cert: govern.cert_v2,
      policySummary: govern.policy_summary,
      witness: parseWitness(govern.opt_witness),
      witnessJson: govern.opt_witness,
      stats: govern.stats,
      functions: govern.functions ?? [],
      capability: govern.capability_audit ?? null,
      traceEdges: govern.trace_edges ?? [],
      cfg: govern.cfg_summary ?? null,
      verify,
      verifyInitial: govern.verify_initial,
      bound,
      module,
      sha256: await sha256Hex(base64ToBytes(base64)),
      elapsed: {
        govern: govern.elapsedMs,
        verify: verify.elapsedMs,
        bound: boundMs,
        total,
      },
      tampered: null,
      updatedAt: Date.now(),
    };
    state.liveInput = { base64, name, source, sampleId };
    state.liveTransport = client.transport;
    state.liveOptions = optionsFromPolicy(policy);
    setStatus("app.status.liveReady", { name, ms: total.toFixed(1) });
  } catch (error) {
    state.liveError = error.message;
    setStatus("app.status.liveFailed", { msg: error.message }, true);
  } finally {
    state.liveBusy = false;
    render();
  }
}

async function runLiveSample(id) {
  const samples = await ensureDemoSamples();
  const sample = samples?.find((s) => s.id === id);
  if (!sample) {
    state.liveError = t("live.demoUnavailable");
    render();
    return;
  }
  let samplePolicy = null;
  try {
    samplePolicy = parseJson(sample.policy_json);
  } catch {
    samplePolicy = null;
  }
  const options = samplePolicy ? optionsFromPolicy(samplePolicy) : { ...DEFAULT_LIVE_OPTIONS };
  state.liveOptions = options;
  await runGovernRequest({
    base64: sample.wasm_base64,
    name: `${sample.id}.wasm`,
    source: "demo",
    policy: buildLivePolicy(options),
    sampleId: sample.id,
  });
}

async function handleLiveFile(file) {
  if (!file) return;
  if (!/\.wasm$/i.test(file.name)) {
    state.liveError = t("app.status.onlyTypes");
    render();
    return;
  }
  setStatus("app.status.liveReading", { name: file.name });
  try {
    const bytes = new Uint8Array(await file.arrayBuffer());
    await runGovernRequest({
      base64: bytesToBase64(bytes),
      name: file.name,
      source: "file",
      policy: buildLivePolicy(state.liveOptions),
    });
  } catch (error) {
    state.liveError = error.message;
    setStatus("app.status.liveFailed", { msg: error.message }, true);
    render();
  }
}

async function governCurrentLive() {
  if (state.liveBusy) return;
  if (!state.liveInput) {
    await runLiveSample("sandbox_all");
    return;
  }
  await runGovernRequest({
    ...state.liveInput,
    policy: buildLivePolicy(state.liveOptions),
  });
}

async function runLiveAttack(attackId) {
  const live = state.live;
  if (!live || live.status !== "ready" || state.liveBusy) return;
  const client = coreClient();
  state.liveBusy = true;
  state.liveError = "";
  render();
  try {
    const tampered = await client.tamperMutate(live.governedBase64, live.witnessJson, attackId);
    if (!tampered.ok) throw new Error(tampered.error ?? "web_tamper_mutate failed");
    const verify = await client.verifyV2(
      tampered.tampered_base64,
      live.originalBase64,
      live.policyJson,
      tampered.tampered_witness_json,
    );
    const elapsed = (tampered.elapsedMs ?? 0) + (verify.elapsedMs ?? 0);
    state.live = {
      ...live,
      tampered: {
        attackId,
        description: tampered.description,
        expectedCode: tampered.expected_code,
        tamperedBase64: tampered.tampered_base64,
        tamperedWitnessJson: tampered.tampered_witness_json,
        verify,
        elapsedMs: elapsed,
      },
    };
    state.liveTransport = client.transport;
    const codes = [...new Set((verify.violations ?? []).map((v) => v.code))];
    setStatus("app.status.liveAttack", {
      attack: t(`live.attack.${attackId}`),
      codes: codes.join(", ") || "ok",
      ms: elapsed.toFixed(1),
    });
  } catch (error) {
    state.liveError = error.message;
    setStatus("app.status.liveFailed", { msg: error.message }, true);
  } finally {
    state.liveBusy = false;
    render();
  }
}

async function resetLive() {
  const live = state.live;
  if (!live || live.status !== "ready" || state.liveBusy) return;
  const client = coreClient();
  state.liveBusy = true;
  render();
  try {
    const verify = await client.verifyV2(live.governedBase64, live.originalBase64, live.policyJson, live.witnessJson);
    state.live = {
      ...live,
      verify,
      tampered: null,
      elapsed: { ...live.elapsed, verify: verify.elapsedMs },
    };
    state.liveTransport = client.transport;
    setStatus("app.status.liveReset");
  } catch (error) {
    state.liveError = error.message;
    setStatus("app.status.liveFailed", { msg: error.message }, true);
  } finally {
    state.liveBusy = false;
    render();
  }
}

async function reboundLive() {
  const live = state.live;
  if (!live || live.status !== "ready" || state.liveBusy) return;
  const module = live.module;
  const exports = module?.exports?.filter((e) => e.kind === 0) ?? [];
  const exportEntry = exports.find((e) => e.name === state.liveBoundExport) ?? exports[0] ?? null;
  if (!exportEntry) return;
  const bMin = Number.isFinite(Number(state.liveBoundMin)) ? Number(state.liveBoundMin) : 0;
  const bMax = Math.max(bMin, Number.isFinite(Number(state.liveBoundMax)) ? Number(state.liveBoundMax) : 1024);
  state.liveBusy = true;
  state.liveError = "";
  render();
  try {
    const client = coreClient();
    const bound = await client.boundV2(live.originalBase64, exportEntry.name, boundParamsFor(module, exportEntry, bMin, bMax));
    state.live = {
      ...live,
      bound,
      elapsed: { ...live.elapsed, bound: bound.elapsedMs },
    };
    state.liveBoundExport = exportEntry.name;
    state.liveBoundMin = bMin;
    state.liveBoundMax = bMax;
    if ((typeof bound.fuel_upper === "bigint" && bound.fuel_upper > 0n) ||
        (Number.isFinite(bound.fuel_upper) && bound.fuel_upper > 0)) {
      state.liveAdmitBudget = bound.fuel_upper;
    }
    setStatus("app.status.liveReady", { name: `${live.name} (${exportEntry.name})`, ms: bound.elapsedMs.toFixed(1) });
  } catch (error) {
    state.liveError = error.message;
    setStatus("app.status.liveFailed", { msg: error.message }, true);
  } finally {
    state.liveBusy = false;
    render();
  }
}

async function runLiveAttackSweep() {
  const live = state.live;
  if (!live || live.status !== "ready" || state.liveBusy) return;
  const client = coreClient();
  state.liveBusy = true;
  state.liveError = "";
  render();
  try {
    const results = [];
    for (const attack of TAMPER_ATTACKS) {
      const tampered = await client.tamperMutate(live.governedBase64, live.witnessJson, attack.id);
      if (!tampered.ok) throw new Error(tampered.error ?? `web_tamper_mutate failed for ${attack.id}`);
      const verify = await client.verifyV2(
        tampered.tampered_base64,
        live.originalBase64,
        live.policyJson,
        tampered.tampered_witness_json,
      );
      const codes = [...new Set((verify.violations ?? []).map((v) => v.code))];
      results.push({
        id: attack.id,
        expectedCode: tampered.expected_code ?? attack.code,
        ok: Boolean(verify.ok),
        caught: !verify.ok && codes.includes(tampered.expected_code ?? attack.code),
        codes,
        elapsedMs: (tampered.elapsedMs ?? 0) + (verify.elapsedMs ?? 0),
        erasedSha: verify.erased_sha256 ?? "",
      });
    }
    state.liveSweep = results;
    state.liveTransport = client.transport;
    const totalMs = results.reduce((sum, r) => sum + r.elapsedMs, 0);
    const caughtCount = results.filter((r) => r.caught).length;
    setStatus("app.status.liveAttack", {
      attack: `${caughtCount}/${results.length}`,
      codes: "VF-*",
      ms: totalMs.toFixed(1),
    });
  } catch (error) {
    state.liveError = error.message;
    setStatus("app.status.liveFailed", { msg: error.message }, true);
  } finally {
    state.liveBusy = false;
    render();
  }
}

function downloadLiveBytes(bytes, filename, mime) {
  const blob = new Blob([bytes], { type: mime });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
  setStatus("app.status.exported", { name: filename });
}

async function copyText(text) {
  if (!text) return;
  try {
    if (navigator.clipboard?.writeText) {
      await navigator.clipboard.writeText(text);
    } else {
      const area = document.createElement("textarea");
      area.value = text;
      area.setAttribute("readonly", "");
      area.style.position = "fixed";
      area.style.opacity = "0";
      document.body.appendChild(area);
      area.select();
      document.execCommand("copy");
      area.remove();
    }
    setStatus("app.status.liveCopied");
    showToast(t("toast.copied"), "ok");
  } catch {
    setStatus("app.status.liveCopyFailed", null, true);
    showToast(t("app.status.liveCopyFailed"), "bad");
  }
}

function showToast(text, tone = "ok") {
  if (!ui.toastHost || !text) return;
  const el = document.createElement("div");
  el.className = `toast-pill is-${tone}`;
  el.textContent = text;
  ui.toastHost.appendChild(el);
  while (ui.toastHost.children.length > 3) ui.toastHost.firstElementChild?.remove();
  setTimeout(() => {
    el.remove();
  }, 2200);
}

async function copyJson(targetId) {
  const node = document.getElementById(targetId);
  if (!node) return;
  await copyText(node.textContent ?? "");
}

const LIVE_FIELDS = {
  "live-fuel": ["fuel", "number"],
  "live-segment": ["maxSegmentCost", "number"],
  "live-coalesce": ["coalesce", "boolean"],
  "live-slack": ["slack", "number"],
  "live-depth": ["maxDepth", "number"],
  "live-elide": ["elideLeaf", "boolean"],
  "live-pages": ["maxPages", "number"],
  "live-nan": ["canonicalNan", "boolean"],
  "live-trace": ["trace", "boolean"],
};

let statusTimer = null;

function statusText() {
  if (!state.status?.parts?.length) return "";
  return state.status.parts.map((p) => t(p.key, p.vars)).join(" · ");
}

function setStatusParts(parts, isError = false) {
  state.status = parts.length ? { parts, error: isError } : null;
  state.statusError = isError;
  if (statusTimer) clearTimeout(statusTimer);
  if (state.status && !isError) {
    statusTimer = setTimeout(() => {
      state.status = null;
      state.statusError = false;
      statusTimer = null;
      renderStatus();
    }, 8000);
  }
  renderStatus();
}

function setStatus(key, vars = null, isError = false) {
  setStatusParts(key ? [{ key, vars }] : [], isError);
}

function setView(key, { push = true } = {}) {
  const next = ROUTE_KEYS.has(key) ? key : "overview";
  const changed = state.view !== next;
  state.view = next;
  if (changed) state.pendingViewAnim = true;
  if (push && location.hash !== `#/${next}`) history.replaceState(null, "", `#/${next}`);
  ui.view.scrollTop = 0;
  render();
  if (next === "live" && !state.demoSamples && !state.demoLoading) ensureDemoSamples();
}

function readHash() {
  const raw = location.hash.replace(/^#\/?/, "");
  return ROUTE_KEYS.has(raw) ? raw : "overview";
}

function initialLang() {
  try {
    const stored = localStorage.getItem(LANG_KEY);
    if (stored === "zh" || stored === "en") return stored;
  } catch {
    /* storage disabled */
  }
  return (navigator.language || "").toLowerCase().startsWith("zh") ? "zh" : "en";
}

function isDark() {
  const explicit = document.documentElement.dataset.theme;
  if (explicit === "dark") return true;
  if (explicit === "light") return false;
  return globalThis.matchMedia?.("(prefers-color-scheme: dark)")?.matches ?? false;
}

// ---------------------------------------------------------------- artifacts

async function makeWasm(name, bytes, source) {
  const sha = await sha256Hex(bytes);
  let module = null;
  let decodeError = "";
  try {
    module = decodeModule(bytes);
  } catch (err) {
    decodeError = err.message;
  }
  return {
    id: randomId(),
    type: "wasm",
    name,
    source,
    sha256: sha,
    bytes,
    module,
    decodeError,
    role: null,
    bundle: null,
  };
}

async function makeReport(name, bytes, source) {
  const text = new TextDecoder().decode(bytes);
  const sha = await sha256Hex(bytes);
  return {
    id: randomId(),
    type: "report",
    name,
    source,
    sha256: sha,
    bytes,
    rawText: text,
    report: classifyReport(text, name),
    bundle: null,
  };
}

function dedicatedWasm(a) {
  return a.module?.exports?.some((e) => e.name.startsWith("__lf_")) ?? false;
}

function assignRoles(list) {
  for (const a of list) {
    a.bundle = null;
    a.bundles = [];
    if (a.type === "wasm") a.role = null;
  }
  const manifests = list.filter((a) => a.report?.kind === "manifest" && !a.report.fatal);
  for (const manifest of manifests) {
    const files = manifest.report.json.files ?? [];
    const prefix = manifest.name.slice(0, manifest.name.lastIndexOf("/") + 1);
    const byName = new Map(list.filter((a) => a !== manifest).map((a) => [`${a.name}\0${a.sha256}`, a]));
    for (const f of files) {
      const a = byName.get(`${prefix}${f.file}\0${f.sha256}`);
      if (!a || a.bytes.length !== f.bytes) continue;
      const expectedType = f.kind === "wasm" || f.kind === "wasm-metered" ? "wasm" : "report";
      if (a.type !== expectedType || (a.type === "report" && (a.report.fatal || a.report.kind !== f.kind))) continue;
      a.bundle ??= manifest.id;
      a.bundles.push(manifest.id);
      if (f.kind === "wasm") a.role = "original";
      if (f.kind === "wasm-metered") a.role = "metered";
    }
  }
  const wasms = list.filter((a) => a.type === "wasm" && a.module);
  if (wasms.length === 0) return;
  if (!wasms.some((w) => w.role === "original")) {
    const pick =
      wasms.find((w) => !dedicatedWasm(w) && !/meter/i.test(w.name)) ??
      wasms.find((w) => !dedicatedWasm(w));
    if (pick) pick.role = "original";
  }
  if (!wasms.some((w) => w.role === "metered")) {
    const pick = wasms.find(
      (w) => w.role !== "original" && (dedicatedWasm(w) || /meter/i.test(w.name)),
    );
    if (pick) pick.role = "metered";
  }
}

function addArtifacts(batch) {
  const added = [];
  for (const a of batch) {
    const duplicate = state.artifacts.find(
      (x) => x.name === a.name && x.sha256 === a.sha256 && x.type === a.type,
    );
    if (duplicate) continue;
    state.artifacts.push(a);
    added.push(a);
  }
  assignRoles(state.artifacts);
  if (!state.activeId || !state.artifacts.some((a) => a.id === state.activeId)) {
    const original = state.artifacts.find((a) => a.type === "wasm" && a.role === "original");
    state.activeId = original?.id ?? state.artifacts[0]?.id ?? null;
  }
  render();
  return added;
}

function removeArtifact(id) {
  const index = state.artifacts.findIndex((a) => a.id === id);
  if (index < 0) return;
  state.artifacts.splice(index, 1);
  assignRoles(state.artifacts);
  if (state.activeId === id) {
    const original = state.artifacts.find((a) => a.type === "wasm" && a.role === "original");
    state.activeId = original?.id ?? state.artifacts[0]?.id ?? null;
  }
  if (state.compareLeft === id) state.compareLeft = null;
  if (state.compareRight === id) state.compareRight = null;
  render();
}

function downloadArtifact(id) {
  const a = state.artifacts.find((x) => x.id === id);
  if (!a) return;
  const isWasm = a.type === "wasm";
  const blob = new Blob([a.bytes], {
    type: isWasm ? "application/wasm" : "application/json",
  });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = a.name;
  document.body.appendChild(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
  setStatus("app.status.exported", { name: a.name });
}

function clearWorkspace() {
  state.importGeneration += 1;
  state.artifacts = [];
  state.activeId = null;
  state.compareLeft = null;
  state.compareRight = null;
  state.selectedFunction = 0;
  state.selectedExport = null;
  state.selectedInstrIndex = null;
  state.compareDiffOnly = false;
  state.instructionQuery = "";
  state.costQuery = "";
  setStatus("app.status.cleared");
  render();
}

// ---------------------------------------------------------------- loading

async function handleFiles(fileList) {
  const files = [...fileList];
  if (files.length === 0) return;
  if (files.length > 200) {
    setStatus("app.status.tooMany", null, true);
    return;
  }
  const generation = state.importGeneration;
  setStatus("app.status.reading", { n: files.length });
  const batch = [];
  const failures = [];
  for (const file of files) {
    if (generation !== state.importGeneration) return;
    try {
      const buf = new Uint8Array(await file.arrayBuffer());
      if (generation !== state.importGeneration) return;
      const name = file.webkitRelativePath || file.name;
      if (/\.wasm$/i.test(file.name) || /\.wasm$/i.test(name)) {
        const a = await makeWasm(name, buf, "file");
        if (!a.module) failures.push(`${name}: ${a.decodeError}`);
        batch.push(a);
      } else if (/\.json$/i.test(file.name)) {
        batch.push(await makeReport(name, buf, "file"));
      } else {
        failures.push(`${name}: ${t("app.status.onlyTypes")}`);
      }
    } catch (err) {
      failures.push(`${file.name}: ${err.message}`);
    }
  }
  if (generation !== state.importGeneration) return;
  for (const f of failures) console.warn("[liwenfuel-studio] import failed:", f);
  const added = addArtifacts(batch);
  const failed = batch.filter((a) => a.type === "report" && a.report.fatal).length;
  const parts = [
    added.length ? { key: "app.status.added", vars: { n: added.length } } : { key: "app.status.none" },
  ];
  if (failures.length) parts.push({ key: "app.status.failed", vars: { n: failures.length } });
  if (failed) parts.push({ key: "app.status.unrecognized", vars: { n: failed } });
  setStatusParts(parts, failures.length > 0);
  if (added.some((a) => a.type === "wasm" && a.module)) setView("overview");
}

function dropPreviousFixtureArtifacts() {
  state.artifacts = state.artifacts.filter((a) => a.source !== "fixture");
  state.compareLeft = null;
  state.compareRight = null;
  state.selectedFunction = 0;
  state.selectedExport = null;
  state.selectedInstrIndex = null;
}

async function loadLegacyFixtureSample(generation, keepView) {
  const manifestRes = await fetch(SAMPLE_BASE + SAMPLE_MANIFEST, { cache: "no-store" });
  if (!manifestRes.ok) throw new Error(`manifest.json HTTP ${manifestRes.status}`);
  const manifest = await makeReport(SAMPLE_MANIFEST, new Uint8Array(await manifestRes.arrayBuffer()), "fixture");
  if (manifest.report.kind !== "manifest" || manifest.report.fatal) {
    throw new Error("fixtures/add/manifest.json is not a valid bundle manifest");
  }
  const files = manifest.report.json.files ?? [];
  const batch = [manifest];
  for (const f of files) {
    if (generation !== state.importGeneration) return;
    const res = await fetch(SAMPLE_BASE + encodeURIComponent(f.file), { cache: "no-store" });
    if (!res.ok) throw new Error(`${f.file} HTTP ${res.status}`);
    const bytes = new Uint8Array(await res.arrayBuffer());
    if (generation !== state.importGeneration) return;
    const isWasm = f.kind === "wasm" || f.kind === "wasm-metered";
    const artifact = isWasm ? await makeWasm(f.file, bytes, "fixture") : await makeReport(f.file, bytes, "fixture");
    if (bytes.length !== f.bytes || artifact.sha256 !== f.sha256 ||
        (isWasm ? !artifact.module : artifact.report.fatal || artifact.report.kind !== f.kind)) {
      throw new Error(`${f.file} does not match the bundle manifest`);
    }
    batch.push(artifact);
  }
  if (generation !== state.importGeneration) return;
  dropPreviousFixtureArtifacts();
  const added = addArtifacts(batch);
  const main = manifest.report.json.module;
  const original = state.artifacts.find((a) => a.type === "wasm" && a.name === main.file && a.sha256 === main.sha256);
  if (original) state.activeId = original.id;
  setStatus("app.status.sampleLoaded", { sample: "fixtures/add", n: added.length });
  showToast(t("toast.sampleLoaded", { sample: "fixtures/add" }), "ok");
  if (!keepView) setView("overview");
  else render();
}

async function loadSample(sampleId = state.showcaseId || SHOWCASE_DEFAULT_ID, { keepView = false } = {}) {
  const chosenId = sampleId === "legacy_add" || SHOWCASE_SAMPLE_IDS.includes(sampleId)
    ? sampleId
    : SHOWCASE_DEFAULT_ID;
  state.showcaseId = chosenId;
  if (ui.sampleSelect) ui.sampleSelect.value = chosenId;
  const generation = state.importGeneration;
  setStatus("app.status.loadingSample", { sample: chosenId });
  try {
    if (chosenId === "legacy_add") {
      await loadLegacyFixtureSample(generation, keepView);
      return;
    }
    const [samples, costRes] = await Promise.all([
      ensureDemoSamples(),
      fetch(`${SAMPLE_BASE}cost-table.json`, { cache: "no-store" }),
    ]);
    if (generation !== state.importGeneration) return;
    if (!costRes.ok) throw new Error(`cost-table.json HTTP ${costRes.status}`);
    const costTableText = await costRes.text();
    const sample = samples?.find((s) => s.id === chosenId) ?? samples?.[0];
    if (!sample) throw new Error(`showcase sample ${chosenId} unavailable`);

    let policy = null;
    try {
      policy = parseJson(sample.policy_json);
    } catch {
      policy = buildLivePolicy(DEFAULT_LIVE_OPTIONS);
    }
    policy.trace = { ...(policy.trace ?? {}), enabled: true, mode: "digest", include_edges: true };
    const policyJson = JSON.stringify(policy);

    const client = coreClient();
    const t0 = performance.now();
    const govern = await client.govern(sample.wasm_base64, policyJson);
    if (!govern.ok) throw new Error(govern.error ?? "web_govern failed");
    const verify = await client.verifyV2(govern.governed_base64, sample.wasm_base64, policyJson, govern.opt_witness);
    if (verify.ok === undefined) throw new Error(verify.error ?? "web_verify_v2 failed");

    const origBytes = base64ToBytes(sample.wasm_base64);
    const mod = decodeModule(origBytes);
    const exports = mod.exports.filter((e) => e.kind === 0);
    const boundsByExport = [];
    for (const exportEntry of exports) {
      const bound = await client.boundV2(sample.wasm_base64, exportEntry.name, boundParamsFor(mod, exportEntry, 0, 1024));
      boundsByExport.push({ exportEntry, bound });
    }
    if (generation !== state.importGeneration) return;

    const govBytes = base64ToBytes(govern.governed_base64);
    const totalMs = performance.now() - t0;
    const primaryExport = boundsByExport[0]?.exportEntry ?? null;
    const primaryBound = boundsByExport[0]?.bound ?? null;
    if (primaryExport) state.liveBoundExport = primaryExport.name;
    state.liveBoundMin = 0;
    state.liveBoundMax = 1024;
    if ((typeof primaryBound?.fuel_upper === "bigint" && primaryBound.fuel_upper > 0n) ||
        (Number.isFinite(primaryBound?.fuel_upper) && primaryBound.fuel_upper > 0)) {
      state.liveAdmitBudget = primaryBound.fuel_upper;
    }
    state.liveSweep = null;
    state.selectedRegion = null;
    state.liveOptions = optionsFromPolicy(policy);
    state.liveInput = { base64: sample.wasm_base64, name: `${sample.id}.wasm`, source: "demo", sampleId: sample.id };
    state.live = {
      status: "ready",
      source: "demo",
      sampleId: sample.id,
      name: `${sample.id}.wasm`,
      originalBase64: sample.wasm_base64,
      governedBase64: govern.governed_base64,
      originalBytes: origBytes.length,
      governedBytes: govBytes.length,
      policy,
      policyJson,
      cert: govern.cert_v2,
      policySummary: govern.policy_summary,
      witness: parseWitness(govern.opt_witness),
      witnessJson: govern.opt_witness,
      stats: govern.stats,
      functions: govern.functions ?? [],
      capability: govern.capability_audit ?? null,
      traceEdges: govern.trace_edges ?? [],
      cfg: govern.cfg_summary ?? null,
      verify,
      verifyInitial: govern.verify_initial,
      bound: primaryBound,
      module: mod,
      sha256: await sha256Hex(origBytes),
      elapsed: {
        govern: govern.elapsedMs,
        verify: verify.elapsedMs,
        bound: primaryBound?.elapsedMs ?? 0,
        total: totalMs,
      },
      tampered: null,
      updatedAt: Date.now(),
    };
    state.liveTransport = client.transport;

    const bundle = await generateShowcaseFiles({
      sample,
      policy,
      govern,
      verify,
      boundsByExport,
      costTableText,
    });
    if (generation !== state.importGeneration) return;
    const manifestArtifact = await makeReport(SAMPLE_MANIFEST, bundle.manifestBytes, "fixture");
    const batch = [manifestArtifact];
    for (const item of bundle.entries) {
      const isWasm = item.kind === "wasm" || item.kind === "wasm-metered";
      batch.push(isWasm ? await makeWasm(item.file, item.bytes, "fixture") : await makeReport(item.file, item.bytes, "fixture"));
    }
    if (generation !== state.importGeneration) return;

    dropPreviousFixtureArtifacts();
    const added = addArtifacts(batch);
    const original = state.artifacts.find((a) => a.type === "wasm" && a.name === bundle.origName && a.sha256 === bundle.origSha);
    if (original) state.activeId = original.id;
    state.pendingViewAnim = true;
    setStatus("app.status.sampleLoaded", { sample: sample.id, n: added.length });
    showToast(t("toast.sampleLoaded", { sample: sample.id }), "ok");
    if (!keepView) setView("overview");
    else render();
  } catch (err) {
    if (generation === state.importGeneration) {
      setStatus("app.status.sampleFailed", { msg: err.message }, true);
      showToast(err.message, "bad");
    }
  }
}

// ---------------------------------------------------------------- rendering

const NAV_ICONS = {
  overview: '<path d="M4 11.2 12 4l8 7.2"/><path d="M6.2 10v9h11.6v-9"/><path d="M10.2 19v-5h3.6v5"/>',
  module: '<path d="M12 3l8 4.5v9L12 21l-8-4.5v-9L12 3Z"/><path d="M4 7.5 12 12l8-4.5"/><path d="M12 12v9"/>',
  instructions:
    '<path d="M8 7h11M8 12h11M8 17h7"/><path d="M4.5 7h.01M4.5 12h.01M4.5 17h.01"/>',
  control:
    '<circle cx="6" cy="6" r="2"/><circle cx="18" cy="6" r="2"/><circle cx="12" cy="18" r="2"/><path d="M6 8v2.5A3.5 3.5 0 0 0 9.5 14H12M18 8v2.5A3.5 3.5 0 0 1 14.5 14H12"/>',
  metering:
    '<ellipse cx="12" cy="6" rx="7" ry="3"/><path d="M5 6v6c0 1.7 3.1 3 7 3s7-1.3 7-3V6"/><path d="M5 12v6c0 1.7 3.1 3 7 3s7-1.3 7-3v-6"/>',
  cost: '<path d="M4 19V11M10 19V5M16 19v-6M20 19H3"/>',
  bound:
    '<path d="M12 3l7 3v5c0 4.6-3 7.8-7 10-4-2.2-7-5.4-7-10V6l7-3Z"/><path d="M12 7v5"/>',
  verify: '<circle cx="12" cy="12" r="8.5"/><path d="m8.5 12.2 2.4 2.4 4.7-5"/>',
  compare:
    '<path d="M4 8h13M14 5l3 3-3 3M20 16H7M10 13l-3 3 3 3"/>',
  data: '<ellipse cx="12" cy="5.5" rx="7" ry="3"/><path d="M5 5.5v13c0 1.7 3.1 3 7 3s7-1.3 7-3v-13"/><path d="M5 12c0 1.7 3.1 3 7 3s7-1.3 7-3"/>',
  policy:
    '<path d="M12 3l7 3v5.5c0 4.3-2.9 7.4-7 9.5-4.1-2.1-7-5.2-7-9.5V6l7-3Z"/><path d="M9 12l2 2 4-4.5"/>',
  opt: '<path d="M4 6h9M4 12h13M4 18h7"/><path d="M16 5l4 4-4 4"/>',
  cfg: '<circle cx="5" cy="6" r="2"/><circle cx="19" cy="12" r="2"/><circle cx="5" cy="18" r="2"/><path d="M7 6h4a4 4 0 0 1 4 4v0a4 4 0 0 0 2 2M7 18h4a4 4 0 0 0 4-4v-2"/>',
  live: '<path d="M13 3 5 14h6l-1 7 8-11h-6l1-7Z"/>',
};

const PAW_SVG = `<svg class="nav-paw" viewBox="0 0 20 20" aria-hidden="true"><ellipse cx="10" cy="13.4" rx="4.4" ry="3.6"/><circle cx="4.4" cy="8.2" r="1.7"/><circle cx="8.4" cy="5.8" r="1.7"/><circle cx="12.8" cy="6.1" r="1.7"/><circle cx="15.8" cy="9.2" r="1.5"/></svg>`;

function navButton(route, current) {
  const n = route.count(state);
  return `<button class="nav-item" type="button" data-go="${route.key}" aria-current="${route.key === current ? "page" : "false"}">
    <svg class="nav-icon" viewBox="0 0 24 24" aria-hidden="true">${NAV_ICONS[route.key] ?? ""}</svg>
    <span>${esc(t(route.labelKey))}</span>${PAW_SVG}${n ? `<span class="nav-count">${esc(String(n))}</span>` : ""}
  </button>`;
}

function renderNav() {
  const current = state.view;
  const overview = ROUTES.find((r) => !r.groupKey);
  const groups = [];
  for (const route of ROUTES) {
    if (!route.groupKey) continue;
    let group = groups.find((g) => g.key === route.groupKey);
    if (!group) {
      group = { key: route.groupKey, items: [] };
      groups.push(group);
    }
    group.items.push(route);
  }
  ui.nav.innerHTML = `${overview ? `<div class="nav-overview">${navButton(overview, current)}</div>` : ""}${groups
    .map(
      (g) =>
        `<div class="nav-group"><div class="nav-group-label">${esc(t(g.key))}</div>${g.items.map((r) => navButton(r, current)).join("")}</div>`,
    )
    .join("")}`;
}

function artifactDot(a) {
  if (a.type === "wasm") return "kind-wasm";
  const kind = a.report?.kind ?? "unknown";
  if (kind === "instrument") return "kind-instrument";
  if (kind === "verify") return "kind-verify";
  if (kind === "bound" || kind === "admission") return "kind-bound";
  if (kind === "costTable") return "kind-cost";
  if (kind === "analysis") return "kind-analysis";
  if (kind === "manifest") return "kind-manifest";
  return "kind-unknown";
}

function artifactKind(a) {
  if (a.type === "wasm") return a.role ? t(`kind.${a.role}`) : t("kind.wasm");
  return reportKindShort(a.report?.kind ?? "unknown");
}

function renderArtifacts() {
  ui.artifactCount.textContent = state.artifacts.length === 0 ? "" : String(state.artifacts.length);
  if (state.artifacts.length === 0) {
    ui.artifacts.innerHTML = `<li><span class="muted small" style="padding:6px 9px;display:block">${esc(t("app.emptyArtifacts"))}</span></li>`;
    return;
  }
  ui.artifacts.innerHTML = state.artifacts
    .map((a) => {
      const warnings = a.type === "wasm" ? (a.module?.diagnostics.length ?? 0) : (a.report.issues.length ?? 0);
      const title = a.type === "wasm" ? `${a.name} · ${a.sha256}` : `${a.name} · ${reportKindText(a.report.kind)}`;
      return `<li><button class="artifact" type="button" data-artifact-id="${esc(a.id)}" aria-current="${a.id === state.activeId}" title="${esc(title)}">
        <span class="kind-dot ${artifactDot(a)}" aria-hidden="true"></span>
        <span class="artifact-name">${esc(a.name)}</span>
        ${warnings ? `<span class="badge warn" title="${esc(t("app.diagnostics", { n: warnings }))}">${warnings}</span>` : ""}
        <span class="artifact-kind">${esc(artifactKind(a))}</span>
      </button></li>`;
    })
    .join("");
}

function renderStatus() {
  if (state.artifacts.length === 0) {
    ui.statusText.textContent = statusText() || t("app.waiting");
  } else {
    const wasms = state.artifacts.filter((a) => a.type === "wasm").length;
    const reports = state.artifacts.length - wasms;
    const base = t("app.status.artifacts", { n: state.artifacts.length, m: wasms, r: reports });
    const extra = statusText();
    ui.statusText.textContent = extra ? `${base} · ${extra}` : base;
  }
  ui.statusText.classList.toggle("err", state.statusError);
  const rules = new Set();
  for (const a of state.artifacts) {
    const rid = a.report?.json?.rule_id ?? a.report?.json?.rule?.id;
    if (rid) rules.add(rid);
  }
  ui.statusRule.textContent =
    rules.size === 0 ? t("app.ruleNone") : rules.size === 1 ? t("app.ruleOne", { id: [...rules][0] }) : t("app.ruleMismatch", { n: rules.size });
}

function render() {
  setLang(state.lang);
  renderNav();
  renderArtifacts();
  ui.view.innerHTML = renderView(state);
  if (state.pendingViewAnim) {
    state.pendingViewAnim = false;
    const inner = ui.view.querySelector(".view-inner");
    inner?.classList.add("is-entering");
  }
  renderStatus();
  if (state.cmdkOpen) renderCmdk();
}

// ---------------------------------------------------------------- chrome (i18n)

function updateThemeLabel() {
  const dark = isDark();
  ui.themeToggle.setAttribute("aria-label", t(dark ? "app.themeLight" : "app.themeDark"));
  ui.themeToggle.title = t(dark ? "app.themeLight" : "app.themeDark");
}

function applyChrome() {
  setLang(state.lang);
  document.documentElement.lang = langTag(state.lang);
  document.title = t("app.documentTitle");
  document.querySelectorAll("[data-i18n]").forEach((el) => {
    el.textContent = t(el.dataset.i18n);
  });
  document.querySelectorAll("[data-i18n-title]").forEach((el) => {
    el.title = t(el.dataset.i18nTitle);
  });
  document.querySelectorAll("[data-i18n-aria]").forEach((el) => {
    el.setAttribute("aria-label", t(el.dataset.i18nAria));
  });
  document.querySelectorAll("[data-lang]").forEach((el) => {
    el.setAttribute("aria-pressed", String(el.dataset.lang === state.lang));
  });
  if (ui.cmdkInput) ui.cmdkInput.placeholder = t("cmdk.placeholder");
  updateThemeLabel();
}

function cmdkItems() {
  const q = state.cmdkQuery.trim().toLowerCase();
  const items = [];
  for (const r of ROUTES) {
    items.push({
      group: t("cmdk.group.views"),
      title: t(r.labelKey),
      meta: r.key,
      run: () => setView(r.key),
    });
  }
  for (const [id, key] of [
    ["branch_loop_opt", "sample.branchLoopOpt"],
    ["sandbox_all", "sample.sandboxAll"],
    ["affine_loop", "sample.affineLoop"],
    ["tail_recursive", "sample.tailRecursive"],
    ["legacy_add", "sample.legacyAdd"],
  ]) {
    items.push({
      group: t("cmdk.group.samples"),
      title: t(key),
      meta: `sample:${id}`,
      run: () => loadSample(id),
    });
  }
  const activeWasm = state.artifacts.find((a) => a.id === state.activeId && a.type === "wasm" && a.module)
    ?? state.artifacts.find((a) => a.type === "wasm" && a.role === "original" && a.module);
  for (const fn of activeWasm?.module?.definedFunctions ?? []) {
    const label = fn.exportNames.join(", ") || `func #${fn.index}`;
    items.push({
      group: t("cmdk.group.functions"),
      title: label,
      meta: `code ${fn.codeIndex} · ${fn.body.instrs.length} ops`,
      run: () => {
        state.selectedFunction = fn.codeIndex;
        state.selectedInstrIndex = null;
        setView("instructions");
      },
    });
  }
  for (const a of state.artifacts) {
    items.push({
      group: t("cmdk.group.artifacts"),
      title: a.name,
      meta: artifactKind(a),
      run: () => {
        state.activeId = a.id;
        setView(a.type === "wasm" ? "overview" : ({ instrument: "metering", verify: "verify", bound: "bound", admission: "bound", costTable: "cost", analysis: "metering", manifest: "data", inspect: "module", audit: "overview" }[a.report?.kind] ?? "data"));
      },
    });
  }
  return q ? items.filter((it) => `${it.group} ${it.title} ${it.meta}`.toLowerCase().includes(q)) : items;
}

function renderCmdk() {
  if (!ui.cmdkBackdrop || !ui.cmdkResults) return;
  ui.cmdkBackdrop.hidden = !state.cmdkOpen;
  if (!state.cmdkOpen) return;
  const list = cmdkItems().slice(0, 18);
  state.cmdkActive = Math.max(0, Math.min(state.cmdkActive, Math.max(0, list.length - 1)));
  if (list.length === 0) {
    ui.cmdkResults.innerHTML = `<li class="muted small" style="padding:12px 14px">${esc(t("cmdk.empty"))}</li>`;
    return;
  }
  ui.cmdkResults.innerHTML = list
    .map(
      (it, idx) => `<li><button type="button" class="cmdk-item${idx === state.cmdkActive ? " is-active" : ""}" data-cmdk-idx="${idx}">
        <span class="cmdk-item-title">${esc(it.title)}</span>
        <span class="cmdk-item-meta">${esc(it.group)} · ${esc(it.meta)}</span>
      </button></li>`,
    )
    .join("");
}

let cmdkReturnFocus = null;

function openCmdk() {
  cmdkReturnFocus = document.activeElement instanceof HTMLElement ? document.activeElement : null;
  state.cmdkOpen = true;
  state.cmdkQuery = "";
  state.cmdkActive = 0;
  if (ui.cmdkInput) ui.cmdkInput.value = "";
  renderCmdk();
  ui.cmdkInput?.focus();
}

function closeCmdk({ restoreFocus = true } = {}) {
  if (!state.cmdkOpen) return;
  state.cmdkOpen = false;
  renderCmdk();
  if (restoreFocus) {
    const target = cmdkReturnFocus?.isConnected ? cmdkReturnFocus : document.getElementById("cmdk-open");
    cmdkReturnFocus = null;
    target?.focus?.();
  } else {
    cmdkReturnFocus = null;
  }
}

function setLanguage(lang) {
  state.lang = lang === "en" ? "en" : "zh";
  try {
    localStorage.setItem(LANG_KEY, state.lang);
  } catch {
    /* storage disabled: language still applies for this tab */
  }
  applyChrome();
  render();
}

// ---------------------------------------------------------------- events

document.addEventListener("click", (event) => {
  if (state.cmdkOpen && event.target === ui.cmdkBackdrop) {
    closeCmdk();
    return;
  }
  const cmdkItem = event.target.closest("[data-cmdk-idx]");
  if (cmdkItem) {
    const picked = cmdkItems().slice(0, 18)[Number(cmdkItem.dataset.cmdkIdx)];
    closeCmdk({ restoreFocus: false });
    picked?.run();
    return;
  }

  const langButton = event.target.closest("[data-lang]");
  if (langButton) {
    setLanguage(langButton.dataset.lang);
    return;
  }

  const artifactButton = event.target.closest("[data-artifact-id]");
  if (artifactButton) {
    const a = state.artifacts.find((x) => x.id === artifactButton.dataset.artifactId);
    if (a) {
      state.activeId = a.id;
      const target = a.type === "wasm" ? "overview" : ({ instrument: "metering", verify: "verify", bound: "bound", admission: "bound", costTable: "cost", analysis: "metering", manifest: "data", inspect: "module", audit: "overview" }[a.report?.kind] ?? "data");
      setView(target, { push: true });
    }
    return;
  }

  const navButton = event.target.closest("[data-go]");
  if (navButton) {
    setView(navButton.dataset.go);
    return;
  }

  const dropZone = event.target.closest("[data-live-drop]");
  if (dropZone && !event.target.closest("[data-action]")) {
    document.getElementById("live-file-input")?.click();
    return;
  }

  const el = event.target.closest("[data-action]");
  if (!el) return;
  const action = el.dataset.action;
  if (action === "open") {
    ui.fileInput.click();
  } else if (action === "sample") {
    loadSample(state.showcaseId || SHOWCASE_DEFAULT_ID);
  } else if (action === "cmdk-open") {
    openCmdk();
  } else if (action === "nav-view" && el.dataset.view) {
    setView(el.dataset.view);
  } else if (action === "select-instr") {
    if (event.target.closest("button, a, input, select")) return;
    const idx = Number(el.dataset.instrIndex);
    if (Number.isInteger(idx)) {
      const wrap = ui.view.querySelector(".table-wrap");
      const scrollTop = wrap?.scrollTop ?? 0;
      const winScroll = ui.view.scrollTop;
      state.selectedInstrIndex = state.selectedInstrIndex === idx ? null : idx;
      render();
      const nextWrap = ui.view.querySelector(".table-wrap");
      if (nextWrap) nextWrap.scrollTop = scrollTop;
      ui.view.scrollTop = winScroll;
    }
  } else if (action === "clear-instr") {
    state.selectedInstrIndex = null;
    render();
  } else if (action === "compare-swap") {
    const leftId = document.getElementById("compare-left")?.value ?? state.compareLeft;
    const rightId = document.getElementById("compare-right")?.value ?? state.compareRight;
    if (leftId && rightId) {
      state.compareLeft = rightId;
      state.compareRight = leftId;
      showToast(t("toast.swapped"), "ok");
      render();
    }
  } else if (action === "compare-diff-only") {
    state.compareDiffOnly = !state.compareDiffOnly;
    render();
  } else if (action === "clear") {
    clearWorkspace();
  } else if (action === "remove-artifact") {
    removeArtifact(el.dataset.id);
  } else if (action === "download-artifact") {
    downloadArtifact(el.dataset.id);
  } else if (action === "open-instructions") {
    state.selectedFunction = Number(el.dataset.code) || 0;
    state.instructionQuery = "";
    state.selectedInstrIndex = el.dataset.instrIndex !== undefined ? Number(el.dataset.instrIndex) : null;
    setView("instructions");
    if (el.dataset.instrIndex !== undefined) {
      document.getElementById(`instruction-${el.dataset.instrIndex}`)?.focus();
    }
  } else if (action === "go-live") {
    setView("live");
  } else if (action === "live-open") {
    document.getElementById("live-file-input")?.click();
  } else if (action === "live-sample") {
    setView("live");
    runLiveSample(el.dataset.sampleId);
  } else if (action === "live-govern") {
    governCurrentLive();
  } else if (action === "live-preset") {
    const preset = POLICY_PRESETS[el.dataset.preset];
    if (preset) {
      state.liveOptions = { ...preset };
      if (state.liveInput) governCurrentLive();
      else render();
    }
  } else if (action === "live-rebound") {
    reboundLive();
  } else if (action === "live-reset") {
    resetLive();
  } else if (action === "live-attack") {
    runLiveAttack(el.dataset.attack);
  } else if (action === "live-attack-sweep") {
    runLiveAttackSweep();
  } else if (action === "live-cert-tab") {
    state.liveCertTab = el.dataset.tab || "cert";
    render();
  } else if (action === "live-download-wasm") {
    const live = state.live;
    if (live?.governedBase64) {
      const base = (live.name || "module").replace(/\.wasm$/i, "");
      downloadLiveBytes(base64ToBytes(live.governedBase64), `${base}.gov.wasm`, "application/wasm");
    }
  } else if (action === "live-download-json") {
    const live = state.live;
    if (live) {
      const tab = state.liveCertTab || "cert";
      const payload = tab === "witness" ? (live.witnessJson || JSON.stringify(live.witness, null, 2))
        : tab === "policy" ? JSON.stringify(live.policy, null, 2)
        : JSON.stringify(live.cert, null, 2);
      const base = (live.name || "module").replace(/\.wasm$/i, "");
      downloadLiveBytes(new TextEncoder().encode(payload), `${base}.${tab}.json`, "application/json");
    }
  } else if (action === "copy-json") {
    copyJson(el.dataset.copyTarget);
  } else if (action === "copy-text") {
    copyText(el.dataset.copyValue);
  } else if (action === "policy-cap-filter") {
    state.policyCapFilter = el.dataset.filter || "all";
    render();
  } else if (action === "opt-sort") {
    state.optSort = el.dataset.sort || "savings";
    render();
  } else if (action === "opt-only-changed") {
    state.optOnlyChanged = !state.optOnlyChanged;
    render();
  } else if (action === "open-cfg" || action === "open-cfg-region") {
    const mod = state.live?.module ?? state.artifacts.find((a) => a.type === "wasm" && a.module)?.module;
    if (el.dataset.code !== undefined) {
      state.selectedFunction = Number(el.dataset.code) || 0;
    } else if (el.dataset.func !== undefined && mod) {
      const fn = mod.definedFunctions.find((f) => f.index === Number(el.dataset.func));
      if (fn) state.selectedFunction = fn.codeIndex;
    }
    if (action === "open-cfg-region") {
      state.selectedRegion = {
        funcIndex: Number(el.dataset.func),
        start: Number(el.dataset.start),
        end: Number(el.dataset.end),
      };
      state.cfgFilter = "region";
    } else {
      state.selectedRegion = null;
      state.cfgFilter = "all";
    }
    setView("cfg");
  } else if (action === "cfg-select-region") {
    const funcIndex = Number(el.dataset.func);
    const start = Number(el.dataset.start);
    const end = Number(el.dataset.end);
    const same = state.selectedRegion &&
      state.selectedRegion.funcIndex === funcIndex &&
      state.selectedRegion.start === start &&
      state.selectedRegion.end === end;
    state.selectedRegion = same ? null : { funcIndex, start, end };
    state.cfgFilter = same ? "all" : "region";
    render();
  } else if (action === "cfg-filter") {
    state.cfgFilter = el.dataset.filter || "all";
    render();
  } else if (action === "cfg-toggle-collapse") {
    state.cfgCollapsed = !state.cfgCollapsed;
    render();
  } else if (action === "instr-class-filter") {
    state.instrClassFilter = el.dataset.klass || "all";
    render();
  } else if (action === "cost-sort") {
    state.costSort = el.dataset.sort || "uses";
    render();
  } else if (action.startsWith("go-")) {
    setView(action.slice(3));
  }
});

document.addEventListener("change", (event) => {
  const el = event.target;
  if (el.id === "function-select") {
    state.selectedFunction = Number(el.value) || 0;
    state.selectedInstrIndex = null;
    render();
  } else if (el.id === "sample-select") {
    state.showcaseId = el.value || SHOWCASE_DEFAULT_ID;
    loadSample(state.showcaseId, { keepView: state.artifacts.length > 0 || state.view !== "overview" });
  } else if (el.id === "export-select") {
    state.selectedExport = el.value || null;
    render();
  } else if (el.id === "compare-left") {
    state.compareLeft = el.value || null;
    render();
  } else if (el.id === "compare-right") {
    state.compareRight = el.value || null;
    render();
  } else if (el === ui.fileInput) {
    handleFiles(el.files);
    el.value = "";
  } else if (el.id === "live-file-input") {
    handleLiveFile(el.files?.[0]);
    el.value = "";
  } else if (LIVE_FIELDS[el.id]) {
    const [key, kind] = LIVE_FIELDS[el.id];
    state.liveOptions = {
      ...state.liveOptions,
      [key]: kind === "boolean" ? Boolean(el.checked) : Number(el.value) || 0,
    };
    render();
  } else if (el.id === "live-bound-export") {
    state.liveBoundExport = el.value || null;
    reboundLive();
  } else if (el.id === "live-bound-min") {
    state.liveBoundMin = Number(el.value) || 0;
  } else if (el.id === "live-bound-max") {
    state.liveBoundMax = Number(el.value) || 1024;
  } else if (el.id === "cfg-worst" || el.id === "cfg-coalesced" || el.id === "cfg-trace") {
    const key = el.id.slice(4);
    state.cfgToggles = { ...state.cfgToggles, [key]: Boolean(el.checked) };
    render();
  }
});

document.addEventListener("input", (event) => {
  const el = event.target;
  if (el.id === "cmdk-input") {
    state.cmdkQuery = el.value;
    state.cmdkActive = 0;
    renderCmdk();
    return;
  }
  if (el.id === "live-admit-budget") {
    const raw = el.value.trim();
    const selStart = el.selectionStart;
    const selEnd = el.selectionEnd;
    if (/^\d+$/.test(raw)) {
      const big = BigInt(raw);
      state.liveAdmitBudget = big > 9007199254740991n ? big : Number(raw);
    } else {
      state.liveAdmitBudget = Math.max(0, Number(raw) || 0);
    }
    render();
    const again = document.getElementById(el.id);
    if (again) {
      again.focus();
      try {
        if (selStart !== null && selEnd !== null) again.setSelectionRange(selStart, selEnd);
      } catch {
        /* number inputs may reject setSelectionRange */
      }
    }
    return;
  }
  if (el.id === "bound-sim-param") {
    state.boundSimParam = Number(el.value) || 0;
    render();
    const again = document.getElementById(el.id);
    again?.focus();
    return;
  }
  if (el.id !== "instruction-search" && el.id !== "cost-search") return;
  const key = el.id === "instruction-search" ? "instructionQuery" : "costQuery";
  state[key] = el.value;
  render();
  const again = document.getElementById(el.id);
  if (again) {
    again.focus();
    const end = again.value.length;
    again.setSelectionRange?.(end, end);
  }
});

ui.themeToggle.addEventListener("click", () => {
  const root = document.documentElement;
  const next = isDark() ? "light" : "dark";
  root.dataset.theme = next;
  try {
    localStorage.setItem(THEME_KEY, next);
  } catch {
    /* storage disabled: theme is still applied for this tab */
  }
  updateThemeLabel();
});

window.addEventListener("hashchange", () => {
  const key = readHash();
  if (key !== state.view) setView(key, { push: false });
});

let dragDepth = 0;
window.addEventListener("dragenter", (event) => {
  if (!event.dataTransfer?.types?.includes("Files")) return;
  event.preventDefault();
  dragDepth++;
  ui.overlay.hidden = false;
});
window.addEventListener("dragover", (event) => {
  if (event.dataTransfer?.types?.includes("Files")) event.preventDefault();
});
window.addEventListener("dragleave", (event) => {
  if (!event.dataTransfer?.types?.includes("Files")) return;
  dragDepth = Math.max(0, dragDepth - 1);
  if (dragDepth === 0) ui.overlay.hidden = true;
});
window.addEventListener("drop", (event) => {
  if (!event.dataTransfer?.files?.length) return;
  event.preventDefault();
  dragDepth = 0;
  ui.overlay.hidden = true;
  const files = [...event.dataTransfer.files];
  const wasm = files.find((file) => /\.wasm$/i.test(file.name));
  if (state.view === "live" && wasm) {
    handleLiveFile(wasm);
    return;
  }
  handleFiles(files);
});
window.addEventListener("keydown", (event) => {
  if (event.key === "Escape") {
    ui.overlay.hidden = true;
    closeCmdk();
    return;
  }
  if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === "k") {
    event.preventDefault();
    if (state.cmdkOpen) closeCmdk();
    else openCmdk();
    return;
  }
  if (
    event.key === "/" &&
    !state.cmdkOpen &&
    !event.ctrlKey &&
    !event.metaKey &&
    !event.altKey &&
    !/INPUT|TEXTAREA|SELECT/.test(document.activeElement?.tagName || "")
  ) {
    event.preventDefault();
    openCmdk();
    return;
  }
  if (state.cmdkOpen) {
    if (event.key === "Tab") {
      const dialog = ui.cmdkBackdrop?.querySelector(".cmdk-dialog");
      const focusables = dialog
        ? [...dialog.querySelectorAll('button:not([disabled]), input:not([disabled]), [tabindex]:not([tabindex="-1"])')]
        : [];
      if (focusables.length > 0) {
        const first = focusables[0];
        const last = focusables[focusables.length - 1];
        const active = document.activeElement;
        if (event.shiftKey && (active === first || !dialog.contains(active))) {
          event.preventDefault();
          last.focus();
        } else if (!event.shiftKey && (active === last || !dialog.contains(active))) {
          event.preventDefault();
          first.focus();
        }
      }
      return;
    }
    const list = cmdkItems().slice(0, 18);
    if (event.key === "ArrowDown" && list.length) {
      event.preventDefault();
      state.cmdkActive = (state.cmdkActive + 1) % list.length;
      renderCmdk();
    } else if (event.key === "ArrowUp" && list.length) {
      event.preventDefault();
      state.cmdkActive = (state.cmdkActive - 1 + list.length) % list.length;
      renderCmdk();
    } else if (event.key === "Enter" && list.length) {
      event.preventDefault();
      const picked = list[state.cmdkActive] ?? list[0];
      closeCmdk({ restoreFocus: false });
      picked?.run();
    }
    return;
  }
  if (
    (event.key === "Enter" || event.key === " ") &&
    event.target instanceof Element &&
    event.target.matches("[data-live-drop]")
  ) {
    event.preventDefault();
    document.getElementById("live-file-input")?.click();
  }
});

// ---------------------------------------------------------------- boot

function boot() {
  try {
    const stored = localStorage.getItem(THEME_KEY);
    if (stored === "light" || stored === "dark") document.documentElement.dataset.theme = stored;
  } catch {
    /* ignore */
  }
  state.lang = initialLang();
  setLang(state.lang);
  applyChrome();
  state.view = readHash();
  render();
  if (state.view === "live" || state.view === "overview") ensureDemoSamples();
}

globalThis.__studio = {
  state,
  loadSample,
  setView,
  setLanguage,
  handleFiles,
  handleLiveFile,
  runLiveSample,
  runLiveAttack,
  resetLive,
  getCoreClient: coreClient,
  getLang,
};

boot();
