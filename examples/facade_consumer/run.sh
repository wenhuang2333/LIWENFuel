#!/bin/sh
# Consumer-layout example: a separate MoonBit module imports the facade package
# and never imports LIWENFuel's internal packages. In a workspace the dependency
# resolves to the local source; run_published.sh copies the same manifest into an
# empty directory so `zhanshishan/liwenfuel@0.3.0` resolves from the registry.
set -eu
cd "$(dirname "$0")"
MOON="${MOON:-moon}"
MODULE="${1:-../../examples/add.wasm}"

"$MOON" build --target native .
BIN="_build/native/debug/build/example/facade_consumer/facade_consumer.exe"
[ -x "$BIN" ] || { echo "missing consumer executable: $BIN" >&2; exit 1; }

OUT=$("$BIN" "$MODULE")
printf '%s\n' "$OUT"
printf '%s\n' "$OUT" | grep -q 'bound_exports=1' \
  || { echo "FAIL: expected one bounded export" >&2; exit 1; }
printf '%s\n' "$OUT" | grep -q 'charge_points=1' \
  || { echo "FAIL: expected one charge point" >&2; exit 1; }
printf '%s\n' "$OUT" | grep -q 'verified=true' \
  || { echo "FAIL: expected original-bound verification" >&2; exit 1; }
printf '%s\n' "$OUT" | grep -q 'verification_level=original-bound' \
  || { echo "FAIL: expected original-bound verification level" >&2; exit 1; }
