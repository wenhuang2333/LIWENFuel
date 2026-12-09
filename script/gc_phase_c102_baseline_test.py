"""Verify the frozen GC Phase B step-3 independent cost-site baseline.

The baseline evidence records the source digest, the CLI cost/spec
self-identity digest, the gc-cost-v2 identity, the real artifact sha256
and size, the second implementation's verdict and report digest, and the
record lines for the independent rebuild.

`gc-check-cost-sites` recomputes the site report without calling the first
derivation helpers. Probe verifies on 36 sites with digest bee58a93...;
rules, identities, and receipt readiness are unchanged.

Usage: python3 script/gc_phase_c102_baseline_test.py [--cli PATH]
       [--wasm-tools PATH] [--evidence PATH]
Exit: 0 all identity values match; 1 mismatch; 77 dependency missing.
"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PATTERNS = (
    "src/wasm/*.mbt",
    "src/gcprofile/*.mbt",
    "cmd/liwenfuel/gc_*.mbt",
    "cmd/liwenfuel/args.mbt",
    "cmd/liwenfuel/main.mbt",
    "docs/schema/gc-*.schema.json",
    "docs/vectors/gc/*",
    "script/gc_*.py",
    "script/schema_check.py",
    "script/check.sh",
)
PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
PROBE_SIZE = 4053
COST_V2_SHA256 = "50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0"
PROBE_REPORT_SHA = "bee58a935e86c1be6428c76a27ef79411ecbab3cd75bf398f44ac15db35e8298"


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def source_digest():
    entries = []
    seen = {}
    for pattern in PATTERNS:
        for path in ROOT.glob(pattern):
            if path.is_file():
                rel = path.relative_to(ROOT).as_posix()
                if rel in seen:
                    continue
                seen[rel] = True
                entries.append((rel, hashlib.sha256(path.read_bytes()).hexdigest()))
    entries.sort()
    payload = "".join(f"{rel}\0{digest}\n" for rel, digest in entries)
    return len(entries), hashlib.sha256(payload.encode()).hexdigest()


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def json_command(cli, *argv):
    rc, out, _ = run(cli, *argv)
    if rc != 0 or not out.strip():
        return None
    try:
        return json.loads(out)
    except json.JSONDecodeError:
        return None


def cli_self_identity(cli):
    a = run(cli, "cost-table")
    b = run(cli, "spec")
    if a[0] != 0 or b[0] != 0:
        return None
    return hashlib.sha256(a[1].encode() + b[1].encode()).hexdigest()


def read_evidence(path):
    record = {}
    for line in path.read_text().splitlines():
        if line.startswith("gate:"):
            continue
        if ":" in line:
            key, value = line.split(":", 1)
            record[key.strip()] = value.strip()
    return record


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    parser.add_argument(
        "--evidence", default=str(ROOT / "docs/evidence/gc_phase_c102_baseline.txt")
    )
    args = parser.parse_args()

    evidence_path = Path(args.evidence).resolve()
    if not evidence_path.is_file():
        raise SystemExit(f"baseline evidence not found: {evidence_path}")
    record = read_evidence(evidence_path)
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        return 77
    wasm_tools = shutil.which(args.wasm_tools) or args.wasm_tools
    if not wasm_tools or not Path(wasm_tools).is_file():
        return 77

    failures = []
    files, digest = source_digest()
    if files != int(record.get("source-files", "-1")):
        failures.append(f"source file count: expected {record.get('source-files')}, got {files}")
    if digest != record.get("source-digest-sha256"):
        failures.append(f"source digest: expected {record.get('source-digest-sha256')}, got {digest}")

    self_identity = cli_self_identity(cli)
    if self_identity is None:
        failures.append("CLI self-identity could not be computed")
    elif self_identity != record.get("cli-self-identity-sha256"):
        failures.append("CLI self-identity sha256 does not match the baseline record")

    cost_v2 = json_command(cli, "gc-cost", "--profile", "gc-restricted-2", "--json")
    if cost_v2 is None:
        failures.append("gc-cost-v2 model could not be read")
    else:
        if cost_v2.get("model_sha256") != record.get("cost-v2-sha256"):
            failures.append("gc-cost-v2 model sha256 mismatch")
        if cost_v2.get("status") != "defined-decode":
            failures.append("gc-cost-v2 status is not defined-decode")
        if cost_v2.get("receipt_ready_rules") != 0:
            failures.append("gc-cost-v2 has a receipt-ready rule")

    if sha256(PROBE) != PROBE_SHA256:
        failures.append("probe sha256 changed")
    if PROBE.stat().st_size != PROBE_SIZE:
        failures.append("probe size changed")
    verdict = subprocess.run(
        [wasm_tools, "validate", str(PROBE)], capture_output=True, text=True,
        check=False,
    )
    if verdict.returncode != 0:
        failures.append(f"probe: wasm-tools rejected ({verdict.stderr.strip()[:100]})")

    check = json_command(cli, "gc-check-cost-sites", PROBE, "--json")
    if check is None:
        failures.append("probe check report could not be read")
    else:
        if check.get("status") != "verified":
            failures.append("probe check status changed")
        if check.get("mismatches") != []:
            failures.append("probe check has mismatches")
        if check.get("module_sha256") != record.get("probe-sha256"):
            failures.append("probe check module sha256 mismatch")
        if check.get("expected_report_sha256") != record.get("probe-report-sha256"):
            failures.append("probe expected report sha256 mismatch")
        if check.get("actual_report_sha256") != record.get("probe-report-sha256"):
            failures.append("probe actual report sha256 mismatch")
        if check.get("expected_sites") != 36:
            failures.append("probe expected site count changed")
        if check.get("actual_sites") != 36:
            failures.append("probe actual site count changed")
        if check.get("expected_report_sha256") != PROBE_REPORT_SHA:
            failures.append("probe report digest moved")

    contract = record.get("contract", "")
    if contract != "gc_phase_c102_test 75/75 cases passed":
        failures.append(f"contract line changed: {contract!r}")
    external = record.get("external", "")
    if external != "wasm-tools validate 10/10 modules accepted":
        failures.append(f"external line changed: {external!r}")
    if "verified" not in record.get("second-implementation", ""):
        failures.append("second-implementation record line missing")
    if not record.get("cost-v2-sha256"):
        failures.append("cost-v2 identity missing")

    if failures:
        print(f"gc-phase-c102-baseline: {len(failures)} failure(s)")
        for item in failures:
            print(f"  FAIL {item}")
        return 1
    print(f"gc-phase-c102-baseline: ok ({files} files, digest {digest[:12]}..., "
          f"contract 75/75, external 10/10, report {PROBE_REPORT_SHA[:12]}...)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
