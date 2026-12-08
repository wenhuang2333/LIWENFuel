"""Verify the frozen GC C96 element expression boundary baseline identity.

The baseline evidence records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, fixture digests for
five expression-segment fixtures plus the parse-failure fallback, the
rejection class of thirteen GC constructor / constant conversion modules,
and the toolchain versions.

Four fixtures are bounded: an exported table whose expression segment names a
harmless function, a private table whose expression segment names the writer,
an exported table whose expression segment is `ref.null`, and an exported
table whose expression segment is `global.get` of a funcref global. One is a
control: an exported table whose expression segment names the writer, which
is then an entry and keeps the condition unknown. The fallback fixture is
decodable but outside the parser set: the entry closure falls back to the
full function body scan and V8 refuses the type-invalid constant expression.

The thirteen rejection fixtures cover the boundary classes: struct/array
constructors requiring GC types, GC reference types at the segment, `ref.null`
with a GC heap type, constructor opcodes in funcref segments, and the
type-legal core-typed `ref.i31` / conversion expressions in externref
positions. All stay LF-E002 before analysis.

This script recomputes each value from the current tree and compares it with
the record. Native executable hashes and the per-run `run_sha256` (engine
versions participate in it) are not conditions. A mismatch means the baseline
is stale and must be re-frozen, not silently reused.

Usage: python3 script/gc_phase_c96_baseline_test.py [--cli PATH]
       [--wasm-tools PATH] [--evidence PATH]
Exit: 0 all identity values match; 1 mismatch; 77 dependency missing.
"""

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PATTERNS = (
    "src/wasm/*.mbt",
    "src/gcprofile/*.mbt",
    "cmd/liwenfuel/gc_*.mbt",
    "cmd/liwenfuel/args.mbt",
    "cmd/liwenfuel/main.mbt",
    "docs/schema/gc-*.schema.json",
    "docs/vectors/gc/*",
    "script/gc_*.py",
    "script/schema_check.py",
    "script/check.sh",
)
EXPECTED_COST_RULES = ["ref.test", "ref.test null", "ref.cast", "ref.cast null"]
LAYOUT_CANONICAL = (
    "gc-metering-layout-v1\n"
    "version|gc-restricted-1\n"
    "order|append-only|types,funcs,globals,exports\n"
    "type|0|()->()\n"
    "type|1|()->i64\n"
    "type|2|(i64)->()\n"
    "type|3|()->i32\n"
    "function|F_EXHAUST|0\n"
    "function|fuel_get|1\n"
    "function|fuel_set|2\n"
    "function|status|3\n"
    "global|G_FUEL|mut|i64\n"
    "global|G_STATUS|mut|i32\n"
    "export|fuel_get|function|1\n"
    "export|fuel_set|function|2\n"
    "export|status|function|3\n"
    "indices|original-prefix-preserved\n"
)

# (fixture, static_cost_total, reachable bodies, call edges,
#  max body executions) for the bounded fixtures.
BOUND = (
    ("accept-ref-func-harmless", 4, 2, 1, 1),
    ("accept-ref-func-private", 4, 2, 1, 1),
    ("accept-ref-null", 4, 2, 1, 1),
    ("accept-global-get", 4, 2, 1, 1),
)
# (fixture, expected_charge, static_cost_total, v8 charge) for the control.
CONTROL = (
    ("accept-ref-func-writer", 2, 4, "8"),
)
FIXTURE_NAMES = tuple(
    [row[0] for row in BOUND] + [row[0] for row in CONTROL] + ["fallback-numeric"]
)

# Rejection classes: (fixture, message substring).
REJECT = (
    ("reject-struct-new-segment", "GC (struct type)"),
    ("reject-array-new-segment", "GC (array type)"),
    ("reject-array-fixed-ref-func", "GC (array type)"),
    ("reject-array-new-elem-use", "GC (array type)"),
    ("reject-i31-segment", "GC (ref null type)"),
    ("reject-refnull-any-segment", "GC (ref null type)"),
    ("reject-i31-funcref", "constant expression opcode 0xfb"),
    ("reject-convert-funcref", "constant expression opcode 0xfb"),
    ("reject-refnull-any-funcref", "GC (any heap type)"),
    ("reject-ext-passive-i31", "constant expression opcode 0xfb"),
    ("reject-ext-passive-roundtrip", "constant expression opcode 0xfb"),
    ("reject-ext-active-i31", "constant expression opcode 0xfb"),
    ("reject-table-init-i31", "constant expression opcode 0xfb"),
)


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def source_digest():
    files = sorted(
        {p.relative_to(ROOT).as_posix() for pattern in PATTERNS for p in ROOT.glob(pattern)},
    )
    payload = "".join(
        f"{relative}\0{sha256(ROOT / relative)}\n" for relative in files
    )
    return len(files), hashlib.sha256(payload.encode()).hexdigest()


def read_evidence(path):
    record = {}
    for line in path.read_text().splitlines():
        if ": " in line and not line.startswith(" "):
            key, value = line.split(": ", 1)
            record[key] = value.strip()
    return record


def command_tokens(argv):
    proc = subprocess.run(argv, capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        return []
    return (proc.stdout or proc.stderr).strip().split()


def wasm_tools_version(binary):
    tokens = command_tokens([binary, "--version"])
    return tokens[-1] if tokens else None


def moon_version():
    tokens = command_tokens(["moon", "--version"])
    return tokens[1] if len(tokens) > 1 else None


def moonc_version():
    tokens = command_tokens(["moonc", "-v"])
    return tokens[0] if tokens else None


def cli_self_identity(binary):
    first = subprocess.run(
        [binary, "cost-table"], capture_output=True, check=False
    )
    second = subprocess.run([binary, "spec"], capture_output=True, check=False)
    if first.returncode != 0 or second.returncode != 0:
        return None
    return hashlib.sha256(first.stdout + second.stdout).hexdigest()


def json_command(binary, *argv):
    proc = subprocess.run(
        [binary, *argv, "--json"], capture_output=True, text=True, check=False
    )
    if proc.returncode != 0:
        return None
    try:
        return json.loads(proc.stdout)
    except json.JSONDecodeError:
        return None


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


MAGIC = b"\0asm\x01\0\0\0"
SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])
TABLE_PLAIN = b"\x01\x70\x00\x07"
TABLE_EXTERN = b"\x01\x6f\x00\x01"
GLOBALS = b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b"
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
I31_EXTERN = b"\x41\x01\xfb\x1c\xfb\x1b"
ROUND_TRIP = b"\xd0\x6f\xfb\x1a\xfb\x1b"


def global_condition_helper(post_cond, extra):
    """Same bytes as global_condition_helper in script/gc_phase_c96_test.py."""
    return (
        b"\x01\x03\x7f" + b"\x23\x01\x24\x00" +
        b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE + b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
        b"\x0b" +
        post_cond + b"\x04\x40\x41\x04\x24\x01\x0b" + extra + b"\x41\x00\x0b"
    )


HELPER = global_condition_helper(b"\x23\x02", b"\x41\x00\x24\x02")


def module96(
    helper,
    table_payload,
    export_table=False,
    elem_payload=b"",
    writer_body=WRITER,
    globals_payload=GLOBALS,
):
    """Same bytes as module96 in script/gc_phase_c96_test.py."""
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
    """Same bytes as standalone in script/gc_phase_c96_test.py."""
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
    return vec([b"\x04\x41\x00\x0b" + vec(expressions)])


def elem5(reftype, expressions):
    return vec([b"\x05" + reftype + vec(expressions)])


def elem6(reftype, expressions):
    return vec([b"\x06\x00\x41\x00\x0b" + reftype + vec(expressions)])


def expr(raw):
    return raw + b"\x0b"


ACCEPTED_MODULES = (
    ("accept-ref-func-writer",
     module96(
         HELPER, TABLE_PLAIN, export_table=True,
         elem_payload=elem4([expr(b"\xd2\x02")]),
     )),
    ("accept-ref-func-harmless",
     module96(
         HELPER, TABLE_PLAIN, export_table=True,
         elem_payload=elem4([expr(b"\xd2\x02")]), writer_body=HARMLESS,
     )),
    ("accept-ref-func-private",
     module96(HELPER, TABLE_PLAIN, elem_payload=elem4([expr(b"\xd2\x02")]))),
    ("accept-ref-null",
     module96(
         HELPER, TABLE_PLAIN, export_table=True,
         elem_payload=elem4([expr(b"\xd0\x70")]),
     )),
    ("accept-global-get",
     module96(
         HELPER, TABLE_PLAIN, export_table=True,
         elem_payload=elem4([expr(b"\x23\x03")]),
         globals_payload=GLOBALS_FUNCREF,
     )),
    ("fallback-numeric",
     module96(
         HELPER, TABLE_PLAIN, export_table=True,
         elem_payload=elem4([expr(b"\x41\x00")]),
     )),
)

REJECT_MODULES = (
    ("reject-struct-new-segment",
     standalone(
         types=[STRUCT_TYPE],
         elem_payload=elem5(b"\x63\x6e", [expr(b"\xfb\x00\x01")]),
     )),
    ("reject-array-new-segment",
     standalone(
         types=[ARRAY_I32],
         elem_payload=elem5(
             b"\x63\x6e", [expr(b"\x41\x00\x41\x01\xfb\x06\x01")],
         ),
     )),
    ("reject-array-fixed-ref-func",
     standalone(
         types=[ARRAY_FUNCREF],
         elem_payload=elem5(
             b"\x63\x6e", [expr(b"\xd2\x00\xfb\x08\x01\x01")],
         ),
     )),
    ("reject-array-new-elem-use",
     standalone(
         types=[ARRAY_I31],
         elem_payload=elem5(b"\x63\x6c", [expr(b"\x41\x01\xfb\x1c")]),
         body=b"\x00\x41\x00\x41\x01\xfb\x0a\x01\x00\x1a\x0b",
     )),
    ("reject-i31-segment",
     standalone(
         elem_payload=elem5(b"\x63\x6c", [expr(b"\x41\x01\xfb\x1c")]),
     )),
    ("reject-refnull-any-segment",
     standalone(
         elem_payload=elem5(b"\x63\x6e", [expr(b"\xd0\x6e")]),
     )),
    ("reject-i31-funcref",
     standalone(
         table_payload=TABLE_PLAIN,
         elem_payload=elem4([expr(b"\x41\x01\xfb\x1c")]),
     )),
    ("reject-convert-funcref",
     standalone(
         table_payload=TABLE_PLAIN,
         elem_payload=elem4([expr(I31_EXTERN)]),
     )),
    ("reject-refnull-any-funcref",
     standalone(
         table_payload=TABLE_PLAIN,
         elem_payload=elem4([expr(b"\xd0\x6e")]),
     )),
    ("reject-ext-passive-i31",
     standalone(elem_payload=elem5(b"\x6f", [expr(I31_EXTERN)]))),
    ("reject-ext-passive-roundtrip",
     standalone(elem_payload=elem5(b"\x6f", [expr(ROUND_TRIP)]))),
    ("reject-ext-active-i31",
     standalone(
         table_payload=TABLE_EXTERN,
         elem_payload=elem6(b"\x6f", [expr(I31_EXTERN)]),
     )),
    ("reject-table-init-i31",
     standalone(
         table_payload=vec([b"\x40\x00\x6f\x00\x01" + expr(I31_EXTERN)]),
     )),
)


def run_fixtures(binary):
    work = Path(tempfile.mkdtemp(prefix="lf_gc_c96_baseline_"))
    originals = {}
    metered = {}
    for fixture, payload in ACCEPTED_MODULES:
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        proc = subprocess.run(
            [binary, "gc-instrument", str(original), "-o", str(target)],
            capture_output=True, text=True, check=False,
        )
        if proc.returncode != 0:
            return None
        originals[fixture] = original
        metered[fixture] = target
    reports = {}
    for fixture, _ in ACCEPTED_MODULES:
        if fixture == "fallback-numeric":
            proc = subprocess.run(
                [binary, "gc-run", str(originals[fixture]), str(metered[fixture]),
                 "--export", "run", "--engine", "v8", "--json"],
                capture_output=True, text=True, check=False,
            )
            if proc.returncode != 3:
                return None
            try:
                reports[fixture] = json.loads(proc.stdout)
            except json.JSONDecodeError:
                return None
            continue
        reports[fixture] = json_command(
            binary, "gc-run", str(originals[fixture]), str(metered[fixture]),
            "--export", "run", "--engine", "v8",
        )
        if reports[fixture] is None:
            return None
    budget = json_command(
        binary, "gc-run", str(originals["accept-ref-null"]),
        str(metered["accept-ref-null"]), "--export", "run",
        "--engine", "v8", "--fuel", "1",
    )
    if budget is None:
        return None
    result = {}
    for fixture, _ in ACCEPTED_MODULES:
        result[f"orig_{fixture}"] = sha256(originals[fixture])
        result[f"metered_{fixture}"] = sha256(metered[fixture])
    result.update(reports)
    result["budget"] = budget
    return result


def run_rejections(binary):
    work = Path(tempfile.mkdtemp(prefix="lf_gc_c96_reject_"))
    observed = {}
    for fixture, payload in REJECT_MODULES:
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        proc = subprocess.run(
            [binary, "gc-instrument", str(original), "-o", str(target)],
            capture_output=True, text=True, check=False,
        )
        observed[fixture] = (proc.returncode, proc.stderr, target.exists())
    return observed


def found(doc, engine):
    for item in doc.get("engines", []):
        if item.get("engine") == engine:
            return item
    return {}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(
            ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
        ),
    )
    parser.add_argument(
        "--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools")
    )
    parser.add_argument(
        "--evidence",
        default=str(ROOT / "docs/evidence/gc_phase_c96_baseline.txt"),
    )
    args = parser.parse_args()

    evidence_path = Path(args.evidence).resolve()
    if not evidence_path.is_file():
        raise SystemExit(f"baseline evidence not found: {evidence_path}")
    record = read_evidence(evidence_path)
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        return 77
    wasm_tools = shutil.which(args.wasm_tools) or args.wasm_tools
    if not wasm_tools or not Path(wasm_tools).is_file():
        return 77
    if shutil.which("node") is None:
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        return 77

    failures = []
    files, digest = source_digest()
    if files != int(record.get("source-files", "-1")):
        failures.append(
            f"source file count: expected {record.get('source-files')}, got {files}"
        )
    if digest != record.get("source-digest-sha256"):
        failures.append(
            "source digest: expected "
            f"{record.get('source-digest-sha256')}, got {digest}"
        )

    self_identity = cli_self_identity(cli)
    if self_identity is None:
        failures.append("CLI self-identity could not be computed")
    elif self_identity != record.get("cli-self-identity-sha256"):
        failures.append(
            "CLI self-identity sha256 does not match the baseline record"
        )

    layout_sha = hashlib.sha256(LAYOUT_CANONICAL.encode()).hexdigest()
    if layout_sha != record.get("layout-v1-sha256"):
        failures.append(
            "gc-metering-layout-v1 digest: expected "
            f"{record.get('layout-v1-sha256')}, got {layout_sha}"
        )

    v0 = json_command(cli, "gc-profile", "--profile", "gc-restricted-0")
    if v0 is None:
        failures.append("gc-restricted-0 profile could not be read")
    else:
        if v0.get("profile_sha256") != record.get("profile-v0-sha256"):
            failures.append("gc-restricted-0 profile sha256 mismatch")
        if v0.get("cost_status") != "undefined-for-gc":
            failures.append("gc-restricted-0 cost status changed")

    v1 = json_command(cli, "gc-profile", "--profile", "gc-restricted-1")
    if v1 is None:
        failures.append("gc-restricted-1 profile could not be read")
    else:
        if v1.get("profile_sha256") != record.get("profile-v1-sha256"):
            failures.append("gc-restricted-1 profile sha256 mismatch")
        if v1.get("status") != "defined-analysis":
            failures.append("gc-restricted-1 status is not defined-analysis")
        if v1.get("cost_model") != "gc-cost-v1":
            failures.append("gc-restricted-1 cost model is not gc-cost-v1")

    cost_v0 = json_command(cli, "gc-cost", "--profile", "gc-restricted-0")
    if cost_v0 is None:
        failures.append("gc-cost-v0 model could not be read")
    else:
        if cost_v0.get("model_sha256") != record.get("cost-v0-sha256"):
            failures.append("gc-cost-v0 model sha256 mismatch")
        if cost_v0.get("defined_rules") != 31:
            failures.append("gc-cost-v0 rule count changed")

    cost_v1 = json_command(cli, "gc-cost", "--profile", "gc-restricted-1")
    if cost_v1 is None:
        failures.append("gc-cost-v1 model could not be read")
    else:
        if cost_v1.get("model_sha256") != record.get("cost-v1-sha256"):
            failures.append("gc-cost-v1 model sha256 mismatch")
        if cost_v1.get("status") != "defined-analysis":
            failures.append("gc-cost-v1 status is not defined-analysis")
        if cost_v1.get("defined_rules") != 4:
            failures.append("gc-cost-v1 rule count changed")
        names = [rule.get("name") for rule in cost_v1.get("rules", [])]
        if names != EXPECTED_COST_RULES:
            failures.append("gc-cost-v1 rule order changed")

    fixtures = run_fixtures(cli)
    if fixtures is None:
        failures.append("the gc-run fixtures did not produce reports")
    else:
        for fixture in FIXTURE_NAMES:
            for side, suffix in (("orig", "original"), ("metered", "instrumented")):
                key = f"fixture-{fixture}-{suffix}-sha256"
                if fixtures[f"{side}_{fixture}"] != record.get(key):
                    failures.append(f"{key} changed")

        def expect(fixture, fields):
            doc = fixtures[fixture]
            for name_, value in fields.items():
                if doc.get(name_) != value:
                    failures.append(
                        f"{fixture} {name_}: expected {value}, got {doc.get(name_)}"
                    )

        def expect_charged(fixture, value):
            charged = (found(fixtures[fixture], "v8").get("metered") or {}).get(
                "charged")
            if charged != value:
                failures.append(f"{fixture} v8 charge: expected {value}, got {charged}")

        for fixture, static, bodies, edges, executions in BOUND:
            expect(fixture, {
                "shape": "branch-graph", "shape_reason": "bounded-loop",
                "static_cost_total": static, "expected_charge": 8,
                "bound": 8, "bound_kind": "branch-upper-bound",
                "site_count": 2, "reachable_body_count": bodies,
                "reachable_site_count": 2, "call_edge_count": edges,
                "max_body_executions": executions, "status": "passed",
            })
            expect_charged(fixture, "8")

        for fixture, expected, static, charge in CONTROL:
            expect(fixture, {
                "shape": "control-flow", "shape_reason": "loop-cycle",
                "static_cost_total": static, "bound_kind": "none", "bound": 0,
                "expected_charge": expected, "reachable_body_count": 0,
                "call_edge_count": 0, "status": "passed",
            })
            expect_charged(fixture, charge)

        expect("fallback-numeric", {
            "shape": "control-flow", "shape_reason": "loop-cycle",
            "static_cost_total": 4, "bound_kind": "none", "bound": 0,
            "expected_charge": 2, "reachable_body_count": 0,
            "call_edge_count": 0, "status": "not-executed",
            "instrument_check": "verified",
        })
        fallback_original = (
            found(fixtures["fallback-numeric"], "v8").get("original") or {})
        if fallback_original.get("class") != "not-executed":
            failures.append("fallback original engine class changed")
        if "type error in constant expression" not in str(
                fallback_original.get("error")):
            failures.append("fallback engine compile error changed")

        budget = fixtures["budget"]
        if budget.get("status") != "expected-difference":
            failures.append("budget differential is not expected-difference")
        if found(budget, "v8").get("assessment") != "expected-difference":
            failures.append("budget assessment changed")
        if (found(budget, "v8").get("metered") or {}).get("charged") != "2":
            failures.append("budget charge changed")

    rejections = run_rejections(cli)
    for fixture, message in REJECT:
        rc, err, output_exists = rejections[fixture]
        if rc != 2:
            failures.append(f"{fixture} rejection: expected exit 2, got {rc}")
        if "LF-E002" not in err or message not in err:
            failures.append(
                f"{fixture} rejection message: expected {message!r}, got {err.strip()[:120]}"
            )
        if output_exists:
            failures.append(f"{fixture} rejection wrote an output file")

    actual_version = wasm_tools_version(wasm_tools)
    toolchain = record.get("toolchain", "")
    expected_version = (
        toolchain.split("wasm-tools ", 1)[1].split()[0]
        if "wasm-tools " in toolchain
        else ""
    )
    if actual_version != expected_version:
        failures.append(
            f"wasm-tools version: expected {expected_version}, got {actual_version}"
        )
    moon_value = moon_version()
    if moon_value and f"moon {moon_value}" not in toolchain:
        failures.append(
            f"moon version: expected record to contain {moon_value}, got {toolchain}"
        )
    moonc_value = moonc_version()
    if moonc_value and f"moonc {moonc_value}" not in toolchain:
        failures.append(
            f"moonc version: expected record to contain {moonc_value}"
        )

    if record.get("contract") != "gc_phase_c96_test 177/177 cases passed":
        failures.append("contract record does not pin 177/177 cases")
    if record.get("external") != "wasm-tools validate 25/25 modules agreed":
        failures.append("external differential record is not 25/25")

    for failure in failures:
        print(f"gc-phase-c96-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c96-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"layout {layout_sha[:12]}..., "
        f"contract 177/177, external 25/25, "
        f"{len(REJECT)} rejection classes LF-E002)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
