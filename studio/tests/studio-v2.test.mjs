// Phase 6 — Studio v2: bundled MoonBit web core, six live attacks and the
// four new views (policy governance, opt waterfall, CFG heatmap, live
// verifier) in both languages.

import { test } from "node:test";
import assert from "node:assert/strict";
import { readFile, stat } from "node:fs/promises";
import { WebCoreClient, TAMPER_ATTACKS, base64ToBytes } from "../src/web-core-client.js";
import { decodeModule } from "../src/wasm.js";
import { setLang, startKeyTracking, stopKeyTracking } from "../src/i18n.js";
import { renderPolicy } from "../src/views/policy.js";
import { renderOptWaterfall } from "../src/views/opt_waterfall.js";
import { renderCfgHeatmap } from "../src/views/cfg_heatmap.js";
import { renderLiveVerifier, DEFAULT_LIVE_OPTIONS } from "../src/views/live_verifier.js";
import { fixtureState } from "./helpers.mjs";
import { classifyReport } from "../src/reports.js";
import { generateShowcaseFiles, SHOWCASE_SAMPLE_IDS } from "../src/showcase.js";
import { ROUTES, renderView } from "../src/views/index.js";

const CJK = /[一-鿿]/;
const VIEWS = {
  policy: renderPolicy,
  opt: renderOptWaterfall,
  cfg: renderCfgHeatmap,
  live: renderLiveVerifier,
};
const ATTACK_IDS = ["delete_charge", "forge_witness", "inflate_mem_cap", "delete_nan_canon", "delete_stack_epilogue", "tamper_guest_instr"];
const EXPECTED_CODES = {
  delete_charge: "VF-202",
  forge_witness: "VF-402",
  inflate_mem_cap: "VF-101",
  delete_nan_canon: "VF-701",
  delete_stack_epilogue: "VF-504",
  tamper_guest_instr: "VF-301",
};

let contextPromise = null;

function context() {
  contextPromise ??= (async () => {
    const client = new WebCoreClient();
    const samples = await client.getDemoSamples();
    const sample = samples.find((s) => s.id === "sandbox_all");
    assert.ok(sample, "sandbox_all demo is missing");
    const govern = await client.govern(sample.wasm_base64, sample.policy_json);
    const verify = await client.verifyV2(
      govern.governed_base64,
      sample.wasm_base64,
      sample.policy_json,
      govern.opt_witness,
    );
    const module = decodeModule(base64ToBytes(sample.wasm_base64));
    return {
      client,
      samples,
      sample,
      govern,
      verify,
      module,
      policy: JSON.parse(sample.policy_json),
    };
  })();
  return contextPromise;
}

function liveState(ctx) {
  const affine = ctx.samples.find((s) => s.id === "affine_loop");
  return {
    status: "ready",
    source: "demo",
    sampleId: "sandbox_all",
    name: "sandbox_all.wasm",
    originalBase64: ctx.sample.wasm_base64,
    governedBase64: ctx.govern.governed_base64,
    originalBytes: base64ToBytes(ctx.sample.wasm_base64).length,
    governedBytes: base64ToBytes(ctx.govern.governed_base64).length,
    policy: ctx.policy,
    policyJson: ctx.sample.policy_json,
    cert: ctx.govern.cert_v2,
    witness: JSON.parse(ctx.govern.opt_witness),
    witnessJson: ctx.govern.opt_witness,
    stats: ctx.govern.stats,
    functions: ctx.govern.functions,
    capability: ctx.govern.capability_audit,
    traceEdges: ctx.govern.trace_edges,
    cfg: ctx.govern.cfg_summary,
    verify: ctx.verify,
    verifyInitial: ctx.govern.verify_initial,
    bound: {
      schema_version: "bound-v2",
      export: "process",
      status: "bounded",
      host_work: "excluded",
      fuel_poly: "14 + 11*ceil_div(p0, 1)",
      fuel_upper: 11278,
      max_depth: 1,
      max_mem_pages: 0,
      param_constraints: [{ param: 0, min: 0, max: 1024 }],
      loop_proofs: [],
      explanation: null,
      ok: true,
      elapsedMs: 1,
      affine_wasm: affine.wasm_base64,
    },
    module: ctx.module,
    sha256: "a".repeat(64),
    elapsed: {
      govern: ctx.govern.elapsedMs,
      verify: ctx.verify.elapsedMs,
      bound: 1,
      total: ctx.govern.elapsedMs + ctx.verify.elapsedMs + 1,
    },
    tampered: null,
  };
}

function renderBoth(render, state) {
  const out = {};
  for (const lang of ["en", "zh"]) {
    state.lang = lang;
    setLang(lang);
    startKeyTracking();
    out[lang] = render(state);
    out.missing = stopKeyTracking();
    assert.deepEqual(out.missing, [], `${lang} render left untranslated keys`);
    assert.ok(out[lang].length > 1000, `${lang} render produced only ${out[lang].length} chars`);
    assert.ok(!/\bundefined\b/.test(out[lang].replace(/data-[a-z-]+="[^"]*"/g, "")), `${lang} leaked undefined`);
    if (lang === "en") assert.ok(!CJK.test(out[lang]), "English render leaked Chinese");
  }
  assert.notEqual(out.en, out.zh, "view did not switch language");
  return out;
}

test("the vendored web core is a self-contained ESM bundle", async () => {
  const url = new URL("../vendor/liwenfuel-web.js", import.meta.url);
  const info = await stat(url);
  assert.ok(info.size > 1_000_000, `vendor core is only ${info.size} bytes`);
  const core = await import(url.href);
  for (const name of ["web_govern", "web_verify_v2", "web_bound_v2", "web_tamper_mutate", "web_demo_samples"]) {
    assert.equal(typeof core[name], "function", `missing export ${name}`);
  }
  const worker = await readFile(new URL("../src/worker/verifier-worker.js", import.meta.url), "utf8");
  for (const op of ["demo_samples", "govern", "verify_v2", "bound_v2", "tamper_mutate"]) {
    assert.ok(worker.includes(op), `worker does not handle ${op}`);
  }
  assert.ok(worker.includes("../../vendor/liwenfuel-web.js"), "worker does not import the vendored core");
});

test("web_demo_samples returns four valid policy-v1 modules", async () => {
  const { samples } = await context();
  assert.equal(samples.length, 4);
  const ids = samples.map((s) => s.id).sort();
  assert.deepEqual(ids, ["affine_loop", "branch_loop_opt", "sandbox_all", "tail_recursive"]);
  for (const sample of samples) {
    const bytes = base64ToBytes(sample.wasm_base64);
    assert.deepEqual([...bytes.slice(0, 4)], [0x00, 0x61, 0x73, 0x6d], `${sample.id} is not Wasm`);
    const policy = JSON.parse(sample.policy_json);
    assert.equal(policy.schema_version, "policy-v1");
  }
});

test("govern + verify_v2 is green and inside the B-6 budget", async () => {
  const { client, sample } = await context();
  const govern = await client.govern(sample.wasm_base64, sample.policy_json);
  const verify = await client.verifyV2(
    govern.governed_base64,
    sample.wasm_base64,
    sample.policy_json,
    govern.opt_witness,
  );
  const total = govern.elapsedMs + verify.elapsedMs;
  console.log(
    `[B-6] govern ${govern.elapsedMs.toFixed(2)} ms + verify_v2 ${verify.elapsedMs.toFixed(2)} ms = ${total.toFixed(2)} ms`,
  );
  assert.equal(govern.ok, true);
  assert.equal(verify.ok, true);
  assert.deepEqual(verify.violations, []);
  assert.ok(govern.elapsedMs < 80, `govern took ${govern.elapsedMs} ms`);
  assert.ok(verify.elapsedMs < 80, `verify took ${verify.elapsedMs} ms`);
  assert.ok(total < 80, `govern + verify took ${total} ms`);
  assert.match(govern.capability_audit.capability_digest, /^[0-9a-f]{64}$/);
  assert.ok(Array.isArray(govern.functions) && govern.functions.length >= 2);
  assert.ok(Array.isArray(govern.trace_edges));
});

test("branch_loop_opt shows 35%+ charge-point savings in View 12", async () => {
  const { client, samples } = await context();
  const sample = samples.find((s) => s.id === "branch_loop_opt");
  assert.ok(sample, "branch_loop_opt demo is missing");
  const govern = await client.govern(sample.wasm_base64, sample.policy_json);
  assert.equal(govern.ok, true);
  assert.equal(govern.verify_initial.ok, true);
  const orig = govern.stats.orig_charge_points;
  const opt = govern.stats.opt_charge_points;
  const saved = ((orig - opt) / orig) * 100;
  console.log(`[opt-v1] ${orig} -> ${opt} charge points (${saved.toFixed(1)}% saved), regions ${govern.stats.coalesced_regions}`);
  assert.ok(opt < orig, "opt-v1 did not reduce charge points");
  assert.ok(saved >= 35, `only ${saved.toFixed(1)}% saved`);
  assert.ok(govern.stats.coalesced_regions >= 2);
  assert.ok(govern.stats.elided_leaf_funcs >= 1);
  assert.ok(govern.stats.elided_nan_sites >= 1);
  const witness = JSON.parse(govern.opt_witness);
  const regions = witness.functions.flatMap((f) => f.coalesced_regions);
  assert.ok(regions.length >= 2, "no CoalesceRegion entries");
  const state = {
    live: { ...liveState(await context()), stats: govern.stats, functions: govern.functions, witness, cert: govern.cert_v2 },
    liveOptions: { ...DEFAULT_LIVE_OPTIONS },
    liveBusy: false,
    liveError: "",
    liveTransport: "direct",
    demoSamples: samples,
    cfgToggles: { worst: true, coalesced: true, trace: true },
    artifacts: [],
    activeId: null,
    selectedFunction: 0,
  };
  const out = renderBoth(renderOptWaterfall, state);
  assert.match(out.en, /Charge-point waterfall/);
});

test("all six live attacks are caught with their expected VF codes", async () => {
  const { client, sample, govern } = await context();
  for (const id of ATTACK_IDS) {
    const started = performance.now();
    const tampered = await client.tamperMutate(govern.governed_base64, govern.opt_witness, id);
    assert.equal(tampered.ok, true, `${id} could not be generated: ${tampered.error}`);
    const verify = await client.verifyV2(
      tampered.tampered_base64,
      sample.wasm_base64,
      sample.policy_json,
      tampered.tampered_witness_json,
    );
    const codes = [...new Set((verify.violations ?? []).map((v) => v.code))];
    const elapsed = performance.now() - started;
    console.log(`[attack] ${id}: ${codes.join(", ")} in ${elapsed.toFixed(2)} ms`);
    assert.equal(verify.ok, false, `${id} was not rejected`);
    assert.ok(codes.includes(EXPECTED_CODES[id]), `${id} expected ${EXPECTED_CODES[id]}, got ${codes.join(", ")}`);
  }
  assert.equal(TAMPER_ATTACKS.length, 6);
  for (const attack of TAMPER_ATTACKS) assert.equal(attack.code, EXPECTED_CODES[attack.id]);
});

test("bound_v2 reports a bounded affine loop with a fuel upper bound", async () => {
  const { client, samples } = await context();
  const affine = samples.find((s) => s.id === "affine_loop");
  const bound = await client.boundV2(affine.wasm_base64, "process", [[0, 0, 1024]]);
  assert.equal(bound.schema_version, "bound-v2");
  assert.equal(bound.status, "bounded");
  assert.equal(typeof bound.fuel_upper, "number");
  assert.ok(bound.fuel_upper > 0);
  assert.match(bound.fuel_poly, /ceil_div/);
  assert.equal(bound.export, "process");
});

test("the four new views render with live core data in both languages", async () => {
  const ctx = await context();
  const state = {
    live: liveState(ctx),
    liveInput: null,
    liveOptions: { ...DEFAULT_LIVE_OPTIONS },
    liveBusy: false,
    liveError: "",
    liveTransport: "direct",
    demoSamples: ctx.samples,
    cfgToggles: { worst: true, coalesced: true, trace: true },
    artifacts: [],
    activeId: null,
    selectedFunction: 0,
  };
  for (const [key, render] of Object.entries(VIEWS)) {
    const out = renderBoth(render, state);
    if (key === "policy") {
      assert.match(out.en, /Six-dimension governance matrix/);
      assert.match(out.en, /capability_digest/);
      assert.match(out.en, /policy_sha256/);
    } else if (key === "opt") {
      assert.match(out.en, /Charge-point waterfall/);
      assert.match(out.en, /Strict baseline/);
      assert.match(out.en, /CoalesceRegion ledger/);
    } else if (key === "cfg") {
      assert.match(out.en, /Control-flow tree/);
      assert.match(out.en, /Worst path/);
      assert.match(out.en, /Coalesced regions/);
    } else {
      assert.match(out.en, /100% local · zero upload/);
      assert.match(out.en, /Govern &amp; Verify/);
      assert.match(out.en, /Delete Fuel Charge/);
      assert.match(out.en, /cert-v2 inspector/);
    }
  }
});

test("the four new views degrade cleanly without live data", async () => {
  const state = await fixtureState();
  state.live = null;
  state.liveOptions = { ...DEFAULT_LIVE_OPTIONS };
  state.cfgToggles = { worst: true, coalesced: true, trace: true };
  for (const [key, render] of Object.entries(VIEWS)) {
    const out = renderBoth(render, { ...state, view: key });
    if (key === "cfg") assert.match(out.en, /Control-flow tree/, "fixture CFG should still render the decoded tree");
  }
});

test("a tampered run renders the red TCB alert with localized codes", async () => {
  const ctx = await context();
  const live = liveState(ctx);
  const tampered = await ctx.client.tamperMutate(live.governedBase64, live.witnessJson, "delete_charge");
  const verify = await ctx.client.verifyV2(
    tampered.tampered_base64,
    live.originalBase64,
    live.policyJson,
    tampered.tampered_witness_json,
  );
  live.tampered = {
    attackId: "delete_charge",
    expectedCode: tampered.expected_code,
    verify,
    elapsedMs: tampered.elapsedMs + verify.elapsedMs,
  };
  const state = {
    live,
    liveOptions: { ...DEFAULT_LIVE_OPTIONS },
    liveBusy: false,
    liveError: "",
    liveTransport: "direct",
    demoSamples: ctx.samples,
    cfgToggles: { worst: true, coalesced: true, trace: true },
    artifacts: [],
    activeId: null,
    selectedFunction: 0,
  };
  const out = renderBoth(renderLiveVerifier, state);
  for (const lang of ["en", "zh"]) {
    assert.match(out[lang], /TCB ALERT|TCB 红色警报/);
    assert.ok(out[lang].includes("VF-202"), `${lang} is missing VF-202`);
    assert.match(out[lang], /tampered|已篡改/);
    assert.match(out[lang], /lf-hex-diff/);
  }
});

test("expert visualizations and interactive controls render across Views 11-14", async () => {
  const ctx = await context();
  const live = liveState(ctx);
  const state = {
    live,
    liveInput: null,
    liveOptions: { ...DEFAULT_LIVE_OPTIONS },
    liveBusy: false,
    liveError: "",
    liveTransport: "direct",
    liveBoundExport: "process",
    liveBoundMin: 0,
    liveBoundMax: 1024,
    liveAdmitBudget: 12000,
    liveCertTab: "witness",
    liveSweep: [
      { id: "delete_charge", expectedCode: "VF-202", ok: false, caught: true, codes: ["VF-202"], elapsedMs: 12.4, erasedSha: "b".repeat(64) },
    ],
    demoSamples: ctx.samples,
    cfgToggles: { worst: true, coalesced: true, trace: true },
    selectedRegion: { funcIndex: 0, start: 0, end: 4 },
    cfgFilter: "all",
    cfgCollapsed: false,
    optSort: "savings",
    optOnlyChanged: false,
    policyCapFilter: "all",
    artifacts: [],
    activeId: null,
    selectedFunction: 0,
  };
  const policyOut = renderBoth(renderPolicy, state);
  assert.match(policyOut.en, /lf-radar/);
  assert.match(policyOut.en, /lf-gates-svg/);
  const optOut = renderBoth(renderOptWaterfall, state);
  assert.match(optOut.en, /lf-svg-chart/);
  assert.match(optOut.en, /lf-gauge-svg/);
  assert.match(optOut.en, /data-action="open-cfg"/);
  const cfgOut = renderBoth(renderCfgHeatmap, state);
  assert.match(cfgOut.en, /lf-heat-cell/);
  assert.match(cfgOut.en, /data-action="cfg-select-region"/);
  const liveOut = renderBoth(renderLiveVerifier, state);
  assert.match(liveOut.en, /lf-timeline/);
  assert.match(liveOut.en, /lf-curve-svg/);
  assert.match(liveOut.en, /data-action="live-preset"/);
  assert.match(liveOut.en, /data-action="live-attack-sweep"/);
  assert.match(liveOut.en, /ADMIT/);
});

test("rebuilt showcase bundles build cleanly across all samples and feed all 14 views", async () => {
  const ctx = await context();
  const costTableText = await readFile(new URL("../fixtures/add/cost-table.json", import.meta.url), "utf8");
  for (const sampleId of SHOWCASE_SAMPLE_IDS) {
    const sample = ctx.samples.find((s) => s.id === sampleId);
    assert.ok(sample, `missing sample ${sampleId}`);
    const policy = JSON.parse(sample.policy_json);
    policy.trace = { ...(policy.trace ?? {}), enabled: true, mode: "digest", include_edges: true };
    const policyJson = JSON.stringify(policy);
    const govern = await ctx.client.govern(sample.wasm_base64, policyJson);
    assert.equal(govern.ok, true, `${sampleId} govern failed`);
    const verify = await ctx.client.verifyV2(govern.governed_base64, sample.wasm_base64, policyJson, govern.opt_witness);
    const origBytes = base64ToBytes(sample.wasm_base64);
    const mod = decodeModule(origBytes);
    const exports = mod.exports.filter((e) => e.kind === 0);
    const boundsByExport = [];
    for (const exportEntry of exports) {
      const params = (mod.types[mod.definedFunctions.find((f) => f.index === exportEntry.index)?.typeIndex]?.params ?? []).map((_, i) => [i, 0, 1024]);
      const bound = await ctx.client.boundV2(sample.wasm_base64, exportEntry.name, params);
      boundsByExport.push({ exportEntry, bound });
    }
    const bundle = await generateShowcaseFiles({
      sample,
      policy,
      govern,
      verify,
      boundsByExport,
      costTableText,
    });
    const manifestReport = classifyReport(new TextDecoder().decode(bundle.manifestBytes), "manifest.json");
    assert.equal(manifestReport.fatal, false, `${sampleId} manifest fatal`);
    assert.deepEqual(manifestReport.issues, [], `${sampleId} manifest issues`);
    for (const entry of bundle.entries) {
      if (entry.kind === "wasm" || entry.kind === "wasm-metered") continue;
      const rep = classifyReport(new TextDecoder().decode(entry.bytes), entry.file);
      assert.equal(rep.fatal, false, `${sampleId}/${entry.file} fatal: ${rep.error}`);
      assert.deepEqual(rep.issues, [], `${sampleId}/${entry.file} issues: ${JSON.stringify(rep.issues)}`);
      if (sampleId === "branch_loop_opt" && entry.kind === "instrument") {
        assert.equal(rep.json.plan.max_segment_cost, 67);
      }
    }
    if (sampleId === "branch_loop_opt") {
      const mMap = new Map((manifestReport.json.files ?? []).map((f) => [f.file, f.sha256]));
      const manifestText = new TextDecoder().decode(bundle.manifestBytes);
      const artifacts = [
        { id: "manifest", name: "manifest.json", type: "report", source: "fixture", sha256: "0".repeat(64), bytes: bundle.manifestBytes, rawText: manifestText, report: manifestReport, bundle: null, bundles: [] },
        ...bundle.entries.map((entry, idx) => {
          const sha = mMap.get(entry.file) ?? "a".repeat(64);
          if (entry.kind === "wasm" || entry.kind === "wasm-metered") {
            const m = decodeModule(entry.bytes);
            return {
              id: `w-${idx}`,
              name: entry.file,
              type: "wasm",
              source: "fixture",
              sha256: sha,
              bytes: entry.bytes,
              module: m,
              role: entry.kind === "wasm" ? "original" : "metered",
              bundle: "manifest",
              bundles: ["manifest"],
            };
          }
          const rawText = new TextDecoder().decode(entry.bytes);
          return {
            id: `r-${idx}`,
            name: entry.file,
            type: "report",
            source: "fixture",
            sha256: sha,
            bytes: entry.bytes,
            rawText,
            report: classifyReport(rawText, entry.file),
            bundle: "manifest",
            bundles: ["manifest"],
          };
        }),
      ];
      const origArt = artifacts.find((a) => a.role === "original");
      const live = liveState(ctx, "branch_loop_opt");
      const ws = {
        artifacts,
        activeId: origArt.id,
        selectedFunction: 1,
        selectedExport: null,
        instructionQuery: "",
        costQuery: "",
        compareLeft: null,
        compareRight: null,
        lang: "en",
        live,
        liveInput: null,
        liveOptions: { ...DEFAULT_LIVE_OPTIONS },
        liveBusy: false,
        liveError: "",
        liveTransport: "direct",
        liveBoundExport: "run",
        liveBoundMin: 0,
        liveBoundMax: 1024,
        liveAdmitBudget: 83080,
        liveCertTab: "cert",
        liveSweep: null,
        demoSamples: ctx.samples,
        cfgToggles: { worst: true, coalesced: true, trace: true },
        selectedRegion: null,
        cfgFilter: "all",
        cfgCollapsed: false,
        optSort: "savings",
        optOnlyChanged: false,
        policyCapFilter: "all",
        instrClassFilter: "all",
        costSort: "uses",
        boundSimParam: 256,
        selectedInstrIndex: 0,
        compareDiffOnly: false,
      };
      for (const lang of ["en", "zh"]) {
        ws.lang = lang;
        setLang(lang);
        for (const route of ROUTES) {
          ws.view = route.key;
          startKeyTracking();
          const html = renderView(ws);
          const missing = stopKeyTracking();
          assert.deepEqual(missing, [], `${lang}/${route.key} untranslated: ${missing}`);
          assert.ok(html.length > 1000, `${lang}/${route.key} short output`);
          assert.ok(!/undefined/.test(html.replace(/data-[a-z-]+="[^"]*"/g, "")), `${lang}/${route.key} leaked undefined`);
        }
      }
    }
  }
});
