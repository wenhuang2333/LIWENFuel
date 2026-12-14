// View 12 — Strict baseline vs `opt-v1` waterfall.
//
// The bars are plain HTML/SVG fed by the core's `InstrumentV2Stats` and
// `OptWitness`. Nothing is estimated: `orig_charge_points` is the LFS-1 base
// plan, `opt_charge_points` is what `opt-v1` actually inserted.

import { esc, fmtBytes, fmtInt } from "../format.js";
import { t } from "../i18n.js";
import { badge, card, kvList, metric, notice, pageHead, table } from "./shared.js";
import { liveData, num, pct, reduction, functionLabel } from "./live_state.js";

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
  const perFunction = (live?.functions ?? []).map((f) => ({
    funcIndex: num(f.func_index),
    orig: num(f.base_charge_points),
    opt: num(f.opt_charge_points),
    maxSegment: num(f.max_segment_cost),
    regions: num(f.coalesced_regions),
    nanElided: num(f.elided_nan_sites),
    elidedLeaf: Boolean(f.elided_leaf),
    label: functionLabel(live?.module ?? null, num(f.func_index)),
  }));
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
  const max = Math.max(v.orig, v.opt, 1);
  const rows = [
    [t("opt.strictBaseline"), `<span class="mono">${esc(fmtInt(v.orig))}</span>`, bar(v.orig, max, "strict")],
    [t("opt.optimizedV1"), `<span class="mono">${esc(fmtInt(v.opt))}</span>`, bar(v.opt, max, "opt")],
  ];
  return card({
    title: t("opt.waterfallTitle"),
    subtitle: t("opt.waterfallSub"),
    span: 7,
    actions: change,
    body: `<div class="lf-waterfall">${rows
      .map(
        ([label, value, graph]) => `<div class="lf-wf-row">
          <div class="lf-wf-label">${esc(label)}</div>
          <div class="lf-wf-value">${value}</div>
          <div class="lf-wf-track">${graph}</div>
        </div>`,
      )
      .join("")}</div>
      <div class="lf-wf-note">${esc(t("opt.waterfallNote"))}</div>`,
  });
}

function bytesCard(v) {
  const max = Math.max(v.input, v.output, 1);
  const growth = v.input > 0 ? v.byteGrowth.toFixed(3) : "—";
  return card({
    title: t("opt.bytesTitle"),
    subtitle: t("opt.bytesSub"),
    span: 5,
    body: `<div class="lf-waterfall">
      <div class="lf-wf-row"><div class="lf-wf-label">${esc(t("opt.inputBytes"))}</div><div class="lf-wf-value mono">${esc(fmtBytes(v.input))}</div><div class="lf-wf-track">${bar(v.input, max, "strict")}</div></div>
      <div class="lf-wf-row"><div class="lf-wf-label">${esc(t("opt.outputBytes"))}</div><div class="lf-wf-value mono">${esc(fmtBytes(v.output))}</div><div class="lf-wf-track">${bar(v.output, max, "opt")}</div></div>
    </div>
    <div class="lf-wf-note">${esc(t("opt.growthValue", { growth }))}</div>`,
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

function perFunctionCard(v) {
  const maxPer = v.perFunction.reduce((max, f) => Math.max(max, f.orig, f.opt), 1);
  const rows = v.perFunction.map((f) => [
    `<span class="mono">${esc(f.label)}</span>`,
    `<span class="mono">${esc(fmtInt(f.orig))}</span>`,
    `<span class="mono">${esc(fmtInt(f.opt))}</span>`,
    `<div class="lf-pair">${bar(f.orig, maxPer, "strict")}${bar(f.opt, maxPer, "opt")}</div>`,
    `<span class="mono">${esc(fmtInt(f.maxSegment))}</span>`,
  ]);
  return card({
    title: t("opt.perFunctionTitle"),
    subtitle: t("opt.perFunctionSub"),
    span: 12,
    body: table(
      [
        { label: t("common.function") },
        { label: t("opt.orig"), num: true },
        { label: t("opt.opt"), num: true },
        { label: t("opt.bars") },
        { label: t("opt.maxSegment"), num: true },
      ],
      rows,
      { empty: t("opt.noFunctions") },
    ),
  });
}

function regionsCard(v) {
  const max = Math.max(v.maxSlack, 1);
  const rows = v.regions.map((r) => [
    `<span class="mono">${esc(functionLabel(v.live?.module ?? null, r.funcIndex))}</span>`,
    `<span class="mono">[${esc(fmtInt(r.start))}, ${esc(fmtInt(r.end))})</span>`,
    `<span class="mono">${esc(fmtInt(r.hoisted))}</span>`,
    `<span class="mono">${esc(fmtInt(r.min))}</span>`,
    `<span class="mono">${esc(fmtInt(r.max))}</span>`,
    `<span class="mono">${esc(fmtInt(r.slack))}</span>`,
    `<div class="lf-slack">${bar(r.slack, max, r.slack > v.maxSlack ? "bad" : "ok")}<span class="faint small">/ ${esc(fmtInt(v.maxSlack))}</span></div>`,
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
  return `<div class="grid">
    <div class="span-12">${notice(
      "warn",
      t("opt.emptyTitle"),
      `${esc(t("opt.emptyBody"))}
      <div class="actions" style="margin-top:10px"><button class="btn btn-primary" data-action="go-live">${esc(t("opt.openLive"))}</button></div>`,
    )}</div>
    <div class="span-7">${card({
      title: t("opt.whyTitle"),
      subtitle: t("opt.whySub"),
      span: 7,
      body: `<ul class="lf-list">
        <li><strong>${esc(t("opt.strictBaseline"))}</strong> ${esc(t("opt.whyStrict"))}</li>
        <li><strong>${esc(t("opt.optimizedV1"))}</strong> ${esc(t("opt.whyOpt"))}</li>
        <li><strong>${esc(t("opt.regionsTitle"))}</strong> ${esc(t("opt.whyRegions"))}</li>
      </ul>`,
    })}</div>
    <div class="span-5">${card({
      title: t("opt.summaryTitle"),
      subtitle: t("opt.summarySub"),
      span: 5,
      body: kvList([
        [t("opt.coalescedRegions"), `<span class="faint">—</span>`],
        [t("opt.leafElided"), `<span class="faint">—</span>`],
        [t("opt.nanElided"), `<span class="faint">—</span>`],
        [t("opt.slack"), `<span class="faint">—</span>`],
      ]),
    })}</div>
  </div>`;
}

export function renderOptWaterfall(state) {
  const v = waterfallViewModel(state);
  if (!v.live) return shell(t("route.opt"), t("opt.description"), emptyBody());
  const body = `<div class="grid">
    <div class="span-7">${headlineCard(v)}</div>
    <div class="span-5">${bytesCard(v)}</div>
    <div class="span-12">${summaryCard(v)}</div>
    <div class="span-12">${perFunctionCard(v)}</div>
    <div class="span-12">${regionsCard(v)}</div>
  </div>`;
  const chips = badge("info", t("opt.sourceChip", { name: v.live.name ?? "—" }));
  return shell(t("route.opt"), t("opt.description"), body, chips, `<button class="btn btn-primary" data-action="go-live">${esc(t("opt.openLive"))}</button>`);
}
