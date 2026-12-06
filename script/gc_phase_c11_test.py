#!/usr/bin/env python3
"""Phase C C11 tail-call and loop-indirect contract test.

C11 extends the C9 call graph and the C10 loop weights in two directions:

    tail calls:
      `return_call` is a direct call edge; `return_call_indirect` enumerates
      its static target set exactly like `call_indirect`; `call_ref` and
      `return_call_ref` stay `indirect-call`. Direct `return_call` inside a
      canonical loop carries the loop trip weight. `return_call_indirect`
      inside a canonical loop stays `loop-cycle`.

    loop-contained indirect calls:
      an enumerable `call_indirect` inside a canonical loop joins the call
      graph, and every target edge is weighted by the loop trip count. A
      non-enumerable (passive, exported, imported, mutable) target set stays
      `indirect-call`.

Both v8 and wasm5 execute the C11 tail-call fixtures in this environment,
so the contract drives tail calls at runtime instead of only analysing them.
The static values are conservative: a `return_call` leaves the loop early,
so a loop body may charge less than its weighted bound. `gc-run-report-v2`
and the default profile are unchanged.

Fixtures cover an indirect call inside a two-trip loop for the first and the
second target, two indirect sites in one loop, a passive target set, a direct
tail call, a tail call inside a loop, an enumerated `return_call_indirect`,
`return_call_indirect` inside a loop, an imported tail target, the C10
step-two regression, budget exhaustion, both engines, determinism, output
files, schema validation and fail-closed rejections.

Usage: python3 script/gc_phase_c11_test.py [--cli PATH] [--wasm-tools PATH]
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


def module_multi(bodies, export_index):
    """run() -> i32 exported from the requested body; all bodies share one type."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(export_index)]))
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def table_module(bodies, export_index, element_funcs, active=True):
    """One local funcref table of two entries; active or passive element segment."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    table = section(4, bytes([0x01, 0x70, 0x00, 0x02]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(export_index)]))
    if active:
        elem = bytes([0x01, 0x00, 0x41, 0x00, 0x0B])
    else:
        elem = bytes([0x01, 0x01, 0x00])
    elem += vec([uleb(f) for f in element_funcs])
    elements = section(9, elem)
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + table + exports + elements + code


def module_imported_tail():
    """One imported () -> i32; the defined function tail-calls it."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    imports = section(2, vec([name("m") + name("f") + bytes([0x00]) + uleb(0)]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(1)]))
    body = b"\x00" + SITE + b"\x12\x00\x0b"
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + imports + funcs + exports + code


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def const_bytes(kind, value):
    op = 0x41 if kind == 0x7F else 0x42
    return bytes([op, value])


def countdown_body(kind, count, step):
    decl = bytes([0x01, 0x01, kind])
    if kind == 0x7F:
        tail = b"\x20\x00" + const_bytes(kind, step) + b"\x6b\x22\x00\x0d\x00"
    else:
        tail = b"\x20\x00" + const_bytes(kind, step) + b"\x7d\x22\x00\x50\x45\x0d\x00"
    return (
        decl + const_bytes(kind, count) + b"\x21\x00" +
        b"\x03\x40" + SITE + tail + b"\x0b\x41\x00\x0b"
    )


def indirect_loop_body(index):
    """Two-trip loop with one call_indirect site per iteration."""
    return (
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + SITE + b"\x41" + bytes([index, 0x11, 0x00, 0x00, 0x1a]) +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def indirect_loop_two_sites():
    """Two-trip loop with two call_indirect sites per iteration."""
    return (
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x41\x00\x11\x00\x00\x1a" + b"\x41\x01\x11\x00\x00\x1a" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def target_one():
    return b"\x00" + SITE + b"\x41\x01\x0b"


def target_two():
    return b"\x00" + SITE + SITE + b"\x41\x02\x0b"


def direct_tail_body():
    return b"\x00" + SITE + b"\x12\x01\x0b"


def direct_tail_loop_body():
    return (
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + SITE + b"\x12\x01" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def indirect_tail_body():
    return b"\x00\x41\x00\x13\x00\x00\x0b"


def indirect_tail_loop_body():
    return (
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + SITE + b"\x41\x00\x13\x00\x00" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


FIXTURES = {
    # C10 regression: step-two countdown to zero.
    "countdown-step2": module_multi([countdown_body(0x7F, 6, 2)], 0),
    # Two-trip loop, call_indirect index 0: runtime picks target one.
    "indirect-loop-one": table_module(
        [indirect_loop_body(0), target_one(), target_two()], 0, [1, 2]
    ),
    # Same module but index 1: runtime picks the two-site target.
    "indirect-loop-second": table_module(
        [indirect_loop_body(1), target_one(), target_two()], 0, [1, 2]
    ),
    # Two indirect sites per iteration: every site enumerates both targets.
    "indirect-loop-two-sites": table_module(
        [indirect_loop_two_sites(), target_one(), target_two()], 0, [1, 2]
    ),
    # Passive element segment: no static target set, call traps.
    "indirect-loop-passive": table_module(
        [indirect_loop_body(0), target_one()], 0, [1], active=False
    ),
    # Direct tail call joins the call graph.
    "tail-direct": module_multi([direct_tail_body(), target_one()], 0),
    # Direct tail call inside a two-trip loop: weighted, but exits after one.
    "tail-loop": module_multi([direct_tail_loop_body(), target_one()], 0),
    # Enumerated return_call_indirect: two targets join the call graph.
    "tail-indirect": table_module(
        [indirect_tail_body(), target_one(), target_two()], 0, [1, 2]
    ),
    # Enumerated return_call_indirect inside a loop stays loop-cycle.
    "tail-indirect-loop": table_module(
        [indirect_tail_loop_body(), target_one(), target_two()], 0, [1, 2]
    ),
    # Tail call to an imported function stays import-call.
    "tail-imported": module_imported_tail(),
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
    for item in doc.get("engines", []):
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
        print(f"gc-phase-c11: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c11: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c11: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c11_"))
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
        print(f"gc-phase-c11: {len(FAILURES)} failure(s) while preparing fixtures")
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

    def bounded_loop(doc, static_total, expected, site_count, reachable, edges, max_exec):
        check("shape", doc.get("shape") == "branch-graph", doc.get("shape"))
        check("reason", doc.get("shape_reason") == "bounded-loop",
              doc.get("shape_reason"))
        check("bound kind", doc.get("bound_kind") == "branch-upper-bound",
              doc.get("bound_kind"))
        check("static total", doc.get("static_cost_total") == static_total,
              str(doc.get("static_cost_total")))
        check("expected", doc.get("expected_charge") == expected,
              str(doc.get("expected_charge")))
        check("bound", doc.get("bound") == expected, str(doc.get("bound")))
        check("site count", doc.get("site_count") == site_count,
              str(doc.get("site_count")))
        check("reachable bodies", doc.get("reachable_body_count") == reachable,
              str(doc.get("reachable_body_count")))
        check("reachable sites", doc.get("reachable_site_count") == site_count,
              str(doc.get("reachable_site_count")))
        check("call edges", doc.get("call_edge_count") == edges,
              str(doc.get("call_edge_count")))
        check("max executions", doc.get("max_body_executions") == max_exec,
              str(doc.get("max_body_executions")))

    # 1. C10 regression: step-two countdown.
    doc = report("countdown-step2", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    bounded_loop(doc, 2, 6, 1, 1, 0, 1)
    check("countdown status", doc.get("status") == "passed")
    check("countdown charged", v8.get("metered", {}).get("charged") == "6",
          str(v8.get("metered", {}).get("charged")))

    # 2. Loop-contained indirect call, index 0: bound 16, charge 8.
    doc = report("indirect-loop-one", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    bounded_loop(doc, 8, 16, 4, 3, 2, 2)
    check("indirect-one status", doc.get("status") == "passed")
    check("indirect-one charged", v8.get("metered", {}).get("charged") == "8",
          str(v8.get("metered", {}).get("charged")))

    # 3. Same bound, second target: runtime charge 12.
    doc = report("indirect-loop-second", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    bounded_loop(doc, 8, 16, 4, 3, 2, 2)
    check("indirect-second status", doc.get("status") == "passed")
    check("indirect-second charged", v8.get("metered", {}).get("charged") == "12",
          str(v8.get("metered", {}).get("charged")))

    # 4. Two indirect sites per iteration: four edges, max executions 4.
    doc = report("indirect-loop-two-sites", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    bounded_loop(doc, 8, 28, 4, 3, 4, 4)
    check("indirect-two-sites status", doc.get("status") == "passed")
    check("indirect-two-sites charged", v8.get("metered", {}).get("charged") == "16",
          str(v8.get("metered", {}).get("charged")))

    # 5. Passive target set inside a loop stays indirect-call and traps.
    doc = report("indirect-loop-passive", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("passive shape", doc.get("shape") == "control-flow", doc.get("shape"))
    check("passive reason", doc.get("shape_reason") == "indirect-call",
          doc.get("shape_reason"))
    check("passive bound kind", doc.get("bound_kind") == "none")
    check("passive bound", doc.get("bound") == 0)
    check("passive reachable bodies", doc.get("reachable_body_count") == 0)
    check("passive call edges", doc.get("call_edge_count") == 0)
    check("passive status", doc.get("status") == "passed")
    check("passive trapped", v8.get("metered", {}).get("trapped") is True)
    check("passive class", v8.get("metered", {}).get("class") == "guest_trap",
          str(v8.get("metered", {}).get("class")))
    check("passive charged", v8.get("metered", {}).get("charged") == "2",
          str(v8.get("metered", {}).get("charged")))

    # 6. Direct tail call joins the call graph and runs on v8.
    doc = report("tail-direct", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("tail-direct shape", doc.get("shape") == "call-graph", doc.get("shape"))
    check("tail-direct reason", doc.get("shape_reason") == "acyclic-calls",
          doc.get("shape_reason"))
    check("tail-direct bound kind",
          doc.get("bound_kind") == "reachable-call-cost")
    check("tail-direct static", doc.get("static_cost_total") == 4)
    check("tail-direct expected", doc.get("expected_charge") == 4)
    check("tail-direct bound", doc.get("bound") == 4)
    check("tail-direct site count", doc.get("site_count") == 2)
    check("tail-direct reachable bodies", doc.get("reachable_body_count") == 2)
    check("tail-direct call edges", doc.get("call_edge_count") == 1)
    check("tail-direct max executions", doc.get("max_body_executions") == 1)
    check("tail-direct status", doc.get("status") == "passed")
    check("tail-direct executed", v8.get("metered", {}).get("executed") is True)
    check("tail-direct class", v8.get("metered", {}).get("class") == "completed")
    check("tail-direct result", v8.get("metered", {}).get("result") == "1")
    check("tail-direct charged", v8.get("metered", {}).get("charged") == "4",
          str(v8.get("metered", {}).get("charged")))

    # 7. Direct tail call inside a loop: weighted bound 8, executes once.
    doc = report("tail-loop", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    bounded_loop(doc, 4, 8, 2, 2, 1, 2)
    check("tail-loop status", doc.get("status") == "passed")
    check("tail-loop executed", v8.get("metered", {}).get("executed") is True)
    check("tail-loop charged", v8.get("metered", {}).get("charged") == "4",
          str(v8.get("metered", {}).get("charged")))

    # 8. Enumerated return_call_indirect joins both targets; runtime picks one.
    doc = report("tail-indirect", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("tail-indirect shape", doc.get("shape") == "call-graph",
          doc.get("shape"))
    check("tail-indirect reason", doc.get("shape_reason") == "acyclic-calls")
    check("tail-indirect bound kind",
          doc.get("bound_kind") == "reachable-call-upper-bound")
    check("tail-indirect static", doc.get("static_cost_total") == 6)
    check("tail-indirect expected", doc.get("expected_charge") == 6)
    check("tail-indirect bound", doc.get("bound") == 6)
    check("tail-indirect site count", doc.get("site_count") == 3)
    check("tail-indirect reachable bodies", doc.get("reachable_body_count") == 3)
    check("tail-indirect call edges", doc.get("call_edge_count") == 2)
    check("tail-indirect max executions", doc.get("max_body_executions") == 1)
    check("tail-indirect status", doc.get("status") == "passed")
    check("tail-indirect charged", v8.get("metered", {}).get("charged") == "2",
          str(v8.get("metered", {}).get("charged")))

    # 9. return_call_indirect inside a loop stays loop-cycle, but executes.
    doc = report("tail-indirect-loop", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("tail-indirect-loop shape", doc.get("shape") == "control-flow",
          doc.get("shape"))
    check("tail-indirect-loop reason", doc.get("shape_reason") == "loop-cycle",
          doc.get("shape_reason"))
    check("tail-indirect-loop bound kind", doc.get("bound_kind") == "none")
    check("tail-indirect-loop reachable bodies",
          doc.get("reachable_body_count") == 0)
    check("tail-indirect-loop call edges", doc.get("call_edge_count") == 0)
    check("tail-indirect-loop status", doc.get("status") == "passed")
    check("tail-indirect-loop executed",
          v8.get("metered", {}).get("executed") is True)
    check("tail-indirect-loop charged",
          v8.get("metered", {}).get("charged") == "4",
          str(v8.get("metered", {}).get("charged")))

    # 10. Tail call to an imported function is rejected before execution.
    doc = report("tail-imported", "--engine", "v8", expected_rc=3)
    v8 = find_engine(doc, "v8") or {}
    check("tail-imported shape", doc.get("shape") == "control-flow",
          doc.get("shape"))
    check("tail-imported reason", doc.get("shape_reason") == "import-call",
          doc.get("shape_reason"))
    check("tail-imported bound kind", doc.get("bound_kind") == "none")
    check("tail-imported status", doc.get("status") == "not-executed")
    check("tail-imported assessment", v8.get("assessment") == "not-executed")

    # 11. Budget below the weighted bound is an expected difference.
    doc = report("indirect-loop-one", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 12. Both engines execute loop-indirect and tail-direct modules.
    for fixture in ("indirect-loop-one", "tail-direct"):
        doc = report(fixture, "--engine", "both")
        check(f"{fixture} both engines", len(doc.get("engines", [])) == 2)
        wasm5 = find_engine(doc, "wasm5") or {}
        check(f"{fixture} wasm5 assessment",
              wasm5.get("assessment") == "passed",
              str(wasm5.get("assessment")))
        check(f"{fixture} wasm5 comparable", wasm5.get("comparable") ==
              {"semantics": True, "ledger": False, "trap_class": False})
        check(f"{fixture} wasm5 fuel null",
              wasm5.get("metered", {}).get("fuel_before") == "null")
        check(f"{fixture} status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["tail-direct"],
                               metered["tail-direct"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["tail-direct"],
                               metered["tail-direct"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 13. -o handling and fail-closed negatives.
    out_file = work / "tail-direct.run.json"
    rc, out, err = run(cli, "gc-run", originals["tail-direct"],
                       metered["tail-direct"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "call-graph")
        check("output file bound", written.get("bound") == 4)
    rc, _, err = run(cli, "gc-run", originals["tail-direct"],
                     originals["tail-direct"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["tail-direct"],
                     metered["countdown-step2"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["tail-direct"],
                     metered["tail-direct"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["tail-direct"],
                     metered["tail-direct"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["tail-direct"],
                     metered["tail-direct"], "--export", "run", "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["tail-direct"],
                     metered["tail-direct"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 14. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c11: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

    # 15. External validator agreement on every original and metered module.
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
                    print(f"  FAIL wasm-tools validate {path.name}: "
                          f"{proc.stderr.strip()[:120]}")
        check("external validator agreement", accepted == total,
              f"{accepted}/{total}")
        print(f"gc-phase-c11: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c11: not executed: wasm-tools unavailable")

    print(f"gc-phase-c11: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c11: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c11: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
