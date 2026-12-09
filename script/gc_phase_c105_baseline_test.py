"""Verify the frozen GC Phase B precharge-checkpoint baseline.

The baseline records `gc-precharge-plan` over both real artifacts: probe
32 precharge / 4 deferred, corpus 39 / 5, with `precharge-total null`,
`runtime_operand=length`, `zero_length=charge-base`,
`overflow=checked-i64`, and `trap_order=precharge-then-trap`. It also
checks that the plan's cost fields agree with `gc-cost-sites`.

Usage: python3 script/gc_phase_c105_baseline_test.py [--cli PATH]
       [--wasm-tools PATH] [--evidence PATH]
Exit: 0 all values match; 1 mismatch; 77 dependency missing.
"""
import argparse
import collections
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
CORPUS_SHA256 = "6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f"
PROBE_PLAN_SHA = "abeacd0a079c702dbd31d4fc2bfd0c319fe883c830de5c88fe3adadf120ab158"
CORPUS_PLAN_SHA = "c075f3ba20c3f9b176d00f768d3ab592b635c3155d0515a7bcc0f0d990cbd1fa"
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


def by_site(report):
    return {(s["body_index"], s["offset"], s["subopcode"]): s
            for s in report["sites"]}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    parser.add_argument(
        "--evidence", default=str(ROOT / "docs/evidence/gc_phase_c105_baseline.txt")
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

    for label, module, expected_sha, expected_counts in (
        ("probe", PROBE, PROBE_PLAN_SHA, (36, 32, 4)),
        ("corpus", CORPUS, CORPUS_PLAN_SHA, (44, 39, 5)),
    ):
        plan = json_command(cli, "gc-precharge-plan", module, "--json")
        if plan is None:
            failures.append(f"{label} precharge plan could not be read")
            continue
        if plan.get("status") != "precharge-deferred":
            failures.append(f"{label} status changed")
        counts = (plan.get("instruction_count"), plan.get("precharge_sites"),
                  plan.get("runtime_sites"))
        if counts != expected_counts:
            failures.append(f"{label} counts changed: {counts}")
        if plan.get("precharge_total") is not None:
            failures.append(f"{label} precharge total is not null")
        if plan.get("plan_sha256") != expected_sha:
            failures.append(f"{label} plan digest changed")
        runtime = [s for s in plan.get("sites", [])
                   if s.get("checkpoint") == "runtime-precharge"]
        if any(s.get("runtime_operand") != "length" for s in runtime):
            failures.append(f"{label} runtime operand changed")
        if any(s.get("zero_length") != "charge-base"
               or s.get("overflow") != "checked-i64"
               or s.get("trap_order") != "precharge-then-trap" for s in runtime):
            failures.append(f"{label} runtime rule semantics changed")
        sites = json_command(cli, "gc-cost-sites", module, "--json")
        if sites is None:
            failures.append(f"{label} cost sites could not be read")
            continue
        left, right = by_site(sites), by_site(plan)
        if set(left) != set(right):
            failures.append(f"{label} site sets differ")
            continue
        if any((left[key]["cost"], left[key]["base"], left[key]["per_unit"])
               != (right[key]["cost"], right[key]["base"], right[key]["per_unit"])
               for key in left):
            failures.append(f"{label} plan cost fields disagree with gc-cost-sites")

    rc, _, _ = run(cli, "gc-precharge-plan", PROBE, "--profile", "gc-restricted-1")
    if rc != 1:
        failures.append(f"v1 profile was not refused: exit={rc}")

    contract = record.get("contract", "")
    if contract != "gc_phase_c105_test 98/98 cases passed":
        failures.append(f"contract line changed: {contract!r}")
    external = record.get("external", "")
    if external != "wasm-tools validate 11/11 modules accepted":
        failures.append(f"external line changed: {external!r}")
    if "precharge-deferred" not in record.get("precharge-plan", ""):
        failures.append("precharge-plan record line missing")
    if not record.get("cost-v2-sha256"):
        failures.append("cost-v2 identity missing")

    if failures:
        print(f"gc-phase-c105-baseline: {len(failures)} failure(s)")
        for item in failures:
            print(f"  FAIL {item}")
        return 1
    print(f"gc-phase-c105-baseline: ok ({files} files, digest {digest[:12]}..., "
          f"contract 98/98, external 11/11, plan {PROBE_PLAN_SHA[:12]}...)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
