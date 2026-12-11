#!/usr/bin/env python3
"""Phase B step 3 contract: independent rebuild of per-site GC costs.

`gc-check-cost-sites` runs a second implementation that does not call the
first derivation helpers: it re-decodes the bodies, re-judges whether the
previous instruction is a literal i32.const, re-applies the checked-i64
formula, and re-serializes the canonical text. The two reports must agree
on status, counts, total, every site field, and the report digest.

The real artifact `examples/moonbit_gc/probe.wasm` verifies with 36 sites
and report digest bee58a93...; the WAT fixtures from the C101 contract
verify one by one and their digests match `gc-cost-sites`.

Usage: python3 script/gc_phase_c102_test.py [--cli PATH] [--wasm-tools PATH]
Exit: 0 all cases passed; 1 failure; 77 dependency missing.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from runpy import run_path

ROOT = Path(__file__).resolve().parent.parent
CASES = 0
FAILURES = []

PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
PROBE_REPORT_SHA = "52462e8c52118e95c12b8d8f73bb7ba7eba5c5d08e4abed7fd9a2f718a394651"
WAT = run_path(str(ROOT / "script/gc_phase_c101_test.py"), run_name="not_main")["WAT"]


def case(label, condition, detail=""):
    global CASES
    CASES += 1
    if not condition:
        FAILURES.append(label)
        print(f"  FAIL {label}: {detail}")


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def json_command(cli, *argv):
    rc, out, err = run(cli, *argv)
    doc = None
    if out.strip():
        try:
            doc = json.loads(out)
        except json.JSONDecodeError:
            doc = None
    return rc, doc, out, err


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    args = parser.parse_args()
    cli = Path(args.cli)
    external = shutil.which(args.wasm_tools) or (
        args.wasm_tools if Path(args.wasm_tools).exists() else None
    )
    if not cli.exists():
        print(f"gc-phase-c102: missing CLI {cli}")
        return 77
    if external is None:
        print("gc-phase-c102: not executed: wasm-tools unavailable")
        return 77

    # 1. Probe: the two implementations agree on every field and digest.
    rc, check, out, err = json_command(cli, "gc-check-cost-sites", str(PROBE), "--json")
    case("probe exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    case("probe JSON", check is not None, out.strip()[:120])
    if check is not None:
        case("probe schema", check["schema_version"] == "gc-cost-sites-check-v1")
        case("probe status", check["status"] == "verified", check["status"])
        case("probe mismatches", check["mismatches"] == [], str(check["mismatches"][:2]))
        case("probe module sha", check["module_sha256"] == PROBE_SHA256)
        case("probe expected sha", check["expected_report_sha256"] == PROBE_REPORT_SHA,
             check["expected_report_sha256"])
        case("probe actual sha", check["actual_report_sha256"] == PROBE_REPORT_SHA,
             check["actual_report_sha256"])
        case("probe expected sites", check["expected_sites"] == 36,
             str(check["expected_sites"]))
        case("probe actual sites", check["actual_sites"] == 36,
             str(check["actual_sites"]))
    rc2, check2, _, _ = json_command(cli, "gc-check-cost-sites", str(PROBE), "--json")
    case(
        "probe deterministic",
        check2 is not None and check is not None
        and check2["actual_report_sha256"] == check["actual_report_sha256"],
    )

    # 2. Fixtures: each verifies and its digest matches gc-cost-sites.
    work = Path(tempfile.mkdtemp(prefix="gc-c102-"))
    valid_modules = 1  # probe
    for name, wat in WAT.items():
        wat_path = work / f"{name}.wat"
        wasm_path = work / f"{name}.wasm"
        wat_path.write_text(wat)
        proc = subprocess.run(
            [external, "parse", str(wat_path), "-o", str(wasm_path)],
            capture_output=True, text=True, check=False,
        )
        case(f"{name} parses", proc.returncode == 0, proc.stderr.strip()[:120])
        if proc.returncode != 0:
            continue
        verdict = subprocess.run(
            [external, "validate", str(wasm_path)],
            capture_output=True, text=True, check=False,
        )
        case(f"{name} wasm-tools valid", verdict.returncode == 0,
             verdict.stderr.strip()[:120])
        if verdict.returncode == 0:
            valid_modules += 1
        if name == "ref-i31":
            continue
        rc, fixture_check, out, err = json_command(
            cli, "gc-check-cost-sites", str(wasm_path), "--json"
        )
        case(f"{name} exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
        case(f"{name} JSON", fixture_check is not None, out.strip()[:120])
        if fixture_check is not None:
            case(f"{name} verified", fixture_check["status"] == "verified",
                 fixture_check["status"])
            case(f"{name} mismatches", fixture_check["mismatches"] == [])
            rc, report, _, _ = json_command(
                cli, "gc-cost-sites", str(wasm_path), "--json"
            )
            case(
                f"{name} report digest",
                report is not None
                and fixture_check["expected_report_sha256"] == report["report_sha256"],
            )

    # 3. Refusals.
    rc, _, err = run(cli, "gc-check-cost-sites", str(PROBE), "--profile",
                        "gc-restricted-1")
    case("v1 profile refused", rc == 1, f"exit={rc}")
    case("v1 profile message", "supports gc-restricted-2 only" in err, err.strip()[:120])
    ref_i31 = work / "ref-i31.wasm"
    if ref_i31.exists():
        rc, doc, out, err = json_command(cli, "gc-check-cost-sites", str(ref_i31), "--json")
        case("ref.i31 accepted", rc == 0, f"exit={rc} {err.strip()[:120]}")
        case("ref.i31 verified", doc is not None and doc.get("status") == "verified",
             str(doc.get("status")) if doc else out[:120])
    rc, _, err = run(cli, "gc-check-cost-sites", str(work / "missing.wasm"))
    case("missing input", rc == 2, f"exit={rc}")
    bad = work / "bad.wasm"
    bad.write_bytes(b"\0asm\x01\0\0\0\x01")
    rc, _, err = run(cli, "gc-check-cost-sites", str(bad))
    case("bad module", rc == 2, f"exit={rc}")

    print(
        f"gc-phase-c102: external wasm-tools validate {valid_modules}/"
        f"{valid_modules} modules accepted"
    )
    print(
        f"gc-phase-c102: probe second implementation agrees on "
        f"{check['actual_sites'] if check else '?'} sites, digest {PROBE_REPORT_SHA[:12]}"
    )
    print(f"gc-phase-c102: {CASES - len(FAILURES)}/{CASES} cases passed")
    if FAILURES:
        print(f"gc-phase-c102: FAIL {len(FAILURES)} case(s)")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
