// Normalise live View 14 results and imported `cert-v2` / govern bundles so
// Views 11–13 can render the same evidence from either source.
//
// Nothing here recomputes Fuel or verification. It only joins the JSON the
// MoonBit web core returned with the module the Studio decoded locally.

import { bindingFor } from "./shared.js";
import { parseJson } from "../json.js";

export function parseJsonText(text) {
  if (typeof text !== "string") return null;
  try {
    return parseJson(text);
  } catch {
    return null;
  }
}

export function num(value, fallback = 0) {
  if (typeof value === "bigint") return Number(value);
  if (typeof value === "number" && Number.isFinite(value)) return value;
  if (typeof value === "string" && value.trim() !== "" && Number.isFinite(Number(value))) return Number(value);
  return fallback;
}

export function pct(part, whole) {
  const p = num(part);
  const w = num(whole);
  if (w <= 0) return 0;
  return Math.max(0, Math.min(100, (p / w) * 100));
}

export function reduction(before, after) {
  const b = num(before);
  const a = num(after);
  if (b <= 0) return 0;
  return Math.max(0, ((b - a) / b) * 100);
}

export function policyFromCert(cert) {
  if (!cert) return null;
  const passes = new Set(Array.isArray(cert.enabled_passes) ? cert.enabled_passes : []);
  return {
    schema_version: "policy-v1",
    source: "cert-v2",
    fuel: { enforcement: "strict", start_fuel: num(cert.start_fuel), max_segment_cost: num(cert.max_segment_cost) },
    memory_quota: { max_pages: num(cert.max_mem_pages), on_exceed: "trap_status" },
    table_quota: { max_elems: num(cert.max_tbl_elems), on_exceed: "trap_status" },
    stack_depth: { mode: "unit_depth", max_limit: num(cert.max_stack_limit), elide_leaf: passes.has("opt_leaf_stack") },
    determinism: { canonicalize_nan: passes.has("nan"), reject_nondet_imports: true, forbid_floats: false },
    capability: { allow_modules: [], deny_modules: [], deny_patterns: [], max_imported_functions: null },
    opt: passes.has("opt_coalesce")
      ? { coalesce: true, max_coalesce_slack: num(cert.max_coalesce_slack), loop_consolidate: true, leaf_stack_elision: passes.has("opt_leaf_stack"), nan_lattice_elision: true }
      : null,
    trace: { enabled: passes.has("trace"), mode: "digest" },
  };
}

function mergeGovernBundle(target, obj, artifactName) {
  if (!obj || typeof obj !== "object") return;
  if (obj.cert_v2 && typeof obj.cert_v2 === "object") {
    target.cert ??= obj.cert_v2;
    target.name ??= artifactName;
  }
  if (obj.stats && typeof obj.stats === "object") target.stats ??= obj.stats;
  if (obj.policy_summary && typeof obj.policy_summary === "object") target.policy ??= obj.policy_summary;
  if (obj.capability_audit && typeof obj.capability_audit === "object") target.capability ??= obj.capability_audit;
  if (Array.isArray(obj.functions)) target.functions ??= obj.functions;
  if (Array.isArray(obj.trace_edges)) target.traceEdges ??= obj.trace_edges;
  if (obj.verify_initial && typeof obj.verify_initial === "object") target.verify ??= obj.verify_initial;
  if (obj.cfg_summary && typeof obj.cfg_summary === "object") target.cfg ??= obj.cfg_summary;
  if (typeof obj.governed_base64 === "string") target.governedBase64 ??= obj.governed_base64;
  if (typeof obj.opt_witness === "string") {
    target.witnessJson ??= obj.opt_witness;
    target.witness ??= parseJsonText(obj.opt_witness);
  }
}

export function scanArtifactLive(state) {
  const found = {
    status: "ready",
    source: "artifact",
    sampleId: null,
    name: null,
    cert: null,
    policy: null,
    witness: null,
    witnessJson: "",
    stats: null,
    capability: null,
    functions: null,
    traceEdges: null,
    verify: null,
    bound: null,
    cfg: null,
    governedBase64: null,
    originalBase64: null,
    elapsed: null,
    tampered: null,
    module: null,
  };
  for (const artifact of state.artifacts ?? []) {
    if (artifact.type !== "report" || typeof artifact.rawText !== "string") continue;
    const obj = parseJsonText(artifact.rawText);
    if (!obj || typeof obj !== "object") continue;
    if (obj.schema_version === "cert-v2" && (obj.abi_version || obj.ruleset_v2_sha256)) {
      found.cert ??= obj;
      found.name ??= artifact.name;
    }
    if (obj.schema_version === "opt-witness-v1") {
      found.witness ??= obj;
      found.witnessJson ||= artifact.rawText;
    }
    mergeGovernBundle(found, obj, artifact.name);
  }
  if (!found.cert && !found.policy && !found.stats && !found.witness) return null;
  found.policy ??= policyFromCert(found.cert);
  const m = bindingFor(state).original?.module ?? null;
  found.module = m;
  found.originalBase64 = null;
  found.elapsed = found.elapsed ?? null;
  return found;
}

export function liveData(state) {
  if (state?.live?.status === "ready") return state.live;
  return scanArtifactLive(state);
}

export function moduleFor(state, live) {
  return live?.module ?? bindingFor(state).original?.module ?? null;
}

export function functionLabel(module, funcIndex) {
  if (!Number.isFinite(funcIndex) || funcIndex < 0) return `#${funcIndex}`;
  const fn = module?.definedFunctions?.find((f) => f.index === funcIndex);
  if (!fn) return `#${funcIndex}`;
  const names = (fn.exportNames ?? []).filter(Boolean);
  return names.length ? `#${funcIndex} · ${names.join(", ")}` : `#${funcIndex}`;
}

export const DEFAULT_NONDET_PATTERNS = [
  "clock_time_get",
  "clock_res_get",
  "random_get",
  "environ_get",
  "environ_sizes_get",
  "args_get",
  "args_sizes_get",
  "poll_oneoff",
  "sock_*",
  "fd_write",
];

function patternMatches(pattern, moduleName, fieldName) {
  if (!pattern) return false;
  const star = pattern.endsWith("*");
  const p = star ? pattern.slice(0, -1) : pattern;
  if (p.length === 0) return star;
  const hay = `${moduleName}::${fieldName}`;
  const exact = moduleName === p || fieldName === p || hay === p;
  return exact || moduleName.startsWith(p) || fieldName.startsWith(p) || hay.startsWith(p);
}

function hits(patterns, moduleName, fieldName) {
  return (patterns ?? []).some((p) => patternMatches(p, moduleName, fieldName));
}

// Parse one `CapabilityAuditResult.imports` line: `kind|module::field|hex`.
export function capabilityRow(policy, line) {
  const first = line.indexOf("|");
  const last = line.lastIndexOf("|");
  const kind = first >= 0 ? line.slice(0, first) : "unknown";
  const qual = first >= 0 && last > first ? line.slice(first + 1, last) : line;
  const desc = last > first ? line.slice(last + 1) : "";
  const split = qual.indexOf("::");
  const moduleName = split >= 0 ? qual.slice(0, split) : qual;
  const fieldName = split >= 0 ? qual.slice(split + 2) : "";
  const cap = policy?.capability ?? {};
  const det = policy?.determinism ?? {};
  let verdict = "allow";
  let reason = "default";
  if ((cap.allow_modules ?? []).length > 0 && !(cap.allow_modules ?? []).includes(moduleName)) {
    verdict = "deny";
    reason = "not_in_allow_modules";
  } else if ((cap.deny_modules ?? []).includes(moduleName)) {
    verdict = "deny";
    reason = "deny_modules";
  } else if (hits(cap.deny_patterns, moduleName, fieldName)) {
    verdict = "deny";
    reason = "deny_patterns";
  } else if (det.reject_nondet_imports && hits(DEFAULT_NONDET_PATTERNS, moduleName, fieldName)) {
    verdict = "deny";
    reason = "nondeterministic_import";
  }
  return { kind, qual, moduleName, fieldName, desc, verdict, reason };
}

export function dimensionRows(live) {
  const cert = live?.cert ?? {};
  const policy = live?.policy ?? policyFromCert(cert);
  const stats = live?.stats ?? {};
  const passes = new Set(Array.isArray(cert.enabled_passes) ? cert.enabled_passes : []);
  const cap = policy?.capability ?? {};
  return [
    {
      key: "fuel",
      on: Boolean(policy?.fuel),
      limit: policy?.fuel
        ? `${num(policy.fuel.start_fuel).toLocaleString("en-US")} / ${num(policy.fuel.max_segment_cost)}`
        : "—",
      cert: cert.start_fuel !== undefined ? `${num(cert.start_fuel).toLocaleString("en-US")} / ${num(cert.max_segment_cost)}` : "—",
    },
    {
      key: "memory",
      on: Boolean(policy?.memory_quota),
      limit: policy?.memory_quota ? `${num(policy.memory_quota.max_pages)}` : "—",
      cert: cert.max_mem_pages !== undefined ? `${num(cert.max_mem_pages)}` : "—",
    },
    {
      key: "table",
      on: Boolean(policy?.table_quota),
      limit: policy?.table_quota ? `${num(policy.table_quota.max_elems)}` : "—",
      cert: cert.max_tbl_elems !== undefined ? `${num(cert.max_tbl_elems)}` : "—",
    },
    {
      key: "stack",
      on: Boolean(policy?.stack_depth),
      limit: policy?.stack_depth
        ? `${num(policy.stack_depth.max_limit)}${policy.stack_depth.elide_leaf ? " · elide" : ""}`
        : "—",
      cert: cert.max_stack_limit !== undefined ? `${num(cert.max_stack_limit)}` : "—",
    },
    {
      key: "nan",
      on: Boolean(policy?.determinism?.canonicalize_nan) || passes.has("nan"),
      limit: policy?.determinism?.canonicalize_nan ? `on · ${num(stats.nan_inserts)} insert / ${num(stats.elided_nan_sites)} elided` : "off",
      cert: passes.has("nan") ? "nan" : "—",
    },
    {
      key: "capability",
      on: Boolean(policy?.capability) || passes.has("capability"),
      limit: cap.max_imported_functions === null || cap.max_imported_functions === undefined
        ? "—"
        : `≤ ${num(cap.max_imported_functions)}`,
      cert: passes.has("capability") ? "capability" : "—",
    },
  ];
}
