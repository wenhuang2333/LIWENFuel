// Cross-artifact analysis helpers.
//
// Everything here either compares report metadata, maps report-supplied
// segments onto decoded instruction indices, or diffs module structure. No
// function derives Fuel or verification results.

import { intText, isBigInt } from "./json.js";
import { isInt } from "./reports.js";

function asBig(v) {
  if (typeof v === "bigint") return v;
  if (typeof v === "number" && Number.isInteger(v)) return BigInt(v);
  return 0n;
}

// Return segments for one defined function (code-section index).
export function segmentsForFunction(analysis, codeIndex) {
  const json = analysis?.json ?? analysis;
  if (!json?.functions) return null;
  const fn = json.functions.find((f) => f.code_index === codeIndex);
  if (!fn) return null;
  const segments = fn.segments
    .slice()
    .sort((a, b) => a.start_index - b.start_index)
    .map((s) => ({
      startIndex: s.start_index,
      cost: s.cost,
      offset: s.offset,
      decodedOffset: s.decoded_offset ?? null,
      offsetDelta: s.offset_delta ?? null,
      length: s.length ?? null,
      lengthSource: s.length === undefined ? "inferred" : "reported",
      isEntry: s.is_entry,
      isLoopHead: s.is_loop_head,
      checkAfterCharge: s.check_after_charge,
    }));
  for (let i = 0; i < segments.length; i++) {
    const next = segments[i + 1]?.startIndex ?? fn.instr_count;
    segments[i].length ??= Math.max(0, next - segments[i].startIndex);
    segments[i].last = segments[i].lengthSource === "inferred" && i === segments.length - 1;
  }
  return { segments, instrCount: fn.instr_count, source: fn.segment_source ?? "cli", dynamicSites: fn.dynamic_sites, worstPath: fn.worst_path };
}

// Map each instruction index to its segment, or null when no cost segment
// covers it (dead zone or zero-cost segment).
export function segmentIndex(segments, instrCount) {
  const byInstr = new Array(instrCount).fill(null);
  for (let s = 0; s < segments.length; s++) {
    const seg = segments[s];
    for (let i = seg.startIndex; i < seg.startIndex + seg.length && i < instrCount; i++) {
      byInstr[i] = seg;
    }
  }
  return byInstr;
}

export function attachSegments(module, analysis) {
  const report = analysis?.json ? analysis : { json: analysis };
  const map = new Map();
  for (const fn of module.definedFunctions) {
    const entry = segmentsForFunction(report, fn.codeIndex);
    if (!entry) {
      map.set(fn.codeIndex, null);
      continue;
    }
    map.set(fn.codeIndex, {
      ...entry,
      byInstr: segmentIndex(entry.segments, fn.body?.instrs.length ?? 0),
    });
  }
  return map;
}

export function identityFor(module, report) {
  const sha = module?.sha256;
  if (!sha) {
    return { status: "unknown", detail: "Module hash is not available", key: "moduleHashMissing" };
  }
  const j = report?.json;
  if (!j) return { status: "unknown", detail: "No report identity", key: "noReportIdentity" };
  if (report.kind === "instrument") {
    return j.input?.sha256 === sha
      ? {
          status: "match",
          detail: `input.sha256 = ${sha.slice(0, 12)}…`,
          key: "identityMatchDetail",
          vars: { sha: `${sha.slice(0, 12)}…` },
        }
      : {
          status: "mismatch",
          detail: `report input.sha256 ${String(j.input?.sha256 ?? "?").slice(0, 12)}… does not match module ${sha.slice(0, 12)}…`,
          key: "reportInputMismatch",
          vars: {
            reportSha: String(j.input?.sha256 ?? "?").slice(0, 12),
            moduleSha: sha.slice(0, 12),
          },
        };
  }
  if (report.kind === "analysis") {
    return j.source?.sha256 === sha
      ? {
          status: "match",
          detail: `source.sha256 = ${sha.slice(0, 12)}…`,
          key: "analysisMatchDetail",
          vars: { sha: `${sha.slice(0, 12)}…` },
        }
      : {
          status: "mismatch",
          detail: "analysis source.sha256 does not match module",
          key: "analysisMismatchDetail",
        };
  }
  if (report.kind === "verify") {
    if (!j.erased_sha256) {
      return { status: "unknown", detail: "report has no erased_sha256", key: "verifyErasedUnknown" };
    }
    return j.erased_sha256 === sha
      ? {
          status: "match",
          detail: "erased_sha256 equals the module hash",
          key: "verifyErasedMatch",
          vars: { sha: `${sha.slice(0, 12)}…` },
        }
      : {
          status: "unknown",
          detail: "erased_sha256 is the hash of the erased module; provide the original module with --original to bind V3",
          key: "verifyErasedUnknown",
        };
  }
  return { status: "unknown", detail: "this report carries no module digest", key: "noModuleDigest" };
}

export function ruleConsistency(reports) {
  const rows = [];
  for (const r of reports) {
    if (r.kind === "instrument") rows.push({ source: r.name, ruleId: r.json.rule_id, ruleSha256: r.json.rule_sha256 ?? "" });
    else if (r.kind === "inspect") rows.push({ source: r.name, ruleId: r.json.rule_id, ruleSha256: "" });
    else if (r.kind === "costTable") rows.push({ source: r.name, ruleId: r.json.rule_id, ruleSha256: "" });
    else if (r.kind === "analysis") rows.push({ source: r.name, ruleId: r.json.rule.id, ruleSha256: r.json.rule.sha256 ?? "" });
  }
  const ids = new Set(rows.map((r) => r.ruleId));
  const shas = new Set(rows.map((r) => r.ruleSha256).filter(Boolean));
  return {
    rows,
    consistent: ids.size <= 1 && shas.size <= 1,
    ids: [...ids],
    shas: [...shas],
  };
}

export function boundByExport(reports) {
  const map = new Map();
  for (const r of reports) {
    if (r.kind !== "bound" || r.fatal) continue;
    const e = r.json.export;
    if (!map.has(e)) map.set(e, []);
    map.get(e).push(r);
  }
  return map;
}

export function compareModules(a, b) {
  const stats = [
    ["bytes", a.stats.bytes, b.stats.bytes],
    ["types", a.stats.types, b.stats.types],
    ["imports", a.stats.imports, b.stats.imports],
    ["functions", a.stats.functions, b.stats.functions],
    ["defined functions", a.stats.definedFunctions, b.stats.definedFunctions],
    ["globals", a.stats.globals, b.stats.globals],
    ["memories", a.stats.memories, b.stats.memories],
    ["tables", a.stats.tables, b.stats.tables],
    ["exports", a.stats.exports, b.stats.exports],
    ["instructions", a.stats.instructions, b.stats.instructions],
    ["data segments", a.stats.dataSegments, b.stats.dataSegments],
    ["element segments", a.stats.elementSegments, b.stats.elementSegments],
    ["custom sections", a.stats.customSections, b.stats.customSections],
  ].map(([label, left, right]) => ({ label, left, right, delta: right - left }));

  const exportsA = new Map(a.exports.map((e) => [`${e.kindName}:${e.name}`, e]));
  const exportsB = new Map(b.exports.map((e) => [`${e.kindName}:${e.name}`, e]));
  const exportChanges = [];
  for (const [key, e] of exportsA) {
    const other = exportsB.get(key);
    if (!other) exportChanges.push({ change: "removed", name: e.name, kind: e.kindName, left: e.index, right: null, abi: e.name.startsWith("__lf_") });
    else if (other.index !== e.index) exportChanges.push({ change: "index changed", name: e.name, kind: e.kindName, left: e.index, right: other.index, abi: e.name.startsWith("__lf_") });
  }
  for (const [key, e] of exportsB) {
    if (!exportsA.has(key)) exportChanges.push({ change: "added", name: e.name, kind: e.kindName, left: null, right: e.index, abi: e.name.startsWith("__lf_") });
  }

  const importsA = new Map(a.imports.map((i) => [`${i.kindName}:${i.module}.${i.field}`, i]));
  const importsB = new Map(b.imports.map((i) => [`${i.kindName}:${i.module}.${i.field}`, i]));
  const importChanges = [];
  for (const [key, i] of importsA) if (!importsB.has(key)) importChanges.push({ change: "removed", label: `${i.module}.${i.field}`, kind: i.kindName });
  for (const [key, i] of importsB) if (!importsA.has(key)) importChanges.push({ change: "added", label: `${i.module}.${i.field}`, kind: i.kindName });

  const bodyChanges = [];
  const n = Math.min(a.definedFunctions.length, b.definedFunctions.length);
  for (let i = 0; i < n; i++) {
    const left = a.definedFunctions[i];
    const right = b.definedFunctions[i];
    const leftInstr = left.body?.instrs.length ?? 0;
    const rightInstr = right.body?.instrs.length ?? 0;
    if (leftInstr !== rightInstr) bodyChanges.push({ codeIndex: i, left: leftInstr, right: rightInstr, delta: rightInstr - leftInstr });
  }

  return {
    stats,
    exportChanges,
    importChanges,
    bodyChanges,
    abiAdded: [...exportsB.values()].filter((e) => e.name.startsWith("__lf_") && !exportsA.has(`func:${e.name}`)).map((e) => e.name),
    abiRemoved: [...exportsA.values()].filter((e) => e.name.startsWith("__lf_") && !exportsB.has(`func:${e.name}`)).map((e) => e.name),
  };
}

export function compareInstruments(a, b) {
  const ja = a.json;
  const jb = b.json;
  const identity = {
    ruleId: ja.rule_id === jb.rule_id,
    ruleSha256: Boolean(ja.rule_sha256 && ja.rule_sha256 === jb.rule_sha256),
    policy: ja.policy === jb.policy,
    emit: ja.emit === jb.emit,
  };
  const comparable = identity.ruleId && identity.ruleSha256 && identity.policy && identity.emit;
  const deltas = [
    ["input bytes", ja.input.bytes, jb.input.bytes],
    ["output bytes", ja.output.bytes, jb.output.bytes],
    ["charge points", ja.plan.charge_points, jb.plan.charge_points],
    ["max segment cost", ja.plan.max_segment_cost, jb.plan.max_segment_cost],
    ["dynamic grow sites", ja.plan.dynamic_sites.grow, jb.plan.dynamic_sites.grow],
    ["dynamic bulk8 sites", ja.plan.dynamic_sites.bulk8, jb.plan.dynamic_sites.bulk8],
    ["dynamic bulk1 sites", ja.plan.dynamic_sites.bulk1, jb.plan.dynamic_sites.bulk1],
    ["flat table ops", ja.plan.flat_table_ops, jb.plan.flat_table_ops],
  ].map(([label, left, right]) => ({
    label,
    left: asBig(left),
    right: asBig(right),
    delta: asBig(right) - asBig(left),
  }));
  return { comparable, identity, deltas };
}

export function compareVerify(a, b) {
  const ja = a.json;
  const jb = b.json;
  return {
    // Verification reports do not carry a rule identity; never claim a ranking.
    comparable: false,
    detail: "verification reports carry no rule identity; compare within the same instrument lineage",
    rows: [
      ["ok", String(ja.ok), String(jb.ok)],
      ["verification level", ja.verification_level, jb.verification_level],
      ["functions checked", intText(ja.stats.functions_checked), intText(jb.stats.functions_checked)],
      ["charge points", intText(ja.stats.charge_points), intText(jb.stats.charge_points)],
      ["max segment cost", intText(ja.stats.max_segment_cost), intText(jb.stats.max_segment_cost)],
      ["violations", ja.violations.length, jb.violations.length],
      ["erased sha256", ja.erased_sha256, jb.erased_sha256],
    ],
  };
}

export function reportKindLabel(kind) {
  return {
    instrument: "Instrument",
    verify: "Verification",
    bound: "Bound",
    inspect: "Inspect",
    costTable: "Cost table",
    analysis: "Analysis",
    manifest: "Bundle",
    audit: "Audit summary",
    admission: "Invocation admission",
    unknown: "Unknown",
  }[kind] ?? kind;
}

export function asDisplayInt(v) {
  return isInt(v) ? intText(v) : String(v);
}
