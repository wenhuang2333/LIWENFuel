#!/usr/bin/env python3
"""Phase C C8 loop-family contract test.

`gc-run` recognizes four canonical constant-trip loop shapes on top of the
C6 branch graph:

    i32/i64 decrement:
      const C; local.set L; loop ... local.get L; const 1; sub;
      local.tee L; br_if 0; end
    i32/i64 unsigned ascending:
      const 0; local.set L; loop ... local.get L; const 1; add;
      local.tee L; const C; lt_u; br_if 0; end

with C >= 1 and no other write to L in the loop body. The loop body then
executes exactly C times. The bound multiplies the body maximum by C, and
nested loops multiply recursively. Signed comparisons, zero bounds,
non-unit steps, counter type mismatches and direct calls inside the loop
stay unbounded.

Fixtures cover i32 and i64 countdowns, i32 and i64 ascending loops, a
mixed nested pair, the C6 branch regression, two rejected ascending forms
and a still-unbounded loop back edge, plus budget exhaustion below the
bound, both engines, determinism, schema validation and fail-closed
rejections.

Usage: python3 script/gc_phase_c8_test.py [--cli PATH] [--wasm-tools PATH]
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

COST_V1_SHA = "82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559"
LAYOUT_SHA = "28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e"
START_FUEL = 100000000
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


def module_multi(bodies, export_index):
    """run() -> i32 exported from the requested body; all bodies share one type."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(export_index)]))
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def module_with_body(body):
    return module_multi([body], 0)


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def const_bytes(kind, value):
    op = 0x41 if kind == 0x7F else 0x42
    return bytes([op, value])


def countdown_body(kind, count):
    decl = bytes([0x01, 0x01, kind])
    if kind == 0x7F:
        tail = b"\x20\x00" + const_bytes(kind, 1) + b"\x6b\x22\x00\x0d\x00"
    else:
        tail = b"\x20\x00" + const_bytes(kind, 1) + b"\x7d\x22\x00\x50\x45\x0d\x00"
    return (
        decl + const_bytes(kind, count) + b"\x21\x00" +
        b"\x03\x40" + SITE + tail + b"\x0b\x41\x00\x0b"
    )


def ascending_body(kind, count, compare):
    decl = bytes([0x01, 0x01, kind])
    add = 0x6A if kind == 0x7F else 0x7C
    return (
        decl + const_bytes(kind, 0) + b"\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00" + const_bytes(kind, 1) + bytes([add]) +
        b"\x22\x00" + const_bytes(kind, count) + bytes([compare]) +
        b"\x0d\x00\x0b\x41\x00\x0b"
    )


def mixed_nested_body():
    return (
        b"\x02\x01\x7f\x01\x7e" +
        b"\x41\x00\x21\x00" +
        b"\x03\x40" +
        b"\x42\x02\x21\x01" +
        b"\x03\x40" + SITE +
        b"\x20\x01\x42\x01\x7d\x22\x01\x50\x45\x0d\x00" +
        b"\x0b" +
        b"\x20\x00\x41\x01\x6a\x22\x00\x41\x02\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


FIXTURES = {
    # C7 regression: i32 decrement by three.
    "i32-countdown-3": module_with_body(countdown_body(0x7F, 3)),
    # i64 decrement by three.
    "i64-countdown-3": module_with_body(countdown_body(0x7E, 3)),
    # i64 unsigned ascending to three.
    "i64-ascending-3": module_with_body(ascending_body(0x7E, 3, 0x54)),
    # i32 unsigned ascending to three.
    "i32-ascending-3": module_with_body(ascending_body(0x7F, 3, 0x49)),
    # Outer i32 ascending 2, inner i64 countdown 2: 2 x 2 x 2 = 8.
    "nested-mixed": module_with_body(mixed_nested_body()),
    # Bound zero: semantically one trip, but not a canonical bounded loop.
    "ascending-zero": module_with_body(ascending_body(0x7F, 0, 0x49)),
    # Signed comparison with a no-wrap bound is bounded since C86.
    "ascending-signed": module_with_body(ascending_body(0x7F, 3, 0x48)),
    # C6 regression: still unbounded back edge.
    "loop-edge": module_with_body(
        bytes([0x00, 0x03, 0x40]) + SITE
        + bytes([0x41, 0x00, 0x0D, 0x00, 0x0B, 0x41, 0x00, 0x0B])
    ),
    # C6 regression: acyclic branch remains branch-graph/acyclic-branches.
    "branch-if": module_with_body(
        bytes([0x00, 0x41, 0x01, 0x04, 0x40]) + SITE
        + bytes([0x0B, 0x41, 0x00, 0x0B])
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
    for item in doc["engines"]:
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
        print(f"gc-phase-c8: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c8: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c8: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c8_"))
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
        print(f"gc-phase-c8: {len(FAILURES)} failure(s) while preparing fixtures")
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

    def bounded(fixture, trips):
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} shape", doc.get("shape") == "branch-graph")
        check(f"{fixture} reason", doc.get("shape_reason") == "bounded-loop")
        check(f"{fixture} site count", doc.get("site_count") == 1)
        check(f"{fixture} static total", doc.get("static_cost_total") == 2)
        check(f"{fixture} expected", doc.get("expected_charge") == 2 * trips,
              str(doc.get("expected_charge")))
        check(f"{fixture} bound kind",
              doc.get("bound_kind") == "branch-upper-bound")
        check(f"{fixture} bound", doc.get("bound") == 2 * trips,
              str(doc.get("bound")))
        check(f"{fixture} reachable sites", doc.get("reachable_site_count") == 1)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} max executions", doc.get("max_body_executions") == 1)
        check(f"{fixture} v8 charged",
              v8.get("metered", {}).get("charged") == str(2 * trips),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. C7 i32 countdown remains bounded.
    bounded("i32-countdown-3", 3)

    # 2. i64 countdown.
    bounded("i64-countdown-3", 3)

    # 3. i64 unsigned ascending.
    bounded("i64-ascending-3", 3)

    # 4. i32 unsigned ascending.
    bounded("i32-ascending-3", 3)

    # 5. Mixed nested loops multiply both trip counts.
    doc, v8 = bounded("nested-mixed", 4)
    check("nested-mixed site count", doc.get("site_count") == 1)
    check("nested-mixed expected 8", doc.get("expected_charge") == 8)
    check("nested-mixed bound 8", doc.get("bound") == 8)
    check("nested-mixed charged 8",
          v8.get("metered", {}).get("charged") == "8")

    # 6. A signed ascending loop whose bound cannot wrap is bounded.
    bounded("ascending-signed", 3)

    # 7. Rejected ascending forms stay control-flow/loop-cycle.
    for fixture in ("ascending-zero",):
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} shape", doc.get("shape") == "control-flow")
        check(f"{fixture} reason", doc.get("shape_reason") == "loop-cycle")
        check(f"{fixture} bound kind", doc.get("bound_kind") == "none")
        check(f"{fixture} bound", doc.get("bound") == 0)
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 0)
        check(f"{fixture} status", doc.get("status") == "passed")

    # 8. C6 unbounded loop back edge remains unclassified.
    doc = report("loop-edge", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("loop-edge shape", doc.get("shape") == "control-flow")
    check("loop-edge reason", doc.get("shape_reason") == "loop-cycle")
    check("loop-edge bound kind", doc.get("bound_kind") == "none")
    check("loop-edge bound", doc.get("bound") == 0)
    check("loop-edge charged", v8.get("metered", {}).get("charged") == "2")

    # 9. C6 branch shape remains acyclic.
    doc = report("branch-if", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("branch regression shape", doc.get("shape") == "branch-graph")
    check("branch regression reason",
          doc.get("shape_reason") == "acyclic-branches")
    check("branch regression bound", doc.get("bound") == 2)
    check("branch regression charged",
          v8.get("metered", {}).get("charged") == "2")

    # 10. Budget below an i64 loop bound is an expected difference.
    doc = report("i64-countdown-3", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("loop budget status", doc.get("status") == "expected-difference")
    check("loop budget assessment", v8.get("assessment") == "expected-difference")
    check("loop budget class",
          v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("loop budget charged", v8.get("metered", {}).get("charged") == "2")
    check("loop budget expected text",
          len(v8.get("expected_differences", [])) == 1)

    # 10. Both runtimes and determinism on an i64 loop.
    doc = report("i64-countdown-3", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed")
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null", wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["i64-countdown-3"],
                               metered["i64-countdown-3"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["i64-countdown-3"],
                               metered["i64-countdown-3"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 11. -o handling and fail-closed negatives.
    out_file = work / "i64-countdown-3.run.json"
    rc, out, err = run(cli, "gc-run", originals["i64-countdown-3"],
                       metered["i64-countdown-3"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file reason", written.get("shape_reason") == "bounded-loop")
        check("output file bound", written.get("bound") == 6)
    rc, _, err = run(cli, "gc-run", originals["i64-countdown-3"],
                     originals["i64-countdown-3"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-countdown-3"],
                     metered["i32-countdown-3"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    tampered = bytearray(metered["i64-countdown-3"].read_bytes())
    index = tampered.find(bytes([0x23, 0x00, 0x42, 0x02]))
    if index >= 0:
        tampered[index + 3] = 0x03
    tampered_path = work / "i64-countdown-3.tampered.wasm"
    tampered_path.write_bytes(bytes(tampered))
    rc, _, err = run(cli, "gc-run", originals["i64-countdown-3"], tampered_path,
                     "--export", "run")
    check("tampered amount rejected", index >= 0 and rc == 2,
          f"index={index} exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-countdown-3"],
                     metered["i64-countdown-3"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-countdown-3"],
                     metered["i64-countdown-3"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-countdown-3"],
                     metered["i64-countdown-3"], "--export", "run", "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["i64-countdown-3"],
                     metered["i64-countdown-3"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 12. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c8: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

    # 13. External validator agreement on every original and metered module.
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
                    print(f"  FAIL wasm-tools validate {path.name}: {proc.stderr.strip()[:120]}")
        check("external validator agreement", accepted == total, f"{accepted}/{total}")
        print(f"gc-phase-c8: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c8: not executed: wasm-tools unavailable")

    print(f"gc-phase-c8: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c8: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c8: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
