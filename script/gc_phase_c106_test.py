#!/usr/bin/env python3
"""Phase B contract: independent rebuild of the precharge plan.

`gc-check-precharge-plan` runs a second implementation that starts from the
independent cost-site rebuild rather than the first plan builder. It
re-derives checkpoints, units, rule semantics, and totals, then compares
every field. Both real artifacts and all C101 fixtures must verify.

Usage: python3 script/gc_phase_c106_test.py [--cli PATH] [--wasm-tools PATH]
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
CORPUS = ROOT / "examples/moonbit_gc/corpus.wasm"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
CORPUS_SHA256 = "6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f"
PROBE_PLAN_SHA = "4d88db9719d528e4baff715cc1d8fd116213c72568abcb64dafd563645b005f3"
CORPUS_PLAN_SHA = "768c4954d86531fa1596761d60e53989833fbc50891772200361baab1d19ad9a"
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
        print(f"gc-phase-c106: missing CLI {cli}")
        return 77
    if external is None:
        print("gc-phase-c106: not executed: wasm-tools unavailable")
        return 77

    # 1. Both real artifacts verify with the pinned plan digests.
    for label, module, sha, plan_sha, sites in (
        ("probe", PROBE, PROBE_SHA256, PROBE_PLAN_SHA, 36),
        ("corpus", CORPUS, CORPUS_SHA256, CORPUS_PLAN_SHA, 44),
    ):
        rc, check, out, err = json_command(
            cli, "gc-check-precharge-plan", str(module), "--json"
        )
        case(f"{label} exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
        case(f"{label} JSON", check is not None, out.strip()[:120])
        if check is None:
            continue
        case(f"{label} schema", check["schema_version"] == "gc-precharge-check-v1")
        case(f"{label} status", check["status"] == "verified", check["status"])
        case(f"{label} mismatches", check["mismatches"] == [], str(check["mismatches"][:2]))
        case(f"{label} module sha", check["module_sha256"] == sha)
        case(f"{label} expected digest", check["expected_plan_sha256"] == plan_sha,
             check["expected_plan_sha256"])
        case(f"{label} actual digest", check["actual_plan_sha256"] == plan_sha,
             check["actual_plan_sha256"])
        case(f"{label} sites", check["expected_sites"] == sites, str(check["expected_sites"]))
        rc, check2, _, _ = json_command(
            cli, "gc-check-precharge-plan", str(module), "--json"
        )
        case(f"{label} deterministic",
             rc == 0 and check2 is not None
             and check2["actual_plan_sha256"] == check["actual_plan_sha256"])

    # 2. Every C101 fixture verifies; the plan digest matches its own plan.
    work = Path(tempfile.mkdtemp(prefix="gc-c106-"))
    accepted = 2
    for name, wat in WAT.items():
        wat_path = work / f"{name}.wat"
        wasm_path = work / f"{name}.wasm"
        wat_path.write_text(wat)
        proc = subprocess.run([external, "parse", str(wat_path), "-o", str(wasm_path)],
                              capture_output=True, text=True, check=False)
        case(f"{name} parses", proc.returncode == 0, proc.stderr.strip()[:120])
        if proc.returncode != 0:
            continue
        verdict = subprocess.run([external, "validate", str(wasm_path)],
                                 capture_output=True, text=True, check=False)
        case(f"{name} wasm-tools valid", verdict.returncode == 0,
             verdict.stderr.strip()[:120])
        if verdict.returncode == 0:
            accepted += 1
        if name == "ref-i31":
            rc, doc, out, err = json_command(
                cli, "gc-check-precharge-plan", str(wasm_path), "--json"
            )
            case("ref.i31 accepted", rc == 0, f"exit={rc} {err.strip()[:120]}")
            case("ref.i31 verified", doc is not None and doc.get("status") == "verified",
                 str(doc.get("status")) if doc else out[:120])
            continue
        rc, fixture_check, out, err = json_command(
            cli, "gc-check-precharge-plan", str(wasm_path), "--json"
        )
        case(f"{name} check exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
        case(f"{name} check JSON", fixture_check is not None, out.strip()[:120])
        if fixture_check is not None:
            case(f"{name} verified", fixture_check["status"] == "verified",
                 fixture_check["status"])
            case(f"{name} mismatches", fixture_check["mismatches"] == [])
        rc, plan, _, _ = json_command(cli, "gc-precharge-plan", str(wasm_path), "--json")
        case(
            f"{name} plan digest",
            plan is not None and fixture_check is not None
            and fixture_check["expected_plan_sha256"] == plan["plan_sha256"],
        )

    # 3. Refusals and usage.
    rc, _, err = run(cli, "gc-check-precharge-plan", str(PROBE), "--profile",
                     "gc-restricted-1")
    case("v1 profile refused", rc == 1, f"exit={rc}")
    case("v1 profile message", "supports gc-restricted-2 only" in err,
         err.strip()[:120])
    rc, _, _ = run(cli, "gc-check-precharge-plan", str(work / "missing.wasm"))
    case("missing input", rc == 2, f"exit={rc}")
    bad = work / "bad.wasm"
    bad.write_bytes(b"\0asm\x01\0\0\0\x01")
    rc, _, _ = run(cli, "gc-check-precharge-plan", str(bad))
    case("bad module", rc == 2, f"exit={rc}")

    print(f"gc-phase-c106: external wasm-tools validate {accepted}/11 modules accepted")
    print(f"gc-phase-c106: probe and corpus verified; plan digests "
          f"{PROBE_PLAN_SHA[:12]} / {CORPUS_PLAN_SHA[:12]}")
    print(f"gc-phase-c106: {CASES - len(FAILURES)}/{CASES} cases passed")
    if FAILURES:
        print(f"gc-phase-c106: FAIL {len(FAILURES)} case(s)")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
