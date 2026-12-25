// Regression tests for Phase 2 Studio audit fixes (SA-08, SA-09, SA-12, SA-13, SA-14, SA-15, SA-19).
import { test } from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { evalFuelPoly } from "../src/views/viz.js";
import { classifyReport } from "../src/reports.js";
import { WebCoreClient } from "../src/web-core-client.js";
import { generateShowcaseFiles } from "../src/showcase.js";

test("evalFuelPoly evaluates arithmetic, ceil_div, and multi-params without new Function", () => {
  assert.equal(evalFuelPoly("42", 0), 42);
  assert.equal(evalFuelPoly("(14 + ceil_div(n0, 8))", 1024), 142);
  assert.equal(evalFuelPoly("14 + 11 * ceil_div(p0, 2)", 5), 47);
  assert.equal(evalFuelPoly("2 * p0 + 3 * p1", { p0: 4, p1: 5 }), 23);
  assert.equal(evalFuelPoly("10 / 0", 1), null);
  assert.equal(evalFuelPoly("unknown_fn(1)", 1), null);
  assert.equal(evalFuelPoly("(0,__cd)(1,1)", 1), null);
  assert.equal(evalFuelPoly("constructor", 1), null);
  assert.equal(evalFuelPoly("(".repeat(100) + "1" + ")".repeat(100), 1), null);
  assert.equal(evalFuelPoly("1+".repeat(3000) + "1", 1), null);
});

test("evalFuelPoly source never invokes eval or new Function", async () => {
  const src = await readFile(new URL("../src/views/viz.js", import.meta.url), "utf8");
  const codeOnly = src.replace(/\/\/.*$/gm, "").replace(/\/\*[\s\S]*?\*\//g, "");
  assert.equal(/\bnew\s+Function\b/.test(codeOnly), false);
  assert.equal(/\beval\s*\(/.test(codeOnly), false);
});

test("index.html sets strict CSP without unsafe-eval and fixes cmdk dialog label", async () => {
  const html = await readFile(new URL("../index.html", import.meta.url), "utf8");
  assert.match(html, /http-equiv="Content-Security-Policy"/);
  assert.doesNotMatch(html, /'unsafe-eval'/);
  assert.doesNotMatch(html, /aria-labelledby="cmdk-input"/);
  assert.match(html, /role="dialog" aria-modal="true"/);
});

test("verifier-worker guards OPS lookup with Object.hasOwn", async () => {
  const src = await readFile(new URL("../src/worker/verifier-worker.js", import.meta.url), "utf8");
  assert.match(src, /Object\.hasOwn\(OPS,\s*op\)/);
  assert.match(src, /app_error:\s*true/);
});

test("WebCoreClient rejects prototype ops, preserves BigInt in parse(), and keeps worker on app errors", async () => {
  const client = new WebCoreClient({ worker: false });
  await assert.rejects(() => client.call("toString", []), /unknown web core op/);
  const parsed = client.parse({ text: '{"fuel_upper":9223372036854775807}', elapsedMs: 1.5 });
  assert.equal(parsed.fuel_upper, 9223372036854775807n);

  let terminated = false;
  client.mode = "worker";
  client.forceDirect = false;
  client.worker = {
    terminate() { terminated = true; },
    postMessage() {},
  };
  client.requestWorker = async () => {
    const err = new Error("bad wasm input");
    err.isWorkerAppError = true;
    throw err;
  };
  await assert.rejects(() => client.call("govern", ["AA==", "{}"]), /bad wasm input/);
  assert.equal(terminated, false);
  assert.equal(client.mode, "worker");
});

test("classifyReport recognizes LFS-2 reports and keeps unknown specs fatal", () => {
  const cert = classifyReport(JSON.stringify({
    schema_version: "cert-v2",
    spec: "LFS-2",
    abi_version: 2,
    ruleset_v2_sha256: "a".repeat(64),
  }), "cert.json");
  assert.equal(cert.kind, "certV2");
  assert.equal(cert.fatal, false);

  const witness = classifyReport(JSON.stringify({
    schema_version: "opt-witness-v1",
    functions: [],
  }), "witness.json");
  assert.equal(witness.kind, "optWitness");
  assert.equal(witness.fatal, false);

  const bound = classifyReport(JSON.stringify({
    schema_version: "bound-v2",
    status: "bounded",
    export: "run",
    host_work: "excluded",
  }), "bound.json");
  assert.equal(bound.kind, "boundV2");
  assert.equal(bound.fatal, false);

  const boundMissingHostWork = classifyReport(JSON.stringify({
    schema_version: "bound-v2",
    status: "bounded",
    export: "run",
  }), "bound-missing-hw.json");
  assert.equal(boundMissingHostWork.kind, "boundV2");
  assert.equal(boundMissingHostWork.fatal, true);

  const unknown = classifyReport(JSON.stringify({
    spec: "LFS-9",
    ok: true,
  }), "future.json");
  assert.equal(unknown.kind, "unknown");
  assert.equal(unknown.fatal, true);
});

test("showcase generator emits valid verify --v2 / bound --v2 commands and avoids mem_rewrites->grow", async () => {
  const client = new WebCoreClient({ worker: false });
  const samples = await client.getDemoSamples();
  const sample = samples[0];
  const policy = JSON.parse(sample.policy_json);
  const govern = await client.govern(sample.wasm_base64, sample.policy_json);
  const verify = await client.verifyV2(govern.governed_base64, sample.wasm_base64, sample.policy_json, govern.opt_witness);
  const costTableText = await readFile(new URL("../fixtures/add/cost-table.json", import.meta.url), "utf8");
  const bundle = await generateShowcaseFiles({ sample, policy, govern, verify, boundsByExport: [], costTableText });
  const manifest = JSON.parse(new TextDecoder().decode(bundle.manifestBytes));
  const verifyCmd = manifest.commands.find((c) => c.label === "verify --v2");
  assert.ok(verifyCmd, "expected verify --v2 command label");
  assert.deepEqual(verifyCmd.argv.slice(0, 3), ["liwenfuel", "verify", "--v2"]);
  const instEntry = bundle.entries.find((e) => e.file === "instrument.json");
  const inst = JSON.parse(new TextDecoder().decode(instEntry.bytes));
  assert.equal(inst.plan.dynamic_sites.grow, 0);
  const verEntry = bundle.entries.find((e) => e.file === "verify.json");
  const ver = JSON.parse(new TextDecoder().decode(verEntry.bytes));
  assert.notEqual(ver.verification_level, "full");
});
