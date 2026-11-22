#!/bin/sh
# 依赖方向检查（DOC-05 §5.1、NFR-09、红线 4）：
# verify 包只能依赖 wasm 与 cost，不得依赖 plan 或 instrument。
set -e
cd "$(dirname "$0")/.."
pkg="src/verify/moon.pkg"
if grep -qE 'src/(plan|instrument)' "$pkg"; then
  echo "FAIL: src/verify depends on plan or instrument"
  grep -nE 'src/(plan|instrument)' "$pkg"
  exit 1
fi
echo "OK: src/verify does not depend on plan or instrument"
grep -E 'src/' "$pkg" || true
