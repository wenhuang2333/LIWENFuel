import { test } from "node:test";
import assert from "node:assert/strict";
import { classifyReport, boundKind, BUNDLE_FORMAT, ANALYSIS_FORMAT } from "../src/reports.js";
import { AUDIT_DIR, CONDITIONAL_DIR, FIXTURE_V2_DIR, fixtureObjects, readFixture } from "./helpers.mjs";

test("classifies every fixture report", async () => {
  const { reports } = await fixtureObjects();
  const expected = {
    "instrument.json": "instrument",
    "verify.json": "verify",
    "inspect.json": "inspect",
    "cost-table.json": "costTable",
    "analysis.json": "analysis",
    "bound-0-run.json": "bound",
    "manifest.json": "manifest",
  };
  for (const [name, kind] of Object.entries(expected)) {
    assert.equal(reports[name].report.kind, kind, name);
    assert.equal(reports[name].report.fatal, false, `${name} issues: ${JSON.stringify(reports[name].report.issues)}`);
  }
});

test("classifies 0.2.0 reports carrying schema_version", async () => {
  const { reports } = await fixtureObjects(FIXTURE_V2_DIR);
  for (const name of ["instrument.json", "verify.json", "inspect.json", "cost-table.json", "bound-0-run.json"]) {
    assert.equal(reports[name].report.fatal, false, `${name}: ${JSON.stringify(reports[name].report.issues)}`);
  }
});

test("classifies a conditional bound report", async () => {
  const text = (await readFixture("bound-run.json", CONDITIONAL_DIR)).toString("utf8");
  const report = classifyReport(text, "bound-run.json");
  assert.equal(report.kind, "bound");
  assert.equal(report.fatal, false);
  assert.equal(boundKind(report.json), "conditional");
  assert.equal(report.json.verification_level, "conditional-bound");
});

test("classifies a CI audit summary", async () => {
  const text = (await readFixture("audit-summary.json", AUDIT_DIR)).toString("utf8");
  const report = classifyReport(text, "audit-summary.json");
  assert.equal(report.kind, "audit");
  assert.equal(report.fatal, false, JSON.stringify(report.issues));
  assert.equal(report.json.decision, "fail");
  assert.equal(report.json.stage, "decision");
  assert.equal(report.json.problems[0], "bound 3 exceeds budget 2");
});

test("rejects an audit decision with no problem", () => {
  const report = classifyReport(
    JSON.stringify({
      schema_version: "audit-v1",
      run_id: "run-x",
      stage: "decision",
      module: "m.wasm",
      export: "run",
      budget: 3,
      bound: 3,
      verification_ok: true,
      decision: "fail",
      problems: [],
      commands: {
        bound: { status: "ok", exit_code: 0 },
        instrument: { status: "ok", exit_code: 0 },
        verify: { status: "ok", exit_code: 0 },
      },
    }),
    "audit-summary.json",
  );
  assert.equal(report.kind, "audit");
  assert.equal(report.fatal, true);
});

test("rejects a malformed audit baseline identity", async () => {
  const text = (await readFixture("audit-summary.json", AUDIT_DIR)).toString("utf8");
  const json = JSON.parse(text);
  json.baseline.run_id = 7;
  json.baseline.module_sha256 = "not-a-sha";
  const report = classifyReport(JSON.stringify(json), "audit-summary.json");
  assert.equal(report.kind, "audit");
  assert.equal(report.fatal, true);
  assert.match(JSON.stringify(report.issues), /baseline run_id/);
  assert.match(JSON.stringify(report.issues), /baseline\.module_sha256/);
});

test("accepts null func and offset in verify violations", async () => {
  const text = JSON.stringify({
    schema_version: "report-v1",
    ok: false,
    verification_level: "original-bound",
    erased_sha256: "",
    violations: [{ code: "VF-401", func: null, offset: null, message: "certificate binding mismatch" }],
    stats: { functions_checked: 1, charge_points: 1, max_segment_cost: 3 },
  });
  const report = classifyReport(text, "verify.json");
  assert.equal(report.kind, "verify");
  assert.equal(report.fatal, false, JSON.stringify(report.issues));
});

test("keeps the bundle and analysis formats", async () => {
  const { reports } = await fixtureObjects();
  assert.equal(reports["manifest.json"].report.json.format, BUNDLE_FORMAT);
  assert.equal(reports["analysis.json"].report.json.format, ANALYSIS_FORMAT);
});

test("unknown JSON is preserved but fatal", () => {
  const r = classifyReport('{"hello":"world"}', "note.json");
  assert.equal(r.kind, "unknown");
  assert.equal(r.fatal, true);
  assert.equal(r.raw, '{"hello":"world"}');
});

test("invalid JSON is preserved verbatim", () => {
  const r = classifyReport("{not json", "broken.json");
  assert.equal(r.fatal, true);
  assert.equal(r.json, null);
  assert.equal(r.raw, "{not json");
});

test("unknown spec is diagnosed rather than reinterpreted", () => {
  const r = classifyReport('{"spec":"LFS-9","ok":true,"violations":[]}', "future.json");
  assert.equal(r.fatal, true);
  assert.match(r.issues[0].message, /LFS-9/);
});
