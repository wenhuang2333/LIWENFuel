#!/usr/bin/env python3
"""Phase C C7 bounded countdown-loop contract test.

`gc-run` recognizes one canonical loop shape on top of the C6 branch graph:

    i32.const C; local.set L; loop
      <body>
      local.get L; i32.const 1; i32.sub; local.tee L; br_if 0
    end

with C >= 1 and no other write to L in the loop body. The loop body then
executes exactly C times. The bound multiplies the body maximum by C, and
nested bounded loops multiply recursively. A direct call inside the loop
body is rejected because the call-graph weighting counts each edge once per
function invocation, not per loop iteration.

Fixtures cover one-trip, three-trip and 2x2 nested loops, the C6 branch
regression, a still-unbounded loop back edge, budget exhaustion below the
bound, both engines, determinism, schema validation and fail-closed
rejections. Real MoonBit `wasm-gc` artifacts remain outside
`gc-restricted-1`.

Usage: python3 script/gc_phase_c7_test.py [--cli PATH] [--wasm-tools PATH]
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


def bounded_loop_body(count):
    """One i32 local; loop body carries one site and decrements the local."""
    return (
        bytes([0x01, 0x01, 0x7F])
        + bytes([0x41, count, 0x21, 0x00])
        + bytes([0x03, 0x40])
        + SITE
        + bytes([0x20, 0x00, 0x41, 0x01, 0x6B, 0x22, 0x00, 0x0D, 0x00])
        + bytes([0x0B, 0x41, 0x00, 0x0B])
    )


def nested_loop_body():
    """Outer two trips, inner two trips, one site: 2 x 2 x 2 = 8."""
    return (
        bytes([0x01, 0x02, 0x7F])
        + bytes([0x41, 0x02, 0x21, 0x00])
        + bytes([0x03, 0x40])
        + bytes([0x41, 0x02, 0x21, 0x01])
        + bytes([0x03, 0x40])
        + SITE
        + bytes([0x20, 0x01, 0x41, 0x01, 0x6B, 0x22, 0x01, 0x0D, 0x00])
        + bytes([0x0B])
        + bytes([0x20, 0x00, 0x41, 0x01, 0x6B, 0x22, 0x00, 0x0D, 0x00])
        + bytes([0x0B])
        + bytes([0x41, 0x00, 0x0B])
    )


FIXTURES = {
    # Three-trip countdown loop with one site: bound 6, charge 6.
    "bounded-3": module_with_body(bounded_loop_body(3)),
    # One-trip countdown loop: still a back edge, bound 2.
    "bounded-1": module_with_body(bounded_loop_body(1)),
    # Nested countdown loops: 2 outer x 2 inner x 2 per site = 8.
    "nested-2x2": module_with_body(nested_loop_body()),
    # C6 regression: if cond { ref.test; drop }; bound 2.
    "branch-if": module_with_body(
        bytes([0x00, 0x41, 0x01, 0x04, 0x40]) + SITE
        + bytes([0x0B, 0x41, 0x00, 0x0B])
    ),
    # Still unbounded: loop back edge with a constant-false condition.
    "loop-edge": module_with_body(
        bytes([0x00, 0x03, 0x40]) + SITE
        + bytes([0x41, 0x00, 0x0D, 0x00, 0x0B, 0x41, 0x00, 0x0B])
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
        print(f"gc-phase-c7: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c7: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c7: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c7_"))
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
        print(f"gc-phase-c7: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. Three-trip countdown loop: bound is three times the site cost.
    doc = report("bounded-3", "--engine", "v8")
    check("bounded-3 status", doc.get("status") == "passed")
    check("bounded-3 schema version", doc.get("schema_version") == "gc-run-report-v2")
    check("bounded-3 shape", doc.get("shape") == "branch-graph")
    check("bounded-3 reason", doc.get("shape_reason") == "bounded-loop")
    check("bounded-3 site count", doc.get("site_count") == 1)
    check("bounded-3 static total", doc.get("static_cost_total") == 2)
    check("bounded-3 expected", doc.get("expected_charge") == 6)
    check("bounded-3 bound kind", doc.get("bound_kind") == "branch-upper-bound")
    check("bounded-3 bound", doc.get("bound") == 6)
    check("bounded-3 reachable bodies", doc.get("reachable_body_count") == 1)
    check("bounded-3 reachable sites", doc.get("reachable_site_count") == 1)
    check("bounded-3 call edges", doc.get("call_edge_count") == 0)
    check("bounded-3 max executions", doc.get("max_body_executions") == 1)
    check("bounded-3 cost sha", doc.get("cost_model_sha256") == COST_V1_SHA)
    check("bounded-3 layout sha", doc.get("layout_sha256") == LAYOUT_SHA)
    check("bounded-3 instrument check", doc.get("instrument_check") == "verified")
    check("bounded-3 erased bytes equal", doc.get("erased_bytes_equal") is True)
    v8 = find_engine(doc, "v8") or {}
    check("bounded-3 v8 assessment", v8.get("assessment") == "passed")
    check("bounded-3 v8 charged", v8.get("metered", {}).get("charged") == "6")
    check("bounded-3 v8 class", v8.get("metered", {}).get("class") == "completed")

    # 2. A one-trip back edge is bounded, not unbounded.
    doc = report("bounded-1", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("bounded-1 shape", doc.get("shape") == "branch-graph")
    check("bounded-1 reason", doc.get("shape_reason") == "bounded-loop")
    check("bounded-1 expected", doc.get("expected_charge") == 2)
    check("bounded-1 bound", doc.get("bound") == 2)
    check("bounded-1 charged", v8.get("metered", {}).get("charged") == "2")
    check("bounded-1 status", doc.get("status") == "passed")

    # 3. Nested countdown loops multiply both trip counts.
    doc = report("nested-2x2", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("nested shape", doc.get("shape") == "branch-graph")
    check("nested reason", doc.get("shape_reason") == "bounded-loop")
    check("nested expected", doc.get("expected_charge") == 8)
    check("nested bound", doc.get("bound") == 8)
    check("nested reachable sites", doc.get("reachable_site_count") == 1)
    check("nested charged", v8.get("metered", {}).get("charged") == "8")
    check("nested status", doc.get("status") == "passed")

    # 4. Budget below the loop bound is an expected difference.
    doc = report("bounded-3", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("loop budget status", doc.get("status") == "expected-difference")
    check("loop budget assessment", v8.get("assessment") == "expected-difference")
    check("loop budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("loop budget charged", v8.get("metered", {}).get("charged") == "2")
    check("loop budget expected text",
          len(v8.get("expected_differences", [])) == 1)

    # 5. The C6 branch shape is unchanged.
    doc = report("branch-if", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("branch regression shape", doc.get("shape") == "branch-graph")
    check("branch regression reason", doc.get("shape_reason") == "acyclic-branches")
    check("branch regression bound", doc.get("bound") == 2)
    check("branch regression charged", v8.get("metered", {}).get("charged") == "2")
    check("branch regression status", doc.get("status") == "passed")

    # 6. An unrecognized back edge remains unbounded.
    doc = report("loop-edge", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("loop-edge shape", doc.get("shape") == "control-flow")
    check("loop-edge reason", doc.get("shape_reason") == "loop-cycle")
    check("loop-edge bound_kind", doc.get("bound_kind") == "none")
    check("loop-edge bound", doc.get("bound") == 0)
    check("loop-edge reachable bodies", doc.get("reachable_body_count") == 0)
    check("loop-edge charged", v8.get("metered", {}).get("charged") == "2")
    check("loop-edge status", doc.get("status") == "passed")
    check("loop-edge static bound incomparable",
          any(i.get("engine") == "static" and i.get("field") == "bound"
          for i in doc.get("incomparable", [])))
    doc = report("loop-edge", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("loop-edge budget status", doc.get("status") == "expected-difference")
    check("loop-edge budget text",
          any("not attributable" in text
          for text in v8.get("expected_differences", [])))

    # 7. Both runtimes: wasm5 remains semantics-only.
    doc = report("bounded-3", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed")
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null", wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")

    # 8. Determinism and -o handling on a bounded-loop report.
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["bounded-3"],
                               metered["bounded-3"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["bounded-3"],
                               metered["bounded-3"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") == (doc2 or {}).get("run_sha256"))
    out_file = work / "bounded-3.run.json"
    rc, out, err = run(cli, "gc-run", originals["bounded-3"],
                       metered["bounded-3"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") == "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file reason", written.get("shape_reason") == "bounded-loop")
        check("output file status", written.get("status") == "passed")
        check("output file summary", out.strip().startswith("gc-run:"))
    rc, out, err = run(cli, "gc-run", originals["bounded-3"],
                       metered["bounded-3"], "--export", "run",
                       "--engine", "v8", "-o", "-")
    check("output stdout exit", rc == 0, f"exit={rc}")

    # 9. Negative cases stay fail-closed.
    rc, _, err = run(cli, "gc-run", originals["bounded-3"],
                     originals["bounded-3"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["bounded-3"],
                     metered["bounded-1"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    tampered = bytearray(metered["bounded-3"].read_bytes())
    index = tampered.find(bytes([0x23, 0x00, 0x42, 0x02]))
    if index >= 0:
        tampered[index + 3] = 0x03
    tampered_path = work / "bounded-3.tampered.wasm"
    tampered_path.write_bytes(bytes(tampered))
    rc, _, err = run(cli, "gc-run", originals["bounded-3"], tampered_path,
                     "--export", "run")
    check("tampered amount rejected", index >= 0 and rc == 2,
          f"index={index} exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["bounded-3"],
                     metered["bounded-3"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["bounded-3"],
                     metered["bounded-3"], "--export", "run", "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["bounded-3"],
                     metered["bounded-3"], "--export", "run", "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["bounded-3"],
                     metered["bounded-3"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 10. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c7: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
                    print(f"  FAIL wasm-tools validate {path.name}: {proc.stderr.strip()[:120]}")
        check("external validator agreement", accepted == total, f"{accepted}/{total}")
        print(f"gc-phase-c7: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c7: not executed: wasm-tools unavailable")

    print(f"gc-phase-c7: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c7: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c7: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
