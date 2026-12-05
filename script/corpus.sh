#!/bin/sh
# Reproducible MWCBS audit: source-pinned assets, seven dimensions, and a
# runtime/adapter/observation-stage matrix. Only the four path-pinned LF-E002
# rejections are accepted; every other failure fails this script.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT"

BIN="${LIWENFUEL_BIN:-_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"
if [ ! -x "$BIN" ]; then
  echo "corpus: missing executable $BIN (build cmd/liwenfuel first)" >&2
  exit 1
fi

# Arguments and environment variables are parsed by corpus_report.py. In
# particular, --out/LIWENFUEL_CORPUS_REPORT selects the JSON report and its
# sibling Markdown file; all build products live in an auto-cleaned temp dir.
exec "${PYTHON:-python3}" script/corpus_report.py "$@"
