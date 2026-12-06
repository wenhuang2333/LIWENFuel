#!/usr/bin/env python3
"""Phase C C6 structured-branch bound contract test.

`gc-run` now classifies the invocation shape into `flat`, `call-graph`,
`branch-graph` or `control-flow`:

- `flat`: no branch or call in any body; `static_cost_total` is the bound and
  the invoked body's charge is exact.
- `call-graph`: reachable bodies contain only straight-line code and direct
  calls to defined functions; the acyclic call graph is weighted by incoming
  edges and the completed charge equals the bound.
- `branch-graph`: reachable bodies may contain `block`/`if`/`else`/`br`/
  `br_if`/`br_table`/`return` without a loop back edge. Each body contributes
  the heavier `if` arm plus its straight-line sites, weighted by the call
  graph. The completed charge must not exceed this upper bound.
- `control-flow`: loop back edges, indirect/tail calls, call cycles, imported
  calls or an imported export; no bound is claimed.

The test re-verifies the instrumented module, executes the fixtures on V8,
checks the reported counts and charges, and asserts the expected-difference
classification for budgets below the declared bound. Loop back edges and
indirect calls are also covered by the unit tests.

Real MoonBit `wasm-gc` artifacts remain outside `gc-restricted-1`.

Usage: python3 script/gc_phase_c6_test.py [--cli PATH] [--wasm-tools PATH]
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


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])
FIXTURES = {
    # ref.test func on null -> 0; one site.
    "flat-test": module_with_body(bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B])),
    # ref.cast func on null -> trap after the precharge.
    "flat-cast": module_with_body(bytes([0x00, 0xD0, 0x70, 0xFB, 0x16, 0x70, 0xD1, 0x0B])),
    # if cond { ref.test; drop }; i32.const 0 -> branch-graph bound 2.
    "branch-if": module_with_body(
        bytes([0x00, 0x41, 0x01, 0x04, 0x40]) + SITE +
        bytes([0x0B, 0x41, 0x00, 0x0B])
    ),
    # if cond { ref.test; drop } else { ref.test; drop }; one arm executes.
    "branch-if-else": module_with_body(
        bytes([0x00, 0x41, 0x01, 0x04, 0x40]) + SITE +
        bytes([0x05]) + SITE + bytes([0x0B, 0x41, 0x00, 0x0B])
    ),
    # block { ref.test; drop }; i32.const 0.
    "branch-block": module_with_body(
        bytes([0x00, 0x02, 0x40]) + SITE + bytes([0x0B, 0x41, 0x00, 0x0B])
    ),
    # loop { ref.test; drop }; i32.const 0 -> no back edge, bound 2.
    "loop-once": module_with_body(
        bytes([0x00, 0x03, 0x40]) + SITE + bytes([0x0B, 0x41, 0x00, 0x0B])
    ),
    # loop { ref.test; drop; i32.const 0; br_if 0 }; terminates once but has a back edge.
    "loop-edge": module_with_body(
        bytes([0x00, 0x03, 0x40]) + SITE +
        bytes([0x41, 0x00, 0x0D, 0x00, 0x0B, 0x41, 0x00, 0x0B])
    ),
    # root carries one site and calls a second body that carries one site.
    "call-chain": module_multi(
        [
            bytes([0x00]) + SITE + bytes([0x10, 0x01, 0x1A, 0x41, 0x00, 0x0B]),
            bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B]),
        ],
        0,
    ),
    # root's if arm carries one site and calls a second body that carries one site.
    "branch-call": module_multi(
        [
            bytes([0x00, 0x41, 0x01, 0x04, 0x40]) + SITE +
            bytes([0x10, 0x01, 0x1A, 0x0B, 0x41, 0x00, 0x0B]),
            bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B]),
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
        print(f"gc-phase-c6: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c6: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c6: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c6_"))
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
        print(f"gc-phase-c6: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. Flat completed differential keeps the static bound.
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

    # 3. An if body takes the heavier arm, not the sum of both.
    doc = report("branch-if-else", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("if-else shape", doc.get("shape") == "branch-graph")
    check("if-else shape reason", doc.get("shape_reason") == "acyclic-branches")
    check("if-else site_count", doc.get("site_count") == 2)
    check("if-else static total", doc.get("static_cost_total") == 4)
    check("if-else expected", doc.get("expected_charge") == 2)
    check("if-else bound_kind", doc.get("bound_kind") == "branch-upper-bound")
    check("if-else bound", doc.get("bound") == 2)
    check("if-else reachable bodies", doc.get("reachable_body_count") == 1)
    check("if-else reachable sites", doc.get("reachable_site_count") == 2)
    check("if-else max executions", doc.get("max_body_executions") == 1)
    check("if-else charged", v8.get("metered", {}).get("charged") == "2")
    check("if-else status", doc.get("status") == "passed")

    # 4. A single-arm if, a block and a loop without a back edge are bounded.
    for fixture in ("branch-if", "branch-block", "loop-once"):
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} shape", doc.get("shape") == "branch-graph")
        check(f"{fixture} shape reason", doc.get("shape_reason") == "acyclic-branches")
        check(f"{fixture} bound_kind", doc.get("bound_kind") == "branch-upper-bound")
        check(f"{fixture} bound", doc.get("bound") == 2)
        check(f"{fixture} charged", v8.get("metered", {}).get("charged") == "2")
        check(f"{fixture} status", doc.get("status") == "passed")

    # 5. A budget below the branch bound is an expected difference.
    doc = report("branch-if", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("branch budget status", doc.get("status") == "expected-difference")
    check("branch budget assessment", v8.get("assessment") == "expected-difference")
    check("branch budget metered class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("branch budget charged", v8.get("metered", {}).get("charged") == "2")
    check("branch budget expected text",
          len(v8.get("expected_differences", [])) == 1)

    # 6. A loop back edge keeps the body unbounded even when it terminates.
    doc = report("loop-edge", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("loop-edge shape", doc.get("shape") == "control-flow")
    check("loop-edge reason", doc.get("shape_reason") == "loop-cycle")
    check("loop-edge bound_kind", doc.get("bound_kind") == "none")
    check("loop-edge bound", doc.get("bound") == 0)
    check("loop-edge reachable bodies", doc.get("reachable_body_count") == 0)
    check("loop-edge charged", v8.get("metered", {}).get("charged") == "2")
    check("loop-edge status", doc.get("status") == "passed")
    check("loop-edge static bound incomparable",
          any(i.get("engine") == "static" and i.get("field") == "bound"
              for i in doc.get("incomparable", [])))
    doc = report("loop-edge", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("loop-edge budget status", doc.get("status") == "expected-difference")
    check("loop-edge budget text",
          any("not attributable" in text
              for text in v8.get("expected_differences", [])))

    # 7. The call-graph shape is unchanged.
    doc = report("call-chain", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("call shape", doc.get("shape") == "call-graph")
    check("call shape reason", doc.get("shape_reason") == "acyclic-calls")
    check("call reachable bodies", doc.get("reachable_body_count") == 2)
    check("call reachable sites", doc.get("reachable_site_count") == 2)
    check("call edge count", doc.get("call_edge_count") == 1)
    check("call max executions", doc.get("max_body_executions") == 1)
    check("call expected", doc.get("expected_charge") == 4)
    check("call bound_kind", doc.get("bound_kind") == "reachable-call-cost")
    check("call bound", doc.get("bound") == 4)
    check("call charged", v8.get("metered", {}).get("charged") == "4")
    check("call status", doc.get("status") == "passed")

    # 8. A branch that calls a second body weighs both bodies.
    doc = report("branch-call", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("branch-call shape", doc.get("shape") == "branch-graph")
    check("branch-call reason", doc.get("shape_reason") == "acyclic-branches")
    check("branch-call reachable bodies", doc.get("reachable_body_count") == 2)
    check("branch-call reachable sites", doc.get("reachable_site_count") == 2)
    check("branch-call edges", doc.get("call_edge_count") == 1)
    check("branch-call max executions", doc.get("max_body_executions") == 1)
    check("branch-call expected", doc.get("expected_charge") == 4)
    check("branch-call bound", doc.get("bound") == 4)
    check("branch-call charged", v8.get("metered", {}).get("charged") == "4")
    check("branch-call status", doc.get("status") == "passed")

    # 9. Both runtimes: wasm5 reports semantics and its incomparable fields.
    doc = report("branch-if", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed")
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null", wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")

    # 10. wasm5 alone on a trap: semantics match without a classification claim.
    doc = report("flat-cast", "--engine", "wasm5")
    wasm5 = find_engine(doc, "wasm5") or {}
    check("wasm5 cast trapped", wasm5.get("metered", {}).get("trapped") is True)
    check("wasm5 cast assessment", wasm5.get("assessment") == "passed")

    # 11. Determinism and -o handling on a branch report.
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["branch-if"], metered["branch-if"],
                               "--export", "run", "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["branch-if"], metered["branch-if"],
                               "--export", "run", "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") == (doc2 or {}).get("run_sha256"))
    out_file = work / "branch-if.run.json"
    rc, out, err = run(cli, "gc-run", originals["branch-if"], metered["branch-if"],
                       "--export", "run", "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") == "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file status", written.get("status") == "passed")
        check("output file summary", out.strip().startswith("gc-run:"))
    rc, out, err = run(cli, "gc-run", originals["branch-if"], metered["branch-if"],
                       "--export", "run", "--engine", "v8", "-o", "-")
    check("output stdout exit", rc == 0, f"exit={rc}")

    # 12. Negative cases stay fail-closed.
    rc, _, err = run(cli, "gc-run", originals["flat-test"], originals["flat-test"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["flat-test"], metered["branch-if"], "--export", "run")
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

    # 13. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err, f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c6: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); recorded as a C4-C6 blocker")

    # 14. External validator agreement on every original and metered module.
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
        print(f"gc-phase-c6: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c6: not executed: wasm-tools unavailable")

    print(f"gc-phase-c6: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c6: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c6: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
