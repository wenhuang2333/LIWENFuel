#!/usr/bin/env python3
"""Phase C C90 remaining signed descending comparison contract test.

C87 accepted `gt_s` against zero, C89 accepted `ge_s` against zero. C90
accepts the remaining signed comparisons in the same canonical tail:
`eq`/`ne`/`lt_s`/`le_s` against a literal 0 or 1, and `gt_s`/`ge_s`
against 1. The trip count is computed per predicate: `gt_s` uses
ceil((init - K) / step) with a floor of one iteration, `ge_s` uses
floor((init - K) / step) + 1, `lt_s`/`le_s` run once only when the first
value already falsifies the comparison, `eq` runs twice only when the
first value equals K, and `ne` runs (init - K) / step only when the
difference is a multiple of the step. Combinations whose comparison stays
true while the counter keeps falling are rejected as `loop-cycle`, as are
constants above one and unsigned comparisons. Step sources follow C88
(literal, known non-counter local, known global). The contract also covers
budget exhaustion, both engines, determinism, output files, schema
validation and fail-closed rejections.

Usage: python3 script/gc_phase_c90_test.py [--cli PATH] [--wasm-tools PATH]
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


def loop_call_module(root_body, callee_body):
    """`run` (function 0, ()->i32) calls the pure i64 expression body
    (function 1, ()->i64) from an i32 loop window."""
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x00, 0x01, 0x7E]),
        ]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([
            uleb(len(root_body)) + root_body,
            uleb(len(callee_body)) + callee_body,
        ]),
    )
    return MAGIC + types + funcs + exports + code


I32_GT_ONE = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x01\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_GT_ONE = (
    b"\x01\x01\x7e" + b"\x42\x09\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x04\x7d\x22\x00" + b"\x42\x01\x55\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_GE_ONE = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x01\x4e\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_LT_ZERO = (
    b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x48\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_LT_ONE = (
    b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x01\x53\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_LE_ZERO = (
    b"\x01\x01\x7f" + b"\x41\x03\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x4c\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_LE_ONE = (
    b"\x01\x01\x7e" + b"\x42\x04\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x01\x57\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_EQ_ONE = (
    b"\x01\x01\x7f" + b"\x41\x03\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x01\x46\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_EQ_ZERO = (
    b"\x01\x01\x7e" + b"\x42\x02\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x00\x51\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_NE_ZERO = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x47\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_NE_ONE = (
    b"\x01\x01\x7e" + b"\x42\x05\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x01\x52\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_GT_CONST_TWO = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x02\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_NE_CONST_TWO = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x02\x47\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_EQ_INIT_UNKNOWN = (
    b"\x01\x01\x7f" + b"\x20\x00\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x46\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)

CONST4 = b"\x00\x42\x04\x0b"

FIXTURES = {
    "i32-gt-one": (
        loop_call_module(I32_GT_ONE, CONST4), [], 6, 6, 1, 0, 1
    ),
    "i64-gt-one": (
        loop_call_module(I64_GT_ONE, CONST4), [], 4, 4, 1, 0, 1
    ),
    "i32-ge-one": (
        loop_call_module(I32_GE_ONE, CONST4), [], 6, 6, 1, 0, 1
    ),
    "i32-lt-zero": (
        loop_call_module(I32_LT_ZERO, CONST4), [], 2, 2, 1, 0, 1
    ),
    "i64-lt-one": (
        loop_call_module(I64_LT_ONE, CONST4), [], 2, 2, 1, 0, 1
    ),
    "i32-le-zero": (
        loop_call_module(I32_LE_ZERO, CONST4), [], 2, 2, 1, 0, 1
    ),
    "i64-le-one": (
        loop_call_module(I64_LE_ONE, CONST4), [], 2, 2, 1, 0, 1
    ),
    "i32-eq-one": (
        loop_call_module(I32_EQ_ONE, CONST4), [], 4, 4, 1, 0, 1
    ),
    "i64-eq-zero": (
        loop_call_module(I64_EQ_ZERO, CONST4), [], 4, 4, 1, 0, 1
    ),
    "i32-ne-zero": (
        loop_call_module(I32_NE_ZERO, CONST4), [], 6, 6, 1, 0, 1
    ),
    "i64-ne-one": (
        loop_call_module(I64_NE_ONE, CONST4), [], 4, 4, 1, 0, 1
    ),
    "i32-gt-const-two": (
        loop_call_module(I32_GT_CONST_TWO, CONST4), [], 0, 4, 0, 0, 0
    ),
    "i32-ne-const-two": (
        loop_call_module(I32_NE_CONST_TWO, CONST4), [], 0, 4, 0, 0, 0
    ),
    "i32-eq-init-unknown": (
        loop_call_module(I32_EQ_INIT_UNKNOWN, CONST4), [], 0, 2, 0, 0, 0
    ),
}

BOUNDED = (
    ("i32-gt-one", 6, 6, 1, 0, 1),
    ("i64-gt-one", 4, 4, 1, 0, 1),
    ("i32-ge-one", 6, 6, 1, 0, 1),
    ("i32-lt-zero", 2, 2, 1, 0, 1),
    ("i64-lt-one", 2, 2, 1, 0, 1),
    ("i32-le-zero", 2, 2, 1, 0, 1),
    ("i64-le-one", 2, 2, 1, 0, 1),
    ("i32-eq-one", 4, 4, 1, 0, 1),
    ("i64-eq-zero", 4, 4, 1, 0, 1),
    ("i32-ne-zero", 6, 6, 1, 0, 1),
    ("i64-ne-one", 4, 4, 1, 0, 1),
)
UNBOUNDED = (
    ("i32-gt-const-two", 2, "4"),
    ("i32-ne-const-two", 2, "4"),
    ("i32-eq-init-unknown", 2, "2"),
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
        print(f"gc-phase-c90: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c90: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c90: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c90_"))
    originals = {}
    metered = {}
    for fixture, (payload, fixture_args, _, _, _, _, _) in FIXTURES.items():
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        if not check(f"instrument {fixture}", rc == 0, f"exit={rc} {err.strip()[:160]}"):
            continue
        originals[fixture] = original
        metered[fixture] = target
    if len(metered) != len(FIXTURES):
        print(f"gc-phase-c90: {len(FAILURES)} failure(s) while preparing fixtures")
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

    def bounded(fixture, bound, charge, bodies, edges, executions):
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
              doc.get("reachable_body_count") == bodies,
              str(doc.get("reachable_body_count")))
        check(f"{fixture} reachable sites",
              doc.get("reachable_site_count") == 1,
              str(doc.get("reachable_site_count")))
        check(f"{fixture} call edges", doc.get("call_edge_count") == edges,
              str(doc.get("call_edge_count")))
        check(f"{fixture} max executions",
              doc.get("max_body_executions") == executions,
              str(doc.get("max_body_executions")))
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged",
              v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    def unbounded(fixture, expected, charge):
        doc = report(fixture, "--engine", "v8")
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
        check(f"{fixture} charged",
              v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. The remaining signed comparisons bound the canonical descending loop.
    for fixture, bound, charge, bodies, edges, executions in BOUNDED:
        bounded(fixture, bound, charge, bodies, edges, executions)

    # 2. A comparison constant above one and an unknown init stay unbounded.
    for fixture, expected, charge in UNBOUNDED:
        unbounded(fixture, expected, charge)

    # 3. Budget below the declared upper bound is an expected difference.
    doc = report("i32-gt-one", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on a gt_s countdown loop.
    doc = report("i32-gt-one", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["i32-gt-one"],
                               metered["i32-gt-one"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["i32-gt-one"],
                               metered["i32-gt-one"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "i32-gt-one.run.json"
    rc, out, err = run(cli, "gc-run", originals["i32-gt-one"],
                       metered["i32-gt-one"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 6)
    rc, _, err = run(cli, "gc-run", originals["i32-gt-one"],
                     originals["i32-gt-one"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-gt-one"],
                     metered["i32-gt-const-two"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-gt-one"],
                     metered["i32-gt-one"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-gt-one"],
                     metered["i32-gt-one"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-gt-one"],
                     metered["i32-gt-one"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-gt-one"],
                     metered["i32-gt-one"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c90: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c90: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c90: not executed: wasm-tools unavailable")

    print(f"gc-phase-c90: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c90: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c90: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
