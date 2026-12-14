// View 11 — LFS-2 policy governance matrix.
//
// Works from a live View 14 run and from an imported `cert-v2` / govern
// bundle. Every value is the core's own JSON; this view joins it with the
// capability audit and the certificate identity hashes.

import { esc, fmtInt, fmtBytes, shortSha } from "../format.js";
import { t } from "../i18n.js";
import { badge, card, chip, kvList, metric, notice, pageHead, table } from "./shared.js";
import { capabilityRow, dimensionRows, liveData, num } from "./live_state.js";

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

function identityCard(live) {
  const cert = live.cert ?? {};
  const rows = [
    [t("policy.specVersion"), `<span class="mono">${esc(cert.spec ?? "LFS-2")} · ${esc(cert.spec_version ?? "—")}</span>`],
    [t("policy.abiVersion"), `<span class="mono">${esc(cert.abi_version ?? "—")}</span>`],
    [t("policy.costModel"), `<span class="mono">${esc(cert.cost_model_id ?? "—")}</span>`],
    [t("policy.supportProfile"), `<span class="mono break">${esc(cert.support_profile ?? "—")}</span>`],
    [t("policy.tool"), `<span class="mono">${esc(cert.tool ?? "—")}</span>`],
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

function shaCell(value) {
  if (typeof value !== "string" || value.length === 0) return `<span class="faint">—</span>`;
  return `<span class="mono break" title="${esc(value)}">${esc(shortSha(value, 20))}</span>`;
}

function matrixCard(dimensions, live) {
  const rows = dimensions.map((d) => [
    `<div><strong>${esc(d.label)}</strong><div class="small muted">${esc(d.detail)}</div></div>`,
    live ? badge(d.on ? "ok" : "warn", t(d.on ? "policy.status.on" : "policy.status.off")) : `<span class="faint">—</span>`,
    `<span class="mono">${esc(d.limit)}</span>`,
    `<span class="mono">${esc(d.cert)}</span>`,
  ]);
  return card({
    title: t("policy.matrixTitle"),
    subtitle: t("policy.matrixSub"),
    span: 12,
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
  return card({
    title: t("policy.statsTitle"),
    subtitle: t("policy.statsSub"),
    span: 12,
    body: `<div class="metrics metrics-4">${cells
      .map(([label, value]) => metric({ label, value: `<span class="mono">${esc(value)}</span>` }))
      .join("")}</div>`,
  });
}

function capabilityCard(live) {
  const cap = live.capability;
  if (!cap) {
    const limits = live.policy?.capability ?? {};
    return card({
      title: t("policy.capabilityTitle"),
      subtitle: t("policy.capabilitySub"),
      span: 12,
      body: `${notice("warn", t("policy.capabilityMissing"), esc(t("policy.capabilityMissingBody")))}
        ${kvList([
          [t("policy.maxImportedFunctions"), `<span class="mono">${esc(limits.max_imported_functions ?? "—")}</span>`],
          [t("policy.allowModules"), `<span class="mono">${esc((limits.allow_modules ?? []).join(", ") || "—")}</span>`],
          [t("policy.denyModules"), `<span class="mono">${esc((limits.deny_modules ?? []).join(", ") || "—")}</span>`],
          [t("policy.denyPatterns"), `<span class="mono">${esc((limits.deny_patterns ?? []).join(", ") || "—")}</span>`],
        ])}`,
    });
  }
  const rows = policyRowData(live).map((r) => [
    `<span class="mono">${esc(r.kind)}</span>`,
    `<span class="mono break">${esc(r.qual)}</span>`,
    r.verdict === "allow"
      ? badge("ok", t("policy.verdict.allow"))
      : badge("bad", t("policy.verdict.deny")),
    `<span class="small muted">${esc(t(`policy.reason.${r.reason}`))}</span>`,
  ]);
  const counts = kvList([
    [t("policy.capabilityDigest"), `<span class="mono break">${esc(cap.capability_digest ?? "—")}</span>`],
    [t("policy.importedFunctions"), `<span class="mono">${esc(fmtInt(cap.imported_functions))}</span>`],
    [t("policy.importedGlobals"), `<span class="mono">${esc(fmtInt(cap.imported_globals))}</span>`],
    [t("policy.importedMemories"), `<span class="mono">${esc(fmtInt(cap.imported_memories))}</span>`],
    [t("policy.importedTables"), `<span class="mono">${esc(fmtInt(cap.imported_tables))}</span>`],
    [t("policy.hasStart"), `<span class="mono">${esc(String(Boolean(cap.has_start)))}</span>`],
    [t("policy.hasFloats"), `<span class="mono">${esc(String(Boolean(cap.has_floats)))}</span>`],
  ]);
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
    : notice("ok", t("policy.noImports"), esc(t("policy.noImportsBody")));
  return card({
    title: t("policy.capabilityTitle"),
    subtitle: t("policy.capabilitySub"),
    span: 12,
    body: `${counts}<div style="height:12px"></div>${body}`,
  });
}

function policyRowData(live) {
  return (live.capability?.imports ?? []).map((line) => capabilityRow(live.policy, line));
}

function guardsCard(live) {
  const stats = live.stats ?? {};
  const cert = live.cert ?? {};
  const guards = [
    {
      key: "nan",
      value: num(stats.nan_inserts) + num(stats.elided_nan_sites),
      detail: t("policy.guard.nanDetail", { insert: fmtInt(stats.nan_inserts), elided: fmtInt(stats.elided_nan_sites) }),
    },
    {
      key: "mem",
      value: num(stats.mem_rewrites),
      detail: t("policy.guard.memDetail", { n: fmtInt(stats.mem_rewrites), pages: fmtInt(cert.max_mem_pages) }),
    },
    {
      key: "table",
      value: num(stats.tbl_rewrites),
      detail: t("policy.guard.tableDetail", { n: fmtInt(stats.tbl_rewrites), elems: fmtInt(cert.max_tbl_elems) }),
    },
    {
      key: "stack",
      value: num(stats.stack_guarded),
      detail: t("policy.guard.stackDetail", { n: fmtInt(stats.stack_guarded), depth: fmtInt(cert.max_stack_limit) }),
    },
    {
      key: "leaf",
      value: num(stats.elided_leaf_funcs),
      detail: t("policy.guard.leafDetail", { n: fmtInt(stats.elided_leaf_funcs) }),
    },
    {
      key: "trace",
      value: num(stats.trace_sites),
      detail: t("policy.guard.traceDetail", { n: fmtInt(stats.trace_sites) }),
    },
  ];
  return card({
    title: t("policy.guardsTitle"),
    subtitle: t("policy.guardsSub"),
    span: 12,
    body: `<div class="lf-guard-grid">${guards
      .map(
        (g) => `<div class="lf-guard">
          <div class="lf-guard-head"><strong>${esc(t(`policy.guard.${g.key}`))}</strong><span class="lf-count">${esc(fmtInt(g.value))}</span></div>
          <p>${esc(g.detail)}</p>
        </div>`,
      )
      .join("")}</div>`,
  });
}

function emptyBody(live) {
  const dimensions = dimensionRows(null).map((d) => ({
    ...d,
    label: t(`policy.dimension.${d.key}`),
    detail: t(`policy.detail.${d.key}`),
  }));
  return `<div class="grid">
    <div class="span-12">${notice(
      "warn",
      t("policy.emptyTitle"),
      `${esc(t("policy.emptyBody"))}
      <div class="actions" style="margin-top:10px">
        <button class="btn btn-primary" data-action="go-live">${esc(t("policy.openLive"))}</button>
        <button class="btn" data-action="open">${esc(t("common.open"))}</button>
      </div>`,
    )}</div>
    <div class="span-12">${matrixCard(dimensions, live)}</div>
    <div class="span-12">${card({
      title: t("policy.whyTitle"),
      subtitle: t("policy.whySub"),
      span: 12,
      body: `<ul class="lf-list">${["fuel", "memory", "table", "stack", "nan", "capability"]
        .map((key) => `<li><strong>${esc(t(`policy.dimension.${key}`))}</strong> ${esc(t(`policy.detail.${key}`))}</li>`)
        .join("")}</ul>`,
    })}</div>
  </div>`;
}

export function renderPolicy(state) {
  const { live } = policyViewModel(state);
  if (!live) {
    return shell(t("route.policy"), t("policy.description"), emptyBody(null), sourceChip(null));
  }
  const body = `<div class="grid">
    <div class="span-12">${matrixCard(
      dimensionRows(live).map((d) => ({ ...d, label: t(`policy.dimension.${d.key}`), detail: t(`policy.detail.${d.key}`) })),
      live,
    )}</div>
    <div class="span-6">${identityCard(live)}</div>
    <div class="span-6">${statsCard(live)}</div>
    <div class="span-12">${capabilityCard(live)}</div>
    <div class="span-12">${guardsCard(live)}</div>
  </div>`;
  const chips = [sourceChip(live), live.name ? badge("info", live.name) : "", live.verify ? badge(live.verify.ok ? "ok" : "bad", t(live.verify.ok ? "policy.verified" : "policy.rejected")) : ""].join("");
  return shell(t("route.policy"), t("policy.description"), body, chips, `<button class="btn btn-primary" data-action="go-live">${esc(t("policy.openLive"))}</button>`);
}
