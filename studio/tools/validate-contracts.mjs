#!/usr/bin/env node
// Zero-dependency validation of the bundled fixture against contracts/.
//
// Supports the JSON Schema subset used by this directory: type, required,
// properties, additionalProperties, const, enum, pattern, minimum, items,
// oneOf, and local $ref. It is a check for these contracts, not a general
// JSON Schema implementation.
//
// Usage: node tools/validate-contracts.mjs [--contracts contracts] [--fixtures fixtures/add]

import { readFile, readdir } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { parseJson } from "../src/json.js";

const scriptDir = dirname(fileURLToPath(import.meta.url));

function arg(name, fallback) {
  const i = process.argv.indexOf(name);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : fallback;
}

// Defaults are anchored at this script so `node tools/validate-contracts.mjs`
// works from any working directory; explicit arguments still resolve from cwd.
const contractsDir = resolve(arg("--contracts", resolve(scriptDir, "../contracts")));
const fixturesDir = resolve(arg("--fixtures", resolve(scriptDir, "../fixtures/add")));

const PAIRS = [
  ["instrument-report.v1.schema.json", "instrument.json"],
  ["verify-report.v1.schema.json", "verify.json"],
  ["bound-report.v1.schema.json", "bound-0-run.json"],
  ["inspect-report.v1.schema.json", "inspect.json"],
  ["cost-table.v1.schema.json", "cost-table.json"],
  ["analysis.v1.schema.json", "analysis.json"],
  ["bundle.v1.schema.json", "manifest.json"],
];

function isObject(v) {
  return v !== null && typeof v === "object" && !Array.isArray(v);
}

function typeOk(type, value) {
  if (Array.isArray(type)) return type.some((t) => typeOk(t, value));
  switch (type) {
    case "object": return isObject(value);
    case "array": return Array.isArray(value);
    case "string": return typeof value === "string";
    case "boolean": return typeof value === "boolean";
    case "number": return typeof value === "number" || typeof value === "bigint";
    case "integer": return typeof value === "bigint" || (typeof value === "number" && Number.isInteger(value));
    case "null": return value === null;
    default: return true;
  }
}

function pointer(root, ref) {
  const parts = ref.slice(2).split("/").map((p) => p.replace(/~1/g, "/").replace(/~0/g, "~"));
  let node = root;
  for (const p of parts) node = node?.[p];
  return node;
}

function validate(schema, value, path, root) {
  const errors = [];
  if (schema === true || schema === undefined) return errors;
  if (schema === false) return [`${path || "$"}: not allowed`];
  if (schema.$ref) {
    const target = schema.$ref.startsWith("#") ? pointer(root, schema.$ref) : null;
    if (!target) return [`${path || "$"}: unsupported $ref ${schema.$ref}`];
    return validate(target, value, path, root);
  }

  if (schema.type && !typeOk(schema.type, value)) {
    errors.push(`${path || "$"}: expected ${schema.type}, got ${Array.isArray(value) ? "array" : value === null ? "null" : typeof value}`);
    return errors;
  }
  if ("const" in schema && value !== schema.const) errors.push(`${path || "$"}: expected const ${JSON.stringify(schema.const)}`);
  if (Array.isArray(schema.enum) && !schema.enum.includes(value)) {
    errors.push(`${path || "$"}: ${JSON.stringify(value)} not in enum`);
  }
  if (schema.pattern && typeof value === "string" && !new RegExp(schema.pattern).test(value)) {
    errors.push(`${path || "$"}: ${JSON.stringify(value)} does not match ${schema.pattern}`);
  }
  if (typeof schema.minimum === "number" && typeof value === "number" && value < schema.minimum) {
    errors.push(`${path || "$"}: ${value} < ${schema.minimum}`);
  }

  if (isObject(value)) {
    for (const key of schema.required ?? []) {
      if (!(key in value)) errors.push(`${path || "$"}: missing required ${key}`);
    }
    for (const [key, sub] of Object.entries(value)) {
      const childPath = path ? `${path}.${key}` : key;
      const propertySchema = schema.properties?.[key];
      if (propertySchema) errors.push(...validate(propertySchema, sub, childPath, root));
      else if (schema.additionalProperties === false) errors.push(`${childPath}: additional property not allowed`);
    }
  }

  if (Array.isArray(value) && schema.items) {
    value.forEach((item, i) => errors.push(...validate(schema.items, item, `${path}[${i}]`, root)));
  }

  if (Array.isArray(schema.oneOf)) {
    const branches = schema.oneOf.map((branch) => validate(branch, value, path, root));
    const passing = branches.filter((e) => e.length === 0).length;
    if (passing !== 1) errors.push(`${path || "$"}: matched ${passing} of ${schema.oneOf.length} oneOf branches`);
  }

  return errors;
}

let failures = 0;
for (const [schemaName, fixtureName] of PAIRS) {
  const schema = parseJson(await readFile(resolve(contractsDir, schemaName), "utf8"));
  const fixture = parseJson(await readFile(resolve(fixturesDir, fixtureName), "utf8"));
  const errors = validate(schema, fixture, "", schema);
  if (errors.length === 0) console.log(`OK   ${schemaName} ← ${fixtureName}`);
  else {
    failures++;
    console.log(`FAIL ${schemaName} ← ${fixtureName}`);
    for (const e of errors.slice(0, 8)) console.log(`  ${e}`);
  }
}

const contractsV2Dir = resolve(scriptDir, "../../contracts/v2");
try {
  const v2Files = (await readdir(contractsV2Dir)).filter((n) => n.endsWith(".schema.json")).sort();
  if (v2Files.length === 0) {
    failures++;
    console.log("FAIL contracts/v2 contains no *.schema.json files");
  }
  for (const name of v2Files) {
    const schema = parseJson(await readFile(resolve(contractsV2Dir, name), "utf8"));
    const errs = [];
    if (schema.$schema !== "https://json-schema.org/draft/2020-12/schema") errs.push("expected draft 2020-12 $schema");
    if (!schema.$id) errs.push("missing $id");
    if (schema.type !== "object") errs.push("type must be object");
    if (!Array.isArray(schema.required) || schema.required.length === 0) errs.push("missing required list");
    if (!isObject(schema.properties)) errs.push("missing properties object");
    else {
      for (const req of schema.required ?? []) {
        if (!(req in schema.properties)) errs.push(`required property missing from properties: ${req}`);
      }
    }
    if (errs.length === 0) console.log(`OK   contracts/v2/${name} (static)`);
    else {
      failures++;
      console.log(`FAIL contracts/v2/${name}: ${errs.join("; ")}`);
    }
  }
} catch (err) {
  failures++;
  console.log(`FAIL contracts/v2 static check (${err.message})`);
}
process.exit(failures === 0 ? 0 : 1);
