#!/bin/sh
# 演示 7：真实 MoonBit 组件的外层图与差异定位。
# 预期：相同组件 identical（exit 0）；改写内层模块后 changed（exit 3），
# 差异路径指向 core_modules[0].sha256。
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$CLI" ] || { echo "missing CLI: $CLI" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "python3 required" >&2; exit 1; }
GOOD="$ROOT/examples/component/moonbit-add.component.wasm"
[ -f "$GOOD" ] || { echo "missing component: $GOOD" >&2; exit 1; }
TMP="${TMPDIR:-/tmp}/lf_demo7.$$"; mkdir -p "$TMP"; trap 'rm -rf "$TMP"' EXIT

echo "== 外层图 =="
"$CLI" component-inspect "$GOOD"

echo "== 相同组件 =="
set +e
OUT=$("$CLI" component-check "$GOOD" "$GOOD")
RC=$?
set -e
printf '%s\n' "$OUT"
[ "$RC" = 0 ] || { echo "FAIL: identical comparison did not exit 0" >&2; exit 1; }
printf '%s\n' "$OUT" | grep -q 'identical' \
  || { echo "FAIL: expected identical status" >&2; exit 1; }

echo "== 改写内层模块 =="
python3 "$ROOT/demo/tamper_component.py" "$GOOD" "$TMP/tampered.wasm" >/dev/null
set +e
OUT=$("$CLI" component-check "$GOOD" "$TMP/tampered.wasm")
RC=$?
set -e
printf '%s\n' "$OUT"
[ "$RC" = 3 ] || { echo "FAIL: expected exit 3, got $RC" >&2; exit 1; }
printf '%s\n' "$OUT" | grep -q 'core_modules\[0\]\.sha256' \
  || { echo "FAIL: diff did not localize the module digest" >&2; exit 1; }

echo "结论：组件图比较把内层模块替换定位到具体字段，而不是只报告整体摘要变化。"
echo "限制：不执行 Canonical ABI；预算重置等运行期语义不由图比较判定。"
