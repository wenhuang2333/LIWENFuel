import { test } from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { DICTS, setLang, t } from "../src/i18n.js";
import { ROUTES, renderView } from "../src/views/index.js";
import { fixtureState } from "./helpers.mjs";

const CJK = /[一-鿿]/;

test("Chinese and English dictionaries carry the same keys", () => {
  const en = Object.keys(DICTS.en).sort();
  const zh = Object.keys(DICTS.zh).sort();
  assert.deepEqual(en, zh);
  for (const key of en) {
    if (DICTS.en[key] === "") continue;
    assert.ok(DICTS.zh[key] !== undefined && DICTS.zh[key] !== "", `missing Chinese copy for ${key}`);
  }
});

test("English copy carries no untranslated Chinese", () => {
  const exempt = new Set(["app.noscript"]);
  const leaked = Object.entries(DICTS.en)
    .filter(([key, value]) => !exempt.has(key) && CJK.test(value))
    .map(([key]) => key);
  assert.deepEqual(leaked, []);
});

test("every chrome key in index.html exists in both languages", async () => {
  const html = (await readFile(new URL("../index.html", import.meta.url))).toString("utf8");
  const keys = [...html.matchAll(/data-i18n(?:-title|-aria)?="([^"]+)"/g)].map((m) => m[1]);
  assert.ok(keys.length >= 12, `only ${keys.length} chrome keys found`);
  for (const key of keys) {
    assert.ok(key in DICTS.en, `missing English chrome copy for ${key}`);
    assert.ok(key in DICTS.zh, `missing Chinese chrome copy for ${key}`);
  }
});

test("every route switches fully between the two languages", async () => {
  const state = await fixtureState();
  for (const route of ROUTES) {
    state.view = route.key;

    state.lang = "en";
    const english = renderView(state);
    assert.equal(typeof english, "string", route.key);
    assert.ok(english.length > 1000, `${route.key} produced ${english.length} chars`);
    assert.ok(!CJK.test(english), `${route.key} leaked Chinese in English mode`);

    state.lang = "zh";
    const chinese = renderView(state);
    assert.equal(typeof chinese, "string", route.key);
    assert.ok(chinese.length > 1000, `${route.key} produced ${chinese.length} chars`);
    assert.notEqual(chinese, english, `${route.key} did not change with the language`);

    const zhLabel = DICTS.zh[route.labelKey];
    const enLabel = DICTS.en[route.labelKey];
    if (route.key === "overview") {
      assert.ok(chinese.includes(DICTS.zh["overview.description"]), "overview lost its Chinese description");
      assert.ok(english.includes(DICTS.en["overview.description"]), "overview lost its English description");
    } else {
      assert.ok(chinese.includes(zhLabel), `${route.key} lost its Chinese title ${zhLabel}`);
      assert.ok(english.includes(enLabel), `${route.key} lost its English title ${enLabel}`);
    }
  }
});

test("interpolation, switching and unknown-key fallback", () => {
  setLang("zh");
  assert.equal(t("app.status.added", { n: 3 }), "载入 3 个制品");
  assert.equal(t("app.ruleMismatch", { n: 2 }), "规则不一致（2）");
  setLang("en");
  assert.equal(t("app.status.added", { n: 3 }), "Loaded 3 artifact(s)");
  assert.equal(t("app.ruleMismatch", { n: 2 }), "rule mismatch (2)");
  assert.equal(t("missing.key"), "missing.key");
});
