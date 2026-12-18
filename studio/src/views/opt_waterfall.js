// View 12 — Strict baseline vs `opt-v1` waterfall, gauges & cross-navigation.

import { esc, fmtBytes, fmtInt } from "../format.js";
import { t } from "../i18n.js";
import { badge, card, metric, pageHead, table } from "./shared.js";
import { liveData, num, pct, reduction, functionLabel } from "./live_state.js";
import { ringGauge, waterfallSvg } from "./viz.js";

function shell(title, description, body, chips = "", actions = "") {
  return `<div class="view-inner">${pageHead({ title, description, chips, actions })}${body}</div>`;
}

function bar(value, max, tone = "accent") {
  const width = max > 0 ? Math.max(0, Math.min(100, (num(value) / num(max)) * 100)) : 0;
  return `<div class="lf-bar" data-tone="${esc(tone)}"><span style="width:${width.toFixed(1)}%"></span></div>`;
}

export function waterfallViewModel(state) {
  const live = liveData(state);
  const stats = live?.stats ?? {};
  const cert = live?.cert ?? {};
  const orig = num(stats.orig_charge_points ?? cert.charge_points);
  const opt = num(stats.opt_charge_points ?? cert.charge_points);
  const input = num(stats.input_bytes);
  const output = num(stats.output_bytes);
  const regions = [];
  for (const fn of live?.witness?.functions ?? []) {
    for (const r of fn.coalesced_regions ?? []) {
      const min = num(r.min_cost);
      const max = num(r.max_cost);
      regions.push({
        funcIndex: num(fn.func_index),
        start: num(r.start_idx),
        end: num(r.end_idx),
        hoisted: num(r.hoisted_cost),
        min,
        max,
        slack: Math.max(0, max - min),
      });
    }
  }
  const maxSlack = num(live?.witness?.max_coalesce_slack ?? cert.max_coalesce_slack);
  const perFunction = (live?.functions ?? []).map((f) => {
    const fOrig = num(f.base_charge_points);
    const fOpt = num(f.opt_charge_points);
    return {
      funcIndex: num(f.func_index),
      orig: fOrig,
      opt: fOpt,
      savedPct: reduction(fOrig, fOpt),
      maxSegment: num(f.max_segment_cost),
      regions: num(f.coalesced_regions),
      nanElided: num(f.elided_nan_sites),
      elidedLeaf: Boolean(f.elided_leaf),
      label: functionLabel(live?.module ?? null, num(f.func_index)),
    };
  });
  const nanInsert = num(stats.nan_inserts);
  const nanElided = num(stats.elided_nan_sites);
  return {
    live,
    orig,
    opt,
    chargeReduction: reduction(orig, opt),
    input,
    output,
    byteGrowth: input > 0 ? output / input : 0,
    regions,
    maxSlack,
    perFunction,
    nanInsert,
    nanElided,
    nanRate: pct(nanElided, nanInsert + nanElided),
    coalescedRegions: num(stats.coalesced_regions ?? regions.length),
    elidedLeaf: num(stats.elided_leaf_funcs),
  };
}

function headlineCard(v) {
  const change = v.chargeReduction > 0
    ? badge("ok", t("opt.reductionValue", { pct: v.chargeReduction.toFixed(1) }))
    : badge("info", t("opt.noReduction"));
  return card({
    title: t("opt.waterfallTitle"),
    subtitle: t("opt.waterfallSub"),
    span: 7,
    actions: change,
    body: `<div class="lf-wf-split">
      ${waterfallSvg({
        strict: v.orig,
        opt: v.opt,
        labels: { strict: t("opt.strictBaseline"), saved: "opt-v1 Δ", opt: t("opt.optimizedV1") },
      })}
      ${ringGauge({
        pct: v.chargeReduction,
        valueText: `${v.chargeReduction.toFixed(1)}%`,
        label: t("opt.reductionValue", { pct: v.chargeReduction.toFixed(1) }),
        tone: v.chargeReduction > 0 ? "ok" : "accent",
      })}
    </div>`,
  });
}

function bytesCard(v) {
  const max = Math.max(v.input, v.output, 1);
  const growth = v.input > 0 ? v.byteGrowth.toFixed(3) : "—";
  const ratioPct = v.input > 0 ? Math.min(100, (v.input / Math.max(v.output, 1)) * 100) : 0;
  return card({
    title: t("opt.bytesTitle"),
    subtitle: t("opt.bytesSub"),
    span: 5,
    actions: badge("info", t("opt.growthValue", { growth })),
    body: `<div class="lf-wf-split">
      <div class="lf-waterfall" style="flex:1">
        <div class="lf-wf-row"><div class="lf-wf-label">${esc(t("opt.inputBytes"))}</div><div class="lf-wf-value mono">${esc(fmtBytes(v.input))}</div><div class="lf-wf-track">${bar(v.input, max, "strict")}</div></div>
        <div class="lf-wf-row"><div class="lf-wf-label">${esc(t("opt.outputBytes"))}</div><div class="lf-wf-value mono">${esc(fmtBytes(v.output))}</div><div class="lf-wf-track">${bar(v.output, max, "opt")}</div></div>
      </div>
      ${ringGauge({
        pct: ratioPct,
        valueText: `${growth}×`,
        label: t("opt.bytesTitle"),
        tone: v.byteGrowth <= 1.55 ? "ok" : "warn",
        size: 76,
      })}
    </div>`,
  });
}

function summaryCard(v) {
  const cells = [
    [t("opt.coalescedRegions"), fmtInt(v.coalescedRegions)],
    [t("opt.leafElided"), fmtInt(v.elidedLeaf)],
    [t("opt.nanElided"), fmtInt(v.nanElided)],
    [t("opt.nanRate"), `${v.nanRate.toFixed(1)}%`],
  ];
  return card({
    title: t("opt.summaryTitle"),
    subtitle: t("opt.summarySub"),
    span: 12,
    body: `<div class="metrics metrics-4">${cells
      .map(([label, value]) => metric({ label, value: `<span class="mono">${esc(value)}</span>` }))
      .join("")}</div>`,
  });
}

function perFunctionCard(v, state) {
  const sort = state.optSort || "savings";
  const onlyChanged = Boolean(state.optOnlyChanged);
  let list = v.perFunction.filter((f) => !onlyChanged || f.opt < f.orig || f.regions > 0 || f.elidedLeaf || f.nanElided > 0);
  list = [...list].sort((a, b) => {
    if (sort === "orig") return b.orig - a.orig || a.funcIndex - b.funcIndex;
    if (sort === "func") return a.funcIndex - b.funcIndex;
    return b.savedPct - a.savedPct || (b.orig - b.opt) - (a.orig - a.opt) || a.funcIndex - b.funcIndex;
  });
  const maxPer = list.reduce((max, f) => Math.max(max, f.orig, f.opt), 1);
  const rows = list.map((f) => [
    `<button type="button" class="link-btn mono" data-action="open-cfg" data-func="${esc(String(f.funcIndex))}">${esc(f.label)}</button>`,
    `<span class="mono">${esc(fmtInt(f.orig))}</span>`,
    `<span class="mono">${esc(fmtInt(f.opt))}</span>`,
    f.savedPct > 0 ? badge("ok", `-${f.savedPct.toFixed(0)}%`) : `<span class="faint mono">0%</span>`,
    `<div class="lf-pair">${bar(f.orig, maxPer, "strict")}${bar(f.opt, maxPer, "opt")}</div>`,
    `<span class="mono">${esc(fmtInt(f.maxSegment))}</span>`,
    `<button type="button" class="btn btn-sm" data-action="open-cfg" data-func="${esc(String(f.funcIndex))}">${esc(t("opt.inspectCfg"))}</button>`,
  ]);
  const controls = `<div class="lf-pill-bar">
    ${[
      ["savings", t("opt.sortSavings")],
      ["orig", t("opt.sortOrig")],
      ["func", t("opt.sortFunc")],
    ]
      .map(([k, lbl]) => `<button type="button" class="lf-pill${sort === k ? " is-active" : ""}" data-action="opt-sort" data-sort="${k}">${esc(lbl)}</button>`)
      .join("")}
    <button type="button" class="lf-pill${onlyChanged ? " is-active" : ""}" data-action="opt-only-changed">${esc(t("opt.onlyChanged"))}</button>
  </div>`;
  return card({
    title: t("opt.perFunctionTitle"),
    subtitle: t("opt.perFunctionSub"),
    actions: controls,
    span: 12,
    body: table(
      [
        { label: t("common.function") },
        { label: t("opt.orig"), num: true },
        { label: t("opt.opt"), num: true },
        { label: t("opt.savedCol"), num: true },
        { label: t("opt.bars") },
        { label: t("opt.maxSegment"), num: true },
        { label: "" },
      ],
      rows,
      { empty: t("opt.noFunctions") },
    ),
  });
}

function regionsCard(v) {
  const max = Math.max(v.maxSlack, 1);
  const rows = v.regions.map((r) => [
    `<button type="button" class="link-btn mono" data-action="open-cfg-region" data-func="${esc(String(r.funcIndex))}" data-start="${esc(String(r.start))}" data-end="${esc(String(r.end))}">${esc(functionLabel(v.live?.module ?? null, r.funcIndex))}</button>`,
    `<button type="button" class="link-btn mono" data-action="open-cfg-region" data-func="${esc(String(r.funcIndex))}" data-start="${esc(String(r.start))}" data-end="${esc(String(r.end))}">[${esc(fmtInt(r.start))}, ${esc(fmtInt(r.end))})</button>`,
    `<span class="mono">${esc(fmtInt(r.hoisted))}</span>`,
    `<span class="mono">${esc(fmtInt(r.min))}</span>`,
    `<span class="mono">${esc(fmtInt(r.max))}</span>`,
    `<span class="mono">${esc(fmtInt(r.slack))}</span>`,
    `<div class="lf-slack">${bar(r.slack, max, r.slack > v.maxSlack ? "bad" : r.slack === 0 ? "ok" : "accent")}<span class="faint small">/ ${esc(fmtInt(v.maxSlack))}</span></div>`,
  ]);
  return card({
    title: t("opt.regionsTitle"),
    subtitle: t("opt.regionsSub"),
    span: 12,
    body: table(
      [
        { label: t("common.function") },
        { label: t("opt.span") },
        { label: t("opt.hoisted"), num: true },
        { label: t("opt.min"), num: true },
        { label: t("opt.max"), num: true },
        { label: t("opt.slack"), num: true },
        { label: t("opt.slackBar") },
      ],
      rows,
      { empty: t("opt.noRegions") },
    ),
  });
}

function emptyBody() {
  return `<div class="lf-action-strip">
    <button class="btn btn-primary" data-action="go-live">${esc(t("opt.openLive"))}</button>
    <button class="btn" data-action="open">${esc(t("common.open"))}</button>
    <span class="muted small">${esc(t("opt.emptyBody"))}</span>
  </div>`;
}

export function renderOptWaterfall(state) {
  const v = waterfallViewModel(state);
  if (!v.live) return shell(t("route.opt"), t("opt.description"), emptyBody(), "", `<button class="btn btn-primary" data-action="go-live">${esc(t("opt.openLive"))}</button>`);
  const body = `<div class="grid">
    <div class="span-7">${headlineCard(v)}</div>
    <div class="span-5">${bytesCard(v)}</div>
    <div class="span-12">${summaryCard(v)}</div>
    <div class="span-12">${perFunctionCard(v, state)}</div>
    <div class="span-12">${regionsCard(v)}</div>
  </div>`;
  const chips = badge("info", t("opt.sourceChip", { name: v.live.name ?? "—" }));
  return shell(t("route.opt"), t("opt.description"), body, chips, `<button class="btn btn-primary" data-action="go-live">${esc(t("opt.openLive"))}</button>`);
}
