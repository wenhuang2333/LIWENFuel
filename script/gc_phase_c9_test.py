#!/usr/bin/env python3
"""Phase C C9 enumerable indirect-call contract test.

`gc-run` keeps `call_indirect` unbounded unless the module exposes a static
target set: exactly one locally defined `(ref null func)` table without an
initializer, only active index-style segments targeting table 0, no start
section, and no table write or element operation in any body. In that case
every element function becomes a call-graph edge of the indirect site, and
the weighted sum is reported as `reachable-call-upper-bound` because only
one target can run per call.

Fixtures cover a two-target table (both runtime indices), a branch inside a
target, two call sites in one body, a passive segment, a table.grow body, a
canonical loop containing an indirect call, an imported table target, and
the fail-closed negatives including element passthrough tampering.

Usage: python3 script/gc_phase_c9_test.py [--cli PATH] [--wasm-tools PATH]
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

SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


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


def module_table(bodies, element_funcs, export_index=0, table_min=2, active=True):
    """All bodies are () -> i32; table 0 is funcref; one element segment."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    tables = section(4, vec([bytes([0x70, 0x00]) + uleb(table_min)]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(export_index)]))
    if active:
        elem = bytes([0x00]) + b"\x41\x00\x0b" + vec([uleb(f) for f in element_funcs])
    else:
        elem = bytes([0x01, 0x00]) + vec([uleb(f) for f in element_funcs])
    elements = section(9, vec([elem]))
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + tables + exports + elements + code


def module_imported_target():
    """One imported () -> i32 in table 0 next to an instrumentable target."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    imports = section(2, vec([name("m") + name("f") + bytes([0x00]) + uleb(0)]))
    funcs = section(3, vec([bytes([0x00]), bytes([0x00])]))
    tables = section(4, vec([bytes([0x70, 0x00, 0x02])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(1)]))
    elem = bytes([0x00]) + b"\x41\x00\x0b" + vec([uleb(0), uleb(2)])
    elements = section(9, vec([elem]))
    bodies = [root_index(0), target_one()]
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + imports + funcs + tables + exports + elements + code


def target_one():
    return bytes([0x00]) + SITE + b"\x41\x01\x0b"


def target_two():
    return bytes([0x00]) + SITE + SITE + b"\x41\x02\x0b"


def root_index(index):
    return bytes([0x00, 0x41, index, 0x11, 0x00, 0x00, 0x0B])


def root_two_sites():
    return bytes([0x00, 0x41, 0x00, 0x11, 0x00, 0x00, 0x1A,
                  0x41, 0x01, 0x11, 0x00, 0x00, 0x0B])


def branch_target():
    return b"\x00\x41\x01\x04\x7f" + SITE + b"\x41\x04\x05\x41\x05\x0b\x0b"


def grow_root():
    return b"\x00\xd0\x70\x41\x01\xfc\x0f\x00\x1a\x41\x00\x11\x00\x00\x0b"


def loop_root():
    return (b"\x01\x01\x7f" + b"\x41\x03\x21\x00" + b"\x03\x40" + SITE +
            b"\x41\x00\x11\x00\x00\x1a" +
            b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" + b"\x0b\x41\x00\x0b")


FIXTURES = {
    "indirect-two-targets": module_table(
        [root_index(0), target_one(), target_two()], [1, 2]),
    "indirect-second-target": module_table(
        [root_index(1), target_one(), target_two()], [1, 2]),
    "indirect-branch-target": module_table(
        [root_index(0), branch_target(), target_two()], [1, 2]),
    "indirect-two-sites": module_table(
        [root_two_sites(), target_one(), target_two()], [1, 2]),
    "indirect-passive": module_table(
        [root_index(0), target_one()], [1], active=False),
    "indirect-grow": module_table([grow_root(), target_one()], [1]),
    "indirect-loop": module_table([loop_root(), target_one()], [1]),
    "indirect-imported": module_imported_target(),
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
        print(f"gc-phase-c9: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c9: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c9: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c9_"))
    originals = {}
    metered = {}
    for fixture, payload in FIXTURES.items():
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        if not check(f"instrument {fixture}", rc == 0,
                     f"exit={rc} {err.strip()[:160]}"):
            continue
        originals[fixture] = original
        metered[fixture] = target
    if len(metered) != len(FIXTURES):
        print(f"gc-phase-c9: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. Two enumerated targets: the bound sums both, the run calls the first.
    doc = report("indirect-two-targets", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("two-targets status", doc.get("status") == "passed")
    check("two-targets shape", doc.get("shape") == "call-graph")
    check("two-targets reason", doc.get("shape_reason") == "acyclic-calls")
    check("two-targets site count", doc.get("site_count") == 3)
    check("two-targets static total", doc.get("static_cost_total") == 6)
    check("two-targets expected", doc.get("expected_charge") == 6)
    check("two-targets bound kind",
          doc.get("bound_kind") == "reachable-call-upper-bound")
    check("two-targets bound", doc.get("bound") == 6)
    check("two-targets reachable bodies", doc.get("reachable_body_count") == 3)
    check("two-targets reachable sites", doc.get("reachable_site_count") == 3)
    check("two-targets call edges", doc.get("call_edge_count") == 2)
    check("two-targets max executions", doc.get("max_body_executions") == 1)
    check("two-targets charged",
          v8.get("metered", {}).get("charged") == "2",
          str(v8.get("metered", {}).get("charged")))

    # 2. The second table entry runs the heavier target.
    doc = report("indirect-second-target", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("second-target shape", doc.get("shape") == "call-graph")
    check("second-target bound kind",
          doc.get("bound_kind") == "reachable-call-upper-bound")
    check("second-target bound", doc.get("bound") == 6)
    check("second-target charged",
          v8.get("metered", {}).get("charged") == "4",
          str(v8.get("metered", {}).get("charged")))

    # 3. A branch inside a target keeps the branch upper bound.
    doc = report("indirect-branch-target", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("branch-target status", doc.get("status") == "passed")
    check("branch-target shape", doc.get("shape") == "branch-graph")
    check("branch-target reason",
          doc.get("shape_reason") == "acyclic-branches")
    check("branch-target bound kind",
          doc.get("bound_kind") == "branch-upper-bound")
    check("branch-target bound", doc.get("bound") == 6)
    check("branch-target call edges", doc.get("call_edge_count") == 2)
    check("branch-target charged",
          v8.get("metered", {}).get("charged") == "2")

    # 4. Two indirect sites in one body add one edge set per site.
    doc = report("indirect-two-sites", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("two-sites shape", doc.get("shape") == "call-graph")
    check("two-sites call edges", doc.get("call_edge_count") == 4)
    check("two-sites bound", doc.get("bound") == 12)
    check("two-sites max executions", doc.get("max_body_executions") == 2)
    check("two-sites charged",
          v8.get("metered", {}).get("charged") == "6")

    # 5. A passive segment is not a static target set; the call traps.
    doc = report("indirect-passive", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("passive shape", doc.get("shape") == "control-flow")
    check("passive reason", doc.get("shape_reason") == "indirect-call")
    check("passive bound kind", doc.get("bound_kind") == "none")
    check("passive bound", doc.get("bound") == 0)
    check("passive reachable bodies", doc.get("reachable_body_count") == 0)
    check("passive status", doc.get("status") == "passed")
    check("passive metered trapped",
          v8.get("metered", {}).get("trapped") is True)
    check("passive charged",
          v8.get("metered", {}).get("charged") == "0")

    # 6. A table write anywhere in the module keeps the call unbounded.
    doc = report("indirect-grow", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("grow shape", doc.get("shape") == "control-flow")
    check("grow reason", doc.get("shape_reason") == "indirect-call")
    check("grow bound kind", doc.get("bound_kind") == "none")
    check("grow status", doc.get("status") == "passed")
    check("grow charged", v8.get("metered", {}).get("charged") == "2")

    # 7. An indirect call inside a canonical loop is weighted by the trip count.
    doc = report("indirect-loop", "--engine", "v8")
    v8 = find_engine(doc, "v8") or {}
    check("loop shape", doc.get("shape") == "branch-graph")
    check("loop reason", doc.get("shape_reason") == "bounded-loop")
    check("loop bound kind", doc.get("bound_kind") == "branch-upper-bound")
    check("loop bound", doc.get("bound") == 12, str(doc.get("bound")))
    check("loop reachable bodies", doc.get("reachable_body_count") == 2)
    check("loop call edges", doc.get("call_edge_count") == 1)
    check("loop max executions", doc.get("max_body_executions") == 3)
    check("loop charged", v8.get("metered", {}).get("charged") == "12")

    # 8. An imported table target is rejected as import-call before execution.
    doc = report("indirect-imported", "--engine", "v8", expected_rc=3)
    check("imported shape", doc.get("shape") == "control-flow")
    check("imported reason", doc.get("shape_reason") == "import-call")
    check("imported bound kind", doc.get("bound_kind") == "none")
    check("imported status", doc.get("status") == "not-executed")

    # 9. Budget below the indirect upper bound is an expected difference.
    doc = report("indirect-two-targets", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 10. Both runtimes and determinism on the two-target table.
    doc = report("indirect-two-targets", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed")
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["indirect-two-targets"],
                               metered["indirect-two-targets"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["indirect-two-targets"],
                               metered["indirect-two-targets"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 11. -o handling.
    out_file = work / "indirect-two-targets.run.json"
    rc, out, err = run(cli, "gc-run", originals["indirect-two-targets"],
                       metered["indirect-two-targets"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file bound kind",
              written.get("bound_kind") == "reachable-call-upper-bound")
        check("output file bound", written.get("bound") == 6)

    # 12. Fail-closed negatives, including element passthrough tampering.
    rc, _, err = run(cli, "gc-run", originals["indirect-two-targets"],
                     originals["indirect-two-targets"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["indirect-two-targets"],
                     metered["indirect-second-target"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    tampered = bytearray(metered["indirect-two-targets"].read_bytes())
    elem = bytes([0x09, 0x08, 0x01, 0x00, 0x41, 0x00, 0x0B, 0x02, 0x01, 0x02])
    index = tampered.find(elem)
    if index >= 0:
        tampered[index + len(elem) - 1] = 0x01
    tampered_path = work / "indirect-two-targets.tampered.wasm"
    tampered_path.write_bytes(bytes(tampered))
    rc, _, err = run(cli, "gc-run", originals["indirect-two-targets"],
                     tampered_path, "--export", "run")
    check("element passthrough tamper rejected",
          index >= 0 and rc == 2 and "passthrough" in err,
          f"index={index} exit={rc} {err.strip()[:120]}")
    rc, _, err = run(cli, "gc-run", originals["indirect-two-targets"],
                     metered["indirect-two-targets"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["indirect-two-targets"],
                     metered["indirect-two-targets"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["indirect-two-targets"],
                     metered["indirect-two-targets"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["indirect-two-targets"],
                     metered["indirect-two-targets"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 13. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c9: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002); still a blocker")

    # 14. External validator agreement on every original and metered module.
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
        check("external validator agreement", accepted == total, f"{accepted}/{total}")
        print(f"gc-phase-c9: external wasm-tools validate {accepted}/{total} "
              "modules agreed")
    else:
        print("gc-phase-c9: not executed: wasm-tools unavailable")

    print(f"gc-phase-c9: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented "
          "and driven")
    if FAILURES:
        print(f"gc-phase-c9: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c9: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
