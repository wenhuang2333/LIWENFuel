import { test } from "node:test";
import assert from "node:assert/strict";
import {
  attachSegments,
  compareInstruments,
  compareModules,
  compareVerify,
  identityFor,
  segmentsForFunction,
  segmentIndex,
} from "../src/analysis.js";
import { fixtureObjects, fixtureState } from "./helpers.mjs";

test("segments map onto instruction indices", async () => {
  const { reports, wasm } = await fixtureObjects();
  const analysis = reports["analysis.json"].report;
  const entry = segmentsForFunction(analysis, 0);
  assert.ok(entry);
  assert.equal(entry.segments.length, 1);
  assert.equal(entry.segments[0].startIndex, 0);
  assert.equal(entry.segments[0].cost, 3);
  assert.equal(entry.segments[0].offset, 34);
  assert.equal(entry.segments[0].length, 4);
  const byInstr = segmentIndex(entry.segments, entry.instrCount);
  assert.equal(byInstr[0].cost, 3);
  assert.equal(byInstr[3].cost, 3);

  const map = attachSegments(wasm["module.wasm"].module, analysis);
  assert.ok(map.get(0));
});

test("instrument identity matches the original module", async () => {
  const { reports, wasm } = await fixtureObjects();
  const instrument = reports["instrument.json"].report;
  const id = identityFor(
    { sha256: wasm["module.wasm"].sha256 },
    instrument,
  );
  assert.equal(id.status, "match");
});

test("verify identity is unbound because erased_sha256 is post-erasure", async () => {
  const { reports, wasm } = await fixtureObjects();
  const id = identityFor(
    { sha256: wasm["module.wasm"].sha256 },
    reports["verify.json"].report,
  );
  assert.equal(id.status, "unknown");
});

test("module diff reports the metering instrumentation", async () => {
  const { wasm } = await fixtureObjects();
  const diff = compareModules(wasm["module.wasm"].module, wasm["metered.wasm"].module);
  const fnDelta = diff.stats.find((s) => s.label === "defined functions");
  assert.ok(fnDelta);
  assert.ok(fnDelta.delta > 0);
  assert.ok(diff.stats.find((s) => s.label === "bytes").delta > 0);
});

test("strict comparison requires identical report identity", async () => {
  const { reports } = await fixtureObjects();
  const a = reports["instrument.json"].report;
  const same = compareInstruments(a, a);
  assert.equal(same.comparable, true);
  const changed = JSON.parse(a.raw);
  changed.policy = "other-policy";
  const b = classifyCopy(a, changed);
  const diff = compareInstruments(a, b);
  assert.equal(diff.comparable, false);
});

function classifyCopy(original, json) {
  return { ...original, json, raw: JSON.stringify(json) };
}

test("verify diff does not claim comparability", async () => {
  const { reports } = await fixtureObjects();
  const diff = compareVerify(reports["verify.json"].report, reports["verify.json"].report);
  assert.equal(diff.comparable, false);
  assert.ok(diff.detail.length > 0);
});

test("fixture state links roles and bundles", async () => {
  const state = await fixtureState();
  const original = state.artifacts.find((a) => a.role === "original");
  const metered = state.artifacts.find((a) => a.role === "metered");
  assert.equal(original.name, "module.wasm");
  assert.equal(metered.name, "metered.wasm");
  assert.ok(state.artifacts.every((a) => a.type === "wasm" || a.report));
});
