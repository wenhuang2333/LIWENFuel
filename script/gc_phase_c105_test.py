#!/usr/bin/env python3
"""Phase B contract: expand cost rules into precharge checkpoints.

`gc-precharge-plan` surfaces the `gc-cost-v2` rule semantics per site:
`checkpoint`, `zero_length`, `overflow`, and `trap_order`. Statically known
sites settle at `precharge`; runtime-length array sites are deferred to
`runtime-precharge` with `runtime_operand=length`. The plan must agree with
`gc-cost-sites` on every cost field and refuse rather than guess.

Usage: python3 script/gc_phase_c105_test.py [--cli PATH] [--wasm-tools PATH]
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
RUNTIME_NAMES = {"array.new", "array.new_default", "array.new_data"}
DEFERRED = {"unresolved-new", "negative-length", "unresolved-copy"}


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
    args = parser.parse_args()
    cli = Path(args.cli)
    external = shutil.which(args.wasm_tools) or (
        args.wasm_tools if Path(args.wasm_tools).exists() else None
    )
    if not cli.exists():
        print(f"gc-phase-c105: missing CLI {cli}")
        return 77
    if external is None:
        print("gc-phase-c105: not executed: wasm-tools unavailable")
        return 77

    # 1. Probe: 32 precharge sites and 4 deferred runtime-length sites.
    rc, plan, out, err = json_command(cli, "gc-precharge-plan", str(PROBE), "--json")
    case("probe exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    case("probe JSON", plan is not None, out.strip()[:120])
    if plan is not None:
        case("probe schema", plan["schema_version"] == "gc-precharge-plan-v1")
        case("probe profile", plan["profile_version"] == "gc-restricted-2")
        case("probe model", plan["cost_model"] == "gc-cost-v2")
        case("probe module sha", plan["module_sha256"] == PROBE_SHA256)
        case("probe status", plan["status"] == "precharge-deferred", plan["status"])
        case("probe counts",
             (plan["instruction_count"], plan["precharge_sites"],
              plan["runtime_sites"]) == (36, 32, 4),
             str((plan["instruction_count"], plan["precharge_sites"],
                  plan["runtime_sites"])))
        case("probe total null", plan["precharge_total"] is None)
        case("probe plan digest", plan["plan_sha256"] == PROBE_PLAN_SHA,
             plan["plan_sha256"])
        case("probe trap order",
             all(s["trap_order"] == "precharge-then-trap" for s in plan["sites"]))
        runtime = [s for s in plan["sites"] if s["checkpoint"] == "runtime-precharge"]
        case("probe runtime count", len(runtime) == 4, str(len(runtime)))
        case("probe runtime operands",
             all(s["runtime_operand"] == "length" for s in runtime))
        case("probe runtime names",
             collections.Counter(s["name"] for s in runtime)
             == collections.Counter({"array.new": 3, "array.new_data": 1}),
             str(collections.Counter(s["name"] for s in runtime)))
        case("probe runtime semantics",
             all(s["zero_length"] == "charge-base" and s["overflow"] == "checked-i64"
                 and s["cost"] is None and s["units"] is None for s in runtime))
        precharge = [s for s in plan["sites"] if s["checkpoint"] == "precharge"]
        case("probe precharge costs",
             all(isinstance(s["cost"], int) and s["runtime_operand"] is None
                 for s in precharge))
        case("probe static units null",
             all(s["units"] is None for s in precharge if s["reason"] == "static"))
        fixed = [s for s in precharge if s["name"] == "array.new_fixed"]
        case("probe fixed units", len(fixed) == 1 and fixed[0]["units"] == 3,
             str([s["units"] for s in fixed]))
    rc2, plan2, _, _ = json_command(cli, "gc-precharge-plan", str(PROBE), "--json")
    case("probe deterministic",
         plan2 is not None and plan is not None
         and plan2["plan_sha256"] == plan["plan_sha256"])

    # 2. Corpus: the five real runtime-length sites stay deferred.
    rc, corpus_plan, out, err = json_command(
        cli, "gc-precharge-plan", str(CORPUS), "--json"
    )
    case("corpus exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    case("corpus JSON", corpus_plan is not None, out.strip()[:120])
    if corpus_plan is not None:
        case("corpus module sha", corpus_plan["module_sha256"] == CORPUS_SHA256)
        case("corpus status", corpus_plan["status"] == "precharge-deferred")
        case("corpus counts",
             (corpus_plan["instruction_count"], corpus_plan["precharge_sites"],
              corpus_plan["runtime_sites"]) == (44, 39, 5),
             str((corpus_plan["instruction_count"], corpus_plan["precharge_sites"],
                  corpus_plan["runtime_sites"])))
        case("corpus total null", corpus_plan["precharge_total"] is None)
        case("corpus plan digest", corpus_plan["plan_sha256"] == CORPUS_PLAN_SHA,
             corpus_plan["plan_sha256"])
        runtime = [s for s in corpus_plan["sites"]
                   if s["checkpoint"] == "runtime-precharge"]
        case("corpus runtime names",
             set(s["name"] for s in runtime) == RUNTIME_NAMES,
             str(set(s["name"] for s in runtime)))
        case("corpus runtime semantics",
             all(s["runtime_operand"] == "length"
                 and s["zero_length"] == "charge-base"
                 and s["overflow"] == "checked-i64"
                 and s["trap_order"] == "precharge-then-trap" for s in runtime))

    # 3. Cross-check every cost field against gc-cost-sites.
    for label, module in (("probe", PROBE), ("corpus", CORPUS)):
        rc, sites, _, _ = json_command(cli, "gc-cost-sites", str(module), "--json")
        rc2, plan, _, _ = json_command(cli, "gc-precharge-plan", str(module), "--json")
        case(f"{label} both read", rc == 0 and rc2 == 0 and sites and plan)
        if sites is None or plan is None:
            continue
        left, right = by_site(sites), by_site(plan)
        case(f"{label} site keys", set(left) == set(right),
             str(len(set(left) ^ set(right))))
        mismatched = [
            key for key in set(left) & set(right)
            if (left[key]["cost"], left[key]["base"], left[key]["per_unit"],
                left[key]["name"]) != (right[key]["cost"], right[key]["base"],
                                       right[key]["per_unit"], right[key]["name"])
        ]
        case(f"{label} cost fields agree", mismatched == [], str(mismatched[:3]))

    # 4. WAT fixtures: static-complete, deferred, and no-GC statuses.
    work = Path(tempfile.mkdtemp(prefix="gc-c105-"))
    accepted = 2  # probe + corpus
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
        case(f"{name} wasm-tools valid", verdict.returncode == 0)
        if verdict.returncode == 0:
            accepted += 1
        if name == "ref-i31":
            rc, doc, out, err = json_command(
                cli, "gc-precharge-plan", str(wasm_path), "--json"
            )
            case("ref.i31 accepted", rc == 0, f"exit={rc} {err.strip()[:120]}")
            case("ref.i31 plan", doc is not None and doc.get("precharge_total") == 1,
                 str(doc.get("precharge_total")) if doc else out[:120])
            continue
        rc, fixture_plan, out, err = json_command(
            cli, "gc-precharge-plan", str(wasm_path), "--json"
        )
        case(f"{name} plan exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
        case(f"{name} plan JSON", fixture_plan is not None, out.strip()[:120])
        if fixture_plan is None:
            continue
        rc, fixture_sites, _, _ = json_command(
            cli, "gc-cost-sites", str(wasm_path), "--json"
        )
        if name == "no-gc":
            case("no-gc status", fixture_plan["status"] == "no-gc-instructions",
                 fixture_plan["status"])
            case("no-gc counts",
                 fixture_plan["instruction_count"] == 0
                 and fixture_plan["precharge_sites"] == 0
                 and fixture_plan["runtime_sites"] == 0)
            case("no-gc total", fixture_plan["precharge_total"] is None)
            continue
        if name in DEFERRED:
            case(f"{name} deferred", fixture_plan["status"] == "precharge-deferred",
                 fixture_plan["status"])
            case(f"{name} total null", fixture_plan["precharge_total"] is None)
            case(f"{name} runtime sites", fixture_plan["runtime_sites"] >= 1)
            continue
        case(f"{name} complete", fixture_plan["status"] == "precharge-complete",
             fixture_plan["status"])
        case(f"{name} no runtime", fixture_plan["runtime_sites"] == 0)
        case(f"{name} total matches",
             fixture_sites is not None
             and fixture_plan["precharge_total"] == fixture_sites["total_cost"],
             str(fixture_plan["precharge_total"]))

    # 5. Usage and input refusals.
    rc, _, err = run(cli, "gc-precharge-plan", str(PROBE), "--profile",
                     "gc-restricted-1")
    case("v1 profile refused", rc == 1, f"exit={rc}")
    case("v1 profile message", "supports gc-restricted-2 only" in err, err.strip()[:120])
    rc, _, _ = run(cli, "gc-precharge-plan", str(work / "missing.wasm"))
    case("missing input", rc == 2, f"exit={rc}")
    bad = work / "bad.wasm"
    bad.write_bytes(b"\0asm\x01\0\0\0\x01")
    rc, _, _ = run(cli, "gc-precharge-plan", str(bad))
    case("bad module", rc == 2, f"exit={rc}")

    print(f"gc-phase-c105: external wasm-tools validate {accepted}/11 modules accepted")
    print(f"gc-phase-c105: probe 32 precharge / 4 deferred; corpus 39 / 5; "
          f"plan digest {PROBE_PLAN_SHA[:12]}")
    print(f"gc-phase-c105: {CASES - len(FAILURES)}/{CASES} cases passed")
    if FAILURES:
        print(f"gc-phase-c105: FAIL {len(FAILURES)} case(s)")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
