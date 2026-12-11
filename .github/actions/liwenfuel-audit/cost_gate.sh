#!/bin/sh
# Replay a published cost-baseline-v1 on the candidate CLI.
#
# The baseline records the rule identity, fuel declaration, dynamic formulas
# and per-opcode cost table of cost-v1. The candidate CLI must reproduce every
# declared value through `spec --json` and `cost-table --json`.
#
# Exit: 0 baseline matches; 1 drift or unreadable baseline; 2 missing or
# unusable arguments. The baseline is read-only; only the text report is
# written.
set -eu

usage() {
  echo "usage: cost_gate.sh --baseline FILE --out-dir DIR --cli FILE" >&2
}

baseline=""
out_dir=""
cli=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --baseline) [ "$#" -ge 2 ] || { usage; exit 2; }; baseline=$2; shift 2 ;;
    --out-dir) [ "$#" -ge 2 ] || { usage; exit 2; }; out_dir=$2; shift 2 ;;
    --cli) [ "$#" -ge 2 ] || { usage; exit 2; }; cli=$2; shift 2 ;;
    *) usage; exit 2 ;;
  esac
done
if [ -z "$baseline" ] || [ -z "$out_dir" ] || [ -z "$cli" ]; then
  usage
  exit 2
fi
if [ ! -f "$baseline" ]; then
  echo "cost_gate: baseline not found: $baseline" >&2
  exit 2
fi
if [ ! -x "$cli" ]; then
  echo "cost_gate: CLI is not executable: $cli" >&2
  exit 2
fi
if ! "$cli" --version >/dev/null 2>&1; then
  echo "cost_gate: CLI is not usable: $cli" >&2
  exit 2
fi

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$out_dir"
report="$out_dir/cost-baseline.txt"
set +e
python3 -B "$script_dir/../../../script/cost_baseline_test.py" \
  --cli "$cli" \
  --baseline "$baseline" > "$report" 2>&1
rc=$?
set -e
cat "$report"
exit "$rc"
