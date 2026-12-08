#!/usr/bin/env python3
"""Phase C C92 known constant call result contract test.

The C90 follow-up list names the condition window consuming known results of
zero-argument direct calls, with the exit condition "未知；需要已知全局/写入
不动点的求值顺序证明". C92 implements the constant-source slice: a condition or
`global.set` write window consumes the i64 result of a direct call whose
callee takes no arguments, returns one i64 value, and has a pure expression
body over constants and immutable globals only. That source is immutable
throughout the analysis, so the result array is computed before the write
fixpoint and does not participate in it. Calls that read mutable globals,
take parameters, return several values, or recurse stay unknown; the same
batch corrects the window opcode mapping so `i32.wrap_i64` (0xA7) and
`i64.extend_i32_u` (0xAD) evaluate as themselves, and the write window
accepts 0xA7.

Nine fixtures are bounded: equality against a nonzero call result, inequality
against zero, signed greater-than against zero, a wrapped nonzero result, a
call chain of two hops, an immutable-global result, a write window whose
known result equals the current constant, and the corrected 0xA7/0xAD
operators at a nonzero constant. Eleven are controls: the true-condition
forms of the equality, inequality, wrapped-zero, immutable-zero and
0xA7/0xAC operators, a mutable-global callee, a parameterised callee, a
multi-result callee, a write window whose known result differs from the
constant, and an unimplemented unary opcode that must leave the condition
unknown.

They cover budget exhaustion, both engines, determinism, output files,
schema validation and fail-closed rejections.

Usage: python3 script/gc_phase_c92_test.py [--cli PATH] [--wasm-tools PATH]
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
GLOBALS3 = b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b"

# 条件窗口的字节：call 2 调用零参 i64 被调者，随后是 i64/i32 比较或转换。
COND = {
    "eqz": b"\x10\x02\x50",
    "ne0": b"\x10\x02\x42\x00\x52",
    "gt0": b"\x10\x02\x42\x00\x55",
    "wrap_eqz": b"\x10\x02\xa7\x45",
    "read_g3": b"\x00\x23\x03\x0b",
    "arg": b"\x41\x00\x10\x02\x50",
    "multi": b"\x10\x02\x1a\x50",
    "wrap_const5": b"\x42\x05\xa7\x45",
    "wrap_const0": b"\x42\x00\xa7\x45",
    "extendu_const5": b"\x41\x05\xad\x50",
    "extends_const0": b"\x41\x00\xac\x50",
    "extend8_const5": b"\x41\x05\xc0\x45",
}
K5 = b"\x00\x42\x05\x0b"
K0 = b"\x00\x42\x00\x0b"
CALLEE_ARG = b"\x00\x20\x00\xac\x0b"
CALLEE_MULTI = b"\x00\x42\x05\x42\x07\x0b"
CHAIN_MIDDLE = b"\x00\x10\x03\x0b"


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


def helper(cond, extra=b"\x41\x00\x24\x02"):
    return (
        b"\x01\x03\x7f" + b"\x23\x01\x24\x00" +
        b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE + TAIL + b"\x0b" +
        cond + b"\x04\x40\x41\x04\x24\x01\x0b" + extra + b"\x41\x00\x0b"
    )


def globals4(entry3):
    return (b"\x04" + b"\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b"
            + entry3)


def module92(helper_body, callee, callee_type=2, globals_payload=GLOBALS3):
    types = section(
        1, b"\x04\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x00\x01\x7e\x60\x01\x7f\x01\x7e")
    funcs = section(3, b"\x03\x00\x01" + uleb(callee_type))
    exports = section(7, b"\x01\x03\x72\x75\x6e\x00\x00")
    code = section(10, b"\x03" + uleb(len(ROOT_BODY)) + ROOT_BODY +
                   uleb(len(helper_body)) + helper_body +
                   uleb(len(callee)) + callee)
    return MAGIC + types + funcs + section(6, globals_payload) + exports + code


def module92_chain(helper_body, callee1, callee2):
    types = section(1, b"\x03\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x00\x01\x7e")
    funcs = section(3, b"\x04\x00\x01\x02\x02")
    exports = section(7, b"\x01\x03\x72\x75\x6e\x00\x00")
    code = section(10, b"\x04" + uleb(len(ROOT_BODY)) + ROOT_BODY +
                   uleb(len(helper_body)) + helper_body +
                   uleb(len(callee1)) + callee1 +
                   uleb(len(callee2)) + callee2)
    return MAGIC + types + funcs + section(6, GLOBALS3) + exports + code


def module92_multi(helper_body, callee):
    types = section(
        1, b"\x05\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x00\x01\x7e"
           b"\x60\x01\x7f\x01\x7e\x60\x00\x02\x7e\x7e")
    funcs = section(3, b"\x03\x00\x01\x04")
    exports = section(7, b"\x01\x03\x72\x75\x6e\x00\x00")
    code = section(10, b"\x03" + uleb(len(ROOT_BODY)) + ROOT_BODY +
                   uleb(len(helper_body)) + helper_body +
                   uleb(len(callee)) + callee)
    return MAGIC + types + funcs + section(6, GLOBALS3) + exports + code


FIXTURES = {
    # 非零调用结果使 eqz 为假，写入窗口不在条件内，循环有界 8。
    "call-eqz-five": {
        "payload": module92(helper(COND["eqz"]), K5),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 与零的不等为假。
    "call-ne-zero": {
        "payload": module92(helper(COND["ne0"]), K0),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 有符号大于零为假。
    "call-gt-zero": {
        "payload": module92(helper(COND["gt0"]), K0),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # i32.wrap_i64 后的非零结果为假。
    "call-wrap-five": {
        "payload": module92(helper(COND["wrap_eqz"]), K5),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 两跳调用链把 5 传回条件。
    "call-chain": {
        "payload": module92_chain(helper(COND["eqz"]), CHAIN_MIDDLE, K5),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 4,
        "edges": 3, "executions": 1,
    },
    # 不可变 i64 全局 6 的结果使 eqz 为假。
    "call-imm6": {
        "payload": module92(helper(COND["eqz"]), COND["read_g3"], 2,
                            globals4(b"\x7e\x00\x42\x06\x0b")),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 写入窗口的已知结果等于全局当前常量，全局保持常量，循环有界。
    "write-keep": {
        "payload": module92(helper(b"\x23\x02", b"\x10\x02\xa7\x24\x02"), K0),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 0xA7 修正：i64.const 5 经 wrap 为 i32 5，eqz 为假。
    "wrap-const-five": {
        "payload": module92(helper(COND["wrap_const5"]), K0),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # 0xAD 修正：i32.const 5 经 extend_i32_u 为 i64 5，eqz 为假。
    "extendu-const-five": {
        "payload": module92(helper(COND["extendu_const5"]), K0),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # 被调者返回 0，eqz 为真，写入留在条件内，条件全局未知。
    "call-eqz-zero": {
        "payload": module92(helper(COND["eqz"]), K0),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 与零的不等为真。
    "call-ne-five": {
        "payload": module92(helper(COND["ne0"]), K5),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # wrap 后的零结果为真。
    "call-wrap-zero": {
        "payload": module92(helper(COND["wrap_eqz"]), K0),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 不可变 i64 全局 0 为真。
    "call-imm0": {
        "payload": module92(helper(COND["eqz"]), COND["read_g3"], 2,
                            globals4(b"\x7e\x00\x42\x00\x0b")),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 可变全局上的调用结果不进入常量来源，保持未知。
    "call-mut6": {
        "payload": module92(helper(COND["eqz"]), COND["read_g3"], 2,
                            globals4(b"\x7e\x01\x42\x06\x0b")),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 带参数的调用结果保持未知。
    "call-arg": {
        "payload": module92(helper(COND["arg"]), CALLEE_ARG, 3),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 多结果调用保持未知。
    "call-multi": {
        "payload": module92_multi(helper(COND["multi"]), CALLEE_MULTI),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 写入窗口的已知结果与全局当前常量不同，循环保持未知。
    "write-differs": {
        "payload": module92(helper(b"\x23\x02", b"\x10\x02\xa7\x24\x02"), K5),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 0xA7 的零结果为真。
    "wrap-const-zero": {
        "payload": module92(helper(COND["wrap_const0"]), K0),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 0xAC 的零结果为真。
    "extends-const-zero": {
        "payload": module92(helper(COND["extends_const0"]), K0),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 未实现的一元操作码（i32.extend8_s）不折叠，条件保持未知。
    "extend8-unknown": {
        "payload": module92(helper(COND["extend8_const5"]), K0),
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
        print(f"gc-phase-c92: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c92: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c92: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c92_"))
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
        print(f"gc-phase-c92: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. Known constant call results and the corrected window operators fold
    #    the condition false and keep the loop bounded.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "bounded":
            bounded(fixture)

    # 2. True conditions, mutable or parameterised or multi-result callees,
    #    differing writes and unimplemented opcodes keep the loop unknown.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "control":
            control(fixture)

    # 3. Budget below the declared upper bound is an expected difference.
    doc = report("call-eqz-five", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on a bounded fixture.
    doc = report("call-eqz-five", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["call-eqz-five"],
                               metered["call-eqz-five"],
                               "--export", "run", "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["call-eqz-five"],
                               metered["call-eqz-five"],
                               "--export", "run", "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "call-eqz-five.run.json"
    rc, out, err = run(cli, "gc-run", originals["call-eqz-five"],
                       metered["call-eqz-five"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 8)
    rc, _, err = run(cli, "gc-run", originals["call-eqz-five"],
                     originals["call-eqz-five"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["call-eqz-five"],
                     metered["call-eqz-zero"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["call-eqz-five"],
                     metered["call-eqz-five"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["call-eqz-five"],
                     metered["call-eqz-five"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["call-eqz-five"],
                     metered["call-eqz-five"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["call-eqz-five"],
                     metered["call-eqz-five"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c92: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c92: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c92: not executed: wasm-tools unavailable")

    print(f"gc-phase-c92: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c92: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c92: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
