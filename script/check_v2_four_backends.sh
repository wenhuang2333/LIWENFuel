#!/bin/sh
# LFS-2 mod-4 bitwise determinism gate (Doc 10 §4).
#
# Builds one hermetic probe three ways per backend and runs the fourth
# (native) directly. The probe hashes the same governed bytes, CertificateV2,
# OptWitness and BoundV2Report with the code's own encoders:
#
#   governed_bytes  sha256(gov.wasm)
#   cert_v2         sha256(canonical CertificateV2 JSON)
#   opt_witness     sha256(canonical OptWitness JSON)
#   bound_v2        sha256(canonical BoundV2Report JSON)
#
# All four backends must print the same four lines byte for byte.
#
# Usage: script/check_v2_four_backends.sh [--no-build]
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
cd "$ROOT"

BUILD=1
if [ "${1:-}" = "--no-build" ]; then BUILD=0; fi

PKG=examples/four_backends/hash_probe
OUT=$ROOT/temp/four_backends
mkdir -p "$OUT"

build_one() {
  target=$1
  echo "[four-backends] moon build --target $target $PKG"
  moon build --target "$target" "$PKG" >/dev/null
}

if [ "$BUILD" -eq 1 ]; then
  for target in native js wasm-gc wasm; do build_one "$target"; done
fi

NATIVE=$ROOT/_build/native/debug/build/$PKG/hash_probe.exe
JS=$ROOT/_build/js/debug/build/$PKG/hash_probe.js
GC=$ROOT/_build/wasm-gc/debug/build/$PKG/hash_probe.wasm
WASM=$ROOT/_build/wasm/debug/build/$PKG/hash_probe.wasm

for artifact in "$NATIVE" "$JS" "$GC" "$WASM"; do
  if [ ! -f "$artifact" ]; then
    echo "[four-backends] FAIL: missing artifact $artifact" >&2
    exit 2
  fi
done

run_backend() {
  name=$1
  shift
  out=$OUT/$name.txt
  if "$@" >"$out" 2>"$OUT/$name.err"; then
    status=0
  else
    status=$?
  fi
  if [ "$status" -ne 0 ]; then
    echo "[four-backends] FAIL: $name exited $status" >&2
    sed -n '1,20p' "$OUT/$name.err" >&2
    return 1
  fi
  lines=$(wc -l <"$out" | tr -d ' ')
  if [ "$lines" -ne 4 ]; then
    echo "[four-backends] FAIL: $name printed $lines lines, expected 4" >&2
    return 1
  fi
  echo "[four-backends] $name ok"
}

run_backend native "$NATIVE"
run_backend js node "$JS"
run_backend wasm-gc node "$HERE/run_wasm_gc.mjs" "$GC"
run_backend wasm node "$HERE/run_wasi.mjs" "$WASM"

REF=$OUT/native.txt
failed=0
for name in js wasm-gc wasm; do
  if cmp -s "$REF" "$OUT/$name.txt"; then
    echo "[four-backends] $name == native (byte for byte)"
  else
    echo "[four-backends] FAIL: $name != native" >&2
    diff -u "$REF" "$OUT/$name.txt" >&2 || true
    failed=1
  fi
done

echo
echo "backend      governed_bytes  cert_v2  opt_witness  bound_v2"
printf '%-12s ' native
awk '{printf "%s  ", $2} END {print ""}' "$REF"
for name in js wasm-gc wasm; do
  printf '%-12s ' "$name"
  awk '{printf "%s  ", $2} END {print ""}' "$OUT/$name.txt"
done

if [ "$failed" -ne 0 ]; then
  echo "[four-backends] FAIL" >&2
  exit 1
fi
echo "[four-backends] PASS: 4 backends, identical SHA-256 on all four artifacts"
