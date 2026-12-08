#!/usr/bin/env python3
"""Phase C C98 parameterised call result contract test.

The C90 follow-up list names "带参数与多结果的调用结果" (i64 return values of
direct calls under a known argument tuple, and multi-result selection) with
the exit condition "未知；需要调用上下文与返回值域证明，改动较大". C98
implements the condition-window slice: a condition window may consume the i64
result of a direct call whose callee is a defined function with all-i32/i64
parameters, exactly one i64 result, and a single-expression body, when the
arguments on the window's typed stack are all known non-negative i32/i64
values of the parameter kinds. The callee body is evaluated per call with the
arguments as parameter seeds, other locals unknown, and the round's condition
arrays as global sources; the outer maximum fixed point of C81 re-checks the
assumed-constant mutable globals, so the result is part of the same fixed
point as `global.get` leaves. Nested parameterised calls, write windows,
loop-bound windows and multi-result selection stay unknown.

Nine fixtures are bounded: an extended argument 5, an argument plus one, an
argument multiplied by two, a mixed (i32, i64) argument tuple, an i64
argument, a wrapped nonzero result, an assumed-constant mutable global read
by the callee, a parameterised callee reading a zero-parameter constant, and
an argument-zero `br_if` that skips the differing write. Eight are controls:
the true-condition zero argument, an argument read from a blocked mutable
global, a multi-result callee, a non-i64 callee, an unwritten callee local,
a callee reading a blocked mutable global, a nested parameterised call, and
an argument-five `br_if` that keeps the write reachable.

With --legacy the same fixtures are asserted to stay loop-cycle, which pins
the pre-C98 CLI behaviour for the differential record.

Usage: python3 script/gc_phase_c98_test.py [--cli PATH] [--wasm-tools PATH]
                                           [--legacy]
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
LEGACY = False

FUEL_MAX = 4611686018427387903
MAGIC = b"\0asm\x01\0\0\0"

SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])
TAIL = b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00"
ROOT_BODY = b"\x00" + SITE + b"\x23\x00\x10\x01\x0b"
GLOBALS3 = b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b"

# 条件窗口的字节：已知实参元组后 `call 2` 调用带参数 i64 被调者。
COND = {
    "arg5_eqz": b"\x41\x05\x10\x02\x50",
    "arg0_eqz": b"\x41\x00\x10\x02\x50",
    "arg3_eqz": b"\x41\x03\x10\x02\x50",
    "mix34_eqz": b"\x41\x03\x42\x04\x10\x02\x50",
    "i64_5_eqz": b"\x42\x05\x10\x02\x50",
    "arg5_wrap_eqz": b"\x41\x05\x10\x02\xa7\x45",
    "g2_arg_eqz": b"\x23\x02\x10\x02\x50",
    "i32ret": b"\x41\x00\x10\x02\x45",
    "multi_arg": b"\x41\x00\x10\x02\x1a\x50",
}
EXT5 = b"\x00\x20\x00\xac\x0b"
ADD1 = b"\x00\x20\x00\xac\x42\x01\x7c\x0b"
MUL2 = b"\x00\x20\x00\xac\x42\x02\x7e\x0b"
MIXED = b"\x00\x20\x00\xad\x20\x01\x7c\x0b"
IDI64 = b"\x00\x20\x00\x0b"
GMUT = b"\x00\x23\x03\x0b"
MULTI = b"\x00\x42\x05\x42\x07\x0b"
I32RET = b"\x00\x20\x00\x0b"
LOCAL1 = b"\x01\x01\x7f\x20\x01\xac\x0b"
READG2 = b"\x00\x20\x00\xad\x23\x02\xad\x7c\x0b"
K5 = b"\x00\x42\x05\x0b"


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


def br_helper(cond, extra=b"\x41\x00\x24\x02"):
    return (
        b"\x01\x03\x7f" + b"\x23\x01\x24\x00" +
        b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE + TAIL + b"\x0b" +
        b"\x02\x40" + cond + b"\x0d\x00" +
        b"\x41\x04\x24\x01\x0b" + extra + b"\x41\x00\x0b"
    )


def globals4(entry3):
    return (b"\x04" + b"\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b"
            + entry3)


def module98(helper_body, callee, callee_type, globals_payload=GLOBALS3):
    types = section(
        1,
        b"\x07\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x01\x7f\x01\x7e"
        b"\x60\x01\x7f\x02\x7e\x7e\x60\x02\x7f\x7e\x01\x7e\x60\x01\x7d\x01\x7e"
        b"\x60\x01\x7e\x01\x7e",
    )
    funcs = section(3, b"\x03\x00\x01" + uleb(callee_type))
    exports = section(7, b"\x01\x03\x72\x75\x6e\x00\x00")
    code = section(10, b"\x03" + uleb(len(ROOT_BODY)) + ROOT_BODY +
                   uleb(len(helper_body)) + helper_body +
                   uleb(len(callee)) + callee)
    return MAGIC + types + funcs + section(6, globals_payload) + exports + code


def module98_chain(helper_body, callee_a, callee_b, callee_b_type):
    types = section(
        1, b"\x04\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x01\x7f\x01\x7e\x60\x00\x01\x7e")
    funcs = section(3, b"\x04\x00\x01\x02" + uleb(callee_b_type))
    exports = section(7, b"\x01\x03\x72\x75\x6e\x00\x00")
    code = section(10, b"\x04" + uleb(len(ROOT_BODY)) + ROOT_BODY +
                   uleb(len(helper_body)) + helper_body +
                   uleb(len(callee_a)) + callee_a +
                   uleb(len(callee_b)) + callee_b)
    return MAGIC + types + funcs + section(6, GLOBALS3) + exports + code


FIXTURES = {
    # 实参 5 经符号扩展为 i64 5，eqz 为假，循环有界 8。
    "param-extend-five": {
        "payload": module98(helper(COND["arg5_eqz"]), EXT5, 2),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 实参 0 加 1 得 1，eqz 为假。
    "param-add-one": {
        "payload": module98(helper(COND["arg0_eqz"]), ADD1, 2),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 实参 3 乘以 2 得 6，eqz 为假。
    "param-mul-two": {
        "payload": module98(helper(COND["arg3_eqz"]), MUL2, 2),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 混合实参 3 与 4 相加得 7，eqz 为假。
    "param-mixed": {
        "payload": module98(helper(COND["mix34_eqz"]), MIXED, 4),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 单 i64 实参 5 原样返回，eqz 为假。
    "param-i64-seed": {
        "payload": module98(helper(COND["i64_5_eqz"]), IDI64, 6),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 结果 5 经 i32.wrap_i64 仍为 5，eqz 为假。
    "param-wrap-five": {
        "payload": module98(helper(COND["arg5_wrap_eqz"]), EXT5, 2),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 被调者读可变 i64 全局 6（从未写入），eqz 为假；外层不动点复核。
    "param-mutable-global": {
        "payload": module98(helper(COND["arg0_eqz"]), GMUT, 2,
                            globals4(b"\x7e\x01\x42\x06\x0b")),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 带参数被调者读零参数常量 5，eqz 为假。
    "param-nested-zero": {
        "payload": module98_chain(helper(COND["arg0_eqz"]), b"\x00\x10\x03\x0b",
                                  K5, 3),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 4,
        "edges": 3, "executions": 1,
    },
    # br_if 条件 `eqz(0)` 为真而跳过写入 4，循环有界 8。
    "param-br-if-zero": {
        "payload": module98(br_helper(COND["arg0_eqz"]), EXT5, 2),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 3,
        "edges": 2, "executions": 1,
    },
    # 实参 0 得 0，eqz 为真，写入 4 可达。
    "param-true-zero": {
        "payload": module98(helper(COND["arg0_eqz"]), EXT5, 2),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 实参来自被阻止的全局 2（尾随写入 7），窗口保持未知。
    "param-unknown-arg": {
        "payload": module98(helper(COND["g2_arg_eqz"], b"\x41\x07\x24\x02"),
                            EXT5, 2),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 多结果被调者不进入单 i64 结果路径。
    "param-multi": {
        "payload": module98(helper(COND["multi_arg"]), MULTI, 3),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 非 i64 结果被调者保持未知。
    "param-non-i64": {
        "payload": module98(helper(COND["i32ret"]), I32RET, 1),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 被调者读自己的未写入局部，非参数局部保持未知初值。
    "param-unwritten-local": {
        "payload": module98(helper(COND["arg0_eqz"]), LOCAL1, 2),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 被调者读的全局 2 在可达位置被写入 7，不动点使其未知。
    "param-blocked-global": {
        "payload": module98(helper(COND["arg3_eqz"], b"\x41\x07\x24\x02"),
                            READG2, 2),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 嵌套的带参数调用不在本轮切片内，保持未知。
    "param-nested-param": {
        "payload": module98_chain(helper(COND["arg0_eqz"]),
                                  b"\x00\x41\x09\x10\x03\x0b", EXT5, 2),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # br_if 条件 `eqz(5)` 为假，写入 4 可达。
    "param-br-if-five": {
        "payload": module98(br_helper(COND["arg5_eqz"]), EXT5, 2),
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
    global LEGACY
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    parser.add_argument("--legacy", action="store_true")
    args = parser.parse_args()
    LEGACY = args.legacy
    cli = Path(args.cli).resolve()
    if not cli.exists():
        print(f"gc-phase-c98: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c98: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c98: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c98_"))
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
        print(f"gc-phase-c98: {len(FAILURES)} failure(s) while preparing fixtures")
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
        check(f"{fixture} expected",
              doc.get("expected_charge") == spec.get("expected", 2),
              str(doc.get("expected_charge")))
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 0)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged",
              v8.get("metered", {}).get("charged") == str(spec.get("charge", 8)),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    # --legacy 把同一夹具按前 C98 行为断言为 loop-cycle，用于差分记录。
    if LEGACY:
        for fixture in FIXTURES:
            control(fixture)
        print(f"gc-phase-c98: legacy mode, {len(FIXTURES)}/{len(FIXTURES)} "
              "fixtures stay loop-cycle")
        if FAILURES:
            print(f"gc-phase-c98: FAIL {len(FAILURES)} case(s)")
            return 1
        print(f"gc-phase-c98: {CASES}/{CASES} cases passed")
        return 0

    # 1. 已知实参元组使条件折叠为假，循环有界。
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "bounded":
            bounded(fixture)

    # 2. 真条件、未知实参、多结果/非 i64 结果、未知局部与嵌套带参数调用
    #    保持 loop-cycle。
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "control":
            control(fixture)

    # 3. 预算不足于上界时按 expected-difference 记录。
    doc = report("param-extend-five", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. 两个引擎与确定性。
    doc = report("param-extend-five", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["param-extend-five"],
                               metered["param-extend-five"],
                               "--export", "run", "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["param-extend-five"],
                               metered["param-extend-five"],
                               "--export", "run", "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o 处理与 fail-closed 负例。
    out_file = work / "param-extend-five.run.json"
    rc, out, err = run(cli, "gc-run", originals["param-extend-five"],
                       metered["param-extend-five"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 8)
    rc, _, err = run(cli, "gc-run", originals["param-extend-five"],
                     originals["param-extend-five"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["param-extend-five"],
                     metered["param-true-zero"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["param-extend-five"],
                     metered["param-extend-five"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["param-extend-five"],
                     metered["param-extend-five"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["param-extend-five"],
                     metered["param-extend-five"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["param-extend-five"],
                     metered["param-extend-five"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. 真实 MoonBit wasm-gc 产物仍在 gc-restricted-1 之外。
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c98: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

    # 7. 外部验证器对全部原模块与插桩模块逐类一致（本夹具集全部为类型合法
    #    模块）。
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
        print(f"gc-phase-c98: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c98: not executed: wasm-tools unavailable")

    print(f"gc-phase-c98: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c98: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c98: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
