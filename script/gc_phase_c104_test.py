#!/usr/bin/env python3
"""Phase B contract: real-corpus admission and cost derivation.

A second real MoonBit wasm-gc artifact (`corpus.wasm`, a runtime-length
`Array::make` plus a nested struct) joins `probe.wasm`. The contract pins
its bytes and checks the full decode-only pipeline: profiled admission,
closed-profile refusal, type graph, instruction inventory, per-site cost
derivation, and published-report binding. The five runtime-length sites
are refused rather than guessed, so the report stays `cost-unresolved`.

Usage: python3 script/gc_phase_c104_test.py [--cli PATH] [--wasm-tools PATH]
Exit: 0 all cases passed; 1 failure; 77 dependency missing.
"""
import argparse
import collections
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CASES = 0
FAILURES = []

PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
CORPUS = ROOT / "examples/moonbit_gc/corpus.wasm"
CORPUS_SHA256 = "6269ec158e3a939b67c3541f562fa856379a397b3c42ffe29c8d3f78e39b9c4f"
CORPUS_SIZE = 4439
CORPUS_REPORT_SHA = "c6c33d2d957297c7cb1481b1cc6917ed0a1fa48d766c1d77082d0ab67469419a"
CORPUS_GRAPH_SHA = "c09306a192c9586d2cc6f3c768cf94f8489150c0a56ee73a8a335bb6954709d6"
PROBE_REPORT_SHA = "bee58a935e86c1be6428c76a27ef79411ecbab3cd75bf398f44ac15db35e8298"
SITE_COUNTS = {
    "array.set": 17, "struct.get": 8, "array.get_u": 6, "struct.new": 4,
    "array.new": 3, "array.get": 2, "array.len": 1, "array.new_data": 1,
    "struct.set": 1, "array.new_default": 1,
}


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
        print(f"gc-phase-c104: missing CLI {cli}")
        return 77
    if external is None:
        print("gc-phase-c104: not executed: wasm-tools unavailable")
        return 77

    # 1. Pinned real artifact.
    case("corpus exists", CORPUS.is_file())
    case("corpus size", CORPUS.stat().st_size == CORPUS_SIZE,
         str(CORPUS.stat().st_size if CORPUS.exists() else "missing"))
    case("corpus sha256",
         hashlib.sha256(CORPUS.read_bytes()).hexdigest() == CORPUS_SHA256)

    # 2. External validator accepts both artifacts.
    accepted = 0
    for name, path in (("probe", PROBE), ("corpus", CORPUS)):
        verdict = subprocess.run([external, "validate", str(path)],
                                 capture_output=True, text=True, check=False)
        case(f"{name} wasm-tools valid", verdict.returncode == 0,
             verdict.stderr.strip()[:120])
        if verdict.returncode == 0:
            accepted += 1

    # 3. Admission under gc-restricted-2.
    rc, admit, out, err = json_command(
        cli, "gc-admit", str(CORPUS), "--profile", "gc-restricted-2", "--json"
    )
    case("corpus admit exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    case("corpus admit JSON", admit is not None, out.strip()[:120])
    if admit is not None:
        case("corpus admit schema", admit["schema_version"] == "gc-admission-v1")
        case("corpus admit profile", admit["profile_version"] == "gc-restricted-2")
        case("corpus admit status", admit["status"] == "accepted-decode", admit["status"])
        case("corpus admit code", admit["code"] is None)
        case("corpus admit module sha", admit["module_sha256"] == CORPUS_SHA256)
        case("corpus admit reason counts",
             "44 GC instruction" in admit["reason"] and "7 GC type" in admit["reason"],
             admit["reason"])

    # 4. Closed profiles still refuse the real artifact.
    for profile in ("gc-restricted-0", "gc-restricted-1"):
        rc, verdict, out, err = json_command(
            cli, "gc-admit", str(CORPUS), "--profile", profile, "--json"
        )
        case(f"{profile} exit", rc == 3, f"exit={rc}")
        case(f"{profile} JSON", verdict is not None, out.strip()[:120])
        if verdict is not None:
            case(f"{profile} status", verdict["status"] == "rejected", verdict["status"])
            case(f"{profile} code", verdict["code"] == "LF-E002", str(verdict["code"]))
            case(f"{profile} feature", verdict["feature"] == "GC (array type)",
                 str(verdict["feature"]))
            case(f"{profile} offset", verdict["offset"] == 12, str(verdict["offset"]))

    # 5. Type graph and inventory observe the same artifact.
    rc, graph, out, err = json_command(cli, "gc-type-graph", str(CORPUS), "--json")
    case("corpus graph exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    if graph is not None:
        case("corpus graph status", graph["status"] == "parsed-unsupported",
             graph["status"])
        case("corpus graph offset", graph["first_gc_offset"] == 12,
             str(graph["first_gc_offset"]))
        case("corpus graph digest", graph["graph_sha256"] == CORPUS_GRAPH_SHA,
             graph["graph_sha256"])
    rc, inventory, out, err = json_command(cli, "gc-inventory", str(CORPUS), "--json")
    case("corpus inventory exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    if inventory is not None:
        case("corpus bodies", inventory["body_count"] == 19,
             str(inventory["body_count"]))
        case("corpus instructions", inventory["instruction_count"] == 44,
             str(inventory["instruction_count"]))

    # 6. Cost derivation over the real artifact.
    rc, sites, out, err = json_command(cli, "gc-cost-sites", str(CORPUS), "--json")
    case("corpus cost exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    case("corpus cost JSON", sites is not None, out.strip()[:120])
    if sites is not None:
        case("corpus cost status", sites["status"] == "cost-unresolved",
             sites["status"])
        case("corpus cost counts",
             (sites["gc_instruction_count"], sites["resolved_sites"],
              sites["unresolved_sites"]) == (44, 39, 5),
             str((sites["gc_instruction_count"], sites["resolved_sites"],
                  sites["unresolved_sites"])))
        case("corpus total null", sites["total_cost"] is None)
        case("corpus report digest", sites["report_sha256"] == CORPUS_REPORT_SHA,
             sites["report_sha256"])
        counts = collections.Counter(site["name"] for site in sites["sites"])
        case("corpus site mix", dict(counts) == SITE_COUNTS, str(dict(counts)))
        unresolved = [site for site in sites["sites"] if site["cost"] is None]
        case("corpus unresolved count", len(unresolved) == 5, str(len(unresolved)))
        case("corpus unresolved reasons",
             all(site["reason"] == "operand-length-not-literal"
                 for site in unresolved),
             str([site["reason"] for site in unresolved]))
        case("corpus unresolved subopcodes",
             collections.Counter(site["subopcode"] for site in unresolved)
             == collections.Counter({6: 3, 7: 1, 9: 1}),
             str(collections.Counter(site["subopcode"] for site in unresolved)))
    rc2, sites2, _, _ = json_command(cli, "gc-cost-sites", str(CORPUS), "--json")
    case("corpus cost deterministic",
         sites2 is not None and sites is not None
         and sites2["report_sha256"] == sites["report_sha256"])

    # 7. Published report binds to the real module.
    work = Path(tempfile.mkdtemp(prefix="gc-c104-"))
    report_path = work / "corpus-report.json"
    rc, _, err = run(cli, "gc-cost-sites", str(CORPUS), "--json", "-o", str(report_path))
    case("corpus publish exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    case("corpus publish file", report_path.is_file())
    rc, check, out, err = json_command(
        cli, "gc-check-cost-sites", str(CORPUS), "--report", str(report_path), "--json"
    )
    case("corpus report exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    case("corpus report JSON", check is not None, out.strip()[:120])
    if check is not None:
        case("corpus report status", check["status"] == "verified", check["status"])
        case("corpus report mismatches", check["mismatches"] == [])
        case("corpus report digest",
             check["expected_report_sha256"] == CORPUS_REPORT_SHA)
        case("corpus report sites", check["actual_sites"] == 44,
             str(check["actual_sites"]))
    if report_path.is_file():
        published = json.loads(report_path.read_text())
        for site in published["sites"]:
            if site["cost"] is not None:
                site["cost"] += 1
                break
        tampered = work / "corpus-tampered.json"
        tampered.write_text(json.dumps(published))
        rc, out, err = run(cli, "gc-check-cost-sites", str(CORPUS),
                           "--report", str(tampered))
        case("corpus tampered exit", rc == 3, f"exit={rc}")

    # 8. Probe regression: the first real artifact is unchanged.
    rc, probe_check, _, _ = json_command(cli, "gc-check-cost-sites", str(PROBE), "--json")
    case("probe regression",
         rc == 0 and probe_check is not None
         and probe_check["status"] == "verified"
         and probe_check["actual_report_sha256"] == PROBE_REPORT_SHA)

    # 9. Reading the corpus did not rewrite it.
    case("corpus unchanged",
         hashlib.sha256(CORPUS.read_bytes()).hexdigest() == CORPUS_SHA256)

    print(f"gc-phase-c104: external wasm-tools validate {accepted}/2 modules accepted")
    print(f"gc-phase-c104: corpus {CORPUS_SIZE} bytes, 44 GC instructions, "
          f"39 resolved / 5 runtime-length, digest {CORPUS_REPORT_SHA[:12]}")
    print(f"gc-phase-c104: {CASES - len(FAILURES)}/{CASES} cases passed")
    if FAILURES:
        print(f"gc-phase-c104: FAIL {len(FAILURES)} case(s)")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
