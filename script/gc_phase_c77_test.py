#!/usr/bin/env python3
"""Phase C C77 entry-local first-condition contract test.

C76 selected the first branch's executed path only from literal condition
windows and known condition globals. C77 lets the first control instruction's
condition also read a local established by the entry straight line: every
entry `local.set`/`local.tee` for that local folds to the same non-negative
constant and kind, using the same window as C74 (literals, pure numeric
operations and known condition globals, no other local reads). The condition
at the first control instruction is evaluated after only entry instructions,
so the entry constant is still the local's value there. Only that instruction
uses the entry values; later conditions keep the C76 rule. Unreachable arms
selected by the known condition drop out of the write scan, exactly as in C76.

The observable is the C64 shape: the conditionally executed write to global 1
either blocks the global (unknown loop argument, `loop-cycle`) or is pruned
(the loop stays bounded at 8). Bounded fixtures cover a single entry write,
two agreeing entry writes, an `i32.eqz` condition selecting the then arm, and
an i64 entry local. Control fixtures cover an executed arm conflicting with
the entry constant, conflicting entry writes, a condition reading the target
before any entry write, and a condition reading an unwritten local with
differing arms. They cover budget exhaustion, both engines, determinism,
output files, schema validation and fail-closed rejections.

Usage: python3 script/gc_phase_c77_test.py [--cli PATH] [--wasm-tools PATH]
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

SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])
TAIL = b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00"
ROOT_BODY = b"\x00" + SITE + b"\x23\x00\x10\x01\x0b"
GLOBALS = b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b"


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


def module77(root, helper, globals_payload=GLOBALS):
    types = section(1, b"\x02\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f")
    funcs = section(3, b"\x02\x00\x01")
    out = MAGIC + types + funcs + section(6, globals_payload)
    out += section(7, b"\x01\x03\x72\x75\x6e\x00\x00")
    code = section(10, b"\x02" + uleb(len(root)) + root + uleb(len(helper)) + helper)
    return out + code


def local_helper(
    stable_init, loop_extra=b"", extra=b"",
    local_decl=b"\x01\x02\x7f", post_cond=b"\x20\x02",
):
    return (
        local_decl + stable_init + b"\x23\x01\x24\x00" +
        b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE + loop_extra + TAIL + b"\x0b" +
        post_cond + b"\x04\x40\x41\x04\x24\x01\x0b" + extra + b"\x41\x00\x0b"
    )


I64_POST = b"\x20\x02\x42\x00\x52"

FIXTURES = {
    # entry 0, then if(local 2) with 1 in the dead then arm and 0 in the
    # executed else arm.
    "condition-reads-entry-local": {
        "payload": module77(ROOT_BODY, local_helper(
            b"\x41\x00\x21\x02" +
            b"\x20\x02\x04\x40\x41\x01\x21\x02\x05\x41\x00\x21\x02\x0b")),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # two entry writes agree on 0 before the if reads the local.
    "condition-reads-entry-local-two-writes": {
        "payload": module77(ROOT_BODY, local_helper(
            b"\x41\x00\x21\x02\x41\x00\x21\x02" +
            b"\x20\x02\x04\x40\x41\x01\x21\x02\x05\x41\x00\x21\x02\x0b")),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # i32.eqz turns the entry 0 into a known-true condition, so the then arm
    # writing 0 executes and the else arm writing 1 is dead.
    "condition-reads-entry-local-eqz": {
        "payload": module77(ROOT_BODY, local_helper(
            b"\x41\x00\x21\x02" +
            b"\x20\x02\x45\x04\x40\x41\x00\x21\x02\x05\x41\x01\x21\x02\x0b")),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # an i64 entry write 0 feeds an i64.ne condition; the else arm writes 0.
    "condition-reads-entry-local-i64": {
        "payload": module77(ROOT_BODY, local_helper(
            b"\x42\x00\x21\x02" +
            b"\x20\x02\x42\x00\x52\x04\x40\x42\x01\x21\x02"
            b"\x05\x42\x00\x21\x02\x0b",
            local_decl=b"\x02\x01\x7f\x01\x7e", post_cond=I64_POST)),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # entry 0, if(local 2) selects the else arm writing 2, which conflicts.
    "condition-reads-entry-local-conflict": {
        "payload": module77(ROOT_BODY, local_helper(
            b"\x41\x00\x21\x02" +
            b"\x20\x02\x04\x40\x41\x01\x21\x02\x05\x41\x02\x21\x02\x0b")),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # the two entry writes disagree, so the first condition stays unknown.
    "conflicting-entry-writes": {
        "payload": module77(ROOT_BODY, local_helper(
            b"\x41\x00\x21\x02\x41\x01\x21\x02" +
            b"\x20\x02\x04\x40\x41\x00\x21\x02\x05\x41\x00\x21\x02\x0b")),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # the first if's condition reads the target local before any entry write;
    # the executed else arm writes 1, so the later condition stays unknown.
    "condition-reads-unwritten-target": {
        "payload": module77(ROOT_BODY, local_helper(
            b"\x20\x02\x04\x40\x41\x00\x21\x02\x05\x41\x01\x21\x02\x0b")),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # the condition reads the parameter local 0, whose value comes from the
    # call; the arms differ, so both remain live and conflict with the entry 0.
    "condition-reads-unwritten-local-different-arms": {
        "payload": module77(ROOT_BODY, local_helper(
            b"\x41\x00\x21\x02" +
            b"\x20\x00\x04\x40\x41\x01\x21\x02\x05\x41\x00\x21\x02\x0b",
            local_decl=b"\x01\x03\x7f")),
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
        print(f"gc-phase-c77: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c77: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c77: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c77_"))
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
        print(f"gc-phase-c77: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. Entry constants select the first branch's executed arm.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "bounded":
            bounded(fixture)

    # 2. Conflicting entry writes, early reads and executed differing arms
    #    keep the conditional write reachable.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "control":
            control(fixture)

    # 3. Budget below the declared upper bound is an expected difference.
    doc = report("condition-reads-entry-local", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on a bounded fixture.
    doc = report("condition-reads-entry-local", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["condition-reads-entry-local"],
                               metered["condition-reads-entry-local"],
                               "--export", "run", "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["condition-reads-entry-local"],
                               metered["condition-reads-entry-local"],
                               "--export", "run", "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "condition-reads-entry-local.run.json"
    rc, out, err = run(cli, "gc-run", originals["condition-reads-entry-local"],
                       metered["condition-reads-entry-local"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 8)
    rc, _, err = run(cli, "gc-run", originals["condition-reads-entry-local"],
                     originals["condition-reads-entry-local"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["condition-reads-entry-local"],
                     metered["conflicting-entry-writes"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["condition-reads-entry-local"],
                     metered["condition-reads-entry-local"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["condition-reads-entry-local"],
                     metered["condition-reads-entry-local"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["condition-reads-entry-local"],
                     metered["condition-reads-entry-local"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["condition-reads-entry-local"],
                     metered["condition-reads-entry-local"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c77: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c77: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c77: not executed: wasm-tools unavailable")

    print(f"gc-phase-c77: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c77: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c77: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
