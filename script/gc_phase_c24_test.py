#!/usr/bin/env python3
"""Phase C C24 loop-expression contract test.

C24 extends the canonical i32 loop recognizer: the countdown initial value or
the ascending loop bound may be a pure i32 expression window built from
`i32.const`, known `local.get`, known immutable i32 `global.get` and the full
0x6A..0x78 binary arithmetic whitelist. The window must produce exactly one
value, may not write a local through `local.set`/`local.tee`, and may not read
the loop counter. Results are folded with 32-bit wrap and must land in
1..2^31-1; a zero or negative result keeps the loop `loop-cycle`. Since C38 a
known 0 operand is allowed mid-window and a zero-valued immutable global is
known, so 0 + 1 = 1 is a one-trip bound. The i64 shapes and loop steps still
accept constants only.

Fixtures cover a global-plus-constant countdown init, a global-division
ascending bound, a known-local-plus-constant bound, a mutable global operand,
a zero-valued global operand and a `local.tee` inside the init window. They
also cover budget exhaustion, both engines, determinism, output files, schema
validation and fail-closed rejections.

Usage: python3 script/gc_phase_c24_test.py [--cli PATH] [--wasm-tools PATH]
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


def one_param_module(root_body, helper_body, global_payload, export_helper=False):
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x01, 0x7F, 0x01, 0x7F]),
        ]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    globals_ = section(6, global_payload) if global_payload else b""
    items = [name("run") + bytes([0x00]) + uleb(0)]
    if export_helper:
        items.append(name("write") + bytes([0x00]) + uleb(1))
    exports = section(7, vec(items))
    code = section(
        10,
        vec([uleb(len(root_body)) + root_body, uleb(len(helper_body)) + helper_body]),
    )
    return b"\0asm\x01\0\0\0" + types + funcs + globals_ + exports + code


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])

LEAF = b"\x00\x41\x00\x0b"
LEAF_WRITING = b"\x00\x41\x00\x24\x00\x41\x00\x0b"


def expr_countdown_init():
    # global.get 0 + 2 = 6; local 0 counts 6..2 by 2.
    return (
        b"\x01\x01\x7f" + b"\x23\x00\x41\x02\x6a\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def expr_ascending_bound():
    # local 0 counts 0..global.get 0 / 2 by 2.
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x02\x6a\x22\x00" +
        b"\x23\x00\x41\x02\x6e" +
        b"\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def local_ascending_bound():
    # local 1 = 5; local 0 counts 0..(local 1 + 1) by 2.
    return (
        b"\x01\x02\x7f" + b"\x41\x05\x21\x01" + b"\x41\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x02\x6a\x22\x00" + b"\x20\x01\x41\x01\x6a" +
        b"\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def mutable_ascending_bound():
    # local 0 counts 0..(global.get 0 + 2) by 2.
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x02\x6a\x22\x00" +
        b"\x23\x00\x41\x02\x6a" +
        b"\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def zero_ascending_bound():
    # local 0 counts 0..(global.get 0 + 1) by 2.
    return (
        b"\x01\x01\x7f" + b"\x41\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x02\x6a\x22\x00" +
        b"\x23\x00\x41\x01\x6a" +
        b"\x49\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def tee_countdown_init():
    # i32.const 6; local.tee 0; local.set 0; counts 6..2 by 2.
    return (
        b"\x01\x01\x7f" + b"\x41\x06\x22\x00\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x20\x00\x41\x02\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


FIXTURES = {
    # global.get 0 (4) + 2 = 6 as the countdown init; step 2.
    "expr-init": one_param_module(
        expr_countdown_init(), LEAF, b"\x01\x7f\x00\x41\x04\x0b",
    ),
    # global.get 0 (10) / 2 = 5 as the ascending bound; step 2.
    "expr-bound": one_param_module(
        expr_ascending_bound(), LEAF, b"\x01\x7f\x00\x41\x0a\x0b",
    ),
    # A known prologue local (5) + 1 = 6 as the ascending bound.
    "expr-local-bound": one_param_module(
        local_ascending_bound(), LEAF, b"",
    ),
    # A mutable global operand that a body writes stays unknown. C65 起未导出的
    # 写入函数体不再计入写入扫描；把写入函数导出为入口，保持原意。
    "expr-mutable-bound": one_param_module(
        mutable_ascending_bound(), LEAF_WRITING, b"\x01\x7f\x01\x41\x06\x0b",
        export_helper=True,
    ),
    # C38: a zero-valued global is known; 0 + 1 = 1 is a one-trip bound.
    "expr-zero-bound": one_param_module(
        zero_ascending_bound(), LEAF, b"\x01\x7f\x00\x41\x00\x0b",
    ),
    # A tee inside the init window is not a pure expression.
    "expr-tee-init": one_param_module(
        tee_countdown_init(), LEAF, b"",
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
        print(f"gc-phase-c24: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c24: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c24: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None:
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c24_"))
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
        print(f"gc-phase-c24: {len(FAILURES)} failure(s) while preparing fixtures")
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

    def bounded(
        fixture, bound, charge, edges, executions, static, sites, bodies,
    ):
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
        check(f"{fixture} charged", v8.get("metered", {}).get("charged") == str(charge),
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
        check(f"{fixture} charged", v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # 1. Pure expression windows as canonical loop sources.
    bounded("expr-init", 6, 6, 0, 1, 2, 1, 1)
    bounded("expr-bound", 6, 6, 0, 1, 2, 1, 1)
    bounded("expr-local-bound", 6, 6, 0, 1, 2, 1, 1)

    # 2. Fail-closed forms.
    unbounded("expr-mutable-bound", 8)
    bounded("expr-zero-bound", 2, 2, 0, 1, 2, 1, 1)
    unbounded("expr-tee-init", 6)

    # 3. Budget below the expression upper bound is an expected difference.
    doc = report("expr-init", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on a division expression bound.
    doc = report("expr-bound", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["expr-bound"],
                               metered["expr-bound"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["expr-bound"],
                               metered["expr-bound"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "expr-init.run.json"
    rc, out, err = run(cli, "gc-run", originals["expr-init"],
                       metered["expr-init"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 6)
    rc, _, err = run(cli, "gc-run", originals["expr-init"],
                     originals["expr-init"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["expr-init"],
                     metered["expr-zero-bound"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["expr-init"],
                     metered["expr-init"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["expr-init"],
                     metered["expr-init"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["expr-init"],
                     metered["expr-init"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["expr-init"],
                     metered["expr-init"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c24: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c24: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c24: not executed: wasm-tools unavailable")

    print(f"gc-phase-c24: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c24: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c24: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
