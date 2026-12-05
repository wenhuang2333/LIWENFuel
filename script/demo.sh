#!/bin/sh
# Run the five review demos in order and stop at the first failure.
# Evidence is captured by script/check.sh into docs/evidence/demos.txt.
set -eu
cd "$(dirname "$0")/.."
for d in demo/01-instrument-verify.sh demo/02-tamper-detect.sh \
         demo/03-conditional-bound.sh demo/04-multiruntime.sh \
         demo/05-ci-action.sh; do
  echo "######## $d"
  sh "$d"
  [ "$d" = "demo/05-ci-action.sh" ] || echo
done
