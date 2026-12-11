#!/usr/bin/env python3
"""Real-artifact GC corpus test.

Meters a real MoonBit `wasm-gc` artifact (`examples/moonbit_gc/probe.wasm`)
under `gc-restricted-2`, checks the independent erasure/charge verifier, and
runs the original and metered modules on V8.  Also reads the real MoonBit
component graph and checks it against itself.  The fixture hashes are pinned
to the locked toolchain; regenerate the fixtures with `examples/moonbit_gc/
run.sh` and `examples/component/build.sh` before updating the constants.

Usage: python3 script/gc_real_corpus_test.py [--cli PATH]
Exit: 0 all cases passed; 1 failure; 77 node or CLI unavailable (not executed).
"""
import argparse
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
COMPONENT = ROOT / "examples/component/moonbit-add.component.wasm"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
COMPONENT_SHA256 = "ed5c0ffff64f988480f77fc1b5af497548f45161ce2f1ee4956d104dc1425447"
CASES = 0


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def main():
    global CASES
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        print(f"gc-real-corpus: not executed (CLI missing: {cli})")
        return 77
    if shutil.which("node") is None:
        print("gc-real-corpus: not executed (node unavailable)")
        return 77
    for path in (PROBE, COMPONENT):
        if not path.is_file():
            print(f"gc-real-corpus: not executed (fixture missing: {path})")
            return 77

    def case(label, condition):
        global CASES
        if not condition:
            raise AssertionError(label)
        CASES += 1

    def json_stdout(label, *argv):
        rc, out, err = run(cli, *argv, "--json")
        if rc != 0:
            raise AssertionError(f"{label} exited {rc}: {(err or out).strip()[:200]}")
        try:
            return json.loads(out)
        except json.JSONDecodeError:
            raise AssertionError(f"{label} did not emit JSON: {out[:200]!r}")

    case("probe is the pinned toolchain artifact", sha256(PROBE) == PROBE_SHA256)
    case(
        "component is the pinned artifact",
        sha256(COMPONENT) == COMPONENT_SHA256,
    )

    admit = json_stdout(
        "gc-admit", "gc-admit", PROBE, "--profile", "gc-restricted-2"
    )
    case(
        "gc-admit accepts the real artifact for decoding",
        admit["status"] == "accepted-decode"
        and admit["profile_version"] == "gc-restricted-2"
        and admit["module_sha256"] == PROBE_SHA256,
    )

    with tempfile.TemporaryDirectory(prefix="lf_gc_real_") as tmp:
        work = Path(tmp)
        metered = work / "probe.metered.wasm"
        report_path = work / "probe.instrument.json"

        sites = json_stdout(
            "gc-cost-sites",
            "gc-cost-sites",
            PROBE,
            "--profile",
            "gc-restricted-2",
        )
        case("cost sites profile", sites["profile_version"] == "gc-restricted-2")
        case("cost sites bodies", sites["body_count"] == 17)
        case("cost sites GC instructions", sites["gc_instruction_count"] == 36)
        case(
            "cost sites leave runtime lengths unresolved",
            sites["status"] == "cost-unresolved"
            and sites["resolved_sites"] == 32
            and sites["unresolved_sites"] == 4,
        )

        rc, _, err = run(
            cli,
            "gc-instrument",
            PROBE,
            "--profile",
            "gc-restricted-2",
            "-o",
            metered,
            "--report",
            report_path,
        )
        case("instrument succeeds", rc == 0 and metered.is_file())
        if not report_path.is_file():
            raise AssertionError(f"gc-instrument wrote no report: {err.strip()[:200]}")
        instrument = json.loads(report_path.read_text())
        instrumented_sha = sha256(metered)
        case(
            "instrument records the dynamic layout",
            instrument["status"] == "instrumented-dynamic"
            and instrument["original_sha256"] == PROBE_SHA256
            and instrument["instrumented_sha256"] == instrumented_sha,
        )
        case(
            "instrument charges both GC and Core sites",
            instrument["site_count"] == 36
            and instrument["core_charge_sites"] == 129
            and instrument["core_static_cost_total"] == 950,
        )

        check = json_stdout(
            "gc-check-instrument",
            "gc-check-instrument",
            PROBE,
            metered,
            "--profile",
            "gc-restricted-2",
        )
        case(
            "independent check verifies erasure",
            check["status"] == "verified"
            and check["erased_bytes_equal"]
            and check["erased_sha256"] == PROBE_SHA256,
        )
        case(
            "independent check counts every site",
            check["expected_sites"] == 36
            and check["checked_sites"] == 36
            and check["expected_core_sites"] == 129
            and check["checked_core_sites"] == 129
            and check["mismatches"] == [],
        )

        report = json_stdout(
            "gc-run",
            "gc-run",
            PROBE,
            metered,
            "--profile",
            "gc-restricted-2",
            "--export",
            "_start",
            "--engine",
            "v8",
            "--fuel",
            "100000000",
        )
        engine = report["engines"][0]
        case(
            "gc-run passes with byte-exact erasure",
            report["status"] == "passed"
            and report["erased_bytes_equal"]
            and report["erased_sha256"] == PROBE_SHA256
            and report["instrument_check"] == "verified",
        )
        case(
            "gc-run observes the same printed result",
            engine["original"]["result"] == engine["metered"]["result"]
            and engine["original"]["result"] == r"5\n6\n",
        )
        case(
            "gc-run charges the metered execution",
            engine["metered"]["charged"] == "595"
            and engine["metered"]["fuel_after"] == "99999405"
            and engine["metered"]["status"] == "0",
        )
        case(
            "the real artifact has no static upper bound",
            report["bound_kind"] == "none"
            and report["shape"] == "control-flow",
        )

    graph = json_stdout("component-inspect", "component-inspect", COMPONENT)
    case(
        "component graph has the pinned identity",
        graph["sha256"] == COMPONENT_SHA256
        and graph["version"] == 13
        and graph["layer"] == 1,
    )
    case(
        "component graph exposes the core module and lift",
        len(graph["core_modules"]) == 1
        and graph["core_modules"][0]["sha256"]
        == "04d0fb980cfbd9c9bd0c0cf01adb43abba36000c576c470648d51ccef19937eb"
        and len(graph["core_instances"]) == 1
        and len(graph["canons"]) == 1
        and graph["canons"][0]["kind"] == "lift"
        and graph["canons"][0]["options"] == [],
    )
    case(
        "component graph exposes the add3 export",
        [row["name"] for row in graph["exports"]] == ["add3"]
        and [row["name"] for row in graph["aliases"]] == ["add3"],
    )

    rc, out, err = run(cli, "component-check", COMPONENT, COMPONENT)
    case(
        "component-check finds an identical graph",
        rc == 0 and "identical" in (out + err),
    )

    print(
        "gc-real-corpus: %d cases passed (real MoonBit wasm-gc probe and component)"
        % CASES
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
