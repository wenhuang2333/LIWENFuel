// Display formatting helpers. All report strings are untrusted and must go
// through esc() before being placed in HTML.

import { intText } from "./json.js";

export function esc(value) {
  return String(value)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

export function fmtInt(value) {
  if (value === null || value === undefined) return "—";
  return intText(value);
}

export function fmtGrouped(value) {
  if (value === null || value === undefined) return "—";
  return intText(value).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
}

export function fmtBytes(value) {
  if (value === null || value === undefined) return "—";
  const exact = typeof value === "bigint" || (typeof value === "number" && !Number.isSafeInteger(value));
  if (exact) return `${fmtGrouped(value)} B`;
  const n = Number(intText(value));
  if (!Number.isFinite(n)) return `${intText(value)} B`;
  if (n < 1024) return `${fmtGrouped(n)} B`;
  if (n < 1024 * 1024) return `${fmtGrouped(n)} B (${(n / 1024).toFixed(2)} KiB)`;
  return `${fmtGrouped(n)} B (${(n / (1024 * 1024)).toFixed(2)} MiB)`;
}

export function fmtPermille(value) {
  if (value === null || value === undefined) return "—";
  const exact = typeof value === "bigint" || (typeof value === "number" && !Number.isSafeInteger(value));
  if (exact) return fmtGrouped(value);
  const n = Number(intText(value));
  if (!Number.isFinite(n)) return intText(value);
  return `${fmtGrouped(n)} (≈ ${(n / 1000).toFixed(2)}× input bytes)`;
}

export function fmtHex(value, width = 0) {
  if (value === null || value === undefined) return "—";
  const s = typeof value === "bigint" ? value.toString(16) : Number(value).toString(16);
  return `0x${width ? s.padStart(width, "0") : s}`;
}

export function fmtOffset(value) {
  if (value === null || value === undefined || value === -1) return "—";
  return `${fmtInt(value)} (${fmtHex(value)})`;
}

export function shortSha(value, n = 12) {
  if (typeof value !== "string" || value.length === 0) return "—";
  return value.length <= n ? value : `${value.slice(0, n)}…`;
}

export function shortName(value, max = 28) {
  const s = String(value ?? "");
  return s.length <= max ? s : `${s.slice(0, max - 1)}…`;
}

export function plural(n, word) {
  return `${fmtInt(n)} ${word}${Number(intText(n)) === 1 ? "" : "s"}`;
}

export function oneLine(value, max = 120) {
  const s = String(value ?? "").replace(/\s+/g, " ").trim();
  return s.length <= max ? s : `${s.slice(0, max - 1)}…`;
}

export function stateClass(tone) {
  return `state state-${tone}`;
}
