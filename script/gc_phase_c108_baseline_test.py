"""Verify the frozen GC Phase B vector-pack baseline.

The baseline records the public `gc-restricted-2` vector pack: 11 cases,
718 replay checks, probe 32 precharge / 4 runtime and corpus 39 / 5, with
byte-exact erasure. It also pins the pack digest, layout, cost model, source
digest and CLI self-identity.

Usage: python3 script/gc_phase_c108_baseline_test.py [--cli PATH]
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
    "cmd/liwenfuel/v8_exec_embed.mbt",
    "docs/schema/gc-*.schema.json",
    "docs/vectors/gc/*",
    "script/gc_*.py",
    "script/schema_check.py",
    "script/check.sh",
    "script/v8_exec.mjs",
    "script/embed_v8_exec.py",
    "examples/moonbit_gc/*.wasm",
    "examples/moonbit_gc/*/*.mbt",
    "examples/moonbit_gc/*/moon.pkg",
)
PACK = ROOT / "docs/vectors/gc/vector-pack-v2.json"
PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
CORPUS = ROOT / "examples/moonbit_gc/corpus.wasm"
PACK_SHA256 = "8231c66ebe6e0352e3766728e7aa59468ff6c9d5012ee35afac7503adee79761"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
CORPUS_SHA256 = "6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f"
PROBE_REPORT_SHA = "9b45ddbc3d6f0fd2361677ac66c627480a83fbf411173f811d5e037c558106f8"
PROBE_INSTRUMENTED_SHA = "b740f140d10055d5914f36cb878b70aad407e739a2e4bcf8883949f5d80f6648"
CORPUS_REPORT_SHA = "76e81441591243cffc655fd91ba9ccb532005f9364a1a0d4ebb24271eb76d8a6"
CORPUS_INSTRUMENTED_SHA = "b3d12b209d71dadeacebb8f9df9509f8b1985c0d6788385a1d9e7881cdd68299"
LAYOUT_SHA = "309fe98320c39916c0086168082af654ff781b5ab48bf26356b9efc26c603f81"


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
        "--evidence", default=str(ROOT / "docs/evidence/gc_phase_c108_baseline.txt")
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
    if self_identity != record.get("cli-self-identity-sha256"):
        failures.append("CLI self-identity sha256 does not match the baseline record")

    cost_v2 = json_command(cli, "gc-cost", "--profile", "gc-restricted-2", "--json")
    if cost_v2 is None or cost_v2.get("model_sha256") != record.get("cost-v2-sha256"):
        failures.append("gc-cost-v2 model sha256 mismatch")

    if sha256(PACK) != PACK_SHA256:
        failures.append("vector pack digest changed")
    pack = json.loads(PACK.read_text())
    if pack.get("schema_version") != "gc-vector-pack-v2":
        failures.append("vector pack schema changed")
    if pack.get("profile_version") != "gc-restricted-2":
        failures.append("vector pack profile changed")
    if len(pack.get("cases", [])) != 11:
        failures.append("vector pack case count changed")

    for name, path, sha in (("probe", PROBE, PROBE_SHA256),
                            ("corpus", CORPUS, CORPUS_SHA256)):
        if sha256(path) != sha:
            failures.append(f"{name} sha256 changed")
        verdict = subprocess.run([wasm_tools, "validate", str(path)],
                                 capture_output=True, text=True, check=False)
        if verdict.returncode != 0:
            failures.append(f"{name}: wasm-tools rejected")

    work = Path(tempfile.mkdtemp(prefix="gc-c108-baseline-"))
    for label, module, report_sha, metered_sha, count, sites in (
        ("probe", PROBE, PROBE_REPORT_SHA, PROBE_INSTRUMENTED_SHA, 36, (32, 4)),
        ("corpus", CORPUS, CORPUS_REPORT_SHA, CORPUS_INSTRUMENTED_SHA, 44, (39, 5)),
    ):
        metered = work / f"{label}.metered.wasm"
        report = json_command(
            cli, "gc-instrument", module, "--profile", "gc-restricted-2",
            "-o", metered, "--json",
        )
        if report is None:
            failures.append(f"{label} instrument could not be read")
            continue
        if report.get("layout_sha256") != LAYOUT_SHA:
            failures.append(f"{label} layout sha256 changed")
        if report.get("status") != "instrumented-dynamic":
            failures.append(f"{label} status changed")
        if (report.get("precharge_sites"), report.get("runtime_sites")) != sites:
            failures.append(f"{label} site split changed")
        if report.get("site_count") != count:
            failures.append(f"{label} site count changed")
        if report.get("static_cost_total") is not None:
            failures.append(f"{label} static total is not null")
        if report.get("report_sha256") != report_sha:
            failures.append(f"{label} report digest changed")
        if report.get("instrumented_sha256") != metered_sha:
            failures.append(f"{label} instrumented digest changed")
        if report.get("receipt_ready"):
            failures.append(f"{label} receipt_ready must stay false")
        check = json_command(
            cli, "gc-check-instrument", module, metered, "--profile",
            "gc-restricted-2", "--json",
        )
        if check is None or check.get("status") != "verified" or not check.get("erased_bytes_equal"):
            failures.append(f"{label} check is not verified")

    contract = record.get("contract", "")
    if contract != "gc_phase_c108_test 58/58 cases passed":
        failures.append(f"contract line changed: {contract!r}")
    external = record.get("external", "")
    if external != "wasm-tools validate 11/11 modules accepted":
        failures.append(f"external line changed: {external!r}")
    if record.get("vector-pack-sha256") != PACK_SHA256:
        failures.append("vector pack identity missing from the record")
    if record.get("vector-cases") != "11":
        failures.append("vector case count missing from the record")
    if record.get("replay-checks") != "718/718":
        failures.append("replay check count missing from the record")

    if failures:
        print(f"gc-phase-c108-baseline: {len(failures)} failure(s)")
        for item in failures:
            print(f"  FAIL {item}")
        return 1
    print(f"gc-phase-c108-baseline: ok ({files} files, digest {digest[:12]}..., "
          f"contract 58/58, external 11/11, pack {PACK_SHA256[:12]}...)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
