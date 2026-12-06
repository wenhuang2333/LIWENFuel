#!/usr/bin/env python3
"""Phase C C5 call-graph bound contract test.

C5 introduced `gc-run-report-v2` with `flat`, `call-graph` and
`control-flow`; C6 adds `branch-graph`, so this test now expects a
structured branch without a loop back edge to report that shape and
`branch-upper-bound`:

- `flat`: no branch or call in any body; `static_cost_total` is the upper
  bound and the invoked body's charge is exact.
- `call-graph`: reachable bodies contain only straight-line code and direct
  calls to defined functions; the call graph is acyclic and every body is
  charged once per incoming call edge. The weighted reachable cost is both
  the exact completed charge and the upper bound.
- `branch-graph`: reachable bodies may contain structured branches without
  a loop back edge; the per-body maximum branch-path cost weighted by the
  call edges is an upper bound, not an exact charge.
- `control-flow`: loop back edges, indirect/import calls, call cycles or
  an imported export; no bound is claimed.

The test re-verifies the instrumented module, executes the fixtures on V8,
checks the reported counts and charges, and asserts that a budget below the
call-graph bound is an `expected-difference`. A direct call cycle and an
imported call are covered by the unit tests; they are not executed here.
Real MoonBit `wasm-gc` artifacts remain outside `gc-restricted-1`.

Usage: python3 script/gc_phase_c5_test.py [--cli PATH] [--wasm-tools PATH]
Exit: 0 all cases passed; 1 failure; 77 dependency missing.
"""
import argparse
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

try:
    import jsonschema
except ImportError:
    jsonschema = None

ROOT = Path(__file__).resolve().parent.parent
CASES = 0
FAILURES = []

COST_V1_SHA = "82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559"
LAYOUT_SHA = "28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e"
START_FUEL = 100000000
FUEL_MAX = 4611686018427387903


def uleb(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def section(sid, payload):
    return bytes([sid]) + uleb(len(payload)) + payload


def vec(items):
    return uleb(len(items)) + b"".join(items)


def name(s):
    raw = s.encode()
    return uleb(len(raw)) + raw


def module_with_body(body):
    """run() -> i32 with one function body."""
    return module_multi([body], 0)


def module_multi(bodies, export_index):
    """run() -> i32 exported from the requested body; all bodies share one type."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(export_index)]))
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


FIXTURES = {
    # ref.test func on null -> 0; one site.
    "flat-test": module_with_body(bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B])),
    # ref.cast func on null -> trap after the precharge.
    "flat-cast": module_with_body(bytes([0x00, 0xD0, 0x70, 0xFB, 0x16, 0x70, 0xD1, 0x0B])),
    # four completing sites: ref.test / ref.test null on func and extern.
    "multi": module_with_body(
        bytes([0x00])
        + bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])
        + bytes([0xD0, 0x70, 0xFB, 0x15, 0x70, 0x1A])
        + bytes([0xD0, 0x6F, 0xFB, 0x14, 0x6F, 0x1A])
        + bytes([0xD0, 0x6F, 0xFB, 0x15, 0x6F, 0x1A])
        + bytes([0x41, 0x00, 0x0B])
    ),
    # body 1 is invoked; body 0 has a site that never executes.
    "two-bodies": module_multi(
        [
            bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B]),
            bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A, 0x41, 0x00, 0x0B]),
        ],
        1,
    ),
    # if void { ref.test; drop }; i32.const 0 -> branch-graph, bound 2.
    "control": module_with_body(
        bytes([0x00, 0x41, 0x01, 0x04, 0x40, 0xD0, 0x70, 0xFB, 0x14, 0x70,
               0x1A, 0x0B, 0x41, 0x00, 0x0B])
    ),
    # root carries one site and calls a second body that carries one site.
    "call-chain": module_multi(
        [
            bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A, 0x10, 0x01,
                   0x1A, 0x41, 0x00, 0x0B]),
            bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B]),
        ],
        0,
    ),
    # two callers share one callee; the callee executes twice.
    "shared-callee": module_multi(
        [
            bytes([0x00, 0x10, 0x01, 0x1A, 0x10, 0x02, 0x1A, 0x41, 0x00, 0x0B]),
            bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A, 0x10, 0x03,
                   0x1A, 0x41, 0x00, 0x0B]),
            bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A, 0x10, 0x03,
                   0x1A, 0x41, 0x00, 0x0B]),
            bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B]),
        ],
        0,
    ),
    # an unreachable body has a branch; the reachable call chain has none.
    "call-unreachable": module_multi(
        [
            bytes([0x00, 0x10, 0x01, 0x1A, 0x41, 0x00, 0x0B]),
            bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B]),
            bytes([0x00, 0x41, 0x01, 0x04, 0x40, 0xD0, 0x70, 0xFB, 0x14,
                   0x70, 0x1A, 0x0B, 0x41, 0x00, 0x0B]),
        ],
        0,
    ),
}


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def run_json(cli, *argv):
    rc, out, err = run(cli, *argv)
    try:
        doc = json.loads(out)
    except Exception:
        doc = None
    return rc, doc, out, err


def check(name, condition, detail=""):
    global CASES
    CASES += 1
    if condition:
        return True
    FAILURES.append((name, detail))
    print(f"  FAIL {name}: {detail}")
    return False


def find_engine(doc, engine):
    for item in doc["engines"]:
        if item["engine"] == engine:
            return item
    return None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        print(f"gc-phase-c5: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c5: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c5: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c5_"))
    originals = {}
    metered = {}
    for fixture, payload in FIXTURES.items():
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        if not check(f"instrument {fixture}", rc == 0, f"exit={rc} {err.strip()[:160]}"):
            continue
        originals[fixture] = original
        metered[fixture] = target
    if len(metered) != len(FIXTURES):
        print(f"gc-phase-c5: {len(FAILURES)} failure(s) while preparing fixtures")
        return 1

    def report(fixture, *extra, expected_rc=0):
        rc, doc, out, err = run_json(
            cli, "gc-run", originals[fixture], metered[fixture], "--export", "run",
            "--json", *extra
        )
        check(f"gc-run {fixture} exit", rc == expected_rc,
              f"exit={rc} expected={expected_rc} {err.strip()[:160]}")
        check(f"gc-run {fixture} JSON", doc is not None, out.strip()[:160])
        if doc is not None and schema is not None:
            errors = list(schema.iter_errors(doc))
            check(f"gc-run {fixture} schema", not errors,
                  "; ".join(e.message for e in errors[:3]))
        return doc or {}

    # 1. Flat completed differential: ledger inside the static upper bound.
    doc = report("flat-test", "--engine", "v8")
    check("flat status", doc.get("status") == "passed")
    check("flat schema", doc.get("schema_version") == "gc-run-report-v2")
    check("flat shape", doc.get("shape") == "flat")
    check("flat shape reason", doc.get("shape_reason") == "straight-line")
    check("flat reachable bodies", doc.get("reachable_body_count") == 1)
    check("flat reachable sites", doc.get("reachable_site_count") == 1)
    check("flat call edges", doc.get("call_edge_count") == 0)
    check("flat max executions", doc.get("max_body_executions") == 1)
    check("flat site_count", doc.get("site_count") == 1)
    check("flat static_cost_total", doc.get("static_cost_total") == 2)
    check("flat expected_charge", doc.get("expected_charge") == 2)
    check("flat bound_kind", doc.get("bound_kind") == "static-cost-total")
    check("flat bound", doc.get("bound") == 2)
    check("flat cost sha", doc.get("cost_model_sha256") == COST_V1_SHA)
    check("flat layout sha", doc.get("layout_sha256") == LAYOUT_SHA)
    check("flat instrument check", doc.get("instrument_check") == "verified")
    check("flat erased bytes equal", doc.get("erased_bytes_equal") is True)
    v8 = find_engine(doc, "v8") or {}
    check("flat v8 assessment", v8.get("assessment") == "passed")
    check("flat v8 metered charged", v8.get("metered", {}).get("charged") == "2")
    check("flat v8 metered class", v8.get("metered", {}).get("class") == "completed")

    # 2. Guest trap: the fragment charges before the cast traps.
    doc = report("flat-cast", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("cast metered class", v8.get("metered", {}).get("class") == "guest_trap")
    check("cast charged", v8.get("metered", {}).get("charged") == "2")
    check("cast precharge", v8.get("precharge_on_trap") is True)

    # 3. Four sites: eight fuel units.
    doc = report("multi", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("multi expected", doc.get("expected_charge") == 8)
    check("multi charged", v8.get("metered", {}).get("charged") == "8")

    # 4. Only the invoked body is charged; the bound still covers the module.
    doc = report("two-bodies", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("two-bodies reachable bodies", doc.get("reachable_body_count") == 1)
    check("two-bodies reachable sites", doc.get("reachable_site_count") == 1)
    check("two-bodies expected", doc.get("expected_charge") == 2)
    check("two-bodies bound", doc.get("bound") == 4)
    check("two-bodies charged", v8.get("metered", {}).get("charged") == "2")

    # 5. A budget below the invoked body's static charge is expected.
    doc = report("flat-test", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget metered class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")

    # 6. A direct call chain: the weighted reachable cost is exact.
    doc = report("call-chain", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("call shape", doc.get("shape") == "call-graph")
    check("call shape reason", doc.get("shape_reason") == "acyclic-calls")
    check("call reachable bodies", doc.get("reachable_body_count") == 2)
    check("call reachable sites", doc.get("reachable_site_count") == 2)
    check("call edge count", doc.get("call_edge_count") == 1)
    check("call max executions", doc.get("max_body_executions") == 1)
    check("call static total", doc.get("static_cost_total") == 4)
    check("call expected", doc.get("expected_charge") == 4)
    check("call bound_kind", doc.get("bound_kind") == "reachable-call-cost")
    check("call bound", doc.get("bound") == 4)
    check("call charged", v8.get("metered", {}).get("charged") == "4")
    check("call status", doc.get("status") == "passed")

    # 7. A budget below the call-graph bound is also expected.
    doc = report("call-chain", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("call budget status", doc.get("status") == "expected-difference")
    check("call budget charged", v8.get("metered", {}).get("charged") == "2")

    # 8. A shared callee is charged once per incoming call edge.
    doc = report("shared-callee", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("shared reachable bodies", doc.get("reachable_body_count") == 4)
    check("shared reachable sites", doc.get("reachable_site_count") == 3)
    check("shared edges", doc.get("call_edge_count") == 4)
    check("shared max executions", doc.get("max_body_executions") == 2)
    check("shared expected", doc.get("expected_charge") == 8)
    check("shared bound", doc.get("bound") == 8)
    check("shared charged", v8.get("metered", {}).get("charged") == "8")

    # 9. An unreachable branch does not disqualify a reachable call chain.
    doc = report("call-unreachable", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("unreachable shape", doc.get("shape") == "call-graph")
    check("unreachable reachable bodies", doc.get("reachable_body_count") == 2)
    check("unreachable bound", doc.get("bound") == 2)
    check("unreachable charged", v8.get("metered", {}).get("charged") == "2")

    # 10. Structured branches report a branch upper bound.
    doc = report("control", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("control shape", doc.get("shape") == "branch-graph")
    check("control shape reason", doc.get("shape_reason") == "acyclic-branches")
    check("control reachable bodies", doc.get("reachable_body_count") == 1)
    check("control bound_kind", doc.get("bound_kind") == "branch-upper-bound")
    check("control bound", doc.get("bound") == 2)
    check("control charged", v8.get("metered", {}).get("charged") == "2")
    check("control no static bound incomparable",
          not any(i.get("engine") == "static" and i.get("field") == "bound"
                  for i in doc.get("incomparable", [])))

    # 11. Both runtimes: wasm5 reports semantics and its incomparable fields.
    doc = report("flat-test", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed")
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null", wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")

    # 12. wasm5 alone: trap semantics match without a classification claim.
    doc = report("flat-cast", "--engine", "wasm5")
    wasm5 = find_engine(doc, "wasm5") or {}
    check("wasm5 cast trapped", wasm5.get("metered", {}).get("trapped") is True)
    check("wasm5 cast assessment", wasm5.get("assessment") == "passed")

    # 13. Determinism and -o handling.
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["flat-test"], metered["flat-test"],
                               "--export", "run", "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["flat-test"], metered["flat-test"],
                               "--export", "run", "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") == (doc2 or {}).get("run_sha256"))
    out_file = work / "flat-test.run.json"
    rc, out, err = run(cli, "gc-run", originals["flat-test"], metered["flat-test"],
                       "--export", "run", "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") == "gc-run-report-v2")
        check("output file status", written.get("status") == "passed")
        check("output file summary", out.strip().startswith("gc-run:"))
    rc, out, err = run(cli, "gc-run", originals["flat-test"], metered["flat-test"],
                       "--export", "run", "--engine", "v8", "-o", "-")
    check("output stdout exit", rc == 0, f"exit={rc}")

    # 14. Negative cases stay fail-closed.
    rc, _, err = run(cli, "gc-run", originals["flat-test"], originals["flat-test"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["flat-test"], metered["multi"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    tampered = bytearray(metered["flat-test"].read_bytes())
    index = tampered.find(bytes([0x23, 0x00, 0x42, 0x02]))
    if index >= 0:
        tampered[index + 3] = 0x03
    tampered_path = work / "flat-test.tampered.wasm"
    tampered_path.write_bytes(bytes(tampered))
    rc, _, err = run(cli, "gc-run", originals["flat-test"], tampered_path, "--export", "run")
    check("tampered amount rejected", index >= 0 and rc == 2, f"index={index} exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["flat-test"], metered["flat-test"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["flat-test"], metered["flat-test"],
                     "--export", "run", "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["flat-test"], metered["flat-test"],
                     "--export", "run", "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["flat-test"], metered["flat-test"],
                     "--export", "run", "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 15. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err, f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c5: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); recorded as a C4/C5 blocker")

    # 16. External validator agreement on every original and metered module.
    accepted = 0
    total = 0
    if external is not None:
        for fixture in FIXTURES:
            for path in (originals[fixture], metered[fixture]):
                total += 1
                proc = subprocess.run([external, "validate", str(path)],
                                      capture_output=True, text=True, check=False)
                if proc.returncode == 0:
                    accepted += 1
                else:
                    print(f"  FAIL wasm-tools validate {path.name}: {proc.stderr.strip()[:120]}")
        check("external validator agreement", accepted == total, f"{accepted}/{total}")
        print(f"gc-phase-c5: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c5: not executed: wasm-tools unavailable")

    print(f"gc-phase-c5: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c5: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c5: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
