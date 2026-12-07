#!/usr/bin/env python3
"""Verify the frozen GC C58 mutable-source global-write fixpoint baseline identity.

The baseline evidence records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, fixture digests for an
unwritten mutable source feeding a global write in a helper body (direct-call
argument), a same-value write to the source, a same-value mutable cycle and an
i64 mutable source before i64 countdown, and the controls where the source is
written with a different value, the source is exported, or a cycle member has a
different initializer, plus the observed shape/reason/bound-kind/bound/charge
values and the toolchain versions.

This script recomputes each value from the current tree and compares it with
the record. Native executable hashes and the per-run `run_sha256` (engine
versions participate in it) are not conditions. A mismatch means the baseline
is stale and must be re-frozen, not silently reused.

Usage: python3 script/gc_phase_c58_baseline_test.py [--cli PATH]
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
    ("mutable-source-arg", 8, 4, 2, 2, 1, 1),
    ("mutable-written-arg", 8, 4, 2, 2, 1, 1),
    ("mutable-cycle-arg", 8, 4, 2, 2, 1, 1),
    ("mutable-i64-source", 6, 2, 1, 1, 0, 1),
)
CONTROL = (
    ("different-write", 2, 2, "4"),
    ("exported-source", 2, 2, "6"),
    ("cycle-different-init", 2, 2, "4"),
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


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])

ASCEND_ARG_CALL = b"\x00" + SITE + b"\x23\x00\x10\x01\x0b"
ASCENDING_ONE_PARAM_MUTABLE = (
    b"\x01\x01\x7f" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + SITE +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
ASCENDING_ONE_PARAM_WRITTEN = (
    b"\x01\x01\x7f" + b"\x41\x06\x24\x01" + b"\x23\x01\x24\x00" +
    b"\x41\x00\x21\x01" +
    b"\x03\x40" + SITE +
    b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
CYCLE_SOURCE = b"\x23\x02\x24\x01" + b"\x23\x01\x24\x02" + b"\x23\x01\x24\x00"
ASCENDING_ONE_PARAM_CYCLE = (
    b"\x01\x01\x7f" + CYCLE_SOURCE +
    b"\x41\x00\x21\x01" +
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
COUNTDOWN_GLOBAL_INIT_INS = COUNTDOWN_GLOBAL_INIT[3:]
I64_COUNTDOWN_INIT = (
    b"\x01\x01\x7e" + b"\x23\x00\x21\x00" +
    b"\x03\x40" + SITE +
    b"\x20\x00\x42\x02\x7d\x22\x00\x50\x45\x0d\x00" +
    b"\x0b\x41\x00\x0b"
)
I64_COUNTDOWN_INIT_INS = I64_COUNTDOWN_INIT[3:]

GLOBALS_TWO_MUT_I32_6 = b"\x02\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b"
GLOBALS_THREE_MUT_I32_6 = (
    b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b"
)
GLOBALS_THREE_MUT_I32_6_4 = (
    b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x04\x0b"
)
GLOBALS_TWO_MUT_I64_6 = b"\x02\x7e\x01\x42\x06\x0b\x7e\x01\x42\x06\x0b"

WRITE_I32_GLOBAL_6 = b"\x23\x01\x24\x00"
WRITE_I32_4_SOURCE = b"\x41\x04\x24\x01"


def one_param_module(root_body, helper_body, global_payload):
    types = section(
        1,
        vec([
            bytes([0x60, 0x00, 0x01, 0x7F]),
            bytes([0x60, 0x01, 0x7F, 0x01, 0x7F]),
        ]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01])]))
    globals_ = section(6, global_payload)
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([uleb(len(root_body)) + root_body, uleb(len(helper_body)) + helper_body]),
    )
    return b"\0asm\x01\0\0\0" + types + funcs + globals_ + exports + code


def single_global_module(root_body, global_payload, export_global=False,
                         export_index=0):
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    globals_ = section(6, global_payload)
    items = [name("run") + bytes([0x00]) + uleb(0)]
    if export_global:
        items.append(name("g") + bytes([0x03]) + uleb(export_index))
    exports = section(7, vec(items))
    code = section(10, vec([uleb(len(root_body)) + root_body]))
    return b"\0asm\x01\0\0\0" + types + funcs + globals_ + exports + code


FIXTURE_MODULES = (
    ("mutable-source-arg",
     one_param_module(ASCEND_ARG_CALL, ASCENDING_ONE_PARAM_MUTABLE,
                      GLOBALS_TWO_MUT_I32_6)),
    ("mutable-written-arg",
     one_param_module(ASCEND_ARG_CALL, ASCENDING_ONE_PARAM_WRITTEN,
                      GLOBALS_TWO_MUT_I32_6)),
    ("mutable-cycle-arg",
     one_param_module(ASCEND_ARG_CALL, ASCENDING_ONE_PARAM_CYCLE,
                      GLOBALS_THREE_MUT_I32_6)),
    ("mutable-i64-source",
     single_global_module(
         b"\x01\x01\x7e" + WRITE_I32_GLOBAL_6 + I64_COUNTDOWN_INIT_INS,
         GLOBALS_TWO_MUT_I64_6)),
    ("different-write",
     single_global_module(
         b"\x01\x01\x7f" + WRITE_I32_4_SOURCE + WRITE_I32_GLOBAL_6 +
         COUNTDOWN_GLOBAL_INIT_INS,
         GLOBALS_TWO_MUT_I32_6)),
    ("exported-source",
     single_global_module(
         b"\x01\x01\x7f" + WRITE_I32_GLOBAL_6 + COUNTDOWN_GLOBAL_INIT_INS,
         GLOBALS_TWO_MUT_I32_6, export_global=True, export_index=1)),
    ("cycle-different-init",
     single_global_module(
         b"\x01\x01\x7f" + CYCLE_SOURCE + COUNTDOWN_GLOBAL_INIT_INS,
         GLOBALS_THREE_MUT_I32_6_4)),
)


def run_fixtures(binary):
    work = Path(tempfile.mkdtemp(prefix="lf_gc_c58_baseline_"))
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
        binary, "gc-run", str(originals["mutable-source-arg"]),
        str(metered["mutable-source-arg"]), "--export", "run",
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
        default=str(ROOT / "docs/evidence/gc_phase_c58_baseline.txt"),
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
        for fixture, _ in FIXTURE_MODULES:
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

        for fixture, bound, static, sites, bodies, edges, executions in BOUND:
            expect(fixture, {
                "shape": "branch-graph", "shape_reason": "bounded-loop",
                "static_cost_total": static, "expected_charge": bound,
                "bound": bound, "bound_kind": "branch-upper-bound",
                "site_count": sites, "reachable_body_count": bodies,
                "reachable_site_count": sites, "call_edge_count": edges,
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

    if record.get("contract") != "gc_phase_c58_test 138/138 cases passed":
        failures.append("contract record does not pin 138/138 cases")
    if record.get("external") != "wasm-tools validate 14/14 modules agreed":
        failures.append("external differential record is not 14/14")

    for failure in failures:
        print(f"gc-phase-c58-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c58-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"layout {layout_sha[:12]}..., "
        f"contract 138/138, external 14/14)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
