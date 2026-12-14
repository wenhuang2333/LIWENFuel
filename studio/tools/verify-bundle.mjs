#!/usr/bin/env node
// Read-only integrity check for a Studio bundle produced by collect.mjs.
//
// Verifies file digests, report shapes, cross-report counts and rule identity.
// It never writes and never recomputes Fuel.
//
// Usage: node tools/verify-bundle.mjs [--bundle fixtures/add]

import { createHash } from "node:crypto";
import { readFile, readdir } from "node:fs/promises";
import { join, relative, resolve } from "node:path";
import { boundKind, classifyReport } from "../src/reports.js";
import { decodeModule } from "../src/wasm.js";

function arg(name, fallback) {
  const i = process.argv.indexOf(name);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : fallback;
}

const dir = resolve(arg("--bundle", "fixtures/add"));
const problems = [];
const facts = [];
const sha = (buf) => createHash("sha256").update(buf).digest("hex");
const int = (v) => (typeof v === "bigint" ? v : BigInt(v));

async function readJson(name) {
  const text = (await readFile(join(dir, name))).toString("utf8");
  return classifyReport(text, name);
}

const manifest = await readJson("manifest.json");
if (manifest.kind !== "manifest" || manifest.fatal) {
  console.error(`not a valid bundle manifest: ${dir}`);
  for (const i of manifest.issues) console.error(`  ${i.severity}: ${i.message}`);
  process.exit(1);
}
const m = manifest.json;
facts.push(`format ${m.format}`);
facts.push(`rule ${m.rule_id}`);
facts.push(`files ${m.files.length}`);

// 1. File inventory, byte count and digest, both directions.
const listed = new Set(m.files.map((f) => f.file));
const entries = (await readdir(dir, { withFileTypes: true })).filter((e) => /\.(wasm|json)$/i.test(e.name));
const onDisk = entries.map((e) => e.name);
const missing = [...listed].filter((n) => !onDisk.includes(n));
const unlisted = onDisk.filter((n) => n !== "manifest.json" && !listed.has(n));
if (missing.length) problems.push(`listed but absent: ${missing.join(", ")}`);
if (unlisted.length) problems.push(`present but unlisted: ${unlisted.join(", ")}`);
for (const e of entries) {
  if (!e.isFile()) problems.push(`${e.name}: expected a regular file`);
}
if (problems.length > 0) {
  for (const problem of problems) console.error(`FAIL ${problem}`);
  process.exit(1);
}

const byName = new Map();
for (const f of m.files) {
  const buf = await readFile(join(dir, f.file));
  const digest = sha(buf);
  if (int(f.bytes) !== BigInt(buf.length)) problems.push(`${f.file}: manifest bytes ${f.bytes} != ${buf.length}`);
  if (f.sha256 !== digest) problems.push(`${f.file}: sha256 mismatch`);
  byName.set(f.file, buf);
}

// 2. Report shapes and kinds.
const expectedKind = {
  instrument: "instrument",
  verify: "verify",
  inspect: "inspect",
  costTable: "costTable",
  analysis: "analysis",
  bound: "bound",
};
const reports = new Map();
for (const f of m.files) {
  if (!expectedKind[f.kind]) continue;
  const text = byName.get(f.file).toString("utf8");
  const r = classifyReport(text, f.file);
  if (r.fatal) problems.push(`${f.file}: ${r.issues.map((i) => i.message).join("; ")}`);
  else if (r.kind !== expectedKind[f.kind]) problems.push(`${f.file}: kind ${r.kind} != ${expectedKind[f.kind]}`);
  else reports.set(f.file, r);
}

// 3. Module decode and identity.
const moduleFile = m.module?.file;
const meteredFile = m.files.find((f) => f.kind === "wasm-metered")?.file;
let originalStats = null;
let meteredStats = null;
if (!moduleFile) problems.push("manifest has no module.file");
else {
  try {
    originalStats = decodeModule(new Uint8Array(byName.get(moduleFile))).stats;
    facts.push(`module bytes ${originalStats.bytes} · defined functions ${originalStats.definedFunctions}`);
  } catch (err) {
    problems.push(`${moduleFile}: ${err.message}`);
  }
}
if (meteredFile) {
  try {
    meteredStats = decodeModule(new Uint8Array(byName.get(meteredFile))).stats;
    facts.push(`metered bytes ${meteredStats.bytes} · defined functions ${meteredStats.definedFunctions}`);
  } catch (err) {
    problems.push(`${meteredFile}: ${err.message}`);
  }
}

const instrument = reports.get("instrument.json")?.json ?? null;
const analysis = reports.get("analysis.json")?.json ?? null;
for (const r of reports.values()) {
  const rid = r.json?.rule_id ?? r.json?.rule?.id ?? null;
  if (rid && rid !== m.rule_id) problems.push(`${r.name}: rule_id ${rid} != manifest ${m.rule_id}`);
}
if (instrument && moduleFile) {
  if (instrument.input.sha256 !== sha(byName.get(moduleFile))) problems.push("instrument input.sha256 does not match module.wasm");
  if (Number(int(instrument.input.functions)) !== originalStats?.definedFunctions) {
    problems.push(`instrument input.functions ${instrument.input.functions} != decoded ${originalStats?.definedFunctions}`);
  }
}
if (analysis && moduleFile && analysis.source.sha256 !== sha(byName.get(moduleFile))) {
  problems.push("analysis source.sha256 does not match module.wasm");
}
if (instrument && moduleFile && meteredFile) {
  const original = byName.get(moduleFile).length;
  const metered = byName.get(meteredFile).length;
  if (Number(int(instrument.input.bytes)) !== original) problems.push(`instrument input.bytes ${instrument.input.bytes} != ${original}`);
  if (Number(int(instrument.output.bytes)) !== metered) problems.push(`instrument output.bytes ${instrument.output.bytes} != ${metered}`);
}
if (analysis && originalStats) {
  const decoded = decodeModule(new Uint8Array(byName.get(moduleFile)));
  let deltas = 0;
  for (const f of analysis.functions) {
    const fn = decoded.definedFunctions[f.code_index];
    if (!fn) {
      problems.push(`analysis function ${f.code_index} is absent from the decoded module`);
      continue;
    }
    for (const s of f.segments) {
      const instr = fn.body?.instrs[s.start_index];
      if (!instr) {
        problems.push(`analysis function ${f.code_index} segment ${s.start_index} is outside the decoded function`);
        continue;
      }
      if (s.decoded_offset !== undefined && s.decoded_offset !== instr.offset) {
        problems.push(`analysis function ${f.code_index} decoded_offset ${s.decoded_offset} != decoded ${instr.offset}`);
      }
      if (s.offset_delta) deltas++;
    }
    for (const site of f.dynamic_sites ?? []) {
      if (fn.body?.instrs[site.index]?.offset !== site.offset) {
        problems.push(`analysis function ${f.code_index} dynamic helper offset does not match the decoded instruction`);
      }
    }
  }
  facts.push(`segment offset deltas ${deltas}`);
}

// 4. Cross-report counts.
const checks = [];
if (instrument) checks.push(["instrument charge_points", instrument.plan.charge_points]);
const inspect = reports.get("inspect.json")?.json ?? null;
if (inspect) checks.push(["inspect charge_points", inspect.charge_points]);
const verify = reports.get("verify.json")?.json ?? null;
if (verify) checks.push(["verify stats.charge_points", verify.stats.charge_points]);
if (analysis) checks.push(["analysis module.charge_points", analysis.module.charge_points]);
const distinct = new Set(checks.map(([, v]) => String(int(v))));
if (distinct.size > 1) problems.push(`charge_points disagree: ${checks.map(([k, v]) => `${k}=${v}`).join(", ")}`);
else if (checks.length) facts.push(`charge points ${checks[0][1]}`);

const maxSegments = [];
for (const [label, value] of [
  ["instrument", instrument?.plan.max_segment_cost],
  ["inspect", inspect?.max_segment_cost],
  ["verify", verify?.stats.max_segment_cost],
  ["analysis", analysis?.module.max_segment_cost],
]) {
  if (value !== undefined) maxSegments.push([label, value]);
}
if (new Set(maxSegments.map(([, v]) => String(int(v)))).size > 1) {
  problems.push(`max_segment_cost disagrees: ${maxSegments.map(([k, v]) => `${k}=${v}`).join(", ")}`);
}

const bounds = [...reports.values()].filter((r) => r.kind === "bound");
const exports = new Set(bounds.map((r) => r.json.export));
facts.push(`bound reports ${exports.size}`);
for (const r of bounds) {
  const j = r.json;
  const kind = boundKind(j);
  if (kind === "Bounded") facts.push(`bound ${j.export} = ${j.bound}`);
  else if (kind === "conditional") facts.push(`bound ${j.export} conditional: ${j.expression}`);
  else facts.push(`bound ${j.export} unbounded: ${j.reason}`);
}
if (verify) {
  facts.push(`verify ${verify.ok ? "pass" : "fail"} · violations ${verify.violations.length} · ${verify.verification_level}`);
  if (!verify.ok) problems.push("verification report rejects the metered module");
}

// 5. Command log exit codes.
for (const c of m.commands ?? []) {
  if (c.exit !== 0) problems.push(`command ${c.label} exited ${c.exit}`);
}

console.log(`bundle ${relative(process.cwd(), dir) || dir}`);
for (const f of facts) console.log(`  ${f}`);
if (problems.length) {
  console.log(`FAIL ${problems.length} problem${problems.length === 1 ? "" : "s"}`);
  for (const p of problems) console.log(`  - ${p}`);
  process.exit(1);
}
console.log("OK all checks passed");
