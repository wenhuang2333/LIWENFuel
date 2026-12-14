import { test } from "node:test";
import assert from "node:assert/strict";
import { fmtBytes, fmtPermille, fmtGrouped } from "../src/format.js";
import { sumInts } from "../src/reports.js";

test("big byte counts stay exact", () => {
  assert.equal(fmtBytes(9007199254740993n), "9,007,199,254,740,993 B");
  assert.equal(fmtBytes(39), "39 B");
  assert.equal(fmtBytes(1387), "1,387 B (1.35 KiB)");
});

test("big permille values are not approximated", () => {
  const v = 123456789012345678901n;
  assert.equal(fmtPermille(v), fmtGrouped(v));
  assert.ok(!fmtPermille(v).includes("×"));
});

test("sumInts keeps arbitrary precision", () => {
  const big = 9223372036854775807n;
  assert.equal(sumInts([big, 1n]), 9223372036854775808n);
  assert.equal(sumInts([3, 4]), 7n);
});
