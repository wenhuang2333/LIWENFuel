#!/usr/bin/env python3
"""Verify the frozen GC C4 runtime differential baseline identity.

The baseline evidence file records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, the flat and cast
fixture digests, the observed differential values, and the toolchain
versions. This script recomputes each value from the current tree and compares
it with the record. Native executable hashes and the per-run
`run_sha256` (engine versions participate in it) are not conditions. A
mismatch means the baseline is stale and must be re-frozen, not silently
reused.

Usage: python3 script/gc_phase_c4_baseline_test.py [--cli PATH]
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


def fixture_module(body):
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


FLAT_BODY = bytes([0x00, 0xD0, 0x70, 0xFB, 0x14, 0x70, 0x0B])
CAST_BODY = bytes([0x00, 0xD0, 0x70, 0xFB, 0x16, 0x70, 0xD1, 0x0B])


def found(doc, engine):
    for item in doc.get("engines", []):
        if item.get("engine") == engine:
            return item
    return {}


def run_fixtures(binary):
    work = Path(tempfile.mkdtemp(prefix="lf_gc_c4_baseline_"))
    flat = work / "flat.wasm"
    flat.write_bytes(fixture_module(FLAT_BODY))
    flat_metered = work / "flat.metered.wasm"
    proc = subprocess.run(
        [binary, "gc-instrument", str(flat), "-o", str(flat_metered)],
        capture_output=True, text=True, check=False,
    )
    if proc.returncode != 0:
        return None
    cast = work / "cast.wasm"
    cast.write_bytes(fixture_module(CAST_BODY))
    cast_metered = work / "cast.metered.wasm"
    proc = subprocess.run(
        [binary, "gc-instrument", str(cast), "-o", str(cast_metered)],
        capture_output=True, text=True, check=False,
    )
    if proc.returncode != 0:
        return None
    both = json_command(
        binary, "gc-run", str(flat), str(flat_metered), "--export", "run",
        "--engine", "both",
    )
    trap = json_command(
        binary, "gc-run", str(cast), str(cast_metered), "--export", "run",
        "--engine", "v8",
    )
    budget = json_command(
        binary, "gc-run", str(flat), str(flat_metered), "--export", "run",
        "--engine", "v8", "--fuel", "1",
    )
    if both is None or trap is None or budget is None:
        return None
    return {
        "flat_original": sha256(flat),
        "flat_metered": sha256(flat_metered),
        "cast_original": sha256(cast),
        "both": both,
        "trap": trap,
        "budget": budget,
    }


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
        default=str(ROOT / "docs/evidence/gc_phase_c4_baseline.txt"),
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
        if fixtures["flat_original"] != record.get("fixture-original-sha256"):
            failures.append("flat fixture original digest changed")
        if fixtures["flat_metered"] != record.get("fixture-instrumented-sha256"):
            failures.append("flat fixture instrumented digest changed")
        if fixtures["cast_original"] != record.get("fixture-cast-original-sha256"):
            failures.append("cast fixture original digest changed")
        both = fixtures["both"]
        if both.get("status") != "passed":
            failures.append("flat differential is not passed")
        if both.get("shape") != "flat":
            failures.append("flat shape changed")
        if both.get("site_count") != 1 or both.get("static_cost_total") != 2:
            failures.append("flat site or static cost changed")
        if both.get("expected_charge") != 2 or both.get("bound") != 2:
            failures.append("flat expected charge or bound changed")
        if both.get("bound_kind") != "static-cost-total":
            failures.append("flat bound kind changed")
        if both.get("instrument_check") != "verified":
            failures.append("the differential did not bind the instrument check")
        if both.get("erased_bytes_equal") is not True:
            failures.append("the differential did not confirm byte-exact erasure")
        v8 = found(both, "v8")
        if v8.get("assessment") != "passed":
            failures.append("flat v8 assessment is not passed")
        if (v8.get("metered") or {}).get("charged") != "2":
            failures.append("flat v8 charge changed")
        if (v8.get("metered") or {}).get("class") != "completed":
            failures.append("flat v8 metered class changed")
        wasm5 = found(both, "wasm5")
        if wasm5.get("assessment") != "passed":
            failures.append("flat wasm5 assessment is not passed")
        if (wasm5.get("comparable") or {}).get("ledger") is not False:
            failures.append("wasm5 ledger comparability changed")
        trap = fixtures["trap"]
        trap_v8 = found(trap, "v8")
        if trap.get("status") != "passed":
            failures.append("cast trap differential is not passed")
        if (trap_v8.get("metered") or {}).get("class") != "guest_trap":
            failures.append("cast trap class changed")
        if trap_v8.get("precharge_on_trap") is not True:
            failures.append("cast trap precharge flag changed")
        if (trap_v8.get("metered") or {}).get("charged") != "2":
            failures.append("cast trap charge changed")
        budget = fixtures["budget"]
        if budget.get("status") != "expected-difference":
            failures.append("budget differential is not expected-difference")
        if found(budget, "v8").get("assessment") != "expected-difference":
            failures.append("budget assessment changed")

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

    if record.get("contract") != "gc_phase_c4_test 106/106 cases passed":
        failures.append("contract record does not pin 106/106 cases")
    if record.get("external") != "wasm-tools validate 10/10 modules agreed":
        failures.append("external differential record is not 10/10")

    for failure in failures:
        print(f"gc-phase-c4-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c4-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"layout {layout_sha[:12]}..., "
        f"flat {fixtures['flat_metered'][:12]}..., "
        f"cast {fixtures['cast_original'][:12]}..., "
        f"wasm-tools {actual_version})"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
