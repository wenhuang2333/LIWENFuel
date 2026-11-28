#!/bin/sh
# LIWENFuel audit step used by the composite action and by the local demo.
#
# Usage:
#   audit.sh --module M.wasm --export NAME --budget N [--cli PATH] [--out DIR]
#
# Fails (exit 1) when the module is Unbounded, when the constant bound exceeds
# the explicit budget, or when independent verification rejects the module.
# Writes bound.json, instrument.json, verify.json and audit-summary.json.
set -eu

MODULE=""; EXPORT=""; BUDGET=""; CLI="${LIWENFUEL_BIN:-liwenfuel}"; OUT="liwenfuel-audit"
while [ $# -gt 0 ]; do
  case "$1" in
    --module) MODULE=$2; shift 2 ;;
    --export) EXPORT=$2; shift 2 ;;
    --budget) BUDGET=$2; shift 2 ;;
    --cli) CLI=$2; shift 2 ;;
    --out) OUT=$2; shift 2 ;;
    *) echo "audit: unknown argument $1" >&2; exit 1 ;;
  esac
done
[ -n "$MODULE" ] && [ -n "$EXPORT" ] && [ -n "$BUDGET" ] || {
  echo "usage: audit.sh --module M.wasm --export NAME --budget N [--cli PATH] [--out DIR]" >&2
  exit 1
}
[ -f "$MODULE" ] || { echo "audit: module not found: $MODULE" >&2; exit 1; }
[ -x "$CLI" ] || command -v "$CLI" >/dev/null 2>&1 || {
  echo "audit: liwenfuel CLI not found ($CLI)" >&2
  exit 1
}
mkdir -p "$OUT"

echo "== bound =="
"$CLI" bound "$MODULE" --export "$EXPORT" --json > "$OUT/bound.json"
cat "$OUT/bound.json"

echo "== instrument =="
"$CLI" instrument "$MODULE" -o "$OUT/module.metered.wasm" --json > "$OUT/instrument.json"
cat "$OUT/instrument.json"

echo "== verify =="
set +e
"$CLI" verify "$OUT/module.metered.wasm" --original "$MODULE" --json > "$OUT/verify.json"
VERIFY_RC=$?
set -e
cat "$OUT/verify.json"

python3 - "$OUT" "$MODULE" "$EXPORT" "$BUDGET" "$VERIFY_RC" <<'PY'
import hashlib, json, sys
out, module, export, budget, verify_rc = sys.argv[1:6]
budget = int(budget)
verify_rc = int(verify_rc)
bound_doc = json.load(open(f"{out}/bound.json", encoding="utf-8"))
verify_doc = json.load(open(f"{out}/verify.json", encoding="utf-8"))
data = open(module, "rb").read()

problems = []
if bound_doc.get("result") != "Bounded":
    problems.append(f"bound is {bound_doc.get('result')} (reason={bound_doc.get('reason','')})")
    bound = None
else:
    bound = bound_doc.get("bound")
    if not isinstance(bound, int):
        problems.append("bound report has no integer `bound`")
    elif bound > budget:
        problems.append(f"bound {bound} exceeds budget {budget}")
if verify_rc != 0 or not verify_doc.get("ok", False):
    problems.append(f"verification failed (rc={verify_rc})")

summary = {
    "schema_version": "audit-v1",
    "module": module,
    "module_sha256": hashlib.sha256(data).hexdigest(),
    "export": export,
    "budget": budget,
    "bound": bound,
    "verification_ok": bool(verify_doc.get("ok", False)),
    "decision": "pass" if not problems else "fail",
    "problems": problems,
}
with open(f"{out}/audit-summary.json", "w", encoding="utf-8") as f:
    json.dump(summary, f, indent=2)
    f.write("\n")
print(json.dumps(summary, indent=2))
sys.exit(0 if not problems else 1)
PY
