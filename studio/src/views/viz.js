// Pure-SVG, theme-aware, zero-dependency visualization primitives for Studio.

import { esc, fmtBytes, fmtInt } from "../format.js";

const PALETTE = ["var(--yellow-deep)", "var(--info)", "var(--ok)", "var(--sakura-deep)", "var(--brown)", "var(--accent)", "var(--faint)"];

export function ringGauge({ pct = 0, label = "", valueText = "", tone = "ok", size = 84 }) {
  const clamped = Math.max(0, Math.min(100, Number(pct) || 0));
  const r = 33;
  const c = 2 * Math.PI * r;
  const dash = (clamped / 100) * c;
  return `<div class="lf-gauge" style="--gauge-size:${size}px">
    <svg viewBox="0 0 84 84" class="lf-gauge-svg" data-tone="${esc(tone)}" aria-hidden="true">
      <circle class="lf-gauge-track" cx="42" cy="42" r="${r}" />
      <circle class="lf-gauge-fill" cx="42" cy="42" r="${r}" stroke-dasharray="${dash.toFixed(1)} ${c.toFixed(1)}" transform="rotate(-90 42 42)" />
      <text x="42" y="45" text-anchor="middle" class="lf-gauge-val">${esc(valueText)}</text>
    </svg>
    ${label ? `<div class="lf-gauge-label">${esc(label)}</div>` : ""}
  </div>`;
}

export function stackedBar(segments, { height = 14, showLegend = true } = {}) {
  const items = segments.filter((s) => Number(s.value) > 0);
  const total = items.reduce((sum, s) => sum + Number(s.value), 0);
  if (total <= 0) return "";
  const tracks = items
    .map((s, idx) => {
      const pct = (Number(s.value) / total) * 100;
      const color = s.color ?? PALETTE[idx % PALETTE.length];
      return `<span class="lf-seg" style="width:${pct.toFixed(2)}%;background:${color}" title="${esc(`${s.label}: ${s.display ?? fmtInt(s.value)} (${pct.toFixed(1)}%)`)}"></span>`;
    })
    .join("");
  const legend = showLegend
    ? `<div class="lf-seg-legend">${items
        .map((s, idx) => {
          const pct = (Number(s.value) / total) * 100;
          const color = s.color ?? PALETTE[idx % PALETTE.length];
          return `<span class="lf-seg-item"><i style="background:${color}"></i><span>${esc(s.label)}</span><strong class="mono">${esc(s.display ?? fmtInt(s.value))}</strong><em>${pct.toFixed(0)}%</em></span>`;
        })
        .join("")}</div>`
    : "";
  return `<div class="lf-stack-wrap"><div class="lf-stack-bar" style="height:${height}px">${tracks}</div>${legend}</div>`;
}

export function horizontalBarChart(rows, { unit = "", onClickAction = null, maxBars = 12 } = {}) {
  const list = rows.slice(0, maxBars);
  if (list.length === 0) return "";
  const max = list.reduce((m, r) => Math.max(m, Number(r.value) || 0), 1);
  return `<div class="lf-hbar-list">${list
    .map((r) => {
      const val = Number(r.value) || 0;
      const w = Math.max(val > 0 ? 2 : 0, Math.min(100, (val / max) * 100));
      const tone = r.tone ?? "accent";
      const labelHtml = onClickAction && r.actionAttrs
        ? `<button type="button" class="link-btn mono lf-hbar-name" ${r.actionAttrs}>${esc(r.label)}</button>`
        : `<span class="mono lf-hbar-name" title="${esc(r.label)}">${esc(r.label)}</span>`;
      return `<div class="lf-hbar-row${r.active ? " is-active" : ""}" title="${esc(r.title ?? `${r.label}: ${fmtInt(val)}${unit}`)}">
        ${labelHtml}
        <div class="lf-bar" data-tone="${esc(tone)}"><span style="width:${w.toFixed(1)}%"></span></div>
        <span class="mono lf-hbar-val">${esc(r.display ?? `${fmtInt(val)}${unit}`)}</span>
      </div>`;
    })
    .join("")}</div>`;
}

export function waterfallSvg({ strict, opt, coalescedSaved = 0, labels = {} }) {
  const s = Math.max(0, Number(strict) || 0);
  const o = Math.max(0, Number(opt) || 0);
  const saved = Math.max(0, s - o);
  const max = Math.max(s, o, 1);
  const W = 540;
  const H = 152;
  const padL = 18;
  const padR = 18;
  const top = 22;
  const baseY = 122;
  const chartH = baseY - top;
  const y = (v) => baseY - (v / max) * chartH;
  const barW = 92;
  const x1 = padL + 22;
  const x2 = x1 + barW + 64;
  const x3 = x2 + barW + 64;
  const yS = y(s);
  const yO = y(o);
  return `<svg class="lf-svg-chart" viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(labels.aria ?? "Waterfall")}">
    <line class="lf-axis" x1="${padL}" y1="${baseY}" x2="${W - padR}" y2="${baseY}" />
    <line class="lf-guide" x1="${x1 + barW}" y1="${yS.toFixed(1)}" x2="${x2}" y2="${yS.toFixed(1)}" />
    <line class="lf-guide" x1="${x2 + barW}" y1="${yO.toFixed(1)}" x2="${x3}" y2="${yO.toFixed(1)}" />
    <rect class="lf-wf-strict" x="${x1}" y="${yS.toFixed(1)}" width="${barW}" height="${Math.max(2, baseY - yS).toFixed(1)}" rx="6" />
    <rect class="lf-wf-delta" x="${x2}" y="${yS.toFixed(1)}" width="${barW}" height="${Math.max(saved > 0 ? 3 : 1, yO - yS).toFixed(1)}" rx="5" />
    <rect class="lf-wf-opt" x="${x3}" y="${yO.toFixed(1)}" width="${barW}" height="${Math.max(2, baseY - yO).toFixed(1)}" rx="6" />
    <text class="lf-chart-num" x="${x1 + barW / 2}" y="${(yS - 6).toFixed(1)}" text-anchor="middle">${esc(fmtInt(s))}</text>
    <text class="lf-chart-num is-delta" x="${x2 + barW / 2}" y="${(yS - 6).toFixed(1)}" text-anchor="middle">${saved > 0 ? `-${esc(fmtInt(saved))}` : "0"}</text>
    <text class="lf-chart-num is-opt" x="${x3 + barW / 2}" y="${(yO - 6).toFixed(1)}" text-anchor="middle">${esc(fmtInt(o))}</text>
    <text class="lf-chart-lbl" x="${x1 + barW / 2}" y="${H - 8}" text-anchor="middle">${esc(labels.strict ?? "LFS-1")}</text>
    <text class="lf-chart-lbl" x="${x2 + barW / 2}" y="${H - 8}" text-anchor="middle">${esc(labels.saved ?? "opt-v1 Δ")}</text>
    <text class="lf-chart-lbl" x="${x3 + barW / 2}" y="${H - 8}" text-anchor="middle">${esc(labels.opt ?? "opt-v1")}</text>
  </svg>`;
}

export function hexRadarSvg(axes) {
  // axes: 6 items [{ label, on, score (0..1) }]
  const cx = 135;
  const cy = 104;
  const R = 64;
  const pts = (scale) =>
    axes
      .map((_, i) => {
        const a = (-Math.PI / 2) + (i * Math.PI * 2) / axes.length;
        return `${(cx + Math.cos(a) * R * scale).toFixed(1)},${(cy + Math.sin(a) * R * scale).toFixed(1)}`;
      })
      .join(" ");
  const poly = axes
    .map((ax, i) => {
      const a = (-Math.PI / 2) + (i * Math.PI * 2) / axes.length;
      const r = ax.on ? Math.max(0.25, Math.min(1, ax.score ?? 0.85)) : 0.14;
      return `${(cx + Math.cos(a) * R * r).toFixed(1)},${(cy + Math.sin(a) * R * r).toFixed(1)}`;
    })
    .join(" ");
  const nodes = axes
    .map((ax, i) => {
      const a = (-Math.PI / 2) + (i * Math.PI * 2) / axes.length;
      const lx = cx + Math.cos(a) * (R + 22);
      const ly = cy + Math.sin(a) * (R + 18);
      const r = ax.on ? Math.max(0.25, Math.min(1, ax.score ?? 0.85)) : 0.14;
      const px = cx + Math.cos(a) * R * r;
      const py = cy + Math.sin(a) * R * r;
      const anchor = Math.abs(Math.cos(a)) < 0.2 ? "middle" : Math.cos(a) > 0 ? "start" : "end";
      return `<line class="lf-radar-axis" x1="${cx}" y1="${cy}" x2="${(cx + Math.cos(a) * R).toFixed(1)}" y2="${(cy + Math.sin(a) * R).toFixed(1)}" />
        <circle class="lf-radar-dot ${ax.on ? "is-on" : "is-off"}" cx="${px.toFixed(1)}" cy="${py.toFixed(1)}" r="4" />
        <text class="lf-radar-lbl" x="${lx.toFixed(1)}" y="${(ly + 3).toFixed(1)}" text-anchor="${anchor}">${esc(ax.label)}</text>`;
    })
    .join("");
  return `<svg class="lf-radar" viewBox="0 0 270 208" role="img" aria-label="Policy radar">
    <polygon class="lf-radar-ring" points="${pts(1)}" />
    <polygon class="lf-radar-ring" points="${pts(0.66)}" />
    <polygon class="lf-radar-ring" points="${pts(0.33)}" />
    <polygon class="lf-radar-area" points="${poly}" />
    ${nodes}
  </svg>`;
}

export function pipelineTimelineSvg({ governMs = 0, verifyMs = 0, boundMs = 0, slaMs = 80 }) {
  const g = Math.max(0, Number(governMs) || 0);
  const v = Math.max(0, Number(verifyMs) || 0);
  const b = Math.max(0, Number(boundMs) || 0);
  const total = g + v + b;
  const max = Math.max(total, slaMs, 1);
  const W = 560;
  const H = 56;
  const xSla = (slaMs / max) * W;
  const wG = (g / max) * W;
  const wV = (v / max) * W;
  const wB = (b / max) * W;
  return `<svg class="lf-timeline" viewBox="0 0 ${W} ${H}" role="img" aria-label="Pipeline latency">
    <rect x="0" y="16" width="${W}" height="16" rx="8" class="lf-tl-track" />
    <rect x="0" y="16" width="${wG.toFixed(1)}" height="16" rx="4" class="lf-tl-govern"><title>govern ${g.toFixed(2)} ms</title></rect>
    <rect x="${wG.toFixed(1)}" y="16" width="${wV.toFixed(1)}" height="16" class="lf-tl-verify"><title>verify_v2 ${v.toFixed(2)} ms</title></rect>
    <rect x="${(wG + wV).toFixed(1)}" y="16" width="${wB.toFixed(1)}" height="16" rx="4" class="lf-tl-bound"><title>bound_v2 ${b.toFixed(2)} ms</title></rect>
    <line class="lf-tl-sla" x1="${xSla.toFixed(1)}" y1="8" x2="${xSla.toFixed(1)}" y2="40" />
    <text class="lf-lane-text" x="${Math.min(W - 4, xSla).toFixed(1)}" y="10" text-anchor="${xSla > W * 0.85 ? "end" : "start"}">${esc(`${slaMs}ms SLA`)}</text>
    <text class="lf-lane-text" x="0" y="50">govern ${g.toFixed(1)}ms · verify ${v.toFixed(1)}ms · bound ${b.toFixed(1)}ms</text>
  </svg>`;
}

// Safe recursive-descent arithmetic evaluator for bound-v2 / symbolic-v2 fuel expressions.
// Supports non-negative integers, p0..pk / n0..nk parameters, +, -, *, /, parentheses, and ceil_div(a, b).
// Never uses eval() or new Function().
const MAX_EXPR_LENGTH = 4096;
const MAX_EXPR_DEPTH = 64;

export function evalFuelPoly(expr, pVal) {
  if (typeof expr !== "string") return null;
  const s = expr.trim();
  if (s === "" || s.length > MAX_EXPR_LENGTH) return null;
  const paramMap = typeof pVal === "object" && pVal !== null ? pVal : null;
  const defaultParam = Number(pVal);
  let pos = 0;

  function skipWs() {
    while (pos < s.length) {
      const ch = s.charCodeAt(pos);
      if (ch === 0x20 || ch === 0x09 || ch === 0x0a || ch === 0x0d) pos += 1;
      else break;
    }
  }

  function resolveParam(name) {
    if (paramMap && Object.hasOwn(paramMap, name)) {
      const v = Number(paramMap[name]);
      return Number.isFinite(v) ? v : null;
    }
    if (name === "p0" || name === "n0") {
      return Number.isFinite(defaultParam) ? defaultParam : 0;
    }
    return null;
  }

  function parseExpr(depth) {
    if (depth > MAX_EXPR_DEPTH) return null;
    let left = parseTerm(depth + 1);
    if (left === null) return null;
    for (;;) {
      skipWs();
      const op = s[pos];
      if (op !== "+" && op !== "-") break;
      pos += 1;
      const right = parseTerm(depth + 1);
      if (right === null) return null;
      left = op === "+" ? left + right : left - right;
      if (!Number.isFinite(left)) return null;
    }
    return left;
  }

  function parseTerm(depth) {
    if (depth > MAX_EXPR_DEPTH) return null;
    let left = parseUnary(depth + 1);
    if (left === null) return null;
    for (;;) {
      skipWs();
      const op = s[pos];
      if (op !== "*" && op !== "/") break;
      pos += 1;
      const right = parseUnary(depth + 1);
      if (right === null) return null;
      if (op === "/") {
        if (right === 0) return null;
        left = left / right;
      } else {
        left = left * right;
      }
      if (!Number.isFinite(left)) return null;
    }
    return left;
  }

  function parseUnary(depth) {
    if (depth > MAX_EXPR_DEPTH) return null;
    skipWs();
    const ch = s[pos];
    if (ch === "+") {
      pos += 1;
      return parseUnary(depth + 1);
    }
    if (ch === "-") {
      pos += 1;
      const v = parseUnary(depth + 1);
      return v === null ? null : -v;
    }
    return parsePrimary(depth + 1);
  }

  function parsePrimary(depth) {
    if (depth > MAX_EXPR_DEPTH) return null;
    skipWs();
    const ch = s[pos];
    if (ch === "(") {
      pos += 1;
      const v = parseExpr(depth + 1);
      skipWs();
      if (v === null || s[pos] !== ")") return null;
      pos += 1;
      return v;
    }
    if ((ch >= "0" && ch <= "9") || ch === ".") {
      const start = pos;
      while (pos < s.length && s[pos] >= "0" && s[pos] <= "9") pos += 1;
      if (pos < s.length && s[pos] === ".") {
        pos += 1;
        while (pos < s.length && s[pos] >= "0" && s[pos] <= "9") pos += 1;
      }
      const token = s.slice(start, pos);
      if (token === ".") return null;
      const v = Number(token);
      return Number.isFinite(v) ? v : null;
    }
    if ((ch >= "a" && ch <= "z") || (ch >= "A" && ch <= "Z") || ch === "_") {
      const start = pos;
      while (pos < s.length && /[a-zA-Z0-9_]/.test(s[pos])) pos += 1;
      const ident = s.slice(start, pos);
      if (ident === "ceil_div") {
        skipWs();
        if (s[pos] !== "(") return null;
        pos += 1;
        const a = parseExpr(depth + 1);
        skipWs();
        if (a === null || s[pos] !== ",") return null;
        pos += 1;
        const b = parseExpr(depth + 1);
        skipWs();
        if (b === null || s[pos] !== ")") return null;
        pos += 1;
        return b > 0 ? Math.ceil(Math.max(0, a) / b) : 0;
      }
      if (/^[pn]\d+$/.test(ident)) return resolveParam(ident);
      return null;
    }
    return null;
  }

  const out = parseExpr(0);
  skipWs();
  if (out === null || pos !== s.length || !Number.isFinite(out)) return null;
  return Math.max(0, Math.round(out));
}

export function boundCurveSvg({ expr, min = 0, max = 1024, upper = 0, budget = null }) {
  const lo = Number(min) || 0;
  const hi = Math.max(lo + 1, Number(max) || 1024);
  const W = 440;
  const H = 124;
  const padL = 42;
  const padR = 14;
  const padT = 14;
  const padB = 24;
  const plotW = W - padL - padR;
  const plotH = H - padT - padB;
  const samples = [];
  const steps = 24;
  for (let i = 0; i <= steps; i += 1) {
    const p = Math.round(lo + ((hi - lo) * i) / steps);
    const yVal = evalFuelPoly(expr, p);
    if (yVal === null) return "";
    samples.push({ p, y: yVal });
  }
  const maxY = Math.max(Number(upper) || 0, Number(budget) || 0, ...samples.map((s) => s.y), 1);
  const sx = (p) => padL + ((p - lo) / (hi - lo)) * plotW;
  const sy = (v) => padT + plotH - (v / maxY) * plotH;
  const linePts = samples.map((s) => `${sx(s.p).toFixed(1)},${sy(s.y).toFixed(1)}`).join(" ");
  const areaPts = `${padL},${padT + plotH} ${linePts} ${padL + plotW},${padT + plotH}`;
  const budgetLine =
    budget !== null && Number.isFinite(Number(budget))
      ? `<line class="lf-curve-budget" x1="${padL}" y1="${sy(Number(budget)).toFixed(1)}" x2="${W - padR}" y2="${sy(Number(budget)).toFixed(1)}" />
         <text class="lf-lane-text" x="${W - padR}" y="${Math.max(10, sy(Number(budget)) - 4).toFixed(1)}" text-anchor="end">budget ${fmtInt(budget)}</text>`
      : "";
  return `<svg class="lf-curve-svg" viewBox="0 0 ${W} ${H}" role="img" aria-label="Fuel bound curve">
    <line class="lf-axis" x1="${padL}" y1="${padT + plotH}" x2="${W - padR}" y2="${padT + plotH}" />
    <line class="lf-axis" x1="${padL}" y1="${padT}" x2="${padL}" y2="${padT + plotH}" />
    <polygon class="lf-curve-area" points="${areaPts}" />
    <polyline class="lf-curve-line" points="${linePts}" fill="none" />
    ${budgetLine}
    <text class="lf-lane-text" x="${padL - 4}" y="${padT + 8}" text-anchor="end">${esc(fmtInt(maxY))}</text>
    <text class="lf-lane-text" x="${padL - 4}" y="${padT + plotH}" text-anchor="end">0</text>
    <text class="lf-lane-text" x="${padL}" y="${H - 6}">${esc(fmtInt(lo))}</text>
    <text class="lf-lane-text" x="${W - padR}" y="${H - 6}" text-anchor="end">${esc(fmtInt(hi))}</text>
  </svg>`;
}

export function gatesFlowSvg(steps) {
  // steps: [{ id, label, state: 'ok'|'skip'|'bad'|'idle' }]
  const W = 560;
  const H = 64;
  const stepW = W / Math.max(1, steps.length);
  const items = steps
    .map((s, i) => {
      const x = i * stepW + 4;
      const w = stepW - 8;
      const arrow = i < steps.length - 1 ? `<path class="lf-gate-arrow" d="M${(x + w + 1).toFixed(1)} 28h6" />` : "";
      return `<g class="lf-gate-node is-${esc(s.state)}">
        <rect x="${x.toFixed(1)}" y="8" width="${w.toFixed(1)}" height="42" rx="9" />
        <text x="${(x + w / 2).toFixed(1)}" y="25" text-anchor="middle" class="lf-gate-id">${esc(s.id)}</text>
        <text x="${(x + w / 2).toFixed(1)}" y="41" text-anchor="middle" class="lf-gate-lbl">${esc(s.label)}</text>
      </g>${arrow}`;
    })
    .join("");
  return `<svg class="lf-gates-svg" viewBox="0 0 ${W} ${H}" role="img" aria-label="Pipeline gates">${items}</svg>`;
}

export function copyPill(label, value) {
  if (!value) return `<span class="faint">—</span>`;
  return `<button type="button" class="lf-copy-pill mono" data-action="copy-text" data-copy-value="${esc(value)}" title="${esc(value)}"><span>${esc(label)}</span><em>⧉</em></button>`;
}

export function shaDiffHtml(cleanHex, tamperedHex) {
  const a = String(cleanHex ?? "");
  const b = String(tamperedHex ?? "");
  if (!a || !b) return esc(b || "—");
  const prefix = a.slice(0, 28);
  const other = b.slice(0, 28);
  let diffAt = prefix.length;
  for (let i = 0; i < Math.min(prefix.length, other.length); i += 1) {
    if (prefix[i] !== other[i]) {
      diffAt = i;
      break;
    }
  }
  return `<span class="mono">${esc(other.slice(0, diffAt))}<mark class="lf-hex-diff">${esc(other.slice(diffAt))}</mark>${b.length > 28 ? "…" : ""}</span>`;
}
