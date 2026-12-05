#!/bin/sh
# Phase A example on a real MoonBit wasm-gc module:
# build -> profile/admit/type-graph/inventory.
#
# Prerequisites: moon and a native liwenfuel CLI built from the repository root:
#   moon build --target native cmd/liwenfuel
#
# Set LIWENFUEL_BIN to use a CLI from another location.
set -eu
cd "$(dirname "$0")"
ROOT=$(cd ../.. && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$CLI" ] || { echo "missing CLI: $CLI (build it first)" >&2; exit 1; }

echo "== build the MoonBit module to wasm-gc =="
moon build --target wasm-gc main
W="$PWD/_build/wasm-gc/debug/build/main/main.wasm"
[ -f "$W" ] || { echo "build produced no $W" >&2; exit 1; }
echo "  $W ($(wc -c < "$W" | tr -d ' ') bytes)"

echo "== profile =="
"$CLI" gc-profile | head -3

echo "== admission (fail-closed) =="
ADMIT_STATUS=0
ADMIT=$("$CLI" gc-admit "$W" --json) || ADMIT_STATUS=$?
[ "$ADMIT_STATUS" -eq 3 ] || { echo "expected exit 3, got $ADMIT_STATUS" >&2; exit 1; }
printf '%s\n' "$ADMIT"
printf '%s\n' "$ADMIT" | grep -q '"status": "rejected"' || { echo "expected rejected" >&2; exit 1; }
printf '%s\n' "$ADMIT" | grep -q '"code": "LF-E002"' || { echo "expected LF-E002" >&2; exit 1; }
printf '%s\n' "$ADMIT" | grep -q '"offset": 11' || { echo "expected first GC offset 11" >&2; exit 1; }

echo "== type graph =="
"$CLI" gc-type-graph "$W" | head -3

echo "== instruction inventory =="
"$CLI" gc-inventory "$W" | head -3
