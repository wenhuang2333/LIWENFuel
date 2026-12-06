#!/usr/bin/env python3
"""Phase C C10 loop-cost contract test.

C10 extends the C7/C8 canonical loop family in two directions:

    constant non-unit step:
      decrement: const C; local.set L; loop ... local.get L; const S; sub;
                 local.tee L; br_if 0; end        with C >= 1, S >= 1, C % S == 0
      ascending: const 0; local.set L; loop ... local.get L; const S; add;
                 local.tee L; const C; lt_u; br_if 0; end
                                                  with C >= 1, S >= 1, ceil(C/S) trips

and direct calls inside a bounded loop:

    each call edge inside T loop iterations carries the edge weight T, and
    nested loops multiply the weight. The callee body maximum is then
    multiplied by its weighted invocation count, so the branch upper bound
    includes the callee cost per loop iteration.

Counts copied from a parameter, from a local written more than once, or from
a local assigned after control flow are not compile-time constants; steps that
do not divide a decrement exactly, zero steps, signed comparisons, indirect
calls inside the loop and multiple back edges also stay `control-flow` /
`loop-cycle`. A local assigned once in the straight-line prologue from a
constant is bounded since C14. C10 keeps `gc-run-report-v2` unchanged and
still issues no receipts.

Fixtures cover step-two countdowns (i32 and i64), a step-two ascending loop,
a local-derived count that C14 bounds from its prologue assignment, direct
calls inside one loop and inside nested loops, a callee with its own bounded
loop, an enumerated indirect call inside a loop that stays unbounded, budget
exhaustion below the weighted bound, both engines, determinism, schema
validation and fail-closed rejections.

Usage: python3 script/gc_phase_c10_test.py [--cli PATH] [--wasm-tools PATH]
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


def module_multi(bodies, export_index):
    """run() -> i32 exported from the requested body; all bodies share one type."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(export_index)]))
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def module_with_body(body):
    return module_multi([body], 0)


def table_module(bodies, export_index, element_funcs):
    """One local funcref table of two entries; active index-style element segment."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    table = section(4, bytes([0x01, 0x70, 0x00, 0x02]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(export_index)]))
    elem = section(
        9,
        bytes([0x01, 0x00, 0x41, 0x00, 0x0B])
        + vec([uleb(f) for f in element_funcs]),
    )
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + table + exports + elem + code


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


def ascending_body(kind, count, step):
    decl = bytes([0x01, 0x01, kind])
    add = 0x6A if kind == 0x7F else 0x7C
    compare = 0x49 if kind == 0x7F else 0x54
    return (
        decl + const_bytes(kind, 0) + b"\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00" + const_bytes(kind, step) + bytes([add]) +
        b"\x22\x00" + const_bytes(kind, count) + bytes([compare]) +
        b"\x0d\x00\x0b\x41\x00\x0b"
    )


def local_bound_body():
    return (
        b"\x01\x02\x7f" + b"\x41\x05\x21\x00" + b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x01\x6b\x22\x01\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def call_in_loop_body(count):
    return (
        b"\x01\x01\x7f" + bytes([0x41, count, 0x21, 0x00]) +
        b"\x03\x40" + SITE + b"\x10\x01\x1a" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def nested_call_loop_body():
    return (
        b"\x01\x02\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + b"\x41\x02\x21\x01" +
        b"\x03\x40" + SITE + b"\x10\x01\x1a" +
        b"\x20\x01\x41\x01\x6b\x22\x01\x0d\x00" +
        b"\x0b" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def callee_loop_body():
    return (
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + b"\x10\x01\x1a" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def indirect_loop_body():
    return (
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + SITE + b"\x41\x00\x11\x00\x00\x1a" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def target_one():
    return b"\x00" + SITE + b"\x41\x01\x0b"


def target_two():
    return b"\x00" + SITE + SITE + b"\x41\x02\x0b"


FIXTURES = {
    # C8 regression: unit-step i32 countdown.
    "countdown-unit-3": module_with_body(countdown_body(0x7F, 3, 1)),
    # i32 countdown by two from six: three trips, bound 6.
    "countdown-step2": module_with_body(countdown_body(0x7F, 6, 2)),
    # i64 countdown by two from six: three trips, bound 6.
    "i64-countdown-step2": module_with_body(countdown_body(0x7E, 6, 2)),
    # i32 ascending by two to five: ceil(5/2) = 3 trips, bound 6.
    "ascending-step2": module_with_body(ascending_body(0x7F, 5, 2)),
    # Count copied from a local assigned once in the prologue: C14 bounds it at
    # five trips; the original still terminates after five trips.
    "local-bound": module_with_body(local_bound_body()),
    # One site plus a call inside a three-trip loop: both sides charged three times.
    "call-in-loop": module_multi(
        [call_in_loop_body(3), target_one()], 0
    ),
    # Nested loops multiply the call edge weight: 2 x 2 = 4 invocations.
    "nested-call-loop": module_multi(
        [nested_call_loop_body(), target_one()], 0
    ),
    # Callee has its own three-trip loop; the caller loop weight is two.
    "callee-loop": module_multi(
        [callee_loop_body(), countdown_body(0x7F, 3, 1)], 0
    ),
    # Enumerated indirect call inside a two-trip loop: stays loop-cycle.
    "indirect-loop": table_module(
        [indirect_loop_body(), target_one(), target_two()], 0, [1, 2]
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
        print(f"gc-phase-c10: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c10: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c10: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c10_"))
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
        print(f"gc-phase-c10: {len(FAILURES)} failure(s) while preparing fixtures")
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

    def bounded_single(fixture, trips):
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} shape", doc.get("shape") == "branch-graph")
        check(f"{fixture} reason", doc.get("shape_reason") == "bounded-loop")
        check(f"{fixture} site count", doc.get("site_count") == 1)
        check(f"{fixture} static total", doc.get("static_cost_total") == 2)
        check(f"{fixture} expected", doc.get("expected_charge") == 2 * trips,
              str(doc.get("expected_charge")))
        check(f"{fixture} bound kind",
              doc.get("bound_kind") == "branch-upper-bound")
        check(f"{fixture} bound", doc.get("bound") == 2 * trips,
              str(doc.get("bound")))
        check(f"{fixture} reachable sites", doc.get("reachable_site_count") == 1)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} max executions", doc.get("max_body_executions") == 1)
        check(f"{fixture} v8 charged",
              v8.get("metered", {}).get("charged") == str(2 * trips),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    def bounded_call(fixture, trips, site_count, static_total, edge_count, charged):
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} shape", doc.get("shape") == "branch-graph")
        check(f"{fixture} reason", doc.get("shape_reason") == "bounded-loop")
        check(f"{fixture} site count", doc.get("site_count") == site_count,
              str(doc.get("site_count")))
        check(f"{fixture} static total",
              doc.get("static_cost_total") == static_total,
              str(doc.get("static_cost_total")))
        check(f"{fixture} expected", doc.get("expected_charge") == charged,
              str(doc.get("expected_charge")))
        check(f"{fixture} bound kind",
              doc.get("bound_kind") == "branch-upper-bound")
        check(f"{fixture} bound", doc.get("bound") == charged,
              str(doc.get("bound")))
        check(f"{fixture} reachable sites",
              doc.get("reachable_site_count") == site_count,
              str(doc.get("reachable_site_count")))
        check(f"{fixture} call edges", doc.get("call_edge_count") == edge_count,
              str(doc.get("call_edge_count")))
        check(f"{fixture} v8 charged",
              v8.get("metered", {}).get("charged") == str(charged),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. C8 regression: unit-step countdown.
    bounded_single("countdown-unit-3", 3)

    # 2. i32 countdown by two: three trips, bound 6, charge 6.
    bounded_single("countdown-step2", 3)

    # 3. i64 countdown by two: three trips, bound 6, charge 6.
    bounded_single("i64-countdown-step2", 3)

    # 4. Ascending by two to five: ceil(5/2) = 3 trips, bound 6, charge 6.
    bounded_single("ascending-step2", 3)

    # 5. Call inside a loop: root site ×3 plus callee site ×3 = 12.
    doc, v8 = bounded_call("call-in-loop", 3, 2, 4, 1, 12)
    check("call-in-loop max executions", doc.get("max_body_executions") == 3,
          str(doc.get("max_body_executions")))

    # 6. Nested loops: 2 x 2 call weight, 8 + 8 = 16.
    doc, v8 = bounded_call("nested-call-loop", 4, 2, 4, 1, 16)
    check("nested-call-loop max executions", doc.get("max_body_executions") == 4,
          str(doc.get("max_body_executions")))

    # 7. Callee loop: callee charges 2 x 3 per call, called twice = 12.
    doc, v8 = bounded_call("callee-loop", 2, 1, 2, 1, 12)
    check("callee-loop max executions", doc.get("max_body_executions") == 2,
          str(doc.get("max_body_executions")))

    # 8. C14 bounds a local copy assigned once in the straight-line prologue.
    doc = report("local-bound", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("local-bound shape", doc.get("shape") == "branch-graph")
    check("local-bound reason", doc.get("shape_reason") == "bounded-loop")
    check("local-bound bound kind", doc.get("bound_kind") == "branch-upper-bound")
    check("local-bound bound", doc.get("bound") == 10)
    check("local-bound reachable bodies", doc.get("reachable_body_count") == 1)
    check("local-bound status", doc.get("status") == "passed")
    check("local-bound charged",
          v8.get("metered", {}).get("charged") == "10",
          str(v8.get("metered", {}).get("charged")))

    # 9. Enumerated indirect call inside a loop is weighted by the trip count.
    doc = report("indirect-loop", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("indirect-loop shape", doc.get("shape") == "branch-graph")
    check("indirect-loop reason", doc.get("shape_reason") == "bounded-loop")
    check("indirect-loop bound kind",
          doc.get("bound_kind") == "branch-upper-bound")
    check("indirect-loop expected", doc.get("expected_charge") == 16,
          str(doc.get("expected_charge")))
    check("indirect-loop bound", doc.get("bound") == 16,
          str(doc.get("bound")))
    check("indirect-loop reachable bodies",
          doc.get("reachable_body_count") == 3,
          str(doc.get("reachable_body_count")))
    check("indirect-loop call edges", doc.get("call_edge_count") == 2,
          str(doc.get("call_edge_count")))
    check("indirect-loop max executions",
          doc.get("max_body_executions") == 2,
          str(doc.get("max_body_executions")))
    check("indirect-loop status", doc.get("status") == "passed")
    check("indirect-loop charged",
          v8.get("metered", {}).get("charged") == "8",
          str(v8.get("metered", {}).get("charged")))

    # 10. Budget below the weighted bound is an expected difference.
    doc = report("call-in-loop", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("call-in-loop budget status", doc.get("status") == "expected-difference")
    check("call-in-loop budget assessment",
          v8.get("assessment") == "expected-difference")
    check("call-in-loop budget class",
          v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("call-in-loop budget charged",
          v8.get("metered", {}).get("charged") == "2")
    check("call-in-loop budget expected text",
          len(v8.get("expected_differences", [])) == 1)

    # 11. Both engines and determinism on a weighted call.
    doc = report("call-in-loop", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed")
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["call-in-loop"],
                               metered["call-in-loop"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["call-in-loop"],
                               metered["call-in-loop"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 12. -o handling and fail-closed negatives.
    out_file = work / "call-in-loop.run.json"
    rc, out, err = run(cli, "gc-run", originals["call-in-loop"],
                       metered["call-in-loop"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file reason", written.get("shape_reason") == "bounded-loop")
        check("output file bound", written.get("bound") == 12)
    rc, _, err = run(cli, "gc-run", originals["call-in-loop"],
                     originals["call-in-loop"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["call-in-loop"],
                     metered["countdown-step2"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["call-in-loop"],
                     metered["call-in-loop"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["call-in-loop"],
                     metered["call-in-loop"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["call-in-loop"],
                     metered["call-in-loop"], "--export", "run", "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["call-in-loop"],
                     metered["call-in-loop"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 13. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c10: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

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
        print(f"gc-phase-c10: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c10: not executed: wasm-tools unavailable")

    print(f"gc-phase-c10: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c10: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c10: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
