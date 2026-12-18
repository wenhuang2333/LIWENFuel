// View 11 — LFS-2 policy governance matrix, 6-axis radar & capability audit.

import { esc, fmtInt, fmtBytes, shortSha } from "../format.js";
import { t } from "../i18n.js";
import { badge, card, chip, kvList, metric, pageHead, table } from "./shared.js";
import { capabilityRow, dimensionRows, liveData, num } from "./live_state.js";
import { copyPill, gatesFlowSvg, hexRadarSvg, stackedBar } from "./viz.js";

function shell(title, description, body, chips = "", actions = "") {
  return `<div class="view-inner">${pageHead({ title, description, chips, actions })}${body}</div>`;
}

export function policyViewModel(state) {
  const live = liveData(state);
  const dimensions = dimensionRows(live).map((d) => ({
    ...d,
    label: t(`policy.dimension.${d.key}`),
    detail: t(`policy.detail.${d.key}`),
  }));
  const capabilityRows = (live?.capability?.imports ?? []).map((line) => capabilityRow(live.policy, line));
  return { live, dimensions, capabilityRows };
}

function sourceChip(live) {
  if (!live) return chip("missing", t("common.notImported"));
  if (live.source === "demo") return chip("measured", t("policy.source.liveDemo"));
  if (live.source === "file") return chip("measured", t("policy.source.liveFile"));
  return chip("decoded", t("policy.source.artifact"));
}

function shaCell(value) {
  if (typeof value !== "string" || value.length === 0) return `<span class="faint">—</span>`;
  return copyPill(shortSha(value, 20), value);
}

function radarAndChainCard(dimensions, live) {
  const axes = dimensions.map((d) => ({
    label: d.label,
    on: d.on,
    score: d.on ? 0.9 : 0.15,
  }));
  const cert = live?.cert ?? {};
  const chainSteps = [
    { id: "orig", label: cert.erased_sha256 ? shortSha(cert.erased_sha256, 8) : "—", state: cert.erased_sha256 ? "ok" : "idle" },
    { id: "policy", label: cert.policy_sha256 ? shortSha(cert.policy_sha256, 8) : "—", state: cert.policy_sha256 ? "ok" : "idle" },
    { id: "witness", label: cert.opt_witness_sha256 ? shortSha(cert.opt_witness_sha256, 8) : "—", state: cert.opt_witness_sha256 ? "ok" : "skip" },
    { id: "cert-v2", label: live?.verify?.ok ? "V1–V5" : (cert.ruleset_v2_sha256 ? "bound" : "—"), state: live?.verify?.ok === false ? "bad" : cert.ruleset_v2_sha256 ? "ok" : "idle" },
  ];
  return card({
    title: t("policy.radarTitle"),
    span: 5,
    body: `<div class="lf-radar-wrap">${hexRadarSvg(axes)}</div>${gatesFlowSvg(chainSteps)}`,
  });
}

function matrixCard(dimensions, live, span = 7) {
  const rows = dimensions.map((d) => [
    `<div class="lf-dim-cell"><strong>${esc(d.label)}</strong><span class="mono small faint">${esc(d.detail)}</span></div>`,
    live ? badge(d.on ? "ok" : "warn", t(d.on ? "policy.status.on" : "policy.status.off")) : `<span class="faint">—</span>`,
    `<span class="mono">${esc(d.limit)}</span>`,
    `<span class="mono">${esc(d.cert)}</span>`,
  ]);
  return card({
    title: t("policy.matrixTitle"),
    span,
    body: table(
      [
        { label: t("policy.dimension") },
        { label: t("common.status") },
        { label: t("policy.policyValue") },
        { label: t("policy.certValue") },
      ],
      rows,
    ),
  });
}

function identityCard(live) {
  const cert = live.cert ?? {};
  const rows = [
    [t("policy.specVersion"), `<span class="mono">${esc(cert.spec ?? "LFS-2")} · ${esc(cert.spec_version ?? "—")} · ABI ${esc(cert.abi_version ?? "—")}</span>`],
    [t("policy.costModel"), `<span class="mono">${esc(cert.cost_model_id ?? "—")} · ${esc(cert.tool ?? "—")}</span>`],
    [t("policy.supportProfile"), `<span class="mono break">${esc(cert.support_profile ?? "—")}</span>`],
    [t("policy.policySha"), shaCell(cert.policy_sha256)],
    [t("policy.rulesetSha"), shaCell(cert.ruleset_v2_sha256)],
    [t("policy.witnessSha"), shaCell(cert.opt_witness_sha256)],
    [t("policy.erasedSha"), shaCell(cert.erased_sha256)],
    [t("policy.optProfileSha"), shaCell(cert.opt_profile_sha256)],
    [t("policy.supportProfileSha"), shaCell(cert.support_profile_sha256)],
  ];
  return card({
    title: t("policy.identityTitle"),
    subtitle: t("policy.identitySub"),
    span: 6,
    body: kvList(rows),
  });
}

function statsCard(live) {
  const stats = live.stats ?? {};
  const cert = live.cert ?? {};
  const cells = [
    [t("policy.stat.origPoints"), fmtInt(stats.orig_charge_points ?? cert.charge_points)],
    [t("policy.stat.optPoints"), fmtInt(stats.opt_charge_points ?? cert.charge_points)],
    [t("policy.stat.regions"), fmtInt(stats.coalesced_regions)],
    [t("policy.stat.maxSegment"), fmtInt(stats.max_segment_cost ?? cert.max_segment_cost)],
    [t("policy.stat.nanInserts"), fmtInt(stats.nan_inserts)],
    [t("policy.stat.nanElided"), fmtInt(stats.elided_nan_sites)],
    [t("policy.stat.memRewrites"), fmtInt(stats.mem_rewrites)],
    [t("policy.stat.stackGuarded"), fmtInt(stats.stack_guarded)],
    [t("policy.stat.elidedLeaf"), fmtInt(stats.elided_leaf_funcs)],
    [t("policy.stat.traceSites"), fmtInt(stats.trace_sites)],
    [t("policy.stat.inputBytes"), fmtBytes(stats.input_bytes)],
    [t("policy.stat.outputBytes"), fmtBytes(stats.output_bytes)],
  ];
  const guardSegs = [
    { label: t("policy.guard.nan"), value: num(stats.nan_inserts), color: "var(--info)" },
    { label: t("policy.stat.nanElided"), value: num(stats.elided_nan_sites), color: "var(--ok)" },
    { label: t("policy.guard.stack"), value: num(stats.stack_guarded), color: "var(--yellow-deep)" },
    { label: t("policy.guard.leaf"), value: num(stats.elided_leaf_funcs), color: "var(--moss)" },
    { label: t("policy.guard.mem"), value: num(stats.mem_rewrites) + num(stats.tbl_rewrites), color: "var(--brown)" },
    { label: t("policy.guard.trace"), value: num(stats.trace_sites), color: "var(--sakura-deep)" },
  ];
  return card({
    title: t("policy.statsTitle"),
    subtitle: t("policy.statsSub"),
    span: 6,
    body: `${stackedBar(guardSegs, { height: 11 })}
      <div class="metrics metrics-4" style="margin-top:12px">${cells
        .map(([label, value]) => metric({ label, value: `<span class="mono">${esc(value)}</span>` }))
        .join("")}</div>`,
  });
}

function capabilityCard(live, filter) {
  const cap = live.capability;
  if (!cap) {
    const limits = live.policy?.capability ?? {};
    return card({
      title: t("policy.capabilityTitle"),
      span: 12,
      body: kvList([
        [t("policy.maxImportedFunctions"), `<span class="mono">${esc(limits.max_imported_functions ?? "—")}</span>`],
        [t("policy.allowModules"), `<span class="mono">${esc((limits.allow_modules ?? []).join(", ") || "—")}</span>`],
        [t("policy.denyModules"), `<span class="mono">${esc((limits.deny_modules ?? []).join(", ") || "—")}</span>`],
        [t("policy.denyPatterns"), `<span class="mono">${esc((limits.deny_patterns ?? []).join(", ") || "—")}</span>`],
      ]),
    });
  }
  const allRows = (cap.imports ?? []).map((line) => capabilityRow(live.policy, line));
  const filtered = allRows.filter((r) => filter === "all" || r.verdict === filter);
  const rows = filtered.map((r) => [
    `<span class="mono">${esc(r.kind)}</span>`,
    `<span class="mono break">${esc(r.qual)}</span>`,
    r.verdict === "allow" ? badge("ok", t("policy.verdict.allow")) : badge("bad", t("policy.verdict.deny")),
    `<span class="small muted">${esc(t(`policy.reason.${r.reason}`))}</span>`,
  ]);
  const counts = `<div class="metrics" style="margin-bottom:12px">
    ${metric({ label: t("policy.capabilityDigest"), value: copyPill(shortSha(cap.capability_digest ?? "", 16), cap.capability_digest ?? "") })}
    ${metric({ label: t("policy.importedFunctions"), value: `<span class="mono">${esc(fmtInt(cap.imported_functions))}</span>` })}
    ${metric({ label: t("policy.importedGlobals"), value: `<span class="mono">${esc(fmtInt(cap.imported_globals))}</span>` })}
    ${metric({ label: t("policy.importedMemories"), value: `<span class="mono">${esc(fmtInt(cap.imported_memories))} / ${esc(fmtInt(cap.imported_tables))}</span>` })}
    ${metric({ label: `${t("policy.hasStart")} / ${t("policy.hasFloats")}`, value: `<span class="mono">${cap.has_start ? "start" : "—"} / ${cap.has_floats ? "f32·f64" : "—"}</span>` })}
  </div>`;
  const filterBtns = allRows.length
    ? `<div class="lf-pill-bar">
        ${["all", "allow", "deny"]
          .map((f) => `<button type="button" class="lf-pill${filter === f ? " is-active" : ""}" data-action="policy-cap-filter" data-filter="${f}">${esc(t(`policy.filter${f[0].toUpperCase()}${f.slice(1)}`))}</button>`)
          .join("")}
      </div>`
    : "";
  const body = rows.length
    ? table(
        [
          { label: t("policy.importKind") },
          { label: t("policy.importQual") },
          { label: t("policy.verdict") },
          { label: t("policy.reason") },
        ],
        rows,
      )
    : `<div class="lf-inline-ok">${badge("ok", t("policy.noImports"))}</div>`;
  return card({
    title: t("policy.capabilityTitle"),
    subtitle: t("policy.capabilitySub"),
    actions: filterBtns,
    span: 12,
    body: `${counts}${body}`,
  });
}

function emptyBody(dimensions) {
  return `<div class="grid">
    <div class="span-5">${radarAndChainCard(dimensions, null)}</div>
    <div class="span-7">${matrixCard(dimensions, null, 7)}</div>
    <div class="span-12"><div class="lf-action-strip">
      <button class="btn btn-primary" data-action="go-live">${esc(t("policy.openLive"))}</button>
      <button class="btn" data-action="open">${esc(t("common.open"))}</button>
      <span class="muted small">${esc(t("policy.emptyBody"))}</span>
    </div></div>
  </div>`;
}

export function renderPolicy(state) {
  const { live, dimensions } = policyViewModel(state);
  if (!live) {
    return shell(t("route.policy"), t("policy.description"), emptyBody(dimensions), sourceChip(null), `<button class="btn btn-primary" data-action="go-live">${esc(t("policy.openLive"))}</button>`);
  }
  const filter = state.policyCapFilter || "all";
  const body = `<div class="grid">
    <div class="span-5">${radarAndChainCard(dimensions, live)}</div>
    <div class="span-7">${matrixCard(dimensions, live, 7)}</div>
    <div class="span-6">${identityCard(live)}</div>
    <div class="span-6">${statsCard(live)}</div>
    <div class="span-12">${capabilityCard(live, filter)}</div>
  </div>`;
  const chips = [
    sourceChip(live),
    live.name ? badge("info", live.name) : "",
    live.verify ? badge(live.verify.ok ? "ok" : "bad", t(live.verify.ok ? "policy.verified" : "policy.rejected")) : "",
  ].join("");
  return shell(t("route.policy"), t("policy.description"), body, chips, `<button class="btn btn-primary" data-action="go-live">${esc(t("policy.openLive"))}</button>`);
}
