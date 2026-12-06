#!/usr/bin/env python3
"""Phase C C13 callee parameter-propagation contract test.

C13 extends the C12 root-parameter bound to a directly called function body
whose only parameter is i32:

    call: i32.const V; call H            (or local.get P where P is known)
    H(P): canonical countdown from P, or canonical ascending loop bounded by P

The propagated value is the instruction immediately before the direct call or
tail call. H must not be exported, listed in an element segment, or referenced
by a const-expression `ref.func`; otherwise the host or an indirect call could
enter it with another argument and the body stays unbounded. All reachable
direct call sites must supply the same 1..2^31-1 value. Callers propagate
transitively from the exported invocation's `--arg`.

Fixtures cover a constant callee countdown, an ascending callee bound, two
call sites with the same constant, differing constants that use the maximum
leaf body cost, a root parameter
forwarded to a callee, an exported callee, a tail call, a two-parameter callee
and a local argument that C15 now bounds. They also cover budget exhaustion, both
engines, determinism, output files, schema validation and fail-closed
rejections.

Usage: python3 script/gc_phase_c13_test.py [--cli PATH] [--wasm-tools PATH]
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


def two_func_module(
    root_body,
    helper_body,
    root_param=False,
    helper_export=False,
    helper_two_params=False,
):
    """run(root) -> i32 plus one helper, with `run` exported."""
    root_type = (
        bytes([0x60, 0x01, 0x7F, 0x01, 0x7F])
        if root_param
        else bytes([0x60, 0x00, 0x01, 0x7F])
    )
    helper_type = (
        bytes([0x60, 0x02, 0x7F, 0x7F, 0x01, 0x7F])
        if helper_two_params
        else bytes([0x60, 0x01, 0x7F, 0x01, 0x7F])
    )
    types = section(1, vec([root_type, helper_type]))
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


HELPER = countdown_helper(2)


def const_call(value):
    return b"\x00" + SITE + bytes([0x41, value, 0x10, 0x01, 0x0B])


def two_const_calls(first, second):
    return (
        b"\x00" + SITE + bytes([0x41, first, 0x10, 0x01, 0x1A]) +
        bytes([0x41, second, 0x10, 0x01, 0x0B])
    )


FIXTURES = {
    # One constant call site: root 2 + helper 3*2 = 8.
    "callee-countdown": two_func_module(const_call(6), HELPER),
    # Ascending ceil(5/2) = 3 trips: root 2 + helper 6 = 8.
    "callee-ascending": two_func_module(const_call(5), ascending_helper(2)),
    # The helper executes twice, both calls pass 6: 2 + 2*6 = 14.
    "callee-two-same": two_func_module(two_const_calls(6, 6), HELPER),
    # Differing constants keep the helper unbounded; actual charge 2+4+6=12.
    "callee-two-diff": two_func_module(two_const_calls(4, 6), HELPER),
    # The root parameter is forwarded unchanged: 2 + 6 = 8.
    "callee-root-param": two_func_module(
        b"\x00" + SITE + b"\x20\x00\x10\x01\x0B", HELPER, root_param=True
    ),
    # Exported helpers can be invoked by the host with another value.
    "callee-exported": two_func_module(
        const_call(6), HELPER, helper_export=True
    ),
    # Tail call with a constant: no root site, helper bound 6.
    "callee-tail": two_func_module(b"\x00\x41\x06\x12\x01\x0B", HELPER),
    # Two-parameter helpers are not propagated.
    "callee-two-params": two_func_module(
        b"\x00" + SITE + b"\x41\x06\x41\x07\x10\x01\x0B",
        HELPER,
        helper_two_params=True,
    ),
    # A prologue-local argument; C15 makes this value known.
    "callee-unknown-local": two_func_module(
        b"\x01\x01\x7f" + SITE + b"\x41\x06\x21\x00\x20\x00\x10\x01\x0B",
        HELPER,
    ),
    # Writing the caller parameter invalidates its entry value.
    "callee-written-arg": two_func_module(
        b"\x00\x41\x06\x21\x00\x20\x00\x10\x01\x0B",
        HELPER,
        root_param=True,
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
        print(f"gc-phase-c13: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c13: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c13: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c13_"))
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
        print(f"gc-phase-c13: {len(FAILURES)} failure(s) while preparing fixtures")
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
        fixture, bound, charge, edges, executions, static=4, sites=2,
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
              doc.get("reachable_body_count") == 2)
        check(f"{fixture} reachable sites",
              doc.get("reachable_site_count") == sites)
        check(f"{fixture} call edges", doc.get("call_edge_count") == edges,
              str(doc.get("call_edge_count")))
        check(f"{fixture} max executions",
              doc.get("max_body_executions") == executions,
              str(doc.get("max_body_executions")))
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged", v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    def unbounded(fixture, charge, expected=2, argument=None):
        extra = ["--arg", argument] if argument is not None else []
        doc = report(fixture, "--engine", "v8", *extra)
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} shape", doc.get("shape") == "control-flow",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "loop-cycle",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind", doc.get("bound_kind") == "none")
        check(f"{fixture} bound", doc.get("bound") == 0)
        check(f"{fixture} expected", doc.get("expected_charge") == expected,
              str(doc.get("expected_charge")))
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 0)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged", v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. Constant callee countdown and ascending bound.
    bounded("callee-countdown", 8, 8, 1, 1)
    bounded("callee-ascending", 8, 8, 1, 1)

    # 2. Two call sites with the same constant; the helper runs twice.
    bounded("callee-two-same", 14, 14, 2, 2)

    # 3. Two differing constants use the maximum leaf body cost.
    bounded("callee-two-diff", 14, 12, 2, 2)

    # 4. A root parameter is forwarded to the callee.
    doc, _ = bounded("callee-root-param", 8, 8, 1, 1, argument="6")
    check("callee-root-param arguments", doc.get("arguments") == ["6"],
          str(doc.get("arguments")))

    # 5. Exported and written-argument callees stay unbounded; the
    # two-parameter callee uses the C19 adjacent-tuple rule.
    unbounded("callee-exported", 8)
    bounded("callee-two-params", 8, 8, 1, 1)
    bounded("callee-unknown-local", 8, 8, 1, 1)
    unbounded("callee-written-arg", 6, expected=0, argument="4")

    # 6. Tail call with a constant: one helper site and no root site.
    bounded("callee-tail", 6, 6, 1, 1, static=2, sites=1)

    # 7. Budget below the propagated bound is an expected difference.
    doc = report("callee-countdown", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 8. Both engines and determinism on a propagated callee bound.
    doc = report("callee-countdown", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["callee-countdown"],
                               metered["callee-countdown"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["callee-countdown"],
                               metered["callee-countdown"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 9. -o handling and fail-closed negatives.
    out_file = work / "callee-root-param.run.json"
    rc, out, err = run(cli, "gc-run", originals["callee-root-param"],
                       metered["callee-root-param"], "--export", "run",
                       "--arg", "6", "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 8)
        check("output file arguments", written.get("arguments") == ["6"])
    rc, _, err = run(cli, "gc-run", originals["callee-countdown"],
                     originals["callee-countdown"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["callee-countdown"],
                     metered["callee-tail"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["callee-countdown"],
                     metered["callee-countdown"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["callee-countdown"],
                     metered["callee-countdown"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["callee-countdown"],
                     metered["callee-countdown"], "--export", "run", "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["callee-countdown"],
                     metered["callee-countdown"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 10. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c13: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

    # 11. External validator agreement on every original and metered module.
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
        print(f"gc-phase-c13: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c13: not executed: wasm-tools unavailable")

    print(f"gc-phase-c13: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c13: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c13: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
