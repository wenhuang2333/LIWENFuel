#!/usr/bin/env python3
"""Verify the frozen GC C6 structured-branch baseline identity.

The baseline evidence file records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, fixture digests for the
flat, branch, loop-back-edge and branch-call modules, the observed
shape/count/charge values and the toolchain versions. This script recomputes
each value from the current tree and compares it with the record. Native
executable hashes and the per-run `run_sha256` (engine versions participate in
it) are not conditions. A mismatch means the baseline is stale and must be
re-frozen, not silently reused.

Usage: python3 script/gc_phase_c6_baseline_test.py [--cli PATH]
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


SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])
FLAT_MODULE = module_multi(
    [bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B])], 0
)
BRANCH_IF_MODULE = module_multi(
    [bytes([0x00, 0x41, 0x01, 0x04, 0x40]) + SITE +
     bytes([0x0B, 0x41, 0x00, 0x0B])],
    0,
)
BRANCH_IF_ELSE_MODULE = module_multi(
    [bytes([0x00, 0x41, 0x01, 0x04, 0x40]) + SITE +
     bytes([0x05]) + SITE + bytes([0x0B, 0x41, 0x00, 0x0B])],
    0,
)
LOOP_EDGE_MODULE = module_multi(
    [bytes([0x00, 0x03, 0x40]) + SITE +
     bytes([0x41, 0x00, 0x0D, 0x00, 0x0B, 0x41, 0x00, 0x0B])],
    0,
)
BRANCH_CALL_MODULE = module_multi(
    [
        bytes([0x00, 0x41, 0x01, 0x04, 0x40]) + SITE +
        bytes([0x10, 0x01, 0x1A, 0x0B, 0x41, 0x00, 0x0B]),
        bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B]),
    ],
    0,
)


def run_fixtures(binary):
    work = Path(tempfile.mkdtemp(prefix="lf_gc_c6_baseline_"))
    originals = {}
    metered = {}
    for fixture, payload in (
        ("flat", FLAT_MODULE),
        ("branch_if", BRANCH_IF_MODULE),
        ("branch_if_else", BRANCH_IF_ELSE_MODULE),
        ("loop_edge", LOOP_EDGE_MODULE),
        ("branch_call", BRANCH_CALL_MODULE),
    ):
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
    flat = json_command(
        binary, "gc-run", str(originals["flat"]), str(metered["flat"]),
        "--export", "run", "--engine", "both",
    )
    branch_if = json_command(
        binary, "gc-run", str(originals["branch_if"]), str(metered["branch_if"]),
        "--export", "run", "--engine", "v8",
    )
    branch_if_else = json_command(
        binary, "gc-run", str(originals["branch_if_else"]),
        str(metered["branch_if_else"]),
        "--export", "run", "--engine", "v8",
    )
    loop_edge = json_command(
        binary, "gc-run", str(originals["loop_edge"]), str(metered["loop_edge"]),
        "--export", "run", "--engine", "v8",
    )
    branch_call = json_command(
        binary, "gc-run", str(originals["branch_call"]),
        str(metered["branch_call"]),
        "--export", "run", "--engine", "v8",
    )
    budget = json_command(
        binary, "gc-run", str(originals["branch_if"]), str(metered["branch_if"]),
        "--export", "run", "--engine", "v8", "--fuel", "1",
    )
    if None in (flat, branch_if, branch_if_else, loop_edge, branch_call, budget):
        return None
    return {
        "flat_original": sha256(originals["flat"]),
        "flat_metered": sha256(metered["flat"]),
        "branch_if_original": sha256(originals["branch_if"]),
        "branch_if_metered": sha256(metered["branch_if"]),
        "branch_if_else_original": sha256(originals["branch_if_else"]),
        "branch_if_else_metered": sha256(metered["branch_if_else"]),
        "loop_edge_original": sha256(originals["loop_edge"]),
        "loop_edge_metered": sha256(metered["loop_edge"]),
        "branch_call_original": sha256(originals["branch_call"]),
        "branch_call_metered": sha256(metered["branch_call"]),
        "flat": flat,
        "branch_if": branch_if,
        "branch_if_else": branch_if_else,
        "loop_edge": loop_edge,
        "branch_call": branch_call,
        "budget": budget,
    }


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
        default=str(ROOT / "docs/evidence/gc_phase_c6_baseline.txt"),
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
        for key, record_key in (
            ("flat_original", "fixture-flat-original-sha256"),
            ("flat_metered", "fixture-flat-instrumented-sha256"),
            ("branch_if_original", "fixture-branch-if-original-sha256"),
            ("branch_if_metered", "fixture-branch-if-instrumented-sha256"),
            ("branch_if_else_original", "fixture-branch-if-else-original-sha256"),
            ("branch_if_else_metered", "fixture-branch-if-else-instrumented-sha256"),
            ("loop_edge_original", "fixture-loop-edge-original-sha256"),
            ("loop_edge_metered", "fixture-loop-edge-instrumented-sha256"),
            ("branch_call_original", "fixture-branch-call-original-sha256"),
            ("branch_call_metered", "fixture-branch-call-instrumented-sha256"),
        ):
            if fixtures[key] != record.get(record_key):
                failures.append(f"{record_key} changed")
        flat = fixtures["flat"]
        if flat.get("schema_version") != "gc-run-report-v2":
            failures.append("flat report is not gc-run-report-v2")
        if flat.get("status") != "passed":
            failures.append("flat differential is not passed")
        if flat.get("shape") != "flat" or flat.get("shape_reason") != "straight-line":
            failures.append("flat shape or reason changed")
        if flat.get("expected_charge") != 2 or flat.get("bound") != 2:
            failures.append("flat expected charge or bound changed")
        if (found(flat, "v8").get("metered") or {}).get("charged") != "2":
            failures.append("flat v8 charge changed")
        branch_if = fixtures["branch_if"]
        if branch_if.get("status") != "passed":
            failures.append("branch-if differential is not passed")
        if branch_if.get("shape") != "branch-graph":
            failures.append("branch-if shape changed")
        if branch_if.get("shape_reason") != "acyclic-branches":
            failures.append("branch-if reason changed")
        if branch_if.get("bound_kind") != "branch-upper-bound":
            failures.append("branch-if bound kind changed")
        if (branch_if.get("reachable_body_count") != 1 or
                branch_if.get("reachable_site_count") != 1 or
                branch_if.get("call_edge_count") != 0 or
                branch_if.get("max_body_executions") != 1):
            failures.append("branch-if reachable counts changed")
        if branch_if.get("expected_charge") != 2 or branch_if.get("bound") != 2:
            failures.append("branch-if expected charge or bound changed")
        if (found(branch_if, "v8").get("metered") or {}).get("charged") != "2":
            failures.append("branch-if charge changed")
        branch_if_else = fixtures["branch_if_else"]
        if branch_if_else.get("shape") != "branch-graph":
            failures.append("branch-if-else shape changed")
        if branch_if_else.get("site_count") != 2:
            failures.append("branch-if-else site count changed")
        if branch_if_else.get("static_cost_total") != 4:
            failures.append("branch-if-else static total changed")
        if branch_if_else.get("expected_charge") != 2 or branch_if_else.get("bound") != 2:
            failures.append("branch-if-else expected charge or bound changed")
        if (found(branch_if_else, "v8").get("metered") or {}).get("charged") != "2":
            failures.append("branch-if-else charge changed")
        loop_edge = fixtures["loop_edge"]
        if loop_edge.get("shape") != "control-flow":
            failures.append("loop-edge shape changed")
        if loop_edge.get("shape_reason") != "loop-cycle":
            failures.append("loop-edge reason changed")
        if loop_edge.get("bound_kind") != "none" or loop_edge.get("bound") != 0:
            failures.append("loop-edge bound changed")
        if (loop_edge.get("reachable_body_count") != 0 or
                loop_edge.get("reachable_site_count") != 0):
            failures.append("loop-edge reachable counts changed")
        if (found(loop_edge, "v8").get("metered") or {}).get("charged") != "2":
            failures.append("loop-edge charge changed")
        branch_call = fixtures["branch_call"]
        if branch_call.get("shape") != "branch-graph":
            failures.append("branch-call shape changed")
        if (branch_call.get("reachable_body_count") != 2 or
                branch_call.get("reachable_site_count") != 2 or
                branch_call.get("call_edge_count") != 1 or
                branch_call.get("max_body_executions") != 1):
            failures.append("branch-call reachable counts changed")
        if branch_call.get("expected_charge") != 4 or branch_call.get("bound") != 4:
            failures.append("branch-call expected charge or bound changed")
        if (found(branch_call, "v8").get("metered") or {}).get("charged") != "4":
            failures.append("branch-call charge changed")
        budget = fixtures["budget"]
        if budget.get("status") != "expected-difference":
            failures.append("branch budget differential is not expected-difference")
        if found(budget, "v8").get("assessment") != "expected-difference":
            failures.append("branch budget assessment changed")
        if (found(budget, "v8").get("metered") or {}).get("charged") != "2":
            failures.append("branch budget charge changed")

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

    if record.get("contract") != "gc_phase_c6_test 162/162 cases passed":
        failures.append("contract record does not pin 162/162 cases")
    if record.get("external") != "wasm-tools validate 18/18 modules agreed":
        failures.append("external differential record is not 18/18")

    for failure in failures:
        print(f"gc-phase-c6-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c6-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"layout {layout_sha[:12]}..., "
        f"flat {fixtures['flat_metered'][:12]}..., "
        f"branch {fixtures['branch_if_original'][:12]}..., "
        f"loop {fixtures['loop_edge_original'][:12]}..., "
        f"call {fixtures['branch_call_original'][:12]}..., "
        f"wasm-tools {actual_version})"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
