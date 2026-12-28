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

test("serve.mjs enforces GET/HEAD, 400 on bad URI, real port logging, and blocks symlink escape", async () => {
  const { spawn } = await import("node:child_process");
  const { mkdtemp, rm, symlink, writeFile } = await import("node:fs/promises");
  const { tmpdir } = await import("node:os");
  const { join } = await import("node:path");
  const { fileURLToPath } = await import("node:url");

  const base = await mkdtemp(join(tmpdir(), "lf-serve-test-"));
  const root = join(base, "root");
  const outside = join(base, "secret.txt");
  const { mkdir } = await import("node:fs/promises");
  await mkdir(root);
  await writeFile(join(root, "index.html"), "<h1>ok</h1>", "utf8");
  await writeFile(outside, "top-secret", "utf8");
  let hasSymlink = false;
  try {
    await symlink(outside, join(root, "leak.txt"));
    hasSymlink = true;
  } catch {
    // Unprivileged Windows environments may disallow symlinks.
  }

  const servePath = fileURLToPath(new URL("../tools/serve.mjs", import.meta.url));
  const proc = spawn(process.execPath, [servePath, "--port", "0", "--root", root], {
    stdio: ["ignore", "pipe", "pipe"],
  });
  try {
    const port = await new Promise((resolve, reject) => {
      let buf = "";
      const timer = setTimeout(() => reject(new Error("serve.mjs startup timeout")), 5000);
      proc.stdout.on("data", (chunk) => {
        buf += chunk.toString("utf8");
        const m = /http:\/\/127\.0\.0\.1:(\d+)\//.exec(buf);
        if (m) {
          clearTimeout(timer);
          resolve(Number(m[1]));
        }
      });
      proc.on("exit", (code) => {
        clearTimeout(timer);
        reject(new Error(`serve.mjs exited early (${code})`));
      });
    });
    assert.ok(port > 0, `expected non-zero ephemeral port, got ${port}`);

    const ok = await fetch(`http://127.0.0.1:${port}/`);
    assert.equal(ok.status, 200);
    assert.equal(await ok.text(), "<h1>ok</h1>");

    const head = await fetch(`http://127.0.0.1:${port}/`, { method: "HEAD" });
    assert.equal(head.status, 200);
    assert.equal(await head.text(), "");

    const post = await fetch(`http://127.0.0.1:${port}/`, { method: "POST" });
    assert.equal(post.status, 405);
    assert.equal(post.headers.get("allow"), "GET, HEAD");

    const bad = await fetch(`http://127.0.0.1:${port}/%E0%A4%A`);
    assert.equal(bad.status, 400);

    if (hasSymlink) {
      const leak = await fetch(`http://127.0.0.1:${port}/leak.txt`);
      assert.equal(leak.status, 403);
    }
  } finally {
    proc.kill();
    await new Promise((resolve) => proc.once("exit", resolve));
    await rm(base, { recursive: true, force: true });
  }
});

test("studio accessibility and fail-closed tooling contracts hold", async () => {
  const html = await readFile(new URL("../index.html", import.meta.url), "utf8");
  assert.match(html, /class="skip-link" href="#view"/);
  assert.doesNotMatch(html, /<main[^>]*aria-live=/);
  assert.match(html, /id="status-text"[^>]*aria-live="polite"/);
  assert.match(html, /id="cmdk-input"[^>]*aria-label=/);

  const liveView = await readFile(new URL("../src/views/live_verifier.js", import.meta.url), "utf8");
  const dropMatch = /<div[^>]*data-live-drop[^>]*>([\s\S]*?)<\/div>/.exec(liveView);
  assert.ok(dropMatch, "expected data-live-drop container");
  assert.doesNotMatch(dropMatch[1], /<button\b/);

  const validator = await readFile(new URL("../tools/validate-contracts.mjs", import.meta.url), "utf8");
  assert.doesNotMatch(validator, /SKIP contracts\/v2/);

  const collector = await readFile(new URL("../tools/collect.mjs", import.meta.url), "utf8");
  assert.match(collector, /sanitizeArg/);
  assert.match(collector, /timeout:\s*30_000/);
  assert.doesNotMatch(collector, /argv:\s*\[cliPath,\s*\.\.\.args\]/);
});
