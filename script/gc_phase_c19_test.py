#!/usr/bin/env python3
"""Phase C C19 two-parameter direct-call contract test.

C19 lifts the C13-C18 requirement that a propagated callee have exactly one
i32 parameter. A callee now qualifies when it has at least one parameter and
all of them are i32. At a direct call site with k parameters, the `k` adjacent
instructions before the call must each be a net-one-push `i32.const` or
`local.get` with a known value; their results are the argument tuple. A
single-parameter call keeps the earlier `local.tee` support because the tee
result is the top stack value.

Every observation is a per-parameter tuple. When all call sites pass the same
tuple the callee keeps the exact single-value cost. When tuples differ, the
analyzer reconstructs known locals and validates canonical loops once per
distinct tuple, then uses the largest body cost multiplied by the summed call
counts. Each candidate tuple is also forwarded to downstream callees. An
unknown slot, any candidate whose canonical loop fails, or a callee with a
non-i32 parameter keeps the shape `control-flow` / `loop-cycle`. A slot whose
producers are separated by `local.set` was unbounded in the C19 baseline and
becomes bounded under the C20 stack-window rule.

Fixtures cover differing and same tuples, tuples from prologue locals, a
two-parameter callee forwarding one value to a single-parameter leaf, a
two-parameter tail call, a mixed tuple whose twice-written slot is known since
C43, a valid module whose
producers are not adjacent, and a callee with an i64 parameter. They also
cover budget exhaustion, both engines, determinism, output files, schema
validation and fail-closed rejections.

Usage: python3 script/gc_phase_c19_test.py [--cli PATH] [--wasm-tools PATH]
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


def countdown_param0():
    # Two params; local 2 is the declared counter, initialized from param 0.
    return (
        b"\x01\x01\x7f" + b"\x20\x00\x21\x02" +
        b"\x03\x40" + SITE +
        b"\x20\x02\x41\x02\x6B\x22\x02\x0D\x00" +
        b"\x0B\x41\x00\x0B"
    )


def ascending_param1():
    # Two params; local 2 counts 0..param 1 by 2.
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x02" +
        b"\x03\x40" + SITE +
        b"\x20\x02\x41\x02\x6A\x22\x02\x20\x01\x49\x0D\x00" +
        b"\x0B\x41\x00\x0B"
    )


def countdown_leaf():
    return (
        b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x02\x6B\x22\x01\x0D\x00" +
        b"\x0B\x41\x00\x0B"
    )


def two_const_calls(first0, first1, second0, second1):
    return (
        b"\x00" + SITE +
        bytes([0x41, first0, 0x41, first1, 0x10, 0x01, 0x1A]) +
        bytes([0x41, second0, 0x41, second1, 0x10, 0x01, 0x0B])
    )


FIXTURES = {
    # Ascending bound from parameter 1: costs 6 and 8, bound 2 + 2*8 = 18.
    "two-param-diff": two_func_module(
        two_const_calls(4, 6, 6, 8), ascending_param1()
    ),
    # Same tuple twice keeps the exact cost: 2 + 2*6 = 14.
    "two-param-same": two_func_module(
        two_const_calls(4, 6, 4, 6), ascending_param1()
    ),
    # Tuple producers can be known prologue locals; all four are assigned
    # before the first call so the straight-line prologue rule applies.
    "two-param-local": two_func_module(
        b"\x01\x04\x7f" + SITE +
        b"\x41\x04\x21\x00" + b"\x41\x06\x21\x01" +
        b"\x41\x06\x21\x02" + b"\x41\x08\x21\x03" +
        b"\x20\x00\x20\x01\x10\x01\x1A" +
        b"\x20\x02\x20\x03\x10\x01\x0B",
        ascending_param1(),
    ),
    # A two-parameter callee forwards parameter 0 to a one-parameter leaf:
    # leaf max 6 * 2 calls + root site 2 = 14.
    "two-param-chain": three_func_module(
        two_const_calls(4, 6, 6, 8),
        b"\x00" + b"\x20\x00\x10\x02\x0B",
        countdown_leaf(),
    ),
    # Two-constant tail call: only the helper site remains, bound 6.
    "two-param-tail": two_func_module(
        b"\x00\x41\x04\x41\x06\x12\x01\x0B", ascending_param1()
    ),
    # One known tuple and one tuple whose second slot is twice-written; C43
    # keeps that final value.
    "two-param-mixed-unknown": two_func_module(
        b"\x01\x01\x7f" + SITE +
        b"\x41\x04\x41\x06\x10\x01\x1A" +
        b"\x41\x06\x21\x00\x41\x06\x21\x00\x41\x04\x20\x00\x10\x01\x0B",
        ascending_param1(),
    ),
    # Valid module, but a local.set sits between the producers and the call.
    # C19 rejected it; C20's stack window accepts the (8,6) tuple.
    "two-param-nonadjacent": two_func_module(
        b"\x01\x01\x7f" + SITE +
        b"\x41\x08\x41\x04\x21\x00\x41\x06\x10\x01\x0B",
        ascending_param1(),
    ),
    # A helper with an i64 second parameter; a mixed tuple since C37.
    "two-param-i64": two_func_module(
        b"\x00" + SITE + b"\x41\x06\x42\x07\x10\x01\x0B",
        countdown_param0(),
        helper_second_i64=True,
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
        print(f"gc-phase-c19: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c19: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c19: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c19_"))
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
        print(f"gc-phase-c19: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. Differing tuples, same tuples and prologue-local tuples.
    bounded("two-param-diff", 18, 16, 2, 2, 4, 2, 2)
    bounded("two-param-same", 14, 14, 2, 2, 4, 2, 2)
    bounded("two-param-local", 18, 16, 2, 2, 4, 2, 2)

    # 2. A two-parameter callee forwards one parameter to a leaf.
    bounded("two-param-chain", 14, 12, 3, 2, 4, 2, 3)

    # 3. A two-constant tail call keeps only the helper site.
    bounded("two-param-tail", 6, 6, 1, 1, 2, 1, 2)

    # 4. Fail-closed forms; C43 keeps the twice-written second slot's final
    # value, the non-adjacent producer tuple is bounded since C20, and the
    # mixed i32/i64 tuple is bounded since C37.
    bounded("two-param-mixed-unknown", 14, 14, 2, 2, 4, 2, 2)
    bounded("two-param-nonadjacent", 8, 8, 1, 1, 4, 2, 2)
    bounded("two-param-i64", 8, 8, 1, 1, 4, 2, 2)

    # 5. Budget below the tuple upper bound is an expected difference.
    doc = report("two-param-diff", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 6. Both engines and determinism on a tuple bound.
    doc = report("two-param-chain", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["two-param-chain"],
                               metered["two-param-chain"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["two-param-chain"],
                               metered["two-param-chain"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 7. -o handling and fail-closed negatives.
    out_file = work / "two-param-diff.run.json"
    rc, out, err = run(cli, "gc-run", originals["two-param-diff"],
                       metered["two-param-diff"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 18)
    rc, _, err = run(cli, "gc-run", originals["two-param-diff"],
                     originals["two-param-diff"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["two-param-diff"],
                     metered["two-param-same"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["two-param-diff"],
                     metered["two-param-diff"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["two-param-diff"],
                     metered["two-param-diff"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["two-param-diff"],
                     metered["two-param-diff"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["two-param-diff"],
                     metered["two-param-diff"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 8. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c19: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c19: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c19: not executed: wasm-tools unavailable")

    print(f"gc-phase-c19: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c19: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c19: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
