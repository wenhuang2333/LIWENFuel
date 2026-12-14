#!/usr/bin/env node
// Read-only palette audit for LIWENFuel Studio.
//
// Measures styles.css against the logo-derived colour rules recorded in
// docs/studio-color-alignment.md: white containers (C1), no green (C2),
// yellow layering share (C3), ink/brown skeleton share (C4), sakura accent
// share (C5), colours only in token definitions (C6).
//
// Usage: node tools/palette-report.mjs [--css styles.css]

import { readFileSync } from "node:fs";

const argv = process.argv.slice(2);
const flag = (name, fallback) => {
  const i = argv.indexOf(name);
  return i >= 0 && i + 1 < argv.length ? argv[i + 1] : fallback;
};
const cssPath = flag("--css", "styles.css");
const src = readFileSync(cssPath, "utf8");

const blockStart = src.indexOf("[data-theme='dark']");
const mediaStart = src.indexOf("@media (prefers-color-scheme");
const grab = (text) => Object.fromEntries([...text.matchAll(/(--[a-z0-9-]+)\s*:\s*(#[0-9a-f]{6})\b/gi)].map((m) => [m[1], m[2].toLowerCase()]));
const light = grab(src.slice(0, blockStart));
const dark = grab(src.slice(blockStart, mediaStart));

const rgb = (h) => [1, 3, 5].map((i) => Number.parseInt(h.slice(i, i + 2), 16));
const lab = (h) => {
  const [r0, g0, b0] = rgb(h).map((c) => c / 255);
  const f = (c) => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4);
  const [r, g, b] = [f(r0), f(g0), f(b0)];
  const X = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047;
  const Y = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  const Z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883;
  const q = (t) => (t > 0.008856 ? Math.cbrt(t) : 7.787 * t + 16 / 116);
  return [116 * q(Y) - 16, 500 * (q(X) - q(Y)), 200 * (q(Y) - q(Z))];
};
const hsv = (h) => {
  const [r, g, b] = rgb(h).map((c) => c / 255);
  const max = Math.max(r, g, b);
  const min = Math.min(r, g, b);
  const d = max - min;
  let hue = 0;
  if (d) hue = max === r ? 60 * (((g - b) / d) % 6) : max === g ? 60 * ((b - r) / d + 2) : 60 * ((r - g) / d + 4);
  return [(hue + 360) % 360, max ? d / max : 0, max];
};
const chroma = (h) => {
  const [, a, b] = lab(h);
  return [Math.hypot(a, b), (360 + (Math.atan2(b, a) * 180) / Math.PI) % 360];
};
const isGreen = (h) => {
  const [c, hue] = chroma(h);
  return c >= 10 && hue >= 120 && hue <= 175;
};
const isGreenTint = (h) => {
  const [l, a, b] = lab(h);
  return l >= 92 && a <= -2 && b < 8;
};
const family = (h) => {
  const [hue, sat] = hsv(h);
  if (isGreen(h) || isGreenTint(h)) return "green";
  if (hue >= 330 || hue < 15) return sat > 0.1 ? "sakura" : "white";
  if (hue >= 15 && hue < 40 && sat >= 0.12) return "brown";
  if (hue >= 40 && hue < 80 && sat > 0.06) return "yellow";
  if (lab(h)[0] < 45) return "ink";
  return lab(h)[0] >= 92 ? "white" : "other";
};

const CONTAINER = /(^|[\s,])(body|\.app|\.panel|\.card|\.view|\.table|\.row|\.code|\.notice|\.modal|\.tab|\.chip|\.empty|\.topbar|\.sidebar|\.kv|\.list|\.grid)\b/;
const pairs = [];
for (const chunk of src.split("}")) {
  const brace = chunk.indexOf("{");
  if (brace < 0) continue;
  const sel = chunk.slice(0, brace).trim().replace(/\s+/g, " ");
  for (const m of chunk.slice(brace).matchAll(/background(?:-color)?\s*:[^;]*?var\((--[a-z0-9-]+)\)/g)) {
    pairs.push([sel, m[1]]);
  }
}
const uniq = (list) => [...new Set(list)].sort();
const containerToks = uniq(pairs.filter(([sel]) => CONTAINER.test(sel)).map(([, t]) => t));
const accentToks = uniq(pairs.filter(([sel]) => !CONTAINER.test(sel)).map(([, t]) => t));

console.log(`${cssPath}`);
console.log(`token 定义 亮=${Object.keys(light).length} 暗=${Object.keys(dark).length}；background 声明 ${pairs.length} 处（容器 ${containerToks.length} 个 token / 点缀 ${accentToks.length} 个）`);
for (const [name, table] of [["亮", light], ["暗", dark]]) {
  const low = containerToks.filter((t) => t in table && lab(table[t])[0] < 92);
  const tint = containerToks.filter((t) => t in table && isGreenTint(table[t]));
  console.log(`C1 ${name} 容器背景 L*<92: ${low.length} ${low.map((t) => `${t} ${table[t]} L*${lab(table[t])[0].toFixed(0)}`)}`);
  console.log(`C2 ${name} 容器背景偏绿近白: ${tint.length} ${tint}`);
}
const allToks = uniq([...Object.keys(light), ...Object.keys(dark)]);
const green = allToks.filter((t) => [light[t], dark[t]].some((h) => h && (isGreen(h) || isGreenTint(h))));
console.log(`C2 绿族 token 总数: ${green.length} ${green}`);
console.log(`   moss/ok 引用处数: ${(src.match(/var\(--(?:moss|ok)[a-z-]*\)/g) || []).length}`);

const roleOf = (p) => (p.startsWith("background") ? "fill" : p.startsWith("border") || p.startsWith("outline") ? "line" : p === "stroke" || p === "fill" ? "stroke" : "text");
const tab = {};
for (const m of src.matchAll(/(background|background-color|border|border-left|border-top|border-bottom|border-right|outline|stroke|fill|color|box-shadow)\s*:\s*[^;{}]*?var\((--[a-z0-9-]+)\)/g)) {
  if (!(m[2] in light)) continue;
  const role = roleOf(m[1]);
  tab[role] ||= {};
  const fam = family(light[m[2]]);
  tab[role][fam] = (tab[role][fam] || 0) + 1;
}
console.log("C3/C4/C5 声明族分布（按角色，亮色取值）:");
for (const role of ["fill", "line", "stroke", "text"]) {
  const d = tab[role];
  if (!d) continue;
  const tot = Object.values(d).reduce((a, b) => a + b, 0);
  const pct = (k) => (100 * (d[k] || 0)) / tot;
  const ib = (d.ink || 0) + (d.brown || 0);
  console.log(
    `   ${role.padEnd(6)} 合计 ${String(tot).padEnd(4)} 黄 ${d.yellow || 0} (${pct("yellow").toFixed(1)}%)  青黑+褐 ${ib} (${((100 * ib) / tot).toFixed(1)}%)  ` +
      `樱 ${d.sakura || 0} (${pct("sakura").toFixed(1)}%)  绿 ${d.green || 0}  白 ${d.white || 0}  其他 ${d.other || 0}`,
  );
}
const hexAll = (src.match(/#[0-9a-f]{6}\b/gi) || []).length;
const hexDecl = (src.match(/--[a-z0-9-]+\s*:\s*#[0-9a-f]{6}\b/gi) || []).length;
console.log(`C6 十六进制 ${hexAll}（token 定义 ${hexDecl}，规则内直写 ${hexAll - hexDecl}）；rgba()/rgb() ${(src.match(/rgba?\(/g) || []).length} 处`);
