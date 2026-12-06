#!/usr/bin/env python3
"""Verify the frozen GC C5 call-graph baseline identity.

The baseline evidence file records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, the flat, direct-call
and shared-callee fixture digests, the observed shape/count/charge values and
the toolchain versions. This script recomputes each value from the current
tree and compares it with the record. Native executable hashes and the
per-run `run_sha256` (engine versions participate in it) are not conditions.
A mismatch means the baseline is stale and must be re-frozen, not silently
reused.

Usage: python3 script/gc_phase_c5_baseline_test.py [--cli PATH]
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


FLAT_MODULE = module_multi(
    [bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B])], 0
)
CALL_MODULE = module_multi(
    [
        bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A, 0x10, 0x01,
               0x1A, 0x41, 0x00, 0x0B]),
        bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B]),
    ],
    0,
)
SHARED_MODULE = module_multi(
    [
        bytes([0x00, 0x10, 0x01, 0x1A, 0x10, 0x02, 0x1A, 0x41, 0x00, 0x0B]),
        bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A, 0x10, 0x03,
               0x1A, 0x41, 0x00, 0x0B]),
        bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A, 0x10, 0x03,
               0x1A, 0x41, 0x00, 0x0B]),
        bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B]),
    ],
    0,
)
CONTROL_MODULE = module_multi(
    [bytes([0x00, 0x41, 0x01, 0x04, 0x40, 0xD0, 0x70, 0xFB, 0x14, 0x70,
            0x1A, 0x0B, 0x41, 0x00, 0x0B])],
    0,
)


def run_fixtures(binary):
    work = Path(tempfile.mkdtemp(prefix="lf_gc_c5_baseline_"))
    originals = {}
    metered = {}
    for fixture, payload in (
        ("flat", FLAT_MODULE),
        ("call", CALL_MODULE),
        ("shared", SHARED_MODULE),
        ("control", CONTROL_MODULE),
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
    call = json_command(
        binary, "gc-run", str(originals["call"]), str(metered["call"]),
        "--export", "run", "--engine", "v8",
    )
    shared = json_command(
        binary, "gc-run", str(originals["shared"]), str(metered["shared"]),
        "--export", "run", "--engine", "v8",
    )
    budget = json_command(
        binary, "gc-run", str(originals["flat"]), str(metered["flat"]),
        "--export", "run", "--engine", "v8", "--fuel", "1",
    )
    control = json_command(
        binary, "gc-run", str(originals["control"]), str(metered["control"]),
        "--export", "run", "--engine", "v8",
    )
    if None in (flat, call, shared, budget, control):
        return None
    return {
        "flat_original": sha256(originals["flat"]),
        "flat_metered": sha256(metered["flat"]),
        "call_original": sha256(originals["call"]),
        "call_metered": sha256(metered["call"]),
        "shared_original": sha256(originals["shared"]),
        "shared_metered": sha256(metered["shared"]),
        "flat": flat,
        "call": call,
        "shared": shared,
        "budget": budget,
        "control": control,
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
        default=str(ROOT / "docs/evidence/gc_phase_c5_baseline.txt"),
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
            ("call_original", "fixture-call-original-sha256"),
            ("call_metered", "fixture-call-instrumented-sha256"),
            ("shared_original", "fixture-shared-original-sha256"),
            ("shared_metered", "fixture-shared-instrumented-sha256"),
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
        if (flat.get("reachable_body_count") != 1 or
                flat.get("reachable_site_count") != 1 or
                flat.get("call_edge_count") != 0 or
                flat.get("max_body_executions") != 1):
            failures.append("flat reachable counts changed")
        if flat.get("expected_charge") != 2 or flat.get("bound") != 2:
            failures.append("flat expected charge or bound changed")
        v8 = found(flat, "v8")
        if (v8.get("metered") or {}).get("charged") != "2":
            failures.append("flat v8 charge changed")
        wasm5 = found(flat, "wasm5")
        if (wasm5.get("comparable") or {}).get("ledger") is not False:
            failures.append("wasm5 ledger comparability changed")
        call = fixtures["call"]
        if call.get("status") != "passed":
            failures.append("call differential is not passed")
        if call.get("shape") != "call-graph" or call.get("shape_reason") != "acyclic-calls":
            failures.append("call-graph shape or reason changed")
        if (call.get("reachable_body_count") != 2 or
                call.get("reachable_site_count") != 2 or
                call.get("call_edge_count") != 1 or
                call.get("max_body_executions") != 1):
            failures.append("call-graph reachable counts changed")
        if call.get("expected_charge") != 4 or call.get("bound") != 4:
            failures.append("call-graph expected charge or bound changed")
        if (call.get("bound_kind") != "reachable-call-cost"):
            failures.append("call-graph bound kind changed")
        if (found(call, "v8").get("metered") or {}).get("charged") != "4":
            failures.append("call-graph charge changed")
        shared = fixtures["shared"]
        if shared.get("shape") != "call-graph":
            failures.append("shared-callee shape changed")
        if (shared.get("reachable_body_count") != 4 or
                shared.get("reachable_site_count") != 3 or
                shared.get("call_edge_count") != 4 or
                shared.get("max_body_executions") != 2):
            failures.append("shared-callee reachable counts changed")
        if shared.get("expected_charge") != 8 or shared.get("bound") != 8:
            failures.append("shared-callee expected charge or bound changed")
        if (found(shared, "v8").get("metered") or {}).get("charged") != "8":
            failures.append("shared-callee charge changed")
        budget = fixtures["budget"]
        if budget.get("status") != "expected-difference":
            failures.append("budget differential is not expected-difference")
        if found(budget, "v8").get("assessment") != "expected-difference":
            failures.append("budget assessment changed")
        control = fixtures["control"]
        if control.get("shape") != "control-flow" or control.get("shape_reason") != "control-opcode":
            failures.append("control-flow shape or reason changed")
        if control.get("bound_kind") != "none" or control.get("bound") != 0:
            failures.append("control-flow bound changed")
        if control.get("status") != "passed":
            failures.append("control-flow differential is not passed")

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

    if record.get("contract") != "gc_phase_c5_test 134/134 cases passed":
        failures.append("contract record does not pin 134/134 cases")
    if record.get("external") != "wasm-tools validate 16/16 modules agreed":
        failures.append("external differential record is not 16/16")

    for failure in failures:
        print(f"gc-phase-c5-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c5-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"layout {layout_sha[:12]}..., "
        f"flat {fixtures['flat_metered'][:12]}..., "
        f"call {fixtures['call_original'][:12]}..., "
        f"shared {fixtures['shared_original'][:12]}..., "
        f"wasm-tools {actual_version})"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
