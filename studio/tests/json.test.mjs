import { test } from "node:test";
import assert from "node:assert/strict";
import { parseJson, isBigInt, intText } from "../src/json.js";

test("integers beyond 2^53 stay lossless", () => {
  const v = parseJson('{"fuel":9223372036854775807,"small":3}');
  assert.equal(typeof v.fuel, "bigint");
  assert.equal(v.fuel, 9223372036854775807n);
  assert.equal(v.small, 3);
});

test("negative and exponent-free big integers parse", () => {
  const v = parseJson('{"a":-9223372036854775808,"b":18446744073709551615}');
  assert.equal(v.a, -9223372036854775808n);
  assert.equal(v.b, 18446744073709551615n);
});

test("large plain numbers in floats remain numbers", () => {
  const v = parseJson('{"x":1.5,"e":1e21}');
  assert.equal(v.x, 1.5);
  assert.equal(v.e, 1e21);
});

test("objects have null prototypes", () => {
  const v = parseJson('{"__proto__":{"polluted":true},"ok":1}');
  assert.equal(Object.getPrototypeOf(v), null);
  assert.equal(v.ok, 1);
  assert.equal({}.polluted, undefined);
});

test("syntax errors carry a position", () => {
  assert.throws(() => parseJson('{"a":}'), (err) => err.name === "JsonSyntaxError" && /character/.test(err.message));
});

test("intText preserves big integers", () => {
  assert.equal(intText(9007199254740993n), "9007199254740993");
  assert.equal(intText(0n), "0");
  assert.equal(intText(42), "42");
});

test("isBigInt distinguishes", () => {
  assert.equal(isBigInt(1n), true);
  assert.equal(isBigInt(1), false);
});
test("rejects ambiguous duplicate keys", () => {
  assert.throws(() => parseJson('{"bound":3,"bound":2}'), /duplicate key/);
});
