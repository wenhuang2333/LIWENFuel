#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
. "$ROOT/script/toolchain.lock"
command -v moon >/dev/null 2>&1 || { echo "toolchain: moon not found" >&2; exit 1; }
command -v moonc >/dev/null 2>&1 || { echo "toolchain: moonc not found" >&2; exit 1; }

VERSIONS=$(moon version --all)
MOON_VER=$(printf '%s\n' "$VERSIONS" | sed -n '1s/^moon \([^ ]*\).*/\1/p')
MOONC_VER=$(printf '%s\n' "$VERSIONS" | sed -n '2s/^moonc \([^ ]*\).*/\1/p')
MOONRUN_VER=$(printf '%s\n' "$VERSIONS" | sed -n '3s/^moonrun \([^ ]*\).*/\1/p')
[ "$MOON_VER" = "$MOONBIT_VERSION" ] || {
  echo "toolchain: FAIL moon $MOON_VER does not match $MOONBIT_VERSION" >&2
  exit 1
}
[ "$MOONC_VER" = "$MOONC_VERSION" ] || {
  echo "toolchain: FAIL moonc $MOONC_VER does not match $MOONC_VERSION" >&2
  exit 1
}
[ "$MOONRUN_VER" = "$MOONBIT_VERSION" ] || {
  echo "toolchain: FAIL moonrun $MOONRUN_VER does not match $MOONBIT_VERSION" >&2
  exit 1
}
echo "toolchain: moon $MOON_VER"
echo "toolchain: moonc $MOONC_VER"
echo "toolchain: moonrun $MOONRUN_VER"
echo "toolchain: exact locked versions matched"
