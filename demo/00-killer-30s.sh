#!/bin/sh
# 30 秒四幕核心能力演示（1213 评审方案）：
#   1) 执行前符号条件上界（预算 142 精准放行 vs 141 零指令执行前拒收）
#   2) 零信任五类字节级篡改拦截（VF-201/VF-205/VF-301/VF-401/VF-105）
#   3) 真实 MoonBit wasm-gc 业务程序（Map）全链计量 + 独立 Python 标准库收据复核
#   4) 真实 MoonBit Component Model 一字节篡改精准定位
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
if [ ! -x "$CLI" ]; then
  (cd "$ROOT" && moon build --target native cmd/liwenfuel >/dev/null)
fi
[ -x "$CLI" ] || { echo "missing CLI: $CLI" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "python3 required" >&2; exit 1; }
command -v node >/dev/null 2>&1 || { echo "node required" >&2; exit 1; }

TMP="${TMPDIR:-/tmp}/lf_killer_30s.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

echo "=== [1/4] 符号条件上界：执行前精准准入（N=142 vs N-1=141） ==="
python3 "$ROOT/demo/gen_vectors.py" "$TMP" >/dev/null
"$CLI" bound "$TMP/fill.wasm" --symbolic --param 0:0:1024 --export run \
  --report "$TMP/fill.claim.json" | grep -E 'expression:|constraints:|verification_level'
"$CLI" instrument "$TMP/fill.wasm" -o "$TMP/fill.metered.wasm" >/dev/null
"$CLI" run "$TMP/fill.metered.wasm" --invoke run --arg 1024 --engine v8 \
  --fuel 142 --under-bound "$TMP/fill.claim.json" --original "$TMP/fill.wasm" --json \
  | grep -E '"class"|"fuel_used"|"value"'
set +e
REJ_OUT=$("$CLI" run "$TMP/fill.metered.wasm" --invoke run --arg 1024 --engine v8 \
  --fuel 141 --under-bound "$TMP/fill.claim.json" --original "$TMP/fill.wasm" --json 2>&1)
REJ_RC=$?
set -e
echo "budget=141 exit=$REJ_RC: $REJ_OUT"
[ "$REJ_RC" = "20" ] || { echo "FAIL: expected exit 20, got $REJ_RC" >&2; exit 1; }

echo
echo "=== [2/4] 零信任五类字节级篡改拦截 ==="
sh "$ROOT/demo/02-tamper-detect.sh" | grep -E '^== tamper:|"code":|^结论：'

echo
echo "=== [3/4] 真实 MoonBit wasm-gc 业务程序（Map）计量 + 独立 Python 验算 ==="
BIZ="$ROOT/examples/moonbit_gc/business/business_map.wasm"
[ -f "$BIZ" ] || { echo "missing fixture: $BIZ" >&2; exit 1; }
"$CLI" gc instrument "$BIZ" --profile gc-restricted-2 -o "$TMP/map.m.wasm" \
  --report "$TMP/map.inst.json" >/dev/null
"$CLI" gc check-instrument "$BIZ" "$TMP/map.m.wasm" --profile gc-restricted-2 \
  --json | grep -E '"status"|"erased_bytes_equal"|"expected_sites"|"checked_core_sites"'
"$CLI" gc run "$BIZ" "$TMP/map.m.wasm" --profile gc-restricted-2 \
  --export _start --engine v8 --receipt "$TMP/map.receipt.json" --json \
  | grep -E '"status"|"charged"|"printed"' | head -n 5
python3 "$ROOT/examples/reference_checker/receipt_check.py" \
  "$TMP/map.receipt.json" "$BIZ" "$TMP/map.m.wasm" --json \
  | grep -E '"status"|"replay"'

echo
echo "=== [4/4] 真实 MoonBit Component Model 一字节篡改精准定位 ==="
sh "$ROOT/demo/07-component-graph.sh" | grep -E '^==|core_modules\[0\]|"status":|^结论：'
echo
echo "OK: 4-act 30s killer demo completed"
