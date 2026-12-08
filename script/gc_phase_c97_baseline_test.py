"""Verify the frozen GC C97 reference-position constant expression baseline.

The baseline evidence records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, fixture digests for two
legal counterpart fixtures, the six rejection classes, the external
differential, and the toolchain versions.

C97 keeps LF-E002 for i32.add/sub/mul (0x6A..0x6C) in table initializers and
element expression vectors: both positions produce the table reftype or the
segment reftype, gc-restricted-1 admits only func/extern reftypes, and the
arithmetic opcodes produce i32, so wasm-tools rejects every expression
containing them with the same type mismatch as a plain i32.const. The legal
counterpart ref.func stays in the strict accepted set and instruments at
both positions.

This script recomputes each value from the current tree and compares it with
the record. Native executable hashes are not conditions. A mismatch means the
baseline is stale and must be re-frozen, not silently reused.

Usage: python3 script/gc_phase_c97_baseline_test.py [--cli PATH]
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

MAGIC = b"\0asm\x01\0\0\0"
TABLE = b"\x01\x70\x00\x01"
FUNC_TYPE = b"\x60\x00\x00"
SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])
BODY = b"\x00" + SITE + b"\x0b"

# (fixture, message substring, opcode offset substring).
REJECT = (
    ("reject-table-init-add", "extended constant expression", "at byte 0x14"),
    ("reject-table-init-sub", "extended constant expression", "at byte 0x14"),
    ("reject-table-init-mul", "extended constant expression", "at byte 0x14"),
    ("reject-elem-expr-add", "extended constant expression", "at byte 0x1a"),
    ("reject-elem-expr-sub", "extended constant expression", "at byte 0x1a"),
    ("reject-elem-expr-mul", "extended constant expression", "at byte 0x1a"),
)
TYPE_ERROR = "type mismatch: expected funcref, found i32"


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


def vec(items):
    return uleb(len(items)) + b"".join(items)


def table_arith(op):
    """Same bytes as table_arith in script/gc_phase_c97_test.py."""
    return MAGIC + section(
        4, b"\x01\x40\x00\x70\x00\x01\x41\x04\x41\x02" + op + b"\x0b")


def elem_arith(op):
    """Same bytes as elem_arith in script/gc_phase_c97_test.py."""
    return MAGIC + section(4, TABLE) + section(
        9, b"\x01\x04\x41\x00\x0b\x01\x41\x04\x41\x02" + op + b"\x0b")


def pos_table():
    """Same bytes as pos_table in script/gc_phase_c97_test.py."""
    return (
        MAGIC + section(1, vec([FUNC_TYPE])) + section(3, vec([b"\x00"]))
        + section(4, b"\x01\x40\x00\x70\x00\x01\xd2\x00\x0b")
        + section(10, vec([uleb(len(BODY)) + BODY]))
    )


def pos_elem():
    """Same bytes as pos_elem in script/gc_phase_c97_test.py."""
    return (
        MAGIC + section(1, vec([FUNC_TYPE])) + section(3, vec([b"\x00"]))
        + section(4, TABLE)
        + section(9, b"\x01\x04\x41\x00\x0b\x01\xd2\x00\x0b")
        + section(10, vec([uleb(len(BODY)) + BODY]))
    )


REJECT_MODULES = (
    ("reject-table-init-add", table_arith(b"\x6a")),
    ("reject-table-init-sub", table_arith(b"\x6b")),
    ("reject-table-init-mul", table_arith(b"\x6c")),
    ("reject-elem-expr-add", elem_arith(b"\x6a")),
    ("reject-elem-expr-sub", elem_arith(b"\x6b")),
    ("reject-elem-expr-mul", elem_arith(b"\x6c")),
)
POSITIVES = (
    ("pos-table-init-ref-func", pos_table()),
    ("pos-elem-expr-ref-func", pos_elem()),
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


def run_fixtures(binary):
    work = Path(tempfile.mkdtemp(prefix="lf_gc_c97_baseline_"))
    result = {}
    for fixture, payload in POSITIVES:
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        proc = subprocess.run(
            [binary, "gc-instrument", str(original), "-o", str(target)],
            capture_output=True, text=True, check=False,
        )
        if proc.returncode != 0:
            return None, None
        result[f"orig_{fixture}"] = sha256(original)
        result[f"metered_{fixture}"] = sha256(target)
    return result, work


def run_rejections(binary, work):
    observed = {}
    for fixture, payload in REJECT_MODULES:
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        target = work / f"{fixture}.metered.wasm"
        proc = subprocess.run(
            [binary, "gc-instrument", str(original), "-o", str(target)],
            capture_output=True, text=True, check=False,
        )
        observed[fixture] = (proc.returncode, proc.stderr, target.exists())
    return observed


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
        default=str(ROOT / "docs/evidence/gc_phase_c97_baseline.txt"),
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

    fixtures, work = run_fixtures(cli)
    if fixtures is None:
        failures.append("the C97 positive fixtures did not instrument")
        work = Path(tempfile.mkdtemp(prefix="lf_gc_c97_baseline_fallback_"))
        fixtures = {}
    else:
        for fixture, _ in POSITIVES:
            for side, suffix in (("orig", "original"), ("metered", "instrumented")):
                key = f"fixture-{fixture}-{suffix}-sha256"
                if fixtures[f"{side}_{fixture}"] != record.get(key):
                    failures.append(f"{key} changed")

    rejections = run_rejections(cli, work)
    for fixture, message, position in REJECT:
        rc, err, output_exists = rejections[fixture]
        if rc != 2:
            failures.append(f"{fixture} rejection: expected exit 2, got {rc}")
        if "LF-E002" not in err or message not in err or position not in err:
            failures.append(
                f"{fixture} rejection message: expected {message!r} and "
                f"{position!r}, got {err.strip()[:120]}"
            )
        if output_exists:
            failures.append(f"{fixture} rejection wrote an output file")

    invalid = 0
    valid = 0
    for fixture, payload in REJECT_MODULES:
        original = work / f"{fixture}.wasm"
        verdict, detail = validate(wasm_tools, original)
        if verdict != 0 and TYPE_ERROR in detail:
            invalid += 1
        else:
            failures.append(f"{fixture}: wasm-tools does not report the type mismatch")
    for fixture, payload in POSITIVES:
        original = work / f"{fixture}.wasm"
        verdict, detail = validate(wasm_tools, original)
        if verdict != 0:
            failures.append(f"{fixture}: original not accepted by wasm-tools")
        else:
            valid += 1
        target = work / f"{fixture}.metered.wasm"
        if target.exists():
            verdict2, _ = validate(wasm_tools, target)
            if verdict2 != 0:
                failures.append(f"{fixture}: instrumented module not accepted")
            else:
                valid += 1
    if record.get("external") != (
        f"wasm-tools validate {invalid + valid}/{invalid + valid} modules agreed"
    ):
        failures.append(
            "external differential record does not match the measured counts "
            f"({valid} valid, {invalid} invalid)"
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

    if record.get("contract") != "gc_phase_c97_test 41/41 cases passed":
        failures.append("contract record does not pin 41/41 cases")
    classes = [item.strip() for item in record.get("rejected-classes", "").split(",")]
    if classes != [fixture for fixture, _, _ in REJECT]:
        failures.append("rejected-classes record does not match the six fixtures")
    pre = record.get("differential-pre", "")
    if "41/41" not in pre:
        failures.append("differential-pre record does not pin 41/41")

    for failure in failures:
        print(f"gc-phase-c97-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c97-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"layout {layout_sha[:12]}..., "
        f"contract 41/41, external {valid + invalid}/{valid + invalid}, "
        f"{len(REJECT)} rejection classes LF-E002)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
