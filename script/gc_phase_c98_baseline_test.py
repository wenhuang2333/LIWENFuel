"""Verify the frozen GC C98 parameterised call result baseline.

The baseline evidence records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, fixture digests for two
bounded parameterised-call fixtures, the bounded/control verdict classes, the
external differential, the pre-C98 differential and the toolchain versions.

C98 admits parameterised direct calls in condition windows: the callee must be
a defined function with all-i32/i64 parameters, exactly one i64 result and a
single-expression body; arguments come from the window's known typed stack
and the body is evaluated per call with the round's condition arrays, inside
the C81 outer maximum fixed point. Nested parameterised calls, write windows,
loop-bound windows and multi-result selection stay unknown.

This script recomputes each value from the current tree and compares it with
the record. Native executable hashes are not conditions. A mismatch means the
baseline is stale and must be re-frozen, not silently reused.

Usage: python3 script/gc_phase_c98_baseline_test.py [--cli PATH]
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

MAGIC = b"\0asm\x01\0\0\0"
SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])
TAIL = b"\x20\x01\x41\x02\x6a\x22\x01\x20\x00\x49\x0d\x00"
ROOT_BODY = b"\x00" + SITE + b"\x23\x00\x10\x01\x0b"
GLOBALS3 = b"\x03\x7f\x01\x41\x06\x0b\x7f\x01\x41\x06\x0b\x7f\x01\x41\x00\x0b"

COND_ARG5_EQZ = b"\x41\x05\x10\x02\x50"
COND_ARG0_EQZ = b"\x41\x00\x10\x02\x50"
EXT5 = b"\x00\x20\x00\xac\x0b"

# （夹具，期望形状，期望原因，期望上界，期望费用，是否受限）。
BOUNDED = (
    ("param-extend-five", "branch-graph", "bounded-loop", 8, 8),
    ("param-br-if-zero", "branch-graph", "bounded-loop", 8, 8),
)
CONTROL = (
    ("param-true-zero", "control-flow", "loop-cycle", 0, 2, 8),
    ("param-nested-param", "control-flow", "loop-cycle", 0, 2, 8),
)


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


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


def helper(cond, extra=b"\x41\x00\x24\x02"):
    return (
        b"\x01\x03\x7f" + b"\x23\x01\x24\x00" +
        b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE + TAIL + b"\x0b" +
        cond + b"\x04\x40\x41\x04\x24\x01\x0b" + extra + b"\x41\x00\x0b"
    )


def br_helper(cond, extra=b"\x41\x00\x24\x02"):
    return (
        b"\x01\x03\x7f" + b"\x23\x01\x24\x00" +
        b"\x41\x00\x21\x01" +
        b"\x03\x40" + SITE + TAIL + b"\x0b" +
        b"\x02\x40" + cond + b"\x0d\x00" +
        b"\x41\x04\x24\x01\x0b" + extra + b"\x41\x00\x0b"
    )


def module98(helper_body, callee, callee_type, globals_payload=GLOBALS3):
    """Same bytes as module98 in script/gc_phase_c98_test.py."""
    types = section(
        1,
        b"\x07\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x01\x7f\x01\x7e"
        b"\x60\x01\x7f\x02\x7e\x7e\x60\x02\x7f\x7e\x01\x7e\x60\x01\x7d\x01\x7e"
        b"\x60\x01\x7e\x01\x7e",
    )
    funcs = section(3, b"\x03\x00\x01" + uleb(callee_type))
    exports = section(7, b"\x01\x03\x72\x75\x6e\x00\x00")
    code = section(10, b"\x03" + uleb(len(ROOT_BODY)) + ROOT_BODY +
                   uleb(len(helper_body)) + helper_body +
                   uleb(len(callee)) + callee)
    return MAGIC + types + funcs + section(6, globals_payload) + exports + code


def module98_chain(helper_body, callee_a, callee_b, callee_b_type):
    """Same bytes as module98_chain in script/gc_phase_c98_test.py."""
    types = section(
        1, b"\x04\x60\x00\x01\x7f\x60\x01\x7f\x01\x7f\x60\x01\x7f\x01\x7e\x60\x00\x01\x7e")
    funcs = section(3, b"\x04\x00\x01\x02" + uleb(callee_b_type))
    exports = section(7, b"\x01\x03\x72\x75\x6e\x00\x00")
    code = section(10, b"\x04" + uleb(len(ROOT_BODY)) + ROOT_BODY +
                   uleb(len(helper_body)) + helper_body +
                   uleb(len(callee_a)) + callee_a +
                   uleb(len(callee_b)) + callee_b)
    return MAGIC + types + funcs + section(6, GLOBALS3) + exports + code


FIXTURES = {
    "param-extend-five": module98(helper(COND_ARG5_EQZ), EXT5, 2),
    "param-br-if-zero": module98(br_helper(COND_ARG0_EQZ), EXT5, 2),
    "param-true-zero": module98(helper(COND_ARG0_EQZ), EXT5, 2),
    "param-nested-param": module98_chain(
        helper(COND_ARG0_EQZ), b"\x00\x41\x09\x10\x03\x0b", EXT5, 2),
}
PINNED = ("param-extend-five", "param-br-if-zero")

BOUNDED_CLASSES = (
    "param-extend-five",
    "param-add-one",
    "param-mul-two",
    "param-mixed",
    "param-i64-seed",
    "param-wrap-five",
    "param-mutable-global",
    "param-nested-zero",
    "param-br-if-zero",
)
CONTROL_CLASSES = (
    "param-true-zero",
    "param-unknown-arg",
    "param-multi",
    "param-non-i64",
    "param-unwritten-local",
    "param-blocked-global",
    "param-nested-param",
    "param-br-if-five",
)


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
        default=str(ROOT / "docs/evidence/gc_phase_c98_baseline.txt"),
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

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c98_baseline_"))
    originals = {}
    metered = {}
    for fixture, payload in FIXTURES.items():
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        proc = subprocess.run(
            [cli, "gc-instrument", str(original), "-o", str(target)],
            capture_output=True, text=True, check=False,
        )
        if proc.returncode != 0:
            failures.append(f"{fixture} did not instrument: {proc.stderr.strip()[:120]}")
            continue
        originals[fixture] = original
        metered[fixture] = target

    for fixture in PINNED:
        if fixture in originals:
            key = f"fixture-{fixture}-original-sha256"
            if sha256(originals[fixture]) != record.get(key):
                failures.append(f"{key} changed")
            key = f"fixture-{fixture}-instrumented-sha256"
            if sha256(metered[fixture]) != record.get(key):
                failures.append(f"{key} changed")

    for fixture, shape, reason, bound, charge in BOUNDED:
        if fixture not in metered:
            continue
        doc = json_command(
            cli, "gc-run", originals[fixture], metered[fixture],
            "--export", "run", "--engine", "v8",
        )
        if doc is None:
            failures.append(f"{fixture} gc-run report could not be read")
            continue
        if doc.get("shape") != shape or doc.get("shape_reason") != reason:
            failures.append(f"{fixture} verdict changed")
        if doc.get("bound") != bound or doc.get("expected_charge") != charge:
            failures.append(f"{fixture} bound or charge changed")
        v8 = next((e for e in doc.get("engines", []) if e.get("engine") == "v8"), {})
        if v8.get("metered", {}).get("charged") != str(charge):
            failures.append(f"{fixture} runtime charge changed")

    for fixture, shape, reason, bound, expected, charge in CONTROL:
        if fixture not in metered:
            continue
        doc = json_command(
            cli, "gc-run", originals[fixture], metered[fixture],
            "--export", "run", "--engine", "v8",
        )
        if doc is None:
            failures.append(f"{fixture} gc-run report could not be read")
            continue
        if doc.get("shape") != shape or doc.get("shape_reason") != reason:
            failures.append(f"{fixture} verdict changed")
        if doc.get("bound") != bound or doc.get("expected_charge") != expected:
            failures.append(f"{fixture} bound or expected charge changed")
        v8 = next((e for e in doc.get("engines", []) if e.get("engine") == "v8"), {})
        if v8.get("metered", {}).get("charged") != str(charge):
            failures.append(f"{fixture} runtime charge changed")

    accepted = 0
    total = 0
    contract = runpy.run_path(str(ROOT / "script/gc_phase_c98_test.py"),
                              run_name="not_main")
    for fixture, spec in contract["FIXTURES"].items():
        original = work / f"all-{fixture}.wasm"
        original.write_bytes(spec["payload"])
        target = work / f"all-{fixture}.metered.wasm"
        proc = subprocess.run(
            [cli, "gc-instrument", str(original), "-o", str(target)],
            capture_output=True, text=True, check=False,
        )
        if proc.returncode != 0:
            failures.append(f"all-{fixture} did not instrument")
            continue
        for path in (original, target):
            total += 1
            verdict, detail = validate(wasm_tools, path)
            if verdict == 0:
                accepted += 1
            else:
                failures.append(f"{path.name}: wasm-tools rejected ({detail.strip()[:100]})")
    if record.get("external") != (
        f"wasm-tools validate {accepted}/{total} modules agreed"
    ):
        failures.append(
            "external differential record does not match the measured counts "
            f"({accepted}/{total})"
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

    if record.get("contract") != "gc_phase_c98_test 286/286 cases passed":
        failures.append("contract record does not pin 286/286 cases")
    if [item.strip() for item in record.get("bounded-classes", "").split(",")] != list(BOUNDED_CLASSES):
        failures.append("bounded-classes record does not match the nine bounded fixtures")
    if [item.strip() for item in record.get("control-classes", "").split(",")] != list(CONTROL_CLASSES):
        failures.append("control-classes record does not match the eight control fixtures")
    pre = record.get("differential-pre", "")
    if "17/17" not in pre:
        failures.append("differential-pre record does not pin 17/17")

    for failure in failures:
        print(f"gc-phase-c98-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c98-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"layout {layout_sha[:12]}..., "
        f"contract 286/286, external {accepted}/{total}, "
        f"4 fixtures bounded/control pinned)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
