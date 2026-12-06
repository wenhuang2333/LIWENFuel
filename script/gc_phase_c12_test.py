#!/usr/bin/env python3
"""Phase C C12 parameter-bound loop contract test.

C12 extends the C10/C11 canonical loop family with loop bounds taken from the
exported function's i32 parameter when the invocation supplies the value:

    decrement: local.get P; local.set L; loop ... local.get L; const S;
               sub; local.tee L; br_if 0; end
    ascending: const 0; local.set L; loop ... local.get L; const S; add;
               local.tee L; local.get P; lt_u; br_if 0; end

P must be an i32 parameter, must not be written anywhere in the body, and its
argument must be a decimal integer in 1..2^31-1. Without an argument, or with
a written parameter, a non-divisible countdown or an i64 parameter, the loop
stays `control-flow` / `loop-cycle`. Only the exported function body has
known parameter values; loops in callees stay unbounded.

The bound is tied to the supplied invocation. `gc-run` already records the
arguments in the report, so the schema is unchanged. Fixtures cover parameter
countdowns, a parameter ascending bound, a one-trip boundary, a written
parameter that stays unbounded, a C11 indirect-call regression, budget
exhaustion, both engines, determinism, output files, schema validation and
fail-closed rejections.

Usage: python3 script/gc_phase_c12_test.py [--cli PATH] [--wasm-tools PATH]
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


def param_module(body):
    """run(i32) -> i32; one function body with one i32 parameter."""
    types = section(1, vec([bytes([0x60, 0x01, 0x7F, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def table_module(bodies, export_index, element_funcs):
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    table = section(4, bytes([0x01, 0x70, 0x00, 0x02]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(export_index)]))
    elem = bytes([0x01, 0x00, 0x41, 0x00, 0x0B])
    elem += vec([uleb(f) for f in element_funcs])
    elements = section(9, elem)
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + table + exports + elements + code


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def param_countdown(step):
    return (
        b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01" + bytes([0x41, step, 0x6B, 0x22, 0x01, 0x0D, 0x00]) +
        b"\x0B\x41\x00\x0B"
    )


def param_ascending(step):
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01" + bytes([0x41, step, 0x6A, 0x22, 0x01]) +
        b"\x20\x00\x49\x0D\x00" +
        b"\x0B\x41\x00\x0B"
    )


def param_mutated():
    return (
        b"\x01\x01\x7f" + b"\x41\x07\x21\x00" +
        b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x01\x6B\x22\x01\x0D\x00" +
        b"\x0B\x41\x00\x0B"
    )


def indirect_loop_body(index):
    return (
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + SITE + b"\x41" + bytes([index, 0x11, 0x00, 0x00, 0x1A]) +
        b"\x20\x00\x41\x01\x6B\x22\x00\x0D\x00" +
        b"\x0B\x41\x00\x0B"
    )


def target_one():
    return b"\x00" + SITE + b"\x41\x01\x0B"


def target_two():
    return b"\x00" + SITE + SITE + b"\x41\x02\x0B"


FIXTURES = {
    # Parameter countdown by two from six: three trips.
    "param-countdown": param_module(param_countdown(2)),
    # Parameter ascending bound five by two: ceil(5/2) = 3 trips.
    "param-ascending": param_module(param_ascending(2)),
    # One-trip boundary: countdown by one from one.
    "param-one": param_module(param_countdown(1)),
    # The parameter is written before the loop: stays unbounded.
    "param-mutated": param_module(param_mutated()),
    # C11 regression: enumerated indirect call inside a two-trip loop.
    "indirect-loop-one": table_module(
        [indirect_loop_body(0), target_one(), target_two()], 0, [1, 2]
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
        print(f"gc-phase-c12: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c12: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c12: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c12_"))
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
        print(f"gc-phase-c12: {len(FAILURES)} failure(s) while preparing fixtures")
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

    def bounded_param(fixture, argument, bound):
        doc = report(fixture, "--arg", argument, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} arguments", doc.get("arguments") == [argument],
              str(doc.get("arguments")))
        check(f"{fixture} shape", doc.get("shape") == "branch-graph",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "bounded-loop",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind",
              doc.get("bound_kind") == "branch-upper-bound",
              doc.get("bound_kind"))
        check(f"{fixture} static total", doc.get("static_cost_total") == 2,
              str(doc.get("static_cost_total")))
        check(f"{fixture} expected", doc.get("expected_charge") == bound,
              str(doc.get("expected_charge")))
        check(f"{fixture} bound", doc.get("bound") == bound,
              str(doc.get("bound")))
        check(f"{fixture} site count", doc.get("site_count") == 1)
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 1)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} max executions",
              doc.get("max_body_executions") == 1)
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged", v8.get("metered", {}).get("charged") == str(bound),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. Parameter countdown: 6/2 = 3 trips, bound 6.
    bounded_param("param-countdown", "6", 6)

    # 2. Parameter ascending bound: ceil(5/2) = 3 trips, bound 6.
    bounded_param("param-ascending", "5", 6)

    # 3. One-trip boundary: countdown by one from one.
    bounded_param("param-one", "1", 2)

    # 4. A written parameter stays unbounded; the five-trip loop charges 14.
    doc = report("param-mutated", "--arg", "6", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("param-mutated shape", doc.get("shape") == "control-flow",
          doc.get("shape"))
    check("param-mutated reason", doc.get("shape_reason") == "loop-cycle",
          doc.get("shape_reason"))
    check("param-mutated bound kind", doc.get("bound_kind") == "none")
    check("param-mutated bound", doc.get("bound") == 0)
    check("param-mutated reachable bodies",
          doc.get("reachable_body_count") == 0)
    check("param-mutated status", doc.get("status") == "passed")
    check("param-mutated charged",
          v8.get("metered", {}).get("charged") == "14",
          str(v8.get("metered", {}).get("charged")))

    # 5. C11 regression: enumerated indirect call inside a loop, bound 16.
    doc = report("indirect-loop-one", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("indirect-loop-one shape", doc.get("shape") == "branch-graph")
    check("indirect-loop-one reason",
          doc.get("shape_reason") == "bounded-loop")
    check("indirect-loop-one bound kind",
          doc.get("bound_kind") == "branch-upper-bound")
    check("indirect-loop-one static", doc.get("static_cost_total") == 8)
    check("indirect-loop-one expected", doc.get("expected_charge") == 16)
    check("indirect-loop-one bound", doc.get("bound") == 16)
    check("indirect-loop-one site count", doc.get("site_count") == 4)
    check("indirect-loop-one call edges", doc.get("call_edge_count") == 2)
    check("indirect-loop-one max executions",
          doc.get("max_body_executions") == 2)
    check("indirect-loop-one status", doc.get("status") == "passed")
    check("indirect-loop-one charged",
          v8.get("metered", {}).get("charged") == "8",
          str(v8.get("metered", {}).get("charged")))

    # 6. Budget below the parameter bound is an expected difference.
    doc = report("param-countdown", "--arg", "6", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 7. Both engines and determinism on a parameter-bounded loop.
    doc = report("param-countdown", "--arg", "6", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["param-countdown"],
                               metered["param-countdown"], "--export", "run",
                               "--arg", "6", "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["param-countdown"],
                               metered["param-countdown"], "--export", "run",
                               "--arg", "6", "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 8. -o handling and fail-closed negatives.
    out_file = work / "param-countdown.run.json"
    rc, out, err = run(cli, "gc-run", originals["param-countdown"],
                       metered["param-countdown"], "--export", "run",
                       "--arg", "6", "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 6)
        check("output file arguments", written.get("arguments") == ["6"])
    rc, _, err = run(cli, "gc-run", originals["param-countdown"],
                     originals["param-countdown"], "--export", "run", "--arg", "6")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["param-countdown"],
                     metered["indirect-loop-one"], "--export", "run", "--arg", "6")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["param-countdown"],
                     metered["param-countdown"], "--export", "absent", "--arg", "6")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["param-countdown"],
                     metered["param-countdown"], "--export", "run",
                     "--arg", "6", "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["param-countdown"],
                     metered["param-countdown"], "--export", "run",
                     "--arg", "6", "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["param-countdown"],
                     metered["param-countdown"], "--export", "run",
                     "--arg", "6", "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 9. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c12: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

    # 10. External validator agreement on every original and metered module.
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
        print(f"gc-phase-c12: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c12: not executed: wasm-tools unavailable")

    print(f"gc-phase-c12: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c12: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c12: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
