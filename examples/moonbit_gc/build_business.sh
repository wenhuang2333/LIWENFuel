#!/bin/sh
# Rebuild the five business-level wasm-gc fixtures and the constant-expression
# fixture, canonicalizing them so the metering layout can prove erase equality.
#
# Prerequisites: moon and wasm-tools. Run from any directory:
#   sh examples/moonbit_gc/build_business.sh
# Set WASM_TOOLS to use a wasm-tools binary outside PATH.
set -eu
cd "$(dirname "$0")"
WT="${WASM_TOOLS:-wasm-tools}"
command -v "$WT" >/dev/null 2>&1 || { echo "missing wasm-tools: $WT" >&2; exit 1; }

TMP=$(mktemp -d "${TMPDIR:-/tmp}/liwenfuel-business-build.XXXXXX")
trap 'rm -rf "$TMP"' 0 1 2 15

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1"
  else
    shasum -a 256 "$1"
  fi
}

for name in business_map business_enum business_closure business_string business_nested; do
  moon build --target wasm-gc "business/$name"
  wasm="$PWD/_build/wasm-gc/debug/build/business/$name/$name.wasm"
  [ -f "$wasm" ] || { echo "missing build output: $wasm" >&2; exit 1; }
  "$WT" print "$wasm" -o "$TMP/$name.wat"
  "$WT" parse "$TMP/$name.wat" -o "$PWD/business/$name.wasm"
  "$WT" validate "$PWD/business/$name.wasm"
  sha256_file "$PWD/business/$name.wasm"
done

"$WT" parse const_expr.wat -o const_expr.wasm
"$WT" validate const_expr.wasm
sha256_file const_expr.wasm
