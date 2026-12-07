#!/usr/bin/env python3
"""Phase C C20 argument-window contract test.

C20 replaces the C19 fixed `k` adjacent-producer scan for direct-call arguments
with a stack-effect window ending at the call. The window is found backwards
from the call instruction: `i32.const` and `local.get` are net producers,
`local.set` is net one pop, `local.tee` pops and pushes the same value, and
`i32.add`/`i32.sub`/`i32.mul` pop two and push one. Any other opcode stops the
scan. The window is then interpreted forward, folding the whitelisted arithmetic
with 32-bit wraparound, and the top `k` values are the argument tuple. A
`local.set` or `local.tee` may therefore sit between producers, and a constant
expression may supply any slot. Values outside 1..2^31-1, unknown locals,
stack underflow or any non-whitelisted opcode keep the call unobserved and the
shape `control-flow` / `loop-cycle`.

`i32.mul` overflow that wraps to zero is checked in unit tests only, because an
overflowing argument can make the runtime loop non-terminating or enormous.

Fixtures cover single- and two-parameter arithmetic slots, a `local.set` between
producers, a `local.tee` slot, an expression tuple forwarded through a
two-parameter callee to a leaf, a constant-expression tail call, a twice-written
local whose final value is known since C43, and a zero result. `i32.div_u` was outside the C20 window; C21 folds it,
so the division fixture is bounded here. The contract also covers budget
exhaustion, both engines, determinism, output files, schema validation and
fail-closed rejections.

Usage: python3 script/gc_phase_c20_test.py [--cli PATH] [--wasm-tools PATH]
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


def two_func_module(root_body, helper_body, helper_second_i64=False):
    helper_type = (
        bytes([0x60, 0x02, 0x7F, 0x7E, 0x01, 0x7F])
        if helper_second_i64
        else bytes([0x60, 0x02, 0x7F, 0x7F, 0x01, 0x7F])
    )
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F]), helper_type]))
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([uleb(len(root_body)) + root_body, uleb(len(helper_body)) + helper_body]),
    )
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def one_param_module(root_body, helper_body):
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


def three_func_module(root_body, mid_body, leaf_body):
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x02, 0x7F, 0x7F, 0x01, 0x7F]),
            bytes([0x60, 0x01, 0x7F, 0x01, 0x7F]),
        ]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01]), bytes([0x02])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([
            uleb(len(root_body)) + root_body,
            uleb(len(mid_body)) + mid_body,
            uleb(len(leaf_body)) + leaf_body,
        ]),
    )
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def ascending_one_param():
    # One parameter; local 1 counts 0..param 0 by 2.
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def ascending_param1():
    # Two params; local 2 counts 0..param 1 by 2.
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x02" +
        b"\x03\x40" + SITE +
        b"\x20\x02\x41\x02\x6a\x22\x02\x20\x01\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def countdown_leaf():
    return (
        b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


FIXTURES = {
    # i32.const 4; i32.const 2; i32.add -> 6; call f(6).
    "expr-add": one_param_module(
        b"\x00" + SITE + b"\x41\x04\x41\x02\x6a\x10\x01\x0b",
        ascending_one_param(),
    ),
    # Two-parameter slot: (4, 8-4*2=... ) -> (4, 8) via const4, const8,
    # const4, i32.sub, const2, i32.mul.
    "expr-mul-pair": two_func_module(
        b"\x00" + SITE +
        b"\x41\x04\x41\x08\x41\x04\x6b\x41\x02\x6c\x10\x01\x0b",
        ascending_param1(),
    ),
    # A local.set between producers; C19 rejected this window.
    "expr-set-window": two_func_module(
        b"\x01\x01\x7f" + SITE +
        b"\x41\x08\x41\x04\x21\x00\x41\x06\x10\x01\x0b",
        ascending_param1(),
    ),
    # local.tee passes a known slot through a two-parameter window.
    "expr-tee-window": two_func_module(
        b"\x01\x01\x7f" + SITE +
        b"\x41\x04\x41\x06\x22\x00\x10\x01\x0b",
        ascending_param1(),
    ),
    # (4, 6) forwarded through a two-parameter callee to a one-parameter leaf:
    # leaf max 4 + root site 2 = 6.
    "expr-chain": three_func_module(
        b"\x00" + SITE +
        b"\x41\x04\x41\x04\x41\x02\x6a\x10\x01\x0b",
        b"\x00" + b"\x20\x00\x10\x02\x0b",
        countdown_leaf(),
    ),
    # i32.const 6; i32.const 2; i32.mul -> 12 in a tail call: 6 iterations.
    "expr-tail": one_param_module(
        b"\x00\x41\x06\x41\x02\x6c\x12\x01\x0b",
        ascending_one_param(),
    ),
    # C43 keeps the final value of a twice-written local inside a window.
    "expr-unknown-local": two_func_module(
        b"\x01\x01\x7f" + SITE +
        b"\x41\x05\x21\x00\x41\x05\x21\x00" +
        b"\x41\x04\x20\x00\x10\x01\x0b",
        ascending_param1(),
    ),
    # i32.sub yielding zero is not a known argument value.
    "expr-zero": one_param_module(
        b"\x00" + SITE + b"\x41\x04\x41\x04\x6b\x10\x01\x0b",
        ascending_one_param(),
    ),
    # i32.div_u was outside the C20 window; C21 folds it to 2.
    "expr-div": one_param_module(
        b"\x00" + SITE + b"\x41\x08\x41\x04\x6e\x10\x01\x0b",
        ascending_one_param(),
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
        print(f"gc-phase-c20: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c20: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c20: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c20_"))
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
        print(f"gc-phase-c20: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. Arithmetic slots and set/tee windows.
    bounded("expr-add", 8, 8, 1, 1, 4, 2, 2)
    bounded("expr-mul-pair", 10, 10, 1, 1, 4, 2, 2)
    bounded("expr-set-window", 8, 8, 1, 1, 4, 2, 2)
    bounded("expr-tee-window", 8, 8, 1, 1, 4, 2, 2)

    # 2. An expression tuple forwarded through a two-parameter callee.
    bounded("expr-chain", 6, 6, 2, 1, 4, 2, 3)

    # 3. A constant-expression tail call.
    bounded("expr-tail", 12, 12, 1, 1, 2, 1, 2)

    # 4. Fail-closed forms; C43 keeps the twice-written local's final value,
    # and the division slot becomes bounded at C21.
    bounded("expr-unknown-local", 8, 8, 1, 1, 4, 2, 2)
    unbounded("expr-zero", 4)
    bounded("expr-div", 4, 4, 1, 1, 4, 2, 2)

    # 5. Budget below the arithmetic upper bound is an expected difference.
    doc = report("expr-add", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 6. Both engines and determinism on an expression tuple bound.
    doc = report("expr-chain", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["expr-chain"],
                               metered["expr-chain"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["expr-chain"],
                               metered["expr-chain"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 7. -o handling and fail-closed negatives.
    out_file = work / "expr-add.run.json"
    rc, out, err = run(cli, "gc-run", originals["expr-add"],
                       metered["expr-add"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 8)
    rc, _, err = run(cli, "gc-run", originals["expr-add"],
                     originals["expr-add"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["expr-add"],
                     metered["expr-zero"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["expr-add"],
                     metered["expr-add"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["expr-add"],
                     metered["expr-add"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["expr-add"],
                     metered["expr-add"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["expr-add"],
                     metered["expr-add"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 8. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c20: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

    # 9. External validator agreement on every original and metered module.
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
        print(f"gc-phase-c20: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c20: not executed: wasm-tools unavailable")

    print(f"gc-phase-c20: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c20: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c20: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
