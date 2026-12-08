#!/usr/bin/env python3
"""Phase C C91 table initializer entry closure contract test.

A table with an initializer expression places function references into a
defined table without an element segment. Before C91 the entry closure
enumerated `ref.func` targets of element segments (C68/C69) and of defined
global initializers (C70) but never read the table section, so a writer
placed by a table initializer stayed outside the entry closure even when the
host held the table. C91 enumerates table initializer targets under the same
accessibility condition as element segment targets: a table exported or
imported, or a `table.get` in any function body, makes the target an entry
and its global writes keep the condition global unknown.

The fixtures are the C83 module shape with only the table section changed.
Bounded fixtures cover a private table whose initializer names the writer
and an exported table whose initializer names a harmless function. Control
fixtures cover an exported table and a `table.get` on a private table, both
naming the writer, beside the element segment control that already had this
behaviour. They cover budget exhaustion, both engines, determinism, output
files, schema validation and fail-closed rejections.

The C90 follow-up list names "i32 add/sub/mul (0x6A..0x6C) in table
initializers and element expression vectors" as a parser slice. Those
positions require a reference type and the extended-constant operators
produce numbers, so no well-typed module has that shape. The contract pins
both halves: gc-instrument rejects the modules with LF-E002 and the external
validator rejects the same bytes as a type mismatch, which is why the
position stays closed instead of being implemented.

Usage: python3 script/gc_phase_c91_test.py [--cli PATH] [--wasm-tools PATH]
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
WRITER = b"\x00\x41\x01\x24\x02\x41\x00\x0b"
WRITER_GET = b"\x00\x41\x00\x25\x00\x1a\x41\x01\x24\x02\x41\x00\x0b"
HARMLESS = b"\x00\x41\x00\x0b"

# C91 夹具的表节载荷。带初始化表达式的表编码为 0x40、保留字节 0x00、
# 元素类型、limits、初始化表达式。
TABLE_INIT_WRITER = b"\x01\x40\x00\x70\x00\x07\xd2\x02\x0b"
TABLE_INIT_HARMLESS = b"\x01\x40\x00\x70\x00\x07\xd2\x01\x0b"
TABLE_INIT_NULL = b"\x01\x40\x00\x70\x00\x07\xd0\x70\x0b"
TABLE_PLAIN = b"\x01\x70\x00\x07"
ELEM_WRITER = b"\x01\x00\x41\x00\x0b\x01\x02"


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


def module91(
    helper,
    table_payload,
    export_table=False,
    elem_payload=b"",
    writer_body=WRITER,
):
    types = section(
        1, b"\x03\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x00\x01\x7f")
    funcs = section(3, b"\x03\x00\x01\x02")
    out = MAGIC + types + funcs
    if table_payload:
        out += section(4, table_payload)
    out += section(6, GLOBALS)
    exports = b"\x01\x03\x72\x75\x6e\x00\x00"
    if export_table:
        exports = b"\x02\x03\x72\x75\x6e\x00\x00\x01\x74\x01\x00"
    out += section(7, exports)
    if elem_payload:
        out += section(9, elem_payload)
    code = section(
        10, b"\x03" + uleb(len(ROOT_BODY)) + ROOT_BODY +
        uleb(len(helper)) + helper + uleb(len(writer_body)) + writer_body)
    out += code
    return out


def global_condition_helper(post_cond, extra):
    return (
        b"\x01\x03\x7f" + b"\x23\x01\x24\x00" +
        b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE + TAIL + b"\x0b" +
        post_cond + b"\x04\x40\x41\x04\x24\x01\x0b" + extra + b"\x41\x00\x0b"
    )


HELPER = global_condition_helper(b"\x23\x02", b"\x41\x00\x24\x02")

FIXTURES = {
    # 私有表 + 初始化表达式 ref.func 2：写入者不进入口闭包，循环有界 8。
    "table-init-private": {
        "payload": module91(HELPER, TABLE_INIT_WRITER),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # 导出表 + 初始化表达式 ref.func 2 且函数 2 不写全局：目标成为入口，
    # 但入口写入集合里没有条件全局，循环仍有界。
    "table-init-exported-harmless": {
        "payload": module91(
            HELPER, TABLE_INIT_WRITER, export_table=True, writer_body=HARMLESS),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # 导出表 + 初始化表达式 ref.null：没有函数目标，写入者仍不可达。
    "table-init-exported-null": {
        "payload": module91(
            HELPER, TABLE_INIT_NULL, export_table=True, writer_body=WRITER),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # 导出表 + 初始化表达式指向循环所在的函数 1：宿主可以用任意实参调用
    # 它，循环次数不再由模块内的已知值决定。
    "table-init-exported-helper": {
        "payload": module91(HELPER, TABLE_INIT_HARMLESS, export_table=True),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 导出表 + 初始化表达式 ref.func 2：宿主持有写入者引用，条件全局未知。
    "table-init-exported": {
        "payload": module91(HELPER, TABLE_INIT_WRITER, export_table=True),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 私有表 + table.get：初始化目标成为入口。
    "table-init-table-get": {
        "payload": module91(HELPER, TABLE_INIT_WRITER, writer_body=WRITER_GET),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 元素段对照：C68 既有行为，C91 不改变。
    "element-exported": {
        "payload": module91(
            HELPER, TABLE_PLAIN, export_table=True, elem_payload=ELEM_WRITER),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 元素段正例对照：私有表下写入者不是入口，C91 不改变。
    "element-private": {
        "payload": module91(HELPER, TABLE_PLAIN, elem_payload=ELEM_WRITER),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
}

# 表初始化与元素表达式中的 i32 add/sub/mul：位置要求引用类型，
# 扩展常量运算只产生数值，不存在类型合法的模块。两份证据同时固定。
MALFORMED_POSITIONS = (
    ("table initializer i32.add",
     section(4, b"\x01\x40\x00\x70\x00\x01\x41\x04\x41\x02\x6a\x0b")),
    ("table initializer i32.sub",
     section(4, b"\x01\x40\x00\x70\x00\x01\x41\x04\x41\x02\x6b\x0b")),
    ("table initializer i32.mul",
     section(4, b"\x01\x40\x00\x70\x00\x01\x41\x04\x41\x02\x6c\x0b")),
    ("element expression i32.add",
     section(4, TABLE_PLAIN) +
     section(9, b"\x01\x04\x41\x00\x0b\x01\x41\x04\x41\x02\x6a\x0b")),
    ("element expression i32.mul",
     section(4, TABLE_PLAIN) +
     section(9, b"\x01\x04\x41\x00\x0b\x01\x41\x04\x41\x02\x6c\x0b")),
)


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
        print(f"gc-phase-c91: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c91: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c91: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c91_"))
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
        print(f"gc-phase-c91: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. A private table initializer and a harmless or null initializer keep
    #    the condition known.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "bounded":
            bounded(fixture)

    # 2. An exported table or table.get makes the initializer target an entry.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "control":
            control(fixture)

    # 3. Budget below the declared upper bound is an expected difference.
    doc = report("table-init-private", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on a bounded fixture.
    doc = report("table-init-private", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["table-init-private"],
                               metered["table-init-private"],
                               "--export", "run", "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["table-init-private"],
                               metered["table-init-private"],
                               "--export", "run", "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "table-init-private.run.json"
    rc, out, err = run(cli, "gc-run", originals["table-init-private"],
                       metered["table-init-private"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 8)
    rc, _, err = run(cli, "gc-run", originals["table-init-private"],
                     originals["table-init-private"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["table-init-private"],
                     metered["table-init-exported"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["table-init-private"],
                     metered["table-init-private"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["table-init-private"],
                     metered["table-init-private"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["table-init-private"],
                     metered["table-init-private"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["table-init-private"],
                     metered["table-init-private"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 6. Extended constant operators stay LF-E002 in table initializers and
    #    element expressions. These positions require a reference type, so the
    #    external validator rejects the same bytes: the shape is not a valid
    #    module and the position stays closed rather than being implemented.
    for label, tail in MALFORMED_POSITIONS:
        path = work / ("reject-" + label.replace(" ", "-") + ".wasm")
        path.write_bytes(MAGIC + tail)
        rc, _, err = run(cli, "gc-instrument", path, "-o", work / "reject.metered.wasm")
        check("reject " + label, rc == 2 and "LF-E002" in err, f"exit={rc}")
        if external is not None:
            proc = subprocess.run([external, "validate", str(path)],
                                  capture_output=True, text=True, check=False)
            check("external rejects " + label, proc.returncode != 0,
                  proc.stderr.strip()[:120])

    # 7. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c91: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002 GC (array type)); still a blocker")

    # 8. External validator agreement on every original and metered module.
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
        print(f"gc-phase-c91: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c91: not executed: wasm-tools unavailable")

    print(f"gc-phase-c91: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c91: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c91: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
