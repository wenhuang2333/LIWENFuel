"""Verify the frozen GC C99 real-artifact boundary baseline.

The baseline evidence records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, the real artifact
sha256 and size, the four synthetic negative fixture digests, the supported
ref.test positive original/instrumented digests, the observation counts
(22 types: 4 array / 2 struct / 16 func; 17 bodies / 36 GC instructions over
nine subopcodes), the external differential and the toolchain versions.

C99 records that the real MoonBit wasm-gc artifact stays rejected with
LF-E002 before analysis under both admission profiles; the synthetic
negatives pin the unsupported decode boundaries (array type, struct type,
typed-reference parameter, ref.i31); the supported ref.test null subset stays
admitted, instrumentable and runnable. No product code changes: the source
change is the two contract scripts.

This script recomputes each value from the current tree and compares it with
the record. Native executable hashes are not conditions. A mismatch means the
baseline is stale and must be re-frozen, not silently reused.

Usage: python3 script/gc_phase_c99_baseline_test.py [--cli PATH]
       [--wasm-tools PATH] [--evidence PATH]
Exit: 0 all identity values match; 1 mismatch; 77 dependency missing.
"""

import argparse
import hashlib
import json
import os
import runpy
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

PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
PROBE_SIZE = 4053
PROFILE_V0_SHA256 = "e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd"
PROFILE_V1_SHA256 = "14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc"

INVENTORY_NAMES = {
    "array.set": 16,
    "array.get_u": 6,
    "struct.get": 4,
    "array.new": 3,
    "array.get": 2,
    "struct.new": 2,
    "array.len": 1,
    "array.new_data": 1,
    "array.new_fixed": 1,
}

# Synthetic negative originals pinned by name; the payloads come from the
# contract script so the two cannot silently diverge.
SYNTHETIC_HASHES = {
    "gc-type-array": "5fb5fdbfcf0f66a111f56262bcf7683844a8b66f83d73619e8aa8a75df68886a",
    "gc-type-struct": "212c15786de4ceea0f9ef75e611c7278e8e24bb38cd81ceeee4c70c646a8c560",
    "gc-refparam": "ee3ff64ce407f7c4c3e6acf649278ca39ba627fa0065b448089a534afcd6512e",
    "gc-instr-ref-i31": "21365f3db811cb27dd3f9659c4824501e2f5b148b43f5fb5e8d381e73ec2492d",
}
POS_NAME = "pos-ref-test"
POS_ORIGINAL_SHA256 = "9ca1d7f079c899b1f9aec574c5dcdb168cb0666a3c8e9c7caaa1f1d13f8d727e"
POS_METERED_SHA256 = "4662bfed5fa04f45c4bc4d83e15d182ae3dc357ae4aedac3375fc9f45b14d997"
EXPECTED_FEATURES = {
    "gc-type-array": "GC (array type)",
    "gc-type-struct": "GC (struct type)",
    "gc-refparam": "GC (ref type)",
    "gc-instr-ref-i31": "GC ref.i31",
}
EXPECTED_OFFSETS = {
    "gc-type-array": "at byte 0xb",
    "gc-type-struct": "at byte 0xb",
    "gc-refparam": "at byte 0x10",
    "gc-instr-ref-i31": "at byte 0x23",
}


def sha256_bytes(payload):
    return hashlib.sha256(payload).hexdigest()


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


def admit(binary, path, profile):
    proc = subprocess.run(
        [binary, "gc-admit", str(path), "--profile", profile, "--json"],
        capture_output=True, text=True, check=False,
    )
    try:
        return proc.returncode, json.loads(proc.stdout), proc.stderr
    except json.JSONDecodeError:
        return proc.returncode, None, proc.stderr


def validate(wasm_tools, path):
    proc = subprocess.run(
        [wasm_tools, "validate", str(path)], capture_output=True, text=True,
        check=False,
    )
    return proc.returncode, proc.stderr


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
        default=str(ROOT / "docs/evidence/gc_phase_c99_baseline.txt"),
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

    # 1. The real artifact: identity pinned, valid WebAssembly, rejected by
    #    both admission profiles at the first GC type form.
    if sha256(PROBE) != record.get("fixture-probe-original-sha256"):
        failures.append("fixture-probe-original-sha256 changed")
    if PROBE.stat().st_size != int(record.get("fixture-probe-size", "-1")):
        failures.append("fixture-probe-size changed")
    verdict, detail = validate(wasm_tools, PROBE)
    accepted_external = 1 if verdict == 0 else 0
    if verdict != 0:
        failures.append(f"probe: wasm-tools rejected ({detail.strip()[:100]})")
    for profile, profile_sha in (
        ("gc-restricted-0", PROFILE_V0_SHA256),
        ("gc-restricted-1", PROFILE_V1_SHA256),
    ):
        rc, doc, err = admit(cli, PROBE, profile)
        if rc != 3:
            failures.append(f"probe {profile} admit exit changed ({rc})")
        if doc is None:
            failures.append(f"probe {profile} admit JSON unreadable")
            continue
        if doc.get("status") != "rejected" or doc.get("code") != "LF-E002":
            failures.append(f"probe {profile} verdict changed")
        if doc.get("feature") != "GC (array type)" or doc.get("offset") != 11:
            failures.append(f"probe {profile} feature or offset changed")
        if doc.get("module_sha256") != PROBE_SHA256:
            failures.append(f"probe {profile} module sha256 changed")
        if doc.get("profile_sha256") != profile_sha:
            failures.append(f"probe {profile} profile sha256 changed")

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c99_baseline_"))
    target = work / "probe.metered.wasm"
    proc = subprocess.run(
        [cli, "gc-instrument", str(PROBE), "--profile", "gc-restricted-1",
         "-o", str(target)],
        capture_output=True, text=True, check=False,
    )
    if proc.returncode != 2:
        failures.append(f"probe gc-instrument exit changed ({proc.returncode})")
    combined = (proc.stdout + proc.stderr)
    if not (
        "LF-E002" in combined and "GC (array type)" in combined
        and "at byte 0xb" in combined
    ):
        failures.append("probe gc-instrument diagnostic changed")
    if target.exists():
        failures.append("probe gc-instrument wrote an output file")

    proc = subprocess.run(
        [cli, "gc-run", str(PROBE), str(PROBE), "--export", "run", "--json"],
        capture_output=True, text=True, check=False,
    )
    if proc.returncode != 2 or not (
        "LF-E002" in proc.stdout + proc.stderr
        and "GC (array type)" in proc.stdout + proc.stderr
    ):
        failures.append("probe gc-run verdict changed")

    graph = json_command(cli, "gc-type-graph", str(PROBE))
    if graph is None:
        failures.append("probe gc-type-graph could not be read")
    else:
        if graph.get("status") != "parsed-unsupported":
            failures.append("probe type-graph status changed")
        if graph.get("first_gc_offset") != 11:
            failures.append("probe type-graph first offset changed")
        types = graph.get("types", [])
        kinds = {}
        for item in types:
            kinds[item.get("kind")] = kinds.get(item.get("kind"), 0) + 1
        if len(types) != 22 or kinds != {"array": 4, "struct": 2, "func": 16}:
            failures.append(
                f"probe type-graph counts changed ({len(types)} {kinds})"
            )
        if not all(item.get("rec_group") is None for item in types):
            failures.append("probe type-graph rec group changed")

    inventory = json_command(
        cli, "gc-inventory", str(PROBE), "--profile", "gc-restricted-0")
    if inventory is None:
        failures.append("probe gc-inventory could not be read")
    else:
        if inventory.get("status") != "observed-unsupported":
            failures.append("probe inventory status changed")
        if inventory.get("body_count") != 17:
            failures.append("probe inventory body count changed")
        if inventory.get("instruction_count") != 36:
            failures.append("probe inventory instruction count changed")
        names = {}
        for item in inventory.get("instructions", []):
            names[item.get("name")] = names.get(item.get("name"), 0) + 1
        if names != INVENTORY_NAMES:
            failures.append(f"probe inventory subopcode counts changed ({names})")

    # 2. The synthetic negatives: payloads from the contract, digests pinned,
    #    valid modules rejected at the pinned byte with no output.
    contract = runpy.run_path(
        str(ROOT / "script/gc_phase_c99_test.py"), run_name="not_main")
    synthetic = contract["SYNTHETIC"]
    for fixture, payload, feature, position in synthetic:
        if sha256_bytes(payload) != SYNTHETIC_HASHES[fixture]:
            failures.append(f"fixture-{fixture} payload digest changed")
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        verdict, detail = validate(wasm_tools, original)
        if verdict == 0:
            accepted_external += 1
        else:
            failures.append(
                f"{fixture}: wasm-tools rejected ({detail.strip()[:100]})")
        rc, doc, err = admit(cli, original, "gc-restricted-1")
        if rc != 3:
            failures.append(f"{fixture} admit exit changed ({rc})")
        if doc is None:
            failures.append(f"{fixture} admit JSON unreadable")
        else:
            if doc.get("feature") != feature:
                failures.append(f"{fixture} feature changed")
            if position != f"at byte 0x{int(doc.get('offset')):x}":
                failures.append(f"{fixture} offset changed")
        target = work / f"{fixture}.metered.wasm"
        proc = subprocess.run(
            [cli, "gc-instrument", str(original), "-o", str(target)],
            capture_output=True, text=True, check=False,
        )
        if proc.returncode != 2:
            failures.append(f"{fixture} gc-instrument exit changed ({proc.returncode})")
        combined = proc.stdout + proc.stderr
        if not (
            "LF-E002" in combined and feature in combined and position in combined
        ):
            failures.append(f"{fixture} diagnostic changed")
        if target.exists():
            failures.append(f"{fixture} gc-instrument wrote an output file")

    # 3. The supported positive: pinned originals, deterministic instrumented
    #    digest, flat static cost 2, and a passing v8 differential.
    pos_name, pos_payload = contract["POSITIVE"]
    original = work / f"{pos_name}.wasm"
    original.write_bytes(pos_payload)
    if sha256_bytes(pos_payload) != record.get(
        "fixture-pos-ref-test-original-sha256"
    ):
        failures.append("fixture-pos-ref-test-original-sha256 changed")
    verdict, detail = validate(wasm_tools, original)
    if verdict == 0:
        accepted_external += 1
    else:
        failures.append(
            f"{pos_name}: wasm-tools rejected ({detail.strip()[:100]})")
    target = work / f"{pos_name}.metered.wasm"
    proc = subprocess.run(
        [cli, "gc-instrument", str(original), "--profile", "gc-restricted-1",
         "-o", str(target)],
        capture_output=True, text=True, check=False,
    )
    if proc.returncode != 0 or not target.exists():
        failures.append(f"{pos_name} did not instrument")
    else:
        if sha256(target) != record.get(
            "fixture-pos-ref-test-instrumented-sha256"
        ):
            failures.append("fixture-pos-ref-test-instrumented-sha256 changed")
        verdict, detail = validate(wasm_tools, target)
        if verdict == 0:
            accepted_external += 1
        else:
            failures.append(
                f"{pos_name} instrumented: wasm-tools rejected "
                f"({detail.strip()[:100]})")
        report = json_command(
            cli, "gc-run", str(original), str(target), "--export", "run",
            "--engine", "v8")
        if report is None:
            failures.append(f"{pos_name} gc-run report could not be read")
        else:
            if report.get("shape") != "flat" or report.get("shape_reason") != "straight-line":
                failures.append(f"{pos_name} shape changed")
            if report.get("status") != "passed":
                failures.append(f"{pos_name} run status changed")
            if (
                report.get("static_cost_total") != 2
                or report.get("expected_charge") != 2
                or report.get("bound") != 2
                or report.get("bound_kind") != "static-cost-total"
            ):
                failures.append(f"{pos_name} static cost changed")
            if report.get("site_count") != 1 or report.get("reachable_body_count") != 1:
                failures.append(f"{pos_name} site or body counts changed")
            v8 = next(
                (e for e in report.get("engines", []) if e.get("engine") == "v8"),
                {},
            )
            if v8.get("assessment") != "passed":
                failures.append(f"{pos_name} v8 assessment changed")
            if v8.get("metered", {}).get("charged") != "2":
                failures.append(f"{pos_name} v8 charge changed")

    if accepted_external != 1 + len(SYNTHETIC_HASHES) + 1 + 1:
        failures.append(
            "external differential is incomplete "
            f"({accepted_external}/{1 + len(SYNTHETIC_HASHES) + 2})"
        )
    if record.get("external") != (
        f"wasm-tools validate {accepted_external}/"
        f"{1 + len(SYNTHETIC_HASHES) + 2} modules agreed"
    ):
        failures.append(
            "external differential record does not match the measured counts "
            f"({accepted_external}/{1 + len(SYNTHETIC_HASHES) + 2})"
        )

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

    if record.get("contract") != "gc_phase_c99_test 100/100 cases passed":
        failures.append("contract record does not pin 100/100 cases")
    pre = record.get("differential-pre", "")
    if "100/100" not in pre or "99117e5" not in pre:
        failures.append("differential-pre record does not pin 100/100 at 99117e5")
    real = record.get("real-artifact", "")
    if "GC (array type)" not in real or "offset 11" not in real:
        failures.append("real-artifact record does not pin the array rejection")
    synthetic_line = record.get("synthetic-negatives", "")
    if "gc-type-array" not in synthetic_line or "gc-instr-ref-i31" not in synthetic_line:
        failures.append("synthetic-negatives record is incomplete")
    positive = record.get("positive-control", "")
    if "static 2" not in positive:
        failures.append("positive-control record does not pin static cost 2")

    for failure in failures:
        print(f"gc-phase-c99-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c99-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"contract 100/100, external {accepted_external}/"
        f"{1 + len(SYNTHETIC_HASHES) + 2}, "
        f"probe {PROBE_SHA256[:12]}..., "
        f"{6} fixture hashes pinned)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
