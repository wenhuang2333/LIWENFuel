#!/usr/bin/env python3
"""Phase C C27 i64-expression loop contract test.

C27 extends the canonical i64 loop family: the countdown initial value or the
ascending loop bound may be a pure i64 expression window built from
`i64.const`, known immutable i64 `global.get` and the i64 binary arithmetic
0x7C..0x88 (add/sub/mul, signed and unsigned div/rem, bitwise and/or/xor,
shl, shr_s and shr_u). The window must produce exactly one value in
1..2^63-1; zero, negative or overflowing results stay unknown. `local.get`
was outside the i64 window until C28 folded entry straight-line
single-assignment i64 locals, so the local fixture is bounded from C28 on.
The rotation opcodes 0x89/0x8A remain outside the known-value domain. i64
steps stay constants and the i32 window rules are unchanged.

Fixtures cover a global-plus-constant countdown init, a division ascending
bound, a left-shift ascending bound, a zero-valued subtraction bound and a
`local.get` init that stays outside the window. They also cover budget
exhaustion, both engines, determinism, output files, schema validation and
fail-closed rejections.

Usage: python3 script/gc_phase_c27_test.py [--cli PATH] [--wasm-tools PATH]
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


def one_param_module(root_body, helper_body, global_payload):
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x01, 0x7F, 0x01, 0x7F]),
        ]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    globals_ = section(6, global_payload) if global_payload else b""
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([uleb(len(root_body)) + root_body, uleb(len(helper_body)) + helper_body]),
    )
    return b"\0asm\x01\0\0\0" + types + funcs + globals_ + exports + code


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])

LEAF = b"\x00\x41\x00\x0b"


def i64_expr_countdown_init():
    # global.get 0 + 2 = 6; local 0 counts 6..0 by 2.
    return (
        b"\x01\x01\x7e" + b"\x23\x00\x42\x02\x7c\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i64_expr_ascending_bound():
    # local 0 counts 0..(10 / 2) = 5 by 2.
    return (
        b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x0a\x42\x02\x80" +
        b"\x54\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i64_shift_ascending_bound():
    # local 0 counts 0..(3 << 1) = 6 by 2.
    return (
        b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x03\x42\x01\x86" +
        b"\x54\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i64_zero_ascending_bound():
    # local 0 counts 0..(2 - 2) = 0 by 2.
    return (
        b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x42\x02\x42\x02\x7d" +
        b"\x54\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i64_local_get_init():
    # local 1 = 6; local 0 is initialized from local.get 1.
    return (
        b"\x01\x02\x7e" + b"\x42\x06\x21\x01" + b"\x20\x01\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


FIXTURES = {
    # global.get 0 (4) + 2 = 6 as the countdown init; step 2.
    "i64-expr-init": one_param_module(
        i64_expr_countdown_init(), LEAF, b"\x01\x7e\x00\x42\x04\x0b",
    ),
    # 10 / 2 = 5 as the ascending bound; step 2 -> ceil(5/2) trips.
    "i64-expr-bound": one_param_module(
        i64_expr_ascending_bound(), LEAF, b"",
    ),
    # 3 << 1 = 6 as the ascending bound; step 2 -> 3 trips.
    "i64-expr-shl": one_param_module(
        i64_shift_ascending_bound(), LEAF, b"",
    ),
    # 2 - 2 = 0 is outside the known domain.
    "i64-expr-zero": one_param_module(
        i64_zero_ascending_bound(), LEAF, b"",
    ),
    # local.get feeds the window from C28 on: local 1 = 6.
    "i64-expr-local": one_param_module(
        i64_local_get_init(), LEAF, b"",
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
        print(f"gc-phase-c27: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c27: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c27: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c27_"))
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
        print(f"gc-phase-c27: {len(FAILURES)} failure(s) while preparing fixtures")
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
    ):
        doc = report(fixture, "--engine", "v8")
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

    def unbounded(fixture, charge):
        doc = report(fixture, "--engine", "v8")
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

    # 1. Pure i64 expression windows as canonical i64 loop sources.
    bounded("i64-expr-init", 6, 6, 0, 1, 2, 1, 1)
    bounded("i64-expr-bound", 6, 6, 0, 1, 2, 1, 1)
    bounded("i64-expr-shl", 6, 6, 0, 1, 2, 1, 1)

    # 2. Fail-closed forms.
    unbounded("i64-expr-zero", 2)
    bounded("i64-expr-local", 6, 6, 0, 1, 2, 1, 1)

    # 3. Budget below the i64-expression upper bound is an expected difference.
    doc = report("i64-expr-init", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on the division expression bound.
    doc = report("i64-expr-bound", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["i64-expr-bound"],
                               metered["i64-expr-bound"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["i64-expr-bound"],
                               metered["i64-expr-bound"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "i64-expr-init.run.json"
    rc, out, err = run(cli, "gc-run", originals["i64-expr-init"],
                       metered["i64-expr-init"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 6)
    rc, _, err = run(cli, "gc-run", originals["i64-expr-init"],
                     originals["i64-expr-init"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-expr-init"],
                     metered["i64-expr-zero"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-expr-init"],
                     metered["i64-expr-init"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-expr-init"],
                     metered["i64-expr-init"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-expr-init"],
                     metered["i64-expr-init"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-expr-init"],
                     metered["i64-expr-init"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c27: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c27: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c27: not executed: wasm-tools unavailable")

    print(f"gc-phase-c27: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c27: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c27: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
