#!/usr/bin/env python3
"""Verify the frozen Phase B baseline identity without running mutations.

The baseline evidence file records the source digest, the CLI cost/spec
self-identity digest, wasm-tools version, and smith config hash. This script
recomputes each value from the current tree and compares it with the record.
The native executable hash is recorded for the measured build but is not a
condition: native linkage makes it vary between clean builds of the same
source. A mismatch in a recorded identity means the baseline is stale and
must be re-frozen, not silently reused.

Usage: python3 script/gc_phase_b_baseline_test.py [--cli PATH]
       [--wasm-tools PATH] [--evidence PATH]
Exit: 0 all identity values match; 1 mismatch; 77 dependency missing.
"""

import argparse
import hashlib
import os
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PATTERNS = (
    "src/wasm/*.mbt",
    "src/gcprofile/*.mbt",
    "src/proof/*.mbt",
    "cmd/liwenfuel/gc_*.mbt",
    "docs/schema/gc-*.schema.json",
    "docs/vectors/gc/*",
    "script/gc_*.py",
)
SMITH_CONFIG = ROOT / "docs/vectors/gc/smith-gc-config-v1.json"


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def source_digest():
    files = sorted(
        {p.as_posix() for pattern in PATTERNS for p in ROOT.glob(pattern)},
    )
    payload = "".join(
        f"{relative}\0{sha256(ROOT / relative)}\n" for relative in files
    )
    return len(files), hashlib.sha256(payload.encode()).hexdigest()


def read_evidence(path):
    record = {}
    for line in path.read_text().splitlines():
        if ": " in line and not line.startswith(" "):
            key, value = line.split(": ", 1)
            record[key] = value.strip()
    return record


def wasm_tools_version(binary):
    proc = subprocess.run(
        [binary, "--version"], capture_output=True, text=True, check=False
    )
    tokens = (proc.stdout or proc.stderr).strip().split()
    return tokens[-1] if proc.returncode == 0 and tokens else None


def cli_self_identity(binary):
    first = subprocess.run(
        [binary, "cost-table"], capture_output=True, check=False
    )
    second = subprocess.run([binary, "spec"], capture_output=True, check=False)
    if first.returncode != 0 or second.returncode != 0:
        return None
    return hashlib.sha256(first.stdout + second.stdout).hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(
            ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
        ),
    )
    parser.add_argument(
        "--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools")
    )
    parser.add_argument(
        "--evidence", default=str(ROOT / "docs/evidence/gc_phase_b_baseline.txt")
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
        failures.append(
            f"source file count: expected {record.get('source-files')}, got {files}"
        )
    if digest != record.get("source-digest-sha256"):
        failures.append(
            "source digest: expected "
            f"{record.get('source-digest-sha256')}, got {digest}"
        )
    self_identity = cli_self_identity(cli)
    if self_identity is None:
        failures.append("CLI self-identity could not be computed")
    elif self_identity != record.get("cli-self-identity-sha256"):
        failures.append(
            "CLI self-identity sha256 does not match the baseline record"
        )
    if SMITH_CONFIG.is_file():
        if sha256(SMITH_CONFIG) != record.get("smith-config-sha256"):
            failures.append("smith config sha256 does not match the baseline record")
    else:
        failures.append(f"smith config not found: {SMITH_CONFIG}")

    actual_version = wasm_tools_version(wasm_tools)
    expected_version = record.get("toolchain", "")
    expected_version = (
        expected_version.split("wasm-tools ", 1)[1].split()[0]
        if "wasm-tools " in expected_version
        else ""
    )
    if actual_version != expected_version:
        failures.append(
            f"wasm-tools version: expected {expected_version}, got {actual_version}"
        )

    for failure in failures:
        print(f"gc-phase-b-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-b-baseline: ok "
        f"({files} files, digest {digest[:12]}..., wasm-tools {actual_version})"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
