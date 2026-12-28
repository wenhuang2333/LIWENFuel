#!/bin/sh
set -eu

SOURCE=${1:-.mooncakes/moonbitlang/wasm5}
OUT=${2:-_build/wasm5}
SMOKE=${3:-tests/lab_vectors/const.metered.wasm}

sha256_hash() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$@"
  else
    shasum -a 256 "$@"
  fi
}

case "$SOURCE" in
  /*|[A-Za-z]:/*|[A-Za-z]:\\*) ;;
  *) SOURCE="$PWD/$SOURCE" ;;
esac
case "$OUT" in
  /*|[A-Za-z]:/*|[A-Za-z]:\\*) ;;
  *) OUT="$PWD/$OUT" ;;
esac
case "$SMOKE" in
  /*|[A-Za-z]:/*|[A-Za-z]:\\*) ;;
  *) SMOKE="$PWD/$SMOKE" ;;
esac

[ -f "$SOURCE/moon.mod" ] || { echo "wasm5 source not found: $SOURCE" >&2; exit 1; }
[ -f "$SMOKE" ] || { echo "smoke module not found: $SMOKE" >&2; exit 1; }
grep -q '^name = "moonbitlang/wasm5"$' "$SOURCE/moon.mod"
grep -q '^version = "0.1.1"$' "$SOURCE/moon.mod"

mkdir -p "$OUT"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/liwenfuel-wasm5.XXXXXX")
trap 'rm -rf "$WORK"' 0 1 2 15
mkdir "$WORK/wasm5"
cp -R "$SOURCE/." "$WORK/wasm5/"
rm -rf "$WORK/wasm5/.mooncakes" "$WORK/wasm5/_build" "$WORK/wasm5/.git"

SOURCE_SHA=$(cd "$WORK/wasm5" && find . -type f -exec sh -c 'if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else shasum -a 256 "$@"; fi' _ {} + | sort | sha256_hash | sed 's/ .*//')

cat > "$WORK/wasm5/moon.mod" <<'MOD'
name = "moonbitlang/wasm5"
version = "0.1.1"
import {
  "moonbitlang/async@0.22.10",
  "moonbitlang/x@0.5.6",
}
readme = "README.mbt.md"
repository = "https://github.com/moonbitlang/wasm5"
license = "Apache-2.0"
keywords = [ ]
description = "A WebAssembly virtual machine implemented in MoonBit"
source = "."
preferred_target = "native"
MOD

BUILD_SHA=$(cd "$WORK/wasm5" && find . -type f -exec sh -c 'if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else shasum -a 256 "$@"; fi' _ {} + | sort | sha256_hash | sed 's/ .*//')
(cd "$WORK/wasm5" && moon install --path cmd/main --bin "$WORK/bin")

if [ -x "$WORK/bin/main" ]; then
  BUILT="$WORK/bin/main"
elif [ -x "$WORK/bin/main.exe" ]; then
  BUILT="$WORK/bin/main.exe"
else
  echo "wasm5 build did not produce an executable" >&2
  exit 1
fi

cp "$BUILT" "$OUT/wasm5.tmp.$$"
mv -f "$OUT/wasm5.tmp.$$" "$OUT/wasm5"
RESULT=$("$OUT/wasm5" "$SMOKE" --invoke run)
[ "$RESULT" = "42" ] || { echo "wasm5 smoke test returned: $RESULT" >&2; exit 1; }
CLI_SHA=$(sha256_hash "$OUT/wasm5" | sed 's/ .*//')

printf 'wasm5: version=0.1.1 async=0.22.10 source_sha256=%s build_sha256=%s cli_sha256=%s smoke=42\n' \
  "$SOURCE_SHA" "$BUILD_SHA" "$CLI_SHA"
