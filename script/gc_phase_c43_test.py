#!/usr/bin/env python3
"""Phase C C43 merged local argument contract test.

C43 extends the direct-call argument window so a non-parameter local is usable
when its last write precedes the read, even if it has several writes or the
final value comes from C41/C42 branch merges. A direct `call` (0x10) is treated
as straight-line for caller locals; tail, indirect and function-reference
calls remain barriers. A write after the read, differing branch values or an
unknown source keeps the whole argument tuple unobserved.

Fixtures cover i32/i64 same-value merges, a no-else merge, a two-merge chain,
two entry writes, differing merges and a write after the read. They also cover
budget exhaustion, both engines, determinism, output files, schema validation
and fail-closed rejections.

Usage: python3 script/gc_phase_c43_test.py [--cli PATH] [--wasm-tools PATH]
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


def two_func_module(root_body, helper_body, helper_kind=0x7F):
    """`run` is function 0, exported; the helper takes one integer parameter."""
    root_type = bytes([0x60, 0x00, 0x01, 0x7F])
    helper_type = bytes([0x60, 0x01, helper_kind, 0x01, 0x7F])
    types = section(1, vec([root_type, helper_type]))
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([uleb(len(root_body)) + root_body, uleb(len(helper_body)) + helper_body]),
    )
    return MAGIC + types + funcs + exports + code


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def helper_i32():
    return (
        b"\x01\x01\x7f" + b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x41\x02\x6b\x22\x01\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def helper_i64():
    return (
        b"\x01\x01\x7e" + b"\x20\x00\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x42\x02\x7d\x22\x01\x50\x45\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def if32(value_then, value_else):
    return (
        b"\x41\x00\x04\x40" +
        b"\x41" + bytes([value_then]) + b"\x21\x00" +
        b"\x05" +
        b"\x41" + bytes([value_else]) + b"\x21\x00" +
        b"\x0b"
    )


def no_else32(value_then):
    return (
        b"\x41\x00\x04\x40" +
        b"\x41" + bytes([value_then]) + b"\x21\x00" +
        b"\x0b"
    )


def if64(value_then, value_else):
    return (
        b"\x41\x00\x04\x40" +
        b"\x42" + bytes([value_then]) + b"\x21\x00" +
        b"\x05" +
        b"\x42" + bytes([value_else]) + b"\x21\x00" +
        b"\x0b"
    )


def call_arg(prefix):
    return prefix + b"\x20\x00\x10\x01\x0b"


FIXTURES = {
    "i32-arg-merge": (
        two_func_module(call_arg(b"\x01\x01\x7f" + if32(4, 4)), helper_i32()),
        [],
    ),
    "i32-arg-noelse": (
        two_func_module(
            call_arg(b"\x01\x01\x7f" + b"\x41\x04\x21\x00" + no_else32(4)),
            helper_i32(),
        ),
        [],
    ),
    "i32-arg-multi": (
        two_func_module(
            call_arg(b"\x01\x01\x7f" + b"\x41\x06\x21\x00\x41\x06\x21\x00"),
            helper_i32(),
        ),
        [],
    ),
    "i32-arg-chain": (
        two_func_module(
            call_arg(b"\x01\x01\x7f" + if32(4, 4) + if32(4, 4)),
            helper_i32(),
        ),
        [],
    ),
    "i32-arg-differ": (
        two_func_module(
            call_arg(b"\x01\x01\x7f" + if32(2, 4)),
            helper_i32(),
        ),
        [],
    ),
    "i32-arg-write-after": (
        two_func_module(
            b"\x01\x01\x7f" + if32(4, 4) +
            b"\x20\x00\x10\x01\x21\x00\x41\x00\x0b",
            helper_i32(),
        ),
        [],
    ),
    "i64-arg-merge": (
        two_func_module(
            call_arg(b"\x01\x01\x7e" + if64(4, 4)),
            helper_i64(), 0x7E,
        ),
        [],
    ),
    "i64-arg-multi": (
        two_func_module(
            call_arg(b"\x01\x01\x7e" + b"\x42\x06\x21\x00\x42\x06\x21\x00"),
            helper_i64(), 0x7E,
        ),
        [],
    ),
    "i64-arg-differ": (
        two_func_module(
            call_arg(b"\x01\x01\x7e" + if64(2, 4)),
            helper_i64(), 0x7E,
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
        print(f"gc-phase-c43: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c43: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c43: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c43_"))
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
        print(f"gc-phase-c43: {len(FAILURES)} failure(s) while preparing fixtures")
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
              doc.get("reachable_body_count") == 2,
              str(doc.get("reachable_body_count")))
        check(f"{fixture} reachable sites",
              doc.get("reachable_site_count") == 1,
              str(doc.get("reachable_site_count")))
        check(f"{fixture} call edges", doc.get("call_edge_count") == 1,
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

    # 1. Merged and twice-written locals feed the canonical callee loop.
    bounded("i32-arg-merge", 4, 4)
    bounded("i32-arg-noelse", 4, 4)
    bounded("i32-arg-multi", 6, 6)
    bounded("i32-arg-chain", 4, 4)
    bounded("i64-arg-merge", 4, 4)
    bounded("i64-arg-multi", 6, 6)

    # 2. Differing merges and a write after the read stay unobserved.
    unbounded("i32-arg-differ", 4)
    unbounded("i32-arg-write-after", 4)
    unbounded("i64-arg-differ", 4)

    # 3. Budget below the declared upper bound is an expected difference.
    doc = report("i32-arg-merge", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on a merged argument.
    doc = report("i32-arg-merge", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["i32-arg-merge"],
                               metered["i32-arg-merge"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["i32-arg-merge"],
                               metered["i32-arg-merge"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "i32-arg-merge.run.json"
    rc, out, err = run(cli, "gc-run", originals["i32-arg-merge"],
                       metered["i32-arg-merge"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 4)
    rc, _, err = run(cli, "gc-run", originals["i32-arg-merge"],
                     originals["i32-arg-merge"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-arg-merge"],
                     metered["i32-arg-differ"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-arg-merge"],
                     metered["i32-arg-merge"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-arg-merge"],
                     metered["i32-arg-merge"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-arg-merge"],
                     metered["i32-arg-merge"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i32-arg-merge"],
                     metered["i32-arg-merge"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c43: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c43: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c43: not executed: wasm-tools unavailable")

    print(f"gc-phase-c43: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c43: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c43: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
