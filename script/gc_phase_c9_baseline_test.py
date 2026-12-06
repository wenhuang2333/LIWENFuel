#!/usr/bin/env python3
"""Verify the frozen GC C9 enumerable-indirect-call baseline identity.

The baseline evidence records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, fixture digests for
the two-target, second-target, branch-target, two-site, passive-segment,
table-grow, loop-contained and imported-target modules, the observed
shape/reason/bound-kind/bound/charge values and the toolchain versions.

This script recomputes each value from the current tree and compares it with
the record. Native executable hashes and the per-run `run_sha256` (engine
versions participate in it) are not conditions. A mismatch means the
baseline is stale and must be re-frozen, not silently reused.

Usage: python3 script/gc_phase_c9_baseline_test.py [--cli PATH]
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


def json_command_any(binary, *argv):
    proc = subprocess.run(
        [binary, *argv, "--json"], capture_output=True, text=True, check=False
    )
    try:
        return proc.returncode, json.loads(proc.stdout)
    except json.JSONDecodeError:
        return proc.returncode, None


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


def module_table(bodies, element_funcs, export_index=0, table_min=2, active=True):
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    tables = section(4, vec([bytes([0x70, 0x00]) + uleb(table_min)]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(export_index)]))
    if active:
        elem = bytes([0x00]) + b"\x41\x00\x0b" + vec([uleb(f) for f in element_funcs])
    else:
        elem = bytes([0x01, 0x00]) + vec([uleb(f) for f in element_funcs])
    elements = section(9, vec([elem]))
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + tables + exports + elements + code


def module_imported_target():
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    imports = section(2, vec([name("m") + name("f") + bytes([0x00]) + uleb(0)]))
    funcs = section(3, vec([bytes([0x00]), bytes([0x00])]))
    tables = section(4, vec([bytes([0x70, 0x00, 0x02])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(1)]))
    elem = bytes([0x00]) + b"\x41\x00\x0b" + vec([uleb(0), uleb(2)])
    elements = section(9, vec([elem]))
    bodies = [root_index(0), target_one()]
    code = section(10, vec([uleb(len(body)) + body for body in bodies]))
    return b"\0asm\x01\0\0\0" + types + imports + funcs + tables + exports + elements + code


def target_one():
    return bytes([0x00]) + SITE + b"\x41\x01\x0b"


def target_two():
    return bytes([0x00]) + SITE + SITE + b"\x41\x02\x0b"


def root_index(index):
    return bytes([0x00, 0x41, index, 0x11, 0x00, 0x00, 0x0B])


def root_two_sites():
    return bytes([0x00, 0x41, 0x00, 0x11, 0x00, 0x00, 0x1A,
                  0x41, 0x01, 0x11, 0x00, 0x00, 0x0B])


def branch_target():
    return b"\x00\x41\x01\x04\x7f" + SITE + b"\x41\x04\x05\x41\x05\x0b\x0b"


def grow_root():
    return b"\x00\xd0\x70\x41\x01\xfc\x0f\x00\x1a\x41\x00\x11\x00\x00\x0b"


def loop_root():
    return (b"\x01\x01\x7f" + b"\x41\x03\x21\x00" + b"\x03\x40" + SITE +
            b"\x41\x00\x11\x00\x00\x1a" +
            b"\x20\x00\x41\x01\x6b\x22\x00\x0d\x00" + b"\x0b\x41\x00\x0b")


FIXTURE_MODULES = (
    ("two_targets", module_table(
        [root_index(0), target_one(), target_two()], [1, 2])),
    ("second_target", module_table(
        [root_index(1), target_one(), target_two()], [1, 2])),
    ("branch_target", module_table(
        [root_index(0), branch_target(), target_two()], [1, 2])),
    ("two_sites", module_table(
        [root_two_sites(), target_one(), target_two()], [1, 2])),
    ("passive", module_table(
        [root_index(0), target_one()], [1], active=False)),
    ("grow", module_table([grow_root(), target_one()], [1])),
    ("loop", module_table([loop_root(), target_one()], [1])),
    ("imported", module_imported_target()),
)


def run_fixtures(binary):
    work = Path(tempfile.mkdtemp(prefix="lf_gc_c9_baseline_"))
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
        if fixture == "imported":
            continue
        reports[fixture] = json_command(
            binary, "gc-run", str(originals[fixture]), str(metered[fixture]),
            "--export", "run", "--engine", "v8",
        )
    budget = json_command(
        binary, "gc-run", str(originals["two_targets"]),
        str(metered["two_targets"]), "--export", "run", "--engine", "v8",
        "--fuel", "1",
    )
    rc, imported = json_command_any(
        binary, "gc-run", str(originals["imported"]),
        str(metered["imported"]), "--export", "run", "--engine", "v8",
    )
    if budget is None or rc != 3 or imported is None:
        return None
    if None in reports.values():
        return None
    result = {}
    for fixture in originals:
        result[f"orig_{fixture}"] = sha256(originals[fixture])
        result[f"metered_{fixture}"] = sha256(metered[fixture])
    result.update(reports)
    result["budget"] = budget
    result["imported_report"] = imported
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
        default=str(ROOT / "docs/evidence/gc_phase_c9_baseline.txt"),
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
        for fixture in ("two_targets", "second_target", "branch_target",
                        "two_sites", "passive", "grow", "loop", "imported"):
            for side, suffix in (("orig", "original"), ("metered", "instrumented")):
                key = f"fixture-{fixture.replace('_', '-')}-{suffix}-sha256"
                if fixtures[f"{side}_{fixture}"] != record.get(key):
                    failures.append(f"{key} changed")

        two = fixtures["two_targets"]
        if two.get("shape") != "call-graph" or two.get("shape_reason") != "acyclic-calls":
            failures.append("two-targets shape or reason changed")
        if two.get("site_count") != 3 or two.get("static_cost_total") != 6:
            failures.append("two-targets site count or static total changed")
        if two.get("expected_charge") != 6 or two.get("bound") != 6:
            failures.append("two-targets expected charge or bound changed")
        if two.get("bound_kind") != "reachable-call-upper-bound":
            failures.append("two-targets bound kind changed")
        if (two.get("reachable_body_count") != 3 or
                two.get("reachable_site_count") != 3 or
                two.get("call_edge_count") != 2 or
                two.get("max_body_executions") != 1):
            failures.append("two-targets reachable counts changed")
        if (found(two, "v8").get("metered") or {}).get("charged") != "2":
            failures.append("two-targets v8 charge changed")

        second = fixtures["second_target"]
        if second.get("bound_kind") != "reachable-call-upper-bound":
            failures.append("second-target bound kind changed")
        if second.get("bound") != 6:
            failures.append("second-target bound changed")
        if (found(second, "v8").get("metered") or {}).get("charged") != "4":
            failures.append("second-target v8 charge changed")

        branch = fixtures["branch_target"]
        if branch.get("shape") != "branch-graph" or branch.get("shape_reason") != "acyclic-branches":
            failures.append("branch-target shape or reason changed")
        if branch.get("bound_kind") != "branch-upper-bound" or branch.get("bound") != 6:
            failures.append("branch-target bound changed")
        if branch.get("call_edge_count") != 2:
            failures.append("branch-target call edges changed")
        if (found(branch, "v8").get("metered") or {}).get("charged") != "2":
            failures.append("branch-target v8 charge changed")

        sites = fixtures["two_sites"]
        if sites.get("call_edge_count") != 4 or sites.get("bound") != 12:
            failures.append("two-sites edges or bound changed")
        if sites.get("max_body_executions") != 2:
            failures.append("two-sites max body executions changed")
        if (found(sites, "v8").get("metered") or {}).get("charged") != "6":
            failures.append("two-sites v8 charge changed")

        passive = fixtures["passive"]
        if passive.get("shape") != "control-flow" or passive.get("shape_reason") != "indirect-call":
            failures.append("passive shape or reason changed")
        if passive.get("bound_kind") != "none" or passive.get("bound") != 0:
            failures.append("passive bound changed")
        if passive.get("reachable_body_count") != 0:
            failures.append("passive reachable count changed")
        if passive.get("status") != "passed":
            failures.append("passive status changed")
        v8_passive = found(passive, "v8").get("metered") or {}
        if v8_passive.get("trapped") is not True or v8_passive.get("charged") != "0":
            failures.append("passive trap or charge changed")

        grow = fixtures["grow"]
        if grow.get("shape") != "control-flow" or grow.get("shape_reason") != "indirect-call":
            failures.append("grow shape or reason changed")
        if grow.get("bound_kind") != "none":
            failures.append("grow bound kind changed")
        if (found(grow, "v8").get("metered") or {}).get("charged") != "2":
            failures.append("grow v8 charge changed")

        loop = fixtures["loop"]
        if loop.get("shape") != "control-flow" or loop.get("shape_reason") != "loop-cycle":
            failures.append("loop shape or reason changed")
        if loop.get("bound_kind") != "none" or loop.get("reachable_body_count") != 0:
            failures.append("loop bound or reachable count changed")
        if (found(loop, "v8").get("metered") or {}).get("charged") != "12":
            failures.append("loop v8 charge changed")

        imported = fixtures["imported_report"]
        if imported.get("shape") != "control-flow" or imported.get("shape_reason") != "import-call":
            failures.append("imported shape or reason changed")
        if imported.get("bound_kind") != "none" or imported.get("status") != "not-executed":
            failures.append("imported bound or status changed")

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

    if record.get("contract") != "gc_phase_c9_test 115/115 cases passed":
        failures.append("contract record does not pin 115/115 cases")
    if record.get("external") != "wasm-tools validate 16/16 modules agreed":
        failures.append("external differential record is not 16/16")

    for failure in failures:
        print(f"gc-phase-c9-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c9-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"layout {layout_sha[:12]}..., "
        f"two {fixtures['orig_two_targets'][:12]}..., "
        f"branch {fixtures['orig_branch_target'][:12]}..., "
        f"loop {fixtures['orig_loop'][:12]}..., "
        f"imported {fixtures['orig_imported'][:12]}..., "
        f"wasm-tools {actual_version})"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
