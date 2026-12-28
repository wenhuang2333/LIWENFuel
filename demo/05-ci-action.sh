#!/bin/sh
# 演示 5：独立消费者项目通过候选 Action 审计；预算 7 通过，预算 6 阻断。
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CLI="${LIWENFUEL_BIN:-$ROOT/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
[ -x "$CLI" ] || { echo "missing CLI: $CLI" >&2; exit 1; }
CONSUMER="$ROOT/examples/ci_action_demo"
TMP="${TMPDIR:-/tmp}/lf_demo5.$$"; mkdir -p "$TMP"; trap 'rm -rf "$TMP"' EXIT

echo "== 输入：独立 MoonBit 消费者 $CONSUMER =="
(cd "$CONSUMER" && moon build --target wasm lib >/dev/null)
MODULE="$CONSUMER/_build/wasm/debug/build/lib/lib.wasm"
ACTION="$ROOT/.github/actions/liwenfuel-audit/audit.sh"
printf 'cli=%s\n' "$("$CLI" --version)"
if command -v sha256sum >/dev/null 2>&1; then
  MOD_SHA=$(sha256sum "$MODULE" | cut -d' ' -f1)
else
  MOD_SHA=$(shasum -a 256 "$MODULE" | cut -d' ' -f1)
fi
printf 'module_sha256=%s\n' "$MOD_SHA"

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
echo "结论：预算 7 准入，预算 6 阻断；两次审计使用独立 run 目录。"
echo "限制：这是项目内独立消费者夹具的真实本地审计；公开包身份与外部团队采用仍待发布复核。"
