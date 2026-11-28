#!/bin/sh
# 演示 5：第三方项目通过 CI Action 接入。
# 在 examples/moonbit_add 上运行 action 的审计脚本：
#   预算 7 -> pass；预算 6 -> fail（bound 7 超出预算）。
# 真实 CI 用法见 examples/ci_action_demo/.github/workflows/audit.yml。
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$CLI" ] || { echo "missing CLI: $CLI" >&2; exit 1; }
TMP="${TMPDIR:-/tmp}/lf_demo5.$$"; mkdir -p "$TMP"; trap 'rm -rf "$TMP"' EXIT

(cd "$ROOT/examples/moonbit_add" && moon build --target wasm lib >/dev/null)
MODULE="$ROOT/examples/moonbit_add/_build/wasm/debug/build/lib/lib.wasm"
ACTION="$ROOT/.github/actions/liwenfuel-audit/audit.sh"

echo "== 预算 7：应通过 =="
sh "$ACTION" --module "$MODULE" --export add3 --budget 7 --cli "$CLI" \
  --out "$TMP/pass" >/dev/null
grep -E '"bound"|"decision"' "$TMP/pass/audit-summary.json"

echo "== 预算 6：应阻断 =="
set +e
sh "$ACTION" --module "$MODULE" --export add3 --budget 6 --cli "$CLI" \
  --out "$TMP/fail" >/dev/null 2>&1
RC=$?
set -e
grep -E '"bound"|"decision"|"problems"' -A2 "$TMP/fail/audit-summary.json" | head -8
[ "$RC" = "1" ] || { echo "FAIL: expected exit 1 for over-budget, got $RC" >&2; exit 1; }
echo "结论：预算内的模块通过，超出预算的模块阻断合并。"
