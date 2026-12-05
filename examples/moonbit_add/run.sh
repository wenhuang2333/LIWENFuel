#!/bin/sh
# End-to-end example on a real MoonBit-produced Wasm module:
# build -> inspect -> bound -> instrument -> verify -> execute.
#
# Prerequisites: moon (>= 0.1.20261126, moonc >= 1.0.0-rc1) and a native
# liwenfuel CLI built from the repository root:
#   moon build --target native cmd/liwenfuel
#
# Set LIWENFUEL_BIN to use a CLI from another location. `run` needs node;
# without node the execute step is reported as NOT EXECUTED, not passed.
set -eu
cd "$(dirname "$0")"
ROOT=$(cd ../.. && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$CLI" ] || { echo "missing CLI: $CLI (build it first)" >&2; exit 1; }

echo "== build the MoonBit library to Wasm =="
moon build --target wasm lib
W="$PWD/_build/wasm/debug/build/lib/lib.wasm"
[ -f "$W" ] || { echo "build produced no $W" >&2; exit 1; }
echo "  $W ($(wc -c < "$W" | tr -d ' ') bytes)"

TMP="${TMPDIR:-/tmp}/liwenfuel_mbexample.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

echo "== inspect =="
"$CLI" inspect "$W"

echo "== static bound for add3 (3 + 4 + 0 implicit ops) =="
BOUND=$("$CLI" bound "$W" --export add3)
echo "  $BOUND"
case "$BOUND" in
  *"Bounded(7)"*) ;;
  *) echo "unexpected bound: $BOUND" >&2; exit 1 ;;
esac

echo "== instrument + verify =="
"$CLI" instrument "$W" -o "$TMP/add3.metered.wasm" --cert off >/dev/null
"$CLI" verify "$TMP/add3.metered.wasm" --original "$W"

echo "== execute on V8 with a 100-fuel budget =="
if command -v node >/dev/null 2>&1; then
  OUT=$("$CLI" run "$TMP/add3.metered.wasm" --invoke add3 \
        --arg 1 --arg 2 --arg 3 --engine v8 --fuel 100 --json)
  echo "$OUT"
  echo "$OUT" | grep -q '"result": "6"' || { echo "unexpected result" >&2; exit 1; }
  echo "$OUT" | grep -q '"fuel_used": 7' || { echo "unexpected fuel" >&2; exit 1; }
  echo "  ok: result 6, fuel used 7 = static bound"
else
  echo "  not executed: node unavailable"
fi
