#!/bin/sh
# Enforce a proof-gate policy after a passing audit (long-term plan §6.2).
#
# The audit summary supplies the metered module, so a coverage proof must bind
# to the exact artifact the audit instrumented and verified. The script exits
# non-zero for every non-admitted outcome; it never turns a missing or
# unreadable proof into a pass.
set -eu

usage() {
  cat >&2 <<'EOF'
usage: proof_gate.sh --policy FILE --proof FILE --module FILE --cli FILE --out-dir DIR [--metered FILE | --audit-summary FILE] [--require-rule RULE] [--require-profile PROFILE] [--require-proof-format FORMAT] [--require-verification-level LEVEL]
  --policy                    proof-gate-policy-v1 JSON
  --proof                     Coverage or Bound proof JSON
  --module                    original Wasm module bound by the proof
  --cli                       LIWENFuel CLI that provides proof-gate
  --out-dir                   directory for proof-gate.json and command diagnostics
  --metered                   metered module for a coverage proof
  --audit-summary             passing audit-v1 summary; the metered module is read from it
  --require-rule              admitted proof must declare this rule_id, or rule_id:rule_sha256
  --require-profile           admitted proof must declare this support_profile
  --require-proof-format      admitted proof must use this format, such as coverage-v1
  --require-verification-level  admitted proof must reach this verification level:
                              original-bound, conditional-bound or unconditional-bound
EOF
}

fail() {
  echo "proof-gate: $*" >&2
  exit 2
}

POLICY=""
PROOF=""
MODULE=""
CLI=""
OUT_DIR=""
METERED=""
AUDIT_SUMMARY=""
REQUIRE_RULE=""
REQUIRE_PROFILE=""
REQUIRE_FORMAT=""
REQUIRE_LEVEL=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --policy)
      [ "$#" -ge 2 ] || fail "missing value for --policy"
      POLICY=$2
      shift 2
      ;;
    --proof)
      [ "$#" -ge 2 ] || fail "missing value for --proof"
      PROOF=$2
      shift 2
      ;;
    --module)
      [ "$#" -ge 2 ] || fail "missing value for --module"
      MODULE=$2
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
    --metered)
      [ "$#" -ge 2 ] || fail "missing value for --metered"
      METERED=$2
      shift 2
      ;;
    --audit-summary)
      [ "$#" -ge 2 ] || fail "missing value for --audit-summary"
      AUDIT_SUMMARY=$2
      shift 2
      ;;
    --require-rule)
      [ "$#" -ge 2 ] || fail "missing value for --require-rule"
      [ -n "$2" ] || fail "empty value for --require-rule"
      REQUIRE_RULE=$2
      shift 2
      ;;
    --require-profile)
      [ "$#" -ge 2 ] || fail "missing value for --require-profile"
      [ -n "$2" ] || fail "empty value for --require-profile"
      REQUIRE_PROFILE=$2
      shift 2
      ;;
    --require-proof-format)
      [ "$#" -ge 2 ] || fail "missing value for --require-proof-format"
      [ -n "$2" ] || fail "empty value for --require-proof-format"
      REQUIRE_FORMAT=$2
      shift 2
      ;;
    --require-verification-level)
      [ "$#" -ge 2 ] || fail "missing value for --require-verification-level"
      [ -n "$2" ] || fail "empty value for --require-verification-level"
      REQUIRE_LEVEL=$2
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

[ -n "$POLICY" ] || { usage; fail "missing --policy"; }
[ -n "$PROOF" ] || { usage; fail "missing --proof"; }
[ -n "$MODULE" ] || { usage; fail "missing --module"; }
[ -n "$CLI" ] || { usage; fail "missing --cli"; }
[ -n "$OUT_DIR" ] || { usage; fail "missing --out-dir"; }

[ -f "$POLICY" ] || fail "policy file not found: $POLICY"
[ -f "$PROOF" ] || fail "proof file not found: $PROOF"
[ -f "$MODULE" ] || fail "original module not found: $MODULE"
[ -x "$CLI" ] || fail "CLI is not executable: $CLI"

if [ -n "$METERED" ] && [ -n "$AUDIT_SUMMARY" ]; then
  fail "--metered and --audit-summary are mutually exclusive"
fi

if [ -n "$AUDIT_SUMMARY" ]; then
  [ -f "$AUDIT_SUMMARY" ] || fail "audit summary not found: $AUDIT_SUMMARY"
  METERED=$(python3 - "$AUDIT_SUMMARY" <<'PY'
import json
import sys
from pathlib import Path

summary = Path(sys.argv[1])
if summary.is_symlink() or not summary.is_file():
    print("proof-gate: audit summary must be a regular file", file=sys.stderr)
    raise SystemExit(2)
try:
    document = json.loads(summary.read_text(encoding="utf-8"))
except (OSError, UnicodeError, json.JSONDecodeError) as error:
    print(f"proof-gate: cannot read audit summary: {error}", file=sys.stderr)
    raise SystemExit(2)
if (
    not isinstance(document, dict)
    or document.get("schema_version") != "audit-v1"
    or document.get("decision") != "pass"
):
    print("proof-gate: audit summary is not a passing audit-v1 report", file=sys.stderr)
    raise SystemExit(2)
artifacts = document.get("artifacts")
if not isinstance(artifacts, dict) or not isinstance(artifacts.get("metered_module"), str):
    print("proof-gate: audit summary has no metered module", file=sys.stderr)
    raise SystemExit(2)
base_dir = summary.resolve().parent
rel_metered = Path(artifacts["metered_module"])
if rel_metered.is_absolute():
    print("proof-gate: audit summary metered module must be relative", file=sys.stderr)
    raise SystemExit(2)
metered = (base_dir / rel_metered).resolve()
try:
    metered.relative_to(base_dir)
except ValueError:
    print("proof-gate: audit summary metered module escapes summary directory", file=sys.stderr)
    raise SystemExit(2)
if metered.is_symlink() or not metered.is_file():
    print(f"proof-gate: audit summary names a missing regular metered module: {metered}", file=sys.stderr)
    raise SystemExit(2)
print(metered)
PY
) || fail "audit summary does not provide the metered module"
fi

if ! "$CLI" --help 2>&1 | grep -q "proof-gate"; then
  echo "proof-gate: the selected CLI does not provide proof-gate; supply cli-path with a candidate build" >&2
  exit 1
fi

mkdir -p "$OUT_DIR"
OUT_DIR=$(cd "$OUT_DIR" && pwd)
REPORT="$OUT_DIR/proof-gate.json"
STDOUT="$OUT_DIR/proof-gate.stdout"
STDERR="$OUT_DIR/proof-gate.stderr"
rm -f "$REPORT" "$STDOUT" "$STDERR"

set +e
if [ -n "$METERED" ]; then
  "$CLI" proof-gate "$POLICY" "$PROOF" "$MODULE" "$METERED" --json -o "$REPORT" >"$STDOUT" 2>"$STDERR"
else
  "$CLI" proof-gate "$POLICY" "$PROOF" "$MODULE" --json -o "$REPORT" >"$STDOUT" 2>"$STDERR"
fi
RC=$?
set -e

if [ "$RC" -ne 0 ]; then
  [ -s "$STDERR" ] && cat "$STDERR"
  [ -s "$STDOUT" ] && cat "$STDOUT"
  if [ -s "$REPORT" ]; then
    echo "proof-gate: rejected with exit $RC; report: $REPORT" >&2
    cat "$REPORT"
  else
    echo "proof-gate: the CLI did not produce a gate report (exit $RC)" >&2
  fi
  exit "$RC"
fi

if ! python3 - "$REPORT" "$POLICY" "$PROOF" "$REQUIRE_RULE" "$REQUIRE_PROFILE" "$REQUIRE_FORMAT" "$REQUIRE_LEVEL" <<'PY'
import hashlib
import json
import re
import sys
from pathlib import Path

report_path = Path(sys.argv[1])
policy_path = Path(sys.argv[2])
proof_path = Path(sys.argv[3])
required_rule = sys.argv[4]
required_profile = sys.argv[5]
required_format = sys.argv[6]
required_level = sys.argv[7]


def fail(message):
    print(f"proof-gate: admitted report failed verification: {message}", file=sys.stderr)
    raise SystemExit(2)


try:
    report = json.loads(report_path.read_text(encoding="utf-8"))
    policy = json.loads(policy_path.read_text(encoding="utf-8"))
    proof = json.loads(proof_path.read_text(encoding="utf-8"))
    policy_sha256 = hashlib.sha256(policy_path.read_bytes()).hexdigest()
except (OSError, UnicodeError, json.JSONDecodeError) as error:
    fail(f"cannot read input: {error}")

if not isinstance(report, dict) or report.get("schema_version") != "proof-gate-report-v1":
    fail("unsupported report schema")
if not isinstance(policy, dict) or policy.get("schema_version") != "proof-gate-policy-v1":
    fail("unsupported policy schema")
if not isinstance(proof, dict) or proof.get("schema_version") != "liwenfuel-proof-v1":
    fail("unsupported proof schema")

proposition = report.get("proposition")
if proposition != policy.get("proposition") or proposition != proof.get("proposition"):
    fail("proposition differs between policy, proof and report")
format_name = report.get("format")
if format_name != proof.get("format"):
    fail("format differs between proof and report")
accepted = policy.get("accepted_formats")
if not isinstance(accepted, list) or format_name not in accepted:
    fail("report format is not accepted by the policy")
if report.get("decision") != "admitted":
    fail("decision is not admitted")
if report.get("check_result") != "verified":
    fail("check result is not verified")
if report.get("policy_sha256") != policy_sha256:
    fail("report policy_sha256 does not match the policy bytes")
if report.get("proof_sha256") != proof.get("proof_sha256"):
    fail("report proof_sha256 does not match the proof declaration")

checks = report.get("checks")
if not isinstance(checks, list):
    fail("checks are not a list")
statuses = {}
for check in checks:
    if not isinstance(check, dict) or not isinstance(check.get("id"), str):
        fail("check entry is malformed")
    statuses[check["id"]] = check.get("status")
if set(statuses) != {"PG-401", "PG-402", "PG-403"}:
    fail("gate checks are incomplete")
if any(status != "pass" for status in statuses.values()):
    fail("a gate check did not pass")
if report.get("mismatches") != []:
    fail("report contains identity mismatches")

artifact = report.get("artifact")
if not isinstance(artifact, dict):
    fail("artifact is missing")
identities = policy.get("required_identities")
if not isinstance(identities, dict):
    fail("policy required_identities is missing")
for key, expected in identities.items():
    if artifact.get(key) != expected:
        fail(f"artifact field {key} does not match the policy")
if proposition == "coverage":
    for key in ("enforcement", "policy", "emit"):
        if artifact.get(key) != identities.get(key):
            fail(f"artifact field {key} does not match the policy")
else:
    for key in ("enforcement", "policy", "emit"):
        if artifact.get(key) is not None:
            fail(f"bound artifact field {key} must be null")

if required_rule:
    match = re.fullmatch(r"([0-9a-f]{16})(?::([0-9a-f]{64}))?", required_rule)
    if match is None:
        fail(
            "required rule must be <16-hex rule_id> or "
            "<16-hex rule_id>:<64-hex rule_sha256>"
        )
    if artifact.get("rule_id") != match.group(1):
        fail(
            f"required rule_id {match.group(1)} does not match "
            f"admitted artifact rule_id {artifact.get('rule_id')}"
        )
    if match.group(2) is not None and artifact.get("rule_sha256") != match.group(2):
        fail(
            f"required rule_sha256 {match.group(2)} does not match "
            f"admitted artifact rule_sha256 {artifact.get('rule_sha256')}"
        )
if required_profile and artifact.get("support_profile") != required_profile:
    fail(
        f"required support_profile {required_profile} does not match "
        f"admitted artifact support_profile {artifact.get('support_profile')}"
    )
if required_format and format_name != required_format:
    fail(
        f"required proof format {required_format} does not match "
        f"admitted format {format_name}"
    )
if required_level:
    if required_level not in (
        "original-bound",
        "conditional-bound",
        "unconditional-bound",
    ):
        fail(
            "required verification level must be original-bound, "
            "conditional-bound or unconditional-bound"
        )
    if proposition == "coverage":
        admitted_level = "original-bound"
    else:
        claim = proof.get("claim")
        if not isinstance(claim, dict):
            fail("bound proof has no claim")
        admitted_level = claim.get("verification_level")
    if admitted_level != required_level:
        fail(
            f"required verification level {required_level} does not match "
            f"admitted verification level {admitted_level}"
        )

proof_checks = report.get("proof_checks")
if not isinstance(proof_checks, list) or not proof_checks or not all(isinstance(item, str) for item in proof_checks):
    fail("independent proof checks are missing")
if not isinstance(report.get("assumptions"), dict):
    fail("checker assumptions are missing")

print(
    "proof-gate: admitted (" + format_name + ") "
    "policy_sha256=" + policy_sha256 + " "
    "proof_sha256=" + report["proof_sha256"]
)
PY
then
  [ -s "$REPORT" ] && cat "$REPORT"
  exit 2
fi
