// Main analysis views: overview, module inspector, instructions, metering,
// control flow and cost tables.

import {
  esc,
  fmtInt,
  fmtGrouped,
  fmtBytes,
  fmtPermille,
  fmtHex,
  fmtOffset,
  shortSha,
} from "../format.js";
import {
  attachSegments,
  identityFor,
  ruleConsistency,
  segmentsForFunction,
  segmentIndex,
} from "../analysis.js";
import { boundKind, instrumentSummary, isObject, parameterDomainText, sumInts } from "../reports.js";
import { formatSignature, symbolName } from "../wasm.js";
import { t } from "../i18n.js";
import {
  badge,
  bindingFor,
  card,
  chip,
  boundLocation,
  emptyState,
  exportSelector,
  featureLabel,
  functionSelector,
  kvList,
  metric,
  moduleRoleChip,
  notice,
  pageHead,
  reportIssuesSummary,
  reportVersion,
  ruleChip,
  selectedExportFor,
  table,
  verificationLevelText,
} from "./shared.js";
import { gatesFlowSvg, horizontalBarChart, stackedBar } from "./viz.js";

const cmd = (text) => `<span class="mono">${esc(text)}</span>`;
const DEMO_SAMPLE_IDS = ["sandbox_all", "affine_loop", "tail_recursive", "branch_loop_opt"];

function openSampleEmpty(state) {
  const sampleButtons = DEMO_SAMPLE_IDS.map(
    (id) => `<button class="lf-demo" type="button" data-action="live-sample" data-sample-id="${esc(id)}">
      <strong>${esc(t(`live.demo.${id}`))}</strong>
      <span>${esc(t(`live.demo.${id}.detail`))}</span>
    </button>`,
  ).join("");
  return `<div class="grid">
    <div class="span-7">${card({
      title: t("overview.liveQuick"),
      span: 7,
      actions: `<button class="btn btn-primary" data-action="go-live">${esc(t("overview.openLive"))}</button>`,
      body: `<div class="lf-demo-grid">${sampleButtons}</div>`,
    })}</div>
    <div class="span-5">${card({
      title: t("overview.bundleQuick"),
      span: 5,
      body: `<div class="lf-empty-compact">
        <p class="muted small" style="margin:0 0 12px">${esc(t("overview.emptyBody"))}</p>
        <div class="page-actions">
          <button class="btn btn-primary" data-action="open">${esc(t("common.open"))}</button>
          <button class="btn" data-action="sample">${esc(t("common.sampleBundle"))}</button>
          <button class="btn btn-ghost" data-action="go-data">${esc(t("common.viewContracts"))}</button>
        </div>
      </div>`,
    })}</div>
  </div>`;
}

function shell(state, title, description, body, chips = "", actions = "") {
  return `<div class="view-inner">
    ${pageHead({ title, description, chips, actions })}
    ${reportIssuesSummary(bindingFor(state))}
    ${body}
  </div>`;
}

function verifiedChip(b) {
  if (!b.verify) return chip("missing", t("common.notImported"));
  const j = b.verify.report.json;
  if (j.ok) return chip("ok", verificationLevelText(j.verification_level));
  return chip("bad", t("verify.violationsChip", { n: j.violations.length }));
}

function auditChip(b) {
  if (!b.audit) return "";
  const j = b.audit.report.json;
  return j.decision === "pass" ? chip("ok", t("audit.ciPass")) : chip("bad", t("audit.ciFail"));
}

function commandStatus(status) {
  const key = `command.${status}`;
  const text = t(key);
  return text === key ? status : text;
}

function baselineStatus(status) {
  const key = `baseline.${status}`;
  const text = t(key);
  return text === key ? status : text;
}

function auditCard(b) {
  if (!b.audit) return "";
  const j = b.audit.report.json;
  const problems = Array.isArray(j.problems) ? j.problems : [];
  const commands = j.commands ?? {};
  const commandRows = ["bound", "instrument", "verify", ...(commands.admit ? ["admit"] : [])].map((k) => {
    const c = commands[k] ?? {};
    const exit = c.exit_code === null || c.exit_code === undefined ? "—" : `<span class="mono">${esc(fmtInt(c.exit_code))}</span>`;
    return [`<span class="mono">${esc(k)}</span>`, esc(commandStatus(c.status ?? "—")), exit];
  });
  const optionalInt = (v) => (v === null || v === undefined ? "—" : `<span class="mono">${esc(fmtInt(v))}</span>`);
  const signed = (v) => (v === null || v === undefined ? "—" : `<span class="mono">${v > 0 ? "+" : ""}${esc(fmtInt(v))}</span>`);
  const baseline = isObject(j.baseline) ? j.baseline : null;
  const rows = [
    [t("audit.decision"), j.decision === "pass" ? badge("ok", t("audit.pass")) : badge("bad", t("audit.fail"))],
    [t("audit.stage"), `<span class="mono">${esc(j.stage ?? "—")}</span>`],
    [t("audit.module"), `<span class="mono break">${esc(j.module ?? "—")}</span>${j.module_sha256 ? ` · <span class="mono">${esc(shortSha(j.module_sha256))}</span>` : ""}`],
    [t("audit.exportBudget"), `<span class="mono">${esc(j.export ?? "—")}</span> · ${esc(t("audit.budget", { n: j.budget === null || j.budget === undefined ? "—" : fmtInt(j.budget) }))}`],
    [t("audit.bound"), optionalInt(j.bound)],
    [t("audit.verification"), j.verification_ok ? badge("ok", t("audit.ok")) : badge("bad", t("audit.notOk"))],
  ];
  if (Array.isArray(j.invocation_arguments)) {
    rows.push([t("audit.invocation"), `<span class="mono">[${esc(j.invocation_arguments.map(fmtInt).join(", "))}]</span>`]);
  }
  if (j.conditional_admission) {
    rows.push([t("audit.recomputedBound"), optionalInt(j.conditional_admission.recomputed_bound)]);
    rows.push([t("audit.executionScope"), esc(t("audit.admissionScope"))]);
    const claim = b.bounds.find((r) => r.sha256 === j.report_sha256?.bound &&
      r.report.json.expression_hash === j.conditional_admission.expression_hash &&
      r.report.json.constraint_hash === j.conditional_admission.constraint_hash);
    if (claim) rows.push([t("bound.bound"), `<span class="mono">${esc(claim.report.json.expression)}</span>`]);
  }
  if (j.rule_id) {
    rows.push([t("audit.rule"), `<span class="mono">${esc(j.rule_id)}</span>${j.rule_sha256 ? ` · <span class="mono">${esc(shortSha(j.rule_sha256))}</span>` : ""}`]);
  }
  if (j.growth_permille !== null && j.growth_permille !== undefined) {
    rows.push([t("audit.growth"), t("audit.growthValue", { n: `<span class="mono">${esc(fmtInt(j.growth_permille))}</span>` })]);
  }
  if (baseline) {
    const detail =
      baseline.status === "comparable"
        ? t("audit.baselineDetail", {
            from: optionalInt(baseline.bound),
            to: optionalInt(j.bound),
            delta: signed(baseline.bound_delta),
            growth: signed(baseline.growth_delta),
          })
        : `<span class="muted">${esc(baseline.reason || t("audit.notComparable"))}</span>`;
    rows.push([t("audit.baseline"), `${badge(baseline.status === "comparable" ? "ok" : "warn", baselineStatus(baseline.status))} ${detail}`]);
  }
  rows.push([t("audit.run"), `<span class="mono break">${esc(j.run_id ?? "—")}${j.run_dir ? ` · ${esc(j.run_dir)}` : ""}</span>`]);
  return card({
    title: t("audit.title"),
    subtitle: t("audit.subtitle"),
    span: 12,
    body: `${kvList(rows)}${problems.length ? table([{ label: t("audit.problem") }], problems.map((p) => [esc(p)])) : ""}${table([{ label: t("audit.command") }, { label: t("common.status") }, { label: t("audit.exit"), num: true }], commandRows)}`,
  });
}

function boundChip(b) {
  if (!b.original) return chip("missing", t("common.noModule"));
  const map = new Map();
  for (const r of b.bounds) if (!r.report.fatal) map.set(r.report.json.export, r);
  const exports = b.original.module.exports.filter((e) => e.kind === 0);
  if (exports.length === 0) return chip("unsupported", t("common.noExports"));
  let bounded = 0;
  let unbounded = 0;
  let conditional = 0;
  for (const e of exports) {
    const r = map.get(e.name);
    if (!r) continue;
    const kind = boundKind(r.report.json);
    if (kind === "Bounded") bounded++;
    else if (kind === "conditional") conditional++;
    else if (kind === "Unbounded") unbounded++;
  }
  if (bounded + unbounded + conditional === 0) return chip("missing", t("common.notImported"));
  const parts = [
    bounded ? t("overview.boundCount", { b: bounded }) : "",
    conditional ? t("overview.conditionalCount", { c: conditional }) : "",
    unbounded ? t("overview.unboundedCount", { u: unbounded }) : "",
  ].filter(Boolean);
  return chip(unbounded ? "missing" : "ok", parts.join(" · "));
}

export function renderOverview(state) {
  const b = bindingFor(state);
  if (!b.hasWasm && b.reports.length === 0) {
    return shell(state, t("overview.title"), t("overview.description"), openSampleEmpty(state));
  }
  if (!b.hasWasm) {
    const reportRows = b.reports.map((r) => [
      esc(r.name),
      esc(t(`report.${r.report.kind}`)),
      esc(r.report.fatal ? t("common.invalid") : t("common.ok")),
      `<span class="mono">${esc(shortSha(r.report.json?.rule_id ?? r.report.json?.rule?.id ?? "—"))}</span>`,
    ]);
    return shell(
      state,
      t("overview.title"),
      t("overview.reportsOnlyTitle"),
      card({
        title: t("overview.loadedReports"),
        body: table([{ label: t("common.file") }, { label: t("common.type") }, { label: t("overview.reportState") }, { label: t("common.rule") }], reportRows),
      }) +
        `<div style="margin-top:14px">${auditCard(b)}</div>` +
        `<div style="margin-top:14px">${emptyState({
          title: t("overview.loadModuleTitle"),
          body: t("overview.loadModuleBody"),
          actions: `<button class="btn btn-primary" data-action="open">${esc(t("common.openWasm"))}</button>`,
        })}</div>`,
    );
  }

  const m = b.original.module;
  const inst = b.instrument ? instrumentSummary(b.instrument.report) : null;
  const analysis = b.analysis?.report.json ?? null;
  const verify = b.verify?.report.json ?? null;
  const rule = ruleConsistency(b.reports);
  const segments = b.analysis && b.original ? attachSegments(m, b.analysis.report.json) : null;
  const segTotal = segments ? [...segments.values()].reduce((n, s) => n + (s?.segments.length ?? 0), 0) : null;
  const boundRows = [];
  const boundMap = new Map();
  for (const r of b.bounds) if (!r.report.fatal) boundMap.set(r.report.json.export, r);
  const selectedExport = selectedExportFor(state, b);
  const boundRow = (cells, name) =>
    `<tr${selectedExport && selectedExport.name === name ? ' class="is-selected"' : ""}>${cells.map((c) => `<td>${c}</td>`).join("")}</tr>`;
  for (const e of m.exports.filter((x) => x.kind === 0)) {
    const r = boundMap.get(e.name);
    if (!r) {
      boundRows.push(boundRow([`<span class="mono">${esc(e.name)}</span>`, chip("notExecuted", t("common.notExecuted")), "—", `<span class="faint">${esc(t("overview.boundNotImported"))}</span>`], e.name));
    } else {
      const j = r.report.json;
      if (j.result === "Bounded") {
        boundRows.push(boundRow([
          `<span class="mono">${esc(e.name)}</span>`,
          chip("measured", t("overview.bounded")),
          `<span class="mono">${esc(fmtInt(j.bound))}</span>`,
          `<span class="muted">${esc(t("overview.importCalls", { n: fmtInt(j.import_call_cost ?? 0) }))}</span>`,
        ], e.name));
      } else if (boundKind(j) === "conditional") {
        boundRows.push(boundRow([
          `<span class="mono">${esc(e.name)}</span>`,
          chip("measured", t("overview.conditional")),
          `<span class="mono break">${esc(j.expression)}</span>`,
          `<span class="muted">${esc(t("overview.conditionalRun", { domain: parameterDomainText(r.report) || j.constraints || "—" }))}</span>`,
        ], e.name));
      } else {
        boundRows.push(boundRow([
          `<span class="mono">${esc(e.name)}</span>`,
          chip("missing", t("overview.unbounded")),
          `—`,
          `<span class="muted">${esc(j.reason)} · func ${esc(fmtInt(j.func))} @ ${esc(fmtOffset(j.offset))}</span>${boundLocation(m, j.func, j.offset)}`,
        ], e.name));
      }
    }
  }

  const metrics = `
    <div class="metrics">
      ${metric({ label: t("overview.moduleBytes"), value: esc(fmtBytes(m.stats.bytes)), sub: t("prov.decoded"), chipKey: "decoded" })}
      ${metric({ label: t("overview.functions"), value: esc(fmtGrouped(m.stats.functions)), sub: t("overview.functionsSub", { imported: fmtGrouped(m.stats.importedFunctions), defined: fmtGrouped(m.stats.definedFunctions) }), chipKey: "decoded" })}
      ${metric({ label: t("overview.instructions"), value: esc(fmtGrouped(m.stats.instructions)), sub: t("overview.instructionsSub"), chipKey: "decoded" })}
      ${metric({ label: t("overview.chargePoints"), value: inst ? esc(fmtGrouped(inst.chargePoints)) : "—", sub: inst ? t("overview.maxSegmentSub", { n: fmtGrouped(inst.maxSegmentCost) }) : t("overview.instrumentMissing"), chipKey: inst ? "measured" : "missing" })}
      ${metric({ label: t("overview.segmentsMapped"), value: segTotal === null ? "—" : esc(fmtGrouped(segTotal)), sub: analysis ? t("overview.segmentsSub") : t("overview.analysisMissing"), chipKey: analysis ? "measured" : "missing" })}
      ${metric({ label: t("overview.verification"), value: verify ? (verify.ok ? "OK" : t("overview.verificationFailed", { n: verify.violations.length })) : "—", sub: verify ? verificationLevelText(verify.verification_level) : t("overview.verificationSub"), chipKey: verify ? (verify.ok ? "ok" : "bad") : "missing" })}
    </div>`;

  const verificationCard = card({
    title: t("overview.verificationCardTitle"),
    span: 6,
    actions: `<button class="link-btn" type="button" data-action="nav-view" data-view="verify">${esc(t("route.verify"))} →</button>`,
    body: verify
      ? kvList([
          [t("common.result"), verify.ok ? badge("ok", t("common.pass")) : badge("bad", t("common.fail"))],
          [t("overview.level"), esc(verificationLevelText(verify.verification_level))],
          [t("overview.functionsChecked"), `<span class="mono">${esc(fmtInt(verify.stats.functions_checked))}</span>`],
          [t("overview.chargePoints"), `<span class="mono">${esc(fmtInt(verify.stats.charge_points))}</span>`],
          [t("overview.maxSegmentCost"), `<span class="mono">${esc(fmtInt(verify.stats.max_segment_cost))}</span>`],
          [t("overview.violations"), `<span class="mono">${verify.violations.length}</span>`],
          ["erased_sha256", `<span class="mono break">${esc(verify.erased_sha256 || "—")}</span>`],
        ])
      : notice("warn", t("common.notImported"), t("overview.verifyRunCommand", { cmd: cmd("liwenfuel verify metered.wasm --original module.wasm --json") })) +
        `<div style="margin-top:10px">${chip("notExecuted", t("common.notExecuted"))}</div>`,
  });

  const boundCard = card({
    title: t("overview.boundCardTitle"),
    span: 6,
    actions: `<button class="link-btn" type="button" data-action="nav-view" data-view="bound">${esc(t("route.bound"))} →</button>`,
    body: `${exportSelector(state, b)}${table(
      [{ label: t("bound.export") }, { label: t("bound.result") }, { label: t("overview.boundValue"), num: true }, { label: t("common.details") }],
      boundRows,
      { empty: t("common.noExports") },
    )}`,
  });

  const instrumentCard = card({
    title: t("overview.instrumentCardTitle"),
    span: 7,
    actions: `<button class="link-btn" type="button" data-action="nav-view" data-view="metering">${esc(t("route.metering"))} →</button>`,
    body: inst
      ? `${kvList([
          [t("common.rule"), `<span class="mono">${esc(inst.ruleId)}</span>`],
          [t("overview.ruleSha"), `<span class="mono break">${esc(inst.ruleSha256 || "—")}</span>`],
          [t("overview.policyEnforcement"), `${esc(inst.policy)} / ${esc(inst.enforcement || "—")}`],
          [t("overview.emit"), esc(inst.emit)],
          [t("overview.chargePoints"), `<span class="mono">${esc(fmtGrouped(inst.chargePoints))}</span>`],
          [t("overview.maxSegmentCost"), `<span class="mono">${esc(fmtGrouped(inst.maxSegmentCost))}</span>`],
          [t("overview.maxOverrun"), inst.maxOverrunFuel === null ? "—" : `<span class="mono">${esc(fmtInt(inst.maxOverrunFuel))}</span>`],
          [t("overview.inputToOutput"), `${esc(fmtBytes(inst.inputBytes))} → ${esc(fmtBytes(inst.outputBytes))}`],
          [t("common.growth"), esc(fmtPermille(inst.growthPermille))],
        ])}${inst.warnings.length ? notice("warn", t("overview.warnings"), esc(inst.warnings.join(" · "))) : ""}`
      : notice("warn", t("common.notImported"), t("overview.instrumentRunCommand", { cmd: cmd("liwenfuel instrument module.wasm -o metered.wasm --report instrument.json") })) +
        `<div style="margin-top:10px">${chip("notExecuted", t("common.notExecuted"))}</div>`,
  });

  const identityCard = card({
    title: t("overview.identityCardTitle"),
    span: 5,
    actions: `<button class="link-btn" type="button" data-action="nav-view" data-view="policy">${esc(t("route.policy"))} →</button>`,
    body: `${kvList([
      [t("overview.moduleSha"), `<span class="mono break">${esc(b.original.sha256 ?? "—")}</span>`],
      [t("overview.instrumentInput"), b.instrument ? identityNote(identityFor(b.original, b.instrument.report)) : '<span class="faint">—</span>'],
      [t("overview.analysisSource"), b.analysis ? identityNote(identityFor(b.original, b.analysis.report)) : '<span class="faint">—</span>'],
      [t("rule.consistency"), rule.consistent ? badge("ok", t("common.consistent")) : badge("warn", t("common.differs"))],
      [t("rule.ids"), `<span class="mono break">${esc(rule.ids.join(", ") || "—")}</span>`],
    ])}${!rule.consistent ? notice("warn", t("rule.identityDiffers"), esc(t("rule.identityDiffersBody"))) : ""}`,
  });

  const pipelineCard = card({
    title: t("overview.pipelineGates"),
    span: 6,
    body: gatesFlowSvg([
      { id: "Decode", label: fmtBytes(m.stats.bytes), state: "ok" },
      { id: "Meter", label: inst ? fmtGrouped(inst.chargePoints) : "—", state: inst ? "ok" : "idle" },
      { id: "Verify", label: verify ? (verify.ok ? "pass" : "fail") : "—", state: verify ? (verify.ok ? "ok" : "bad") : "idle" },
      { id: "Bound", label: boundMap.size ? String(boundMap.size) : "—", state: boundMap.size ? "ok" : "idle" },
      { id: "Audit", label: b.audit ? b.audit.report.json.decision : "—", state: b.audit ? (b.audit.report.json.decision === "pass" ? "ok" : "bad") : "idle" },
    ]),
  });

  const sectionCard = card({
    title: t("overview.sectionLayout"),
    span: 6,
    body: stackedBar(m.sections.map((s) => ({ label: s.name, value: s.size, display: fmtBytes(s.size) }))),
  });

  const compactLegend = `<div class="lf-prov-strip">${["measured", "decoded", "missing", "notExecuted", "unsupported", "notComparable", "fixture"]
    .map((k) => chip(k))
    .join("")}</div>`;

  const version = reportVersion(b.instrument?.report ?? b.verify?.report ?? b.analysis?.report);
  const headChips = [
    moduleRoleChip(b.original),
    selectedExport ? chip("decoded", t("app.exportChip", { name: selectedExport.name })) : "",
    b.original.source === "fixture" ? chip("fixture", t("app.bundledSample")) : "",
    chip("decoded", version.label, version.detail),
    verifiedChip(b),
    boundChip(b),
    auditChip(b),
    b.metered ? chip("structural", t("app.meteredLoaded")) : "",
  ]
    .filter(Boolean)
    .join("");

  return shell(
    state,
    b.original.name,
    t("overview.description"),
    `<div class="grid">
      <div class="span-12">${metrics}</div>
      ${pipelineCard}
      ${sectionCard}
      ${auditCard(b)}
      ${verificationCard}
      ${boundCard}
      ${instrumentCard}
      ${identityCard}
      <div class="span-12">${compactLegend}</div>
    </div>`,
    headChips,
    `<button class="btn btn-primary" data-action="go-live">${esc(t("overview.openLive"))}</button><button class="btn" data-action="open">${esc(t("common.openMore"))}</button>`,
  );
}

function identityNote(identity) {
  if (!identity) return "";
  if (identity.status === "match") {
    return `${badge("ok", t("common.match"))} <span class="muted mono">${esc(identity.vars?.sha ?? shortSha(identity.sha))}</span>`;
  }
  const key = identity.key ?? (identity.status === "mismatch" ? "common.mismatch" : "common.unbound");
  const tone = identity.status === "mismatch" ? "bad" : "warn";
  const text = t(key, { ...(identity.vars ?? {}), detail: identity.detail ?? "" });
  return `${badge(tone, t(identity.status === "mismatch" ? "common.mismatch" : "common.unbound"))} <span class="muted">${esc(text)}</span>`;
}

export function renderModule(state) {
  const b = bindingFor(state);
  if (!b.hasWasm) {
    return shell(state, t("route.module"), t("module.description"), emptyState({ title: t("module.emptyTitle"), body: t("module.emptyBody"), actions: `<button class="btn btn-primary" data-action="open">${esc(t("common.open"))}</button>` }));
  }
  const m = b.original.module;
  const sectionRows = m.sections.map((s) => [
    `<span class="mono">${esc(fmtInt(s.id))}</span>`,
    esc(s.name),
    `<span class="mono">${esc(fmtInt(s.offset))}</span>`,
    `<span class="mono">${esc(fmtHex(s.offset))}</span>`,
    `<span class="mono">${esc(fmtGrouped(s.size))}</span>`,
    s.count === null ? "—" : `<span class="mono">${esc(fmtGrouped(s.count))}</span>`,
  ]);
  const importRows = m.imports.map((im) => [
    esc(im.kindName),
    `<span class="mono">${esc(im.module)}.${esc(im.field)}</span>`,
    descText(im),
  ]);
  const exportRows = m.exports.map((e) => [
    esc(e.kindName),
    `<span class="mono">${esc(e.name)}</span>`,
    `<span class="mono">${esc(fmtInt(e.index))}</span>`,
    e.kind === 0 ? esc(symbolName(m, e.index)) : "—",
  ]);
  const functionRows = m.definedFunctions.map((fn) => {
    const type = m.types[fn.typeIndex];
    return [
      `<span class="mono">${esc(fmtInt(fn.codeIndex))}</span>`,
      `<span class="mono">${esc(fmtInt(fn.index))}</span>`,
      `<span class="mono">${esc(fmtInt(fn.typeIndex))}</span>`,
      `<span class="mono">${esc(formatSignature(type))}</span>`,
      `<span class="mono">${esc(fmtGrouped(fn.body?.instrs.length ?? 0))}</span>`,
      fn.exportNames.length ? fn.exportNames.map((n) => `<span class="badge info">${esc(n)}</span>`).join(" ") : `<span class="faint">${esc(t("common.unexported"))}</span>`,
      `<button class="link-btn" data-action="open-instructions" data-code="${fn.codeIndex}">${esc(t("common.viewInstructions"))}</button>`,
    ];
  });
  const featureRows = [...m.features.entries()].map(([key, v]) => [
    `<span class="badge info">${esc(featureLabel(key))}</span>`,
    esc(v.evidence.join(" · ") || t("module.present")),
  ]);
  const diagnostics = m.diagnostics.length
    ? table(
        [{ label: t("module.severity") }, { label: t("verify.code") }, { label: t("module.func") }, { label: t("common.offset") }, { label: t("module.message") }],
        m.diagnostics.map((d) => [
          esc(d.severity),
          `<span class="mono">${esc(d.code)}</span>`,
          d.func === undefined ? "—" : `<span class="mono">${esc(fmtInt(d.func))}</span>`,
          d.offset === undefined || d.offset < 0 ? "—" : `<span class="mono">${esc(fmtOffset(d.offset))}</span>`,
          esc(d.message),
        ]),
        { empty: t("module.noDiagnostics") },
      )
    : `<span class="muted">${esc(t("module.noDiagnostics"))}</span>`;

  const classCounts = new Map();
  for (const fn of m.definedFunctions) {
    for (const ins of fn.body?.instrs ?? []) {
      const k = ins.klass ?? "K0";
      classCounts.set(k, (classCounts.get(k) ?? 0) + 1);
    }
  }
  const classSegs = ["K0", "K1", "K2", "K3", "K4", "K5"]
    .map((k) => ({ label: k, value: classCounts.get(k) ?? 0 }))
    .filter((s) => s.value > 0);
  const sectionSegs = m.sections.map((s) => ({ label: s.name, value: s.size, display: fmtBytes(s.size) }));

  const body = `<div class="grid">
    <div class="span-12">${card({
      title: t("module.summary"),
      span: 12,
      body: `<div class="metrics metrics-4">
        ${metric({ label: t("common.bytes"), value: esc(fmtBytes(m.stats.bytes)), chipKey: "decoded" })}
        ${metric({ label: t("module.types"), value: esc(fmtGrouped(m.stats.types)), chipKey: "decoded" })}
        ${metric({ label: t("overview.functions"), value: esc(fmtGrouped(m.stats.functions)), sub: t("overview.functionsSub", { imported: fmtGrouped(m.stats.importedFunctions), defined: fmtGrouped(m.stats.definedFunctions) }), chipKey: "decoded" })}
        ${metric({ label: t("module.exports"), value: esc(fmtGrouped(m.stats.exports)), chipKey: "decoded" })}
        ${metric({ label: t("module.globals"), value: esc(fmtGrouped(m.stats.globals)), chipKey: "decoded" })}
        ${metric({ label: t("module.memoriesTables"), value: `${esc(fmtInt(m.stats.memories))} / ${esc(fmtInt(m.stats.tables))}`, chipKey: "decoded" })}
        ${metric({ label: t("overview.instructions"), value: esc(fmtGrouped(m.stats.instructions)), chipKey: "decoded" })}
        ${metric({ label: t("module.customSections"), value: esc(fmtGrouped(m.stats.customSections)), chipKey: "decoded" })}
      </div>`,
    })}</div>
    <div class="span-6">${card({ title: t("module.sectionFootprint"), span: 6, body: stackedBar(sectionSegs) })}</div>
    <div class="span-6">${card({ title: t("module.classDistribution"), span: 6, body: stackedBar(classSegs) })}</div>
    <div class="span-7">${card({ title: t("module.sections"), span: 7, body: table([{ label: t("module.id") }, { label: t("common.name") }, { label: t("common.offset") }, { label: t("common.hex") }, { label: t("common.bytes"), num: true }, { label: t("common.entries"), num: true }], sectionRows) })}</div>
    <div class="span-5">${card({
      title: t("module.featureProfile"),
      span: 5,
      body: featureRows.length ? table([{ label: t("module.feature") }, { label: t("module.evidence") }], featureRows) : `<span class="muted">${esc(t("module.noFeatures"))}</span>`,
    })}</div>
    <div class="span-6">${card({ title: t("module.imports"), span: 6, body: table([{ label: t("common.kind") }, { label: t("module.moduleField") }, { label: t("module.descriptor") }], importRows, { empty: t("module.noImports") }) })}</div>
    <div class="span-6">${card({ title: t("module.exports"), span: 6, body: table([{ label: t("common.kind") }, { label: t("common.name") }, { label: t("common.index"), num: true }, { label: t("common.function") }], exportRows, { empty: t("module.noExports") }) })}</div>
    <div class="span-12">${card({
      title: t("module.functionBodies"),
      span: 12,
      body: table([{ label: t("module.code"), num: true }, { label: t("module.func"), num: true }, { label: t("common.type"), num: true }, { label: t("module.signature") }, { label: t("module.instrs"), num: true }, { label: t("module.exports") }, { label: "" }], functionRows, { empty: t("common.noDefinedFunctions") }),
    })}</div>
    <div class="span-12">${card({ title: t("module.decoderDiagnostics"), span: 12, body: diagnostics })}</div>
    <div class="span-12">${card({ title: t("module.customContent"), span: 12, body: m.customs.length ? table([{ label: t("common.name") }, { label: t("common.offset") }, { label: t("common.bytes"), num: true }], m.customs.map((c) => [esc(c.name || t("module.emptyCustom")), `<span class="mono">${esc(fmtInt(c.offset))}</span>`, `<span class="mono">${esc(fmtGrouped(c.size))}</span>`])) : `<span class="muted">${esc(t("module.noCustom"))}</span>` })}</div>
  </div>`;

  return shell(
    state,
    t("route.module"),
    t("module.description"),
    body,
    `${moduleRoleChip(b.original)}${b.original.source === "fixture" ? chip("fixture", t("app.sampleChip")) : ""}`,
    `<button class="btn" data-action="open">${esc(t("common.open"))}</button><button class="btn" data-action="go-instructions">${esc(t("route.instructions"))}</button>`,
  );
}

function descText(im) {
  const d = im.desc;
  if (!d) return "—";
  if (im.kind === 0) return `<span class="mono">type #${esc(fmtInt(d.typeIndex))}</span>`;
  if (im.kind === 1) return `<span class="mono">${esc(d.elemTypeName)} ${esc(descLimits(d))}</span>`;
  if (im.kind === 2) return `<span class="mono">${esc(descLimits(d))}</span>`;
  if (im.kind === 3) return `<span class="mono">${esc(d.valTypeName)} ${esc(d.mutable ? t("module.mutable") : t("module.const"))}</span>`;
  return "—";
}

function descLimits(d) {
  return `min=${d.min}${d.max === null ? "" : ` max=${d.max}`}`;
}

export function renderInstructions(state) {
  const b = bindingFor(state);
  if (!b.hasWasm) {
    return shell(state, t("route.instructions"), t("instr.description"), emptyState({ title: t("instr.emptyTitle"), body: t("instr.emptyBody"), actions: `<button class="btn btn-primary" data-action="open">${esc(t("common.open"))}</button>` }));
  }
  const m = b.original.module;
  const fns = m.definedFunctions;
  const codeIndex = Math.min(Math.max(0, state.selectedFunction ?? 0), Math.max(0, fns.length - 1));
  const fn = fns[codeIndex];
  if (!fn) {
    return shell(state, t("route.instructions"), "", emptyState({ title: t("instr.noFunctionsTitle"), body: t("instr.noFunctionsBody") }));
  }
  const segEntry = segmentsForFunction(b.analysis?.report.json, codeIndex);
  const analysisJson = segEntry ? b.analysis.report.json : null;
  const byInstr = segEntry ? segmentIndex(segEntry.segments, fn.body.instrs.length) : null;
  const costTable = b.costTable?.report.json;
  const tableWeights = new Map((costTable?.entries ?? []).map((entry) => [entry.opcode, entry.segment_cost ?? entry.cost]));
  const query = (state.instructionQuery ?? "").trim().toLowerCase();
  const classFilter = state.instrClassFilter || "all";
  const rows = [];
  let shown = 0;
  let segmentStarts = 0;
  for (const instr of fn.body.instrs) {
    const seg = byInstr?.[instr.index] ?? null;
    const isStart = seg && seg.startIndex === instr.index;
    if (isStart) segmentStarts++;
    const text = `${instr.index} ${instr.offset} ${instr.name} ${instr.immText}`.toLowerCase();
    const matchQuery = !query || text.includes(query);
    const matchClass = classFilter === "all"
      ? true
      : classFilter === "charge"
        ? Boolean(isStart)
        : instr.klass === classFilter;
    const visible = matchQuery && matchClass;
    if (visible) shown++;
    const costCell = !analysisJson
      ? chip("missing", t("instr.noAnalysis"))
      : isStart
        ? `<span class="seg-marker${seg.offsetDelta ? " warn" : ""}">${esc(t("instr.charge", { n: fmtInt(seg.cost) }))}</span>${seg.offsetDelta ? ` <span class="muted small">${esc(t("instr.reportOffset", { offset: fmtOffset(seg.offset), delta: fmtInt(seg.offsetDelta) }))}</span>` : ""}`
        : seg
          ? `<span class="faint">${esc(t("instr.inSegment", { n: fmtInt(seg.startIndex) }))}</span>`
          : `<span class="faint">${esc(t("instr.noChargePoint"))}</span>`;
    const isFocused = state.selectedInstrIndex === instr.index;
    rows.push(
      `<tr id="instruction-${instr.index}" tabindex="-1" data-action="select-instr" data-instr-index="${instr.index}" data-instr="${instr.index}" data-search="${esc(text)}"${visible ? "" : ' hidden'} class="${[isStart ? "seg-start" : "", isFocused ? "is-selected" : ""].filter(Boolean).join(" ")}">
        <td class="num mono">${esc(fmtInt(instr.index))}</td>
        <td class="num mono" title="${esc(fmtHex(instr.offset))}">${esc(fmtInt(instr.offset))}</td>
        <td class="code">${esc(fmtHex(instr.code, instr.opcode === 0xfc ? 4 : 2))}</td>
        <td class="code">${esc(instr.name)}</td>
        <td class="code">${esc(instr.immText || "—")}</td>
        <td><span class="lf-klass lf-klass-${esc(instr.klass)}">${esc(instr.klass)}</span> <span class="badge info">${esc(instr.feature)}</span></td>
        ${costTable ? `<td class="num mono">${esc(fmtInt(tableWeights.get(instr.code)))}</td>` : ""}
        <td>${costCell}</td>
      </tr>`,
    );
  }
  const activeInstr =
    state.selectedInstrIndex !== null && state.selectedInstrIndex >= 0
      ? fn.body.instrs[state.selectedInstrIndex] ?? null
      : null;
  const activeSeg = activeInstr ? byInstr?.[activeInstr.index] ?? null : null;
  const inspectorBar = activeInstr
    ? `<div class="lf-instr-inspector">
        <div class="lf-insp-main">
          <span class="badge info">${esc(t("instr.selected"))} #${esc(fmtInt(activeInstr.index))}</span>
          <span class="lf-insp-op">${esc(activeInstr.name)}</span>
          <span class="mono muted">@${esc(fmtInt(activeInstr.offset))} (${esc(fmtHex(activeInstr.offset))})</span>
          <span class="lf-klass lf-klass-${esc(activeInstr.klass)}">${esc(activeInstr.klass)}</span>
          ${activeInstr.immText ? `<span class="badge mono">${esc(t("instr.immediates"))}: ${esc(activeInstr.immText)}</span>` : ""}
          ${activeSeg ? `<span class="seg-marker">${esc(t("instr.segment"))} @${esc(fmtInt(activeSeg.startIndex))} · ${esc(fmtInt(activeSeg.cost))}</span>` : ""}
          ${costTable ? `<span class="badge mono">w=${esc(fmtInt(tableWeights.get(activeInstr.code) ?? 0))}</span>` : ""}
        </div>
        <div class="chips">
          <button type="button" class="link-btn" data-action="go-metering">${esc(t("instr.inspectMetering"))} →</button>
          <button type="button" class="link-btn" data-action="go-control">${esc(t("instr.inspectControl"))} →</button>
          <button type="button" class="link-btn" data-action="clear-instr">${esc(t("instr.clearSelection"))}</button>
        </div>
      </div>`
    : "";
  const classPills = `<div class="lf-pill-bar">
    <button type="button" class="lf-pill${classFilter === "all" ? " is-active" : ""}" data-action="instr-class-filter" data-klass="all">${esc(t("instr.filterAll"))}</button>
    ${analysisJson ? `<button type="button" class="lf-pill${classFilter === "charge" ? " is-active" : ""}" data-action="instr-class-filter" data-klass="charge">${esc(t("instr.filterCharge"))}</button>` : ""}
    ${["K0", "K1", "K2", "K3", "K4", "K5"].map((k) => `<button type="button" class="lf-pill mono${classFilter === k ? " is-active" : ""}" data-action="instr-class-filter" data-klass="${k}">${k}</button>`).join("")}
  </div>`;
  const deltas = segEntry?.segments.filter((s) => s.offsetDelta).length ?? 0;
  const offsetNotice =
    deltas > 0
      ? notice("warn", t("instr.offsetNoticeTitle"), esc(t("instr.offsetNoticeBody", { n: fmtInt(deltas) })))
      : "";
  const body = `<div class="grid">
    <div class="span-12">${card({
      title: t("instr.function"),
      span: 12,
      body: `${functionSelector(state, b, codeIndex)}
      <div class="metrics" style="margin-top:12px">
        ${metric({ label: t("overview.instructions"), value: esc(fmtGrouped(fn.body.instrs.length)), chipKey: "decoded" })}
        ${metric({ label: t("instr.segments"), value: analysisJson ? esc(fmtGrouped(segEntry?.segments.length ?? 0)) : "—", chipKey: analysisJson ? "measured" : "missing" })}
        ${metric({ label: t("instr.sumCosts"), value: analysisJson ? esc(fmtGrouped(sumInts(segEntry.segments.map((s) => s.cost)))) : "—", chipKey: analysisJson ? "measured" : "missing" })}
        ${metric({ label: t("instr.bodyBytes"), value: esc(fmtBytes(fn.body.size)), chipKey: "decoded" })}
      </div>
      ${offsetNotice}`,
    })}</div>
    <div class="span-12">${card({
      title: t("instr.streamTitle"),
      span: 12,
      actions: `<div class="toolbar" style="margin:0">${classPills}<input id="instruction-search" type="search" aria-label="${esc(t("instr.filterPlaceholder"))}" placeholder="${esc(t("instr.filterPlaceholder"))}" value="${esc(state.instructionQuery ?? "")}" /><span class="muted small" id="instruction-count">${esc(t("instr.count", { shown: fmtInt(shown), total: fmtInt(fn.body.instrs.length) }))}</span></div>`,
      pad0: true,
      body: `${inspectorBar}${table([{ label: t("instr.colIndex"), num: true }, { label: t("common.offset"), num: true }, { label: t("instr.colOpcode") }, { label: t("instr.colMnemonic") }, { label: t("instr.colImmediates") }, { label: t("instr.colFeature") }, ...(costTable ? [{ label: t("instr.tableWeight"), num: true }] : []), { label: t("instr.colCharge") }], rows, { empty: t("instr.noInstructions") })}`,
    })}</div>
  </div>`;
  return shell(
    state,
    t("instr.titleWithCode", { code: codeIndex }),
    `${fn.exportNames.join(", ") || t("common.unexported")} · ${formatSignature(m.types[fn.typeIndex])}`,
    body,
    `${chip("decoded", t("instr.chipStructural"))}${ruleChip(b)}${analysisJson ? chip("measured", t("instr.chipSegments")) : chip("missing", t("instr.chipNoAnalysis"))}`,
    `<button class="btn" data-action="go-metering">${esc(t("route.metering"))}</button><button class="btn" data-action="go-control">${esc(t("route.control"))}</button>`,
  );
}

export function renderMetering(state) {
  const b = bindingFor(state);
  if (!b.hasWasm) {
    return shell(state, t("route.metering"), t("metering.description"), emptyState({ title: t("metering.emptyTitle"), body: t("metering.emptyBody"), actions: `<button class="btn btn-primary" data-action="open">${esc(t("common.open"))}</button>` }));
  }
  const m = b.original.module;
  const codeIndex = Math.min(Math.max(0, state.selectedFunction ?? 0), Math.max(0, m.definedFunctions.length - 1));
  const analysisJson = b.analysis?.report.json ?? null;
  const instrument = b.instrument?.report.json ?? null;
  const entry = analysisJson ? segmentsForFunction(analysisJson, codeIndex) : null;
  const fn = m.definedFunctions[codeIndex];
  if (!entry) {
    return shell(
      state,
      t("route.metering"),
      t("metering.needBundleSub"),
      `${card({
        title: t("metering.needBundleTitle"),
        span: 12,
        body: notice("warn", t("prov.missing"), t("metering.needBundleNotice", { cmd: `<span class="mono">tools/collect.mjs</span>` })) +
          `<div style="margin-top:12px"><button class="btn" data-action="sample">${esc(t("common.sampleBundle"))}</button></div>`,
      })}`,
    );
  }
  const maxCost = entry.segments.reduce((max, s) => Math.max(max, Number(s.cost)), 1);
  const total = sumInts(entry.segments.map((s) => s.cost));
  const locate = (index) => `<button class="link-btn mono" data-action="open-instructions" data-code="${codeIndex}" data-instr-index="${index}">${esc(fmtInt(index))}</button>`;
  const segmentRows = entry.segments.map((s) => [
    locate(s.startIndex),
    `<span class="mono">${esc(fmtInt(s.startIndex))}–${esc(fmtInt(s.startIndex + s.length - 1))}${s.lengthSource === "inferred" ? `<span class="faint"> (${esc(t("metering.inferred"))})</span>` : ""}</span>`,
    `<span class="mono">${esc(fmtOffset(s.offset))}</span>`,
    s.decodedOffset === null ? "—" : `<span class="mono">${esc(fmtOffset(s.decodedOffset))}</span>`,
    s.offsetDelta ? badge("warn", `Δ ${fmtInt(s.offsetDelta)}`) : badge("ok", t("metering.match")),
    `<span class="seg-marker">${esc(fmtInt(s.cost))}</span>`,
    [s.isLoopHead && t("metering.loopHead"), s.isEntry && t("metering.entry"), s.checkAfterCharge && t("metering.checkAfterCharge"), s.last && t("metering.inferredEnd")].filter(Boolean).map(esc).join(" · "),
  ]);
  const helpers = entry.dynamicSites;
  const helperRows = helpers?.map((site) => [locate(site.index), esc(fmtOffset(site.offset)), esc(site.helper)]);
  const segChart = horizontalBarChart(
    entry.segments.map((s) => ({
      label: `#${s.startIndex} @${s.offset}`,
      value: Number(s.cost),
      display: fmtInt(s.cost),
      tone: s.isLoopHead ? "warn" : "accent",
      actionAttrs: `data-action="open-instructions" data-code="${codeIndex}" data-instr-index="${s.startIndex}"`,
    })),
    { onClickAction: true, maxBars: 16 },
  );
  const dynamic = instrument?.plan?.dynamic_sites ?? null;
  const body = `<div class="grid">
    <div class="span-12">${card({
      title: t("metering.plan"),
      span: 12,
      body: `${functionSelector(state, b, codeIndex)}
      <div class="metrics" style="margin-top:12px">
        ${metric({ label: t("metering.segments"), value: esc(fmtGrouped(entry.segments.length)), chipKey: "measured" })}
        ${metric({ label: t("metering.sumCosts"), value: esc(fmtGrouped(total)), sub: t("metering.sumCostsSub"), chipKey: "measured" })}
        ${metric({ label: t("metering.maxSegment"), value: instrument ? esc(fmtGrouped(instrument.plan.max_segment_cost)) : "—", chipKey: instrument ? "measured" : "missing" })}
        ${metric({ label: t("metering.dynamicSites"), value: dynamic ? t("metering.dynamicValue", { grow: fmtInt(dynamic.grow), bulk8: fmtInt(dynamic.bulk8), bulk1: fmtInt(dynamic.bulk1) }) : "—", sub: t("metering.dynamicSub"), chipKey: dynamic ? "measured" : "missing" })}
        ${metric({ label: t("metering.flatTable"), value: instrument ? esc(fmtGrouped(instrument.plan.flat_table_ops)) : "—", chipKey: instrument ? "measured" : "missing" })}
      </div>`,
    })}</div>
    <div class="span-12">${card({
      title: t("metering.chargePoints"),
      span: 12,
      body: table([{ label: t("metering.startIdx"), num: true }, { label: t("metering.instrRange") }, { label: t("metering.reportOffset") }, { label: t("metering.decodedOffset") }, { label: t("metering.offsetCheck") }, { label: t("metering.cost"), num: true }, { label: t("metering.flags") }], segmentRows),
    })}</div>
    <div class="span-7">${card({
      title: t("metering.costDistribution"),
      span: 7,
      body: segChart || `<span class="muted small">${esc(t("common.noRows"))}</span>`,
    })}</div>
    <div class="span-5">${card({
      title: t(helpers ? "metering.helpers" : "metering.notReportedTitle"),
      span: 5,
      body: helperRows ? table([{ label: t("metering.startIdx") }, { label: t("common.offset") }, { label: t("metering.helper") }], helperRows) : chip("notExecuted", t("metering.chipCheckpoints")),
    })}</div>
  </div>`;
  return shell(
    state,
    t("metering.titleWithCode", { code: codeIndex }),
    t("metering.description"),
    body,
    `${chip("measured", t("metering.chipSegments"))}${helpers ? chip("measured", t("metering.strictPlan")) : chip("missing", t("metering.chipCheckpoints"))}`,
    `<button class="btn" data-action="go-instructions">${esc(t("route.instructions"))}</button><button class="btn" data-action="go-control">${esc(t("route.control"))}</button>`,
  );
}

export function renderControl(state) {
  const b = bindingFor(state);
  if (!b.hasWasm) {
    return shell(state, t("route.control"), t("control.description"), emptyState({ title: t("control.emptyTitle"), body: t("control.emptyBody"), actions: `<button class="btn btn-primary" data-action="open">${esc(t("common.open"))}</button>` }));
  }
  const m = b.original.module;
  const codeIndex = Math.min(Math.max(0, state.selectedFunction ?? 0), Math.max(0, m.definedFunctions.length - 1));
  const fn = m.definedFunctions[codeIndex];
  if (!fn) return shell(state, t("route.control"), "", emptyState({ title: t("control.noFunctionsTitle"), body: t("control.noFunctionsBody") }));
  const analysisJson = b.analysis?.report.json ?? null;
  const segEntry = analysisJson ? segmentsForFunction(analysisJson, codeIndex) : null;
  const byInstr = segEntry ? segmentIndex(segEntry.segments, fn.body.instrs.length) : null;
  const calls = fn.calls ?? [];
  const worst = segEntry?.worstPath;
  const callRows = calls.map((c) => [
    `<span class="mono">${esc(fmtInt(c.instr))}</span>`,
    `<span class="mono">${esc(fmtOffset(c.offset))}</span>`,
    `<span class="mono">${esc(c.opcode)}</span>`,
    c.kind === "direct" ? `<span class="mono">${esc(c.targetName)}</span> (func #${esc(fmtInt(c.target))})` : `<span class="badge warn">${esc(t("control.indirect"))}</span>`,
  ]);
  const body = `<div class="grid">
    <div class="span-12">${card({
      title: t("control.treeTitle"),
      span: 12,
      body: `${functionSelector(state, b, codeIndex)}<div class="cfg" style="margin-top:12px">${renderTree(fn.tree, byInstr)}</div>`,
    })}</div>
    <div class="span-7">${card({
      title: t("control.callEdges"),
      span: 7,
      body: table([{ label: t("control.instr"), num: true }, { label: t("common.offset") }, { label: t("control.opcode") }, { label: t("control.target") }], callRows, { empty: t("control.noCalls") }),
    })}</div>
    <div class="span-5">${card({
      title: t("control.worstPath"),
      span: 5,
      body: worst?.result === "Bounded"
        ? kvList([[t("overview.bounded"), esc(fmtInt(worst.bound))], [t("overview.importCalls", { n: fmtInt(worst.import_call_cost) }), esc(t("control.hostExcluded"))]])
        : worst?.result === "Unbounded"
          ? notice("warn", t("overview.unbounded"), `${esc(worst.reason)}${worst.offset >= 0 ? ` · ${esc(fmtOffset(worst.offset))}` : ""}`)
          : `${chip("notExecuted", t("common.notExecuted"))}`,
    })}</div>
  </div>`;
  return shell(
    state,
    t("control.titleWithCode", { code: codeIndex }),
    `${fn.exportNames.join(", ") || t("common.unexported")} · ${formatSignature(m.types[fn.typeIndex])}`,
    body,
    chip("decoded", t("control.chipStructural")),
    `<button class="btn" data-action="go-instructions">${esc(t("route.instructions"))}</button>`,
  );
}

function renderTree(node, byInstr) {
  if (!node) return "";
  if (node.type === "instr") {
    const ins = node.instr;
    const seg = byInstr?.[ins.index];
    const targets = ins.targets?.filter(Boolean) ?? [];
    const edge = targets.length
      ? `<span class="cfg-edge">→ ${targets.map((x) => `${esc(x.label)}${x.endIndex >= 0 ? ` (${esc(t("control.nodeEnd", { n: fmtInt(x.endIndex) }))})` : ""}`).join(", ")}</span>`
      : "";
    return `<div class="cfg-instr"><span class="mono">${esc(fmtInt(ins.index))}</span><span class="faint">${esc(fmtOffset(ins.offset))}</span><span class="mono">${esc(ins.name)}</span><span>${esc(ins.immText)}</span>${seg && seg.startIndex === ins.index ? `<span class="seg-marker">${esc(t("instr.charge", { n: fmtInt(seg.cost) }))}</span>` : ""}${edge}</div>`;
  }
  const label = node.type === "func" ? t("control.nodeFunction") : `${node.type} @${node.startIndex}`;
  const header = `<div class="cfg-title"><span class="badge ${node.type === "func" ? "info" : ""}">${esc(label)}</span>${node.endIndex >= 0 ? `<span class="faint small">${esc(t("control.nodeEnd", { n: fmtInt(node.endIndex) }))}</span>` : ""}${node.instr?.immText ? `<span class="mono">${esc(node.instr.immText)}</span>` : ""}</div>`;
  const children = (node.children ?? []).map((c) => renderTree(c, byInstr)).join("");
  const elseChildren = (node.elseChildren ?? []).length
    ? `<div class="cfg-instr"><span class="badge">${esc(t("control.nodeElse"))}</span></div>${node.elseChildren.map((c) => renderTree(c, byInstr)).join("")}`
    : "";
  return `<div class="cfg-node${node.type === "func" ? "" : " nested"}">${header}${children}${elseChildren}</div>`;
}

export function renderCost(state) {
  const b = bindingFor(state);
  const instrument = b.instrument?.report.json ?? null;
  const costTable = b.costTable?.report.json ?? null;
  const m = b.original?.module ?? null;
  const hasConditionalBound = b.bounds.some((r) => !r.report.fatal && boundKind(r.report.json) === "conditional");
  if (!costTable && !instrument && !m && !hasConditionalBound) {
    return shell(state, t("route.cost"), t("cost.description"), emptyState({ title: t("cost.emptyTitle"), body: t("cost.emptyBody"), actions: `<button class="btn btn-primary" data-action="open">${esc(t("common.open"))}</button>` }));
  }
  const analysisJson = b.analysis?.report.json ?? null;
  const counts = m ? m.opcodeCounts : new Map();
  const features = new Map();
  for (const f of m?.definedFunctions ?? []) {
    for (const instr of f.body?.instrs ?? []) features.set(instr.code, instr.feature);
  }
  const costMap = new Map((costTable?.entries ?? []).map((e) => [e.opcode, e]));
  const costSort = state.costSort || "uses";
  const rows = [...counts.entries()]
    .map(([code, count]) => {
      const entry = costMap.get(code);
      const cost = entry?.cost ?? null;
      return {
        code,
        name: entry?.name ?? `0x${code.toString(16)}`,
        count,
        cost,
        totalCost: cost === null ? 0 : count * Number(cost),
        segmentCost: entry?.segment_cost ?? null,
        feature: features.get(code) ?? "",
      };
    })
    .sort((a, b2) => {
      if (costSort === "total") return b2.totalCost - a.totalCost || b2.count - a.count;
      if (costSort === "code") return a.code - b2.code;
      return b2.count - a.count || a.code - b2.code;
    });
  const query = (state.costQuery ?? "").trim().toLowerCase();
  const filtered = rows.filter((r) => !query || `${r.name} ${r.code} ${r.count}`.toLowerCase().includes(query));
  const topCostRows = [...rows]
    .filter((r) => r.totalCost > 0)
    .sort((a, b2) => b2.totalCost - a.totalCost)
    .slice(0, 8)
    .map((r) => ({ label: r.name, value: r.totalCost, display: `${fmtInt(r.totalCost)} (${r.count}×${r.cost})` }));
  const opcodeRows = filtered.map((r) => [
    `<span class="mono">${esc(fmtHex(r.code, r.code >= 0xfc00 ? 4 : 2))}</span>`,
    `<span class="mono">${esc(r.name)}</span>`,
    `<span class="mono">${esc(fmtGrouped(r.count))}</span>`,
    r.cost === null ? `<span class="faint">${esc(t("cost.notInTable"))}</span>` : `<span class="mono">${esc(fmtInt(r.cost))}</span>`,
    r.segmentCost === null || r.segmentCost === undefined ? "—" : `<span class="mono">${esc(fmtInt(r.segmentCost))}</span>`,
    r.feature ? `<span class="badge info">${esc(r.feature)}</span>` : "",
  ]);
  const dynamic = instrument?.plan?.dynamic_sites ?? null;
  const asBig = (v) => (typeof v === "bigint" ? v : BigInt(Number.isInteger(v) ? v : 0));
  const functionCostRows = (analysisJson?.functions ?? []).map((f) => {
    const fn = m?.definedFunctions?.[f.code_index] ?? null;
    const sum = sumInts(f.segments.map((s) => s.cost));
    const max = f.segments.length
      ? f.segments.reduce((acc, s) => (asBig(s.cost) > acc ? asBig(s.cost) : acc), 0n)
      : 0n;
    return [
      `<span class="mono">${esc(fmtInt(f.code_index))}</span>`,
      `<span class="mono">${esc(fmtInt(f.index))}</span>`,
      esc(fn ? symbolName(m, f.index) : "—"),
      `<span class="mono">${esc(fmtGrouped(f.instr_count))}</span>`,
      `<span class="mono">${esc(fmtGrouped(f.segments.length))}</span>`,
      `<span class="mono">${esc(fmtGrouped(sum))}</span>`,
      `<span class="mono">${esc(fmtInt(max))}</span>`,
    ];
  });
  const bounded = b.bounds.filter((r) => !r.report.fatal && r.report.json.result === "Bounded");
  const conditionalClaims = b.bounds.filter((r) => !r.report.fatal && boundKind(r.report.json) === "conditional");
  const importTotal = sumInts(bounded.map((r) => r.report.json.import_call_cost ?? 0));
  const importRows = bounded.map((r) => [
    `<span class="mono">${esc(r.report.json.export)}</span>`,
    `<span class="mono">${esc(fmtInt(r.report.json.import_call_cost ?? 0))}</span>`,
    `<span class="mono">${esc(fmtInt(r.report.json.bound))}</span>`,
  ]);
  const conditionalRows = conditionalClaims.map((r) => {
    const j = r.report.json;
    const domain = parameterDomainText(r.report) || j.constraints || "—";
    return [
      `<span class="mono">${esc(j.export)}</span>`,
      `<span class="mono break">${esc(j.expression)}</span>`,
      `<span class="mono">${esc(domain)}</span>`,
      j.precondition_enforced ? badge("ok", t("cost.enforced")) : badge("warn", t("cost.runCheck")),
      `<span class="mono">${esc(r.name)}</span>`,
    ];
  });
  const body = `<div class="grid">
    ${instrument ? `<div class="span-12">${card({
      title: t("cost.instrumentPlan"),
      span: 12,
      body: `<div class="metrics">
        ${metric({ label: t("common.rule"), value: `<span class="mono">${esc(instrument.rule_id)}</span>`, sub: esc(instrument.rule_sha256 ?? t("cost.ruleShaAbsent")), chipKey: "measured" })}
        ${metric({ label: t("cost.policy"), value: esc(instrument.policy), sub: esc(t("cost.policySub", { enforcement: instrument.enforcement ?? "—", emit: instrument.emit })), chipKey: "measured" })}
        ${metric({ label: t("overview.chargePoints"), value: esc(fmtGrouped(instrument.plan.charge_points)), chipKey: "measured" })}
        ${metric({ label: t("overview.maxSegmentCost"), value: esc(fmtGrouped(instrument.plan.max_segment_cost)), chipKey: "measured" })}
        ${metric({ label: t("overview.maxOverrun"), value: instrument.plan.max_overrun_fuel === undefined ? "—" : esc(fmtInt(instrument.plan.max_overrun_fuel)), chipKey: "measured" })}
        ${metric({ label: t("common.growth"), value: esc(fmtPermille(instrument.output.growth_permille)), sub: `${esc(fmtBytes(instrument.input.bytes))} → ${esc(fmtBytes(instrument.output.bytes))}`, chipKey: "measured" })}
      </div>`,
    })}</div>` : ""}
    ${topCostRows.length ? `<div class="span-12">${card({
      title: t("cost.topChart"),
      span: 12,
      body: horizontalBarChart(topCostRows),
    })}</div>` : ""}
    <div class="span-12">${card({
      title: t("cost.opcodeUsage"),
      span: 12,
      actions: `<div class="toolbar" style="margin:0">
        <div class="lf-pill-bar">
          ${[
            ["uses", t("cost.sortUses")],
            ["total", t("cost.sortTotal")],
            ["code", t("cost.sortCode")],
          ]
            .map(([k, lbl]) => `<button type="button" class="lf-pill${costSort === k ? " is-active" : ""}" data-action="cost-sort" data-sort="${k}">${esc(lbl)}</button>`)
            .join("")}
        </div>
        <input id="cost-search" type="search" aria-label="${esc(t("cost.filterPlaceholder"))}" placeholder="${esc(t("cost.filterPlaceholder"))}" value="${esc(state.costQuery ?? "")}" />
        <span class="muted small" id="cost-count">${esc(t("instr.count", { shown: fmtInt(filtered.length), total: fmtInt(rows.length) }))}</span>
      </div>`,
      pad0: true,
      body: table([{ label: t("cost.colOpcode") }, { label: t("cost.colMnemonic") }, { label: t("cost.colUses"), num: true }, { label: t("cost.colTableCost"), num: true }, { label: t("cost.colSegmentCost"), num: true }, { label: t("cost.colFeature") }], opcodeRows, { empty: costTable ? t("cost.noUsage") : t("cost.importCostTable") }),
    })}</div>
    <div class="span-12">${card({
      title: t("cost.functionPlan"),
      span: 12,
      body: analysisJson
        ? table([{ label: t("cost.colCode"), num: true }, { label: t("cost.colFunc"), num: true }, { label: t("cost.colName") }, { label: t("cost.colInstrs"), num: true }, { label: t("cost.colSegments"), num: true }, { label: t("cost.colSum"), num: true }, { label: t("cost.colMax"), num: true }], functionCostRows, { empty: t("cost.noFunctions") })
        : notice("warn", t("prov.missing"), esc(t("cost.analysisRequired"))),
    })}</div>
    <div class="span-6">${card({
      title: t("cost.importCalls"),
      span: 6,
      body: `${table([{ label: t("bound.export") }, { label: t("cost.colImportCost"), num: true }, { label: t("overview.boundValue"), num: true }], importRows, { empty: t("cost.noBounded") })}
      ${bounded.length ? `<div class="small muted" style="margin-top:8px">${esc(t("cost.importTotal", { n: fmtInt(importTotal) }))}</div>` : ""}`,
    })}</div>
    <div class="span-6">${card({
      title: t("cost.conditionalExpressions"),
      span: 6,
      body: conditionalRows.length
        ? `${table([{ label: t("bound.export") }, { label: t("cost.colExpression") }, { label: t("cost.colDomain") }, { label: t("cost.colPrecondition") }, { label: t("bound.report") }], conditionalRows)}
        ${notice("warn", t("cost.colPrecondition"), esc(t("cost.preconditionRun")))}`
        : `${chip("notExecuted", t("common.notExecuted"))}`,
    })}</div>
    <div class="span-12">${card({
      title: t("cost.dynamicTitle"),
      span: 12,
      body: dynamic
        ? kvList([
            [t("cost.growSites"), `<span class="mono">${esc(fmtInt(dynamic.grow))}</span>`],
            [t("cost.bulk8Sites"), `<span class="mono">${esc(fmtInt(dynamic.bulk8))}</span>`],
            [t("cost.bulk1Sites"), `<span class="mono">${esc(fmtInt(dynamic.bulk1))}</span>`],
            [t("cost.flatTableOps"), `<span class="mono">${esc(fmtInt(instrument.plan.flat_table_ops))}</span>`],
          ])
        : chip("notExecuted", t("cost.dynamicImport")),
    })}</div>
  </div>`;
  return shell(
    state,
    t("route.cost"),
    t("cost.description"),
    body,
    `${costTable ? chip("measured", t("cost.chipCostTable")) : chip("missing", t("cost.chipNoCostTable"))}${m ? chip("decoded", t("cost.chipUsage")) : ""}`,
    `<button class="btn" data-action="open">${esc(t("common.open"))}</button>`,
  );
}
