// Build an in-memory Studio workspace from the bundled fixture.

import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";
import { classifyReport } from "../src/reports.js";
import { decodeModule } from "../src/wasm.js";

export const FIXTURE_DIR = new URL("../fixtures/add/", import.meta.url);
export const FIXTURE_V2_DIR = new URL("../fixtures/add-v2/", import.meta.url);
export const CONDITIONAL_DIR = new URL("../fixtures/conditional/", import.meta.url);
export const AUDIT_DIR = new URL("../fixtures/audit/", import.meta.url);

function sha256(bytes) {
  return createHash("sha256").update(bytes).digest("hex");
}

export async function readFixture(name, dir = FIXTURE_DIR) {
  return readFile(new URL(name, dir));
}

export async function fixtureObjects(dir = FIXTURE_DIR) {
  const wasm = {};
  const reports = {};
  for (const name of ["module.wasm", "metered.wasm"]) {
    const bytes = new Uint8Array(await readFixture(name, dir));
    wasm[name] = { bytes, sha256: sha256(bytes), module: decodeModule(bytes) };
  }
  for (const name of [
    "instrument.json",
    "verify.json",
    "inspect.json",
    "cost-table.json",
    "analysis.json",
    "bound-0-run.json",
    "manifest.json",
  ]) {
    const text = (await readFixture(name, dir)).toString("utf8");
    reports[name] = { rawText: text, sha256: sha256(text), report: classifyReport(text, name) };
  }
  return { wasm, reports };
}

export async function fixtureState(dir = FIXTURE_DIR) {
  const { wasm, reports } = await fixtureObjects(dir);
  const manifest = reports["manifest.json"].report.json;
  const artifacts = [];
  const kinds = Object.fromEntries(manifest.files.map((f) => [f.file, f.kind]));

  for (const [name, w] of Object.entries(wasm)) {
    const kind = kinds[name];
    artifacts.push({
      id: name,
      type: "wasm",
      name,
      source: "fixture",
      bytes: w.bytes,
      sha256: w.sha256,
      module: w.module,
      role: kind === "wasm" ? "original" : kind === "wasm-metered" ? "metered" : null,
      bundle: "manifest.json",
    });
  }
  for (const [name, r] of Object.entries(reports)) {
    artifacts.push({
      id: name,
      type: "report",
      name,
      source: "fixture",
      rawText: r.rawText,
      sha256: r.sha256,
      report: r.report,
      bundle: name === "manifest.json" ? null : "manifest.json",
    });
  }
  return {
    artifacts,
    activeId: "module.wasm",
    view: "overview",
    selectedFunction: 0,
    selectedExport: null,
    instructionQuery: "",
    costQuery: "",
    compareLeft: null,
    compareRight: null,
    status: null,
    statusError: false,
    lang: "en",
  };
}
