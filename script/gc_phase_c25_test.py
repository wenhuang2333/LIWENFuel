#!/usr/bin/env python3
"""Phase C C25 comparison-window contract test.

C25 extends the two pure i32 windows introduced by C20-C24:
`i32.eq`..`i32.ge_u` (0x46..0x4F) join the argument window and the canonical
loop init/bound expression window, and `i32.eqz` (0x45) is accepted with one
operand. Both operands must be known values in 1..2^31-1; a true comparison
folds to 1, which is inside the known-value domain. A false comparison or
`i32.eqz` produces zero, which the windows do not represent, so the result stays
unknown and the call site or loop remains unobserved. Signed and unsigned
comparisons agree because the operand domain is positive. The i64 shapes and
loop steps still accept constants only.

Fixtures cover a true equality argument, a true inequality argument, a false
equality argument, an `i32.eqz` argument, a true greater-than ascending bound
and a false greater-than ascending bound. They also cover budget exhaustion,
both engines, determinism, output files, schema validation and fail-closed
rejections.

Usage: python3 script/gc_phase_c25_test.py [--cli PATH] [--wasm-tools PATH]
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

# One i32 parameter as the ascending bound; local 1 counts 0..param by 2.
ASCENDING_PARAM = (
    b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + SITE +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)


def cmp_arg_eq():
    # 4 == 4 folds to 1; the helper counts 0..1 by 2 (one iteration).
    return b"\x00" + SITE + b"\x41\x04\x41\x04\x46\x10\x01\x0b"


def cmp_arg_ne():
    # 4 != 5 folds to 1; the helper counts 0..1 by 2 (one iteration).
    return b"\x00" + SITE + b"\x41\x04\x41\x05\x47\x10\x01\x0b"


def cmp_arg_false():
    # 4 == 5 folds to zero, outside the known domain.
    return b"\x00" + SITE + b"\x41\x04\x41\x05\x46\x10\x01\x0b"


def cmp_arg_eqz():
    # i32.eqz 4 is zero, outside the known domain.
    return b"\x00" + SITE + b"\x41\x04\x45\x10\x01\x0b"


def cmp_ascending_bound():
    # local 0 counts 0..(4 > 3) = 1 by 1.
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x01\x6a\x22\x00" + b"\x41\x04\x41\x03\x4a" +
        b"\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def cmp_false_bound():
    # local 0 counts 0..(3 > 4) = 0; the comparison is false.
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x01\x6a\x22\x00" + b"\x41\x03\x41\x04\x4a" +
        b"\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


FIXTURES = {
    # A true equality argument folds to the known value 1.
    "cmp-arg-eq": one_param_module(cmp_arg_eq(), ASCENDING_PARAM, b""),
    # A true inequality argument folds to the same known value 1.
    "cmp-arg-ne": one_param_module(cmp_arg_ne(), ASCENDING_PARAM, b""),
    # A false equality argument is zero, so the callee stays unbounded.
    "cmp-arg-false": one_param_module(cmp_arg_false(), ASCENDING_PARAM, b""),
    # i32.eqz of a known positive value is zero, so the callee stays unbounded.
    "cmp-arg-eqz": one_param_module(cmp_arg_eqz(), ASCENDING_PARAM, b""),
    # A true greater-than folds a one-iteration ascending loop bound.
    "cmp-bound-gt": one_param_module(cmp_ascending_bound(), LEAF, b""),
    # A false greater-than is zero, so the loop stays unbounded.
    "cmp-bound-false": one_param_module(cmp_false_bound(), LEAF, b""),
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
        print(f"gc-phase-c25: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c25: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c25: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c25_"))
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
        print(f"gc-phase-c25: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. True comparisons fold to the known value 1.
    bounded("cmp-arg-eq", 4, 4, 1, 1, 4, 2, 2)
    bounded("cmp-arg-ne", 4, 4, 1, 1, 4, 2, 2)
    bounded("cmp-bound-gt", 2, 2, 0, 1, 2, 1, 1)

    # 2. False comparisons and i32.eqz stay unknown.
    unbounded("cmp-arg-false", 4)
    unbounded("cmp-arg-eqz", 4)
    unbounded("cmp-bound-false", 2)

    # 3. Budget below the comparison upper bound is an expected difference.
    doc = report("cmp-bound-gt", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on a true comparison argument.
    doc = report("cmp-arg-eq", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["cmp-arg-eq"],
                               metered["cmp-arg-eq"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["cmp-arg-eq"],
                               metered["cmp-arg-eq"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "cmp-arg-eq.run.json"
    rc, out, err = run(cli, "gc-run", originals["cmp-arg-eq"],
                       metered["cmp-arg-eq"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 4)
    rc, _, err = run(cli, "gc-run", originals["cmp-arg-eq"],
                     originals["cmp-arg-eq"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["cmp-arg-eq"],
                     metered["cmp-arg-false"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["cmp-arg-eq"],
                     metered["cmp-arg-eq"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["cmp-arg-eq"],
                     metered["cmp-arg-eq"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["cmp-arg-eq"],
                     metered["cmp-arg-eq"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["cmp-arg-eq"],
                     metered["cmp-arg-eq"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c25: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c25: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c25: not executed: wasm-tools unavailable")

    print(f"gc-phase-c25: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c25: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c25: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
