#!/bin/sh
# 演示 3：动态 memory.fill 的条件成本与执行前预算决策。
# 预期：表达式 (14 + ceil_div(n0, 8))；n=1024 时上界 142。
# 预算 142 -> 执行并刚好用完；预算 141 -> 执行前拒绝。
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$CLI" ] || { echo "missing CLI: $CLI" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "python3 required" >&2; exit 1; }
TMP="${TMPDIR:-/tmp}/lf_demo3.$$"; mkdir -p "$TMP"; trap 'rm -rf "$TMP"' EXIT

python3 "$ROOT/demo/gen_vectors.py" "$TMP" >/dev/null

echo "== 条件上界（n0 in [0, 1024]）=="
"$CLI" bound "$TMP/fill.wasm" --symbolic --param 0:0:1024 --export run \
  --report "$TMP/fill.claim.json" \
  | grep -E 'expression:|constraints:|verification_level'

"$CLI" instrument "$TMP/fill.wasm" -o "$TMP/fill.metered.wasm" >/dev/null

if ! command -v node >/dev/null 2>&1; then
  echo "not executed: node unavailable (bound report above is still valid)"
  echo "限制：执行步未执行；条件表达式只覆盖已实现的 memory.fill 成本。"
  exit 0
fi

echo "== 预算 142：应该完成 =="
"$CLI" run "$TMP/fill.metered.wasm" --invoke run --arg 1024 --engine v8 \
  --fuel 142 --under-bound "$TMP/fill.claim.json" --original "$TMP/fill.wasm" --json \
  | grep -E '"fuel_used"|"class"|"within_bound"|"value"'

echo "== 预算 141：应在执行前拒绝（exit 20）=="
set +e
OUT=$("$CLI" run "$TMP/fill.metered.wasm" --invoke run --arg 1024 --engine v8 \
  --fuel 141 --under-bound "$TMP/fill.claim.json" --original "$TMP/fill.wasm" --json 2>&1)
RC=$?
set -e
echo "$OUT"
[ "$RC" = "20" ] || { echo "FAIL: expected exit 20, got $RC" >&2; exit 1; }
echo "结论：同一条件上界既用于执行前决策，也被实测值复核。"
echo "限制：仅覆盖 n0 in [0,1024] 的 memory.fill 夹具，不证明任意动态指令。"
