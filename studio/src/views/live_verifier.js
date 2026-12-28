// View 14 — Live in-browser zero-upload governance, attack sweep & WCET workbench.

import { esc, fmtBytes, fmtInt, shortSha } from "../format.js";
import { getLang, hasKey, t } from "../i18n.js";
import { badge, card, chip, kvList, metric, notice, pageHead, table } from "./shared.js";
import { TAMPER_ATTACKS } from "../web-core-client.js";
import { num } from "./live_state.js";
import { boundCurveSvg, copyPill, pipelineTimelineSvg, ringGauge, shaDiffHtml } from "./viz.js";

export const DEFAULT_LIVE_OPTIONS = {
  fuel: 1000000,
  maxSegmentCost: 8,
  coalesce: true,
  slack: 16,
  maxDepth: 256,
  elideLeaf: true,
  maxPages: 64,
  canonicalNan: true,
  trace: false,
};

export function buildLivePolicy(options = {}) {
  const o = { ...DEFAULT_LIVE_OPTIONS, ...options };
  return {
    schema_version: "policy-v1",
    fuel: { enforcement: "strict", start_fuel: num(o.fuel, 1000000), max_segment_cost: num(o.maxSegmentCost, 8) },
    memory_quota: { max_pages: num(o.maxPages, 64), on_exceed: "trap_status", enforce_static_initial: true },
    table_quota: { max_elems: 1024, on_exceed: "trap_status" },
    stack_depth: { mode: "unit_depth", max_limit: num(o.maxDepth, 256), elide_leaf: Boolean(o.elideLeaf) },
    determinism: {
      canonicalize_nan: Boolean(o.canonicalNan),
      reject_nondet_imports: true,
      reject_mutable_imported_globals: true,
      forbid_floats: false,
    },
    capability: {
      allow_modules: [],
      deny_modules: [],
      deny_patterns: [],
      max_imported_functions: 1024,
      forbid_start_function: false,
      forbid_mutable_imported_globals: true,
    },
    opt: o.coalesce
      ? {
          coalesce: true,
          max_coalesce_slack: num(o.slack, 16),
          loop_consolidate: true,
          leaf_stack_elision: Boolean(o.elideLeaf),
          nan_lattice_elision: true,
        }
      : null,
    trace: { enabled: Boolean(o.trace), mode: "digest", include_edges: true },
  };
}

export function optionsFromPolicy(policy) {
  const p = policy ?? {};
  return {
    fuel: num(p.fuel?.start_fuel, DEFAULT_LIVE_OPTIONS.fuel),
    maxSegmentCost: num(p.fuel?.max_segment_cost, DEFAULT_LIVE_OPTIONS.maxSegmentCost),
    coalesce: Boolean(p.opt?.coalesce),
    slack: num(p.opt?.max_coalesce_slack, DEFAULT_LIVE_OPTIONS.slack),
    maxDepth: num(p.stack_depth?.max_limit, DEFAULT_LIVE_OPTIONS.maxDepth),
    elideLeaf: Boolean(p.stack_depth?.elide_leaf),
    maxPages: num(p.memory_quota?.max_pages, DEFAULT_LIVE_OPTIONS.maxPages),
    canonicalNan: Boolean(p.determinism?.canonicalize_nan),
    trace: Boolean(p.trace?.enabled),
  };
}

function shell(title, description, body, chips = "", actions = "") {
  return `<div class="view-inner">${pageHead({ title, description, chips, actions })}${body}</div>`;
}

function lockIcon() {
  return `<svg class="lf-lock" viewBox="0 0 24 24" aria-hidden="true"><rect x="5" y="10" width="14" height="10" rx="2.4"/><path d="M8.4 10V7.6A3.6 3.6 0 0 1 12 4a3.6 3.6 0 0 1 3.6 3.6V10"/><path d="M12 14v2.4"/></svg>`;
}

function zeroBadge() {
  return `<span class="lf-zero-badge">${lockIcon()}<span><strong>${esc(t("live.zeroUpload"))}</strong><em>${esc(t("live.zeroUploadDetail"))}</em></span></span>`;
}

function numField(id, label, value, { min = 0, step = 1 } = {}) {
  return `<label class="lf-field" for="live-${id}"><span>${esc(label)}</span><input id="live-${id}" type="number" min="${min}" step="${step}" value="${esc(String(value))}" /></label>`;
}

function checkField(id, label, checked) {
  return `<label class="lf-field lf-check" for="live-${id}"><input id="live-${id}" type="checkbox"${checked ? " checked" : ""} /><span>${esc(label)}</span></label>`;
}

function selectField(id, label, value, choices) {
  return `<label class="lf-field" for="live-${id}"><span>${esc(label)}</span><select id="live-${id}">${choices
    .map(([v, text]) => `<option value="${v}"${Number(value) === Number(v) ? " selected" : ""}>${esc(text)}</option>`)
    .join("")}</select></label>`;
}

function controls(options) {
  return `<div class="lf-policy-grid">
    ${numField("fuel", t("live.field.fuel"), options.fuel, { min: 0, step: 1000 })}
    ${numField("segment", t("live.field.segment"), options.maxSegmentCost, { min: 0 })}
    ${checkField("coalesce", t("live.field.coalesce"), options.coalesce)}
    ${selectField("slack", t("live.field.slack"), options.slack, [
      [0, t("live.option.slack0")],
      [16, t("live.option.slack16")],
    ])}
    ${numField("depth", t("live.field.depth"), options.maxDepth, { min: 1 })}
    ${checkField("elide", t("live.field.elideLeaf"), options.elideLeaf)}
    ${numField("pages", t("live.field.pages"), options.maxPages, { min: 0 })}
    ${checkField("nan", t("live.field.nan"), options.canonicalNan)}
    ${checkField("trace", t("live.field.trace"), options.trace)}
  </div>`;
}

function inputCard(state) {
  const demos = state.demoSamples;
  const activeSample = state.live?.sampleId ?? null;
  const demoButtons = demos
    ? demos
        .map(
          (s) =>
            `<button class="lf-demo${activeSample === s.id ? " is-active" : ""}" type="button" data-action="live-sample" data-sample-id="${esc(s.id)}">
              <strong>${esc(t(`live.demo.${s.id}`))}</strong>
              <span>${esc(t(`live.demo.${s.id}.detail`))}</span>
            </button>`,
        )
        .join("")
    : `<span class="muted small">${esc(state.demoLoading ? t("live.demoLoading") : t("live.demoUnavailable"))}</span>`;
  return card({
    title: t("live.inputTitle"),
    span: 7,
    body: `<div class="lf-demo-grid">${demoButtons}</div>
    <div class="lf-dropzone lf-dropzone-compact" style="margin-top:12px" data-live-drop tabindex="0" role="button" aria-label="${esc(t("live.dropHere"))}">
      <strong>${esc(t("live.dropHere"))}</strong>
      <span>${esc(t("live.dropBody"))}</span>
    </div>
    <div class="lf-dropzone-actions">
      <button class="btn btn-sm btn-primary" type="button" data-action="live-open">${esc(t("live.chooseFile"))}</button>
      <input id="live-file-input" type="file" accept=".wasm,application/wasm" hidden />
    </div>`,
  });
}

function policyCard(options, busy, ready) {
  const presets = ["balanced", "exact", "strict", "trace"]
    .map((p) => `<button type="button" class="lf-pill" data-action="live-preset" data-preset="${p}"${busy ? " disabled" : ""}>${esc(t(`live.preset.${p}`))}</button>`)
    .join("");
  return card({
    title: t("live.policyTitle"),
    span: 5,
    actions: `<div class="lf-pill-bar">${presets}</div>`,
    body: `${controls(options)}
      <div class="lf-action-bar">
        <button class="btn btn-primary" data-action="live-govern"${busy ? " disabled" : ""}>${esc(t("live.govern"))}</button>
        <button class="btn" data-action="live-reset"${ready && !busy ? "" : " disabled"}>${esc(t("live.reset"))}</button>
        ${ready ? `<button class="btn" data-action="live-download-wasm">${esc(t("live.downloadGov"))}</button>` : ""}
      </div>`,
  });
}

function latencyTone(ms) {
  return num(ms) > 0 && num(ms) <= 80 ? "ok" : "warn";
}

function statusCard(state) {
  const live = state.live;
  if (state.liveBusy) {
    return card({
      title: t("live.statusTitle"),
      span: 12,
      body: notice("warn", t("live.running"), esc(t("live.runningBody"))),
    });
  }
  if (state.liveError) {
    return card({
      title: t("live.statusTitle"),
      span: 12,
      body: notice("bad", t("live.statusError"), esc(state.liveError)),
    });
  }
  if (!live || live.status !== "ready") {
    return card({
      title: t("live.statusTitle"),
      span: 12,
      body: `<div class="lf-inline-idle"><span class="badge">${esc(t("live.statusIdle"))}</span><span class="muted small">${esc(t("live.statusIdleBody"))}</span></div>`,
    });
  }
  const elapsed = live.elapsed ?? {};
  const verify = live.verify ?? {};
  const total = num(elapsed.total);
  const b6 = total > 0 && total <= 80
    ? badge("ok", t("live.withinTarget", { target: 80 }))
    : badge("warn", t("live.overTarget", { target: 80 }));
  const cells = [
    [t("live.governMs"), `${num(elapsed.govern).toFixed(2)} ms`],
    [t("live.verifyMs"), `${num(elapsed.verify).toFixed(2)} ms`],
    [t("live.boundMs"), `${num(elapsed.bound).toFixed(2)} ms`],
    [t("live.totalMs"), `${total.toFixed(2)} ms`],
  ];
  const verdict = verify.ok
    ? badge("ok", t("live.verifyOk"))
    : badge("bad", t("live.verifyFail", { n: (verify.violations ?? []).length }));
  const ratio = live.originalBytes > 0 ? (live.governedBytes / live.originalBytes).toFixed(2) : "—";
  const rows = kvList([
    [t("live.name"), `<span class="mono break">${esc(live.name ?? "—")}</span> · <span class="mono faint">${esc(live.source ?? "—")} (${esc(state.liveTransport ?? "—")})</span>`],
    [t("live.functionsChecked"), `<span class="mono">${esc(fmtInt(verify.functions_checked))} · ${esc(t("live.chargePoints"))} ${esc(fmtInt(verify.charge_points))}</span>`],
    [t("live.level"), `<span class="mono">${esc(verify.level ?? "—")}</span>`],
    [t("live.erasedSha"), copyPill(shortSha(verify.erased_sha256, 24), verify.erased_sha256 ?? "")],
    [t("live.inputBytes"), `<span class="mono">${esc(fmtBytes(live.originalBytes))} → ${esc(fmtBytes(live.governedBytes))} (${ratio}×)</span>`],
  ]);
  return card({
    title: t("live.statusTitle"),
    span: 12,
    actions: `${verdict}<span class="lf-latency" data-tone="${latencyTone(total)}">${b6}</span>`,
    body: `${pipelineTimelineSvg({ governMs: elapsed.govern, verifyMs: elapsed.verify, boundMs: elapsed.bound, slaMs: 80 })}
      <div class="metrics metrics-4" style="margin:10px 0 12px">${cells
        .map(([label, value]) => metric({ label, value: `<span class="mono">${esc(value)}</span>` }))
        .join("")}</div>
      ${rows}`,
  });
}

function attackCard(state) {
  const ready = state.live?.status === "ready" && !state.liveBusy;
  const activeAttack = state.live?.tampered?.attackId ?? null;
  const buttons = TAMPER_ATTACKS.map(
    (attack) => `<button class="lf-attack${activeAttack === attack.id ? " is-active" : ""}" type="button" data-action="live-attack" data-attack="${esc(attack.id)}"${ready ? "" : " disabled"}>
      <span class="lf-attack-name">${esc(t(attack.labelKey))}</span>
      <span class="lf-attack-code">${esc(attack.code)}</span>
      <span class="lf-attack-detail">${esc(t(attack.detailKey))}</span>
    </button>`,
  ).join("");
  const sweep = state.liveSweep;
  const sweepRows = Array.isArray(sweep)
    ? `<div style="margin-top:12px">${table(
        [
          { label: t("common.name") },
          { label: t("live.assertedCode") },
          { label: t("live.violationCode") },
          { label: t("common.status") },
          { label: "ms", num: true },
        ],
        sweep.map((r) => [
          `<button type="button" class="link-btn" data-action="live-attack" data-attack="${esc(r.id)}">${esc(t(`live.attack.${r.id}`))}</button>`,
          `<span class="mono">${esc(r.expectedCode)}</span>`,
          r.codes.map((c) => badge("bad", c)).join(" ") || `<span class="faint">—</span>`,
          r.caught ? badge("ok", t("common.pass")) : badge("bad", t("common.fail")),
          `<span class="mono">${esc(num(r.elapsedMs).toFixed(2))}</span>`,
        ]),
      )}</div>`
    : "";
  const sweepSummary = Array.isArray(sweep)
    ? badge("ok", t("live.sweepSummary", {
        caught: sweep.filter((r) => r.caught).length,
        total: sweep.length,
        ms: sweep.reduce((s, r) => s + num(r.elapsedMs), 0).toFixed(1),
      }))
    : "";
  return card({
    title: t("live.attackTitle"),
    actions: `${sweepSummary}<button type="button" class="btn btn-sm btn-sakura" data-action="live-attack-sweep"${ready ? "" : " disabled"}>${esc(t("live.attackSweep"))}</button>`,
    span: 12,
    body: `<div class="lf-attack-grid">${buttons}</div>${sweepRows}`,
  });
}

function tcbAlert(live) {
  const tampered = live?.tampered;
  if (!tampered) return "";
  const violations = tampered.verify?.violations ?? [];
  const codes = [...new Set(violations.map((v) => v.code))];
  const rows = violations.map((v) => [
    badge("bad", v.code),
    `<span class="small">${esc(hasKey(`violation.${v.code}`) ? t(`violation.${v.code}`) : v.name ?? "")}</span>`,
    `<span class="mono">${esc(fmtInt(v.func_index))}</span>`,
    `<span class="mono">${esc(fmtInt(v.instr_offset))}</span>`,
    `<span class="small break">${esc(
      hasKey(`violation.${v.code}.detail`)
        ? t(`violation.${v.code}.detail`)
        : v.detail ?? "",
    )}</span>`,
  ]);
  const sha = tampered.verify?.erased_sha256 ?? "";
  const cleanSha = live.verify?.erased_sha256 ?? "";
  return `<div class="lf-tcb-alert" role="alert">
    <div class="lf-tcb-head"><span class="lf-tcb-dot" aria-hidden="true"></span>${esc(t("live.tcbAlert"))}</div>
    <p class="lf-tcb-lead">${esc(t("live.tcbLead", { attack: t(`live.attack.${tampered.attackId}`), expected: tampered.expectedCode ?? "—" }))}</p>
    <div class="lf-tcb-codes">${codes.map((code) => badge("bad", code)).join("")}</div>
    <div class="lf-tcb-grid">
      <div><span class="label">${esc(t("live.attackLatency"))}</span><strong class="mono">${esc(num(tampered.elapsedMs).toFixed(2))} ms</strong></div>
      <div><span class="label">${esc(t("live.violations"))}</span><strong class="mono">${esc(fmtInt(violations.length))}</strong></div>
      <div><span class="label">${esc(t("live.assertedCode"))}</span><strong class="mono">${esc(tampered.expectedCode ?? "—")}</strong></div>
    </div>
    ${table(
      [
        { label: t("live.violationCode") },
        { label: t("common.name") },
        { label: t("live.funcIndex"), num: true },
        { label: t("live.instrOffset"), num: true },
        { label: t("live.detail") },
      ],
      rows,
      { empty: t("live.noViolations") },
    )}
    <div class="lf-tcb-sha">
      <div><span class="label">${esc(t("live.cleanErasedSha"))}</span><span class="mono break">${esc(shortSha(cleanSha, 28))}</span></div>
      <div><span class="label">${esc(t("live.tamperedErasedSha"))}</span><span class="mono break lf-mismatch">${shaDiffHtml(cleanSha, sha)}</span></div>
    </div>
  </div>`;
}

function boundCard(state, live) {
  const bound = live?.bound;
  const exports = live?.module?.exports?.filter((e) => e.kind === 0) ?? [];
  const selectedExport = state.liveBoundExport ?? bound?.export ?? exports[0]?.name ?? "";
  const bMin = state.liveBoundMin ?? 0;
  const bMax = state.liveBoundMax ?? 1024;
  const budget = num(state.liveAdmitBudget, 15000);

  const controlsBar = live?.module && exports.length > 0
    ? `<div class="lf-bound-bar">
        <select id="live-bound-export" aria-label="${esc(t("live.boundExport"))}">
          ${exports.map((e) => `<option value="${esc(e.name)}"${e.name === selectedExport ? " selected" : ""}>${esc(e.name)} (#${e.index})</option>`).join("")}
        </select>
        <label class="lf-mini-field"><span>${esc(t("live.domainMin"))}</span><input id="live-bound-min" type="number" value="${esc(String(bMin))}" /></label>
        <label class="lf-mini-field"><span>${esc(t("live.domainMax"))}</span><input id="live-bound-max" type="number" value="${esc(String(bMax))}" /></label>
        <button type="button" class="btn btn-sm" data-action="live-rebound">${esc(t("live.rebound"))}</button>
      </div>`
    : "";

  if (!bound || bound.ok === false) {
    return card({
      title: t("live.boundTitle"),
      span: 6,
      body: `${controlsBar}<div class="muted small" style="margin-top:8px">${esc(bound?.error ?? t("live.noBoundBody"))}</div>`,
    });
  }
  const status = bound.status === "bounded" ? badge("ok", t("live.boundBounded")) : badge("warn", t("live.boundUnbounded"));
  const toBig = (v, fb = 0n) => {
    if (typeof v === "bigint") return v;
    if (typeof v === "number" && Number.isSafeInteger(v)) return BigInt(v);
    if (typeof v === "number" && Number.isFinite(v)) return BigInt(Math.trunc(v));
    if (typeof v === "string" && /^-?\d+$/.test(v.trim())) return BigInt(v.trim());
    return fb;
  };
  const upperRaw = bound.fuel_upper ?? 0;
  const upperBig = toBig(upperRaw, 0n);
  const budgetBig = toBig(budget, 0n);
  const depthLimit = toBig(state.liveOptions?.maxDepth ?? DEFAULT_LIVE_OPTIONS.maxDepth, 256n);
  const pagesLimit = toBig(state.liveOptions?.maxPages ?? DEFAULT_LIVE_OPTIONS.maxPages, 64n);
  const depthOk = bound.max_depth === undefined || bound.max_depth === null || toBig(bound.max_depth, 0n) <= depthLimit;
  const pagesOk = bound.max_mem_pages === undefined || bound.max_mem_pages === null || toBig(bound.max_mem_pages, 0n) <= pagesLimit;
  const fuelOk = budgetBig >= upperBig;
  const admitOk = bound.status === "bounded" && fuelOk && depthOk && pagesOk;
  const admitBadge = bound.status === "bounded"
    ? badge(admitOk ? "ok" : "bad", t(admitOk ? "live.admitPass" : "live.admitReject"))
    : badge("bad", t("live.admitReject"));
  const upper = num(upperRaw, 0);
  const curve = bound.fuel_poly
    ? boundCurveSvg({ expr: bound.fuel_poly, min: bMin, max: bMax, upper, budget: bound.status === "bounded" ? num(budget, 0) : null })
    : "";
  const rows = [
    [t("live.boundExport"), `<span class="mono">${esc(bound.export ?? "—")}</span> · ${status}`],
    [t("live.fuelPoly"), bound.fuel_poly ? `<span class="mono break">${esc(bound.fuel_poly)}</span>` : `<span class="faint">—</span>`],
    [t("live.fuelUpper"), `<span class="mono">${esc(fmtInt(bound.fuel_upper))}</span>`],
    [t("live.maxDepth"), `<span class="mono">${esc(fmtInt(bound.max_depth))}</span> · ${esc(t("live.maxMem"))} <span class="mono">${esc(fmtInt(bound.max_mem_pages))}</span>`],
    [t("live.params"), `<span class="mono">${esc((bound.param_constraints ?? []).map((p) => `p${num(p.param)}∈[${num(p.min)},${num(p.max)}]`).join(" "))}</span>`],
    [t("live.loopProofs"), `<span class="mono">${esc(fmtInt((bound.loop_proofs ?? []).length))}</span>`],
  ];
  const explanation = bound.explanation
    ? notice("warn", bound.explanation.reason_code ?? t("live.boundUnbounded"), esc(`${bound.explanation.detail ?? ""}${bound.explanation.suggestion ? ` — ${bound.explanation.suggestion}` : ""}`))
    : "";
  return card({
    title: t("live.boundTitle"),
    actions: admitBadge,
    span: 6,
    body: `${controlsBar}
      <div class="lf-admit-row">
        <label class="lf-mini-field"><span>${esc(t("live.admitBudget"))}</span><input id="live-admit-budget" type="number" min="0" value="${esc(String(budget))}" /></label>
        <span class="mono small muted">${esc(fmtInt(budgetBig))} ${fuelOk ? "≥" : "<"} ${esc(fmtInt(upperBig))}${!depthOk ? ` · depth>${esc(fmtInt(depthLimit))}` : ""}${!pagesOk ? ` · pages>${esc(fmtInt(pagesLimit))}` : ""}</span>
      </div>
      ${curve ? `<div style="margin:8px 0">${curve}</div>` : ""}
      ${kvList(rows)}${explanation}`,
  });
}

function statsCard(live) {
  if (!live?.stats) {
    return card({
      title: t("live.statsTitle"),
      span: 6,
      body: `<div class="muted small">${esc(t("live.noStatsBody"))}</div>`,
    });
  }
  const s = live.stats;
  const orig = num(s.orig_charge_points);
  const opt = num(s.opt_charge_points);
  const saved = orig > 0 ? Math.max(0, ((orig - opt) / orig) * 100) : 0;
  const ratio = live.originalBytes > 0 ? (live.governedBytes / live.originalBytes).toFixed(2) : "—";
  return card({
    title: t("live.statsTitle"),
    actions: saved > 0 ? badge("ok", `-${saved.toFixed(1)}%`) : "",
    span: 6,
    body: `<div class="lf-wf-split" style="margin-bottom:12px">
        ${ringGauge({ pct: saved, valueText: `${saved.toFixed(0)}%`, label: t("policy.stat.optPoints"), tone: saved > 0 ? "ok" : "accent", size: 78 })}
        <div class="metrics" style="flex:1">
          ${metric({ label: t("policy.stat.origPoints"), value: `<span class="mono">${esc(fmtInt(orig))}</span>` })}
          ${metric({ label: t("policy.stat.optPoints"), value: `<span class="mono">${esc(fmtInt(opt))}</span>` })}
          ${metric({ label: t("common.growth"), value: `<span class="mono">${esc(ratio)}×</span>` })}
        </div>
      </div>
      ${kvList([
        [t("policy.stat.regions"), `<span class="mono">${esc(fmtInt(s.coalesced_regions))}</span>`],
        [t("policy.stat.nanInserts"), `<span class="mono">${esc(fmtInt(s.nan_inserts))} / -${esc(fmtInt(s.elided_nan_sites))}</span>`],
        [t("policy.stat.memRewrites"), `<span class="mono">${esc(fmtInt(s.mem_rewrites))}</span>`],
        [t("policy.stat.stackGuarded"), `<span class="mono">${esc(fmtInt(s.stack_guarded))} / -${esc(fmtInt(s.elided_leaf_funcs))}</span>`],
      ])}`,
  });
}

function certCard(state, live) {
  const cert = live?.cert;
  const witness = live?.witness;
  const tab = state.liveCertTab || "cert";
  const activeJson = tab === "witness"
    ? (witness ? JSON.stringify(witness, null, 2) : "")
    : tab === "policy"
      ? (live?.policy ? JSON.stringify(live.policy, null, 2) : "")
      : (cert ? JSON.stringify(cert, null, 2) : "");
  const tabs = cert
    ? `<div class="lf-pill-bar">
        ${[
          ["cert", t("live.tabCert")],
          ["witness", t("live.tabWitness")],
          ["policy", t("live.tabPolicy")],
        ]
          .map(([k, lbl]) => `<button type="button" class="lf-pill${tab === k ? " is-active" : ""}" data-action="live-cert-tab" data-tab="${k}">${esc(lbl)}</button>`)
          .join("")}
      </div>`
    : "";
  return card({
    title: t("live.certTitle"),
    actions: tabs,
    span: 12,
    body: cert
      ? `<div class="lf-json-head">
          <span class="mono small">${esc(t("live.certVersion", { version: cert.schema_version ?? "—" }))}</span>
          <div class="page-actions">
            <button class="btn btn-sm" data-action="copy-json" data-copy-target="live-cert-json">${esc(t("live.copyJson"))}</button>
            <button class="btn btn-sm" data-action="live-download-json">${esc(t("live.downloadJson"))}</button>
          </div>
        </div>
        <pre id="live-cert-json" class="lf-json">${esc(activeJson)}</pre>`
      : `<div class="muted small">${esc(t("live.noCertBody"))}</div>`,
  });
}

export function renderLiveVerifier(state) {
  const options = { ...DEFAULT_LIVE_OPTIONS, ...(state.liveOptions ?? {}) };
  const live = state.live;
  const chips = [
    zeroBadge(),
    live?.status === "ready" ? badge(live.tampered ? "bad" : "ok", t(live.tampered ? "live.tamperedBadge" : "live.cleanBadge")) : chip("missing", t("live.statusIdleChip")),
  ].join("");
  const body = `<div class="grid">
    ${tcbAlert(live)}
    <div class="span-7">${inputCard(state)}</div>
    <div class="span-5">${policyCard(options, Boolean(state.liveBusy), live?.status === "ready")}</div>
    <div class="span-12">${statusCard(state)}</div>
    <div class="span-12">${attackCard(state)}</div>
    <div class="span-6">${boundCard(state, live)}</div>
    <div class="span-6">${statsCard(live)}</div>
    <div class="span-12">${certCard(state, live)}</div>
  </div>`;
  return shell(t("route.live"), t("live.description"), body, chips);
}
