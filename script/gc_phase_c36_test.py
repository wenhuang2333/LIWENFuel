#!/usr/bin/env python3
"""Phase C C36 i64 sign-extension contract test.

C36 folds `i64.extend8_s` (0xC2), `i64.extend16_s` (0xC3) and
`i64.extend32_s` (0xC4) into the typed i64 expression window. The operand
must be a known i64 value in 1..2^63-1; the low 8/16/32 bits are sign
extended to 64 bits, and only results that stay in 1..2^63-1 are known.
Values whose low 8/16/32 bits set the sign bit extend to a negative and
stay unknown, so the loop remains `loop-cycle`.

Fixtures cover an extend8 bound, an extend16 bound, an extend32 bound and
three sign-bit extensions whose runtime expressions are shifted back to a
small positive bound so the fixtures terminate and charges can be checked.
They also cover budget exhaustion, both engines, determinism, output files,
schema validation and fail-closed rejections.

Usage: python3 script/gc_phase_c36_test.py [--cli PATH] [--wasm-tools PATH]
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


def single_func_module(func_type, body):
    types = section(1, vec([func_type]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(10, vec([uleb(len(body)) + body]))
    return MAGIC + types + funcs + exports + code


NO_PARAM_TYPE = bytes([0x60, 0x00, 0x01, 0x7F])

SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def ascending_extend(bound_expr):
    # Counter local 0 from 0, step 2, ascending bound is the expression.
    return (
        b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x42\x02\x7c\x22\x00" + bound_expr +
        b"\x54\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i64_extend8_bound():
    # (5 extend8_s) + 1 = 6; step 2.
    return ascending_extend(b"\x42\x05\xc2\x42\x01\x7c")


def i64_extend16_bound():
    # (5 extend16_s) + 1 = 6; step 2.
    return ascending_extend(b"\x42\x05\xc3\x42\x01\x7c")


def i64_extend32_bound():
    # (5 extend32_s) + 1 = 6; step 2.
    return ascending_extend(b"\x42\x05\xc4\x42\x01\x7c")


def i64_extend8_sign():
    # 200 extend8_s is -56, so the window stays unknown; the runtime value
    # is shifted right 62 bits to 3 and plus 3 gives 6 to keep it finite.
    return ascending_extend(
        b"\x42\xc8\x01\xc2\x42\x3e\x88\x42\x03\x7c",
    )


def i64_extend16_sign():
    # 40000 extend16_s is -25536; the runtime value shifts to 3, plus 3 = 6.
    return ascending_extend(
        b"\x42\xc0\xb8\x02\xc3\x42\x3e\x88\x42\x03\x7c",
    )


def i64_extend32_sign():
    # 3000000000 extend32_s is negative; the runtime value shifts to 3.
    return ascending_extend(
        b"\x42\x80\xbc\xc1\x96\x0b\xc4\x42\x3e\x88\x42\x03\x7c",
    )


FIXTURES = {
    "i64-extend8-bound": single_func_module(NO_PARAM_TYPE, i64_extend8_bound()),
    "i64-extend16-bound": single_func_module(NO_PARAM_TYPE, i64_extend16_bound()),
    "i64-extend32-bound": single_func_module(NO_PARAM_TYPE, i64_extend32_bound()),
    "i64-extend8-sign": single_func_module(NO_PARAM_TYPE, i64_extend8_sign()),
    "i64-extend16-sign": single_func_module(NO_PARAM_TYPE, i64_extend16_sign()),
    "i64-extend32-sign": single_func_module(NO_PARAM_TYPE, i64_extend32_sign()),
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
        print(f"gc-phase-c36: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c36: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c36: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c36_"))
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
        print(f"gc-phase-c36: {len(FAILURES)} failure(s) while preparing fixtures")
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

    def bounded(fixture, bound, charge, edges, executions, static, sites, bodies):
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
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 0)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged",
              v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. Sign-extension conversions fold into ascending bounds.
    bounded("i64-extend8-bound", 6, 6, 0, 1, 2, 1, 1)
    bounded("i64-extend16-bound", 6, 6, 0, 1, 2, 1, 1)
    bounded("i64-extend32-bound", 6, 6, 0, 1, 2, 1, 1)

    # 2. Sign-bit extensions stay unknown.
    unbounded("i64-extend8-sign", 6)
    unbounded("i64-extend16-sign", 6)
    unbounded("i64-extend32-sign", 6)

    # 3. Budget below the extension upper bound is an expected difference.
    doc = report("i64-extend8-bound", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on the extend16 bound.
    doc = report("i64-extend16-bound", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["i64-extend16-bound"],
                               metered["i64-extend16-bound"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["i64-extend16-bound"],
                               metered["i64-extend16-bound"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "i64-extend8-bound.run.json"
    rc, out, err = run(cli, "gc-run", originals["i64-extend8-bound"],
                       metered["i64-extend8-bound"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 6)
    rc, _, err = run(cli, "gc-run", originals["i64-extend8-bound"],
                     originals["i64-extend8-bound"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-extend8-bound"],
                     metered["i64-extend16-bound"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-extend8-bound"],
                     metered["i64-extend8-bound"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-extend8-bound"],
                     metered["i64-extend8-bound"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-extend8-bound"],
                     metered["i64-extend8-bound"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-extend8-bound"],
                     metered["i64-extend8-bound"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c36: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c36: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c36: not executed: wasm-tools unavailable")

    print(f"gc-phase-c36: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c36: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c36: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
