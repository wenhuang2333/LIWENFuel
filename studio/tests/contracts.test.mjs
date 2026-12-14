import { test } from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const FIXTURE_DIRS = ["../fixtures/add", "../fixtures/add-v2"];

const CONTRACTS = {
  "instrument-report.v1.schema.json": "instrument.json",
  "verify-report.v1.schema.json": "verify.json",
  "bound-report.v1.schema.json": "bound-0-run.json",
  "inspect-report.v1.schema.json": "inspect.json",
  "cost-table.v1.schema.json": "cost-table.json",
  "analysis.v1.schema.json": "analysis.json",
  "bundle.v1.schema.json": "manifest.json",
};

async function load(rel) {
  return JSON.parse(await readFile(new URL(rel, import.meta.url), "utf8"));
}

for (const dir of FIXTURE_DIRS) {
  test(`every contract parses and matches ${dir}`, async () => {
    for (const [schemaName, fixtureName] of Object.entries(CONTRACTS)) {
      const schema = await load(`../contracts/${schemaName}`);
      assert.equal(schema.$schema, "https://json-schema.org/draft/2020-12/schema", schemaName);
      const fixture = await load(`${dir}/${fixtureName}`);
      const branches = schema.oneOf ?? [schema];
      const branch = branches.find((b) => (b.required ?? []).every((k) => k in fixture));
      assert.ok(branch, `${fixtureName} matches no ${schemaName} branch`);
      for (const key of branch.required) assert.ok(key in fixture, `${fixtureName} misses ${key}`);
    }
  });
}

test("bound contract covers the conditional shape", async () => {
  const schema = await load("../contracts/bound-report.v1.schema.json");
  const fixture = await load("../fixtures/conditional/bound-run.json");
  const branch = schema.oneOf.find((b) => b.properties?.bound_type?.const === "conditional");
  assert.ok(branch, "conditional branch is missing");
  for (const key of branch.required) assert.ok(key in fixture, `conditional fixture misses ${key}`);
});

test("schemas stay offline-resolvable", async () => {
  for (const schemaName of Object.keys(CONTRACTS)) {
    const schema = await load(`../contracts/${schemaName}`);
    const text = JSON.stringify(schema);
    assert.ok(!/https?:\/\/(?!json-schema\.org|liwenfuel\.local)/.test(text), schemaName);
    assert.ok(!text.includes("analysis.v1.schema.json#"), `${schemaName} must not cross-reference another file`);
  }
});
