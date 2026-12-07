#!/usr/bin/env python3
"""Phase C C41 branch-merge contract test.

C41 lets the first control-flow instruction be a void `if`/`else` whose two
arms are straight-line and end with the same known value written to the same
non-parameter local. The merge value is usable at the loop position; the
straight-line instructions between the merge and the first `loop` continue
to update the local state. A different or unknown arm value keeps the merge
unknown, and any write inside the first loop or later clears the merged value.
Nested control flow, calls and jumps inside the arms fall back to the C40
rules; parameters stay invalidated by any write.

Fixtures cover an i32 init and bound from a same-value merge, the i64
counterparts, and four controls: different arm values and a write inside the
loop body, for both widths. They also cover budget exhaustion, both engines,
determinism, output files, schema validation and fail-closed rejections.

Usage: python3 script/gc_phase_c41_test.py [--cli PATH] [--wasm-tools PATH]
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


def one_func_module(body):
    """`run` is function 0, exported, `()->i32`; the body carries its locals."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(10, vec([uleb(len(body)) + body]))
    return MAGIC + types + funcs + exports + code


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def i32_merge(value_then, value_else):
    """Void if/else with both arms writing the same-width constants to L1."""
    return (
        b"\x41\x00\x04\x40" +
        b"\x41" + bytes([value_then]) + b"\x21\x01" +
        b"\x05" +
        b"\x41" + bytes([value_else]) + b"\x21\x01" +
        b"\x0b"
    )


def i64_merge(value_then, value_else):
    return (
        b"\x41\x00\x04\x40" +
        b"\x42" + bytes([value_then]) + b"\x21\x01" +
        b"\x05" +
        b"\x42" + bytes([value_else]) + b"\x21\x01" +
        b"\x0b"
    )


def i32_countdown(prefix):
    return (
        prefix +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i64_countdown(prefix):
    return (
        prefix +
        b"\x03\x40" + SITE +
        b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i32_ascending(prefix):
    return (
        prefix +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x20\x01" +
        b"\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def i64_ascending(prefix):
    return (
        prefix +
        b"\x03\x40" + SITE +
        b"\x20\x00\x42\x02\x7c\x22\x00" + b"\x20\x01" +
        b"\x54\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


FIXTURES = {
    "i32-merge-init": (
        one_func_module(i32_countdown(
            b"\x01\x02\x7f" +
            i32_merge(4, 4) +
            b"\x20\x01\x21\x00"
        )),
        [],
    ),
    "i32-merge-bound": (
        one_func_module(i32_ascending(
            b"\x01\x02\x7f" +
            i32_merge(4, 4) +
            b"\x41\x00\x21\x00"
        )),
        [],
    ),
    "i64-merge-init": (
        one_func_module(i64_countdown(
            b"\x01\x02\x7e" +
            i64_merge(4, 4) +
            b"\x20\x01\x21\x00"
        )),
        [],
    ),
    "i64-merge-bound": (
        one_func_module(i64_ascending(
            b"\x01\x02\x7e" +
            i64_merge(4, 4) +
            b"\x42\x00\x21\x00"
        )),
        [],
    ),
    "i32-merge-differ": (
        one_func_module(i32_countdown(
            b"\x01\x02\x7f" +
            i32_merge(2, 4) +
            b"\x20\x01\x21\x00"
        )),
        [],
    ),
    "i32-merge-late": (
        one_func_module(
            b"\x01\x02\x7f" +
            i32_merge(4, 4) +
            b"\x20\x01\x21\x00" +
            b"\x03\x40" + SITE + b"\x41\x02\x21\x01" +
            b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
            b"\x0b\x41\x00\x0b"
        ),
        [],
    ),
    "i64-merge-differ": (
        one_func_module(i64_countdown(
            b"\x01\x02\x7e" +
            i64_merge(2, 4) +
            b"\x20\x01\x21\x00"
        )),
        [],
    ),
    "i64-merge-late": (
        one_func_module(
            b"\x01\x02\x7e" +
            i64_merge(4, 4) +
            b"\x20\x01\x21\x00" +
            b"\x03\x40" + SITE + b"\x42\x02\x21\x01" +
            b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
            b"\x0b\x41\x00\x0b"
        ),
        [],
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
        print(f"gc-phase-c41: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c41: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c41: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c41_"))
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
        print(f"gc-phase-c41: {len(FAILURES)} failure(s) while preparing fixtures")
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
              doc.get("reachable_body_count") == 1,
              str(doc.get("reachable_body_count")))
        check(f"{fixture} reachable sites",
              doc.get("reachable_site_count") == 1,
              str(doc.get("reachable_site_count")))
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0,
              str(doc.get("call_edge_count")))
        check(f"{fixture} max executions",
              doc.get("max_body_executions") == 1,
              str(doc.get("max_body_executions")))
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged",
              v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    def unbounded(fixture, charge, expected=2):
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

    # 1. Same-value if/else merges feed the canonical loops.
    bounded("i32-merge-init", 8, 8)
    bounded("i32-merge-bound", 4, 4)
    bounded("i64-merge-init", 4, 4)
    bounded("i64-merge-bound", 4, 4)

    # 2. Different arm values and loop-body writes stay loop-cycle.
    unbounded("i32-merge-differ", 8)
    unbounded("i32-merge-late", 8)
    unbounded("i64-merge-differ", 4)
    unbounded("i64-merge-late", 4)

    # 3. Budget below the declared upper bound is an expected difference.
    doc = report("i32-merge-init", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on a merge-feeding loop.
    doc = report("i32-merge-init", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["i32-merge-init"],
                               metered["i32-merge-init"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["i32-merge-init"],
                               metered["i32-merge-init"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "i32-merge-init.run.json"
    rc, out, err = run(cli, "gc-run", originals["i32-merge-init"],
                       metered["i32-merge-init"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 8)
    rc, _, err = run(cli, "gc-run", originals["i32-merge-init"],
                     originals["i32-merge-init"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-merge-init"],
                     metered["i32-merge-late"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-merge-init"],
                     metered["i32-merge-init"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-merge-init"],
                     metered["i32-merge-init"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-merge-init"],
                     metered["i32-merge-init"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-merge-init"],
                     metered["i32-merge-init"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c41: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c41: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c41: not executed: wasm-tools unavailable")

    print(f"gc-phase-c41: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c41: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c41: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
