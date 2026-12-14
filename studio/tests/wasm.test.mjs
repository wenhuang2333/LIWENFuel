import { test } from "node:test";
import assert from "node:assert/strict";
import { decodeModule, WasmDecodeError, formatSignature, symbolName } from "../src/wasm.js";
import { readFixture } from "./helpers.mjs";

test("decodes the fixture module", async () => {
  const bytes = new Uint8Array(await readFixture("module.wasm"));
  const m = decodeModule(bytes);
  assert.equal(m.stats.bytes, 39);
  assert.equal(m.stats.definedFunctions, 1);
  assert.equal(m.stats.importedFunctions, 0);
  assert.equal(m.stats.exports, 1);
  assert.equal(m.exports[0].name, "run");
  const fn = m.definedFunctions[0];
  assert.equal(fn.body.instrs.length, 4);
  assert.equal(fn.exportNames[0], "run");
  assert.equal(symbolName(m, fn.index), "run");
  assert.equal(formatSignature(m.types[0]), "() -> (i32)");
  assert.equal(fn.body.instrs.at(-1).name, "end");
});

test("instruction offsets are absolute byte positions", async () => {
  const bytes = new Uint8Array(await readFixture("module.wasm"));
  const m = decodeModule(bytes);
  const fn = m.definedFunctions[0];
  const offsets = fn.body.instrs.map((i) => i.offset);
  assert.equal(new Set(offsets).size, offsets.length);
  for (let i = 1; i < offsets.length; i++) assert.ok(offsets[i] > offsets[i - 1]);
  assert.equal(bytes[offsets[0]], 0x41);
});

test("metered module decodes with the ABI exports", async () => {
  const bytes = new Uint8Array(await readFixture("metered.wasm"));
  const m = decodeModule(bytes);
  assert.ok(m.stats.definedFunctions > m.stats.importedFunctions);
  assert.ok(m.exports.some((e) => e.name === "run"));
  for (const f of m.definedFunctions) {
    assert.ok(f.body.instrs.length > 0);
    assert.equal(f.body.instrs.at(-1).name, "end");
  }
});

function uleb(n) {
  const out = [];
  do {
    let byte = n & 0x7f;
    n >>>= 7;
    if (n) byte |= 0x80;
    out.push(byte);
  } while (n);
  return out;
}

function moduleWithBody(body) {
  const header = [0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00];
  const section = (id, payload) => [id, ...uleb(payload.length), ...payload];
  const types = [0x01, 0x60, 0x00, 0x00];
  const funcs = [0x01, 0x00];
  const code = [0x01, ...uleb(body.length), ...body];
  return new Uint8Array([
    ...header,
    ...section(0x01, types),
    ...section(0x03, funcs),
    ...section(0x0a, code),
  ]);
}

test("rejects bad magic and short input", () => {
  assert.throws(() => decodeModule(new Uint8Array(3)), WasmDecodeError);
  assert.throws(() => decodeModule(new Uint8Array([1, 2, 3, 4, 5, 6, 7, 8])), /magic/);
});

test("rejects a negative single-byte block type", () => {
  // block 0x75: s33 = -11, not type index #117.
  const bytes = moduleWithBody([0x00, 0x02, 0x75, 0x0b, 0x0b]);
  const m = decodeModule(bytes);
  assert.match(m.definedFunctions[0].body.decodeError, /invalid block type/);
});

test("accepts a small type-index block type", () => {
  const bytes = moduleWithBody([0x00, 0x02, 0x00, 0x0b, 0x0b]);
  const m = decodeModule(bytes);
  assert.equal(m.definedFunctions[0].body.instrs[0].name, "block");
});

test("rejects an oversized 0xfc subopcode", () => {
  // 0xfc 0xfc00: the subopcode does not fit the 0xfc00 encoding window.
  const bytes = moduleWithBody([
    0x00, 0x41, 0x00, 0x41, 0x00, 0xfc, 0x80, 0xf8, 0x03, 0x0b,
  ]);
  const m = decodeModule(bytes);
  assert.match(m.definedFunctions[0].body.decodeError, /0xfc subopcode/);
});
