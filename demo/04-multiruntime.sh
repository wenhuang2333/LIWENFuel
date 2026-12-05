#!/bin/sh
# 演示 4：多运行时结果对照。
# 有 wasm5 与 node 时跑跨运行时矩阵；只有 node 时跑 C0–C4 分级向量，
# 并明确标注 wasm5 侧未执行——不把单运行时结果写成双运行时通过。
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$CLI" ] || { echo "missing CLI: $CLI" >&2; exit 1; }
TMP="${TMPDIR:-/tmp}/lf_demo4.$$"; mkdir -p "$TMP"; trap 'rm -rf "$TMP"' EXIT

if [ -n "${LIWENFUEL_WASM5:-}" ] && command -v node >/dev/null 2>&1; then
  echo "== 双运行时矩阵（wasm5 + V8）=="
  "$CLI" conformance --vectors "$ROOT/tests/lab_vectors" --json
  exit $?
fi

echo "== wasm5 未配置：单运行时 C0–C4，不构成双运行时结论 =="
if ! command -v node >/dev/null 2>&1 || ! command -v python3 >/dev/null 2>&1; then
  echo "not executed: needs node and python3"
  exit 0
fi
python3 "$ROOT/tests/levels/gen_levels.py" "$TMP/levels" "$CLI" >/dev/null
"$CLI" conformance-levels --vectors "$TMP/levels"
echo "未执行：wasm5 侧对照（设置 LIWENFUEL_WASM5 后重跑本演示）"
