#!/usr/bin/env python3
"""Phase C C16 local.tee contract test.

C16 lets `local.tee T` carry a known i32 value in the two places C14 and C15
already recognized for `local.set` and `local.get`:

    prologue local: local.tee T in the straight-line prologue, written exactly
      once, from i32.const C in 1..2^31-1, a known parameter/local, or a
      preceding local.tee chaining the same known value;
    direct-call argument: local.tee T immediately before call or return_call,
      with the value it forwards coming from i32.const C, a known local.get, or
      another local.tee.

The callee rules stay as in C13/C15: exactly one i32 parameter, no export,
element-segment entry or const-expression `ref.func`, and all reachable direct
call sites must agree on one value. Since C43 a tee-written local's final known
value is accepted even after two writes; a write after the read still keeps
`local.get T` unknown.

Fixtures cover a tee argument, a tee-written prologue local used as an
argument, a chained tee, two equal tee call sites and two differing tee call
sites that use the maximum leaf body cost, a zero tee
value, a tee-written loop init, a tee copy of a root parameter, a tail call
through a tee, a twice-written tee local and an exported callee. They also
cover budget exhaustion, both engines, determinism, output files, schema
validation and fail-closed rejections.

Usage: python3 script/gc_phase_c16_test.py [--cli PATH] [--wasm-tools PATH]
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


def one_func_module(body, root_param=False):
    root_type = (
        bytes([0x60, 0x01, 0x7F, 0x01, 0x7F])
        if root_param
        else bytes([0x60, 0x00, 0x01, 0x7F])
    )
    types = section(1, vec([root_type]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def two_func_module(root_body, helper_body, root_param=False, helper_export=False):
    root_type = (
        bytes([0x60, 0x01, 0x7F, 0x01, 0x7F])
        if root_param
        else bytes([0x60, 0x00, 0x01, 0x7F])
    )
    types = section(
        1, vec([root_type, bytes([0x60, 0x01, 0x7F, 0x01, 0x7F])])
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    exports = [name("run") + bytes([0x00]) + uleb(0)]
    if helper_export:
        exports.append(name("helper") + bytes([0x00]) + uleb(1))
    export_section = section(7, vec(exports))
    code = section(
        10,
        vec([uleb(len(root_body)) + root_body, uleb(len(helper_body)) + helper_body]),
    )
    return b"\0asm\x01\0\0\0" + types + funcs + export_section + code


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def countdown_helper(step):
    return (
        b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01" + bytes([0x41, step, 0x6B, 0x22, 0x01, 0x0D, 0x00]) +
        b"\x0B\x41\x00\x0B"
    )


def ascending_helper(step):
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01" + bytes([0x41, step, 0x6A, 0x22, 0x01]) +
        b"\x20\x00\x49\x0D\x00" +
        b"\x0B\x41\x00\x0B"
    )


HELPER2 = countdown_helper(2)
HELPER1 = countdown_helper(1)


def tee_call(value):
    return (
        b"\x01\x01\x7f" + SITE + bytes([0x41, value, 0x22, 0x00]) +
        b"\x10\x01\x0B"
    )


def tee_local_call(value):
    return (
        b"\x01\x02\x7f" + SITE + bytes([0x41, value, 0x22, 0x01, 0x1A]) +
        b"\x20\x01\x10\x01\x0B"
    )


def chained_tee(value):
    return (
        b"\x01\x02\x7f" + SITE + bytes([0x41, value, 0x22, 0x00, 0x22, 0x01]) +
        b"\x10\x01\x0B"
    )


def two_tee_calls(first, second):
    return (
        b"\x01\x01\x7f" + SITE +
        bytes([0x41, first, 0x22, 0x00]) + b"\x10\x01\x1A" +
        bytes([0x41, second, 0x22, 0x00]) + b"\x10\x01\x0B"
    )


def tee_loop_init():
    return (
        b"\x01\x02\x7f" + b"\x41\x06\x22\x01\x1a" +
        b"\x20\x01\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def tee_param_copy():
    return (
        b"\x01\x02\x7f" + b"\x20\x00\x22\x02\x1a" +
        b"\x20\x02\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def tail_tee():
    return b"\x01\x01\x7f" + b"\x41\x06\x22\x00\x12\x01\x0B"


def tee_written_twice():
    return (
        b"\x01\x01\x7f" + SITE + b"\x41\x06\x22\x00\x1a" +
        b"\x41\x06\x22\x00\x1a" + b"\x20\x00\x10\x01\x0B"
    )


def tee_after_block():
    return (
        b"\x01\x01\x7f" + SITE + b"\x02\x40\x0b" + b"\x41\x06\x22\x00\x1a" +
        b"\x20\x00\x10\x01\x0B"
    )


FIXTURES = {
    # A tee forwards constant 6 to the step-2 countdown: 2 + 6 = 8.
    "tee-argument": two_func_module(tee_call(6), HELPER2),
    # A prologue tee writes local 1, later read as the argument: 2 + 6 = 8.
    "tee-local-countdown": two_func_module(tee_local_call(6), HELPER2),
    # A chained tee forwards the same constant: 2 + 6 = 8.
    "chained-tee": two_func_module(chained_tee(6), HELPER2),
    # Two tee call sites with the same value: 2 + 2*6 = 14.
    "two-same-tee": two_func_module(two_tee_calls(6, 6), HELPER2),
    # Differing tee values: unbounded; actual 2+4+6 = 12.
    "two-diff-tee": two_func_module(two_tee_calls(4, 6), HELPER2),
    # Zero is outside the known domain; the ascending helper runs one trip.
    "zero-tee-ascending": two_func_module(tee_call(0), ascending_helper(1)),
    # A prologue tee supplies the loop init: three trips of a two-cost site.
    "tee-loop-init": one_func_module(tee_loop_init()),
    # A tee copies the root parameter before the loop init: bound 6.
    "tee-param-copy": one_func_module(tee_param_copy(), root_param=True),
    # Tail call through a tee: helper bound 6, no root site.
    "tail-tee": two_func_module(tail_tee(), HELPER2),
    # C43 keeps the final value of a twice-written tee local; read back
    # through local.get.
    "tee-written-twice": two_func_module(tee_written_twice(), HELPER1),
    # A tee after a block is not in the prologue; six trips.
    "tee-after-block": two_func_module(tee_after_block(), HELPER1),
    # An exported helper can be entered by the host with another value.
    "exported-tee-callee": two_func_module(
        tee_call(6), HELPER2, helper_export=True
    ),
}

FIXTURE_ARGUMENTS = {
    "tee-param-copy": "6",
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
        print(f"gc-phase-c16: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c16: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c16: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c16_"))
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
        print(f"gc-phase-c16: {len(FAILURES)} failure(s) while preparing fixtures")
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

    def bounded(
        fixture, bound, charge, edges, executions, static, sites, bodies,
        argument=None,
    ):
        extra = ["--arg", argument] if argument is not None else []
        doc = report(fixture, "--engine", "v8", *extra)
        v8 = find_engine(doc, "v8") or {}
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

    def unbounded(fixture, charge, argument=None):
        extra = ["--arg", argument] if argument is not None else []
        doc = report(fixture, "--engine", "v8", *extra)
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} shape", doc.get("shape") == "control-flow",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "loop-cycle",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind", doc.get("bound_kind") == "none")
        check(f"{fixture} bound", doc.get("bound") == 0)
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 0)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged", v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. A tee argument, a tee-written prologue local and a chained tee.
    bounded("tee-argument", 8, 8, 1, 1, 4, 2, 2)
    bounded("tee-local-countdown", 8, 8, 1, 1, 4, 2, 2)
    bounded("chained-tee", 8, 8, 1, 1, 4, 2, 2)

    # 2. Two tee call sites with the same value and with differing values.
    bounded("two-same-tee", 14, 14, 2, 2, 4, 2, 2)
    bounded("two-diff-tee", 14, 12, 2, 2, 4, 2, 2)

    # 3. Zero stays outside the known domain.
    unbounded("zero-tee-ascending", 4)

    # 4. A prologue tee supplies a loop init, directly and from a parameter.
    bounded("tee-loop-init", 6, 6, 0, 1, 2, 1, 1)
    doc, _ = bounded("tee-param-copy", 6, 6, 0, 1, 2, 1, 1, argument="6")
    check("tee-param-copy arguments", doc.get("arguments") == ["6"],
          str(doc.get("arguments")))

    # 5. Tail call through a tee.
    bounded("tail-tee", 6, 6, 1, 1, 2, 1, 2)

    # 6. C43 keeps the final value of a twice-written tee local;
    # post-control-flow tee locals stay unknown.
    bounded("tee-written-twice", 14, 14, 1, 1, 4, 2, 2)
    unbounded("tee-after-block", 14)

    # 7. Exporting the callee still blocks propagation.
    unbounded("exported-tee-callee", 8)

    # 8. Budget below the tee-derived bound is an expected difference.
    doc = report("tee-argument", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 9. Both engines and determinism on a tee argument bound.
    doc = report("tee-argument", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["tee-argument"],
                               metered["tee-argument"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["tee-argument"],
                               metered["tee-argument"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 10. -o handling and fail-closed negatives.
    out_file = work / "tee-param-copy.run.json"
    rc, out, err = run(cli, "gc-run", originals["tee-param-copy"],
                       metered["tee-param-copy"], "--export", "run",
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
    rc, _, err = run(cli, "gc-run", originals["tee-argument"],
                     originals["tee-argument"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["tee-argument"],
                     metered["exported-tee-callee"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["tee-argument"],
                     metered["tee-argument"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["tee-argument"],
                     metered["tee-argument"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["tee-argument"],
                     metered["tee-argument"], "--export", "run", "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["tee-argument"],
                     metered["tee-argument"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 11. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c16: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

    # 12. External validator agreement on every original and metered module.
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
        print(f"gc-phase-c16: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c16: not executed: wasm-tools unavailable")

    print(f"gc-phase-c16: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c16: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c16: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
