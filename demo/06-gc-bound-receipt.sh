#!/bin/sh
# 演示 6：GC 静态上界、预算边界与运行期收据。
# 预期：数组夹具上界 9；预算 9 完成并扣费 9；预算 8 记为 expected-difference；
# 无环分支夹具上界 5、无环直接调用夹具上界 9，均可按上界运行；
# 循环夹具无上界（control-flow）；
# 收据由独立检查器重放并 verified。
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$CLI" ] || { echo "missing CLI: $CLI" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "python3 required" >&2; exit 1; }
TMP="${TMPDIR:-/tmp}/lf_demo6.$$"; mkdir -p "$TMP"; trap 'rm -rf "$TMP"' EXIT
python3 "$ROOT/demo/gen_vectors.py" "$TMP" >/dev/null

echo "== 静态上界（array.new_fixed 3）=="
BOUND=$("$CLI" gc-bound "$TMP/gc_array.wasm" --export run)
printf '%s\n' "$BOUND"
printf '%s\n' "$BOUND" | grep -q 'bound=9' \
  || { echo "FAIL: expected bound=9" >&2; exit 1; }

echo "== 无环分支上界（block + br_if）=="
BRANCH=$("$CLI" gc-bound "$TMP/gc_branch.wasm" --export run)
printf '%s\n' "$BRANCH"
printf '%s\n' "$BRANCH" | grep -q 'gc-bound: acyclic-static' \
  || { echo "FAIL: expected acyclic-static" >&2; exit 1; }
printf '%s\n' "$BRANCH" | grep -q 'bound=5' \
  || { echo "FAIL: expected bound=5" >&2; exit 1; }
"$CLI" gc-instrument "$TMP/gc_branch.wasm" --profile gc-restricted-2 \
  -o "$TMP/gc_branch.metered.wasm" >/dev/null
"$CLI" gc-run "$TMP/gc_branch.wasm" "$TMP/gc_branch.metered.wasm" \
  --export run --profile gc-restricted-2 --fuel 5 --engine v8 \
  | grep -E 'bound:|charged=5'

echo "== 无环直接调用上界（run 调用一次 helper）=="
CALL=$("$CLI" gc-bound "$TMP/gc_call.wasm" --export run)
printf '%s\n' "$CALL"
printf '%s\n' "$CALL" | grep -q 'gc-bound: acyclic-static' \
  || { echo "FAIL: expected acyclic-static" >&2; exit 1; }
printf '%s\n' "$CALL" | grep -q 'bound=9' \
  || { echo "FAIL: expected call bound=9" >&2; exit 1; }
"$CLI" gc-instrument "$TMP/gc_call.wasm" --profile gc-restricted-2 \
  -o "$TMP/gc_call.metered.wasm" >/dev/null
"$CLI" gc-run "$TMP/gc_call.wasm" "$TMP/gc_call.metered.wasm" \
  --export run --profile gc-restricted-2 --fuel 9 --engine v8 \
  | grep -E 'bound:|charged=9'

echo "== 无上界对照（循环）=="
set +e
OUT=$("$CLI" gc-bound "$TMP/loop.wasm" --export run)
RC=$?
set -e
printf '%s\n' "$OUT"
[ "$RC" = 3 ] || { echo "FAIL: expected exit 3, got $RC" >&2; exit 1; }
printf '%s\n' "$OUT" | grep -q 'reason=control-flow' \
  || { echo "FAIL: expected reason=control-flow" >&2; exit 1; }

echo "== 插桩与独立复查 =="
"$CLI" gc-instrument "$TMP/gc_array.wasm" --profile gc-restricted-2 \
  -o "$TMP/gc_array.metered.wasm" >/dev/null
"$CLI" gc-check-instrument "$TMP/gc_array.wasm" "$TMP/gc_array.metered.wasm" \
  --profile gc-restricted-2 | grep -E 'verified|expected_sites|erased_bytes_equal'

echo "== 预算 9：完成且扣费 9 =="
"$CLI" gc-run "$TMP/gc_array.wasm" "$TMP/gc_array.metered.wasm" \
  --export run --profile gc-restricted-2 --fuel 9 --engine v8 --receipt "$TMP/receipt.json" \
  | grep -E 'bound:|charged=9'

echo "== 预算 8：预期燃料耗尽（expected-difference）=="
"$CLI" gc-run "$TMP/gc_array.wasm" "$TMP/gc_array.metered.wasm" \
  --export run --profile gc-restricted-2 --fuel 8 --engine v8 \
  | grep -E 'gc-run:|expected:'

echo "== 独立收据复查 =="
"$CLI" gc-check-receipt "$TMP/receipt.json" "$TMP/gc_array.wasm" \
  "$TMP/gc_array.metered.wasm" | grep -E '"status"|"receipt_verified"|"ledger"|"replay"'

echo "结论：上界是执行前可核对的静态值，预算边界与收据重放给出同一扣费。"
echo "限制：只覆盖全模块无循环的导出（直线、前向分支或无环直接调用图）；间接/导入调用与递归仍无上界。"
