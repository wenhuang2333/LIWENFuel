#!/usr/bin/env python3
"""Phase B contract: v2 runtime-precharge instrumentation.

`gc-instrument --profile gc-restricted-2` charges static, immediate and
literal-length sites eagerly and runtime-length sites with a scratch
global, a checked-i64 overflow guard, precharge-before-trap ordering and
a restore of the original stack operand. Erasure must reproduce the
original module byte for byte, and v8/wasm5 must agree on behaviour.

Usage: python3 script/gc_phase_c107_test.py [--cli PATH] [--wasm-tools PATH]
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
SKIPPED = []

PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
CORPUS = ROOT / "examples/moonbit_gc/corpus.wasm"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
CORPUS_SHA256 = "6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f"
PROBE_REPORT_SHA = "e881c0af7c2f60f61dd007631c14da521746abd15d450035f49ecf79ccccc2ab"
PROBE_INSTRUMENTED_SHA = "e876dd0727901e980331465a790838b90c38bab3bfe313bb5860b61862712fb8"
CORPUS_REPORT_SHA = "c57e28c2c6738f07be14aaf2d5537c2445ab994504e4fc80afd2da50fbccbd7c"
CORPUS_INSTRUMENTED_SHA = "570dc0e053b96bd6a230c4d77452b476e74658957255ad0876c7f92a5210a431"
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
        print(f"gc-phase-c107: missing CLI {cli}")
        return 77
    if external is None:
        print("gc-phase-c107: not executed: wasm-tools unavailable")
        return 77
    node = shutil.which("node")
    wasm5_env = os.environ.get("LIWENFUEL_WASM5", "")

    work = Path(tempfile.mkdtemp(prefix="gc-c107-"))

    # 1. Both real artifacts: instrument, verify, erase, differential.
    for label, module, sha, report_sha, metered_sha, sites, pre, runtime in (
        ("probe", PROBE, PROBE_SHA256, PROBE_REPORT_SHA, PROBE_INSTRUMENTED_SHA, 36, 161, 4),
        ("corpus", CORPUS, CORPUS_SHA256, CORPUS_REPORT_SHA, CORPUS_INSTRUMENTED_SHA, 44, 180, 5),
    ):
        metered = work / f"{label}.metered.wasm"
        report_file = work / f"{label}.report.json"
        rc, report, out, err = json_command(
            cli, "gc-instrument", str(module), "--profile", "gc-restricted-2",
            "-o", str(metered), "--report", str(report_file), "--json",
        )
        case(f"{label} instrument exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
        case(f"{label} instrument JSON", report is not None, out.strip()[:120])
        if report is None:
            continue
        case(f"{label} schema", report["schema_version"] == "gc-instrument-v2")
        case(f"{label} profile", report["profile_version"] == "gc-restricted-2")
        case(f"{label} cost", report["cost_model"] == "gc-cost-v2")
        case(f"{label} layout", report["layout_id"] == "gc-metering-layout-v2")
        case(f"{label} status", report["status"] == "instrumented-dynamic", report["status"])
        case(f"{label} sites", report["site_count"] == sites, str(report["site_count"]))
        case(f"{label} precharge", report["precharge_sites"] == pre, str(report["precharge_sites"]))
        case(f"{label} runtime", report["runtime_sites"] == runtime, str(report["runtime_sites"]))
        case(f"{label} total", report["static_cost_total"] is None)
        case(f"{label} operand", report["runtime_operand"] == "length")
        case(f"{label} no receipt", report["receipt_ready"] is False)
        case(f"{label} original sha", report["original_sha256"] == sha)
        case(f"{label} instrumented sha", report["instrumented_sha256"] == metered_sha,
             report["instrumented_sha256"])
        case(f"{label} report sha", report["report_sha256"] == report_sha,
             report["report_sha256"])
        runtime_sites = [s for s in report["sites"]
                         if s["checkpoint"] == "runtime-precharge"]
        case(f"{label} runtime fields", all(
            s["cost"] is None and s["units"] is None
            and s["runtime_operand"] == "length"
            and s["zero_length"] == "charge-base"
            and s["overflow"] == "checked-i64"
            and s["trap_order"] == "precharge-then-trap"
            for s in runtime_sites), str(runtime_sites[:1]))
        static_sites = [s for s in report["sites"] if s["checkpoint"] == "precharge"]
        case(f"{label} static fields", all(
            s["cost"] is not None and s["runtime_operand"] is None
            and s["trap_order"] == "precharge-then-trap" for s in static_sites))
        case(f"{label} wasm-tools metered",
             subprocess.run([external, "validate", str(metered)],
                            capture_output=True).returncode == 0)
        rc, check, _, err = json_command(
            cli, "gc-check-instrument", str(module), str(metered),
            "--profile", "gc-restricted-2", "--json",
        )
        case(f"{label} check exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
        case(f"{label} check JSON", check is not None)
        if check is not None:
            case(f"{label} verified", check["status"] == "verified", check["status"])
            case(f"{label} erased equal", check["erased_bytes_equal"] is True)
            case(f"{label} erased sha", check["erased_sha256"] == sha)
            case(f"{label} sites checked",
                 check["expected_sites"] == sites and check["checked_sites"] == sites)
            case(f"{label} no mismatches", check["mismatches"] == [])
        erased = work / f"{label}.erased.wasm"
        rc, _, err = run(cli, "gc-erase", str(metered), "--profile",
                         "gc-restricted-2", "-o", str(erased))
        case(f"{label} erase exit", rc == 0, f"exit={rc}")
        case(f"{label} erase bytes", erased.read_bytes() == module.read_bytes())
        rc, _, _, _ = json_command(
            cli, "gc-instrument", str(module), "--profile", "gc-restricted-2",
            "-o", str(work / f"{label}.again.wasm"), "--json",
        )
        rc2, report2, _, _ = json_command(
            cli, "gc-instrument", str(module), "--profile", "gc-restricted-2",
            "-o", str(work / f"{label}.again2.wasm"), "--json",
        )
        case(f"{label} deterministic",
             rc == 0 and rc2 == 0 and report2 is not None
             and report2["report_sha256"] == report_sha)
        if node is not None and wasm5_env:
            rc, runrun, _, err = json_command(
                cli, "gc-run", str(module), str(metered), "--profile",
                "gc-restricted-2", "--export", "_start", "--engine", "both", "--json",
            )
            case(f"{label} differential exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
            case(f"{label} differential JSON", runrun is not None)
            if runrun is not None:
                case(f"{label} differential", runrun["status"] == "passed", runrun["status"])
                engines = {e["engine"]: e for e in runrun["engines"]}
                case(f"{label} v8|wasm5", set(engines) == {"v8", "wasm5"}, str(sorted(engines)))
                for name in ("v8", "wasm5"):
                    if name in engines:
                        case(f"{label} {name} semantics",
                             engines[name]["assessment"] == "passed",
                             engines[name]["assessment"])
                if "v8" in engines:
                    charge = engines["v8"]["metered"]["charged"]
                    expected_charge = "595" if label == "probe" else "795"
                    case(f"{label} v8 charge", charge == expected_charge, str(charge))
        else:
            SKIPPED.append(f"{label} differential (node or wasm5 unavailable)")

    # 2. Fixtures: static modules complete eagerly; the runtime module defers.
    accepted = 2
    expectations = {
        "resolved-array-new": ("instrumented-static", 2, 0, "9"),
        "resolved-zero": ("instrumented-static", 2, 0, "4"),
        "resolved-fixed": ("instrumented-static", 1, 0, "6"),
        "resolved-fill": ("instrumented-static", 1, 0, "6"),
        "unresolved-new": ("instrumented-dynamic", 2, 1, None),
        "unresolved-copy": ("instrumented-dynamic", 1, 1, None),
        "ref-i31": ("instrumented-static", 1, 0, "1"),
    }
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
        case(f"{name} valid", verdict.returncode == 0, verdict.stderr.strip()[:120])
        if verdict.returncode == 0:
            accepted += 1
        metered = work / f"{name}.metered.wasm"
        rc, report, out, err = json_command(
            cli, "gc-instrument", str(wasm_path), "--profile", "gc-restricted-2",
            "-o", str(metered), "--json",
        )
        if name in expectations:
            status, sites, runtime, total = expectations[name]
            case(f"{name} instrument exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
            case(f"{name} instrument JSON", report is not None, out.strip()[:120])
            if report is None:
                continue
            case(f"{name} status", report["status"] == status, report["status"])
            case(f"{name} sites", report["site_count"] == sites, str(report["site_count"]))
            case(f"{name} runtime", report["runtime_sites"] == runtime,
                 str(report["runtime_sites"]))
            if total is not None:
                case(f"{name} static total", report["static_cost_total"] == int(total),
                     str(report["static_cost_total"]))
            else:
                case(f"{name} static total null", report["static_cost_total"] is None,
                     str(report["static_cost_total"]))
            rc, check, _, _ = json_command(
                cli, "gc-check-instrument", str(wasm_path), str(metered),
                "--profile", "gc-restricted-2", "--json",
            )
            case(f"{name} check exit", rc == 0, f"exit={rc}")
            case(f"{name} verified", check is not None and check["status"] == "verified")
            if check is not None:
                case(f"{name} erased", check["erased_bytes_equal"] is True)
            case(f"{name} wasm-tools metered",
                 subprocess.run([external, "validate", str(metered)],
                                capture_output=True).returncode == 0)
        else:
            case(f"{name} refused", rc == 2, f"exit={rc}")

    # 3. Refusals, usage and the closed profiles.
    rc, _, err = run(cli, "gc-instrument", str(PROBE), "--profile",
                     "gc-restricted-1", "-o", str(work / "x.wasm"))
    case("v1 refuses GC module", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-instrument", str(PROBE), "--profile",
                     "gc-restricted-0", "-o", str(work / "x.wasm"))
    case("v0 profile refused", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-check-instrument", str(PROBE),
                     str(work / "probe.metered.wasm"), "--profile",
                     "gc-restricted-2", "--report", str(work / "r.json"))
    case("report binding refused", rc == 1, f"exit={rc}")
    case("report binding reason", "does not bind a report" in err, err.strip()[:120])
    rc, _, _ = run(cli, "gc-instrument", str(work / "missing.wasm"), "--profile",
                   "gc-restricted-2", "-o", str(work / "x.wasm"))
    case("missing input", rc == 2, f"exit={rc}")
    bad = work / "bad.wasm"
    bad.write_bytes(b"\0asm\x01\0\0\0\x01")
    rc, _, _ = run(cli, "gc-instrument", str(bad), "--profile",
                   "gc-restricted-2", "-o", str(work / "x.wasm"))
    case("bad module", rc == 2, f"exit={rc}")

    print(f"gc-phase-c107: external wasm-tools validate {accepted}/11 modules accepted")
    print("gc-phase-c107: probe 32/4 and corpus 39/5; runtime sites charge "
          "length with checked-i64 and restore the operand")
    if SKIPPED:
        print("gc-phase-c107: not executed: " + "; ".join(SKIPPED))
    print(f"gc-phase-c107: {CASES - len(FAILURES)}/{CASES} cases passed")
    if FAILURES:
        print(f"gc-phase-c107: FAIL {len(FAILURES)} case(s)")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
