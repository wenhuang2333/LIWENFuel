#!/usr/bin/env python3
"""Phase C C83 extended constant expression in segment offsets contract test.

C83 extends the C82 acceptance of extended constant expressions to element
segment offsets and data segment offsets: the i32 add/sub/mul opcodes
0x6A..0x6C with no immediates, on top of the global initializer position C82
already accepts. Table initializers and element expression vectors keep the
strict parser, and every opcode outside the whitelist still rejects with
LF-E002. Extended offsets do not change the entry closure: a private table
keeps the element writer out of the entries and the loop bounded at 8, while
an exported table or table.get makes the writer an entry and keeps the
condition global unknown.

Bounded fixtures cover element offsets in the flags 0, 4 and 2 forms and data
offsets in the flags 0 and 2 forms. Control fixtures cover an exported table,
table.get and an extended data offset with a differing reachable write. They
cover budget exhaustion, both engines, determinism, output files, schema
validation and fail-closed rejections, including element and data offsets
with non-whitelisted opcodes and extended expressions in table initializers
and element expression vectors.

Usage: python3 script/gc_phase_c83_test.py [--cli PATH] [--wasm-tools PATH]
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
# C83 夹具的表、内存、元素与数据载荷：偏移表达式 `4 + 2` = 6，表最小 7。
TABLE = b"\x01\x70\x00\x07"
ELEM_EXT = b"\x01\x00\x41\x04\x41\x02\x6a\x0b\x01\x02"
ELEM_EXPR_EXT = b"\x01\x04\x41\x04\x41\x02\x6a\x0b\x01\xd2\x02\x0b"
ELEM_FLAGS2_EXT = b"\x01\x02\x00\x41\x04\x41\x02\x6a\x0b\x00\x01\x02"
MEMORY = b"\x01\x00\x01"
DATA_EXT = b"\x01\x00\x41\x04\x41\x02\x6a\x0b\x00"
DATA_FLAGS2_EXT = b"\x01\x02\x00\x41\x04\x41\x02\x6a\x0b\x00"
WRITER = b"\x00\x41\x01\x24\x02\x41\x00\x0b"
WRITER_GET = b"\x00\x41\x00\x25\x00\x1a\x41\x01\x24\x02\x41\x00\x0b"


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


def module83(
    root,
    helper,
    globals_payload=GLOBALS,
    table_payload=b"",
    export_table=False,
    elem_payload=b"",
    memory_payload=b"",
    data_payload=b"",
    writer_body=WRITER,
):
    types = section(
        1, b"\x03\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x00\x01\x7f")
    funcs = section(3, b"\x03\x00\x01\x02")
    out = MAGIC + types + funcs
    if table_payload:
        out += section(4, table_payload)
    if memory_payload:
        out += section(5, memory_payload)
    out += section(6, globals_payload)
    exports = b"\x01\x03\x72\x75\x6e\x00\x00"
    if export_table:
        exports = b"\x02\x03\x72\x75\x6e\x00\x00\x01\x74\x01\x00"
    out += section(7, exports)
    if elem_payload:
        out += section(9, elem_payload)
    code = section(
        10, b"\x03" + uleb(len(root)) + root +
        uleb(len(helper)) + helper + uleb(len(writer_body)) + writer_body)
    out += code
    if data_payload:
        out += section(11, data_payload)
    return out


def global_condition_helper(post_cond, extra):
    return (
        b"\x01\x03\x7f" + b"\x23\x01\x24\x00" +
        b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE + TAIL + b"\x0b" +
        post_cond + b"\x04\x40\x41\x04\x24\x01\x0b" + extra + b"\x41\x00\x0b"
    )


FIXTURES = {
    # 私有表 + 元素段 flags 0：偏移 `4 + 2` 折叠为 6，非入口写入者不阻止条件。
    "element-ext-offset": {
        "payload": module83(ROOT_BODY, global_condition_helper(
            b"\x23\x02", b"\x41\x00\x24\x02"), GLOBALS,
            table_payload=TABLE, elem_payload=ELEM_EXT),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # 元素段 flags 4：扩展偏移后跟 `ref.func` 表达式项。
    "element-expr-ext-offset": {
        "payload": module83(ROOT_BODY, global_condition_helper(
            b"\x23\x02", b"\x41\x00\x24\x02"), GLOBALS,
            table_payload=TABLE, elem_payload=ELEM_EXPR_EXT),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # 元素段 flags 2：显式表索引 0 与扩展偏移。
    "element-flags2-ext-offset": {
        "payload": module83(ROOT_BODY, global_condition_helper(
            b"\x23\x02", b"\x41\x00\x24\x02"), GLOBALS,
            table_payload=TABLE, elem_payload=ELEM_FLAGS2_EXT),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # 数据段 flags 0：扩展偏移 `4 + 2` 折叠为 6。
    "data-ext-offset": {
        "payload": module83(ROOT_BODY, global_condition_helper(
            b"\x23\x02", b"\x41\x00\x24\x02"), GLOBALS,
            memory_payload=MEMORY, data_payload=DATA_EXT),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # 数据段 flags 2：显式内存索引 0 与扩展偏移。
    "data-flags2-ext-offset": {
        "payload": module83(ROOT_BODY, global_condition_helper(
            b"\x23\x02", b"\x41\x00\x24\x02"), GLOBALS,
            memory_payload=MEMORY, data_payload=DATA_FLAGS2_EXT),
        "kind": "bounded",
        "bound": 8, "charge": 8, "static": 4, "sites": 2, "bodies": 2,
        "edges": 1, "executions": 1,
    },
    # 导出表使扩展偏移元素段的目标成为入口，写入者阻止条件全局。
    "element-exported-table": {
        "payload": module83(ROOT_BODY, global_condition_helper(
            b"\x23\x02", b"\x41\x00\x24\x02"), GLOBALS,
            table_payload=TABLE, export_table=True, elem_payload=ELEM_EXT),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # table.get 使私有表的元素目标成为入口，写入者阻止条件全局。
    "element-table-get": {
        "payload": module83(ROOT_BODY, global_condition_helper(
            b"\x23\x02", b"\x41\x00\x24\x02"), GLOBALS,
            table_payload=TABLE, elem_payload=ELEM_EXT,
            writer_body=WRITER_GET),
        "kind": "control", "expected": 2, "charge": 8,
    },
    # 扩展数据偏移不改变条件；可达异值写入保持全局未知。
    "data-ext-differing-write": {
        "payload": module83(ROOT_BODY, global_condition_helper(
            b"\x23\x02", b"\x41\x01\x24\x02"), GLOBALS,
            memory_payload=MEMORY, data_payload=DATA_EXT),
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
        print(f"gc-phase-c83: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c83: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c83: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c83_"))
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
        print(f"gc-phase-c83: {len(FAILURES)} failure(s) while preparing fixtures")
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

    # 1. Writes folding back to the initial constant keep the condition known.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "bounded":
            bounded(fixture)

    # 2. Differing, conflicting or non-initial reachable writes keep the
    #    conditional write reachable.
    for fixture, spec in FIXTURES.items():
        if spec["kind"] == "control":
            control(fixture)

    # 3. Budget below the declared upper bound is an expected difference.
    doc = report("element-ext-offset", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 4. Both engines and determinism on a bounded fixture.
    doc = report("element-ext-offset", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    check("both status", doc.get("status") == "passed")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["element-ext-offset"],
                               metered["element-ext-offset"],
                               "--export", "run", "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["element-ext-offset"],
                               metered["element-ext-offset"],
                               "--export", "run", "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 5. -o handling and fail-closed negatives.
    out_file = work / "element-ext-offset.run.json"
    rc, out, err = run(cli, "gc-run", originals["element-ext-offset"],
                       metered["element-ext-offset"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 8)
    rc, _, err = run(cli, "gc-run", originals["element-ext-offset"],
                     originals["element-ext-offset"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["element-ext-offset"],
                     metered["data-ext-offset"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["element-ext-offset"],
                     metered["element-ext-offset"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["element-ext-offset"],
                     metered["element-ext-offset"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["element-ext-offset"],
                     metered["element-ext-offset"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["element-ext-offset"],
                     metered["element-ext-offset"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 5b. Table initializers and element expression vectors stay strict, and
    #     non-whitelisted opcodes keep LF-E002 in every extended position.
    def module_with_global_init(init):
        payload = b"\x01\x7f\x01" + init + b"\x0b"
        return MAGIC + section(6, payload)

    for label, opcode in (
        ("i32.div_u 0x6d", b"\x6d"),
        ("i32.rem_u 0x70", b"\x70"),
        ("i32.shl 0x74", b"\x74"),
        ("i64.div_s 0x7f", b"\x7f"),
    ):
        path = work / ("reject-" + opcode.hex() + ".wasm")
        path.write_bytes(module_with_global_init(b"\x41\x06\x41\x00" + opcode))
        rc, _, err = run(cli, "gc-instrument", path, "-o", work / "reject.metered.wasm")
        check("reject " + label, rc == 2 and "LF-E002" in err, f"exit={rc}")
    elem_offset_ext = MAGIC + section(4, TABLE) + section(
        9, b"\x01\x00\x41\x06\x41\x00\x6d\x0b\x00")
    path = work / "reject-element-offset-extended.wasm"
    path.write_bytes(elem_offset_ext)
    rc, _, err = run(cli, "gc-instrument", path, "-o", work / "reject.metered.wasm")
    check("reject element offset i32.rem_u 0x6d",
          rc == 2 and "LF-E002" in err, f"exit={rc}")
    data_offset_ext = MAGIC + section(5, MEMORY) + section(
        11, b"\x01\x00\x41\x06\x41\x00\x6d\x0b\x00")
    path = work / "reject-data-offset-extended.wasm"
    path.write_bytes(data_offset_ext)
    rc, _, err = run(cli, "gc-instrument", path, "-o", work / "reject.metered.wasm")
    check("reject data offset i32.rem_u 0x6d",
          rc == 2 and "LF-E002" in err, f"exit={rc}")
    table_ext = MAGIC + section(
        4, b"\x01\x40\x00\x70\x00\x01\x41\x04\x41\x02\x6a\x0b")
    path = work / "reject-table-initializer-extended.wasm"
    path.write_bytes(table_ext)
    rc, _, err = run(cli, "gc-instrument", path, "-o", work / "reject.metered.wasm")
    check("extended table initializer rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc}")
    elem_expr_ext = MAGIC + section(4, TABLE) + section(
        9, b"\x01\x04\x41\x00\x0b\x01\x41\x04\x41\x02\x6a\x0b")
    path = work / "reject-element-expression-extended.wasm"
    path.write_bytes(elem_expr_ext)
    rc, _, err = run(cli, "gc-instrument", path, "-o", work / "reject.metered.wasm")
    check("extended element expression rejected",
          rc == 2 and "LF-E002" in err, f"exit={rc}")

    # 6. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c83: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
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
        print(f"gc-phase-c83: external wasm-tools validate {accepted}/{total} modules agreed")
    else:
        print("gc-phase-c83: not executed: wasm-tools unavailable")

    print(f"gc-phase-c83: {len(FIXTURES)}/{len(FIXTURES)} fixtures instrumented and driven")
    if FAILURES:
        print(f"gc-phase-c83: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c83: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
