#!/usr/bin/env python3
"""Phase C C33 i32 parameter leaf window contract test.

C33 freezes the i32-parameter leaf inside the i64 expression window. C12
already binds an exported function's i32 parameters to `--arg` values when
the body never writes them, and C13-C19 already propagate constant tuples to
callees that are not exported, in an element segment or referenced by a
constant `ref.func`. C30 already turns a known i32 local value into an i32
leaf of the i64 window. C33 exercises the composition: `local.get P`
followed by `i64.extend_i32_s`/`i64.extend_i32_u` enters the i64 window as
an i32 leaf, may pass through 0x6A..0x78 i32 binary arithmetic first, and
must still be extended before it can close the window. A parameter without
an argument or a written parameter stays unknown; since C38 a zero argument
is known, so the bound p+1 = 1 is one trip.

Fixtures cover a root parameter bound, root parameter arithmetic, a root
parameter countdown init, a zero argument, a written parameter and a
propagated callee parameter. They also cover budget exhaustion, both
engines, determinism, output files, schema validation and fail-closed
rejections.

Usage: python3 script/gc_phase_c33_test.py [--cli PATH] [--wasm-tools PATH]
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
    """`run(i32) -> i32`, single function body."""
    types = section(1, vec([bytes([0x60, 0x01, 0x7F, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def call_module(root_body, helper_body):
    """`run() -> i32` calling one `(i32) -> i32` helper."""
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x01, 0x7F, 0x01, 0x7F]),
        ]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([uleb(len(root_body)) + root_body, uleb(len(helper_body)) + helper_body]),
    )
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def ascending(bound_expr):
    # Counter local 1 (param 0 is the i32 parameter); step 2.
    return (
        b"\x01\x01\x7e" + b"\x42\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x42\x02\x7c\x22\x01" + bound_expr +
        b"\x54\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i32_param_bound():
    # (5 + 1) = 6 as the ascending bound.
    return ascending(b"\x20\x00\xad\x42\x01\x7c")


def i32_param_arith():
    # (5 + 3) = 8 as the ascending bound.
    return ascending(b"\x20\x00\x41\x03\x6a\xad")


def i32_param_init():
    # The extended parameter is the countdown init; step 2 -> 3 trips.
    return (
        b"\x01\x01\x7e" + b"\x20\x00\xad\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x42\x02\x7d\x22\x01\x50\x45\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i32_param_written():
    # The body writes parameter 0, so the leaf stays unknown.
    return (
        b"\x01\x01\x7e" + b"\x41\x07\x21\x00" + b"\x42\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\xad\x42\x01\x7c" +
        b"\x54\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i32_param_callee():
    # The root passes 5 to a non-exported helper whose i64 bound is param + 1.
    helper = ascending(b"\x20\x00\xad\x42\x01\x7c")
    root = b"\x00" + b"\x41\x05\x10\x01\x0b"
    return call_module(root, helper)


FIXTURES = {
    "i32-param-bound": (param_module(i32_param_bound()), "5"),
    "i32-param-arith": (param_module(i32_param_arith()), "5"),
    "i32-param-init": (param_module(i32_param_init()), "6"),
    "i32-param-zero": (param_module(i32_param_bound()), "0"),
    "i32-param-written": (param_module(i32_param_written()), "5"),
    "i32-param-callee": (i32_param_callee(), None),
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


def check(name_, condition, detail=""):
    global CASES
    CASES += 1
    if condition:
        return True
    FAILURES.append((name_, detail))
    print(f"  FAIL {name_}: {detail}")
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
        print(f"gc-phase-c33: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c33: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c33: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c33_"))
    originals = {}
    metered = {}
    for fixture, (payload, _) in FIXTURES.items():
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        if not check(f"instrument {fixture}", rc == 0, f"exit={rc} {err.strip()[:160]}"):
            continue
        originals[fixture] = original
        metered[fixture] = target
    if len(metered) != len(FIXTURES):
        print(f"gc-phase-c33: {len(FAILURES)} failure(s) while preparing fixtures")
        return 1

    def report(fixture, *extra, expected_rc=0):
        argument = FIXTURES[fixture][1]
        arg_extra = ("--arg", argument) if argument is not None else ()
        rc, doc, out, err = run_json(
            cli, "gc-run", originals[fixture], metered[fixture], "--export", "run",
            "--json", *arg_extra, *extra
        )
        check(f"gc-run {fixture} exit", rc == expected_rc,
              f"exit={rc} expected={expected_rc} {err.strip()[:160]}")
        check(f"gc-run {fixture} JSON", doc is not None, out.strip()[:160])
        if doc is not None and schema is not None:
            errors = list(schema.iter_errors(doc))
            check(f"gc-run {fixture} schema", not errors,
                  "; ".join(e.message for e in errors[:3]))
        return doc or {}

    def bounded(
        fixture, argument, bound, charge, edges, executions, static, sites, bodies,
    ):
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        if argument is None:
            check(f"{fixture} arguments", doc.get("arguments") == [],
                  str(doc.get("arguments")))
        else:
            check(f"{fixture} arguments", doc.get("arguments") == [argument],
                  str(doc.get("arguments")))
        check(f"{fixture} shape", doc.get("shape") == "branch-graph",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "bounded-loop",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind",
              doc.get("bound_kind") == "branch-upper-bound",
              doc.get("bound_kind"))
        check(f"{fixture} static", doc.get("static_cost_total") == static,
              str(doc.get("static_cost_total")))
        check(f"{fixture} expected", doc.get("expected_charge") == bound,
              str(doc.get("expected_charge")))
        check(f"{fixture} bound", doc.get("bound") == bound,
              str(doc.get("bound")))
        check(f"{fixture} site count", doc.get("site_count") == sites,
              str(doc.get("site_count")))
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == bodies,
              str(doc.get("reachable_body_count")))
        check(f"{fixture} reachable sites",
              doc.get("reachable_site_count") == sites,
              str(doc.get("reachable_site_count")))
        check(f"{fixture} call edges", doc.get("call_edge_count") == edges,
              str(doc.get("call_edge_count")))
        check(f"{fixture} max executions",
              doc.get("max_body_executions") == executions,
              str(doc.get("max_body_executions")))
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged", v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    def unbounded(fixture, argument, charge):
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} arguments", doc.get("arguments") == [argument],
              str(doc.get("arguments")))
        check(f"{fixture} shape", doc.get("shape") == "control-flow",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "loop-cycle",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind", doc.get("bound_kind") == "none")
        check(f"{fixture} bound", doc.get("bound") == 0)
        check(f"{fixture} expected", doc.get("expected_charge") == 2,
              str(doc.get("expected_charge")))
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 0)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged", v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. Root i32 parameters enter the i64 window through the extension.
    bounded("i32-param-bound", "5", 6, 6, 0, 1, 2, 1, 1)
    bounded("i32-param-arith", "5", 8, 8, 0, 1, 2, 1, 1)
    bounded("i32-param-init", "6", 6, 6, 0, 1, 2, 1, 1)

    # 2. Propagated callee i32 parameters enter the same window.
    bounded("i32-param-callee", None, 6, 6, 1, 1, 2, 1, 2)

    # 3. Zero and written parameters stay unknown.
    bounded("i32-param-zero", "0", 2, 2, 0, 1, 2, 1, 1)
    unbounded("i32-param-written", "5", 8)

    # 4. Budget below the parameter upper bound is an expected difference.
    doc = report("i32-param-bound", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 5. Both engines and determinism on the parameter countdown init.
    doc = report("i32-param-init", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["i32-param-init"],
                               metered["i32-param-init"], "--export", "run",
                               "--arg", "6", "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["i32-param-init"],
                               metered["i32-param-init"], "--export", "run",
                               "--arg", "6", "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 6. -o handling and fail-closed negatives.
    out_file = work / "i32-param-bound.run.json"
    rc, out, err = run(cli, "gc-run", originals["i32-param-bound"],
                       metered["i32-param-bound"], "--export", "run",
                       "--arg", "5", "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 6)
        check("output file arguments", written.get("arguments") == ["5"])
    rc, _, err = run(cli, "gc-run", originals["i32-param-bound"],
                     originals["i32-param-bound"], "--export", "run",
                     "--arg", "5")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-param-bound"],
                     metered["i32-param-written"], "--export", "run", "--arg", "5")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-param-bound"],
                     metered["i32-param-bound"], "--export", "absent",
                     "--arg", "5")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-param-bound"],
                     metered["i32-param-bound"], "--export", "run",
                     "--arg", "5", "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-param-bound"],
                     metered["i32-param-bound"], "--export", "run",
                     "--arg", "5", "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-param-bound"],
                     metered["i32-param-bound"], "--export", "run",
                     "--arg", "5", "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 7. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c33: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

    # 8. External validator agreement on every original and metered module.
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
        print(f"gc-phase-c33: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c33: not executed: wasm-tools unavailable")

    print(f"gc-phase-c33: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c33: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c33: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
