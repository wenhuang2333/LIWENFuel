#!/bin/sh
# 演示 1：普通 Wasm 插桩与独立验证。
# 输入 examples/add.wasm；预期 bound=3、验证通过、实际燃料=3。
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$CLI" ] || { echo "missing CLI: $CLI" >&2; exit 1; }
TMP="${TMPDIR:-/tmp}/lf_demo1.$$"; mkdir -p "$TMP"; trap 'rm -rf "$TMP"' EXIT

echo "== 1. 静态上界 =="
"$CLI" bound "$ROOT/examples/add.wasm" --export run

echo "== 2. 插桩 =="
"$CLI" instrument "$ROOT/examples/add.wasm" -o "$TMP/add.metered.wasm"

echo "== 3. 独立验证 =="
"$CLI" verify "$TMP/add.metered.wasm" --original "$ROOT/examples/add.wasm"

echo "== 4. 在 V8 上执行 =="
if command -v node >/dev/null 2>&1; then
  "$CLI" run "$TMP/add.metered.wasm" --invoke run --engine v8 --fuel 100 --json \
    | grep -E '"result"|"fuel_used"|"class"'
  echo "预期：result 3，fuel_used 3，class completed"
  echo "限制：单函数固定夹具；共享 decoder/cost 仍需外部向量与差分验证。"
else
  echo "not executed: node unavailable"
  echo "限制：执行步未执行，不将静态与验证结果写成运行证据。"
fi
