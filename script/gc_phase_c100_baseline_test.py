"""Verify the frozen GC Phase B step-1 decoding baseline.

The baseline evidence records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests for all three GC
profiles, the real artifact sha256 and size, the contracts, and the
record lines for the v2 decoding verdict.

gc-restricted-2 / gc-cost-v2 are decode-only: probe.wasm decodes end to end
(36 GC instructions, 6 GC type entries) and the closed profiles still reject
it at offset 11. gc-restricted-1 / gc-cost-v1 and gc-restricted-0 /
gc-cost-v0 keep their digests and statuses.

Usage: python3 script/gc_phase_c100_baseline_test.py [--cli PATH]
       [--wasm-tools PATH] [--evidence PATH]
Exit: 0 all identity values match; 1 mismatch; 77 dependency missing.
"""
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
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
PROFILE_V2_SHA256 = "40463522ae46b06092f290ee74c4800bc8ac71da318a0aac99a2a4225044e98a"
COST_V2_SHA256 = "50a86cc61172ea84b37b9dd89c70f5928a5dc11787ffb3d1c6b7a58a75f06aa0"
V2_RULE_NAMES = [
    "struct.new", "struct.new_default", "struct.get", "struct.get_s",
    "struct.get_u", "struct.set", "array.new", "array.new_default",
    "array.new_fixed", "array.new_data", "array.new_elem", "array.get",
    "array.get_s", "array.get_u", "array.set", "array.len", "array.fill",
    "array.copy", "array.init_data", "array.init_elem", "ref.test",
    "ref.test null", "ref.cast", "ref.cast null",
]


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def source_digest():
    entries = []
    seen = {}
    for pattern in PATTERNS:
        for path in ROOT.glob(pattern):
            if path.is_file():
                rel = path.relative_to(ROOT).as_posix()
                if rel in seen:
                    continue
                seen[rel] = True
                entries.append((rel, hashlib.sha256(path.read_bytes()).hexdigest()))
    entries.sort()
    payload = "".join(f"{rel}\0{digest}\n" for rel, digest in entries)
    return len(entries), hashlib.sha256(payload.encode()).hexdigest()


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def json_command(cli, *argv):
    rc, out, _ = run(cli, *argv)
    if rc != 0 or not out.strip():
        return None
    try:
        return json.loads(out)
    except json.JSONDecodeError:
        return None


def cli_self_identity(cli):
    a = run(cli, "cost-table")
    b = run(cli, "spec")
    if a[0] != 0 or b[0] != 0:
        return None
    return hashlib.sha256(a[1].encode() + b[1].encode()).hexdigest()


def admit(cli, path, profile):
    return run(cli, "gc-admit", path, "--profile", profile, "--json")


def validate(wasm_tools, path):
    proc = subprocess.run(
        [str(wasm_tools), "validate", str(path)], capture_output=True, text=True,
        check=False,
    )
    return proc.returncode, proc.stderr


def read_evidence(path):
    record = {}
    for line in path.read_text().splitlines():
        if line.startswith("gate:"):
            continue
        if ":" in line:
            key, value = line.split(":", 1)
            record[key.strip()] = value.strip()
    return record


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    parser.add_argument(
        "--evidence", default=str(ROOT / "docs/evidence/gc_phase_c100_baseline.txt")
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
        failures.append(f"source file count: expected {record.get('source-files')}, got {files}")
    if digest != record.get("source-digest-sha256"):
        failures.append(f"source digest: expected {record.get('source-digest-sha256')}, got {digest}")

    self_identity = cli_self_identity(cli)
    if self_identity is None:
        failures.append("CLI self-identity could not be computed")
    elif self_identity != record.get("cli-self-identity-sha256"):
        failures.append("CLI self-identity sha256 does not match the baseline record")

    layout_sha = hashlib.sha256(LAYOUT_CANONICAL.encode()).hexdigest()
    if layout_sha != record.get("layout-v1-sha256"):
        failures.append(f"layout digest: expected {record.get('layout-v1-sha256')}, got {layout_sha}")

    v2 = json_command(cli, "gc-profile", "--profile", "gc-restricted-2", "--json")
    if v2 is None:
        failures.append("gc-restricted-2 profile could not be read")
    else:
        if v2.get("profile_sha256") != record.get("profile-v2-sha256"):
            failures.append("gc-restricted-2 profile sha256 mismatch")
        if v2.get("status") != "defined-decode":
            failures.append("gc-restricted-2 status is not defined-decode")
        if v2.get("cost_model") != "gc-cost-v2":
            failures.append("gc-restricted-2 cost model is not gc-cost-v2")
        if len(v2.get("supported_instructions", [])) != 24:
            failures.append("gc-restricted-2 supported instruction count changed")
        if len(v2.get("supported_types", [])) != 13:
            failures.append("gc-restricted-2 supported type count changed")

    cost_v2 = json_command(cli, "gc-cost", "--profile", "gc-restricted-2", "--json")
    if cost_v2 is None:
        failures.append("gc-cost-v2 model could not be read")
    else:
        if cost_v2.get("model_sha256") != record.get("cost-v2-sha256"):
            failures.append("gc-cost-v2 model sha256 mismatch")
        if cost_v2.get("status") != "defined-decode":
            failures.append("gc-cost-v2 status is not defined-decode")
        if cost_v2.get("defined_rules") != 24:
            failures.append("gc-cost-v2 rule count changed")
        if cost_v2.get("receipt_ready_rules") != 0:
            failures.append("gc-cost-v2 has a receipt-ready rule")
        names = [rule.get("name") for rule in cost_v2.get("rules", [])]
        if names != V2_RULE_NAMES:
            failures.append("gc-cost-v2 rule order changed")

    # Closed identities must not move.
    for profile, status in (("gc-restricted-0", "defined-unsupported"),
                            ("gc-restricted-1", "defined-analysis")):
        doc = json_command(cli, "gc-profile", "--profile", profile, "--json")
        if doc is None:
            failures.append(f"{profile} profile could not be read")
        elif doc.get("status") != status:
            failures.append(f"{profile} status changed")

    if sha256(PROBE) != PROBE_SHA256:
        failures.append("probe sha256 changed")
    if PROBE.stat().st_size != PROBE_SIZE:
        failures.append("probe size changed")
    verdict, detail = validate(wasm_tools, PROBE)
    if verdict != 0:
        failures.append(f"probe: wasm-tools rejected ({detail.strip()[:100]})")
    for profile in ("gc-restricted-0", "gc-restricted-1"):
        rc, out, err = admit(cli, PROBE, profile)
        if rc != 3:
            failures.append(f"probe {profile} admit exit changed ({rc})")
            continue
        try:
            doc = json.loads(out)
        except json.JSONDecodeError:
            failures.append(f"probe {profile} admit JSON unreadable")
            continue
        if (doc.get("status") != "rejected" or doc.get("code") != "LF-E002"
                or doc.get("feature") != "GC (array type)" or doc.get("offset") != 11):
            failures.append(f"probe {profile} rejection boundary changed")
    rc, out, err = admit(cli, PROBE, "gc-restricted-2")
    if rc != 0:
        failures.append(f"probe gc-restricted-2 admit exit changed ({rc})")
    else:
        try:
            doc = json.loads(out)
        except json.JSONDecodeError:
            failures.append("probe gc-restricted-2 admit JSON unreadable")
        else:
            if doc.get("status") != "accepted-decode":
                failures.append("probe gc-restricted-2 status is not accepted-decode")
            if "decoded 36 GC instruction(s) and 6 GC type entr" not in doc.get("reason", ""):
                failures.append("probe gc-restricted-2 decode counts changed")

    # Contract line and record lines.
    contract = record.get("contract", "")
    if contract != "gc_phase_c100_test 68/68 cases passed":
        failures.append(f"contract line changed: {contract!r}")
    external = record.get("external", "")
    if external != "wasm-tools validate 8/10 modules agreed":
        failures.append(f"external line changed: {external!r}")
    if not record.get("real-artifact"):
        failures.append("real-artifact record line missing")
    if not record.get("v2-decode"):
        failures.append("v2-decode record line missing")
    malformed = record.get("malformed-probes", "")
    for marker in ("badidx LF-E001 type index out of range at 23",
                   "badsuper LF-E001 supertype must precede the subtype at 13"):
        if marker not in malformed:
            failures.append(f"malformed-probes is missing {marker!r}")

    if failures:
        print(f"gc-phase-c100-baseline: {len(failures)} failure(s)")
        for item in failures:
            print(f"  FAIL {item}")
        return 1
    print(f"gc-phase-c100-baseline: ok ({files} files, digest {digest[:12]}..., "
          f"contract 68/68, external 8/10, profile {PROFILE_V2_SHA256[:12]}..., "
          f"cost {COST_V2_SHA256[:12]}...)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
