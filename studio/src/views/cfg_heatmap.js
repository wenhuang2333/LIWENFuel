// View 13 — Synchronized CFG cost heatmap, collapsible tree & region cross-filter.

import { esc, fmtInt, shortSha } from "../format.js";
import { t } from "../i18n.js";
import { badge, card, chip, kvList, metric, pageHead, table, bindingFor } from "./shared.js";
import { segmentsForFunction } from "../analysis.js";
import { functionLabel, liveData, moduleFor, num } from "./live_state.js";

const KLASS_WEIGHT = { K0: 0, K1: 1, K2: 2, K3: 3, K4: 4, K5: 5 };

function shell(title, description, body, chips = "", actions = "") {
  return `<div class="view-inner">${pageHead({ title, description, chips, actions })}${body}</div>`;
}

function weightOf(instr) {
  return KLASS_WEIGHT[instr?.klass] ?? 1;
}

function childrenWeight(children) {
  return (children ?? []).reduce((sum, node) => sum + nodeWeight(node), 0);
}

function nodeWeight(node) {
  if (!node) return 0;
  if (node.type === "instr") return weightOf(node.instr);
  const head = node.instr ? weightOf(node.instr) : 0;
  if (node.type === "if") {
    return head + Math.max(childrenWeight(node.children), childrenWeight(node.elseChildren));
  }
  return head + childrenWeight(node.children) + childrenWeight(node.elseChildren);
}

function firstInstrIndex(nodes) {
  for (const node of nodes ?? []) {
    if (node?.type === "instr") return node.instr?.index ?? null;
    const nested = firstInstrIndex(node?.children);
    if (nested !== null) return nested;
  }
  return null;
}

function markWorst(node, set) {
  if (!node || node.type === "instr") return;
  if (node.type === "if") {
    if (node.startIndex >= 0) set.add(node.startIndex);
    const thenWeight = childrenWeight(node.children);
    const elseWeight = childrenWeight(node.elseChildren);
    const chosen = thenWeight >= elseWeight ? node.children : node.elseChildren;
    const first = firstInstrIndex(chosen);
    if (first !== null) set.add(first);
    for (const child of chosen ?? []) markWorst(child, set);
    return;
  }
  for (const child of node.children ?? []) markWorst(child, set);
  for (const child of node.elseChildren ?? []) markWorst(child, set);
}

function togglesFor(state) {
  return { worst: state.cfgToggles?.worst !== false, coalesced: state.cfgToggles?.coalesced !== false, trace: state.cfgToggles?.trace !== false };
}

function toggleBar(toggles, filter, collapsed, selectedRegion, fnIndex) {
  const item = (id, key) => `<label class="lf-toggle"><input type="checkbox" id="cfg-${id}"${toggles[key] ? " checked" : ""} /> <span>${esc(t(`cfg.toggle.${key}`))}</span></label>`;
  const filters = [
    ["all", t("cfg.filterAll")],
    ["worst", t("cfg.filterWorst")],
    ...(selectedRegion && selectedRegion.funcIndex === fnIndex ? [["region", t("cfg.filterRegion")]] : []),
  ];
  return `<div class="lf-cfg-controls">
    <div class="lf-toggle-bar" style="margin:0">${item("worst", "worst")}${item("coalesced", "coalesced")}${item("trace", "trace")}</div>
    <div class="lf-pill-bar">
      ${filters.map(([k, lbl]) => `<button type="button" class="lf-pill${filter === k ? " is-active" : ""}" data-action="cfg-filter" data-filter="${k}">${esc(lbl)}</button>`).join("")}
      <button type="button" class="lf-pill" data-action="cfg-toggle-collapse">${esc(t(collapsed ? "cfg.expandAll" : "cfg.collapseAll"))}</button>
    </div>
  </div>`;
}

function selector(module, codeIndex) {
  const fns = module?.definedFunctions ?? [];
  if (fns.length === 0) return "";
  return `<div class="toolbar" style="margin-bottom:8px">
    <label class="small muted" for="function-select">${esc(t("cfg.function"))}</label>
    <select id="function-select">
      ${fns
        .map(
          (fn) =>
            `<option value="${fn.codeIndex}"${fn.codeIndex === codeIndex ? " selected" : ""}>${esc(functionLabel(module, fn.index))}</option>`,
        )
        .join("")}
    </select>
    <span class="muted small">${esc(t("cfg.functionCount", { n: fns.length }))}</span>
  </div>`;
}

function inSelectedRegion(idx, region, funcIndex) {
  return Boolean(region && region.funcIndex === funcIndex && idx >= region.start && idx < region.end);
}

function hasVisibleDescendant(node, worstSet, filter, region, funcIndex) {
  if (!node) return false;
  if (node.type === "instr") {
    const idx = node.instr?.index ?? -1;
    if (filter === "worst") return worstSet.has(idx);
    if (filter === "region") return inSelectedRegion(idx, region, funcIndex);
    return true;
  }
  return (node.children ?? []).some((c) => hasVisibleDescendant(c, worstSet, filter, region, funcIndex)) ||
    (node.elseChildren ?? []).some((c) => hasVisibleDescendant(c, worstSet, filter, region, funcIndex));
}

function renderTree(node, worstSet, toggles, ctx, depth = 0) {
  if (!node) return "";
  if (node.type === "instr") {
    const ins = node.instr;
    const worst = toggles.worst && worstSet.has(ins.index);
    const inReg = toggles.coalesced && inSelectedRegion(ins.index, ctx.selectedRegion, ctx.funcIndex);
    if (ctx.filter === "worst" && !worstSet.has(ins.index)) return "";
    if (ctx.filter === "region" && !inSelectedRegion(ins.index, ctx.selectedRegion, ctx.funcIndex)) return "";
    const targets = ins.targets?.filter(Boolean) ?? [];
    const edge = targets.length
      ? `<span class="cfg-edge">→ ${targets.map((x) => esc(x.label)).join(", ")}</span>`
      : "";
    const k = ins.klass ?? "K0";
    return `<div class="cfg-instr${worst ? " is-worst" : ""}${inReg ? " is-in-region" : ""}">
      <span class="mono">${esc(fmtInt(ins.index))}</span>
      <span class="faint">${esc(String(ins.offset ?? "—"))}</span>
      <span class="mono">${esc(ins.name)}</span>
      <span class="small">${esc(ins.immText ?? "")}</span>
      <span class="lf-klass lf-klass-${esc(k)}" title="${esc(t("cfg.costClass"))}">${esc(k)}</span>${edge}
    </div>`;
  }
  if (ctx.filter !== "all" && !hasVisibleDescendant(node, worstSet, ctx.filter, ctx.selectedRegion, ctx.funcIndex)) {
    return "";
  }
  const label = node.type === "func" ? t("cfg.nodeFunction") : `${node.type} @${node.startIndex}`;
  const w = nodeWeight(node);
  const children = (node.children ?? []).map((c) => renderTree(c, worstSet, toggles, ctx, depth + 1)).join("");
  const elseChildren = (node.elseChildren ?? []).length
    ? `<div class="cfg-instr"><span class="badge">${esc(t("cfg.nodeElse"))}</span></div>${node.elseChildren
        .map((c) => renderTree(c, worstSet, toggles, ctx, depth + 1))
        .join("")}`
    : "";
  const header = `<span class="badge ${node.type === "func" ? "info" : ""}">${esc(label)}</span>
    ${node.endIndex >= 0 ? `<span class="faint small">→ ${esc(fmtInt(node.endIndex))}</span>` : ""}
    <span class="lf-weight-pill mono">w=${esc(fmtInt(w))}</span>`;
  if (node.type === "func") {
    return `<div class="cfg-node"><div class="cfg-title">${header}</div>${children}${elseChildren}</div>`;
  }
  const openAttr = ctx.collapsed ? "" : " open";
  return `<details class="cfg-node nested cfg-block"${openAttr}><summary class="cfg-title">${header}</summary>${children}${elseChildren}</details>`;
}

function planLane({ fn, plan, witnessFn, traceEdges, toggles, selectedRegion }) {
  const instrs = fn?.body?.instrs ?? [];
  const points = plan?.points ?? [];
  const regions = witnessFn?.coalesced_regions ?? [];
  const trace = traceEdges ?? [];
  const maxIdx = [1, instrs.length - 1, ...points.map((p) => num(p.instr_idx)), ...regions.map((r) => num(r.end_idx)), ...trace.map((e) => num(e.instr_index))]
    .reduce((max, value) => Math.max(max, value), 1);
  const W = 1000;
  const H = 114;
  const x = (idx) => Math.max(0, Math.min(W, (num(idx) / maxIdx) * W));
  const maxCost = points.reduce((max, p) => Math.max(max, num(p.cost)), 1);
  const regionCosts = regions.map((r) => ({
    r,
    cost: points
      .filter((p) => num(p.instr_idx) >= num(r.start_idx) && num(p.instr_idx) < num(r.end_idx))
      .reduce((sum, p) => sum + num(p.cost), 0),
  }));
  const hottest = regionCosts.reduce((best, item) => (item.cost > (best?.cost ?? -1) ? item : best), null);
  const parts = [];
  parts.push(`<rect x="0" y="0" width="${W}" height="${H}" fill="transparent"></rect>`);
  // Track labels
  parts.push(`<text class="lf-lane-text" x="4" y="23">OPT</text>`);
  parts.push(`<text class="lf-lane-text" x="4" y="50">PLAN</text>`);
  parts.push(`<text class="lf-lane-text" x="4" y="75">HEAT</text>`);
  parts.push(`<text class="lf-lane-text" x="4" y="96">TRACE</text>`);

  if (toggles.coalesced) {
    for (const item of regionCosts) {
      const x0 = x(item.r.start_idx);
      const x1 = x(item.r.end_idx);
      const hot = hottest && item.r === hottest.r;
      const isSel = selectedRegion &&
        selectedRegion.funcIndex === num(witnessFn?.func_index) &&
        selectedRegion.start === num(item.r.start_idx) &&
        selectedRegion.end === num(item.r.end_idx);
      parts.push(`<g class="lf-lane-region${hot ? " is-hot" : ""}${isSel ? " is-selected" : ""}" data-action="cfg-select-region" data-func="${esc(String(num(witnessFn?.func_index)))}" data-start="${esc(String(num(item.r.start_idx)))}" data-end="${esc(String(num(item.r.end_idx)))}" style="cursor:pointer">
        <rect x="${x0.toFixed(1)}" y="8" width="${Math.max(4, x1 - x0).toFixed(1)}" height="22" rx="4"></rect>
        <title>${esc(t("cfg.regionTitle", { func: num(witnessFn?.func_index), start: num(item.r.start_idx), end: num(item.r.end_idx), cost: item.cost }))}</title>
      </g>`);
    }
  }
  for (const p of points) {
    const r = 2.5 + (num(p.cost) / maxCost) * 6.5;
    parts.push(`<circle class="lf-lane-point" cx="${x(p.instr_idx).toFixed(1)}" cy="46" r="${r.toFixed(2)}"><title>${esc(t("cfg.pointTitle", { idx: num(p.instr_idx), cost: num(p.cost) }))}</title></circle>`);
  }
  // Structural weight heat strip (K0..K5)
  if (instrs.length > 0) {
    const cellW = Math.max(2, W / Math.max(instrs.length, 1));
    for (const ins of instrs) {
      const w = weightOf(ins);
      const op = (0.14 + (w / 5) * 0.78).toFixed(2);
      const cls = w >= 4 ? "is-high" : w >= 2 ? "is-mid" : "is-low";
      parts.push(`<rect class="lf-heat-cell ${cls}" x="${x(ins.index).toFixed(1)}" y="64" width="${cellW.toFixed(1)}" height="14" rx="1.5" opacity="${op}"><title>#${ins.index} ${esc(ins.name)} (${esc(ins.klass ?? "K0")})</title></rect>`);
    }
  }
  if (toggles.trace) {
    for (const e of trace) {
      parts.push(`<line class="lf-lane-trace" x1="${x(e.instr_index).toFixed(1)}" y1="84" x2="${x(e.instr_index).toFixed(1)}" y2="99"><title>${esc(t("cfg.traceEdgeTitle", { edge: num(e.edge_id), idx: num(e.instr_index) }))}</title></line>`);
    }
  }
  parts.push(`<line class="lf-lane-axis" x1="0" y1="104" x2="${W}" y2="104"></line>`);
  parts.push(`<text class="lf-lane-text" x="0" y="${H - 1}">0</text>`);
  parts.push(`<text class="lf-lane-text" x="${W}" y="${H - 1}" text-anchor="end">${esc(fmtInt(maxIdx))}</text>`);
  if (points.length === 0 && regions.length === 0 && trace.length === 0 && instrs.length === 0) {
    parts.push(`<text class="lf-lane-text" x="${W / 2}" y="52" text-anchor="middle">${esc(t("cfg.laneEmpty"))}</text>`);
  }
  return `<div class="lf-lane-wrap"><svg class="lf-lane" viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(t("cfg.laneAria"))}">${parts.join("")}</svg></div>`;
}

function traceSummary(state, live, fnIndex, traceEdges, toggles) {
  const coverage = traceCoverage(state);
  const runtimeHash = traceHashFromArtifacts(state);
  const edges = traceEdges?.length ?? 0;
  const rows = [
    [t("cfg.traceSites"), `<span class="mono">${esc(fmtInt(edges))}</span>`],
    [t("cfg.traceHash"), runtimeHash ? `<span class="mono break">${esc(shortSha(runtimeHash, 24))}</span>` : `<span class="faint">${esc(t("cfg.traceNoRuntime"))}</span>`],
    [t("cfg.traceProfile"), live?.cert?.trace_profile_sha256 ? `<span class="mono break">${esc(shortSha(live.cert.trace_profile_sha256, 24))}</span>` : `<span class="faint">—</span>`],
    [t("cfg.traceLcov"), coverage ? `<span class="mono">${coverage.hit} / ${coverage.found} (${coverage.pct.toFixed(1)}%)</span>` : `<span class="faint">${esc(t("cfg.traceNoLcov"))}</span>`],
  ];
  return card({
    title: t("cfg.traceTitle"),
    subtitle: t("cfg.traceSub"),
    span: 5,
    body: `${kvList(rows)}
      <div class="lf-heat-legend">
        <span class="lf-swatch lf-swatch-worst"></span>${esc(t("cfg.worst"))}
        <span class="lf-swatch lf-swatch-region"></span>${esc(t("cfg.coalesced"))}
        <span class="lf-swatch lf-swatch-trace"></span>${esc(t("cfg.trace"))}
      </div>`,
  });
}

function traceHashFromArtifacts(state) {
  for (const artifact of state.artifacts ?? []) {
    if (typeof artifact.rawText !== "string") continue;
    let data = null;
    try {
      data = JSON.parse(artifact.rawText);
    } catch {
      continue;
    }
    if (!data || typeof data !== "object") continue;
    const hash = data.trace_hash ?? data.g_trace_hash ?? data.G_TRACE_HASH ?? data.trace_v1_hash;
    if (typeof hash === "string" && hash.length > 0) return hash;
  }
  return null;
}

function traceCoverage(state) {
  for (const artifact of state.artifacts ?? []) {
    if (typeof artifact.rawText !== "string") continue;
    if (!/^\s*(TN|SF|DA|LF|LH):/m.test(artifact.rawText)) continue;
    const found = /^LF:(\d+)/m.exec(artifact.rawText);
    const hit = /^LH:(\d+)/m.exec(artifact.rawText);
    if (found && hit) {
      const total = Number(found[1]);
      const covered = Number(hit[1]);
      if (Number.isFinite(total) && total > 0) {
        return { found: total, hit: covered, pct: (covered / total) * 100 };
      }
    }
  }
  return null;
}

function regionsTable(live, plan, witnessFn, module, selectedRegion) {
  const regions = witnessFn?.coalesced_regions ?? [];
  const points = plan?.points ?? [];
  const fnIndex = num(witnessFn?.func_index);
  const rows = regions.map((r) => {
    const cost = points
      .filter((p) => num(p.instr_idx) >= num(r.start_idx) && num(p.instr_idx) < num(r.end_idx))
      .reduce((sum, p) => sum + num(p.cost), 0);
    const slack = Math.max(0, num(r.max_cost) - num(r.min_cost));
    const isSel = selectedRegion &&
      selectedRegion.funcIndex === fnIndex &&
      selectedRegion.start === num(r.start_idx) &&
      selectedRegion.end === num(r.end_idx);
    return `<tr class="${isSel ? "is-selected" : ""}">
      <td><span class="mono">${esc(functionLabel(module, fnIndex))}</span></td>
      <td><button type="button" class="link-btn mono" data-action="cfg-select-region" data-func="${esc(String(fnIndex))}" data-start="${esc(String(num(r.start_idx)))}" data-end="${esc(String(num(r.end_idx)))}">[${esc(fmtInt(r.start_idx))}, ${esc(fmtInt(r.end_idx))})</button></td>
      <td class="num mono">${esc(fmtInt(r.hoisted_cost))}</td>
      <td class="num mono">${esc(fmtInt(cost))}</td>
      <td class="num mono">${esc(fmtInt(slack))}</td>
    </tr>`;
  });
  const regionBadge = selectedRegion && selectedRegion.funcIndex === fnIndex
    ? `<button type="button" class="btn btn-sm" data-action="cfg-select-region" data-func="${esc(String(fnIndex))}" data-start="${esc(String(selectedRegion.start))}" data-end="${esc(String(selectedRegion.end))}">${esc(t("cfg.clearRegion"))}</button>`
    : "";
  return card({
    title: t("cfg.regionsTitle"),
    subtitle: t("cfg.regionsSub"),
    actions: regionBadge,
    span: 7,
    body: table(
      [
        { label: t("common.function") },
        { label: t("opt.span") },
        { label: t("opt.hoisted"), num: true },
        { label: t("cfg.regionCost"), num: true },
        { label: t("opt.slack"), num: true },
      ],
      rows,
      { empty: t("opt.noRegions") },
    ),
  });
}

function emptyBody() {
  return `<div class="lf-action-strip">
    <button class="btn btn-primary" data-action="go-live">${esc(t("cfg.openLive"))}</button>
    <button class="btn" data-action="open">${esc(t("common.open"))}</button>
    <span class="muted small">${esc(t("cfg.emptyBody"))}</span>
  </div>`;
}

export function cfgViewModel(state) {
  const live = liveData(state);
  const module = moduleFor(state, live);
  if (!module || module.definedFunctions.length === 0) {
    return { live, module, fn: null, plan: null, witnessFn: null, traceEdges: [], toggles: togglesFor(state) };
  }
  const codeIndex = Math.min(Math.max(0, state.selectedFunction ?? 0), module.definedFunctions.length - 1);
  const fn = module.definedFunctions[codeIndex];
  const plan = live?.functions?.find((f) => num(f.func_index) === fn.index) ?? null;
  const witnessFn = live?.witness?.functions?.find((f) => num(f.func_index) === fn.index) ?? null;
  const traceEdges = (live?.traceEdges ?? []).filter((e) => num(e.func_index) === fn.index);
  return { live, module, fn, plan, witnessFn, traceEdges, toggles: togglesFor(state) };
}

export function renderCfgHeatmap(state) {
  const { live, module, fn, plan, witnessFn, traceEdges, toggles } = cfgViewModel(state);
  if (!module || !fn) {
    return shell(t("route.cfg"), t("cfg.description"), emptyBody(), live ? chip("measured", t("cfg.sourceLive")) : chip("missing", t("common.noModule")), `<button class="btn btn-primary" data-action="go-live">${esc(t("cfg.openLive"))}</button>`);
  }
  const worstSet = new Set();
  markWorst(fn.tree, worstSet);
  const structuralWeight = nodeWeight(fn.tree);
  const analysisJson = bindingFor(state).analysis?.report.json ?? null;
  const segEntry = analysisJson ? segmentsForFunction(analysisJson, fn.codeIndex) : null;
  const worstClaim = segEntry?.worstPath ?? null;
  const filter = state.cfgFilter || "all";
  const collapsed = Boolean(state.cfgCollapsed);
  const selectedRegion = state.selectedRegion ?? null;
  const cells = [
    [t("cfg.maxSegment"), plan ? fmtInt(plan.max_segment_cost) : "—"],
    [t("cfg.chargePoints"), fmtInt(plan?.points?.length ?? 0)],
    [t("cfg.regionCount"), fmtInt(witnessFn?.coalesced_regions?.length ?? 0)],
    [t("cfg.traceSites"), fmtInt(traceEdges.length)],
    [t("cfg.worstWeight"), fmtInt(structuralWeight)],
  ];
  const regionChips = (witnessFn?.coalesced_regions ?? []).map((r) => {
    const isSel = selectedRegion &&
      selectedRegion.funcIndex === fn.index &&
      selectedRegion.start === num(r.start_idx) &&
      selectedRegion.end === num(r.end_idx);
    return `<button type="button" class="lf-pill mono${isSel ? " is-active" : ""}" data-action="cfg-select-region" data-func="${esc(String(fn.index))}" data-start="${esc(String(num(r.start_idx)))}" data-end="${esc(String(num(r.end_idx)))}">[${esc(fmtInt(r.start_idx))},${esc(fmtInt(r.end_idx))}) h=${esc(fmtInt(r.hoisted_cost))}</button>`;
  }).join("");
  const body = `<div class="grid">
    <div class="span-12">${card({
      title: t("cfg.laneTitle"),
      subtitle: t("cfg.laneSub"),
      span: 12,
      body: `${selector(module, fn.codeIndex)}
        ${planLane({ fn, plan, witnessFn, traceEdges, toggles, selectedRegion })}
        ${regionChips ? `<div class="lf-pill-bar" style="margin-top:8px">${regionChips}</div>` : ""}
        <div class="metrics" style="margin-top:10px">${cells
          .map(([label, value]) => metric({ label, value: `<span class="mono">${esc(value)}</span>` }))
          .join("")}</div>`,
    })}</div>
    <div class="span-12">${card({
      title: t("cfg.treeTitle"),
      subtitle: t("cfg.treeSub"),
      span: 12,
      body: `${toggleBar(toggles, filter, collapsed, selectedRegion, fn.index)}
        <div class="lf-tree-wrap"><div class="cfg">${renderTree(fn.tree, worstSet, toggles, { filter, collapsed, selectedRegion, funcIndex: fn.index })}</div></div>`,
    })}</div>
    <div class="span-7">${regionsTable(live, plan, witnessFn, module, selectedRegion)}</div>
    <div class="span-5">${traceSummary(state, live, fn.index, traceEdges, toggles)}</div>
    <div class="span-12">${card({
      title: t("cfg.worstCardTitle"),
      subtitle: t("cfg.worstCardSub"),
      span: 12,
      body: worstClaim?.result === "Bounded"
        ? kvList([
            [t("overview.bounded"), `<span class="mono">${esc(fmtInt(worstClaim.bound))}</span>`],
            [t("overview.importCalls", { n: fmtInt(worstClaim.import_call_cost) }), esc(t("control.hostExcluded"))],
          ])
        : kvList([
            [t("cfg.worstWeight"), `<span class="mono">${esc(fmtInt(structuralWeight))}</span>`],
            [t("cfg.worstStructural"), `<span class="muted">${esc(t("cfg.worstStructuralBody", { n: fmtInt(structuralWeight) }))}</span>`],
          ]),
    })}</div>
  </div>`;
  const chips = [
    live ? chip("measured", live.source === "artifact" ? t("cfg.sourceArtifact") : t("cfg.sourceLive")) : chip("decoded", t("cfg.sourceDecoded")),
    badge("info", functionLabel(module, fn.index)),
    selectedRegion && selectedRegion.funcIndex === fn.index ? badge("ok", t("cfg.regionSelected", { start: selectedRegion.start, end: selectedRegion.end })) : "",
  ].join("");
  return shell(t("route.cfg"), t("cfg.description"), body, chips, `<button class="btn btn-primary" data-action="go-live">${esc(t("cfg.openLive"))}</button>`);
}
