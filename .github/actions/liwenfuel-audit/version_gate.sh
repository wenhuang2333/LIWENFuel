#!/bin/sh
# Replay a published version-vector-pack-v1 on the candidate CLI and compare
# its observations with a version-replay-record-v1 baseline.
#
# Exit: 0 all probes agree; 1 at least one divergence; 2 malformed input,
# missing file or unusable CLI. The baseline and pack are read-only.
set -eu

usage() {
  echo "usage: version_gate.sh --baseline FILE --pack FILE --out-dir DIR --cli FILE [--root DIR]" >&2
}

baseline=""
pack=""
out_dir=""
cli=""
root="."
while [ "$#" -gt 0 ]; do
  case "$1" in
    --baseline) [ "$#" -ge 2 ] || { usage; exit 2; }; baseline=$2; shift 2 ;;
    --pack) [ "$#" -ge 2 ] || { usage; exit 2; }; pack=$2; shift 2 ;;
    --out-dir) [ "$#" -ge 2 ] || { usage; exit 2; }; out_dir=$2; shift 2 ;;
    --cli) [ "$#" -ge 2 ] || { usage; exit 2; }; cli=$2; shift 2 ;;
    --root) [ "$#" -ge 2 ] || { usage; exit 2; }; root=$2; shift 2 ;;
    *) usage; exit 2 ;;
  esac
done
if [ -z "$baseline" ] || [ -z "$pack" ] || [ -z "$out_dir" ] || [ -z "$cli" ]; then
  usage
  exit 2
fi
if [ ! -f "$baseline" ]; then
  echo "version_gate: baseline not found: $baseline" >&2
  exit 2
fi
if [ ! -f "$pack" ]; then
  echo "version_gate: vector pack not found: $pack" >&2
  exit 2
fi
if [ ! -x "$cli" ]; then
  echo "version_gate: CLI is not executable: $cli" >&2
  exit 2
fi

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir -p "$out_dir"
python3 -B "$script_dir/../../../script/version_replay.py" compare \
  --cli "$cli" \
  --pack "$pack" \
  --baseline "$baseline" \
  --root "$root" \
  --out "$out_dir/version-replay.json"
