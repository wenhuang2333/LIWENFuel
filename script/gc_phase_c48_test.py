#!/usr/bin/env python3
"""Phase C C48 pure i64 expression call-result contract test.

C48 extends the C44 direct i64 call result: a zero-parameter function whose
body is one pure i64 expression covering the whole body (instead of exactly
`i64.const C; end`) now produces a known result whenever the i64 expression
window folds it to a non-negative value. The body may use constants, known
immutable i32/i64 globals, window writes to locals, i32/i64 binary operations,
comparisons and extensions. A direct call inside the body, an unwritten local
leaf, an instruction before the expression, a negative result, parameters,
multiple results and non-i64 results keep the result unobserved. The result
still feeds direct-call argument slots and remains a boundary in the loop
initial-value and bound windows, which pass an empty result map.

Fixtures cover an i64 add expression, an i32 leaf extended to i64, an expression
with local.tee, a known immutable i64 global, a comparison extended to i64 and
folded to 1 with a step-1 countdown, and the controls where the result stays
unobserved: an
unwritten local, an instruction before the expression, a direct call to an
unobserved callee and a mutable global. They also cover budget exhaustion, both engines, determinism,
output files, schema validation and fail-closed rejections.

Usage: python3 script/gc_phase_c48_test.py [--cli PATH] [--wasm-tools PATH]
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
MAGIC = b"\0asm\x01\0\0\0"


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


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def helper_i64(step=2):
    return (
        b"\x01\x01\x7e" + b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x42" + bytes([step]) + b"\x7d\x22\x01\x50\x45\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def helper_i64_writing(step=2):
    # Same countdown helper, but it writes global 0 first so the i64 global
    # value is not known anywhere.
    return (
        b"\x01\x01\x7e" + b"\x42\x00\x24\x00" + b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x42" + bytes([step]) + b"\x7d\x22\x01\x50\x45\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def three_func_module(root_body, expr_type, expr_body, helper_body,
                      global_entries=()):
    """`run` is function 0; function 1 returns i64; function 2 counts down."""
    root_type = bytes([0x60, 0x00, 0x01, 0x7F])
    helper_type = bytes([0x60, 0x01, 0x7E, 0x01, 0x7F])
    types = section(1, vec([root_type, expr_type, helper_type]))
    funcs = section(3, vec([bytes([0x00]), bytes([0x01]), bytes([0x02])]))
    payload = MAGIC + types + funcs
    if global_entries:
        payload += section(6, vec(list(global_entries)))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([
            uleb(len(root_body)) + root_body,
            uleb(len(expr_body)) + expr_body,
            uleb(len(helper_body)) + helper_body,
        ]),
    )
    return payload + exports + code


def four_func_module(root_body, expr_body, helper_body, const_body):
    """`run` calls the expression body (1), then the countdown helper (2);
    function 1 itself calls a constant helper (3)."""
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x00, 0x01, 0x7E]),
            bytes([0x60, 0x01, 0x7E, 0x01, 0x7F]),
            bytes([0x60, 0x00, 0x01, 0x7E]),
        ]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01]), bytes([0x02]),
                            bytes([0x03])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([
            uleb(len(root_body)) + root_body,
            uleb(len(expr_body)) + expr_body,
            uleb(len(helper_body)) + helper_body,
            uleb(len(const_body)) + const_body,
        ]),
    )
    return MAGIC + types + funcs + exports + code


CONST0 = bytes([0x60, 0x00, 0x01, 0x7E])
GLOBAL_I64_IMMUTABLE_4 = bytes([0x7E, 0x00]) + b"\x42\x04\x0b"
GLOBAL_I64_MUTABLE_4 = bytes([0x7E, 0x01]) + b"\x42\x04\x0b"

LOCAL_ROOT = b"\x01\x01\x7e" + b"\x10\x01\x21\x00" + b"\x20\x00\x10\x02\x0b"

ADD_BODY = b"\x00\x42\x04\x42\x00\x7c\x0b"
EXTEND_BODY = b"\x00\x41\x04\xad\x0b"
TEE_BODY = b"\x01\x01\x7e" + b"\x42\x02\x42\x02\x7e\x22\x00\x0b"
GLOBAL_BODY = b"\x00\x23\x00\x0b"
COMPARE_BODY = b"\x00\x42\x04\x42\x04\x51\xad\x0b"
LOCAL_READ_BODY = b"\x01\x01\x7e" + b"\x20\x00\x42\x02\x7c\x0b"
DEAD_PREFIX_BODY = b"\x00\x42\x04\x1a\x42\x04\x0b"

FIXTURES = {
    "i64-expr-add": (
        three_func_module(LOCAL_ROOT, CONST0, ADD_BODY, helper_i64(2)), [], 4
    ),
    "i64-expr-extend": (
        three_func_module(LOCAL_ROOT, CONST0, EXTEND_BODY, helper_i64(2)), [], 4
    ),
    "i64-expr-tee": (
        three_func_module(LOCAL_ROOT, CONST0, TEE_BODY, helper_i64(2)), [], 4
    ),
    "i64-expr-global": (
        three_func_module(
            LOCAL_ROOT, CONST0, GLOBAL_BODY, helper_i64(2),
            [GLOBAL_I64_IMMUTABLE_4],
        ), [], 4
    ),
    "i64-expr-compare": (
        three_func_module(LOCAL_ROOT, CONST0, COMPARE_BODY, helper_i64(1)), [], 2
    ),
    "i64-expr-local-read": (
        three_func_module(LOCAL_ROOT, CONST0, LOCAL_READ_BODY, helper_i64(2)),
        [], 2
    ),
    "i64-expr-dead-prefix": (
        three_func_module(LOCAL_ROOT, CONST0, DEAD_PREFIX_BODY, helper_i64(2)),
        [], 4
    ),
    "i64-expr-call-inside": (
        four_func_module(
            b"\x00\x10\x01\x10\x02\x0b", b"\x00\x10\x03\x0b",
            helper_i64(2), b"\x01\x01\x7e\x20\x00\x42\x02\x7c\x0b",
        ), [], 2
    ),
    "i64-expr-mutable-global": (
        three_func_module(
            LOCAL_ROOT, CONST0, GLOBAL_BODY, helper_i64_writing(2),
            [GLOBAL_I64_MUTABLE_4],
        ), [], 4
    ),
}

BOUNDED = (
    ("i64-expr-add", 4),
    ("i64-expr-extend", 4),
    ("i64-expr-tee", 4),
    ("i64-expr-global", 4),
    ("i64-expr-compare", 2),
)
UNBOUNDED = (
    ("i64-expr-local-read", "2"),
    ("i64-expr-dead-prefix", "4"),
    ("i64-expr-call-inside", "2"),
    ("i64-expr-mutable-global", "4"),
)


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
        print(f"gc-phase-c48: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c48: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c48: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c48_"))
    originals = {}
    metered = {}
    for fixture, (payload, fixture_args, _) in FIXTURES.items():
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        if not check(f"instrument {fixture}", rc == 0, f"exit={rc} {err.strip()[:160]}"):
            continue
        originals[fixture] = original
        metered[fixture] = target
    if len(metered) != len(FIXTURES):
        print(f"gc-phase-c48: {len(FAILURES)} failure(s) while preparing fixtures")
        return 1

    def report(fixture, *extra, expected_rc=0):
        fixture_args = FIXTURES[fixture][1]
        arg_argv = []
        for value in fixture_args:
            arg_argv.extend(["--arg", value])
        rc, doc, out, err = run_json(
            cli, "gc-run", originals[fixture], metered[fixture], "--export", "run",
            *arg_argv, "--json", *extra
        )
        check(f"gc-run {fixture} exit", rc == expected_rc,
              f"exit={rc} expected={expected_rc} {err.strip()[:160]}")
        check(f"gc-run {fixture} JSON", doc is not None, out.strip()[:160])
        if doc is not None and schema is not None:
            errors = list(schema.iter_errors(doc))
            check(f"gc-run {fixture} schema", not errors,
                  "; ".join(e.message for e in errors[:3]))
        return doc or {}

    def bounded(fixture, bound, charge):
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} shape", doc.get("shape") == "branch-graph",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "bounded-loop",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind",
              doc.get("bound_kind") == "branch-upper-bound",
              doc.get("bound_kind"))
        check(f"{fixture} static", doc.get("static_cost_total") == 2,
              str(doc.get("static_cost_total")))
        check(f"{fixture} expected", doc.get("expected_charge") == bound,
              str(doc.get("expected_charge")))
        check(f"{fixture} bound", doc.get("bound") == bound,
              str(doc.get("bound")))
        check(f"{fixture} site count", doc.get("site_count") == 1,
              str(doc.get("site_count")))
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 3,
              str(doc.get("reachable_body_count")))
        check(f"{fixture} reachable sites",
              doc.get("reachable_site_count") == 1,
              str(doc.get("reachable_site_count")))
        check(f"{fixture} call edges", doc.get("call_edge_count") == 2,
              str(doc.get("call_edge_count")))
        check(f"{fixture} max executions",
              doc.get("max_body_executions") == 1,
              str(doc.get("max_body_executions")))
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged",
              v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    def unbounded(fixture, charge):
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} shape", doc.get("shape") == "control-flow",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "loop-cycle",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind", doc.get("bound_kind") == "none")
        check(f"{fixture} bound", doc.get("bound") == 0)
        check(f"{fixture} expected", doc.get("expected_charge") == 0,
              str(doc.get("expected_charge")))
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 0)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged",
              v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. Pure i64 expression bodies produce known call results.
    for fixture, bound in BOUNDED:
        bounded(fixture, bound, bound)

    # 2. Unwritten locals, dead prefixes, nested calls and mutable globals
    #    keep the result unobserved; the engine still charges the runtime loop.
    for fixture, charge in UNBOUNDED:
        unbounded(fixture, charge)

    # 3. Budget below the declared upper bound is an expected difference.
    doc = report("i64-expr-add", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on an expression call result.
    doc = report("i64-expr-add", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["i64-expr-add"],
                               metered["i64-expr-add"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["i64-expr-add"],
                               metered["i64-expr-add"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "i64-expr-add.run.json"
    rc, out, err = run(cli, "gc-run", originals["i64-expr-add"],
                       metered["i64-expr-add"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 4)
    rc, _, err = run(cli, "gc-run", originals["i64-expr-add"],
                     originals["i64-expr-add"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-expr-add"],
                     metered["i64-expr-extend"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-expr-add"],
                     metered["i64-expr-add"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-expr-add"],
                     metered["i64-expr-add"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-expr-add"],
                     metered["i64-expr-add"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-expr-add"],
                     metered["i64-expr-add"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c48: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

    # 7. External validator agreement on every original and metered module.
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
        print(f"gc-phase-c48: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c48: not executed: wasm-tools unavailable")

    print(f"gc-phase-c48: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c48: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c48: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
