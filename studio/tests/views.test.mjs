import { test } from "node:test";
import assert from "node:assert/strict";
import { ROUTES, renderView } from "../src/views/index.js";
import { classifyReport } from "../src/reports.js";
import { bindingFor } from "../src/views/shared.js";
import { AUDIT_DIR, CONDITIONAL_DIR, FIXTURE_V2_DIR, fixtureState, readFixture } from "./helpers.mjs";
import { readFileSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

test("every route renders with the fixture bundle", async () => {
  const state = await fixtureState();
  for (const route of ROUTES) {
    state.view = route.key;
    const html = renderView(state);
    assert.equal(typeof html, "string", route.key);
    assert.ok(html.length > 1000, `${route.key} produced ${html.length} chars`);
    assert.ok(!/undefined/.test(html.replace(/data-[a-z-]+="[^"]*"/g, "")), `${route.key} leaked undefined`);
  }
});

test("every route renders with the 0.2.0 fixture bundle", async () => {
  const state = await fixtureState(FIXTURE_V2_DIR);
  for (const route of ROUTES) {
    state.view = route.key;
    const html = renderView(state);
    assert.equal(typeof html, "string", route.key);
    assert.ok(html.length > 1000, `${route.key} produced ${html.length} chars`);
    assert.ok(!/undefined/.test(html.replace(/data-[a-z-]+="[^"]*"/g, "")), `${route.key} leaked undefined`);
  }
});

test("conditional bound is shown as a report value, not inferred", async () => {
  const base = await fixtureState();
  const text = (await readFixture("bound-run.json", CONDITIONAL_DIR)).toString("utf8");
  const artifact = {
    id: "conditional",
    type: "report",
    name: "bound-run.json",
    source: "fixture",
    rawText: text,
    report: classifyReport(text, "bound-run.json"),
    bundle: null,
  };
  const state = { ...base, artifacts: [artifact], activeId: "conditional", view: "bound", selectedExport: null };
  const html = renderView(state);
  assert.match(html, /Conditional/);
  assert.match(html, /14 \+ ceil_div\(n0, 8\)/);
  assert.match(html, /n0 in \[0, 1024\]/);
  assert.match(html, /precondition not enforced/);

  state.view = "cost";
  const costHtml = renderView(state);
  assert.match(costHtml, /14 \+ ceil_div\(n0, 8\)/);
  assert.ok(!costHtml.includes("No cost data"), "conditional report should not be hidden by the empty state");
});

test("instruction search narrows rows", async () => {
  const state = await fixtureState();
  state.view = "instructions";
  state.instructionQuery = "i32.add";
  const html = renderView(state);
  assert.ok(html.includes("i32.add"));
  assert.match(html, /Cost table weight/);
  assert.ok(/1 \/ 4/.test(html));
});

test("compare view defaults to original vs metered", async () => {
  const state = await fixtureState();
  state.view = "compare";
  const html = renderView(state);
  assert.ok(html.includes("Structural deltas"));
  assert.ok(html.includes("module.wasm"));
  assert.ok(html.includes("metered.wasm"));
});

test("instrument comparison states that export and parameter domain are absent", async () => {
  const state = await fixtureState();
  const instrument = state.artifacts.find((a) => a.name === "instrument.json");
  const other = {
    ...instrument,
    id: "instrument-2",
    name: "instrument-2.json",
    report: { ...instrument.report, json: { ...instrument.report.json, policy: "lazy" } },
  };
  state.artifacts.push(other);
  state.view = "compare";
  state.compareLeft = instrument.id;
  state.compareRight = other.id;
  const html = renderView(state);
  assert.match(html, /Export and parameter domain not carried/);
  assert.match(html, /Not comparable/);
});

test("report-only workspace degrades without pretending to decode", async () => {
  const base = await fixtureState();
  const instrument = base.artifacts.find((a) => a.name === "instrument.json");
  const state = {
    ...base,
    artifacts: [instrument],
    activeId: instrument.id,
    view: "overview",
    lang: "zh",
  };
  const html = renderView(state);
  assert.ok(html.includes("已载入报告"));
  assert.ok(!html.includes("Decoded counts"));
});

test("a fatal report does not feed the verification view", async () => {
  const state = await fixtureState();
  const verify = state.artifacts.find((a) => a.name === "verify.json");
  const bad = classifyReport('{"spec":"LFS-1","ok":true}', "verify-future.json");
  state.artifacts.push({ ...verify, id: "broken", name: "verify-future.json", report: bad });
  state.view = "verify";
  state.lang = "zh";
  const html = renderView(state);
  assert.ok(html.includes("V1–V4") || html.includes("没有验证报告"));
});

test("conditional bound comparison checks the parameter domain", async () => {
  const base = await fixtureState();
  const text = (await readFixture("bound-run.json", CONDITIONAL_DIR)).toString("utf8");
  const make = (id, maximum) => {
    const json = JSON.parse(text);
    json.parameters[0].maximum = maximum;
    return {
      id,
      type: "report",
      name: `${id}.json`,
      source: "fixture",
      rawText: JSON.stringify(json),
      report: classifyReport(JSON.stringify(json), `${id}.json`),
      bundle: null,
    };
  };
  const left = make("left", 1024);
  const right = make("right", 2048);
  const state = {
    ...base,
    artifacts: [left, right],
    activeId: left.id,
    view: "compare",
    compareLeft: left.id,
    compareRight: right.id,
  };
  const html = renderView(state);
  assert.match(html, /Different parameter domains/);
  assert.match(html, /n0 in \[0, 1024\]/);
  assert.match(html, /n0 in \[0, 2048\]/);
});

test("overview shows the CI audit decision", async () => {
  const state = await fixtureState(FIXTURE_V2_DIR);
  const text = (await readFixture("audit-summary.json", AUDIT_DIR)).toString("utf8");
  state.artifacts.push({
    id: "audit-summary.json",
    type: "report",
    name: "audit-summary.json",
    source: "fixture",
    rawText: text,
    report: classifyReport(text, "audit-summary.json"),
    bundle: null,
  });
  state.view = "overview";
  const html = renderView(state);
  assert.match(html, /CI audit summary/);
  assert.match(html, /bound 3 exceeds budget 2/);
  assert.match(html, /run-y5516hku/);
  assert.match(html, /CI audit fail/);
  assert.match(html, /29c4f2e4f979920a/);
  assert.match(html, /35564/);
  assert.match(html, /Baseline/);
  assert.match(html, /comparable/);
});

test("an audit summary renders without a wasm module", async () => {
  const base = await fixtureState(FIXTURE_V2_DIR);
  const text = (await readFixture("audit-summary.json", AUDIT_DIR)).toString("utf8");
  const audit = {
    id: "audit-summary.json",
    type: "report",
    name: "audit-summary.json",
    source: "fixture",
    rawText: text,
    report: classifyReport(text, "audit-summary.json"),
    bundle: null,
  };
  const state = { ...base, artifacts: [audit], activeId: audit.id, view: "overview" };
  const html = renderView(state);
  assert.match(html, /Reports loaded/);
  assert.match(html, /CI audit summary/);
  assert.match(html, /bound 3 exceeds budget 2/);
});

test("unrelated module does not inherit the active workspace's reports", async () => {
  const state = await fixtureState(FIXTURE_V2_DIR);
  const original = state.artifacts[0];
  const other = { ...original, id: "other", sha256: "c".repeat(64), bundle: null };
  state.artifacts.push(other);
  state.activeId = other.id;
  const binding = bindingFor(state);
  assert.equal(binding.instrument, null);
  assert.equal(binding.analysis, null);
  assert.equal(binding.verify, null);
  assert.deepEqual(binding.bounds, []);
});

test("a digest in the audit summary attaches the exact standalone verification report", async () => {
  const state = await fixtureState(FIXTURE_V2_DIR);
  const verify = state.artifacts.find((a) => a.name === "verify.json");
  const json = JSON.parse((await readFixture("audit-summary.json", AUDIT_DIR)).toString("utf8"));
  const audit = { id: "audit", type: "report", report: classifyReport(JSON.stringify({
    ...json, report_sha256: { verify: verify.sha256 },
  })) };
  const original = { ...state.artifacts[0], bundle: null };
  const linked = { ...verify, bundle: null };
  const unrelated = { ...linked, id: "other-verify", sha256: "d".repeat(64) };
  state.artifacts = [original, unrelated, linked, audit];
  assert.equal(bindingFor(state).verify, linked);
  state.artifacts = [original, unrelated, audit];
  assert.equal(bindingFor(state).verify, null);
});

test("structured metering and worst-path evidence render without inferring a segment length", async () => {
  const state = await fixtureState(FIXTURE_V2_DIR);
  const old = state.artifacts.find((a) => a.name === "analysis.json");
  const json = JSON.parse(old.rawText);
  const fn = json.functions[0];
  fn.segment_source = "cli-inspect-analysis";
  fn.dynamic_sites = [];
  fn.worst_path = { result: "Bounded", bound: 3, import_call_cost: 0 };
  Object.assign(fn.segments[0], { length: 4, is_entry: true, is_loop_head: false, check_after_charge: true });
  old.report = classifyReport(JSON.stringify(json));
  assert.equal(old.report.fatal, false);
  state.view = "metering";
  const metering = renderView(state);
  assert.match(metering, /Check after charge/);
  assert.match(metering, /data-instr-index="0"/);
  state.view = "control";
  assert.match(renderView(state), /Host work excluded/);
});

test("bound view shows loop evidence and the checked invocation separately", async () => {
  const state = await fixtureState();
  const claim = JSON.parse((await readFixture("bound-run.json", CONDITIONAL_DIR)).toString("utf8"));
  const rule = "a".repeat(64);
  claim.analysis_rule = "symbolic-v2";
  claim.rule_sha256 = rule;
  claim.loop_proofs = [{
    rule: "i32-u32-countdown-v1", func: 0, offset: 36, counter_param: 0, step: -1,
    max_iterations: "n0", max_over_domain: 8, zero_check_cost: 4, iteration_cost: 12,
  }];
  const admission = {
    schema_version: "bound-admission-v1", decision: "pass", export: claim.export, arguments: [3],
    module_sha256: claim.module_sha256, metered_sha256: "b".repeat(64), rule_sha256: rule,
    analysis_rule: claim.analysis_rule, expression_hash: claim.expression_hash, constraint_hash: claim.constraint_hash,
    bound: 41, recomputed_bound: 41, budget: 41, verification_level: "original-bound", guest_executed: false,
  };
  const make = (id, document) => ({
    id, name: id, type: "report", report: classifyReport(JSON.stringify(document)),
  });
  state.artifacts = [make("bound.json", claim), make("admit.json", admission)];
  assert.ok(state.artifacts.every((artifact) => !artifact.report.fatal));
  state.activeId = "admit.json";
  state.view = "bound";
  const html = renderView(state);
  assert.match(html, /Counter n0 decreases by 1/);
  assert.match(html, /Invocation admission/);
  assert.match(html, /Recomputed bound/);
  assert.match(html, /\[3\]/);
  assert.ok(classifyReport(JSON.stringify({ ...admission, budget: 40 })).fatal);
});

test("empty overview links directly to the live verifier in both languages", async () => {
  const base = await fixtureState();
  for (const [lang, label] of [["en", "Open Live Verifier"], ["zh", "打开实时验真"]]) {
    const html = renderView({ ...base, artifacts: [], activeId: null, view: "overview", lang });
    assert.ok(html.includes('data-action="go-live"'), `${lang} overview missing go-live CTA`);
    assert.ok(html.includes(label), `${lang} overview missing localized label ${label}`);
    assert.ok(html.includes('data-action="live-sample"'), `${lang} overview missing quick live samples`);
  }
});

test("core views render expert visualizations and interactive filters", async () => {
  const state = await fixtureState();
  state.view = "overview";
  const ov = renderView(state);
  assert.match(ov, /lf-gates-svg/);
  assert.match(ov, /lf-stack-bar/);

  state.view = "instructions";
  state.instrClassFilter = "charge";
  const ins = renderView(state);
  assert.match(ins, /data-action="instr-class-filter"/);

  state.view = "verify";
  const ver = renderView(state);
  assert.match(ver, /lf-gates-svg/);
});

test("instruction inline inspector, compare controls and card-pad-0 CSS rules are wired", async () => {
  const state = await fixtureState();
  state.view = "instructions";
  state.selectedInstrIndex = 0;
  const ins = renderView(state);
  assert.match(ins, /lf-instr-inspector/);
  assert.match(ins, /data-action="select-instr"/);
  assert.match(ins, /data-action="clear-instr"/);
  assert.ok(!ins.includes("charges use the reported metering plan"), "verbose weight note should not clutter instructions card");

  state.view = "compare";
  state.compareDiffOnly = true;
  const cmp = renderView(state);
  assert.match(cmp, /data-action="compare-swap"/);
  assert.match(cmp, /data-action="compare-diff-only"/);

  const css = readFileSync(new URL("../styles.css", import.meta.url), "utf8");
  assert.match(css, /\.card-pad-0\s*>\s*\.card-head/);
  assert.match(css, /\.card-pad-0\s*>\s*\.table-wrap/);
  assert.match(css, /\.view-inner\.is-entering/);

  execFileSync(process.execPath, ["--check", fileURLToPath(new URL("../src/app.js", import.meta.url))]);
});
