#!/bin/sh
# End-to-end agent sandbox demo for LIWENFuel 1.0 (LFS-2).
#
# Runs three plugins through the LFS-2 CLI:
#   text_transform  green  governed, bounded, and run under V8 with a fuel budget
#   finance_nan     green  NaN settlement is canonicalized and observed as 0x7fc00000
#   malicious_bomb  red    static bound is unbounded; a 1000-fuel run is cut off
#
# Usage:
#   sh examples/agent_sandbox_demo/run_demo_ci.sh [--cli PATH] [--plugins DIR] [--policy FILE] [--out DIR]
#
# Defaults: --cli "$LIWENFUEL_BIN", else "liwenfuel" on PATH, else this
#           repository's _build/native/debug/build/cmd/liwenfuel/liwenfuel[.exe],
#           --plugins examples/agent_sandbox_demo/plugins,
#           --policy examples/agent_sandbox_demo/policy.json,
#           --out "${TMPDIR:-/tmp}/liwenfuel-agent-sandbox-demo".
#
# Exit status: 0 when every expectation holds, 1 otherwise.

set -eu

CLI="${LIWENFUEL_BIN:-}"
CLI_EXPLICIT=0
if [ -n "$CLI" ]; then
  CLI_EXPLICIT=1
fi
PLUGINS="examples/agent_sandbox_demo/plugins"
POLICY="examples/agent_sandbox_demo/policy.json"
OUT="${TMPDIR:-/tmp}/liwenfuel-agent-sandbox-demo"
BUDGET=100000
BOMB_FUEL=1000
SANDBOX_FUEL=5000

while [ $# -gt 0 ]; do
  case "$1" in
    --cli) CLI="$2"; CLI_EXPLICIT=1; shift 2 ;;
    --plugins) PLUGINS="$2"; shift 2 ;;
    --policy) POLICY="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    -h|--help) sed -n '2,25p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 1 ;;
  esac
done

# Default CLI: PATH first, then this repository's native build.
if [ "$CLI_EXPLICIT" -eq 0 ]; then
  if command -v liwenfuel >/dev/null 2>&1; then
    CLI=liwenfuel
  elif [ -x _build/native/debug/build/cmd/liwenfuel/liwenfuel ]; then
    CLI=_build/native/debug/build/cmd/liwenfuel/liwenfuel
  elif [ -x _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe ]; then
    CLI=_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
  else
    echo "run_demo_ci: no liwenfuel CLI on PATH; pass --cli PATH" >&2
    exit 1
  fi
fi

if [ ! -x "$CLI" ] && ! command -v "$CLI" >/dev/null 2>&1; then
  echo "run_demo_ci: CLI not found: $CLI" >&2
  exit 1
fi
for plugin in text_transform finance_nan malicious_bomb; do
  if [ ! -f "$PLUGINS/$plugin.wasm" ]; then
    echo "run_demo_ci: missing plugin: $PLUGINS/$plugin.wasm" >&2
    exit 1
  fi
done
if [ ! -f "$POLICY" ]; then
  echo "run_demo_ci: missing policy: $POLICY" >&2
  exit 1
fi
mkdir -p "$OUT"

run_expect() {
  expected="$1"
  target="$2"
  shift 2
  set +e
  "$@" >"$target" 2>"$target.stderr"
  rc=$?
  set -e
  if [ "$rc" -ne "$expected" ]; then
    echo "FAIL: expected exit $expected, got $rc: $*" >&2
    cat "$target.stderr" >&2
    exit 1
  fi
}

json_expect() {
  source="$1"
  shift
  python3 - "$source" "$@" <<'PY'
import json
import sys

document = json.load(open(sys.argv[1], encoding="utf-8"))
for expression in sys.argv[2:]:
    key, _, want = expression.partition("=")
    node = document
    for part in key.split("."):
        node = node[part]
    actual = str(node).lower() if isinstance(node, bool) else str(node)
    if actual != want:
        print(f"json assertion failed in {sys.argv[1]}: {key}={actual!r}, want {want!r}", file=sys.stderr)
        sys.exit(1)
PY
}

echo "LIWENFuel agent sandbox demo"
echo "  cli:     $CLI"
echo "  plugins: $PLUGINS"
echo "  out:     $OUT"
echo "  budget:  $BUDGET"
echo

# Green plugins: govern, bound, verify, then run under a sandbox budget.
for plugin in text_transform finance_nan; do
  echo "== $plugin"
  run_expect 0 "$OUT/govern-$plugin.json" \
    "$CLI" govern "$PLUGINS/$plugin.wasm" -o "$OUT/$plugin.governed.wasm" \
    --policy "$POLICY" --witness "$OUT/$plugin.witness.json" --json
  json_expect "$OUT/govern-$plugin.json" ok=true
  run_expect 0 "$OUT/bound-$plugin.json" \
    "$CLI" bound "$PLUGINS/$plugin.wasm" --v2 --export "$([ "$plugin" = text_transform ] && echo process || echo settle)" --json
  json_expect "$OUT/bound-$plugin.json" status=bounded
  run_expect 0 "$OUT/verify-$plugin.json" \
    "$CLI" verify --v2 "$OUT/$plugin.governed.wasm" --original "$PLUGINS/$plugin.wasm" \
    --witness "$OUT/$plugin.witness.json" --policy "$POLICY" --json
  json_expect "$OUT/verify-$plugin.json" ok=true level=original-bound
done

run_expect 0 "$OUT/run-text_transform.json" \
  "$CLI" run "$OUT/text_transform.governed.wasm" --original "$PLUGINS/text_transform.wasm" \
  --witness "$OUT/text_transform.witness.json" --policy "$POLICY" \
  --engine v8 --invoke process --arg 97 --fuel "$SANDBOX_FUEL" --json
json_expect "$OUT/run-text_transform.json" class=completed result=65 status=0

# 0/0 is NaN; the policy canonicalizes it, so the observed bits are 0x7fc00000.
run_expect 0 "$OUT/run-finance_nan.json" \
  "$CLI" run "$OUT/finance_nan.governed.wasm" --original "$PLUGINS/finance_nan.wasm" \
  --witness "$OUT/finance_nan.witness.json" --policy "$POLICY" \
  --engine v8 --invoke settle --arg 0 --fuel "$SANDBOX_FUEL" --json
json_expect "$OUT/run-finance_nan.json" class=completed result=2143289344 status=0

echo
echo "== malicious_bomb"
# The bound is unbounded, so the plugin is refused at admission time.
run_expect 3 "$OUT/bound-malicious_bomb.json" \
  "$CLI" bound "$PLUGINS/malicious_bomb.wasm" --v2 --export run --json
json_expect "$OUT/bound-malicious_bomb.json" status=unbounded explanation.reason_code=LOOP_NON_AFFINE

# Instrumentation itself is safe; only execution is cut off.
run_expect 0 "$OUT/govern-malicious_bomb.json" \
  "$CLI" govern "$PLUGINS/malicious_bomb.wasm" -o "$OUT/malicious_bomb.governed.wasm" \
  --policy "$POLICY" --witness "$OUT/malicious_bomb.witness.json" --json
json_expect "$OUT/govern-malicious_bomb.json" ok=true

run_expect 20 "$OUT/run-malicious_bomb.json" \
  "$CLI" run "$OUT/malicious_bomb.governed.wasm" --original "$PLUGINS/malicious_bomb.wasm" \
  --witness "$OUT/malicious_bomb.witness.json" --policy "$POLICY" \
  --engine v8 --invoke run --fuel "$BOMB_FUEL" --json
json_expect "$OUT/run-malicious_bomb.json" class=fuel_exhausted status=1 trapped=true

python3 - "$OUT" "$BUDGET" "$BOMB_FUEL" <<'PY'
import json
import sys
from pathlib import Path

out = Path(sys.argv[1])
budget = int(sys.argv[2])
bomb_fuel = int(sys.argv[3])
tt = json.loads((out / "run-text_transform.json").read_text(encoding="utf-8"))
fn = json.loads((out / "run-finance_nan.json").read_text(encoding="utf-8"))
mb = json.loads((out / "run-malicious_bomb.json").read_text(encoding="utf-8"))
fn_val = fn.get("result")
fn_hex = f" (0x{int(fn_val):08x})" if str(fn_val).isdigit() else ""
rows = [
    ("text_transform", "green", tt.get("class"), str(tt.get("result"))),
    ("finance_nan", "green", fn.get("class"), f"{fn_val}{fn_hex}"),
    ("malicious_bomb", "red", mb.get("class"), f"cut off at {bomb_fuel} fuel"),
]
print()
print("| plugin | verdict | observed | result |")
print("| --- | --- | --- | --- |")
for name, verdict, observed, result in rows:
    print(f"| {name} | {verdict} | {observed} | {result} |")
print()
for name in ("text_transform", "finance_nan", "malicious_bomb"):
    govern = json.loads((out / f"govern-{name}.json").read_text(encoding="utf-8"))
    cert = govern.get("cert_v2") or {}
    print(f"{name}: policy_sha256={cert.get('policy_sha256')} passes={','.join(govern.get('enabled_passes') or [])}")
summary = {"schema_version": "agent-sandbox-demo-v1", "decision": "pass",
           "budget": budget, "bomb_fuel": bomb_fuel}
(out / "summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8", newline="\n")
PY

echo
echo "run_demo_ci: pass"
