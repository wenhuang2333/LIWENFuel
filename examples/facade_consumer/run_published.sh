#!/bin/sh
# Reproduce the consumer layout against the public registry: copy the manifest and
# sources into an empty directory without moon.work, resolve
# `zhanshishan/liwenfuel@0.3.0` from the registry, then build and run.
set -eu
cd "$(dirname "$0")"
MOON="${MOON:-moon}"
MODULE="${1:-../../examples/add.wasm}"
case "$MODULE" in
  /*) ;;
  *) MODULE="$PWD/$MODULE" ;;
esac

TMP=$(mktemp -d "${TMPDIR:-/tmp}/liwenfuel-facade.XXXXXX")
trap 'rm -rf "$TMP"' 0 1 2 15
cp main.mbt moon.pkg moon.mod "$TMP"/
cd "$TMP"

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
