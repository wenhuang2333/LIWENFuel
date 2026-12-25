// Builds a full LFS-1 + LFS-2 workspace showcase bundle from real liwenfuel-web outputs.

import { decodeModule } from "./wasm.js";
import { base64ToBytes } from "./web-core-client.js";
import { parseJson } from "./json.js";

export const SHOWCASE_DEFAULT_ID = "branch_loop_opt";
export const SHOWCASE_SAMPLE_IDS = ["branch_loop_opt", "sandbox_all", "affine_loop", "tail_recursive"];

async function sha256Text(text) {
  const bytes = new TextEncoder().encode(text);
  const buf = await crypto.subtle.digest("SHA-256", bytes);
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

async function sha256Bytes(bytes) {
  const buf = await crypto.subtle.digest("SHA-256", bytes);
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function buildSegmentsForFunction(fn, govFn, bound) {
  const instrs = fn.body?.instrs ?? [];
  const instrCount = instrs.length;
  const rawPoints = Array.isArray(govFn?.points) ? govFn.points : [];
  const byIdx = new Map();
  for (const p of rawPoints) {
    const idx = Number(p.instr_idx);
    if (!Number.isInteger(idx) || idx < 0 || idx >= instrCount) continue;
    byIdx.set(idx, (byIdx.get(idx) ?? 0) + Math.max(0, Math.round(Number(p.cost) || 0)));
  }
  const indices = [...byIdx.keys()].sort((a, b) => a - b);
  const segments = [];
  for (let i = 0; i < indices.length; i++) {
    const startIndex = indices[i];
    const nextIndex = i + 1 < indices.length ? indices[i + 1] : instrCount;
    const instr = instrs[startIndex];
    const off = instr?.offset ?? 0;
    segments.push({
      start_index: startIndex,
      length: Math.max(1, nextIndex - startIndex),
      cost: byIdx.get(startIndex),
      offset: off,
      decoded_offset: off,
      is_entry: startIndex === 0,
      is_loop_head: instr?.name === "loop",
      check_after_charge: true,
    });
  }
  const totalSegCost = segments.reduce((sum, s) => sum + s.cost, 0);
  let worstPath;
  if (bound && bound.status === "unbounded") {
    worstPath = {
      result: "Unbounded",
      reason: String(bound.explanation?.detail || bound.explanation?.reason_code || "UNBOUNDED"),
      offset: 0,
    };
  } else {
    const upper = bound && bound.status === "bounded" && Number.isFinite(Number(bound.fuel_upper))
      ? Math.max(0, Math.round(Number(bound.fuel_upper)))
      : totalSegCost;
    worstPath = { result: "Bounded", bound: upper, import_call_cost: 0 };
  }
  return {
    code_index: fn.codeIndex,
    index: fn.index,
    instr_count: instrCount,
    segment_source: "cli-inspect-analysis",
    segments,
    dynamic_sites: [],
    worst_path: worstPath,
  };
}

async function buildBoundReport(exportEntry, boundResult, origSha, ruleSha) {
  const base = {
    schema_version: "report-v1",
    export: exportEntry.name,
    module_sha256: origSha,
    rule_sha256: ruleSha,
    host_work: "excluded",
  };
  if (!boundResult || boundResult.status === "unbounded") {
    return {
      ...base,
      result: "Unbounded",
      reason: String(boundResult?.explanation?.detail || boundResult?.explanation?.reason_code || "RECURSION_DETECTED"),
      func: exportEntry.index,
      offset: 0,
    };
  }
  const expr = String(boundResult.fuel_poly ?? boundResult.fuel_upper ?? 0);
  const constraints = Array.isArray(boundResult.param_constraints) ? boundResult.param_constraints : [];
  if (constraints.length > 0 && /p\d+/.test(expr)) {
    const normalizedExpr = expr.replace(/\bp(\d+)\b/g, "p$1");
    const constraintText = constraints.map((p) => `p${Number(p.param ?? 0)} in [${Number(p.min ?? 0)}, ${Number(p.max ?? 1024)}]`).join(" && ");
    return {
      ...base,
      bound_type: "conditional",
      verification_level: "conditional-bound",
      expression: normalizedExpr,
      expression_hash: await sha256Text(normalizedExpr),
      constraints: constraintText,
      constraint_hash: await sha256Text(constraintText),
      precondition_enforced: false,
      parameters: constraints.map((p) => ({
        index: Number(p.param ?? 0),
        wasm_type: "i32",
        bit_width: 32,
        interpretation: "unsigned",
        minimum: Number(p.min ?? 0),
        maximum: Number(p.max ?? 1024),
      })),
    };
  }
  return {
    ...base,
    result: "Bounded",
    bound: Math.max(0, Math.round(Number(boundResult.fuel_upper ?? 0))),
    import_call_cost: 0,
  };
}

export async function generateShowcaseFiles({
  sample,
  policy,
  govern,
  verify,
  boundsByExport,
  costTableText,
}) {
  const origBytes = base64ToBytes(sample.wasm_base64);
  const govBytes = base64ToBytes(govern.governed_base64);
  const origMod = decodeModule(origBytes);
  const [origSha, govSha, costTableSha] = await Promise.all([
    sha256Bytes(origBytes),
    sha256Bytes(govBytes),
    sha256Text(costTableText),
  ]);
  const costJson = parseJson(costTableText);
  const ruleId = String(costJson.rule_id || "29c4f2e4f979920a");
  const now = new Date().toISOString();

  const stats = govern.stats ?? {};
  const origName = `${sample.id}.wasm`;
  const govName = `${sample.id}.gov.wasm`;
  const maxSegCost = Math.max(
    Number(stats.max_segment_cost ?? 0),
    Number(verify.max_segment_cost ?? 0),
    ...(govern.functions ?? []).map((f) => Number(f.max_segment_cost ?? 0)),
  );

  const instrumentJson = {
    spec: "LFS-1",
    tool: "liwenfuel-web",
    rule_id: ruleId,
    rule_sha256: costTableSha,
    policy: policy?.opt?.coalesce === false ? "strict" : "opt-v1",
    emit: "inline",
    start_fuel: Number(policy?.fuel?.start_fuel ?? 1000000),
    input: {
      bytes: origBytes.length,
      functions: origMod.stats.functions,
      sha256: origSha,
    },
    output: {
      bytes: govBytes.length,
      growth_permille: origBytes.length
        ? Math.round(((govBytes.length - origBytes.length) * 1000) / origBytes.length)
        : 0,
    },
    plan: {
      charge_points: Number(stats.opt_charge_points ?? stats.charge_points ?? 0),
      max_segment_cost: maxSegCost,
      dynamic_sites: {
        grow: 0,
        bulk8: 0,
        bulk1: 0,
      },
      flat_table_ops: 0,
    },
    warnings: [],
  };

  const verifyJson = {
    ok: Boolean(verify.ok),
    verification_level: String(verify.level || "original-bound"),
    erased_sha256: String(verify.erased_sha256 || ""),
    violations: (verify.violations ?? []).map((v) => ({
      code: String(v.code || "ERR"),
      func: Number.isSafeInteger(v.func_index) ? v.func_index : null,
      offset: Number.isSafeInteger(v.instr_offset) ? v.instr_offset : null,
      message: String(v.detail || v.name || v.code || ""),
    })),
    stats: {
      functions_checked: Number(verify.functions_checked ?? 0),
      charge_points: Number(verify.charge_points ?? 0),
      max_segment_cost: Number(verify.max_segment_cost ?? 0),
    },
  };

  const govFnMap = new Map((govern.functions ?? []).map((f) => [Number(f.func_index), f]));
  const boundMap = new Map(boundsByExport.map((entry) => [entry.exportEntry.index, entry.bound]));
  const analysisFunctions = origMod.definedFunctions.map((fn) =>
    buildSegmentsForFunction(fn, govFnMap.get(fn.index), boundMap.get(fn.index)),
  );
  const analysisJson = {
    format: "liwenfuel-studio-analysis/1",
    tool: "liwenfuel-web",
    generated_at: now,
    source: {
      name: origName,
      bytes: origBytes.length,
      sha256: origSha,
    },
    rule: { id: ruleId },
    functions: analysisFunctions,
  };

  const entries = [
    { file: origName, kind: "wasm", bytes: origBytes },
    { file: govName, kind: "wasm-metered", bytes: govBytes },
    { file: "cost-table.json", kind: "costTable", bytes: new TextEncoder().encode(costTableText) },
    { file: "instrument.json", kind: "instrument", bytes: new TextEncoder().encode(JSON.stringify(instrumentJson, null, 2)) },
    { file: "verify.json", kind: "verify", bytes: new TextEncoder().encode(JSON.stringify(verifyJson, null, 2)) },
    { file: "analysis.json", kind: "analysis", bytes: new TextEncoder().encode(JSON.stringify(analysisJson, null, 2)) },
  ];

  for (const { exportEntry, bound } of boundsByExport) {
    const report = await buildBoundReport(exportEntry, bound, origSha, costTableSha);
    entries.push({
      file: `${exportEntry.name}.bound.json`,
      kind: "bound",
      bytes: new TextEncoder().encode(JSON.stringify(report, null, 2)),
    });
  }

  const manifestFiles = await Promise.all(
    entries.map(async (e) => ({
      file: e.file,
      kind: e.kind,
      bytes: e.bytes.length,
      sha256: await sha256Bytes(e.bytes),
    })),
  );

  const manifestJson = {
    format: "liwenfuel-studio-bundle/1",
    generated_at: now,
    tool: "liwenfuel-web",
    module: {
      file: origName,
      sha256: origSha,
      bytes: origBytes.length,
    },
    rule_id: ruleId,
    files: manifestFiles,
    commands: [
      { label: "govern", exit: 0, argv: ["liwenfuel", "govern", origName, "-o", govName, "--trace"] },
      { label: "verify --v2", exit: 0, argv: ["liwenfuel", "verify", "--v2", govName, "--original", origName] },
      ...boundsByExport.map(({ exportEntry }) => ({
        label: `bound --v2:${exportEntry.name}`,
        exit: 0,
        argv: ["liwenfuel", "bound", origName, "--v2", "--export", exportEntry.name],
      })),
    ],
    issues: [],
    warnings: [],
  };

  return {
    origName,
    origSha,
    govSha,
    origMod,
    entries,
    manifestBytes: new TextEncoder().encode(JSON.stringify(manifestJson, null, 2)),
  };
}
