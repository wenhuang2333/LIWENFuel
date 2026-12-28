#!/usr/bin/env node
// Collect a LIWENFuel Studio bundle for one .wasm module.
//
// The CLI remains the only producer of Fuel and verification claims. This tool
// invokes it, validates the outputs and assembles a versioned bundle.
// Older CLIs provide a text segment list; the bundle records that limitation.
//
// Usage:
//   node tools/collect.mjs --cli <liwenfuel> --wasm <module.wasm> --out <bundle-dir> [--force]
//
// Exit codes: 0 bundle complete, 1 incomplete or inconsistent, 2 usage.

import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import {
  existsSync,
  lstatSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  readdirSync,
  renameSync,
  rmSync,
  statSync,
  writeFileSync,
} from "node:fs";
import { basename, dirname, join, resolve } from "node:path";

import { decodeModule, validateModuleShape } from "../src/wasm.js";
import { classifyReport, ANALYSIS_FORMAT, BUNDLE_FORMAT } from "../src/reports.js";
import { parseJson } from "../src/json.js";

function arg(name) {
  const i = process.argv.indexOf(name);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : null;
}

function fail(message, code = 2) {
  console.error("collect: " + message);
  process.exit(code);
}

function failRuntime(message) {
  cleanupStage();
  fail(message, 1);
}

const cli = arg("--cli");
const wasmArg = arg("--wasm");
const outArg = arg("--out");
const force = process.argv.includes("--force");
if (!cli || !wasmArg || !outArg) {
  fail("usage: collect.mjs --cli <liwenfuel> --wasm <module.wasm> --out <bundle-dir> [--force]");
}

const cliPath = resolve(cli);
const wasmPath = resolve(wasmArg);
const outDir = resolve(outArg);
if (!existsSync(cliPath)) fail("CLI not found: " + cliPath);
if (!existsSync(wasmPath)) fail("wasm not found: " + wasmPath);

const wasmBytes = readFileSync(wasmPath);
const wasmSha = createHash("sha256").update(wasmBytes).digest("hex");
let module;
try {
  module = decodeModule(wasmBytes);
} catch (err) {
  fail("cannot decode " + wasmPath + ": " + err.message, 1);
}

const outManifestPath = join(outDir, "manifest.json");
const existingManifestIsOurs = () => {
  if (!existsSync(outManifestPath)) return false;
  try {
    const text = readFileSync(outManifestPath, "utf8");
    return parseJson(text)?.format === BUNDLE_FORMAT;
  } catch {
    return false;
  }
};
if (existsSync(outDir)) {
  if (!lstatSync(outDir).isDirectory()) fail("output path is not a regular directory: " + outDir);
  const entries = readdirSync(outDir, { withFileTypes: true });
  if (entries.length > 0 && !existingManifestIsOurs() && !force) {
    fail(`output directory is not empty and is not a Studio bundle: ${outDir} (use --force)`);
  }
  const inputIdentity = statSync(wasmPath, { bigint: true });
  for (const entry of entries) {
    if (!/\.(wasm|json)$/i.test(entry.name)) continue;
    if (!entry.isFile()) fail(`bundled outputs must be regular files: ${entry.name}`);
    const identity = statSync(join(outDir, entry.name), { bigint: true });
    if (inputIdentity.dev === identity.dev && inputIdentity.ino === identity.ino) {
      fail("output directory already contains the input module; use a separate directory");
    }
  }
}
const stageParent = dirname(outDir);
mkdirSync(stageParent, { recursive: true });
const stageDir = mkdtempSync(join(stageParent, ".liwenfuel-collect-"));
let stageCleaned = false;
function cleanupStage() {
  if (stageCleaned) return;
  stageCleaned = true;
  try {
    rmSync(stageDir, { recursive: true, force: true });
  } catch {
    /* best effort */
  }
}
process.on("exit", cleanupStage);

function sanitizeText(text) {
  let out = String(text ?? "");
  for (const [raw, token] of [
    [stageDir, "<bundle>"],
    [outDir, "<bundle>"],
    [wasmPath, "<wasm>"],
    [cliPath, "<cli>"],
  ]) {
    if (raw) out = out.replaceAll(raw, token);
  }
  return out;
}

function sanitizeArg(value) {
  if (value === cliPath) return "<cli>";
  if (value === wasmPath) return "<wasm>";
  for (const base of [stageDir, outDir]) {
    if (value === base) return "<bundle>";
    if (value.startsWith(base + "/") || value.startsWith(base + "\\")) {
      return "<bundle>/" + value.slice(base.length + 1).replaceAll("\\", "/");
    }
  }
  return value;
}

const commands = [];
function run(args, label) {
  const res = spawnSync(cliPath, args, {
    encoding: "utf8",
    maxBuffer: 64 * 1024 * 1024,
    timeout: 30_000,
  });
  const stderr = sanitizeText(res.error ? res.error.message : (res.stderr ?? "")).trim().slice(0, 400);
  const record = {
    label,
    argv: ["<cli>", ...args.map(sanitizeArg)],
    exit: res.status ?? (res.error ? -1 : 1),
    stderr,
  };
  commands.push(record);
  return res;
}

const warnings = [];
const limitations = [
  "segment lengths are inferred from the next segment start (the current CLI text format omits length)",
  "checkpoints, dynamic-site positions and precharge paths are not exposed by the current CLI report; they stay not-executed until the core emits a machine-readable analysis report",
  "bound reports and verification reports carry no module digest in their current shape; identity is limited to file pairing and the instrument report's input.sha256",
  "the current CLI reports segment offsets shifted by the function's locals-prefix size; Studio maps segments by instruction index and records both offsets",
];

function writeJson(name, value) {
  const exactIntegers = (_, field) => typeof field === "bigint" ? JSON.rawJSON(field.toString()) : field;
  writeFileSync(join(stageDir, name), JSON.stringify(value, exactIntegers, 2) + "\n");
  return name;
}

function fileRecord(name, kind, extra = {}) {
  const bytes = readFileSync(join(stageDir, name));
  return {
    file: name,
    kind,
    bytes: bytes.length,
    sha256: createHash("sha256").update(bytes).digest("hex"),
    ...extra,
  };
}

// 1. Use one snapshot for every command and for the manifest digest.
const originalPath = join(stageDir, "module.wasm");
if (resolve(join(outDir, "module.wasm")) === wasmPath) fail("output module would overwrite the input");
writeFileSync(originalPath, wasmBytes);

let inspectRes = run(["inspect", originalPath, "--analysis", "--json"], "inspect");
if (inspectRes.status !== 0 && /unknown option.*--analysis/i.test(inspectRes.stderr ?? "")) {
  commands.pop();
  inspectRes = run(["inspect", originalPath, "--json"], "inspect");
}
if (inspectRes.status !== 0) failRuntime("inspect failed: " + sanitizeText(inspectRes.error?.message || inspectRes.stderr || inspectRes.stdout));
let inspectJson;
try {
  inspectJson = parseJson(inspectRes.stdout ?? "");
} catch (err) {
  failRuntime("inspect output is not JSON: " + err.message);
}
writeFileSync(join(stageDir, "inspect.json"), inspectRes.stdout ?? "");

// 2. Cost table.
const costRes = run(["cost-table", "--json"], "cost-table");
if (costRes.status !== 0) failRuntime("cost-table failed: " + sanitizeText(costRes.error?.message || costRes.stderr || costRes.stdout));
let costTable;
try {
  costTable = parseJson(costRes.stdout ?? "");
} catch (err) {
  failRuntime("cost-table output is not JSON: " + err.message);
}
writeFileSync(join(stageDir, "cost-table.json"), costRes.stdout ?? "");

// 3. Instrument.
const meteredPath = join(stageDir, "metered.wasm");
const instrumentPath = join(stageDir, "instrument.json");
const instrumentRes = run(["instrument", originalPath, "-o", meteredPath, "--report", instrumentPath], "instrument");
if (instrumentRes.status !== 0) failRuntime("instrument failed: " + sanitizeText(instrumentRes.error?.message || instrumentRes.stderr || instrumentRes.stdout));
let instrument;
try {
  instrument = parseJson(readFileSync(instrumentPath, "utf8"));
} catch (err) {
  failRuntime("instrument report is not JSON: " + err.message);
}

// 4. Verify the metered module against the original.
const verifyRes = run(["verify", meteredPath, "--original", originalPath, "--json"], "verify");
const verifyStdout = verifyRes.stdout ?? "";
if (verifyStdout.trim().length === 0) {
  failRuntime(`verify produced no JSON (exit ${verifyRes.status ?? -1}): ${sanitizeText(verifyRes.error?.message || verifyRes.stderr)}`);
}
try {
  parseJson(verifyStdout);
} catch (err) {
  failRuntime(`verify output is not JSON (exit ${verifyRes.status ?? -1}): ${err.message}`);
}
writeFileSync(join(stageDir, "verify.json"), verifyStdout);
if (verifyRes.status !== 0 && verifyRes.status !== 3) {
  warnings.push(`verify exited ${verifyRes.status}: ${sanitizeText(verifyRes.error?.message || verifyRes.stderr || "no diagnostic")}`);
}

// 5. Per-function segment plans from the original module.
const corePlan = inspectJson.analysis ?? null;
const segmentsByCodeIndex = [];
let segmentParseFailures = 0;
for (let i = 0; !corePlan && i < module.definedFunctions.length; i++) {
  const res = run(["inspect", originalPath, "--segments", String(i)], `segments[${i}]`);
  if (res.status !== 0) {
    segmentParseFailures++;
    warnings.push(`segments[${i}] exited ${res.status ?? -1}`);
    segmentsByCodeIndex.push([]);
    continue;
  }
  const segments = [];
  for (const line of (res.stdout ?? "").split(/\r?\n/)) {
    const m = /^\s*seg start=(\d+) cost=(\d+) offset=(-?\d+)\s*$/.exec(line);
    if (m) {
      segments.push({ start_index: Number(m[1]), cost: Number(m[2]), offset: Number(m[3]) });
    } else if (/^\s*seg\b/.test(line)) {
      segmentParseFailures++;
      warnings.push(`segments[${i}] has an unrecognized line: ${line.trim()}`);
    }
  }
  segments.sort((a, b) => a.start_index - b.start_index);
  segmentsByCodeIndex.push(segments);
}

// 6. Bounds for each exported function.
const exportNames = [...new Set(module.exports.filter((e) => e.kind === 0).map((e) => e.name))];
const boundFiles = [];
const boundErrors = [];
for (let i = 0; i < exportNames.length; i++) {
  const name = exportNames[i];
  const res = run(["bound", originalPath, "--export", name, "--json"], `bound[${name}]`);
  const text = (res.stdout ?? "").trim();
  if (res.status !== 0 || text.length === 0) {
    boundErrors.push({ export: name, exit: res.status, stderr: (res.stderr ?? "").trim().slice(0, 200) });
    continue;
  }
  const fileName = `bound-${i}-${name.replace(/[^A-Za-z0-9._-]+/g, "_").slice(0, 32) || "export"}.json`;
  writeFileSync(join(stageDir, fileName), text + "\n");
  const cls = classifyReport(text, fileName);
  if (cls.kind !== "bound" || cls.fatal) {
    boundErrors.push({ export: name, exit: res.status, stderr: "bound output did not classify as a bound report" });
    continue;
  }
  boundFiles.push({ file: fileName, export: name });
}

// 7. Consistency checks.
const issues = [];
if (corePlan && (corePlan.source_sha256 !== wasmSha || corePlan.policy !== instrument.enforcement ||
    !Array.isArray(corePlan.functions) || corePlan.functions.length !== module.definedFunctions.length)) {
  failRuntime("inspect analysis does not match the instrument plan and source");
}
if (instrument.rule_id !== inspectJson.rule_id || instrument.rule_id !== costTable.rule_id) {
  issues.push("rule_id differs between instrument, inspect and cost-table");
}
if (instrument.input?.sha256 !== wasmSha) {
  issues.push("instrument input.sha256 does not match the module");
}
const definedCount = module.definedFunctions.length;
if (inspectJson.functions !== definedCount) {
  issues.push(`inspect reports ${inspectJson.functions} functions, decoder sees ${definedCount} defined functions`);
}
const plannedCharges = segmentParseFailures === 0
  ? (corePlan ? corePlan.functions.map((f) => f.segments) : segmentsByCodeIndex).reduce((n, segments) => n + segments.length, 0)
  : null;
if (plannedCharges !== null && inspectJson.charge_points !== plannedCharges) {
  issues.push(`inspect reports ${inspectJson.charge_points} charge points, segment aggregation saw ${plannedCharges}`);
}
for (const shapeIssue of validateModuleShape(module)) {
  warnings.push(shapeIssue.message);
}

let observedOffsetShift = false;
const analysisFunctions = module.definedFunctions.map((fn, i) => {
  const instrs = fn.body?.instrs ?? [];
  const plan = corePlan?.functions[i];
  if (plan && plan.code_index !== i) failRuntime(`inspect analysis has the wrong code index at function ${i}`);
  const segments = (plan?.segments ?? segmentsByCodeIndex[i]).map((s) => {
    const instr = instrs[s.start_index];
    const decodedOffset = instr ? instr.offset : null;
    const delta = decodedOffset === null ? null : s.offset - decodedOffset;
    if (plan && delta !== 0) failRuntime(`inspect analysis segment offset differs from the module at function ${i}, instruction ${s.start_index}`);
    if (delta !== null && delta !== 0) observedOffsetShift = true;
    return { ...s, decoded_offset: decodedOffset, offset_delta: delta };
  });
  return {
    code_index: i,
    index: fn.index,
    type_index: fn.typeIndex,
    instr_count: instrs.length,
    segments,
    segment_source: plan ? "cli-inspect-analysis" : "cli-inspect-text",
    ...(plan ? { dynamic_sites: plan.dynamic_sites, worst_path: plan.worst_path } : {}),
  };
});
if (observedOffsetShift) {
  warnings.push(
    "segment offsets from `inspect --segments` are shifted by the function's locals prefix; segment start_index is used for instruction mapping and decoded_offset is shown alongside the report offset",
  );
}

const analysis = {
  format: ANALYSIS_FORMAT,
  tool: instrument.tool ?? "liwenfuel",
  generated_at: new Date().toISOString(),
  source: { name: basename(wasmPath), bytes: wasmBytes.length, sha256: wasmSha },
  rule: {
    id: instrument.rule_id,
    sha256: instrument.rule_sha256 ?? costTable.rule_sha256 ?? "",
  },
  module: {
    bytes: inspectJson.bytes,
    functions: inspectJson.functions,
    imported_functions: inspectJson.imported_functions,
    defined_functions: definedCount,
    globals: inspectJson.globals,
    exports: inspectJson.exports,
    charge_points: inspectJson.charge_points,
    max_segment_cost: inspectJson.max_segment_cost,
  },
  functions: analysisFunctions,
  limitations: corePlan ? [limitations[2]] : limitations,
  commands,
  warnings,
};
writeJson("analysis.json", analysis);

const files = [
  fileRecord("module.wasm", "wasm"),
  fileRecord("metered.wasm", "wasm-metered"),
  fileRecord("instrument.json", "instrument"),
  fileRecord("verify.json", "verify"),
  fileRecord("inspect.json", "inspect"),
  fileRecord("cost-table.json", "costTable"),
  fileRecord("analysis.json", "analysis"),
  ...boundFiles.map((b) => fileRecord(b.file, "bound", { export: b.export })),
];
const declared = new Set(files.map((f) => f.file).concat("manifest.json"));
const extra = readdirSync(stageDir).filter((name) => /\.(wasm|json)$/i.test(name) && !declared.has(name));
if (extra.length) issues.push(`output contains undeclared files: ${extra.join(", ")}`);

const manifest = {
  format: BUNDLE_FORMAT,
  generated_at: new Date().toISOString(),
  tool: instrument.tool ?? "liwenfuel",
  module: { file: "module.wasm", sha256: wasmSha, bytes: wasmBytes.length },
  rule_id: instrument.rule_id,
  files,
  limitations: analysis.limitations,
  commands,
  warnings,
  issues,
  bound_errors: boundErrors,
};
writeJson("manifest.json", manifest);

mkdirSync(outDir, { recursive: true });
for (const entry of readdirSync(stageDir)) {
  const dest = join(outDir, entry);
  rmSync(dest, { force: true });
  renameSync(join(stageDir, entry), dest);
}
cleanupStage();

console.log(`bundle: ${outDir}`);
console.log(`  module ${wasmPath} (${wasmBytes.length} bytes, sha256 ${wasmSha.slice(0, 12)}…)`);
console.log(`  files: ${files.length}; functions: ${definedCount}; charge points: ${inspectJson.charge_points}`);
console.log(`  verify: exit ${commands.find((c) => c.label === "verify")?.exit ?? "?"}; bounds: ${boundFiles.length}, errors: ${boundErrors.length}`);
for (const issue of issues) console.log("  issue: " + issue);
for (const warning of warnings.slice(0, 10)) console.log("  warning: " + warning);
process.exit(issues.length === 0 && verifyRes.status === 0 && boundErrors.length === 0 && segmentParseFailures === 0 ? 0 : 1);
