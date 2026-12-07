#!/usr/bin/env python3
"""Phase C C35 i64 parameter contract test.

C35 binds exported i64 parameters from `--arg` values in 1..2^63-1 and seeds
them into the C33 typed i64 expression window as known i64 leaves. A root
`run(i64)` whose countdown init or ascending bound reads the parameter is
bounded for that call; a parameter that is written, missing or outside the
known domain stays unknown. Since C38 a zero argument is known, so the bound
p+1 = 1 is one trip. Positional arguments follow the export
signature: the CLI prefixes `i64:` on i64 positions for the V8 executor,
which converts them to BigInt, while wasm5 receives the raw decimal value.

Fixtures cover a parameter countdown init, a parameter ascending bound, an
arithmetic bound over the parameter, a written parameter, a zero argument,
and a mixed `run(i32, i64)` signature that checks positional prefixing.
They also cover budget exhaustion, both engines, determinism, output files,
schema validation and fail-closed rejections.

Usage: python3 script/gc_phase_c35_test.py [--cli PATH] [--wasm-tools PATH]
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


I64_PARAM_TYPE = bytes([0x60, 0x01, 0x7E, 0x01, 0x7F])
I32_I64_PARAM_TYPE = bytes([0x60, 0x02, 0x7F, 0x7E, 0x01, 0x7F])

SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def i64_param_countdown():
    # Local 1 starts at the parameter and counts down by 2.
    return (
        b"\x01\x01\x7e" + b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x42\x02\x7d\x22\x01\x50\x45\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i64_param_ascending():
    # Ascending bound is the parameter plus one; step 2.
    return (
        b"\x01\x01\x7e" + b"\x42\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\x42\x01\x7c" +
        b"\x54\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i64_param_arith():
    # Ascending bound is the parameter plus three; step 2.
    return (
        b"\x01\x01\x7e" + b"\x42\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x42\x02\x7c\x22\x01" + b"\x20\x00\x42\x03\x7c" +
        b"\x54\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i64_param_written():
    # Writing the parameter invalidates its argument; the runtime value is 6
    # so the fixture still terminates.
    return (
        b"\x01\x01\x7e" + b"\x42\x06\x21\x00" + b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x42\x02\x7d\x22\x01\x50\x45\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def mixed_param_countdown():
    # run(i32, i64): local 2 starts at the i64 parameter and counts down by 2.
    return (
        b"\x01\x01\x7e" + b"\x20\x01\x21\x02" +
        b"\x03\x40" + SITE +
        b"\x20\x02\x42\x02\x7d\x22\x02\x50\x45\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


FIXTURES = {
    "i64-param-countdown": (
        single_func_module(I64_PARAM_TYPE, i64_param_countdown()),
        ["6"],
    ),
    "i64-param-ascending": (
        single_func_module(I64_PARAM_TYPE, i64_param_ascending()),
        ["5"],
    ),
    "i64-param-arith": (
        single_func_module(I64_PARAM_TYPE, i64_param_arith()),
        ["5"],
    ),
    "i64-param-written": (
        single_func_module(I64_PARAM_TYPE, i64_param_written()),
        ["6"],
    ),
    "i64-param-zero": (
        single_func_module(I64_PARAM_TYPE, i64_param_ascending()),
        ["0"],
    ),
    "mixed-i32-i64-params": (
        single_func_module(I32_I64_PARAM_TYPE, mixed_param_countdown()),
        ["3", "6"],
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
        print(f"gc-phase-c35: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c35: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c35: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c35_"))
    originals = {}
    metered = {}
    for fixture, (payload, fixture_args) in FIXTURES.items():
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        if not check(f"instrument {fixture}", rc == 0, f"exit={rc} {err.strip()[:160]}"):
            continue
        originals[fixture] = original
        metered[fixture] = target
    if len(metered) != len(FIXTURES):
        print(f"gc-phase-c35: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. An exported i64 parameter feeds countdown and ascending bounds.
    bounded("i64-param-countdown", 6, 6, 0, 1, 2, 1, 1)
    bounded("i64-param-ascending", 6, 6, 0, 1, 2, 1, 1)
    bounded("i64-param-arith", 8, 8, 0, 1, 2, 1, 1)

    # 2. A written parameter and a zero argument stay unknown.
    unbounded("i64-param-written", 6)
    bounded("i64-param-zero", 2, 2, 0, 1, 2, 1, 1)

    # 3. Mixed i32/i64 signatures follow the positional kinds.
    bounded("mixed-i32-i64-params", 6, 6, 0, 1, 2, 1, 1)

    # 4. Budget below the parameter upper bound is an expected difference.
    doc = report("i64-param-countdown", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 5. Both engines and determinism on the parameter bound.
    doc = report("i64-param-ascending", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["i64-param-ascending"],
                               metered["i64-param-ascending"], "--export", "run",
                               "--arg", "5", "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["i64-param-ascending"],
                               metered["i64-param-ascending"], "--export", "run",
                               "--arg", "5", "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 6. -o handling and fail-closed negatives.
    out_file = work / "i64-param-countdown.run.json"
    rc, out, err = run(cli, "gc-run", originals["i64-param-countdown"],
                       metered["i64-param-countdown"], "--export", "run",
                       "--arg", "6", "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 6)
    rc, _, err = run(cli, "gc-run", originals["i64-param-countdown"],
                     originals["i64-param-countdown"], "--export", "run",
                     "--arg", "6")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-param-countdown"],
                     metered["i64-param-ascending"], "--export", "run",
                     "--arg", "5")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-param-countdown"],
                     metered["i64-param-countdown"], "--export", "absent",
                     "--arg", "6")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-param-countdown"],
                     metered["i64-param-countdown"], "--export", "run",
                     "--arg", "6", "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-param-countdown"],
                     metered["i64-param-countdown"], "--export", "run",
                     "--arg", "6", "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-param-countdown"],
                     metered["i64-param-countdown"], "--export", "run",
                     "--arg", "6", "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 7. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c35: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

    # 8. External validator agreement on every original and metered module.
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
        print(f"gc-phase-c35: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c35: not executed: wasm-tools unavailable")

    print(f"gc-phase-c35: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c35: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c35: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
