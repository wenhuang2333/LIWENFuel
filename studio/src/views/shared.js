// Shared rendering helpers for the Studio views.

import { esc } from "../format.js";
import { getLang, t } from "../i18n.js";

const PROV = {
  measured: { labelKey: "prov.measured", detailKey: "prov.measured.detail", tone: "measured" },
  decoded: { labelKey: "prov.decoded", detailKey: "prov.decoded.detail", tone: "decoded" },
  missing: { labelKey: "prov.missing", detailKey: "prov.missing.detail", tone: "missing" },
  notExecuted: { labelKey: "prov.notExecuted", detailKey: "prov.notExecuted.detail", tone: "not-executed" },
  unsupported: { labelKey: "prov.unsupported", detailKey: "prov.unsupported.detail", tone: "unsupported" },
  notComparable: { labelKey: "prov.notComparable", detailKey: "prov.notComparable.detail", tone: "not-comparable" },
  fixture: { labelKey: "prov.fixture", detailKey: "prov.fixture.detail", tone: "fixture" },
  bad: { labelKey: "prov.bad", detailKey: "prov.bad.detail", tone: "bad" },
  ok: { labelKey: "prov.ok", detailKey: "prov.ok.detail", tone: "measured" },
  structural: { labelKey: "prov.structural", detailKey: "prov.structural.detail", tone: "decoded" },
};

export function chip(key, labelOverride = null, title = null) {
  const p = PROV[key] ?? PROV.missing;
  const classes = p.tone === "measured" ? "measured" : p.tone;
  return `<span class="chip chip-${classes}" title="${esc(title ?? t(p.detailKey))}"><span class="dot" aria-hidden="true"></span>${esc(labelOverride ?? t(p.labelKey))}</span>`;
}

export function badge(tone, label, title = "") {
  return `<span class="badge ${tone}"${title ? ` title="${esc(title)}"` : ""}>${esc(label)}</span>`;
}

export function card({ title, subtitle = "", body, span = 12, actions = "", pad0 = false }) {
  return `<section class="card span-${span}${pad0 ? " card-pad-0" : ""}">
    ${title ? `<div class="card-head"><div><h2>${esc(title)}</h2>${subtitle ? `<p>${esc(subtitle)}</p>` : ""}</div>${actions ? `<div class="page-actions">${actions}</div>` : ""}</div>` : ""}
    ${body}
  </section>`;
}

export function metric({ label, value, sub = "", chipKey = null, chipLabel = null }) {
  return `<div class="metric">
    <div class="label">${esc(label)}${chipKey ? chip(chipKey, chipLabel) : ""}</div>
    <div class="value">${value}</div>
    ${sub ? `<div class="sub">${sub}</div>` : ""}
  </div>`;
}

export function pageHead({ title, description = "", chips = "", actions = "" }) {
  return `<div class="page-head">
    <div><h1>${esc(title)}</h1>${description ? `<p>${esc(description)}</p>` : ""}${chips ? `<div class="chips" style="margin-top:8px">${chips}</div>` : ""}</div>
    ${actions ? `<div class="page-actions">${actions}</div>` : ""}
  </div>`;
}

export function catMascot(extraClass = "") {
  return `<svg class="cat-mascot${extraClass ? ` ${extraClass}` : ""}" viewBox="0 0 220 190" aria-hidden="true">
    <path class="branch" d="M12 44c34 10 66 10 112-2" />
    <path class="branch" d="M48 50c10-2 20-10 27-22" />
    <path class="branch" d="M84 51c9 0 16-6 20-15" />
    <g class="blossom">
      <circle cx="22" cy="49" r="5" /><circle cx="34" cy="53" r="4.2" />
      <circle cx="48" cy="55" r="4.6" /><circle cx="62" cy="51" r="3.8" />
      <circle cx="75" cy="46" r="4.4" /><circle cx="91" cy="42" r="3.6" />
      <circle cx="58" cy="38" r="3.4" /><circle cx="72" cy="31" r="3" />
      <circle cx="104" cy="37" r="3.2" />
    </g>
    <path class="grass" d="M26 172c-4-11-10-15-17-17M26 172c2-10 8-15 15-18M194 173c5-9 11-12 17-13M194 173c-2-9-8-13-14-15" />
    <path class="cat-tail" d="M150 152c22 4 38-8 36-26-1-10-8-16-17-18" />
    <path class="cat-body" d="M78 168c-4-21-2-41 8-55 8-11 19-17 32-17s24 6 32 17c10 14 12 34 8 55Z" />
    <path class="cat-head" d="M76 88l-5-34 30 15a58 58 0 0 1 36 0l30-15-5 34c6 8 9 17 9 26 0 23-19 38-48 38s-48-15-48-38c0-9 3-18 9-26Z" />
    <path class="cat-ear-inner" d="M80 63l3 17 13-9M158 63l-3 17-13-9" />
    <ellipse class="cat-eye" cx="96" cy="113" rx="2.4" ry="3.4" transform="rotate(-8 96 113)" />
    <ellipse class="cat-eye" cx="142" cy="113" rx="2.4" ry="3.4" transform="rotate(8 142 113)" />
    <path class="cat-mouth" d="M113 124c3 2 6 2 9 0" />
    <path class="cat-whisker" d="M88 120l-22 5M88 127l-21 10M150 120l22 5M150 127l21 10" />
  </svg>`;
}

export function emptyState({ title, body, actions = "", mascot = true }) {
  return `<div class="empty">
    ${mascot ? catMascot() : ""}
    <h2>${esc(title)}</h2>
    <p>${esc(body)}</p>
    ${actions ? `<div class="actions">${actions}</div>` : ""}
  </div>`;
}

export function notice(tone, title, body = "") {
  return `<div class="notice ${tone}">${title ? `<strong>${esc(title)}</strong>` : ""}${body ? (title ? " " : "") + body : ""}</div>`;
}

export function table(headers, rows, { empty = null } = {}) {
  if (rows.length === 0) {
    return `<div class="table-wrap" style="padding:14px"><span class="muted">${esc(empty ?? t("common.noRows"))}</span></div>`;
  }
  const head = headers
    .map((h) => `<th${h.num ? ' class="num"' : ""}>${esc(h.label)}</th>`)
    .join("");
  const body = rows
    .map((row) => (typeof row === "string" ? row : `<tr>${row.map((cell) => `<td>${cell}</td>`).join("")}</tr>`))
    .join("");
  return `<div class="table-wrap"><table class="data"><thead><tr>${head}</tr></thead><tbody>${body}</tbody></table></div>`;
}

export function kvList(items) {
  return `<dl class="kv">${items
    .map(([k, v]) => `<dt>${esc(k)}</dt><dd>${v}</dd>`)
    .join("")}</dl>`;
}

export function legend() {
  const keys = ["measured", "decoded", "missing", "notExecuted", "unsupported", "notComparable", "fixture"];
  return `<div class="legend">${keys
    .map(
      (k) => `<div class="legend-item"><span class="swatch" style="background:var(--${k === "measured" ? "yellow-deep" : k === "decoded" ? "info" : k === "missing" || k === "notExecuted" ? "warn" : "faint"})"></span><div><strong>${esc(t(PROV[k].labelKey))}</strong><span>${esc(t(PROV[k].detailKey))}</span></div></div>`,
    )
    .join("")}</div>`;
}

export function detail(title, body) {
  return `<details><summary>${esc(title)}</summary>${body}</details>`;
}

export function ruleChip(binding) {
  const j =
    binding.instrument?.report.json ??
    binding.costTable?.report.json ??
    binding.analysis?.report.json ??
    null;
  const id = j?.rule_id ?? j?.rule?.id ?? null;
  return id
    ? chip("measured", t("rule.chip", { id }), t("rule.chipTitle"))
    : chip("missing", t("rule.notImported"));
}

export function exportedFunctions(module) {
  return module ? module.exports.filter((e) => e.kind === 0) : [];
}

export function codeIndexForFunction(module, funcIndex) {
  if (!module || !Number.isInteger(funcIndex) || funcIndex < 0) return null;
  const codeIndex = funcIndex - module.stats.importedFunctions;
  return codeIndex >= 0 && codeIndex < module.definedFunctions.length ? codeIndex : null;
}

export function boundLocation(module, codeIndex, offset) {
  if (!Number.isSafeInteger(codeIndex) || codeIndex < 0) return "";
  const fn = module?.definedFunctions[codeIndex];
  if (!fn) return "";
  const instr = fn.body?.instrs.find((i) => i.offset === offset);
  const target = instr ? ` data-instr-index="${instr.index}"` : "";
  return ` <button class="link-btn" data-action="open-instructions" data-code="${codeIndex}"${target}>${esc(t("common.locate"))}</button>`;
}

export function selectedExportFor(state, binding) {
  const exports = exportedFunctions(binding.original?.module);
  if (exports.length === 0) return null;
  return exports.find((e) => e.name === state.selectedExport) ?? exports[0];
}

export function exportSelector(state, binding) {
  const exports = exportedFunctions(binding.original?.module);
  if (exports.length === 0) return "";
  const selected = selectedExportFor(state, binding);
  return `<div class="toolbar">
    <label class="small muted" for="export-select">${esc(t("selectedExport"))}</label>
    <select id="export-select">
      ${exports
        .map(
          (e) =>
            `<option value="${esc(e.name)}"${e.name === selected.name ? " selected" : ""}>${esc(t("exportSelector.option", { name: e.name, index: e.index }))}</option>`,
        )
        .join("")}
    </select>
    <span class="muted small">${esc(t("exportSelector.note", { n: exports.length }))}</span>
  </div>`;
}

export function reportVersion(report) {
  const j = report?.json;
  if (!j) return { label: t("version.unknown"), detail: t("version.fileNotParsed") };
  if (j.format) return { label: j.format, detail: t("version.studioFormat") };
  if (j.schema_version) {
    const family = j.spec === "LFS-1" ? "LFS-1" : report.kind;
    return { label: `${family} · ${j.schema_version}`, detail: t("version.coreReport") };
  }
  if (j.spec === "LFS-1") return { label: `LFS-1 · ${t("version.contractV1")}`, detail: t("version.coreReport") };
  if (report.kind === "bound") return { label: `bound · ${t("version.contractV1")}`, detail: t("version.coreReport") };
  return { label: t("version.unknown"), detail: t("version.notDeclared") };
}

export function functionSelector(state, binding, selectedCodeIndex) {
  const fns = binding.original?.module?.definedFunctions ?? [];
  if (fns.length === 0) return "";
  return `<div class="toolbar">
    <label class="small muted" for="function-select">${esc(t("functionSelector.label"))}</label>
    <select id="function-select">
      ${fns
        .map(
          (fn) =>
            `<option value="${fn.codeIndex}"${fn.codeIndex === selectedCodeIndex ? " selected" : ""}>${esc(t("functionSelector.option", { code: fn.codeIndex, index: fn.index, name: fn.exportNames.join(", ") || t("common.unexported") }))}</option>`,
        )
        .join("")}
    </select>
    <span class="muted small">${esc(t("functionSelector.note", { n: fns.length }))}</span>
  </div>`;
}

export function bindingFor(state) {
  const modules = state.artifacts.filter((a) => a.type === "wasm" && a.module);
  const reports = state.artifacts.filter((a) => a.type === "report" && a.report);
  const active = state.artifacts.find((a) => a.id === state.activeId) ?? null;
  const memberships = (a) => a?.bundles ?? (a?.bundle ? [a.bundle] : []);
  const hasBundle = (a, id) => Boolean(id) && memberships(a).includes(id);
  const byKind = (kind) => reports.filter((r) => r.report.kind === kind && !r.report.fatal);
  const auditBinds = (audit, r) => Boolean(r?.sha256 && !r.report.fatal &&
    audit?.report.json.report_sha256?.[r.report.kind === "admission" ? "admit" : r.report.kind] === r.sha256);
  const identitySha = (a) => {
    const r = a?.report;
    if (r?.fatal) return null;
    if (r?.kind === "instrument") return r.json.input.sha256;
    if (r?.kind === "analysis") return r.json.source.sha256;
    if (r?.kind === "inspect") return r.json.analysis?.source_sha256 ?? null;
    if (r?.kind === "audit" || r?.kind === "bound" || r?.kind === "admission") return r.json.module_sha256 ?? null;
    return null;
  };
  const activeBundle = memberships(active)[0];
  const standaloneReport = active?.type === "report" && ["audit", "bound", "verify", "admission"].includes(active.report.kind);
  const auditForActive = byKind("audit").find((r) => r === active || (active?.type === "report" && auditBinds(r, active)));
  const activeSha = identitySha(active) ?? identitySha(auditForActive);
  const original =
    (active?.type === "wasm" && active.module ? active : null) ??
    modules.find((a) => a.sha256 === activeSha) ??
    modules.find((a) => a.role !== "metered" && hasBundle(a, activeBundle)) ??
    (standaloneReport ? null : modules.find((a) => a.role === "original") ?? modules[0]) ??
    null;
  const bundle = activeBundle && hasBundle(original, activeBundle) ? activeBundle : memberships(original)[0];
  const sha = original?.sha256 ?? null;
  const linkedAudit = auditForActive && identitySha(auditForActive) === sha ? auditForActive :
    byKind("audit").find((r) => sha && identitySha(r) === sha);
  const metered =
    modules.find((a) => a.sha256 === linkedAudit?.report.json.metered_sha256) ??
    modules.find((a) => a.role === "metered" && hasBundle(a, bundle)) ??
    modules.find((a) => a.role === "metered") ??
    null;

  const eligible = (kind) => {
    const list = byKind(kind);
    if (!sha) return standaloneReport && list.includes(active) ? [active] : list;
    return list.filter((r) => identitySha(r) ? identitySha(r) === sha :
      (original.role !== "metered" || kind === "verify") && (hasBundle(r, bundle) || auditBinds(linkedAudit, r)));
  };
  const pick = (kind) => {
    const list = eligible(kind);
    return list.find((r) => r === active) ?? list.find((r) => auditBinds(linkedAudit, r)) ??
      list.find((r) => hasBundle(r, bundle)) ?? list[0] ?? null;
  };

  const instrument = pick("instrument");
  const analysis = pick("analysis");
  const inspect = pick("inspect");
  const ruleId = instrument?.report.json.rule_id ?? analysis?.report.json.rule.id ?? inspect?.report.json.rule_id;
  const matchedTable = pick("costTable");
  const costTable = !ruleId || matchedTable?.report.json.rule_id === ruleId ? matchedTable :
    byKind("costTable").find((r) => r.report.json.rule_id === ruleId) ?? null;
  const verify = pick("verify");
  const bounds = eligible("bound");
  const manifest = byKind("manifest").find((a) => a.id === bundle) ?? (!original ? byKind("manifest")[0] ?? null : null);
  const audit = linkedAudit ?? pick("audit");
  const admission = pick("admission");

  return {
    modules,
    reports,
    active,
    original,
    metered,
    instrument,
    analysis,
    inspect,
    costTable,
    verify,
    bounds,
    manifest,
    audit,
    admission,
    hasWasm: Boolean(original),
    hasVerification: Boolean(verify),
  };
}

export function reportIssuesSummary(binding) {
  const all = binding.reports;
  const bad = all.filter((r) => r.report.issues.some((i) => i.severity === "error"));
  if (bad.length === 0) return "";
  return notice(
    "bad",
    t("reportIssues.title", { n: bad.length }),
    esc(t("reportIssues.body", { names: bad.map((r) => r.name).join(getLang() === "zh" ? "、" : ", ") })),
  );
}

export function moduleRoleChip(a) {
  if (!a) return "";
  if (a.role === "metered") return chip("structural", t("kind.metered"));
  if (a.role === "original") return chip("measured", t("kind.original"));
  return "";
}

export function reportKindText(kind) {
  const key = `report.${kind}`;
  return t(key, {}) === key ? t("report.unknown") : t(key);
}

export function reportKindShort(kind) {
  return t(`kind.${kind}`);
}

export function verificationLevelText(level) {
  if (level === "original-bound") return t("verify.levelOriginalBound");
  if (level === "conditional-bound") return t("verify.levelConditional");
  if (level === "structural") return t("verify.levelStructural");
  return level;
}

export function featureLabel(key) {
  const map = {
    Mvp: "module.wasmFeatureMvp",
    TailCall: "module.wasmFeatureTailCall",
    TypedFuncRef: "module.wasmFeatureTypedFuncRef",
    SignExt: "module.wasmFeatureSignExt",
    RefTypes: "module.wasmFeatureRefTypes",
    RefTypesExt: "module.wasmFeatureRefTypesExt",
    SatConv: "module.wasmFeatureSatConv",
    BulkMem: "module.wasmFeatureBulkMem",
  };
  return map[key] ? t(map[key]) : key;
}
