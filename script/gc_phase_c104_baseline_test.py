"""Verify the frozen GC Phase B real-corpus baseline.

The baseline pins a second real MoonBit wasm-gc artifact (`corpus.wasm`, a
runtime-length `Array::make` and a nested struct) and records its admission,
closed-profile refusal, inventory, cost derivation, and published-report
binding. Re-running must reproduce the same bytes, counts, and digests.

Usage: python3 script/gc_phase_c104_baseline_test.py [--cli PATH]
       [--wasm-tools PATH] [--evidence PATH]
Exit: 0 all values match; 1 mismatch; 77 dependency missing.
"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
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
PROBE_REPORT_SHA = "bee58a935e86c1be6428c76a27ef79411ecbab3cd75bf398f44ac15db35e8298"
CORPUS_SHA256 = "6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f"
CORPUS_SIZE = 4439
CORPUS_REPORT_SHA = "c6c33d2d957297c7cb1481b1cc6917ed0a1fa48d766c1d77082d0ab67469419a"
COST_V2_SHA256 = "50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0"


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
        "--evidence", default=str(ROOT / "docs/evidence/gc_phase_c104_baseline.txt")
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

    for name, path, sha in (("probe", PROBE, PROBE_SHA256),
                            ("corpus", CORPUS, CORPUS_SHA256)):
        if sha256(path) != sha:
            failures.append(f"{name} sha256 changed")
        verdict = subprocess.run([wasm_tools, "validate", str(path)],
                                 capture_output=True, text=True, check=False)
        if verdict.returncode != 0:
            failures.append(f"{name}: wasm-tools rejected")
    if CORPUS.stat().st_size != CORPUS_SIZE:
        failures.append("corpus size changed")

    admit = json_command(cli, "gc-admit", CORPUS, "--profile", "gc-restricted-2", "--json")
    if admit is None or admit.get("status") != "accepted-decode":
        failures.append("corpus is not accepted-decode under gc-restricted-2")
    elif admit.get("module_sha256") != CORPUS_SHA256:
        failures.append("corpus admission module sha256 mismatch")

    for profile in ("gc-restricted-0", "gc-restricted-1"):
        rc, out, _ = run(cli, "gc-admit", CORPUS, "--profile", profile, "--json")
        if rc != 3:
            failures.append(f"corpus was not refused by {profile}: exit={rc}")
            continue
        verdict = json.loads(out)
        if verdict.get("offset") != 12 or verdict.get("code") != "LF-E002":
            failures.append(f"{profile} refusal changed")

    sites = json_command(cli, "gc-cost-sites", CORPUS, "--json")
    if sites is None:
        failures.append("corpus cost report could not be read")
    else:
        if (sites.get("gc_instruction_count"), sites.get("resolved_sites"),
                sites.get("unresolved_sites")) != (44, 39, 5):
            failures.append("corpus cost counts changed")
        if sites.get("total_cost") is not None:
            failures.append("corpus total cost is not null")
        if sites.get("report_sha256") != CORPUS_REPORT_SHA:
            failures.append("corpus report digest changed")

    work = Path(tempfile.mkdtemp(prefix="gc-c104-baseline-"))
    report_path = work / "corpus-report.json"
    rc, _, err = run(cli, "gc-cost-sites", CORPUS, "--json", "-o", str(report_path))
    if rc != 0 or not report_path.is_file():
        failures.append(f"corpus report publish failed: exit={rc} {err.strip()[:100]}")
        published = None
    else:
        published = json.loads(report_path.read_text())
    check = json_command(
        cli, "gc-check-cost-sites", CORPUS, "--report", str(report_path), "--json"
    )
    if check is None or check.get("status") != "verified" or check.get("mismatches") != []:
        failures.append("corpus report binding did not verify")
    elif check.get("expected_report_sha256") != CORPUS_REPORT_SHA:
        failures.append("corpus report binding digest mismatch")
    if published is not None:
        for site in published["sites"]:
            if site["cost"] is not None:
                site["cost"] += 1
                break
        tampered = work / "corpus-tampered.json"
        tampered.write_text(json.dumps(published))
        rc, _, _ = run(cli, "gc-check-cost-sites", CORPUS, "--report", str(tampered))
        if rc != 3:
            failures.append("tampered corpus report was not refused")

    probe_check = json_command(cli, "gc-check-cost-sites", PROBE, "--json")
    if probe_check is None or probe_check.get("actual_report_sha256") != PROBE_REPORT_SHA:
        failures.append("probe regression: report digest changed")

    contract = record.get("contract", "")
    if contract != "gc_phase_c104_test 54/54 cases passed":
        failures.append(f"contract line changed: {contract!r}")
    external = record.get("external", "")
    if external != "wasm-tools validate 2/2 modules accepted":
        failures.append(f"external line changed: {external!r}")
    if "44 GC instructions" not in record.get("real-corpus", ""):
        failures.append("real-corpus record line missing")
    if not record.get("cost-v2-sha256"):
        failures.append("cost-v2 identity missing")

    if failures:
        print(f"gc-phase-c104-baseline: {len(failures)} failure(s)")
        for item in failures:
            print(f"  FAIL {item}")
        return 1
    print(f"gc-phase-c104-baseline: ok ({files} files, digest {digest[:12]}..., "
          f"contract 54/54, external 2/2, corpus {CORPUS_REPORT_SHA[:12]}...)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
