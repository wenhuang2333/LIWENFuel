#!/bin/sh
# Build a real WebAssembly component from the MoonBit example:
#   moon build --target wasm-gc lib  ->  wasm-tools component embed/new
#
# Usage: sh build.sh [OUT] [WIT_DIR]
#   OUT      output component path (default: moonbit-add.component.wasm)
#   WIT_DIR  directory holding the WIT world (default: this directory)
# Requires: moon, wasm-tools (override with WASM_TOOLS), a built MoonBit module.
set -eu
cd "$(dirname "$0")"
OUT="${1:-moonbit-add.component.wasm}"
WIT="${2:-.}"
WASM_TOOLS="${WASM_TOOLS:-wasm-tools}"
CORE=../moonbit_add/_build/wasm-gc/debug/build/lib/lib.wasm
TMP="${TMPDIR:-/tmp}/liwenfuel_component.$$"

trap 'rm -rf "$TMP"' EXIT INT TERM
mkdir -p "$TMP"

( cd ../moonbit_add && moon build --target wasm-gc lib )
[ -f "$CORE" ] || { echo "missing MoonBit module: $CORE" >&2; exit 1; }
"$WASM_TOOLS" component embed "$WIT" "$CORE" --world add -o "$TMP/embedded.wasm"
"$WASM_TOOLS" component new "$TMP/embedded.wasm" -o "$TMP/component.wasm"
mv "$TMP/component.wasm" "$OUT"
printf '%s  %s\n' "$(python3 -c 'import hashlib,sys; print(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest())' "$OUT")" "$OUT"
