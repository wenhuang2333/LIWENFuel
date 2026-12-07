#!/usr/bin/env python3
"""Phase C C51 unwritten mutable global contract test.

C51 lets the defined-analysis profile treat a defined mutable global as a
known constant when its initializer is a constant expression, no global export
of kind 0x03 exposes it to the host, and no body executes `global.set` on it.
The written-anywhere scan is conservative and includes unreachable bodies;
imported globals stay unknown.

Fixtures cover an unwritten mutable i32 global as a direct-call argument, as a
canonical i32 countdown init, as a canonical i32 ascending bound and as an
expression operand, plus mutable i64 init and bound sources. The controls
cover a mutable global written by a body, exported to the host, and a
zero-valued mutable global at a direct slot. They also cover budget
exhaustion, both engines, determinism, output files, schema validation and
fail-closed rejections.

Usage: python3 script/gc_phase_c51_test.py [--cli PATH] [--wasm-tools PATH]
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

LEAF = b"\x00\x41\x00\x0b"
LEAF_WRITING = b"\x00\x41\x00\x24\x00\x41\x00\x0b"

ASCEND_ARG_CALL = b"\x00" + SITE + b"\x23\x00\x10\x01\x0b"
ASCENDING_ONE_PARAM = (
    b"\x01\x01\x7f" + b"\x41\x00\x21\x01" +
    b"\x03\x40" + SITE +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
COUNTDOWN_GLOBAL_INIT = (
    b"\x01\x01\x7f" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
ASCENDING_GLOBAL_BOUND = (
    b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6a\x22\x00\x23\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
MUTABLE_ASCENDING_BOUND = (
    b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6a\x22\x00" +
    b"\x23\x00\x41\x02\x6a" +
    b"\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_COUNTDOWN_INIT = (
    b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_ASCENDING_BOUND = (
    b"\x01\x01\x7e" + b"\x42\x00\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x02\x7c\x22\x00" +
    b"\x23\x00\x54\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)

MUTABLE_I32_6 = b"\x01\x7f\x01\x41\x06\x0b"
MUTABLE_I32_5 = b"\x01\x7f\x01\x41\x05\x0b"
MUTABLE_I32_0 = b"\x01\x7f\x01\x41\x00\x0b"
MUTABLE_I64_6 = b"\x01\x7e\x01\x42\x06\x0b"
MUTABLE_I64_5 = b"\x01\x7e\x01\x42\x05\x0b"


def one_param_module(root_body, helper_body, global_payload, export_helper=False):
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x01, 0x7F, 0x01, 0x7F]),
        ]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    globals_ = section(6, global_payload)
    items = [name("run") + bytes([0x00]) + uleb(0)]
    if export_helper:
        items.append(name("write") + bytes([0x00]) + uleb(1))
    exports = section(7, vec(items))
    code = section(
        10,
        vec([uleb(len(root_body)) + root_body, uleb(len(helper_body)) + helper_body]),
    )
    return MAGIC + types + funcs + globals_ + exports + code


def single_global_module(root_body, global_payload, export_global=False):
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    globals_ = section(6, global_payload)
    items = [name("run") + bytes([0x00]) + uleb(0)]
    if export_global:
        items.append(name("g") + bytes([0x03]) + uleb(0))
    exports = section(7, vec(items))
    code = section(10, vec([uleb(len(root_body)) + root_body]))
    return MAGIC + types + funcs + globals_ + exports + code


FIXTURES = {
    "mutable-arg": {
        "payload": one_param_module(ASCEND_ARG_CALL, ASCENDING_ONE_PARAM, MUTABLE_I32_6),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    "mutable-countdown-init": {
        "payload": single_global_module(COUNTDOWN_GLOBAL_INIT, MUTABLE_I32_6),
        "kind": "bounded",
        "bound": 6, "charge": 6, "static": 2, "sites": 1, "bodies": 1,
        "edges": 0, "executions": 1,
    },
    "mutable-ascend-bound": {
        "payload": single_global_module(ASCENDING_GLOBAL_BOUND, MUTABLE_I32_5),
        "kind": "bounded",
        "bound": 6, "charge": 6, "static": 2, "sites": 1, "bodies": 1,
        "edges": 0, "executions": 1,
    },
    "mutable-expr-bound": {
        "payload": single_global_module(MUTABLE_ASCENDING_BOUND, MUTABLE_I32_6),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 2, "sites": 1, "bodies": 1,
        "edges": 0, "executions": 1,
    },
    "mutable-i64-init": {
        "payload": single_global_module(I64_COUNTDOWN_INIT, MUTABLE_I64_6),
        "kind": "bounded",
        "bound": 6, "charge": 6, "static": 2, "sites": 1, "bodies": 1,
        "edges": 0, "executions": 1,
    },
    "mutable-i64-bound": {
        "payload": single_global_module(I64_ASCENDING_BOUND, MUTABLE_I64_5),
        "kind": "bounded",
        "bound": 6, "charge": 6, "static": 2, "sites": 1, "bodies": 1,
        "edges": 0, "executions": 1,
    },
    "mutable-written": {
        # C65 起未导出的写入函数体不再计入写入扫描；把写入函数导出为入口，
        # 保持“可达的 global.set 阻止全局常量”的原意。
        "payload": one_param_module(
            COUNTDOWN_GLOBAL_INIT, LEAF_WRITING, MUTABLE_I32_6, export_helper=True
        ),
        "kind": "control", "expected": 2, "charge": 6,
    },
    "mutable-exported": {
        "payload": single_global_module(
            ASCENDING_GLOBAL_BOUND, MUTABLE_I32_5, export_global=True
        ),
        "kind": "control", "expected": 2, "charge": 6,
    },
    "mutable-zero-arg": {
        "payload": one_param_module(ASCEND_ARG_CALL, ASCENDING_ONE_PARAM, MUTABLE_I32_0),
        "kind": "control", "expected": 2, "charge": 4,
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
        print(f"gc-phase-c51: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c51: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c51: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c51_"))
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
        print(f"gc-phase-c51: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. Unwritten mutable globals are known in every source position.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "bounded":
            bounded(fixture)

    # 2. Written, exported and zero-valued mutable globals stay unknown.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "control":
            control(fixture)

    # 3. Budget below the declared upper bound is an expected difference.
    doc = report("mutable-arg", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on a globally-bounded call.
    doc = report("mutable-arg", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["mutable-arg"],
                               metered["mutable-arg"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["mutable-arg"],
                               metered["mutable-arg"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "mutable-arg.run.json"
    rc, out, err = run(cli, "gc-run", originals["mutable-arg"],
                       metered["mutable-arg"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 8)
    rc, _, err = run(cli, "gc-run", originals["mutable-arg"],
                     originals["mutable-arg"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["mutable-arg"],
                     metered["mutable-countdown-init"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["mutable-arg"],
                     metered["mutable-arg"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["mutable-arg"],
                     metered["mutable-arg"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["mutable-arg"],
                     metered["mutable-arg"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["mutable-arg"],
                     metered["mutable-arg"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c51: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c51: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c51: not executed: wasm-tools unavailable")

    print(f"gc-phase-c51: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c51: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c51: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
