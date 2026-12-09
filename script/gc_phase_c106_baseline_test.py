"""Verify the frozen GC Phase B precharge-check baseline.

The baseline records `gc-check-precharge-plan` over both real artifacts:
probe and corpus verify with zero mismatches, and both the expected and
independently rebuilt plans carry the same digest as `gc-precharge-plan`.
It also pins the source digest, the CLI self-identity and two refusals.

Usage: python3 script/gc_phase_c106_baseline_test.py [--cli PATH]
       [--wasm-tools PATH] [--evidence PATH]
Exit: 0 all values match; 1 mismatch; 77 dependency missing.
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
    "examples/moonbit_gc/*.wasm",
    "examples/moonbit_gc/*/*.mbt",
    "examples/moonbit_gc/*/moon.pkg",
)
PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
CORPUS = ROOT / "examples/moonbit_gc/corpus.wasm"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
CORPUS_SHA256 = "6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f"
PROBE_PLAN_SHA = "abeacd0a079c702dbd31d4fc2bfd0c319fe883c830de5c88fe3adadf120ab158"
CORPUS_PLAN_SHA = "c075f3ba20c3f9b176d00f768d3ab592b635c3155d0515a7bcc0f0d990cbd1fa"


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
        "--evidence", default=str(ROOT / "docs/evidence/gc_phase_c106_baseline.txt")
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
    elif cost_v2.get("model_sha256") != record.get("cost-v2-sha256"):
        failures.append("gc-cost-v2 model sha256 mismatch")

    for name, path, sha in (("probe", PROBE, PROBE_SHA256),
                            ("corpus", CORPUS, CORPUS_SHA256)):
        if sha256(path) != sha:
            failures.append(f"{name} sha256 changed")
        verdict = subprocess.run([wasm_tools, "validate", str(path)],
                                 capture_output=True, text=True, check=False)
        if verdict.returncode != 0:
            failures.append(f"{name}: wasm-tools rejected")

    for label, module, plan_sha, sites in (
        ("probe", PROBE, PROBE_PLAN_SHA, 36),
        ("corpus", CORPUS, CORPUS_PLAN_SHA, 44),
    ):
        check = json_command(cli, "gc-check-precharge-plan", module, "--json")
        if check is None:
            failures.append(f"{label} precharge check could not be read")
            continue
        if check.get("status") != "verified":
            failures.append(f"{label} check status is {check.get('status')!r}")
        if check.get("mismatches") != []:
            failures.append(f"{label} check reported mismatches")
        if check.get("expected_sites") != sites or check.get("actual_sites") != sites:
            failures.append(f"{label} check site counts changed")
        for key in ("expected_plan_sha256", "actual_plan_sha256"):
            if check.get(key) != plan_sha:
                failures.append(f"{label} {key} changed")
        plan = json_command(cli, "gc-precharge-plan", module, "--json")
        if plan is None:
            failures.append(f"{label} precharge plan could not be read")
        elif plan.get("plan_sha256") != plan_sha:
            failures.append(f"{label} plan digest changed")

    for argv in (("gc-check-precharge-plan", PROBE, "--profile", "gc-restricted-1"),
                 ("gc-check-precharge-plan", CORPUS, "--profile", "gc-restricted-0")):
        rc, _, err = run(cli, *argv)
        if rc != 1:
            failures.append(f"{argv[-1]} was not refused: exit={rc}")

    contract = record.get("contract", "")
    if contract != "gc_phase_c106_test 84/84 cases passed":
        failures.append(f"contract line changed: {contract!r}")
    external = record.get("external", "")
    if external != "wasm-tools validate 11/11 modules accepted":
        failures.append(f"external line changed: {external!r}")
    if "verified" not in record.get("precharge-check", ""):
        failures.append("precharge-check record line missing")
    if record.get("source-files", "") == "":
        failures.append("source file count missing")

    if failures:
        print(f"gc-phase-c106-baseline: {len(failures)} failure(s)")
        for item in failures:
            print(f"  FAIL {item}")
        return 1
    print(f"gc-phase-c106-baseline: ok ({files} files, digest {digest[:12]}..., "
          f"contract 84/84, external 11/11, check {PROBE_PLAN_SHA[:12]}...)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
