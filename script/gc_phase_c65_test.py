#!/usr/bin/env python3
"""Phase C C65 unreachable function body contract test.

C65 computes the set of defined function bodies that can actually run: the
roots are every exported function and the `start` function, and the set grows
along direct `call` / `return_call` edges. Only bodies in that closure are
entry points, so a `global.set` in a body that nothing exports, starts or calls
no longer blocks the global constant scan. The shortcut is gated: an imported
or defined table, an element segment, `ref.func`, `call_ref`,
`return_call_ref`, `call_indirect` or `return_call_indirect` makes the module
fall back to scanning every function body, because a funcref could then reach
a body the direct-call graph does not show. Roots include exported functions of
any signature and the start function; exported globals and memories do not
matter.

Fixtures cover an uncalled writer with one write, two writes and branch writes,
plus the controls where the writer is exported, is the start function, is
called from the exported root, or the module carries a table and an active
element segment. They cover budget exhaustion, both engines, determinism,
output files, schema validation and fail-closed rejections.

Usage: python3 script/gc_phase_c65_test.py [--cli PATH] [--wasm-tools PATH]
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

ASCEND_ARG_CALL = b"\x00" + SITE + b"\x23\x00\x10\x01\x0b"
CALLED_WRITER_ROOT = b"\x00" + SITE + b"\x10\x02\x23\x00\x10\x01\x0b"
HELPER_BODY = (
    b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + SITE +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
WRITER_ONE_WRITE = b"\x00\x41\x04\x24\x00\x0b"
WRITER_TWO_WRITES = b"\x00\x41\x04\x24\x00\x41\x05\x24\x00\x0b"
WRITER_BRANCH_WRITES = (
    b"\x00\x41\x00\x04\x40\x41\x04\x24\x00\x0b"
    b"\x41\x01\x04\x40\x41\x05\x24\x00\x0b\x0b"
)

GLOBALS_MUT6_MUT6 = b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b"


def module65(
    root_body,
    helper_body,
    writer_body,
    export_writer=False,
    start_writer=False,
    table_element=False,
    export_table=False,
):
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x01, 0x7F, 0x01, 0x7F]),
            bytes([0x60, 0x00, 0x00]),
        ]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01]), bytes([0x02])]))
    table = section(4, b"\x01\x70\x00\x01") if table_element else b""
    globals_ = section(6, GLOBALS_MUT6_MUT6)
    items = [name("run") + bytes([0x00]) + uleb(0)]
    if export_writer:
        items.append(name("write") + bytes([0x00]) + uleb(2))
    if export_table:
        items.append(name("tab") + bytes([0x01]) + uleb(0))
    exports = section(7, vec(items))
    start = section(8, b"\x02") if start_writer else b""
    elem = section(9, b"\x01\x00\x41\x00\x0b\x01\x02") if table_element else b""
    code = section(
        10,
        vec([
            uleb(len(root_body)) + root_body,
            uleb(len(helper_body)) + helper_body,
            uleb(len(writer_body)) + writer_body,
        ]),
    )
    return MAGIC + types + funcs + table + globals_ + exports + start + elem + code


FIXTURES = {
    "uncalled-writer-one-write": {
        "payload": module65(ASCEND_ARG_CALL, HELPER_BODY, WRITER_ONE_WRITE),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    "uncalled-writer-two-writes": {
        "payload": module65(ASCEND_ARG_CALL, HELPER_BODY, WRITER_TWO_WRITES),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    "uncalled-writer-branch-writes": {
        "payload": module65(ASCEND_ARG_CALL, HELPER_BODY, WRITER_BRANCH_WRITES),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    "exported-writer": {
        "payload": module65(
            ASCEND_ARG_CALL, HELPER_BODY, WRITER_ONE_WRITE, export_writer=True
        ),
        "kind": "control", "expected": 2, "charge": 8,
    },
    "start-writer": {
        "payload": module65(
            ASCEND_ARG_CALL, HELPER_BODY, WRITER_ONE_WRITE, start_writer=True
        ),
        "kind": "control", "expected": 2, "charge": 6,
    },
    "called-writer": {
        "payload": module65(CALLED_WRITER_ROOT, HELPER_BODY, WRITER_ONE_WRITE),
        "kind": "control", "expected": 2, "charge": 6,
    },
    "table-element-gate": {
        # C66 起未导出、未导入的表不再触发闸门；导出表保持宿主可访问，
        # 继续触发全函数体扫描。
        "payload": module65(
            ASCEND_ARG_CALL, HELPER_BODY, WRITER_ONE_WRITE,
            table_element=True, export_table=True,
        ),
        "kind": "control", "expected": 2, "charge": 8,
    },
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
        print(f"gc-phase-c65: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c65: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c65: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c65_"))
    originals = {}
    metered = {}
    for fixture, spec in FIXTURES.items():
        original = work / f"{fixture}.wasm"
        original.write_bytes(spec["payload"])
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        if not check(f"instrument {fixture}", rc == 0, f"exit={rc} {err.strip()[:160]}"):
            continue
        originals[fixture] = original
        metered[fixture] = target
    if len(metered) != len(FIXTURES):
        print(f"gc-phase-c65: {len(FAILURES)} failure(s) while preparing fixtures")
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

    def bounded(fixture):
        spec = FIXTURES[fixture]
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} shape", doc.get("shape") == "branch-graph",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "bounded-loop",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind",
              doc.get("bound_kind") == "branch-upper-bound",
              doc.get("bound_kind"))
        check(f"{fixture} static", doc.get("static_cost_total") == spec["static"],
              str(doc.get("static_cost_total")))
        check(f"{fixture} expected", doc.get("expected_charge") == spec["bound"],
              str(doc.get("expected_charge")))
        check(f"{fixture} bound", doc.get("bound") == spec["bound"],
              str(doc.get("bound")))
        check(f"{fixture} site count", doc.get("site_count") == spec["sites"],
              str(doc.get("site_count")))
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == spec["bodies"],
              str(doc.get("reachable_body_count")))
        check(f"{fixture} reachable sites",
              doc.get("reachable_site_count") == spec["sites"],
              str(doc.get("reachable_site_count")))
        check(f"{fixture} call edges",
              doc.get("call_edge_count") == spec["edges"],
              str(doc.get("call_edge_count")))
        check(f"{fixture} max executions",
              doc.get("max_body_executions") == spec["executions"],
              str(doc.get("max_body_executions")))
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged",
              v8.get("metered", {}).get("charged") == str(spec["charge"]),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    def control(fixture):
        spec = FIXTURES[fixture]
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} shape", doc.get("shape") == "control-flow",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "loop-cycle",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind", doc.get("bound_kind") == "none")
        check(f"{fixture} bound", doc.get("bound") == 0)
        check(f"{fixture} expected", doc.get("expected_charge") == spec["expected"],
              str(doc.get("expected_charge")))
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 0)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged",
              v8.get("metered", {}).get("charged") == str(spec["charge"]),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. Writes in uncalled bodies stay out of the global scan.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "bounded":
            bounded(fixture)

    # 2. Reachable writers and the table/element gate keep the full scan.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "control":
            control(fixture)

    # 3. Budget below the declared upper bound is an expected difference.
    doc = report("uncalled-writer-one-write", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on an uncalled-writer fixture.
    doc = report("uncalled-writer-two-writes", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["uncalled-writer-two-writes"],
                               metered["uncalled-writer-two-writes"],
                               "--export", "run", "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["uncalled-writer-two-writes"],
                               metered["uncalled-writer-two-writes"],
                               "--export", "run", "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "uncalled-writer-two-writes.run.json"
    rc, out, err = run(cli, "gc-run", originals["uncalled-writer-two-writes"],
                       metered["uncalled-writer-two-writes"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 8)
    rc, _, err = run(cli, "gc-run", originals["uncalled-writer-two-writes"],
                     originals["uncalled-writer-two-writes"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["uncalled-writer-two-writes"],
                     metered["uncalled-writer-branch-writes"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["uncalled-writer-two-writes"],
                     metered["uncalled-writer-two-writes"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["uncalled-writer-two-writes"],
                     metered["uncalled-writer-two-writes"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["uncalled-writer-two-writes"],
                     metered["uncalled-writer-two-writes"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["uncalled-writer-two-writes"],
                     metered["uncalled-writer-two-writes"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c65: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c65: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c65: not executed: wasm-tools unavailable")

    print(f"gc-phase-c65: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c65: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c65: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
