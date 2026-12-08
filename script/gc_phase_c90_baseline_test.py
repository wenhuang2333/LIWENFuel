#!/usr/bin/env python3
"""Verify the frozen GC C90 remaining signed comparison baseline identity.

The baseline evidence records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, fixture digests for
fourteen fixtures whose canonical descending loops use the remaining signed
comparisons against a literal 0 or 1: gt_s and ge_s against 1, lt_s/le_s
against 0 and 1, eq against 0 and 1, and ne against 0 and 1, plus controls
for a comparison constant above one under gt_s and ne, and an unknown init
under eq; it also records the observed
shape/reason/bound-kind/bound/charge values and the toolchain versions.

This script recomputes each value from the current tree and compares it with
the record. Native executable hashes and the per-run `run_sha256` (engine
versions participate in it) are not conditions. A mismatch means the baseline
is stale and must be re-frozen, not silently reused.

Usage: python3 script/gc_phase_c90_baseline_test.py [--cli PATH]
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

BOUND = (
    ("i32-gt-one", 6, 2, 1, 0, 1),
    ("i64-gt-one", 4, 2, 1, 0, 1),
    ("i32-ge-one", 6, 2, 1, 0, 1),
    ("i32-lt-zero", 2, 2, 1, 0, 1),
    ("i64-lt-one", 2, 2, 1, 0, 1),
    ("i32-le-zero", 2, 2, 1, 0, 1),
    ("i64-le-one", 2, 2, 1, 0, 1),
    ("i32-eq-one", 4, 2, 1, 0, 1),
    ("i64-eq-zero", 4, 2, 1, 0, 1),
    ("i32-ne-zero", 6, 2, 1, 0, 1),
    ("i64-ne-one", 4, 2, 1, 0, 1),
)
CONTROL = (
    ("i32-gt-const-two", 2, 2, "4"),
    ("i32-ne-const-two", 2, 2, "4"),
    ("i32-eq-init-unknown", 2, 2, "2"),
)
FIXTURE_NAMES = tuple([row[0] for row in BOUND] + [row[0] for row in CONTROL])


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


def loop_call_module(root_body, callee_body):
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x00, 0x01, 0x7E]),
        ]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([
            uleb(len(root_body)) + root_body,
            uleb(len(callee_body)) + callee_body,
        ]),
    )
    return MAGIC + types + funcs + exports + code


I32_GT_ONE = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x01\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_GT_ONE = (
    b"\x01\x01\x7e" + b"\x42\x09\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x04\x7d\x22\x00" + b"\x42\x01\x55\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_GE_ONE = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x01\x4e\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_LT_ZERO = (
    b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x48\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_LT_ONE = (
    b"\x01\x01\x7e" + b"\x42\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x01\x53\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_LE_ZERO = (
    b"\x01\x01\x7f" + b"\x41\x03\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x4c\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_LE_ONE = (
    b"\x01\x01\x7e" + b"\x42\x04\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x01\x57\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_EQ_ONE = (
    b"\x01\x01\x7f" + b"\x41\x03\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x01\x46\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_EQ_ZERO = (
    b"\x01\x01\x7e" + b"\x42\x02\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x00\x51\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_NE_ZERO = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x47\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_NE_ONE = (
    b"\x01\x01\x7e" + b"\x42\x05\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x02\x7d\x22\x00" + b"\x42\x01\x52\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_GT_CONST_TWO = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x02\x4a\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_NE_CONST_TWO = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x02\x47\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I32_EQ_INIT_UNKNOWN = (
    b"\x01\x01\x7f" + b"\x20\x00\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x41\x02\x6b\x22\x00" + b"\x41\x00\x46\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)

CONST4 = b"\x00\x42\x04\x0b"

FIXTURE_MODULES = (
    ("i32-gt-one", loop_call_module(I32_GT_ONE, CONST4)),
    ("i64-gt-one", loop_call_module(I64_GT_ONE, CONST4)),
    ("i32-ge-one", loop_call_module(I32_GE_ONE, CONST4)),
    ("i32-lt-zero", loop_call_module(I32_LT_ZERO, CONST4)),
    ("i64-lt-one", loop_call_module(I64_LT_ONE, CONST4)),
    ("i32-le-zero", loop_call_module(I32_LE_ZERO, CONST4)),
    ("i64-le-one", loop_call_module(I64_LE_ONE, CONST4)),
    ("i32-eq-one", loop_call_module(I32_EQ_ONE, CONST4)),
    ("i64-eq-zero", loop_call_module(I64_EQ_ZERO, CONST4)),
    ("i32-ne-zero", loop_call_module(I32_NE_ZERO, CONST4)),
    ("i64-ne-one", loop_call_module(I64_NE_ONE, CONST4)),
    ("i32-gt-const-two", loop_call_module(I32_GT_CONST_TWO, CONST4)),
    ("i32-ne-const-two", loop_call_module(I32_NE_CONST_TWO, CONST4)),
    ("i32-eq-init-unknown", loop_call_module(I32_EQ_INIT_UNKNOWN, CONST4)),
)


def run_fixtures(binary):
    work = Path(tempfile.mkdtemp(prefix="lf_gc_c90_baseline_"))
    originals = {}
    metered = {}
    for fixture, payload in FIXTURE_MODULES:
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
    for fixture, _ in FIXTURE_MODULES:
        reports[fixture] = json_command(
            binary, "gc-run", str(originals[fixture]), str(metered[fixture]),
            "--export", "run", "--engine", "v8",
        )
        if reports[fixture] is None:
            return None
    budget = json_command(
        binary, "gc-run", str(originals["i32-gt-one"]),
        str(metered["i32-gt-one"]), "--export", "run",
        "--engine", "v8", "--fuel", "1",
    )
    if budget is None:
        return None
    result = {}
    for fixture, _ in FIXTURE_MODULES:
        result[f"orig_{fixture}"] = sha256(originals[fixture])
        result[f"metered_{fixture}"] = sha256(metered[fixture])
    result.update(reports)
    result["budget"] = budget
    return result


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
        default=str(ROOT / "docs/evidence/gc_phase_c90_baseline.txt"),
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

        for fixture, bound, static, bodies, edges, executions in BOUND:
            expect(fixture, {
                "shape": "branch-graph", "shape_reason": "bounded-loop",
                "static_cost_total": static, "expected_charge": bound,
                "bound": bound, "bound_kind": "branch-upper-bound",
                "site_count": 1, "reachable_body_count": bodies,
                "reachable_site_count": 1, "call_edge_count": edges,
                "max_body_executions": executions, "status": "passed",
            })
            expect_charged(fixture, str(bound))

        for fixture, expected, static, charge in CONTROL:
            expect(fixture, {
                "shape": "control-flow", "shape_reason": "loop-cycle",
                "static_cost_total": static, "bound_kind": "none", "bound": 0,
                "expected_charge": expected, "reachable_body_count": 0,
                "call_edge_count": 0, "status": "passed",
            })
            expect_charged(fixture, charge)

        budget = fixtures["budget"]
        if budget.get("status") != "expected-difference":
            failures.append("budget differential is not expected-difference")
        if found(budget, "v8").get("assessment") != "expected-difference":
            failures.append("budget assessment changed")
        if (found(budget, "v8").get("metered") or {}).get("charged") != "2":
            failures.append("budget charge changed")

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

    if record.get("contract") != "gc_phase_c90_test 257/257 cases passed":
        failures.append("contract record does not pin 257/257 cases")
    if record.get("external") != "wasm-tools validate 28/28 modules agreed":
        failures.append("external differential record is not 28/28")

    for failure in failures:
        print(f"gc-phase-c90-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c90-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"layout {layout_sha[:12]}..., "
        f"contract 257/257, external 28/28)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
