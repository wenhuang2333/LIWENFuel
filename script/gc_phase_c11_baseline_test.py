#!/usr/bin/env python3
"""Verify the frozen GC C11 tail-call and loop-indirect baseline identity.

The baseline evidence records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, fixture digests for
the step-two countdown, loop-contained indirect calls on the first target,
the second target, two sites per iteration and a passive target set, direct
tail calls, a tail call inside a loop, an enumerated return_call_indirect,
return_call_indirect inside a loop and an imported tail target, the observed
shape/reason/bound-kind/bound/charge values and the toolchain versions.

This script recomputes each value from the current tree and compares it with
the record. Native executable hashes and the per-run `run_sha256` (engine
versions participate in it) are not conditions. A mismatch means the
baseline is stale and must be re-frozen, not silently reused.

Usage: python3 script/gc_phase_c11_baseline_test.py [--cli PATH]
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


def json_command(binary, *argv, allow_nonzero=False):
    proc = subprocess.run(
        [binary, *argv, "--json"], capture_output=True, text=True, check=False
    )
    if proc.returncode != 0 and not allow_nonzero:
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


def module_multi(bodies, export_index):
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(export_index)]))
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def module_table(bodies, export_index, element_funcs, active=True):
    """One local funcref table of two entries; active or passive element segment."""
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    tables = section(4, vec([bytes([0x70, 0x00, 0x02])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(export_index)]))
    if active:
        elem = bytes([0x01, 0x00, 0x41, 0x00, 0x0B])
    else:
        elem = bytes([0x01, 0x01, 0x00])
    elem += vec([uleb(f) for f in element_funcs])
    elements = section(9, elem)
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + tables + exports + elements + code


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def const_bytes(kind, value):
    op = 0x41 if kind == 0x7F else 0x42
    return bytes([op, value])


def countdown_body(kind, count, step):
    decl = bytes([0x01, 0x01, kind])
    if kind == 0x7F:
        tail = b"\x20\x00" + const_bytes(kind, step) + b"\x6b\x22\x00\x0d\x00"
    else:
        tail = b"\x20\x00" + const_bytes(kind, step) + b"\x7d\x22\x00\x50\x45\x0d\x00"
    return (
        decl + const_bytes(kind, count) + b"\x21\x00" +
        b"\x03\x40" + SITE + tail + b"\x0b\x41\x00\x0b"
    )


def indirect_loop_body(index):
    """Two-trip loop with one call_indirect site per iteration."""
    return (
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + SITE + b"\x41" + bytes([index, 0x11, 0x00, 0x00, 0x1a]) +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def indirect_loop_two_sites():
    """Two-trip loop with two call_indirect sites per iteration."""
    return (
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + SITE +
        b"\x41\x00\x11\x00\x00\x1a" + b"\x41\x01\x11\x00\x00\x1a" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def target_one():
    return b"\x00" + SITE + b"\x41\x01\x0b"


def target_two():
    return b"\x00" + SITE + SITE + b"\x41\x02\x0b"


def direct_tail_body():
    return b"\x00" + SITE + b"\x12\x01\x0b"


def direct_tail_loop_body():
    return (
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + SITE + b"\x12\x01" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def indirect_tail_body():
    return b"\x00\x41\x00\x13\x00\x00\x0b"


def indirect_tail_loop_body():
    return (
        b"\x01\x01\x7f" + b"\x41\x02\x21\x00" +
        b"\x03\x40" + SITE + b"\x41\x00\x13\x00\x00" +
        b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" +
        b"\x0b\x41\x00\x0b"
    )


def module_imported_tail():
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    imports = section(2, vec([name("m") + name("f") + bytes([0x00]) + uleb(0)]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(1)]))
    body = b"\x00" + SITE + b"\x12\x00\x0b"
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + imports + funcs + exports + code


FIXTURE_MODULES = (
    ("countdown_step2", module_multi([countdown_body(0x7F, 6, 2)], 0)),
    ("indirect_loop_one", module_table(
        [indirect_loop_body(0), target_one(), target_two()], 0, [1, 2])),
    ("indirect_loop_second", module_table(
        [indirect_loop_body(1), target_one(), target_two()], 0, [1, 2])),
    ("indirect_loop_two_sites", module_table(
        [indirect_loop_two_sites(), target_one(), target_two()], 0, [1, 2])),
    ("indirect_loop_passive", module_table(
        [indirect_loop_body(0), target_one()], 0, [1], active=False)),
    ("tail_direct", module_multi([direct_tail_body(), target_one()], 0)),
    ("tail_loop", module_multi([direct_tail_loop_body(), target_one()], 0)),
    ("tail_indirect", module_table(
        [indirect_tail_body(), target_one(), target_two()], 0, [1, 2])),
    ("tail_indirect_loop", module_table(
        [indirect_tail_loop_body(), target_one(), target_two()], 0, [1, 2])),
    ("tail_imported", module_imported_tail()),
)


def run_fixtures(binary):
    work = Path(tempfile.mkdtemp(prefix="lf_gc_c11_baseline_"))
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
    for fixture in originals:
        reports[fixture] = json_command(
            binary, "gc-run", str(originals[fixture]), str(metered[fixture]),
            "--export", "run", "--engine", "v8",
            allow_nonzero=(fixture == "tail_imported"),
        )
        if reports[fixture] is None:
            return None
    budget = json_command(
        binary, "gc-run", str(originals["indirect_loop_one"]),
        str(metered["indirect_loop_one"]), "--export", "run", "--engine", "v8",
        "--fuel", "1",
    )
    if budget is None:
        return None
    result = {}
    for fixture in originals:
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
        default=str(ROOT / "docs/evidence/gc_phase_c11_baseline.txt"),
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
                key = f"fixture-{fixture.replace('_', '-')}-{suffix}-sha256"
                if fixtures[f"{side}_{fixture}"] != record.get(key):
                    failures.append(f"{key} changed")

        def expect(fixture, fields):
            doc = fixtures[fixture]
            for name, value in fields.items():
                if doc.get(name) != value:
                    failures.append(
                        f"{fixture} {name}: expected {value}, got {doc.get(name)}"
                    )

        def expect_charged(fixture, value):
            charged = (found(fixtures[fixture], "v8").get("metered") or {}).get(
                "charged")
            if charged != value:
                failures.append(f"{fixture} v8 charge: expected {value}, got {charged}")

        expect("countdown_step2", {
            "shape": "branch-graph", "shape_reason": "bounded-loop",
            "static_cost_total": 2, "expected_charge": 6, "bound": 6,
            "bound_kind": "branch-upper-bound", "site_count": 1,
            "reachable_site_count": 1, "call_edge_count": 0,
            "max_body_executions": 1, "status": "passed",
        })
        expect_charged("countdown_step2", "6")

        expect("indirect_loop_one", {
            "shape": "branch-graph", "shape_reason": "bounded-loop",
            "site_count": 4, "static_cost_total": 8, "expected_charge": 16,
            "bound": 16, "bound_kind": "branch-upper-bound",
            "reachable_body_count": 3, "reachable_site_count": 4,
            "call_edge_count": 2, "max_body_executions": 2, "status": "passed",
        })
        expect_charged("indirect_loop_one", "8")

        expect("indirect_loop_second", {
            "shape": "branch-graph", "shape_reason": "bounded-loop",
            "site_count": 4, "static_cost_total": 8, "expected_charge": 16,
            "bound": 16, "bound_kind": "branch-upper-bound",
            "call_edge_count": 2, "max_body_executions": 2, "status": "passed",
        })
        expect_charged("indirect_loop_second", "12")

        expect("indirect_loop_two_sites", {
            "shape": "branch-graph", "shape_reason": "bounded-loop",
            "site_count": 4, "static_cost_total": 8, "expected_charge": 28,
            "bound": 28, "bound_kind": "branch-upper-bound",
            "reachable_body_count": 3, "reachable_site_count": 4,
            "call_edge_count": 4, "max_body_executions": 4, "status": "passed",
        })
        expect_charged("indirect_loop_two_sites", "16")

        expect("indirect_loop_passive", {
            "shape": "control-flow", "shape_reason": "indirect-call",
            "bound_kind": "none", "bound": 0, "reachable_body_count": 0,
            "call_edge_count": 0, "status": "passed",
        })
        expect_charged("indirect_loop_passive", "2")

        expect("tail_direct", {
            "shape": "call-graph", "shape_reason": "acyclic-calls",
            "bound_kind": "reachable-call-cost", "site_count": 2,
            "static_cost_total": 4, "expected_charge": 4, "bound": 4,
            "reachable_body_count": 2, "reachable_site_count": 2,
            "call_edge_count": 1, "max_body_executions": 1, "status": "passed",
        })
        expect_charged("tail_direct", "4")

        expect("tail_loop", {
            "shape": "branch-graph", "shape_reason": "bounded-loop",
            "bound_kind": "branch-upper-bound", "site_count": 2,
            "static_cost_total": 4, "expected_charge": 8, "bound": 8,
            "reachable_body_count": 2, "reachable_site_count": 2,
            "call_edge_count": 1, "max_body_executions": 2, "status": "passed",
        })
        expect_charged("tail_loop", "4")

        expect("tail_indirect", {
            "shape": "call-graph", "shape_reason": "acyclic-calls",
            "bound_kind": "reachable-call-upper-bound", "site_count": 3,
            "static_cost_total": 6, "expected_charge": 6, "bound": 6,
            "reachable_body_count": 3, "reachable_site_count": 3,
            "call_edge_count": 2, "max_body_executions": 1, "status": "passed",
        })
        expect_charged("tail_indirect", "2")

        expect("tail_indirect_loop", {
            "shape": "control-flow", "shape_reason": "loop-cycle",
            "bound_kind": "none", "bound": 0, "reachable_body_count": 0,
            "call_edge_count": 0, "status": "passed",
        })
        expect_charged("tail_indirect_loop", "4")

        expect("tail_imported", {
            "shape": "control-flow", "shape_reason": "import-call",
            "bound_kind": "none", "bound": 0,
            "reachable_body_count": 0, "status": "not-executed",
        })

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

    if record.get("contract") != "gc_phase_c11_test 195/195 cases passed":
        failures.append("contract record does not pin 195/195 cases")
    if record.get("external") != "wasm-tools validate 20/20 modules agreed":
        failures.append("external differential record is not 20/20")

    for failure in failures:
        print(f"gc-phase-c11-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c11-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"layout {layout_sha[:12]}..., "
        f"step2 {fixtures['orig_countdown_step2'][:12]}..., "
        f"loop {fixtures['orig_indirect_loop_one'][:12]}..., "
        f"tail {fixtures['orig_tail_direct'][:12]}..., "
        f"tail-indirect {fixtures['orig_tail_indirect'][:12]}..., "
        f"wasm-tools {actual_version})"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
