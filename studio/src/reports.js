// Import, classify and validate LIWENFuel report files.
//
// Studio consumes the CLI/library reports as the only source of Fuel and
// verification claims. This module never computes a cost; it only checks the
// shape and keeps the original text so unknown versions can be preserved and
// diagnosed instead of silently reinterpreted.

import { parseJson, intText, isBigInt } from "./json.js";

export const ANALYSIS_FORMAT = "liwenfuel-studio-analysis/1";
export const BUNDLE_FORMAT = "liwenfuel-studio-bundle/1";

const SHA256 = /^[0-9a-f]{64}$/;
const RULE_ID = /^[0-9a-f]{16}$/;

export function isObject(v) {
  return v !== null && typeof v === "object" && !Array.isArray(v);
}

export function isInt(v) {
  return isBigInt(v) || Number.isSafeInteger(v);
}

function isString(v) {
  return typeof v === "string";
}

function issue(severity, message, path = "") {
  return { severity, message, path };
}

function requireString(obj, key, out, path) {
  if (!isString(obj?.[key])) {
    out.push(issue("error", `missing or non-string ${path}${key}`));
    return false;
  }
  return true;
}

function requireInt(obj, key, out, path) {
  if (!isInt(obj?.[key])) {
    out.push(issue("error", `missing or non-integer ${path}${key}`));
    return false;
  }
  return true;
}

function requireIntOrNull(obj, key, out, path) {
  const v = obj?.[key];
  if (v === null) return true;
  if (!isInt(v)) {
    out.push(issue("error", `missing or invalid integer-or-null ${path}${key}`));
    return false;
  }
  return true;
}

function requireArray(obj, key, out, path) {
  if (!Array.isArray(obj?.[key])) {
    out.push(issue("error", `missing or non-array ${path}${key}`));
    return false;
  }
  return true;
}

function requireSha(obj, key, out, path, allowEmpty = false) {
  const v = obj?.[key];
  if (allowEmpty && v === "") return true;
  if (!isString(v) || !SHA256.test(v)) {
    out.push(issue("error", `missing or invalid sha256 ${path}${key}`));
    return false;
  }
  return true;
}

function requireRuleId(obj, key, out, path) {
  if (!isString(obj?.[key]) || !RULE_ID.test(obj[key])) {
    out.push(issue("error", `missing or invalid rule id ${path}${key}`));
    return false;
  }
  return true;
}

function validateInstrument(json) {
  const out = [];
  if (json.spec !== "LFS-1") out.push(issue("error", "spec is not LFS-1"));
  requireString(json, "tool", out);
  requireRuleId(json, "rule_id", out);
  requireString(json, "policy", out);
  requireString(json, "emit", out);
  requireInt(json, "start_fuel", out);
  if (!isObject(json.input)) out.push(issue("error", "missing input object"));
  else {
    requireInt(json.input, "bytes", out, "input.");
    requireInt(json.input, "functions", out, "input.");
    requireSha(json.input, "sha256", out, "input.");
  }
  if (!isObject(json.output)) out.push(issue("error", "missing output object"));
  else {
    requireInt(json.output, "bytes", out, "output.");
    requireInt(json.output, "growth_permille", out, "output.");
  }
  if (!isObject(json.plan)) out.push(issue("error", "missing plan object"));
  else {
    requireInt(json.plan, "charge_points", out, "plan.");
    requireInt(json.plan, "max_segment_cost", out, "plan.");
    if (!isObject(json.plan.dynamic_sites)) out.push(issue("error", "missing plan.dynamic_sites"));
    else {
      requireInt(json.plan.dynamic_sites, "grow", out, "plan.dynamic_sites.");
      requireInt(json.plan.dynamic_sites, "bulk8", out, "plan.dynamic_sites.");
      requireInt(json.plan.dynamic_sites, "bulk1", out, "plan.dynamic_sites.");
    }
    requireInt(json.plan, "flat_table_ops", out, "plan.");
  }
  requireArray(json, "warnings", out);
  if (json.rule_sha256 === undefined) {
    out.push(issue("warning", "rule_sha256 is absent; identity is limited to rule_id"));
  } else if (!isString(json.rule_sha256) || !SHA256.test(json.rule_sha256)) {
    out.push(issue("warning", "rule_sha256 is not a 64-hex digest"));
  }
  return out;
}

function validateVerify(json) {
  const out = [];
  if (typeof json.ok !== "boolean") out.push(issue("error", "missing boolean ok"));
  requireString(json, "verification_level", out);
  requireSha(json, "erased_sha256", out, "", true);
  if (!Array.isArray(json.violations)) out.push(issue("error", "missing violations array"));
  else {
    json.violations.forEach((v, i) => {
      if (!isObject(v)) return out.push(issue("error", `violation ${i} is not an object`));
      requireString(v, "code", out, `violations[${i}].`);
      requireIntOrNull(v, "func", out, `violations[${i}].`);
      requireIntOrNull(v, "offset", out, `violations[${i}].`);
      requireString(v, "message", out, `violations[${i}].`);
    });
  }
  if (!isObject(json.stats)) out.push(issue("error", "missing stats object"));
  else {
    requireInt(json.stats, "functions_checked", out, "stats.");
    requireInt(json.stats, "charge_points", out, "stats.");
    requireInt(json.stats, "max_segment_cost", out, "stats.");
  }
  return out;
}

export function boundKind(json) {
  if (json?.bound_type === "conditional" || json?.verification_level === "conditional-bound") return "conditional";
  if (json?.result === "Bounded" || json?.result === "Unbounded") return json.result;
  return "unknown";
}

function validateBound(json) {
  const out = [];
  requireString(json, "export", out);
  if (json.schema_version !== undefined && json.schema_version !== "report-v1") {
    out.push(issue("error", "schema_version is not report-v1"));
  }
  const kind = boundKind(json);
  if (kind === "conditional") {
    requireString(json, "bound_type", out);
    if (json.bound_type !== "conditional") out.push(issue("error", "bound_type must be conditional"));
    requireString(json, "expression", out);
    requireSha(json, "expression_hash", out);
    requireString(json, "verification_level", out);
    if (json.verification_level !== "conditional-bound") {
      out.push(issue("error", "verification_level must be conditional-bound"));
    }
    if (!isString(json.constraints)) out.push(issue("error", "missing string constraints"));
    requireSha(json, "constraint_hash", out);
    if (json.module_sha256 !== undefined) requireSha(json, "module_sha256", out);
    if (json.rule_sha256 !== undefined) requireSha(json, "rule_sha256", out);
    if (json.analysis_rule !== undefined && json.analysis_rule !== "symbolic-v2") {
      out.push(issue("error", "unsupported symbolic analysis rule"));
    }
    if (json.loop_proofs !== undefined && (
      json.analysis_rule !== "symbolic-v2" || !Array.isArray(json.loop_proofs) ||
      json.loop_proofs.some((proof) => !isObject(proof) || proof.rule !== "i32-u32-countdown-v1" ||
        proof.step !== -1 || !isString(proof.max_iterations) || !proof.max_iterations ||
        !["func", "offset", "counter_param", "max_over_domain"].every((k) => isU32(proof[k])) ||
        !isInt(proof.zero_check_cost) || proof.zero_check_cost < 0 ||
        !isInt(proof.iteration_cost) || proof.iteration_cost <= 0)
    )) out.push(issue("error", "invalid loop proofs"));
    if (typeof json.precondition_enforced !== "boolean") {
      out.push(issue("error", "missing boolean precondition_enforced"));
    }
    if (json.host_work !== "excluded") out.push(issue("error", "host_work must be excluded"));
    if (!Array.isArray(json.parameters)) out.push(issue("error", "missing parameters array"));
    else {
      json.parameters.forEach((p, i) => {
        if (!isObject(p)) return out.push(issue("error", `parameter ${i} is not an object`));
        ["index", "wasm_type", "bit_width", "interpretation", "minimum", "maximum"].forEach((k) => {
          if (p[k] === undefined) out.push(issue("error", `missing parameters[${i}].${k}`));
        });
        requireInt(p, "index", out, `parameters[${i}].`);
        if (!isString(p.wasm_type)) out.push(issue("error", `parameters[${i}].wasm_type must be a string`));
        requireInt(p, "bit_width", out, `parameters[${i}].`);
        if (!isString(p.interpretation)) out.push(issue("error", `parameters[${i}].interpretation must be a string`));
        requireInt(p, "minimum", out, `parameters[${i}].`);
        requireInt(p, "maximum", out, `parameters[${i}].`);
      });
    }
  } else if (kind === "Bounded") {
    requireInt(json, "bound", out);
    if (json.import_call_cost !== undefined) requireInt(json, "import_call_cost", out);
    if (json.host_work !== undefined && json.host_work !== "excluded") {
      out.push(issue("error", "host_work must be excluded"));
    }
  } else if (kind === "Unbounded") {
    requireString(json, "reason", out);
    requireInt(json, "func", out);
    requireInt(json, "offset", out);
    if (json.chain !== undefined) {
      if (!Array.isArray(json.chain)) out.push(issue("error", "chain must be an array"));
      else if (!json.chain.every(isInt)) out.push(issue("error", "chain items must be call depths"));
    }
    if (json.host_work !== undefined && json.host_work !== "excluded") {
      out.push(issue("error", "host_work must be excluded"));
    }
  } else {
    out.push(issue("error", "report is neither Bounded, Unbounded nor conditional"));
  }
  return out;
}

function isU32(value) {
  return Number.isInteger(value) && value >= 0 && value <= 4294967295;
}

function validateAdmissionEvidence(evidence, bound, out) {
  if (!isObject(evidence) || evidence.analysis_rule !== "symbolic-v2" ||
      !["pass", "fail"].includes(evidence.decision) || evidence.guest_executed !== false ||
      !isInt(bound) || !isInt(evidence.recomputed_bound) || evidence.recomputed_bound < 0 ||
      evidence.recomputed_bound > bound) {
    out.push(issue("error", "invalid conditional admission evidence"));
    return;
  }
  requireSha(evidence, "expression_hash", out);
  requireSha(evidence, "constraint_hash", out);
}

function validateAdmission(json) {
  const out = [];
  validateAdmissionEvidence(json, json.bound, out);
  requireString(json, "export", out);
  for (const key of ["module_sha256", "metered_sha256", "rule_sha256"]) requireSha(json, key, out);
  if (!Array.isArray(json.arguments) || !json.arguments.every(isU32) ||
      json.verification_level !== "original-bound" || !isInt(json.bound) || !isInt(json.budget) ||
      json.bound < 0 || json.budget < 0 || (json.bound <= json.budget) !== (json.decision === "pass")) {
    out.push(issue("error", "invalid invocation arguments, verification or budget"));
  }
  return out;
}

function validateAudit(json) {
  const out = [];
  if (json.schema_version !== "audit-v1") out.push(issue("error", "schema_version is not audit-v1"));
  requireString(json, "run_id", out);
  requireString(json, "stage", out);
  requireString(json, "module", out);
  requireString(json, "export", out);
  requireIntOrNull(json, "budget", out);
  requireIntOrNull(json, "bound", out);
  if (typeof json.verification_ok !== "boolean") {
    out.push(issue("error", "missing boolean verification_ok"));
  }
  if (json.decision !== "pass" && json.decision !== "fail") {
    out.push(issue("error", "decision must be pass or fail"));
  }
  if (!Array.isArray(json.problems)) out.push(issue("error", "missing problems array"));
  else if (!json.problems.every(isString)) out.push(issue("error", "problems items must be strings"));
  else if (json.decision === "fail" && json.problems.length === 0) {
    out.push(issue("error", "decision fail requires at least one problem"));
  } else if (json.decision === "pass" && json.problems.length > 0) {
    out.push(issue("error", "decision pass but problems is not empty"));
  }
  if (json.module_sha256 !== null && json.module_sha256 !== undefined) requireSha(json, "module_sha256", out);
  if (json.decision === "pass" && (
    json.stage !== "complete" || json.verification_ok !== true ||
    !isInt(json.budget) || !isInt(json.bound) || json.budget < 0 || json.bound < 0 || json.bound > json.budget ||
    !SHA256.test(json.module_sha256 ?? "") || !SHA256.test(json.metered_sha256 ?? "")
  )) out.push(issue("error", "passing audit has inconsistent budget, verification or artifact identity"));
  if (json.report_sha256 !== undefined) {
    if (!isObject(json.report_sha256) ||
        Object.keys(json.report_sha256).some((key) => !["bound", "instrument", "verify", "admit"].includes(key))) {
      out.push(issue("error", "invalid audit report_sha256"));
    } else {
      for (const key of Object.keys(json.report_sha256)) requireSha(json.report_sha256, key, out, "report_sha256.");
    }
  }
  const conditional = json.invocation_arguments !== undefined;
  if (conditional && (!Array.isArray(json.invocation_arguments) || !json.invocation_arguments.every(isU32))) {
    out.push(issue("error", "invalid invocation_arguments"));
  }
  if (json.conditional_admission !== undefined) {
    validateAdmissionEvidence(json.conditional_admission, json.bound, out);
    if (!conditional) out.push(issue("error", "conditional admission is missing invocation arguments"));
  }
  if (conditional && json.decision === "pass" && (
    json.conditional_admission?.decision !== "pass" ||
    json.comparison_basis !== "lfs-1/strict/inline/conditional-invocation" ||
    !SHA256.test(json.report_sha256?.admit ?? "") || json.commands?.admit?.status !== "ok" ||
    json.commands?.admit?.exit_code !== 0
  )) out.push(issue("error", "passing audit has no matching invocation admission"));
  if (!isObject(json.commands)) out.push(issue("error", "missing commands object"));
  else {
    (conditional ? ["bound", "instrument", "verify", "admit"] : ["bound", "instrument", "verify"]).forEach((k) => {
      const c = json.commands[k];
      if (!isObject(c)) return out.push(issue("error", `missing commands.${k}`));
      if (!["not_run", "ok", "failed"].includes(c.status)) {
        out.push(issue("error", `invalid commands.${k}.status`));
      }
      requireIntOrNull(c, "exit_code", out, `commands.${k}.`);
    });
  }
  if (json.metered_sha256 !== null && json.metered_sha256 !== undefined) {
    requireSha(json, "metered_sha256", out);
  }
  if (json.metered_bytes !== null && json.metered_bytes !== undefined) {
    requireInt(json, "metered_bytes", out);
  }
  if (json.rule_id !== null && json.rule_id !== undefined) requireRuleId(json, "rule_id", out);
  if (json.rule_sha256 !== null && json.rule_sha256 !== undefined) requireSha(json, "rule_sha256", out);
  if (json.growth_permille !== null && json.growth_permille !== undefined) {
    requireInt(json, "growth_permille", out);
  }
  if (json.baseline !== null && json.baseline !== undefined) {
    const base = json.baseline;
    if (!isObject(base)) out.push(issue("error", "baseline is not an object"));
    else {
      const statuses = ["not_requested", "missing", "invalid", "incomparable", "comparable"];
      if (!statuses.includes(base.status)) out.push(issue("error", "invalid baseline status"));
      if (!isString(base.reason)) out.push(issue("error", "baseline reason must be a string"));
      ["bound", "growth_permille", "bound_delta", "growth_delta"].forEach((k) => {
        if (base[k] !== null) requireInt(base, k, out, "baseline.");
      });
      if (base.run_id !== null && base.run_id !== undefined && !isString(base.run_id)) {
        out.push(issue("error", "baseline run_id must be a string or null"));
      }
      if (base.module_sha256 !== null && base.module_sha256 !== undefined) {
        requireSha(base, "module_sha256", out, "baseline.");
      }
      if (base.rule_id !== null && base.rule_id !== undefined) {
        requireRuleId(base, "rule_id", out, "baseline.");
      }
    }
  }
  return out;
}

function validateInspect(json) {
  const out = [];
  if (json.spec !== "LFS-1") out.push(issue("error", "spec is not LFS-1"));
  requireInt(json, "bytes", out);
  requireInt(json, "functions", out);
  requireInt(json, "imported_functions", out);
  requireInt(json, "globals", out);
  requireInt(json, "exports", out);
  requireInt(json, "charge_points", out);
  requireInt(json, "max_segment_cost", out);
  requireRuleId(json, "rule_id", out);
  return out;
}

function validateCostTable(json) {
  const out = [];
  if (json.spec !== "LFS-1") out.push(issue("error", "spec is not LFS-1"));
  requireString(json, "name", out);
  requireRuleId(json, "rule_id", out);
  if (!Array.isArray(json.entries)) out.push(issue("error", "missing entries array"));
  else {
    json.entries.forEach((e, i) => {
      if (!isObject(e)) return out.push(issue("error", `entry ${i} is not an object`));
      requireInt(e, "opcode", out, `entries[${i}].`);
      requireString(e, "name", out, `entries[${i}].`);
      requireInt(e, "cost", out, `entries[${i}].`);
      if (e.segment_cost !== undefined) requireInt(e, "segment_cost", out, `entries[${i}].`);
    });
  }
  return out;
}

function validateAnalysis(json) {
  const out = [];
  if (json.format !== ANALYSIS_FORMAT) out.push(issue("error", `format is not ${ANALYSIS_FORMAT}`));
  requireString(json, "tool", out);
  requireString(json, "generated_at", out);
  if (!isObject(json.source)) out.push(issue("error", "missing source object"));
  else {
    requireString(json.source, "name", out, "source.");
    requireInt(json.source, "bytes", out, "source.");
    requireSha(json.source, "sha256", out, "source.");
  }
  if (!isObject(json.rule)) out.push(issue("error", "missing rule object"));
  else requireRuleId(json.rule, "id", out, "rule.");
  if (!Array.isArray(json.functions)) out.push(issue("error", "missing functions array"));
  else {
    const codeIndices = new Set();
    json.functions.forEach((f, i) => {
      if (!isObject(f)) return out.push(issue("error", `function ${i} is not an object`));
      if (!Number.isSafeInteger(f.code_index) || f.code_index < 0 || codeIndices.has(f.code_index)) {
        out.push(issue("error", `invalid or duplicate code_index in functions[${i}]`));
      }
      codeIndices.add(f.code_index);
      requireInt(f, "index", out, `functions[${i}].`);
      if (!Number.isSafeInteger(f.instr_count) || f.instr_count < 0) {
        out.push(issue("error", `invalid instr_count in functions[${i}]`));
      }
      if (!Array.isArray(f.segments)) return out.push(issue("error", `functions[${i}].segments is not an array`));
      let previousEnd = 0;
      f.segments.forEach((s, j) => {
        if (!isObject(s)) return out.push(issue("error", `functions[${i}].segments[${j}] is not an object`));
        const length = s.length ?? 1;
        if (!Number.isSafeInteger(s.start_index) || !Number.isSafeInteger(length) ||
            s.start_index < previousEnd || length < 1 || length > f.instr_count - s.start_index) {
          out.push(issue("error", `invalid or overlapping segment in functions[${i}].segments[${j}]`));
        } else previousEnd = s.start_index + length;
        requireInt(s, "cost", out, `functions[${i}].segments[${j}].`);
        requireInt(s, "offset", out, `functions[${i}].segments[${j}].`);
      });
      const structured = f.segment_source === "cli-inspect-analysis";
      if (structured || f.dynamic_sites !== undefined || f.worst_path !== undefined) {
        if (!structured) out.push(issue("error", `missing structured source in functions[${i}]`));
        if (f.segments.some((s) => !isObject(s) || !Number.isSafeInteger(s.length) || s.check_after_charge !== true ||
            typeof s.is_entry !== "boolean" || typeof s.is_loop_head !== "boolean")) {
          out.push(issue("error", `missing strict plan metadata in functions[${i}]`));
        }
        if (!Array.isArray(f.dynamic_sites) || f.dynamic_sites.some((s) => !isObject(s) ||
            !Number.isSafeInteger(s.index) || s.index < 0 || s.index >= f.instr_count ||
            !Number.isSafeInteger(s.offset) || s.offset < 0 || !["grow", "bulk8", "bulk1"].includes(s.helper))) {
          out.push(issue("error", `invalid dynamic_sites in functions[${i}]`));
        }
        const b = f.worst_path;
        if (!isObject(b) || !(b.result === "Bounded" && isInt(b.bound) && b.bound >= 0 &&
          isInt(b.import_call_cost) && b.import_call_cost >= 0 && b.import_call_cost <= b.bound ||
          b.result === "Unbounded" && typeof b.reason === "string" && Number.isSafeInteger(b.offset))) {
          out.push(issue("error", `invalid worst_path in functions[${i}]`));
        }
      }
    });
  }
  if (json.limitations !== undefined && !Array.isArray(json.limitations)) {
    out.push(issue("warning", "limitations is not an array"));
  }
  return out;
}

function validateBundle(json) {
  const out = [];
  if (json.format !== BUNDLE_FORMAT) out.push(issue("error", `format is not ${BUNDLE_FORMAT}`));
  requireString(json, "generated_at", out);
  requireString(json, "tool", out);
  if (!isObject(json.module)) out.push(issue("error", "missing module object"));
  else {
    requireString(json.module, "file", out, "module.");
    requireSha(json.module, "sha256", out, "module.");
    requireInt(json.module, "bytes", out, "module.");
  }
  requireRuleId(json, "rule_id", out);
  if (json.commands !== undefined && (!Array.isArray(json.commands) || json.commands.some((c) =>
    !isObject(c) || typeof c.label !== "string" || !Array.isArray(c.argv) || !c.argv.every(isString)))) {
    out.push(issue("error", "invalid bundle command list"));
  }
  if (json.bound_errors !== undefined && (!Array.isArray(json.bound_errors) ||
      json.bound_errors.some((e) => !isObject(e) || typeof e.export !== "string"))) {
    out.push(issue("error", "invalid bundle bound_errors"));
  }
  if (!Array.isArray(json.files)) out.push(issue("error", "missing files array"));
  else {
    const filenames = new Set();
    let originals = 0;
    json.files.forEach((f, i) => {
      if (!isObject(f)) return out.push(issue("error", `files[${i}] is not an object`));
      requireString(f, "file", out, `files[${i}].`);
      requireString(f, "kind", out, `files[${i}].`);
      requireInt(f, "bytes", out, `files[${i}].`);
      requireSha(f, "sha256", out, `files[${i}].`);
      if (typeof f.file !== "string" || !/^[^/\\:\u0000-\u001f]+\.(?:wasm|json)$/i.test(f.file) ||
          f.file.toLowerCase() === "manifest.json" || filenames.has(f.file.toLowerCase())) {
        out.push(issue("error", `invalid or duplicate bundle filename at files[${i}]`));
      } else filenames.add(f.file.toLowerCase());
      if (!["wasm", "wasm-metered", "instrument", "verify", "inspect", "costTable", "analysis", "bound"].includes(f.kind)) {
        out.push(issue("error", `unknown bundle file kind at files[${i}]`));
      }
      if (f.kind === "wasm") {
        originals++;
        if (f.file !== json.module?.file || f.sha256 !== json.module?.sha256 || f.bytes !== json.module?.bytes) {
          out.push(issue("error", "bundle module identity differs from its file entry"));
        }
      }
    });
    if (originals !== 1) out.push(issue("error", "bundle must declare exactly one original module"));
  }
  return out;
}

const LABELS = {
  instrument: "Instrument report",
  verify: "Verification report",
  bound: "Static bound report",
  inspect: "Inspect report",
  costTable: "Cost table",
  analysis: "Studio analysis",
  manifest: "Studio bundle manifest",
  audit: "CI audit summary",
  admission: "Invocation admission",
  certV2: "LFS-2 certificate (cert-v2)",
  optWitness: "Optimization witness (opt-witness-v1)",
  boundV2: "Static bound v2 report",
  admitV2: "Multi-dimensional admission v2",
  governV2: "Governance v2 report",
  verifyV2: "Verification v2 report",
  unknown: "Unrecognized file",
};

function validateLfs2Object(json, requiredKeys) {
  const out = [];
  for (const key of requiredKeys) {
    if (!(key in json)) out.push(issue("error", `missing required ${key}`));
  }
  return out;
}

export function classifyReport(text, name = "report.json") {
  let json;
  try {
    json = parseJson(text);
  } catch (err) {
    return {
      kind: "unknown",
      label: LABELS.unknown,
      json: null,
      raw: text,
      name,
      issues: [issue("error", err.message)],
      fatal: true,
    };
  }

  const unknownSpec = isObject(json) && json.spec !== undefined && json.spec !== "LFS-1" && json.spec !== "LFS-2";
  let kind = "unknown";
  if (isObject(json) && json.format === BUNDLE_FORMAT) kind = "manifest";
  else if (isObject(json) && json.format === ANALYSIS_FORMAT) kind = "analysis";
  else if (isObject(json) && json.schema_version === "audit-v1" && "decision" in json && "problems" in json) kind = "audit";
  else if (isObject(json) && json.schema_version === "bound-admission-v1") kind = "admission";
  else if (isObject(json) && json.schema_version === "cert-v2") kind = "certV2";
  else if (isObject(json) && json.schema_version === "opt-witness-v1") kind = "optWitness";
  else if (isObject(json) && json.schema_version === "bound-v2") kind = "boundV2";
  else if (isObject(json) && json.schema_version === "admit-v2") kind = "admitV2";
  else if (isObject(json) && json.schema_version === "govern-v2") kind = "governV2";
  else if (isObject(json) && json.schema_version === "verify-v2") kind = "verifyV2";
  else if (unknownSpec) kind = "unknown";
  else if (isObject(json) && json.spec === "LFS-2") kind = "unknown";
  else if (
    isObject(json) &&
    ((json.result === "Bounded" || json.result === "Unbounded") ||
      (json.bound_type === "conditional" && "expression" in json)) &&
    "export" in json
  )
    kind = "bound";
  else if (isObject(json) && typeof json.ok === "boolean" && "violations" in json) kind = "verify";
  else if (isObject(json) && json.spec === "LFS-1" && Array.isArray(json.entries)) kind = "costTable";
  else if (isObject(json) && json.spec === "LFS-1" && isObject(json.input) && isObject(json.plan)) kind = "instrument";
  else if (isObject(json) && json.spec === "LFS-1" && "bytes" in json && "functions" in json) kind = "inspect";

  let issues = [];
  if (kind === "instrument") issues = validateInstrument(json);
  else if (kind === "verify") issues = validateVerify(json);
  else if (kind === "bound") issues = validateBound(json);
  else if (kind === "inspect") issues = validateInspect(json);
  else if (kind === "costTable") issues = validateCostTable(json);
  else if (kind === "analysis") issues = validateAnalysis(json);
  else if (kind === "manifest") issues = validateBundle(json);
  else if (kind === "audit") issues = validateAudit(json);
  else if (kind === "admission") issues = validateAdmission(json);
  else if (kind === "certV2") issues = validateLfs2Object(json, ["schema_version", "spec", "abi_version", "ruleset_v2_sha256"]);
  else if (kind === "optWitness") issues = validateLfs2Object(json, ["schema_version", "functions"]);
  else if (kind === "boundV2") {
    issues = validateLfs2Object(json, ["schema_version", "status", "export"]);
    if (json.host_work !== "excluded") {
      issues.push(issue("error", "host_work must be excluded"));
    }
  }
  else if (kind === "admitV2") issues = validateLfs2Object(json, ["schema_version", "decision"]);
  else if (kind === "governV2") issues = validateLfs2Object(json, ["schema_version", "ok", "cert_v2", "opt_witness", "verify_initial"]);
  else if (kind === "verifyV2") issues = validateLfs2Object(json, ["schema_version", "ok", "level", "violations", "erased_sha256"]);
  else if (unknownSpec) {
    issues = [issue("error", `unknown spec ${JSON.stringify(json.spec)}; original file preserved`)];
  } else {
    issues = [issue("error", "file does not match a known LIWENFuel report shape")];
  }

  const fatal = issues.some((x) => x.severity === "error");
  return { kind, label: LABELS[kind], json, raw: text, name, issues, fatal };
}

export function sumInts(values) {
  let total = 0n;
  for (const v of values) total += BigInt(isInt(v) ? v : 0);
  return total;
}

export function countBy(list, keyFn) {
  const map = new Map();
  for (const item of list) {
    const key = keyFn(item);
    map.set(key, (map.get(key) ?? 0) + 1);
  }
  return [...map.entries()].sort((a, b) => b[1] - a[1]);
}

export function instrumentSummary(report) {
  const j = report.json;
  return {
    ruleId: j.rule_id,
    ruleSha256: j.rule_sha256 ?? "",
    policy: j.policy,
    enforcement: j.enforcement ?? "",
    emit: j.emit,
    inputSha256: j.input.sha256,
    inputBytes: intText(j.input.bytes),
    inputFunctions: intText(j.input.functions),
    outputBytes: intText(j.output.bytes),
    growthPermille: intText(j.output.growth_permille),
    chargePoints: intText(j.plan.charge_points),
    maxSegmentCost: intText(j.plan.max_segment_cost),
    maxOverrunFuel: j.plan.max_overrun_fuel === undefined ? null : intText(j.plan.max_overrun_fuel),
    warnings: j.warnings,
  };
}

export function verifyViolations(report) {
  return report.json.violations.map((v) => ({
    code: v.code,
    func: v.func,
    offset: v.offset,
    message: v.message,
  }));
}

export function verificationLevelLabel(level) {
  if (level === "original-bound") return "V1–V4 (original-bound)";
  if (level === "conditional-bound") return "V1–V4 + conditional bound (parameters checked at run)";
  if (level === "structural") return "V1, V2, V4 (structural; original module absent)";
  return level;
}

export function boundLabel(report) {
  const j = report.json;
  if (j.result === "Bounded") return `Bounded(${intText(j.bound)})`;
  if (boundKind(j) === "conditional") return `Conditional: ${j.expression}`;
  return `Unbounded: ${j.reason}`;
}

export function parameterDomainText(report) {
  const j = report?.json ?? report;
  if (!j || boundKind(j) !== "conditional") return null;
  return (j.parameters ?? []).map((p) => `n${intText(p.index)} in [${intText(p.minimum)}, ${intText(p.maximum)}]`).join("; ");
}
