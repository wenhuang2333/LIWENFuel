#!/bin/sh
# Run the seven review demos in order and stop at the first failure.
# Evidence is captured by script/check.sh into _build/evidence/demos.txt.
set -eu
cd "$(dirname "$0")/.."
for d in demo/01-instrument-verify.sh demo/02-tamper-detect.sh \
         demo/03-conditional-bound.sh demo/04-multiruntime.sh \
         demo/05-ci-action.sh demo/06-gc-bound-receipt.sh \
         demo/07-component-graph.sh; do
  echo "######## $d"
  sh "$d"
  [ "$d" = "demo/05-ci-action.sh" ] || echo
done
