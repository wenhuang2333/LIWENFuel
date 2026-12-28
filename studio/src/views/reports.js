// Report-centric views: static bound, verification, artifact comparison and
// the raw data/contract view.

import {
  esc,
  fmtInt,
  fmtGrouped,
  fmtBytes,
  fmtOffset,
  shortSha,
} from "../format.js";
import { compareInstruments, compareModules, compareVerify, identityFor } from "../analysis.js";
import { boundKind, parameterDomainText } from "../reports.js";
import { t } from "../i18n.js";
import {
  badge,
  bindingFor,
  boundLocation,
  card,
  chip,
  codeIndexForFunction,
  detail,
  emptyState,
  exportSelector,
  kvList,
  metric,
  moduleRoleChip,
  notice,
  pageHead,
  reportKindShort,
  reportKindText,
  selectedExportFor,
  table,
  verificationLevelText,
} from "./shared.js";
import { boundCurveSvg, evalFuelPoly, gatesFlowSvg, horizontalBarChart } from "./viz.js";

const cmd = (text) => `<span class="mono">${esc(text)}</span>`;

const STAT_KEYS = {
  bytes: "compare.stat.bytes",
  types: "compare.stat.types",
  imports: "compare.stat.imports",
  functions: "compare.stat.functions",
  "defined functions": "compare.stat.definedFunctions",
  globals: "compare.stat.globals",
  memories: "compare.stat.memories",
  tables: "compare.stat.tables",
  exports: "compare.stat.exports",
  instructions: "compare.stat.instructions",
  "data segments": "compare.stat.dataSegments",
  "element segments": "compare.stat.elementSegments",
  "custom sections": "compare.stat.customSections",
};

const DELTA_KEYS = {
  "input bytes": "compare.delta.inputBytes",
  "output bytes": "compare.delta.outputBytes",
  "charge points": "compare.delta.chargePoints",
  "max segment cost": "compare.delta.maxSegmentCost",
  "dynamic grow sites": "compare.delta.growSites",
  "dynamic bulk8 sites": "compare.delta.bulk8Sites",
  "dynamic bulk1 sites": "compare.delta.bulk1Sites",
  "flat table ops": "compare.delta.flatTableOps",
};

const VERIFY_ROW_KEYS = {
  ok: "compare.row.ok",
  "verification level": "compare.row.level",
  "functions checked": "compare.row.functions",
  "charge points": "compare.row.chargePoints",
  "max segment cost": "compare.row.maxSegment",
  violations: "compare.row.violations",
  "erased sha256": "compare.row.erased",
};

function localLabel(label, map) {
  const key = map[label];
  return key ? t(key) : label;
}

function changeText(change) {
  if (change === "removed") return t("compare.removed");
  if (change === "added") return t("compare.added");
  if (change === "index changed") return t("compare.indexChanged");
  return change;
}

function roleText(role) {
  if (role === "original") return t("kind.original");
  if (role === "metered") return t("kind.metered");
  return t("kind.wasm");
}

function viewShell(state, title, description, body, chips = "", actions = "") {
  return `<div class="view-inner">${pageHead({ title, description, chips, actions })}${body}</div>`;
}

function boundRowsFor(state, b) {
  const rows = [];
  const selected = selectedExportFor(state, b);
  const byExport = new Map();
  for (const r of b.bounds) if (!r.report.fatal) byExport.set(r.report.json.export, r);
  const exports = b.original ? b.original.module.exports.filter((e) => e.kind === 0) : [];
  const names = exports.length > 0 ? exports.map((e) => e.name) : [...byExport.keys()];
  const row = (name, cells) =>
    `<tr${selected && selected.name === name ? ' class="is-selected"' : ""}>${cells.map((c) => `<td>${c}</td>`).join("")}</tr>`;
  for (const name of names) {
    const r = byExport.get(name);
    if (!r) {
      rows.push(row(name, [
        `<span class="mono">${esc(name)}</span>`,
        chip("notExecuted", t("common.notExecuted")),
        "—",
        "—",
        `<span class="faint">${esc(t("bound.notImported"))}</span>`,
        "—",
      ]));
      continue;
    }
    const j = r.report.json;
    if (j.result === "Bounded") {
      rows.push(row(name, [
        `<span class="mono">${esc(name)}</span>`,
        chip("measured", t("bound.bounded")),
        `<span class="mono">${esc(fmtInt(j.bound))}</span>`,
        `<span class="mono">${esc(fmtInt(j.import_call_cost ?? 0))}</span>`,
        `<span class="muted">${esc(j.host_work ?? t("common.excluded"))}</span>`,
        `<span class="mono">${esc(r.name)}</span>`,
      ]));
    } else if (boundKind(j) === "conditional") {
      const domain = parameterDomainText(r.report) || "—";
      const loops = (j.loop_proofs ?? []).map((proof) =>
        `<div class="small muted">${esc(t("bound.countdownProof", {
          counter: fmtInt(proof.counter_param), expr: proof.max_iterations,
          limit: fmtInt(proof.max_over_domain), per: fmtInt(proof.iteration_cost),
        }))}${boundLocation(b.original?.module, proof.func, proof.offset)}</div>`).join("");
      rows.push(row(name, [
        `<span class="mono">${esc(name)}</span>`,
        chip("measured", t("bound.conditional")),
        `<span class="mono break">${esc(j.expression)}</span>`,
        "—",
        `<span class="muted">${esc(t("bound.conditionalRun", { detail: j.constraints || domain }))}</span>${loops}`,
        `<span class="mono">${esc(r.name)}</span>`,
      ]));
    } else {
      const chain = Array.isArray(j.chain) ? j.chain.join(" > ") : "—";
      rows.push(row(name, [
        `<span class="mono">${esc(name)}</span>`,
        chip("missing", t("bound.unbounded")),
        "—",
        "—",
        `<span class="muted">${esc(j.reason)} · func ${esc(fmtInt(j.func))} @ ${esc(fmtOffset(j.offset))} · chain ${esc(chain)}</span>${boundLocation(b.original?.module, j.func, j.offset)}`,
        `<span class="mono">${esc(r.name)}</span>`,
      ]));
    }
  }
  return rows;
}

export function renderBound(state) {
  const b = bindingFor(state);
  if (!b.hasWasm && b.bounds.length === 0 && !b.admission) {
    return viewShell(
      state,
      t("bound.title"),
      t("bound.description"),
      emptyState({
        title: t("bound.emptyTitle"),
        body: t("bound.emptyBody"),
        actions: `<button class="btn btn-primary" data-action="open">${esc(t("common.openReport"))}</button><button class="btn" data-action="sample">${esc(t("common.sampleBundle"))}</button>`,
      }),
    );
  }
  const rows = boundRowsFor(state, b);
  const boundCount = b.bounds.filter((r) => r.report.json?.result === "Bounded").length;
  const unboundedCount = b.bounds.filter((r) => r.report.json?.result === "Unbounded").length;
  const conditionalCount = b.bounds.filter((r) => boundKind(r.report.json) === "conditional").length;
  const exportsCount = b.original ? b.original.module.exports.filter((e) => e.kind === 0).length : rows.length;
  const admission = b.admission?.report.json;
  const boundedChartRows = b.bounds
    .filter((r) => !r.report.fatal && r.report.json?.result === "Bounded")
    .map((r) => ({ label: r.report.json.export, value: Number(r.report.json.bound) || 0, tone: "ok" }));
  const condClaim = b.bounds.find((r) => !r.report.fatal && boundKind(r.report.json) === "conditional")?.report.json ?? null;
  const simParam = Math.max(0, Math.min(1024, Number(state.boundSimParam) || 0));
  const simEval = condClaim ? evalFuelPoly(condClaim.expression, simParam) : null;
  const condPreview = condClaim
    ? `<div class="lf-bound-sim">
        <div class="lf-admit-row">
          <label class="lf-mini-field" style="flex:1">
            <span>${esc(t("bound.previewLabel"))}: <strong class="mono">${esc(fmtInt(simParam))}</strong></span>
            <input id="bound-sim-param" type="range" min="0" max="1024" value="${esc(String(simParam))}" />
          </label>
          ${simEval !== null ? `<span class="badge info mono">${esc(t("bound.previewCost"))}: ${esc(fmtInt(simEval))}</span>` : ""}
        </div>
        ${boundCurveSvg({ expr: condClaim.expression, min: 0, max: 1024, upper: evalFuelPoly(condClaim.expression, 1024) ?? 0 })}
      </div>`
    : "";
  const visualCard = boundedChartRows.length || condPreview
    ? card({
        title: t("bound.chartTitle"),
        span: 8,
        body: `${boundedChartRows.length ? horizontalBarChart(boundedChartRows) : ""}${condPreview}`,
      })
    : card({
        title: t("bound.evidenceTitle"),
        span: 8,
        body: `<div class="muted small">${esc(t("bound.boundsSub"))}</div>`,
      });
  const body = `<div class="grid">
    ${admission ? `<div class="span-12">${card({
      title: t("report.admission"),
      subtitle: t("audit.admissionScope"),
      body: kvList([
        [t("audit.decision"), badge(admission.decision === "pass" ? "ok" : "bad", t(`audit.${admission.decision}`))],
        [t("bound.export"), esc(admission.export)],
        [t("audit.invocation"), `<span class="mono">[${esc(admission.arguments.map(fmtInt).join(", "))}]</span>`],
        [t("audit.bound"), esc(fmtInt(admission.bound))],
        [t("audit.recomputedBound"), esc(fmtInt(admission.recomputed_bound))],
        [t("audit.budgetLabel"), esc(fmtInt(admission.budget))],
      ]),
    })}</div>` : ""}
    <div class="span-12">${card({
      title: t("bound.boundsByExport"),
      span: 12,
      body: `${exportSelector(state, b)}${table(
        [{ label: t("bound.export") }, { label: t("bound.result") }, { label: t("bound.bound") }, { label: t("bound.importCalls"), num: true }, { label: t("common.details") }, { label: t("bound.report") }],
        rows,
        { empty: t("common.noExports") },
      )}`,
    })}</div>
    <div class="span-8">${visualCard}</div>
    <div class="span-4">${card({
      title: t("bound.counts"),
      span: 4,
      body: `<div class="metrics">
        ${metric({ label: t("bound.exports"), value: esc(fmtGrouped(exportsCount)), chipKey: "decoded" })}
        ${metric({ label: t("bound.bounded"), value: esc(fmtGrouped(boundCount)), chipKey: "measured" })}
        ${metric({ label: t("bound.conditional"), value: esc(fmtGrouped(conditionalCount)), sub: t("bound.parametersAtRun"), chipKey: conditionalCount ? "measured" : "notExecuted" })}
        ${metric({ label: t("bound.unbounded"), value: esc(fmtGrouped(unboundedCount)), chipKey: unboundedCount ? "missing" : "notExecuted" })}
      </div>`,
    })}</div>
    ${b.manifest?.report.json.bound_errors?.length ? `<div class="span-12">${card({
      title: t("bound.errorsTitle"),
      span: 12,
      body: table(
        [{ label: t("bound.export") }, { label: t("data.exit") }, { label: t("bound.diagnostic") }],
        b.manifest.report.json.bound_errors.map((e) => [`<span class="mono">${esc(e.export)}</span>`, esc(fmtInt(e.exit)), esc(e.stderr || "—")]),
      ),
    })}</div>` : ""}
  </div>`;
  const countLabel = boundCount + conditionalCount
    ? [
        boundCount ? t("overview.boundCount", { b: boundCount }) : "",
        conditionalCount ? t("overview.conditionalCount", { c: conditionalCount }) : "",
      ].filter(Boolean).join(" · ")
    : t("bound.noBoundReport");
  return viewShell(
    state,
    t("bound.title"),
    t("bound.description"),
    body,
    `${boundCount + conditionalCount ? chip("measured", countLabel) : chip("missing", countLabel)}${unboundedCount ? chip("missing", t("bound.unboundedCount", { n: unboundedCount })) : ""}`,
    `<button class="btn" data-action="open">${esc(t("common.openReport"))}</button>`,
  );
}

export function renderVerify(state) {
  const b = bindingFor(state);
  const v = b.verify?.report.json ?? null;
  if (!v) {
    return viewShell(
      state,
      t("verify.title"),
      t("verify.description"),
      emptyState({
        title: t("verify.emptyTitle"),
        body: t("verify.emptyBody"),
        actions: `<button class="btn btn-primary" data-action="open">${esc(t("common.openReport"))}</button><button class="btn" data-action="sample">${esc(t("common.sampleBundle"))}</button>`,
      }),
    );
  }
  const level = verificationLevelText(v.verification_level);
  const violationRows = v.violations.map((x) => {
    const code = codeIndexForFunction(b.original?.module, x.func);
    const meaningKey = `violation.${x.code}`;
    const meaning = t(meaningKey);
    return [
      `<span class="mono">${esc(x.code)}</span>`,
      esc(meaning === meaningKey ? t("violation.unknown") : meaning),
      x.func === null || x.func < 0 ? "—" : `<span class="mono">${esc(fmtInt(x.func))}</span>`,
      x.offset === null || x.offset < 0 ? "—" : `<span class="mono">${esc(fmtOffset(x.offset))}</span>`,
      esc(x.message),
      code === null ? "" : `<button class="link-btn" data-action="open-instructions" data-code="${code}">${esc(t("common.locate"))}</button>`,
    ];
  });
  const stageRows = [
    ["V1", t("verify.v1"), t("verify.checked"), t("verify.checked")],
    ["V2", t("verify.v2"), t("verify.checked"), t("verify.checked")],
    ["V3", t("verify.v3"), t("verify.notPerformed"), t("verify.checked")],
    ["V4", t("verify.v4"), t("verify.checkedWhenCert"), t("verify.checkedWhenCert")],
  ].map(([stage, what, structuralState, boundState]) => [
    `<span class="badge info">${esc(stage)}</span>`,
    esc(what),
    esc(structuralState),
    esc(boundState),
  ]);
  const isBound = v.verification_level !== "structural";
  const gateFlow = gatesFlowSvg([
    { id: "V1", label: "ABI", state: v.ok ? "ok" : "bad" },
    { id: "V2", label: "Meter", state: v.ok ? "ok" : "bad" },
    { id: "V3", label: "Erase", state: isBound ? (v.ok ? "ok" : "bad") : "skip" },
    { id: "V4", label: "Cert", state: v.ok ? "ok" : "bad" },
  ]);
  const body = `<div class="grid">
    <div class="span-12">${card({
      title: t("verify.flowTitle"),
      span: 12,
      body: `${gateFlow}
      <div class="metrics" style="margin-top:12px">
        ${metric({ label: t("verify.status"), value: v.ok ? esc(t("verify.pass")) : esc(t("verify.fail")), sub: esc(level), chipKey: v.ok ? "ok" : "bad" })}
        ${metric({ label: t("verify.functionsChecked"), value: esc(fmtGrouped(v.stats.functions_checked)), chipKey: "measured" })}
        ${metric({ label: t("verify.chargePoints"), value: esc(fmtGrouped(v.stats.charge_points)), chipKey: "measured" })}
        ${metric({ label: t("verify.maxSegmentCost"), value: esc(fmtGrouped(v.stats.max_segment_cost)), chipKey: "measured" })}
        ${metric({ label: t("verify.violations"), value: esc(fmtGrouped(v.violations.length)), chipKey: v.violations.length ? "bad" : "ok" })}
        ${metric({ label: t("verify.erasedSha"), value: `<span class="mono break">${esc(shortSha(v.erased_sha256, 20))}</span>`, sub: esc(t("verify.erasedSub")), chipKey: "measured" })}
      </div>`,
    })}</div>
    <div class="span-12">${card({
      title: t("verify.violationsTitle"),
      span: 12,
      body: table([{ label: t("verify.code") }, { label: t("verify.meaning") }, { label: t("verify.func") }, { label: t("verify.offset") }, { label: t("verify.message") }, { label: "" }], violationRows, { empty: t("verify.noViolations") }),
    })}</div>
    <div class="span-7">${card({
      title: t("verify.stages"),
      span: 7,
      body: table([{ label: t("verify.stage") }, { label: t("verify.what") }, { label: t("verify.structural") }, { label: t("verify.originalBound") }], stageRows),
    })}</div>
    <div class="span-5">${card({
      title: t("verify.identity"),
      span: 5,
      body: `${b.original ? `<div>${identityLine(identityFor(b.original, b.verify.report))}</div>` : `<div>${badge("warn", t("common.unbound"))} <span class="muted">${esc(t("verify.identityUnboundBody"))}</span></div>`}
      ${kvList([
        [t("common.report"), esc(b.verify.name)],
        [t("overview.level"), esc(level)],
        ["erased_sha256", `<span class="mono break">${esc(v.erased_sha256 || "—")}</span>`],
      ])}`,
    })}</div>
  </div>`;
  return viewShell(
    state,
    t("verify.title"),
    t("verify.description"),
    body,
    `${v.ok ? chip("ok", t("common.verified")) : chip("bad", t("verify.violations"))}${chip(v.verification_level === "original-bound" ? "measured" : "decoded", level)}`,
    `<button class="btn" data-action="open">${esc(t("common.openReport"))}</button>`,
  );
}

function identityLine(identity) {
  if (!identity) return "";
  if (identity.status === "match") {
    return `${badge("ok", t("identityMatch"))} <span class="muted">${esc(t(identity.key ?? "identityMatchDetail", identity.vars ?? {}))}</span>`;
  }
  if (identity.status === "mismatch") {
    return `${badge("bad", t("identityMismatch"))} <span class="muted">${esc(t(identity.key ?? "identityMismatch", identity.vars ?? {}))}</span>`;
  }
  return `${badge("warn", t("identityUnbound"))} <span class="muted">${esc(t(identity.key ?? "common.unbound", identity.vars ?? {}))}</span>`;
}

function artifactLabel(a) {
  if (a.type === "wasm") return `${a.name} · wasm${a.role ? ` (${roleText(a.role)})` : ""}`;
  return `${a.name} · ${reportKindText(a.report?.kind ?? "unknown")}`;
}

function selectOptions(list, selected) {
  return list
    .map((a) => `<option value="${esc(a.id)}"${a.id === selected ? " selected" : ""}>${esc(artifactLabel(a))}</option>`)
    .join("");
}

function pickDefaultRight(b, leftId) {
  const candidates = [...b.modules, ...b.reports];
  return (
    candidates.find((a) => a.type === "wasm" && a.role === "metered" && a.id !== leftId)?.id ??
    candidates.find((a) => a.type === "wasm" && a.id !== leftId)?.id ??
    candidates.find((a) => a.report?.kind === "instrument" && a.id !== leftId)?.id ??
    null
  );
}

export function renderCompare(state) {
  const b = bindingFor(state);
  const all = [...b.modules, ...b.reports];
  if (all.length < 2) {
    return viewShell(
      state,
      t("compare.title"),
      t("compare.description"),
      emptyState({ title: t("compare.needTwo"), body: t("compare.needTwoBody"), actions: `<button class="btn btn-primary" data-action="open">${esc(t("common.open"))}</button>` }),
    );
  }
  const leftId = state.compareLeft ?? b.original?.id ?? all[0]?.id;
  const rightId = state.compareRight ?? pickDefaultRight(b, leftId) ?? all.find((a) => a.id !== leftId)?.id;
  const left = all.find((a) => a.id === leftId) ?? null;
  const right = all.find((a) => a.id === rightId) ?? null;
  const diffOnly = Boolean(state.compareDiffOnly);
  const selector = `<div class="toolbar">
    <label class="small muted" for="compare-left">${esc(t("compare.left"))}</label><select id="compare-left">${selectOptions(all, leftId)}</select>
    <button type="button" class="lf-pill" data-action="compare-swap" title="${esc(t("compare.swap"))}">↔ ${esc(t("compare.swap"))}</button>
    <label class="small muted" for="compare-right">${esc(t("compare.right"))}</label><select id="compare-right">${selectOptions(all, rightId)}</select>
    <span class="spacer"></span>
    <button type="button" class="lf-pill${diffOnly ? " is-active" : ""}" data-action="compare-diff-only">${esc(t(diffOnly ? "compare.diffOnly" : "compare.allRows"))}</button>
  </div>`;
  let body = "";
  if (!left || !right) {
    body = notice("warn", t("compare.pickTwo"), esc(t("compare.pickTwoBody")));
  } else if (left.id === right.id) {
    body = notice("warn", t("compare.sameBoth"), esc(t("compare.sameBody")));
  } else if (left.report?.fatal || right.report?.fatal) {
    body = notice("warn", t("prov.notComparable"), esc(t("compare.invalidReport")));
  } else if (left.type === "wasm" && right.type === "wasm") {
    body = moduleCompareBody(left, right, diffOnly);
  } else if (left.report?.kind === "instrument" && right.report?.kind === "instrument") {
    body = instrumentCompareBody(left, right, diffOnly);
  } else if (left.report?.kind === "verify" && right.report?.kind === "verify") {
    body = verifyCompareBody(left, right);
  } else if (left.report?.kind === "bound" && right.report?.kind === "bound") {
    body = boundCompareBody(left, right, b.reports);
  } else {
    body = notice("warn", t("compare.typeMismatch"), esc(t("compare.typeMismatchBody", { left: artifactLabel(left), right: artifactLabel(right) })));
  }
  return viewShell(
    state,
    t("compare.title"),
    t("compare.description"),
    `${selector}<div class="grid"><div class="span-12">${card({ title: t("compare.comparison"), span: 12, body })}</div></div>`,
    chip("decoded", t("compare.chipStructural")) + chip("missing", t("compare.chipNoRanking")),
  );
}

function moduleCompareBody(left, right, diffOnly = false) {
  const a = left.module;
  const b = right.module;
  const diff = compareModules(a, b);
  const maxStat = Math.max(1, ...diff.stats.map((s) => Math.max(Number(s.left) || 0, Number(s.right) || 0)));
  const stats = diffOnly ? diff.stats.filter((s) => s.delta !== 0) : diff.stats;
  const statRows = stats.map((s) => {
    const lPct = Math.min(100, ((Number(s.left) || 0) / maxStat) * 100);
    const rPct = Math.min(100, ((Number(s.right) || 0) / maxStat) * 100);
    return [
      esc(localLabel(s.label, STAT_KEYS)),
      `<span class="mono">${esc(fmtInt(s.left))}</span>`,
      `<span class="mono">${esc(fmtInt(s.right))}</span>`,
      `<div class="lf-pair"><div class="lf-bar" data-tone="strict"><span style="width:${lPct.toFixed(1)}%"></span></div><div class="lf-bar" data-tone="opt"><span style="width:${rPct.toFixed(1)}%"></span></div></div>`,
      s.delta === 0 ? `<span class="faint mono">0</span>` : badge(s.delta > 0 ? "info" : "ok", `${s.delta > 0 ? "+" : ""}${s.delta}`),
    ];
  });
  const exportRows = diff.exportChanges.map((c) => [
    esc(changeText(c.change)),
    `<span class="mono">${esc(c.kind)} ${esc(c.name)}</span>`,
    c.abi ? badge("info", "ABI") : "",
    c.left === null ? "—" : `<span class="mono">${esc(fmtInt(c.left))}</span>`,
    c.right === null ? "—" : `<span class="mono">${esc(fmtInt(c.right))}</span>`,
  ]);
  const importRows = diff.importChanges.map((c) => [esc(changeText(c.change)), esc(c.kind), `<span class="mono">${esc(c.label)}</span>`]);
  const bodyChanges = diff.bodyChanges.map((c) => [
    `<span class="mono">${esc(fmtInt(c.codeIndex))}</span>`,
    `<span class="mono">${esc(fmtInt(c.left))}</span>`,
    `<span class="mono">${esc(fmtInt(c.right))}</span>`,
    `<span class="mono">${esc(c.delta > 0 ? `+${c.delta}` : String(c.delta))}</span>`,
    `<button class="link-btn" data-action="open-instructions" data-code="${c.codeIndex}">${esc(t("common.locate"))}</button>`,
  ]);
  const abi =
    diff.abiAdded.length || diff.abiRemoved.length
      ? `${diff.abiAdded.length ? `<div>${badge("info", t("compare.abiAdded"))} ${diff.abiAdded.map((x) => `<span class="mono">${esc(x)}</span>`).join(", ")}</div>` : ""}${diff.abiRemoved.length ? `<div>${badge("warn", t("compare.abiRemoved"))} ${diff.abiRemoved.map((x) => `<span class="mono">${esc(x)}</span>`).join(", ")}</div>` : ""}`
      : `<span class="muted">${esc(t("compare.noAbi"))}</span>`;
  return `<div class="grid">
    <div class="span-6">${card({ title: t("compare.modules"), span: 6, body: kvList([[t("compare.left"), esc(left.name)], [t("compare.right"), esc(right.name)], [t("compare.leftSha"), `<span class="mono break">${esc(left.sha256 ?? "—")}</span>`], [t("compare.rightSha"), `<span class="mono break">${esc(right.sha256 ?? "—")}</span>`]]) })}</div>
    <div class="span-6">${card({ title: t("compare.abiChange"), span: 6, body: abi })}</div>
    <div class="span-12">${card({ title: t("compare.structuralDeltas"), span: 12, body: table([{ label: t("compare.metric") }, { label: t("compare.left"), num: true }, { label: t("compare.right"), num: true }, { label: t("opt.bars") }, { label: "Δ", num: true }], statRows) })}</div>
    <div class="span-6">${card({ title: t("compare.exportChanges"), span: 6, body: table([{ label: t("compare.change") }, { label: t("bound.export") }, { label: "" }, { label: t("compare.left"), num: true }, { label: t("compare.right"), num: true }], exportRows, { empty: t("compare.noExportChanges") }) })}</div>
    <div class="span-6">${card({ title: t("compare.importChanges"), span: 6, body: table([{ label: t("compare.change") }, { label: t("common.kind") }, { label: t("compare.import") }], importRows, { empty: t("compare.noImportChanges") }) })}</div>
    <div class="span-12">${card({ title: t("compare.functionChanges"), span: 12, body: table([{ label: t("cost.colCode"), num: true }, { label: t("compare.left"), num: true }, { label: t("compare.right"), num: true }, { label: "Δ", num: true }, { label: "" }], bodyChanges, { empty: t("compare.noBodyChanges") }) })}</div>
  </div>`;
}

function instrumentCompareBody(left, right, diffOnly = false) {
  const diff = compareInstruments(left.report, right.report);
  const items = diffOnly ? diff.deltas.filter((d) => d.delta !== 0n) : diff.deltas;
  const rows = items.map((d) => [
    esc(localLabel(d.label, DELTA_KEYS)),
    `<span class="mono">${esc(fmtInt(d.left))}</span>`,
    `<span class="mono">${esc(fmtInt(d.right))}</span>`,
    diff.comparable ? `<span class="mono">${esc(d.delta === 0n ? "0" : `${d.delta > 0n ? "+" : ""}${d.delta}`)}</span>` : `<span class="faint">${esc(t("prov.notComparable"))}</span>`,
  ]);
  const identityRows = [
    ["rule_id", diff.identity.ruleId],
    ["rule_sha256", diff.identity.ruleSha256],
    ["policy", diff.identity.policy],
    ["emit", diff.identity.emit],
  ].map(([k, ok]) => [esc(k), ok ? badge("ok", t("compare.same")) : badge("warn", t("compare.different"))]);
  return `${diff.comparable ? notice("ok", t("compare.comparable"), esc(t("compare.comparableBody"))) : notice("warn", t("prov.notComparable"), esc(t("compare.notComparableNotice")))}
  ${notice("warn", t("compare.exportAbsent"), esc(t("compare.exportAbsentBody")))}
  <div class="grid" style="margin-top:12px">
    <div class="span-5">${card({ title: t("compare.identity"), span: 5, body: table([{ label: t("compare.field") }, { label: t("compare.state") }], identityRows) })}</div>
    <div class="span-7">${card({ title: t("compare.reportValues"), span: 7, body: table([{ label: t("compare.metric") }, { label: t("compare.left"), num: true }, { label: t("compare.right"), num: true }, { label: "Δ", num: true }], rows) })}</div>
    <div class="span-12">${card({ title: t("compare.reports"), span: 12, body: table([{ label: t("compare.side") }, { label: t("common.file") }, { label: t("compare.inputSha") }, { label: t("cost.policy") }, { label: t("common.rule") }], [
      [t("compare.left"), `<span class="mono">${esc(left.name)}</span>`, `<span class="mono break">${esc(shortSha(left.report.json.input.sha256, 20))}</span>`, esc(left.report.json.policy), `<span class="mono">${esc(left.report.json.rule_id)}</span>`],
      [t("compare.right"), `<span class="mono">${esc(right.name)}</span>`, `<span class="mono break">${esc(shortSha(right.report.json.input.sha256, 20))}</span>`, esc(right.report.json.policy), `<span class="mono">${esc(right.report.json.rule_id)}</span>`],
    ]) })}</div>
  </div>`;
}

function verifyCompareBody(left, right) {
  const diff = compareVerify(left.report, right.report);
  return `${notice("warn", t("compare.noRuleIdentity"), esc(t("compare.verifyDetail")))}
  <div class="table-wrap" style="margin-top:12px"><table class="data"><thead><tr><th>${esc(t("compare.field"))}</th><th>${esc(t("compare.left"))}</th><th>${esc(t("compare.right"))}</th></tr></thead><tbody>${diff.rows
    .map(([k, a, b]) => `<tr><td>${esc(localLabel(k, VERIFY_ROW_KEYS))}</td><td><span class="mono">${esc(String(a))}</span></td><td><span class="mono">${esc(String(b))}</span></td></tr>`)
    .join("")}</tbody></table></div>`;
}

function boundIdentity(artifact, reports) {
  const report = artifact.report.json;
  if (report.rule_sha256 && report.analysis_rule === "symbolic-v2") {
    return [report.rule_sha256, report.analysis_rule].join("/");
  }
  const audit = reports.find((a) => a.report.kind === "audit" && !a.report.fatal &&
    a.report.json.report_sha256?.bound === artifact.sha256 &&
    a.report.json.export === report.export && a.report.json.rule_sha256 && a.report.json.comparison_basis);
  if (audit) return [audit.report.json.rule_sha256, audit.report.json.comparison_basis].join("/");
  const bundles = artifact.bundles ?? (artifact.bundle ? [artifact.bundle] : []);
  const instrument = reports.find((a) => a.report.kind === "instrument" && !a.report.fatal &&
    (a.bundles ?? [a.bundle]).some((id) => bundles.includes(id)) &&
    (!report.module_sha256 || report.module_sha256 === a.report.json.input.sha256) &&
    a.report.json.rule_sha256 && a.report.json.policy && a.report.json.emit);
  if (!instrument) return null;
  const j = instrument.report.json;
  return [j.rule_sha256, j.policy, j.emit].join("/");
}

function boundCompareBody(left, right, reports) {
  const a = left.report.json;
  const b = right.report.json;
  const kindA = boundKind(a);
  const kindB = boundKind(b);
  const sameExport = a.export === b.export;
  const sameKind = kindA === kindB;
  const domainA = parameterDomainText(left.report);
  const domainB = parameterDomainText(right.report);
  const sameDomain = kindA !== "conditional" || kindB !== "conditional" ? null :
    domainA !== null && domainA === domainB && a.constraint_hash === b.constraint_hash;
  const identity = boundIdentity(left, reports);
  const sameIdentity = Boolean(identity && identity === boundIdentity(right, reports));
  const comparable = sameExport && sameKind && (sameDomain === null || sameDomain) && sameIdentity;
  const result = (j, kind) => {
    if (kind === "Bounded") return `${t("bound.bounded")}(${fmtInt(j.bound)})`;
    if (kind === "Unbounded") return `${t("bound.unbounded")}: ${j.reason ?? "—"}`;
    if (kind === "conditional") return `${t("bound.conditional")}: ${j.expression}`;
    return "—";
  };
  const rows = [
    [t("bound.export"), a.export, b.export],
    [t("common.result"), result(a, kindA), result(b, kindB)],
    [t("bound.importCalls"), a.import_call_cost === undefined ? "—" : fmtInt(a.import_call_cost), b.import_call_cost === undefined ? "—" : fmtInt(b.import_call_cost)],
    [t("compare.parameterDomain"), domainA ?? t("compare.notDeclared"), domainB ?? t("compare.notDeclared")],
    [t("compare.preconditionEnforced"), a.precondition_enforced === undefined ? t("compare.notApplicable") : String(a.precondition_enforced), b.precondition_enforced === undefined ? t("compare.notApplicable") : String(b.precondition_enforced)],
    [t("compare.reason"), a.reason ?? "—", b.reason ?? "—"],
  ];
  let verdict = null;
  if (!sameExport) verdict = notice("warn", t("bound.differentExports"), esc(t("compare.differentExportsBody")));
  else if (!sameKind) verdict = notice("warn", t("bound.differentKinds"), esc(t("compare.differentKindsBody")));
  else if (sameDomain === false) verdict = notice("warn", t("bound.differentDomains"), esc(t("compare.differentDomainsBody")));
  else if (!sameIdentity) verdict = notice("warn", t("prov.notComparable"), esc(t("compare.boundIdentity")));
  else if (kindA === "conditional") verdict = notice("", t("compare.boundVerdict"), esc(t("compare.boundVerdictBody")));
  else verdict = notice("", t("bound.sameExport"), esc(t("compare.boundSameExportBody")));
  return `${verdict}
  <div class="table-wrap" style="margin-top:12px"><table class="data"><thead><tr><th>${esc(t("compare.field"))}</th><th>${esc(t("compare.left"))}</th><th>${esc(t("compare.right"))}</th></tr></thead><tbody>${rows
    .map(([k, x, y]) => `<tr><td>${esc(k)}</td><td><span class="mono">${esc(String(x ?? "—"))}</span></td><td><span class="mono">${esc(String(y ?? "—"))}</span></td></tr>`)
    .join("")}</tbody></table></div>
  <div class="small muted" style="margin-top:8px">${esc(comparable ? t("compare.boundEligible") : t("compare.boundIneligible"))}</div>`;
}

export function renderData(state) {
  const b = bindingFor(state);
  const rows = state.artifacts.map((a) => {
    const kind = a.type === "wasm" ? roleText(a.role ?? "wasm") : reportKindText(a.report?.kind ?? "unknown");
    const bytes = a.type === "wasm" ? a.module?.stats.bytes : a.rawText?.length;
    const sha = a.sha256 ?? "—";
    const issues = a.type === "report" ? a.report.issues : a.module?.diagnostics ?? [];
    const issueCell = issues.length
      ? `${badge("warn", t(issues.length === 1 ? "issueNote.one" : "issueNote.other", { n: issues.length }))} <span class="muted small">${esc(issues.map((i) => i.message).join(" · ").slice(0, 160))}</span>`
      : badge("ok", t("data.clean"));
    return [
      `<span class="mono">${esc(a.name)}</span>`,
      esc(kind),
      a.type === "wasm" ? `<span class="mono">${esc(fmtBytes(bytes))}</span>` : `<span class="mono">${esc(fmtGrouped(bytes))} ${esc(t("common.chars"))}</span>`,
      `<span class="mono break">${esc(shortSha(sha, 16))}</span>`,
      esc(a.source === "fixture" ? t("data.source.fixture") : t("data.source.file")),
      issueCell,
      `<button class="link-btn" data-action="download-artifact" data-id="${esc(a.id)}">${esc(t("common.download"))}</button>
       <button class="link-btn" data-action="remove-artifact" data-id="${esc(a.id)}">${esc(t("common.remove"))}</button>`,
    ];
  });
  const manifest = b.manifest?.report.json ?? null;
  const rawDetails = state.artifacts
    .filter((a) => a.type === "report")
    .map((a) => detail(a.name, `<pre class="mono" style="max-height:360px;overflow:auto;white-space:pre-wrap">${esc(a.rawText)}</pre>`))
    .join("");
  const commandDetails = manifest?.commands?.length
    ? table(
        [{ label: t("data.step") }, { label: t("data.exit") }, { label: t("data.command") }],
        manifest.commands.map((c) => [esc(c.label), esc(fmtInt(c.exit)), `<span class="mono break">${esc(c.argv.join(" "))}</span>`]),
      )
    : `<span class="muted">${esc(t("data.noCommands"))}</span>`;
  const contractList = [
    ["contracts/instrument-report.v1.schema.json", "data.contract.instrument"],
    ["contracts/verify-report.v1.schema.json", "data.contract.verify"],
    ["contracts/bound-report.v1.schema.json", "data.contract.bound"],
    ["contracts/inspect-report.v1.schema.json", "data.contract.inspect"],
    ["contracts/cost-table.v1.schema.json", "data.contract.cost"],
    ["contracts/analysis.v1.schema.json", "data.contract.analysis"],
    ["contracts/bundle.v1.schema.json", "data.contract.bundle"],
  ];
  const body = `<div class="grid">
    <div class="span-12">${card({
      title: t("data.artifacts"),
      span: 12,
      body: table([{ label: t("common.name") }, { label: t("data.kind") }, { label: t("data.size") }, { label: t("data.sha") }, { label: t("data.source") }, { label: t("data.diagnostics") }, { label: "" }], rows, { empty: t("data.noArtifacts") }),
    })}</div>
    <div class="span-6">${card({
      title: t("data.manifest"),
      span: 6,
      body: manifest
        ? `${kvList([
            [t("data.format"), `<span class="mono">${esc(manifest.format)}</span>`],
            [t("data.tool"), esc(manifest.tool)],
            [t("data.generated"), esc(manifest.generated_at)],
            [t("common.rule"), `<span class="mono">${esc(manifest.rule_id)}</span>`],
            [t("data.files"), esc(fmtGrouped(manifest.files.length))],
            [t("data.issues"), manifest.issues?.length ? badge("warn", `${manifest.issues.length}`) : badge("ok", t("common.none"))],
            [t("data.boundErrors"), manifest.bound_errors?.length ? badge("warn", `${manifest.bound_errors.length}`) : badge("ok", t("common.none"))],
          ])}${manifest.issues?.length ? notice("warn", t("data.bundleIssues"), esc(manifest.issues.join(" · "))) : ""}${manifest.warnings?.length ? notice("", t("data.bundleWarnings"), esc(manifest.warnings.slice(0, 6).join(" · "))) : ""}`
        : `<span class="muted">${esc(t("data.noManifest"))}</span>`,
    })}</div>
    <div class="span-6">${card({
      title: t("data.contracts"),
      span: 6,
      body: table([{ label: t("common.file") }, { label: t("data.covers") }], contractList.map(([f, d]) => [`<a class="mono" href="./${esc(f)}" target="_blank" rel="noopener">${esc(f)}</a>`, esc(t(d))])),
    })}</div>
    <div class="span-12">${card({ title: t("data.commands"), span: 12, body: commandDetails })}</div>
    <div class="span-12">${card({ title: t("data.rawFiles"), span: 12, body: rawDetails || `<span class="muted">${esc(t("data.noRaw"))}</span>` })}</div>
  </div>`;
  return viewShell(
    state,
    t("data.title"),
    t("data.description"),
    body,
    `${chip("decoded", t("data.artifactChip", { n: state.artifacts.length }))}${b.manifest ? chip("fixture", t("data.manifestChip")) : ""}`,
    `<button class="btn btn-primary" data-action="open">${esc(t("common.open"))}</button><button class="btn" data-action="clear">${esc(t("common.clearWorkspace"))}</button>`,
  );
}
