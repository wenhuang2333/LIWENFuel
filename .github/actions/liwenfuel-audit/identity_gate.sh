#!/bin/sh
# Enforce identity compatibility against a published vector (long-term plan §6.2).
#
# The vector is a reference, not a policy override: check-identity recomputes
# its canonical digest and compares every identity, format and adapter with the
# current build. The wrapper archives only a compatible report and exits the
# checker's status for every other outcome.
set -eu

usage() {
  cat >&2 <<'EOF'
usage: identity_gate.sh --vector FILE --cli FILE --out-dir DIR
  --vector   published identity-manifest-v1 JSON
  --cli      LIWENFuel CLI that provides check-identity
  --out-dir  directory for identity-compat.json and command diagnostics
EOF
}

fail() {
  echo "identity-gate: $*" >&2
  exit 2
}

VECTOR=""
CLI=""
OUT_DIR=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --vector)
      [ "$#" -ge 2 ] || fail "missing value for --vector"
      VECTOR=$2
      shift 2
      ;;
    --cli)
      [ "$#" -ge 2 ] || fail "missing value for --cli"
      CLI=$2
      shift 2
      ;;
    --out-dir)
      [ "$#" -ge 2 ] || fail "missing value for --out-dir"
      OUT_DIR=$2
      shift 2
      ;;
    --)
      shift
      break
      ;;
    *)
      usage
      fail "unknown argument '$1'"
      ;;
  esac
done

[ -n "$VECTOR" ] || { usage; fail "missing --vector"; }
[ -n "$CLI" ] || { usage; fail "missing --cli"; }
[ -n "$OUT_DIR" ] || { usage; fail "missing --out-dir"; }

[ -f "$VECTOR" ] || fail "identity vector not found: $VECTOR"
[ -x "$CLI" ] || fail "CLI is not executable: $CLI"

if ! "$CLI" --help 2>&1 | grep -q "check-identity"; then
  echo "identity-gate: the selected CLI does not provide check-identity; supply cli-path with a candidate build" >&2
  exit 1
fi

mkdir -p "$OUT_DIR"
OUT_DIR=$(cd "$OUT_DIR" && pwd)
REPORT="$OUT_DIR/identity-compat.json"
STDOUT="$OUT_DIR/identity-compat.stdout"
STDERR="$OUT_DIR/identity-compat.stderr"
rm -f "$REPORT" "$STDOUT" "$STDERR"

set +e
"$CLI" check-identity "$VECTOR" --json -o "$REPORT" >"$STDOUT" 2>"$STDERR"
RC=$?
set -e

if [ "$RC" -ne 0 ]; then
  [ -s "$STDERR" ] && cat "$STDERR"
  [ -s "$STDOUT" ] && cat "$STDOUT"
  if [ -s "$REPORT" ]; then
    echo "identity-gate: rejected with exit $RC; report: $REPORT" >&2
    cat "$REPORT"
  else
    echo "identity-gate: the CLI did not produce a compatibility report (exit $RC)" >&2
  fi
  exit "$RC"
fi

if ! python3 - "$REPORT" "$VECTOR" <<'PY'
import json
import re
import sys
from pathlib import Path

report_path = Path(sys.argv[1])
vector_path = Path(sys.argv[2])
sha256 = re.compile(r"[0-9a-f]{64}")


def fail(message):
    print(f"identity-gate: compatible report is inconsistent: {message}", file=sys.stderr)
    raise SystemExit(2)


try:
    report = json.loads(report_path.read_text(encoding="utf-8"))
    vector = json.loads(vector_path.read_text(encoding="utf-8"))
except (OSError, UnicodeError, json.JSONDecodeError) as error:
    fail(f"cannot read input: {error}")

if not isinstance(report, dict) or report.get("schema_version") != "identity-compat-v1":
    fail("unsupported compat report schema")
if report.get("status") != "compatible":
    fail("status is not compatible")
for key in ("incompatible_entries", "incompatible_formats", "incompatible_adapters"):
    if report.get(key) != 0:
        fail(f"{key} is not zero")
if report.get("reference_manifest_sha256") != vector.get("manifest_sha256"):
    fail("reference digest does not match the vector declaration")
if not isinstance(report.get("current_manifest_sha256"), str) or not sha256.fullmatch(
    report["current_manifest_sha256"]
):
    fail("current manifest digest is missing or invalid")
if not isinstance(report.get("reference_manifest_sha256"), str) or not sha256.fullmatch(
    report["reference_manifest_sha256"]
):
    fail("reference manifest digest is missing or invalid")

allowed_entry = {"added"}
allowed_format = {"added"}
allowed_adapter = {"added"}


def changes(entry, allowed, label):
    if not isinstance(entry, dict) or not isinstance(entry.get("changes"), list):
        fail(f"{label} entry is malformed")
    for change in entry["changes"]:
        if change not in allowed:
            fail(f"{label} entry reports incompatible change {change}")


entries = report.get("entries")
if not isinstance(entries, list):
    fail("identity entries are missing")
for entry in entries:
    changes(entry, allowed_entry, "identity")

formats = report.get("formats")
if not isinstance(formats, list):
    fail("format entries are missing")
for entry in formats:
    changes(entry, allowed_format, "format")

adapters = report.get("adapters")
if not isinstance(adapters, list):
    fail("adapter entries are missing")
for entry in adapters:
    changes(entry, allowed_adapter, "adapter")
    if not isinstance(entry.get("changed_capabilities"), list) or entry["changed_capabilities"]:
        fail("compatible adapter entry carries capability changes")

print(
    "identity-compat: compatible "
    "reference_manifest_sha256=" + report["reference_manifest_sha256"] + " "
    "current_manifest_sha256=" + report["current_manifest_sha256"]
)
PY
then
  [ -s "$REPORT" ] && cat "$REPORT"
  exit 2
fi
