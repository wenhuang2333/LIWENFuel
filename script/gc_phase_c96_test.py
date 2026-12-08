#!/usr/bin/env python3
"""Phase C C96 element expression GC constructor boundary contract test.

C90 lists "element GC constructors: GC constructor instructions in expression
segments and reference constructions other than global.get" with the exit
condition "per-class parsing and target enumeration, or an explicit record
that the parse-failure fallback stays". C96 takes the second exit: the class
stays rejected before analysis, and the analysis parser keeps its
parse-failure fallback for any decodable expression outside its accepted set.

Three layers are pinned here.

1. The module decoder rejects every GC constructor opcode in table
   initializers and element expression segments with LF-E002. A constructor
   that needs a struct or array type is stopped earlier, at the GC type
   definition; `ref.null` with a GC heap type is stopped at the heap type
   byte; a GC reference type in a segment is stopped at the segment reftype.
2. The analysis element parser accepts exactly `ref.func` (target collected),
   `ref.null` (func/extern) and `global.get`. Any other structurally
   decodable item returns parse failure, and the entry closure falls back to
   the full function body scan, which can only widen the reachable set.
3. The boundary classes that are type-legal WebAssembly are recorded with
   `wasm-tools validate`: GC-typed passive/active segments with constant
   constructors, and core-typed externref expressions using `ref.i31` and the
   any/extern conversions. All of them stay LF-E002 under gc-restricted-1;
   the conversion class is the smallest future slice if the Profile ever
   admits GC constant expressions.

The contract also covers budget exhaustion, both engines, determinism,
output files, schema validation and fail-closed rejections.

Usage: python3 script/gc_phase_c96_test.py [--cli PATH] [--wasm-tools PATH]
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
TABLE_PLAIN = b"\x01\x70\x00\x07"
TABLE_EXTERN = b"\x01\x6f\x00\x01"
GLOBALS = b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b"
# 第四个全局：不可变 funcref，初值 ref.null func。
GLOBALS_FUNCREF = (
    b"\x04\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b"
    b"\x70\x00\xd0\x70\x0b"
)
ROOT_BODY = b"\x00" + SITE + b"\x23\x00\x10\x01\x0b"
WRITER = b"\x00\x41\x01\x24\x02\x41\x00\x0b"
HARMLESS = b"\x00\x41\x00\x0b"

FUNC_TYPE = b"\x60\x00\x00"
STRUCT_TYPE = b"\x5f\x00"
ARRAY_I32 = b"\x5e\x7f\x00"
ARRAY_FUNCREF = b"\x5e\x70\x00"
ARRAY_I31 = b"\x5e\x63\x6c\x00"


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


def global_condition_helper(post_cond, extra):
    return (
        b"\x01\x03\x7f" + b"\x23\x01\x24\x00" +
        b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE + b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
        b"\x0b" +
        post_cond + b"\x04\x40\x41\x04\x24\x01\x0b" + extra + b"\x41\x00\x0b"
    )


HELPER = global_condition_helper(b"\x23\x02", b"\x41\x00\x24\x02")
ROOT_BODY = b"\x00" + SITE + b"\x23\x00\x10\x01\x0b"


def module96(
    helper,
    table_payload,
    export_table=False,
    elem_payload=b"",
    writer_body=WRITER,
    globals_payload=GLOBALS,
):
    """C83 module shape with only the table/element/global payloads changed."""
    types = section(
        1, b"\x03\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x00\x01\x7f")
    funcs = section(3, b"\x03\x00\x01\x02")
    out = MAGIC + types + funcs
    if table_payload:
        out += section(4, table_payload)
    out += section(6, globals_payload)
    exports = b"\x01\x03\x72\x75\x6e\x00\x00"
    if export_table:
        exports = b"\x02\x03\x72\x75\x6e\x00\x00\x01\x74\x01\x00"
    out += section(7, exports)
    if elem_payload:
        out += section(9, elem_payload)
    code = section(
        10, b"\x03" + uleb(len(ROOT_BODY)) + ROOT_BODY +
        uleb(len(helper)) + helper + uleb(len(writer_body)) + writer_body)
    return out + code


def standalone(types=(), table_payload=b"", elem_payload=b"", body=None):
    """One exported empty function with a cast site; optional extra sections."""
    body = b"\x00" + SITE + b"\x0b" if body is None else body
    out = MAGIC + section(1, vec([FUNC_TYPE, *types])) + section(3, vec([b"\x00"]))
    if table_payload:
        out += section(4, table_payload)
    out += section(7, vec([name("run") + b"\x00\x00"]))
    if elem_payload:
        out += section(9, elem_payload)
    out += section(10, vec([uleb(len(body)) + body]))
    return out


def elem4(expressions):
    """Active element segment on table 0, implicit funcref, offset 0."""
    return vec([b"\x04\x41\x00\x0b" + vec(expressions)])


def elem5(reftype, expressions):
    """Passive element segment with an explicit reftype."""
    return vec([b"\x05" + reftype + vec(expressions)])


def elem6(reftype, expressions):
    """Active element segment on table 0 with explicit table index."""
    return vec([b"\x06\x00\x41\x00\x0b" + reftype + vec(expressions)])


def expr(raw):
    return raw + b"\x0b"


I31_EXTERN = b"\x41\x01\xfb\x1c\xfb\x1b"
ROUND_TRIP = b"\xd0\x6f\xfb\x1a\xfb\x1b"

# Accepted fixtures: expression segments the decoder and the parser accept.
ACCEPTED = {
    # Exported table + expression ref.func 2 naming the writer.
    "accept-ref-func-writer": (
        module96(
            HELPER, TABLE_PLAIN, export_table=True,
            elem_payload=elem4([expr(b"\xd2\x02")]),
        ),
        "control", 2, "8",
    ),
    # Exported table + expression ref.func 2, writer body harmless.
    "accept-ref-func-harmless": (
        module96(
            HELPER, TABLE_PLAIN, export_table=True,
            elem_payload=elem4([expr(b"\xd2\x02")]), writer_body=HARMLESS,
        ),
        "bounded", 8, "8",
    ),
    # Private table + expression ref.func 2: target is not an entry.
    "accept-ref-func-private": (
        module96(HELPER, TABLE_PLAIN, elem_payload=elem4([expr(b"\xd2\x02")])),
        "bounded", 8, "8",
    ),
    # Exported table + expression ref.null func.
    "accept-ref-null": (
        module96(
            HELPER, TABLE_PLAIN, export_table=True,
            elem_payload=elem4([expr(b"\xd0\x70")]),
        ),
        "bounded", 8, "8",
    ),
    # Exported table + expression global.get of a funcref global.
    "accept-global-get": (
        module96(
            HELPER, TABLE_PLAIN, export_table=True,
            elem_payload=elem4([expr(b"\x23\x03")]),
            globals_payload=GLOBALS_FUNCREF,
        ),
        "bounded", 8, "8",
    ),
}

# Decodable expression outside the parser set: full function body scan, the
# module is type-invalid and V8 refuses to compile it.
FALLBACK = {
    "fallback-numeric": module96(
        HELPER, TABLE_PLAIN, export_table=True,
        elem_payload=elem4([expr(b"\x41\x00")]),
    ),
}

# GC constructor classes: all rejected with LF-E002 before analysis.
# (fixture, payload, message substring, wasm-tools accepts the original)
REJECT_GC = {
    # GC type definitions stop the module before the element expression.
    "reject-struct-new-segment": (
        standalone(
            types=[STRUCT_TYPE],
            elem_payload=elem5(b"\x63\x6e", [expr(b"\xfb\x00\x01")]),
        ),
        "GC (struct type)",
        True,
    ),
    "reject-array-new-segment": (
        standalone(
            types=[ARRAY_I32],
            elem_payload=elem5(
                b"\x63\x6e",
                [expr(b"\x41\x00\x41\x01\xfb\x06\x01")],
            ),
        ),
        "GC (array type)",
        True,
    ),
    # A GC aggregate that embeds a function reference: target enumeration
    # would have to descend into the constructor operands.
    "reject-array-fixed-ref-func": (
        standalone(
            types=[ARRAY_FUNCREF],
            elem_payload=elem5(
                b"\x63\x6e",
                [expr(b"\xd2\x00\xfb\x08\x01\x01")],
            ),
        ),
        "GC (array type)",
        True,
    ),
    # The only body consumer of a GC-typed element segment is array.new_elem,
    # itself a GC constructor instruction.
    "reject-array-new-elem-use": (
        standalone(
            types=[ARRAY_I31],
            elem_payload=elem5(b"\x63\x6c", [expr(b"\x41\x01\xfb\x1c")]),
            body=b"\x00\x41\x00\x41\x01\xfb\x0a\x01\x00\x1a\x0b",
        ),
        "GC (array type)",
        True,
    ),
    # GC reference type at the segment: stopped before the expression.
    "reject-i31-segment": (
        standalone(
            elem_payload=elem5(b"\x63\x6c", [expr(b"\x41\x01\xfb\x1c")]),
        ),
        "GC (ref null type)",
        True,
    ),
    "reject-refnull-any-segment": (
        standalone(
            elem_payload=elem5(b"\x63\x6e", [expr(b"\xd0\x6e")]),
        ),
        "GC (ref null type)",
        True,
    ),
    # Constructor opcodes in a funcref segment: the constant expression scan
    # rejects the opcode, the external validator rejects the type.
    "reject-i31-funcref": (
        standalone(
            table_payload=TABLE_PLAIN,
            elem_payload=elem4([expr(b"\x41\x01\xfb\x1c")]),
        ),
        "constant expression opcode 0xfb",
        False,
    ),
    "reject-convert-funcref": (
        standalone(
            table_payload=TABLE_PLAIN,
            elem_payload=elem4([expr(I31_EXTERN)]),
        ),
        "constant expression opcode 0xfb",
        False,
    ),
    "reject-refnull-any-funcref": (
        standalone(
            table_payload=TABLE_PLAIN,
            elem_payload=elem4([expr(b"\xd0\x6e")]),
        ),
        "GC (any heap type)",
        False,
    ),
}

# Core-typed expressions whose only GC dependence is a constant conversion:
# type-legal WebAssembly, rejected by the constant expression whitelist.
REJECT_CORE = {
    "reject-ext-passive-i31": (
        standalone(elem_payload=elem5(b"\x6f", [expr(I31_EXTERN)])),
        "constant expression opcode 0xfb",
    ),
    "reject-ext-passive-roundtrip": (
        standalone(elem_payload=elem5(b"\x6f", [expr(ROUND_TRIP)])),
        "constant expression opcode 0xfb",
    ),
    "reject-ext-active-i31": (
        standalone(
            table_payload=TABLE_EXTERN,
            elem_payload=elem6(b"\x6f", [expr(I31_EXTERN)]),
        ),
        "constant expression opcode 0xfb",
    ),
    "reject-table-init-i31": (
        standalone(
            table_payload=vec([b"\x40\x00\x6f\x00\x01" + expr(I31_EXTERN)]),
        ),
        "constant expression opcode 0xfb",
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
        print(f"gc-phase-c96: FAIL CLI not found: {cli}")
        return 1
    if shutil.which("node") is None:
        print("gc-phase-c96: not executed: node unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c96: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    schema = None
    if jsonschema is not None and hasattr(jsonschema, "Draft202012Validator"):
        schema = jsonschema.Draft202012Validator(
            json.loads((ROOT / "docs/schema/gc-run-report-v2.schema.json").read_text())
        )

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c96_"))

    # 1. Rejection classes: LF-E002 before any output file is written.
    rejected = 0
    for fixture, (payload, detail, accepted_by_validator) in REJECT_GC.items():
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        check(f"reject {fixture} exit", rc == 2, f"exit={rc} {err.strip()[:160]}")
        check(f"reject {fixture} class", "LF-E002" in err, err.strip()[:160])
        check(f"reject {fixture} detail", detail in err, err.strip()[:160])
        check(f"reject {fixture} no output", not target.exists())
        if rc == 2 and detail in err:
            rejected += 1
    for fixture, (payload, detail) in REJECT_CORE.items():
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        check(f"reject {fixture} exit", rc == 2, f"exit={rc} {err.strip()[:160]}")
        check(f"reject {fixture} class", "LF-E002" in err, err.strip()[:160])
        check(f"reject {fixture} detail", detail in err, err.strip()[:160])
        check(f"reject {fixture} no output", not target.exists())
        if rc == 2 and detail in err:
            rejected += 1
    check(
        "all boundary classes rejected",
        rejected == len(REJECT_GC) + len(REJECT_CORE),
        f"{rejected}/{len(REJECT_GC) + len(REJECT_CORE)}",
    )

    # 2. Accepted expression segments are instrumented and driven.
    originals = {}
    metered = {}
    for fixture, (payload, _, _, _) in ACCEPTED.items():
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        if not check(f"instrument {fixture}", rc == 0,
                     f"exit={rc} {err.strip()[:160]}"):
            continue
        originals[fixture] = original
        metered[fixture] = target
    if len(metered) != len(ACCEPTED):
        print(f"gc-phase-c96: {len(FAILURES)} failure(s) while preparing fixtures")
        return 1

    def report(fixture, *extra, expected_rc=0):
        rc, doc, out, err = run_json(
            cli, "gc-run", originals[fixture], metered[fixture], "--export", "run",
            *extra, "--json"
        )
        check(f"gc-run {fixture} exit", rc == expected_rc,
              f"exit={rc} expected={expected_rc} {err.strip()[:160]}")
        check(f"gc-run {fixture} JSON", doc is not None, out.strip()[:160])
        if doc is not None and schema is not None:
            errors = list(schema.iter_errors(doc))
            check(f"gc-run {fixture} schema", not errors,
                  "; ".join(e.message for e in errors[:3]))
        return doc or {}

    def bounded(fixture, bound, charge):
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} shape", doc.get("shape") == "branch-graph",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "bounded-loop",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind",
              doc.get("bound_kind") == "branch-upper-bound",
              doc.get("bound_kind"))
        check(f"{fixture} static", doc.get("static_cost_total") == 4,
              str(doc.get("static_cost_total")))
        check(f"{fixture} expected", doc.get("expected_charge") == bound,
              str(doc.get("expected_charge")))
        check(f"{fixture} bound", doc.get("bound") == bound,
              str(doc.get("bound")))
        check(f"{fixture} site count", doc.get("site_count") == 2,
              str(doc.get("site_count")))
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 2,
              str(doc.get("reachable_body_count")))
        check(f"{fixture} reachable sites",
              doc.get("reachable_site_count") == 2,
              str(doc.get("reachable_site_count")))
        check(f"{fixture} call edges", doc.get("call_edge_count") == 1,
              str(doc.get("call_edge_count")))
        check(f"{fixture} max executions",
              doc.get("max_body_executions") == 1,
              str(doc.get("max_body_executions")))
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged",
              v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    def control(fixture, expected, charge):
        doc = report(fixture, "--engine", "v8")
        v8 = find_engine(doc, "v8") or {}
        check(f"{fixture} shape", doc.get("shape") == "control-flow",
              doc.get("shape"))
        check(f"{fixture} reason", doc.get("shape_reason") == "loop-cycle",
              doc.get("shape_reason"))
        check(f"{fixture} bound kind", doc.get("bound_kind") == "none")
        check(f"{fixture} bound", doc.get("bound") == 0)
        check(f"{fixture} expected", doc.get("expected_charge") == expected,
              str(doc.get("expected_charge")))
        check(f"{fixture} reachable bodies",
              doc.get("reachable_body_count") == 0)
        check(f"{fixture} call edges", doc.get("call_edge_count") == 0)
        check(f"{fixture} status", doc.get("status") == "passed")
        check(f"{fixture} charged",
              v8.get("metered", {}).get("charged") == str(charge),
              str(v8.get("metered", {}).get("charged")))
        return doc, v8

    for fixture, (_, kind, bound, charge) in ACCEPTED.items():
        if kind == "bounded":
            bounded(fixture, bound, charge)
        else:
            control(fixture, bound, charge)

    # 3. The parse-failure fallback: instrument accepts the bytes, the entry
    # closure falls back to the full scan, and V8 refuses the type-invalid
    # constant expression.
    fallback = work / "fallback-numeric.wasm"
    fallback.write_bytes(FALLBACK["fallback-numeric"])
    fallback_metered = work / "fallback-numeric.metered.wasm"
    rc, _, err = run(cli, "gc-instrument", fallback, "-o", fallback_metered)
    check("fallback instrument", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("fallback metered exists", fallback_metered.exists())
    if fallback_metered.exists():
        rc, doc, out, err = run_json(
            cli, "gc-run", fallback, fallback_metered, "--export", "run",
            "--engine", "v8", "--json",
        )
        doc = doc or {}
        v8 = find_engine(doc, "v8") or {}
        check("fallback run exit", rc == 3, f"exit={rc}")
        check("fallback JSON", doc.get("schema_version") == "gc-run-report-v2")
        check("fallback status", doc.get("status") == "not-executed",
              str(doc.get("status")))
        check("fallback shape", doc.get("shape") == "control-flow",
              str(doc.get("shape")))
        check("fallback reason", doc.get("shape_reason") == "loop-cycle",
              str(doc.get("shape_reason")))
        check("fallback bound", doc.get("bound") == 0)
        check("fallback erased",
              doc.get("erased_sha256") == doc.get("original_sha256"))
        check("fallback instrument check",
              doc.get("instrument_check") == "verified",
              str(doc.get("instrument_check")))
        original_v8 = v8.get("original") or {}
        check("fallback original class",
              original_v8.get("class") == "not-executed",
              str(original_v8.get("class")))
        check("fallback v8 compile error",
              "type error in constant expression" in str(original_v8.get("error")),
              str(original_v8.get("error"))[:120])
        if schema is not None:
            errors = list(schema.iter_errors(doc))
            check("fallback schema", not errors,
                  "; ".join(e.message for e in errors[:3]))

    # 4. Budget below the declared upper bound is an expected difference.
    doc = report("accept-ref-null", "--engine", "v8", "--fuel", "1")
    v8 = find_engine(doc, "v8") or {}
    check("budget status", doc.get("status") == "expected-difference")
    check("budget assessment", v8.get("assessment") == "expected-difference")
    check("budget class", v8.get("metered", {}).get("class") == "fuel_exhausted")
    check("budget charged", v8.get("metered", {}).get("charged") == "2")
    check("budget expected text", len(v8.get("expected_differences", [])) == 1)

    # 5. Both engines and determinism on the bounded expression segment.
    doc = report("accept-ref-null", "--engine", "both")
    check("both engines", len(doc.get("engines", [])) == 2)
    wasm5 = find_engine(doc, "wasm5") or {}
    check("both wasm5 assessment", wasm5.get("assessment") == "passed",
          str(wasm5.get("assessment")))
    check("both wasm5 comparable", wasm5.get("comparable") ==
          {"semantics": True, "ledger": False, "trap_class": False})
    check("both wasm5 fuel null",
          wasm5.get("metered", {}).get("fuel_before") == "null")
    rc1, doc1, _, _ = run_json(cli, "gc-run", originals["accept-ref-null"],
                               metered["accept-ref-null"], "--export", "run",
                               "--engine", "both", "--json")
    rc2, doc2, _, _ = run_json(cli, "gc-run", originals["accept-ref-null"],
                               metered["accept-ref-null"], "--export", "run",
                               "--engine", "both", "--json")
    check("determinism exit", rc1 == 0 and rc2 == 0, f"{rc1}/{rc2}")
    check("determinism digest", (doc1 or {}).get("run_sha256") ==
          (doc2 or {}).get("run_sha256"))

    # 6. -o handling and fail-closed negatives.
    out_file = work / "accept-ref-null.run.json"
    rc, out, err = run(cli, "gc-run", originals["accept-ref-null"],
                       metered["accept-ref-null"], "--export", "run",
                       "--engine", "v8", "-o", out_file)
    check("output file exit", rc == 0, f"exit={rc} {err.strip()[:160]}")
    check("output file exists", out_file.exists())
    if out_file.exists():
        written = json.loads(out_file.read_text())
        check("output file schema", written.get("schema_version") ==
              "gc-run-report-v2")
        check("output file shape", written.get("shape") == "branch-graph")
        check("output file bound", written.get("bound") == 8)
    rc, _, err = run(cli, "gc-run", originals["accept-ref-null"],
                     originals["accept-ref-null"], "--export", "run")
    check("uninstrumented metered rejected",
          rc == 2 and "not the verified instrumented form" in err, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["accept-ref-null"],
                     metered["accept-ref-func-writer"], "--export", "run")
    check("foreign metered rejected", rc == 2, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["accept-ref-null"],
                     metered["accept-ref-null"], "--export", "absent")
    check("unknown export rejected", rc == 2 and "export not found" in err,
          f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["accept-ref-null"],
                     metered["accept-ref-null"], "--export", "run",
                     "--engine", "jsc")
    check("unknown engine rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["accept-ref-null"],
                     metered["accept-ref-null"], "--export", "run",
                     "--fuel", "-1")
    check("negative budget rejected", rc == 1, f"exit={rc}")
    rc, _, err = run(cli, "gc-run", originals["accept-ref-null"],
                     metered["accept-ref-null"], "--export", "run",
                     "--fuel", str(FUEL_MAX + 1))
    check("budget above layout maximum rejected", rc == 1, f"exit={rc}")

    # 7. Real MoonBit wasm-gc artifacts remain outside gc-restricted-1.
    probe = ROOT / "examples/moonbit_gc/probe.wasm"
    rc, _, err = run(cli, "gc-instrument", probe, "-o", work / "probe.metered.wasm")
    check("real artifact rejected", rc == 2 and "LF-E002" in err,
          f"exit={rc} {err.strip()[:120]}")
    print("gc-phase-c96: real MoonBit wasm-gc artifact examples/moonbit_gc/probe.wasm "
          "rejected by gc-restricted-1 (LF-E002); still a blocker")

    # 8. External validator agreement per class.
    expected_valid = {}
    for fixture in ACCEPTED:
        expected_valid[originals[fixture]] = True
        expected_valid[metered[fixture]] = True
    if fallback_metered.exists():
        expected_valid[fallback] = False
        expected_valid[fallback_metered] = False
    for fixture, (_, _, accepted_by_validator) in REJECT_GC.items():
        expected_valid[work / f"{fixture}.wasm"] = accepted_by_validator
    for fixture in REJECT_CORE:
        expected_valid[work / f"{fixture}.wasm"] = True

    agreed = 0
    if external is not None:
        for path, expected in expected_valid.items():
            proc = subprocess.run([external, "validate", str(path)],
                                  capture_output=True, text=True, check=False)
            got = proc.returncode == 0
            if got == expected:
                agreed += 1
            else:
                print(f"  FAIL wasm-tools validate {path.name}: expected "
                      f"valid={expected}, got exit {proc.returncode}")
        check("external validator agreement", agreed == len(expected_valid),
              f"{agreed}/{len(expected_valid)}")
        valid_count = sum(1 for value in expected_valid.values() if value)
        print(f"gc-phase-c96: external wasm-tools validate {agreed}/"
              f"{len(expected_valid)} modules agreed "
              f"({valid_count} valid, {len(expected_valid) - valid_count} invalid)")
    else:
        print("gc-phase-c96: not executed: wasm-tools unavailable")

    print(f"gc-phase-c96: {len(ACCEPTED) + len(FALLBACK)} fixture(s) instrumented "
          f"and driven; {len(REJECT_GC) + len(REJECT_CORE)} boundary class(es) "
          f"rejected before analysis")
    if FAILURES:
        print(f"gc-phase-c96: FAIL {len(FAILURES)} case(s)")
        return 1
    print(f"gc-phase-c96: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
