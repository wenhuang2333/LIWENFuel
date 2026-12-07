#!/usr/bin/env python3
"""Phase C C14 known-local loop-bound contract test.

C14 extends the C12/C13 canonical loop bound to i32 locals whose value is known
from the function entry:

    local.set T in the straight-line prologue   (before the first control-flow
      opcode), where T is written exactly once in the whole body and the source
      is i32.const C in 1..2^31-1 or a known parameter/local;
    local.get T as the countdown initial value or the ascending bound.

Parameters written anywhere in the body stay unknown, including writes inside
the prologue. A local assigned after control flow stays unknown; C40 supersedes
the C14 twice-write boundary and accepts repeated straight-line writes when the
last write is known. Known locals bound the function's own loops; C15 also
accepts them as direct-call arguments, so the call-argument fixture records
that later extension rather than a C14 boundary.

Fixtures cover a root local countdown and ascending bound, a root parameter
copied to a local, a callee local copy of a propagated parameter, two negative
local forms, a written-parameter copy, and a known local passed as a call
argument. They also cover budget exhaustion, both engines, determinism, output
files, schema validation and fail-closed rejections.

Usage: python3 script/gc_phase_c14_test.py [--cli PATH] [--wasm-tools PATH]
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


def one_func_module(body, param=False):
    """`run` exported; optional one i32 parameter."""
    root_type = (
        bytes([0x60, 0x01, 0x7F, 0x01, 0x7F])
        if param
        else bytes([0x60, 0x00, 0x01, 0x7F])
    )
    types = section(1, vec([root_type]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def two_func_module(root_body, helper_body):
    """run -> i32 plus one helper with one i32 parameter, run exported."""
    types = section(
        1,
        vec([bytes([0x60, 0x00, 0x01, 0x7F]), bytes([0x60, 0x01, 0x7F, 0x01, 0x7F])]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([uleb(len(root_body)) + root_body, uleb(len(helper_body)) + helper_body]),
    )
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def root_local_countdown():
    # locals: 0 counter, 1 source; source = 6 in the prologue.
    return (
        b"\x01\x02\x7f" + b"\x41\x06\x21\x01" + b"\x20\x01\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def root_local_ascending():
    # locals: 0 counter, 1 bound; bound = 5 in the prologue.
    return (
        b"\x01\x02\x7f" + b"\x41\x05\x21\x01" + b"\x41\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x02\x6a\x22\x00\x20\x01\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def root_param_local_countdown():
    # param 0 copied to local 2; local 1 is the counter.
    return (
        b"\x01\x02\x7f" + b"\x20\x00\x21\x02" + b"\x20\x02\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def root_param_local_ascending():
    # param 0 copied to local 2 as the ascending bound; local 1 is the counter.
    return (
        b"\x01\x02\x7f" + b"\x20\x00\x21\x02" + b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x02\x6a\x22\x01\x20\x02\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def callee_local_countdown():
    # helper param 0 copied to local 2; local 1 is the counter.
    return (
        b"\x01\x02\x7f" + b"\x20\x00\x21\x02" + b"\x20\x02\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def callee_local_ascending():
    # helper local 2 is the ascending bound; local 1 is the counter.
    return (
        b"\x01\x02\x7f" + b"\x41\x05\x21\x02" + b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x02\x6a\x22\x01\x20\x02\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def local_two_writes():
    return (
        b"\x01\x02\x7f" + b"\x41\x06\x21\x01" + b"\x41\x07\x21\x01" +
        b"\x20\x01\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def local_after_block():
    return (
        b"\x01\x02\x7f" + b"\x02\x40\x0b" + b"\x41\x06\x21\x01" +
        b"\x20\x01\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def param_written_local_copy():
    # The parameter is written before it is copied; its entry value is gone.
    return (
        b"\x01\x02\x7f" + b"\x41\x07\x21\x00" + b"\x20\x00\x21\x02" +
        b"\x20\x02\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x01\x6b\x22\x01\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


HELPER = (
    b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
    b"\x03\x40" + SITE +
    b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)

FIXTURES = {
    # Prologue local copy of 6: three countdown trips, 2*3 = 6.
    "root-local-countdown": one_func_module(root_local_countdown()),
    # Prologue local bound 5, step 2: ceil(5/2) = 3 trips, 2*3 = 6.
    "root-local-ascending": one_func_module(root_local_ascending()),
    # Root parameter copied to a local: 2*3 = 6.
    "root-param-local-countdown": one_func_module(
        root_param_local_countdown(), param=True
    ),
    # Root parameter copied to a local ascending bound: 3 trips, 2*3 = 6.
    "root-param-local-ascending": one_func_module(
        root_param_local_ascending(), param=True
    ),
    # Propagated callee parameter copied to a local: root 2 + helper 6 = 8.
    "callee-local-countdown": two_func_module(
        b"\x00" + SITE + b"\x41\x06\x10\x01\x0b", callee_local_countdown()
    ),
    # Callee prologue local bound 5, step 2: root 2 + helper 6 = 8.
    "callee-local-ascending": two_func_module(
        b"\x00" + SITE + b"\x41\x06\x10\x01\x0b", callee_local_ascending()
    ),
    # Two prologue writes: C40 takes the last write; seven trips, 2*7 = 14.
    "local-two-writes": one_func_module(local_two_writes()),
    # Assignment after the first control-flow opcode: unknown; six trips.
    "local-after-block": one_func_module(local_after_block()),
    # Written parameter copied to a local: unknown; seven trips.
    "param-written-local-copy": one_func_module(
        param_written_local_copy(), param=True
    ),
    # C15 extension: a known local is now a direct-call argument.
    "call-argument-local": two_func_module(
        b"\x01\x01\x7f" + SITE + b"\x41\x06\x21\x00\x20\x00\x10\x01\x0b",
        HELPER,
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
        print(f"gc-phase-c14: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c14: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c14: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c14_"))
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
        print(f"gc-phase-c14: {len(FAILURES)} failure(s) while preparing fixtures")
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

    def unbounded(fixture, charge, argument=None, expected=None):
        extra = ["--arg", argument] if argument is not None else []
        doc = report(fixture, "--engine", "v8", *extra)
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} shape", doc.get("shape") == "control-flow",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "loop-cycle",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind", doc.get("bound_kind") == "none")
        check(f"{fixture} bound", doc.get("bound") == 0)
        if expected is not None:
            check(f"{fixture} expected", doc.get("expected_charge") == expected,
                  str(doc.get("expected_charge")))
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 0)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged", v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. Root prologue local copies bound their own loops.
    bounded("root-local-countdown", 6, 6, 0, 1, 2, 1, 1)
    bounded("root-local-ascending", 6, 6, 0, 1, 2, 1, 1)

    # 2. Root parameters copied to locals keep the root bound.
    doc, _ = bounded("root-param-local-countdown", 6, 6, 0, 1, 2, 1, 1,
                     argument="6")
    check("root-param-local-countdown arguments",
          doc.get("arguments") == ["6"], str(doc.get("arguments")))
    doc, _ = bounded("root-param-local-ascending", 6, 6, 0, 1, 2, 1, 1,
                     argument="6")
    check("root-param-local-ascending arguments",
          doc.get("arguments") == ["6"], str(doc.get("arguments")))

    # 3. Callee prologue local copies of a propagated parameter.
    bounded("callee-local-countdown", 8, 8, 1, 1, 4, 2, 2)
    bounded("callee-local-ascending", 8, 8, 1, 1, 4, 2, 2)

    # 4. C40 accepts two straight-line writes with the last write known; a
    #    post-control-flow assignment and a written parameter copied to a local
    #    stay unknown.
    bounded("local-two-writes", 14, 14, 0, 1, 2, 1, 1)
    unbounded("local-after-block", 12)
    unbounded("param-written-local-copy", 14, argument="4")

    # 5. C15 extension: a known local passed to a single-parameter callee.
    bounded("call-argument-local", 8, 8, 1, 1, 4, 2, 2)

    # 6. Budget below the root-local bound is an expected difference.
    doc = report("root-local-countdown", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 7. Both engines and determinism on a root-local bound.
    doc = report("root-local-countdown", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["root-local-countdown"],
                               metered["root-local-countdown"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["root-local-countdown"],
                               metered["root-local-countdown"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 8. -o handling and fail-closed negatives.
    out_file = work / "root-param-local-countdown.run.json"
    rc, out, err = run(cli, "gc-run", originals["root-param-local-countdown"],
                       metered["root-param-local-countdown"], "--export", "run",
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
    rc, _, err = run(cli, "gc-run", originals["root-local-countdown"],
                     originals["root-local-countdown"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["root-local-countdown"],
                     metered["callee-local-countdown"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["root-local-countdown"],
                     metered["root-local-countdown"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["root-local-countdown"],
                     metered["root-local-countdown"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["root-local-countdown"],
                     metered["root-local-countdown"], "--export", "run", "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["root-local-countdown"],
                     metered["root-local-countdown"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 9. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c14: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c14: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c14: not executed: wasm-tools unavailable")

    print(f"gc-phase-c14: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c14: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c14: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
