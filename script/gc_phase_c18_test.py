#!/usr/bin/env python3
"""Phase C C18 non-leaf multi-value contract test.

C18 lifts the C17 requirement that a single-i32-parameter callee receiving
several differing known argument values must contain no call instruction.
For every distinct observed value the analyzer rebuilds the callee's known
locals, validates its canonical loops and computes its maximum body cost; the
largest cost multiplied by the summed call counts is a conservative upper
bound. A call site inside such a callee is weighted by the largest canonical
loop trip count over the candidate values, and each candidate value is
forwarded to downstream callees, so the maximum-cost rule composes along
direct-call chains:

    sum over call edges of (edge executions * body cost at that edge's value)
      <= total call executions * max over observed values of body cost

The callee must remain non-exported, absent from element segments and const
`ref.func` uses. Unknown arguments, any candidate whose canonical loop fails,
or a non-canonical candidate in a calling loop keep the shape
`control-flow` / `loop-cycle`. Same-value call sites keep the earlier exact
weight.

Fixtures cover a non-leaf callee, a two-level non-leaf chain, an ascending
leaf behind a non-leaf callee, a loop in a multi-value callee whose trip count
depends on the parameter, a same-value regression, a pair whose second site is
twice-written and known since C43, and a non-canonical signed leaf. They also cover budget exhaustion, both
engines, determinism, output files, schema validation and fail-closed
rejections. A candidate whose decreasing loop never terminates stays in the
unit tests only.

Usage: python3 script/gc_phase_c18_test.py [--cli PATH] [--wasm-tools PATH]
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


def three_func_module(root_body, mid_body, leaf_body):
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x01, 0x7F, 0x01, 0x7F]),
        ]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01]), bytes([0x01])]))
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


def four_func_module(root_body, first_body, second_body, leaf_body):
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x01, 0x7F, 0x01, 0x7F]),
        ]),
    )
    funcs = section(
        3, vec([bytes([0x00]), bytes([0x01]), bytes([0x01]), bytes([0x01])])
    )
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([
            uleb(len(root_body)) + root_body,
            uleb(len(first_body)) + first_body,
            uleb(len(second_body)) + second_body,
            uleb(len(leaf_body)) + leaf_body,
        ]),
    )
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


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


def noncanonical_helper():
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x01\x6a\x22\x00" +
        b"\x41\x01\x48\x0D\x00" +
        b"\x0B\x41\x00\x0B"
    )


def passthrough_mid():
    return b"\x01\x01\x7f" + b"\x20\x00\x21\x01" + b"\x20\x01\x10\x02\x0B"


def loop_call_mid():
    # Canonical ascending loop 0..param step 2 with one call per iteration.
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x41\x04\x10\x02\x1A" +
        b"\x20\x01\x41\x02\x6A\x22\x01\x20\x00\x49\x0D\x00" +
        b"\x0B\x41\x00\x0B"
    )


HELPER2 = countdown_helper(2)


def two_const_calls(first, second):
    return (
        b"\x00" + SITE + bytes([0x41, first, 0x10, 0x01, 0x1A]) +
        bytes([0x41, second, 0x10, 0x01, 0x0B])
    )


def mixed_known_unknown():
    return (
        b"\x01\x01\x7f" + SITE +
        b"\x41\x04\x10\x01\x1A" +
        b"\x41\x06\x21\x00" + b"\x41\x06\x21\x00" +
        b"\x20\x00\x10\x01\x0B"
    )


FIXTURES = {
    # Non-leaf callee forwards param 4 or 6 to a leaf countdown:
    # max body 6 * 2 calls + root site 2 = 14.
    "nonleaf-diff": three_func_module(
        two_const_calls(4, 6), passthrough_mid(), HELPER2
    ),
    # Values travel through two non-leaf levels: same upper bound 14.
    "nonleaf-chain": four_func_module(
        two_const_calls(4, 6),
        passthrough_mid(),
        b"\x01\x01\x7f" + b"\x20\x00\x21\x01" + b"\x20\x01\x10\x03\x0B",
        HELPER2,
    ),
    # Ascending leaf behind a non-leaf callee: max body 6, bound 14.
    "nonleaf-ascending": three_func_module(
        two_const_calls(4, 6), passthrough_mid(), ascending_helper(2)
    ),
    # Multi-value callee with a canonical loop whose trip count depends on
    # the parameter: mid own max 3*2=6, leaf edge weight 3, leaf body 4.
    # 2 + 2*6 + 2*3*4 = 38, actual charge 2 + (4+6) + 5*4 = 32.
    "nonleaf-loop-call": three_func_module(
        two_const_calls(4, 6), loop_call_mid(), HELPER2
    ),
    # Same value at both call sites keeps the exact weight 14.
    "nonleaf-same": three_func_module(
        two_const_calls(6, 6), passthrough_mid(), HELPER2
    ),
    # Two writes at the second site keep its final value known since C43.
    "nonleaf-mixed-unknown": three_func_module(
        mixed_known_unknown(), passthrough_mid(), HELPER2
    ),
    # The signed loop is canonical since C86: bound 6, charge 6.
    "nonleaf-noncanonical": three_func_module(
        two_const_calls(4, 6), passthrough_mid(), noncanonical_helper()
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
        print(f"gc-phase-c18: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c18: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c18: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c18_"))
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
        print(f"gc-phase-c18: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. Non-leaf callees and chains use the maximum candidate cost.
    bounded("nonleaf-diff", 14, 12, 3, 2, 4, 2, 3)
    bounded("nonleaf-chain", 14, 12, 4, 2, 4, 2, 4)
    bounded("nonleaf-ascending", 14, 12, 3, 2, 4, 2, 3)

    # 2. Loop trips and downstream observations follow every candidate.
    bounded("nonleaf-loop-call", 38, 32, 3, 6, 6, 3, 3)

    # 3. Same-value calls keep the exact weight through a non-leaf callee.
    bounded("nonleaf-same", 14, 14, 3, 2, 4, 2, 3)

    # 4. Fail-closed forms. C43 accepts the final value of the twice-written
    # second site, so the mixed chain is now bounded; the signed loop is
    # canonical since C86.
    bounded("nonleaf-mixed-unknown", 14, 12, 3, 2, 4, 2, 3)
    bounded("nonleaf-noncanonical", 6, 6, 3, 2, 4, 2, 3)

    # 5. Budget below the non-leaf upper bound is an expected difference.
    doc = report("nonleaf-diff", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 6. Both engines and determinism on a non-leaf chain.
    doc = report("nonleaf-chain", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["nonleaf-chain"],
                               metered["nonleaf-chain"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["nonleaf-chain"],
                               metered["nonleaf-chain"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 7. -o handling and fail-closed negatives.
    out_file = work / "nonleaf-diff.run.json"
    rc, out, err = run(cli, "gc-run", originals["nonleaf-diff"],
                       metered["nonleaf-diff"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 14)
    rc, _, err = run(cli, "gc-run", originals["nonleaf-diff"],
                     originals["nonleaf-diff"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["nonleaf-diff"],
                     metered["nonleaf-same"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["nonleaf-diff"],
                     metered["nonleaf-diff"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["nonleaf-diff"],
                     metered["nonleaf-diff"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["nonleaf-diff"],
                     metered["nonleaf-diff"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["nonleaf-diff"],
                     metered["nonleaf-diff"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 8. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c18: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c18: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c18: not executed: wasm-tools unavailable")

    print(f"gc-phase-c18: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c18: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c18: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
