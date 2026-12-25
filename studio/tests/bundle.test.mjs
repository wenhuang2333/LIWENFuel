import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("..", import.meta.url));

for (const bundle of ["fixtures/add", "fixtures/add-v2"]) {
  test(`${bundle} passes the read-only integrity check`, () => {
    const out = execFileSync(process.execPath, ["tools/verify-bundle.mjs", "--bundle", bundle], {
      cwd: root,
      encoding: "utf8",
    });
    assert.match(out, /OK all checks passed/);
    assert.match(out, /segment offset deltas 1/);
    assert.match(out, /verify pass · violations 0 · original-bound/);
  });

  test(`${bundle} reports pass the bundled contract validator`, () => {
    const out = execFileSync(process.execPath, ["tools/validate-contracts.mjs", "--fixtures", bundle], {
      cwd: root,
      encoding: "utf8",
    });
    assert.equal((out.match(/^OK /gm) ?? []).length, 14);
  });
}
