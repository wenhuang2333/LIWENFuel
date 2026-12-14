// View 14 — Live in-browser zero-upload verifier.
//
// The UI is a thin shell around `WebCoreClient`: the MoonBit core runs in a
// module Web Worker, reads Base64/JSON, and returns JSON. Nothing is uploaded.

import { esc, fmtBytes, fmtInt, shortSha } from "../format.js";
import { getLang, hasKey, t } from "../i18n.js";
import { badge, card, chip, kvList, metric, notice, pageHead, table } from "./shared.js";
import { TAMPER_ATTACKS } from "../web-core-client.js";
import { num } from "./live_state.js";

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
  const demoButtons = demos
    ? demos
        .map(
          (s) =>
            `<button class="lf-demo" type="button" data-action="live-sample" data-sample-id="${esc(s.id)}">
              <strong>${esc(t(`live.demo.${s.id}`))}</strong>
              <span>${esc(t(`live.demo.${s.id}.detail`))}</span>
            </button>`,
        )
        .join("")
    : `<span class="muted small">${esc(state.demoLoading ? t("live.demoLoading") : t("live.demoUnavailable"))}</span>`;
  return card({
    title: t("live.inputTitle"),
    subtitle: t("live.inputSub"),
    span: 7,
    body: `<div class="lf-dropzone" data-live-drop tabindex="0" role="button" aria-label="${esc(t("live.chooseFile"))}">
      <svg viewBox="0 0 48 48" aria-hidden="true" class="lf-drop-icon"><path class="sheet" d="M13 5h14l8 8v26a2 2 0 0 1-2 2H15a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2Z"/><path class="fold" d="M27 5v8h8"/><path class="arrow" d="M24 20v12m-5-5 5 5 5-5"/></svg>
      <strong>${esc(t("live.dropHere"))}</strong>
      <span>${esc(t("live.dropBody"))}</span>
      <button class="btn btn-primary" type="button" data-action="live-open">${esc(t("live.chooseFile"))}</button>
      <input id="live-file-input" type="file" accept=".wasm,application/wasm" hidden />
    </div>
    <div class="lf-demo-label">${esc(t("live.demoTitle"))}</div>
    <div class="lf-demo-grid">${demoButtons}</div>`,
  });
}

function policyCard(options, busy, ready) {
  return card({
    title: t("live.policyTitle"),
    subtitle: t("live.policySub"),
    span: 5,
    body: `${controls(options)}
      <div class="lf-action-bar">
        <button class="btn btn-primary" data-action="live-govern"${busy ? " disabled" : ""}>${esc(t("live.govern"))}</button>
        <button class="btn" data-action="live-reset"${ready && !busy ? "" : " disabled"}>${esc(t("live.reset"))}</button>
      </div>
      <p class="small muted">${esc(t("live.policyNote"))}</p>`,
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
      subtitle: t("live.statusSub"),
      span: 12,
      body: notice("warn", t("live.running"), esc(t("live.runningBody"))),
    });
  }
  if (state.liveError) {
    return card({
      title: t("live.statusTitle"),
      subtitle: t("live.statusSub"),
      span: 12,
      body: notice("bad", t("live.statusError"), esc(state.liveError)),
    });
  }
  if (!live || live.status !== "ready") {
    return card({
      title: t("live.statusTitle"),
      subtitle: t("live.statusSub"),
      span: 12,
      body: notice("warn", t("live.statusIdle"), esc(t("live.statusIdleBody"))),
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
  const rows = kvList([
    [t("live.source"), `<span class="mono">${esc(live.source ?? "—")}</span>`],
    [t("live.name"), `<span class="mono break">${esc(live.name ?? "—")}</span>`],
    [t("live.transport"), `<span class="mono">${esc(state.liveTransport ?? "—")}</span>`],
    [t("live.functionsChecked"), `<span class="mono">${esc(fmtInt(verify.functions_checked))}</span>`],
    [t("live.chargePoints"), `<span class="mono">${esc(fmtInt(verify.charge_points))}</span>`],
    [t("live.level"), `<span class="mono">${esc(verify.level ?? "—")}</span>`],
    [t("live.erasedSha"), `<span class="mono break">${esc(shortSha(verify.erased_sha256, 24))}</span>`],
    [t("live.inputBytes"), `<span class="mono">${esc(fmtBytes(live.originalBytes))}</span>`],
    [t("live.outputBytes"), `<span class="mono">${esc(fmtBytes(live.governedBytes))}</span>`],
  ]);
  return card({
    title: t("live.statusTitle"),
    subtitle: t("live.statusSub"),
    span: 12,
    actions: `${verdict}<span class="lf-latency" data-tone="${latencyTone(total)}">${b6}</span>`,
    body: `<div class="metrics metrics-4">${cells
      .map(([label, value]) => metric({ label, value: `<span class="mono">${esc(value)}</span>` }))
      .join("")}</div>${rows}`,
  });
}

function attackCard(state) {
  const ready = state.live?.status === "ready" && !state.liveBusy;
  const buttons = TAMPER_ATTACKS.map(
    (attack) => `<button class="lf-attack" type="button" data-action="live-attack" data-attack="${esc(attack.id)}"${ready ? "" : " disabled"}>
      <span class="lf-attack-name">${esc(t(attack.labelKey))}</span>
      <span class="lf-attack-code">${esc(attack.code)}</span>
      <span class="lf-attack-detail">${esc(t(attack.detailKey))}</span>
    </button>`,
  ).join("");
  return card({
    title: t("live.attackTitle"),
    subtitle: t("live.attackSub"),
    span: 12,
    body: `<div class="lf-attack-grid">${buttons}</div>
      <p class="small muted">${esc(t("live.attackHint"))}</p>`,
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
        : getLang() === "zh"
          ? v.detail ?? ""
          : "",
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
      <div><span class="label">${esc(t("live.tamperedErasedSha"))}</span><span class="mono break lf-mismatch">${esc(shortSha(sha, 28))}</span></div>
    </div>
  </div>`;
}

function boundCard(live) {
  const bound = live?.bound;
  if (!bound || bound.ok === false) {
    return card({
      title: t("live.boundTitle"),
      subtitle: t("live.boundSub"),
      span: 6,
      body: notice("warn", t("live.noBound"), esc(bound?.error ?? t("live.noBoundBody"))),
    });
  }
  const status = bound.status === "bounded" ? badge("ok", t("live.boundBounded")) : badge("warn", t("live.boundUnbounded"));
  const rows = [
    [t("live.boundExport"), `<span class="mono">${esc(bound.export ?? "—")}</span>`],
    [t("live.boundStatus"), status],
    [t("live.fuelPoly"), bound.fuel_poly ? `<span class="mono break">${esc(bound.fuel_poly)}</span>` : `<span class="faint">—</span>`],
    [t("live.fuelUpper"), `<span class="mono">${esc(fmtInt(bound.fuel_upper))}</span>`],
    [t("live.maxDepth"), `<span class="mono">${esc(fmtInt(bound.max_depth))}</span>`],
    [t("live.maxMem"), `<span class="mono">${esc(fmtInt(bound.max_mem_pages))}</span>`],
    [t("live.params"), `<span class="mono">${esc((bound.param_constraints ?? []).map((p) => `p${num(p.param)}∈[${num(p.min)},${num(p.max)}]`).join(" "))}</span>`],
    [t("live.loopProofs"), `<span class="mono">${esc(fmtInt((bound.loop_proofs ?? []).length))}</span>`],
  ];
  const explanation = bound.explanation
    ? notice("warn", bound.explanation.reason_code ?? t("live.boundUnbounded"), esc(`${bound.explanation.detail ?? ""}${bound.explanation.suggestion ? ` — ${bound.explanation.suggestion}` : ""}`))
    : "";
  return card({
    title: t("live.boundTitle"),
    subtitle: t("live.boundSub"),
    span: 6,
    body: `${kvList(rows)}${explanation}`,
  });
}

function certCard(live) {
  const cert = live?.cert;
  const witness = live?.witness;
  const certJson = cert ? JSON.stringify(cert, null, 2) : "";
  const witnessJson = witness ? JSON.stringify(witness, null, 2) : "";
  return card({
    title: t("live.certTitle"),
    subtitle: t("live.certSub"),
    span: 12,
    body: cert
      ? `<div class="lf-json-head">
          <span class="mono small">${esc(t("live.certVersion", { version: cert.schema_version ?? "—" }))}</span>
          <button class="btn btn-sm" data-action="copy-json" data-copy-target="live-cert-json">${esc(t("live.copyJson"))}</button>
        </div>
        <pre id="live-cert-json" class="lf-json">${esc(certJson)}</pre>
        <details><summary>${esc(t("live.witnessTitle"))}</summary><pre id="live-witness-json" class="lf-json">${esc(witnessJson)}</pre></details>`
      : notice("warn", t("live.noCert"), esc(t("live.noCertBody"))),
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
    <div class="span-6">${boundCard(live)}</div>
    <div class="span-6">${live?.stats ? card({
      title: t("live.statsTitle"),
      subtitle: t("live.statsSub"),
      span: 6,
      body: kvList([
        [t("policy.stat.origPoints"), `<span class="mono">${esc(fmtInt(live.stats.orig_charge_points))}</span>`],
        [t("policy.stat.optPoints"), `<span class="mono">${esc(fmtInt(live.stats.opt_charge_points))}</span>`],
        [t("policy.stat.regions"), `<span class="mono">${esc(fmtInt(live.stats.coalesced_regions))}</span>`],
        [t("policy.stat.nanInserts"), `<span class="mono">${esc(fmtInt(live.stats.nan_inserts))}</span>`],
        [t("policy.stat.memRewrites"), `<span class="mono">${esc(fmtInt(live.stats.mem_rewrites))}</span>`],
        [t("policy.stat.stackGuarded"), `<span class="mono">${esc(fmtInt(live.stats.stack_guarded))}</span>`],
      ]),
    }) : card({
      title: t("live.statsTitle"),
      subtitle: t("live.statsSub"),
      span: 6,
      body: notice("warn", t("live.noStats"), esc(t("live.noStatsBody"))),
    })}</div>
    <div class="span-12">${certCard(live)}</div>
  </div>`;
  return shell(t("route.live"), t("live.description"), body, chips);
}
