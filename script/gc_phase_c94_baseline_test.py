"""Verify the frozen GC C94 direct-call step result baseline identity.

The baseline evidence records the source digest, the CLI cost/spec
self-identity digest, the profile/cost/layout digests, fixture digests for
nine canonical-loop fixtures whose i64 step slot holds a zero-argument direct
call, plus the observed shape/reason/bound-kind/bound/charge values and the
toolchain versions.

Five fixtures are bounded: the i64 countdown shape with `eqz`, with a signed
compare exit, and the i64 ascending shape, each stepping by a constant-source
direct call result of two; a two-hop call chain; and a countdown over a
mutable global whose written value keeps the callee result constant. Four are
controls: a callee reading a mutable global that the loop body writes to a
different value, a callee with a non-flat block body, and i32 shapes with a
wrapped call step or a direct i32 call step. Each control keeps `loop-cycle`.

This script recomputes each value from the current tree and compares it with
the record. Native executable hashes and the per-run `run_sha256` (engine
versions participate in it) are not conditions. A mismatch means the baseline
is stale and must be re-frozen, not silently reused.

Usage: python3 script/gc_phase_c94_baseline_test.py [--cli PATH]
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

# (fixture, bound, static_cost_total, reachable bodies, call edges,
#  max body executions) for the bounded fixtures.
BOUND = (
    ("call-step-i64-desc", 6, 2, 2, 1, 3),
    ("call-step-i64-gt", 6, 2, 2, 1, 3),
    ("call-step-i64-asc", 6, 2, 2, 1, 3),
    ("call-step-i64-chain", 6, 2, 3, 2, 3),
    ("call-step-mut", 2, 2, 2, 1, 1),
)
# (fixture, expected_charge, static_cost_total, v8 charge) for the controls.
CONTROL = (
    ("call-step-written-global", 2, 2, "4"),
    ("call-step-block-callee", 2, 2, "6"),
    ("call-step-i32-wrap", 2, 2, "6"),
    ("call-step-i32-direct", 2, 2, "6"),
)
FIXTURE_NAMES = tuple([row[0] for row in BOUND] + [row[0] for row in CONTROL])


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


MAGIC = b"\0asm\x01\0\0\0"
SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


def module2(root_body, callee_body, callee_i32=False, globals_payload=None):
    """Same bytes as module2 in script/gc_phase_c94_test.py."""
    callee_type = bytes([0x60, 0x00, 0x01, 0x7F]) if callee_i32 else bytes(
        [0x60, 0x00, 0x01, 0x7E])
    types = section(1, vec([bytes([0x60, 0x00, 0x01, 0x7F]), callee_type]))
    funcs = section(3, vec([bytes([0x00]), bytes([0x00] if callee_i32 else [0x01])]))
    globals_section = section(6, globals_payload) if globals_payload else b""
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([
            uleb(len(root_body)) + root_body,
            uleb(len(callee_body)) + callee_body,
        ]),
    )
    return MAGIC + types + funcs + globals_section + exports + code


def module3(root_body, mid_body, leaf_body):
    """Same bytes as module3 in script/gc_phase_c94_test.py."""
    types = section(
        1,
        vec([bytes([0x60, 0x00, 0x01, 0x7F]), bytes([0x60, 0x00, 0x01, 0x7E])]),
    )
    funcs = section(3, vec([bytes([0x00]), bytes([0x01]), bytes([0x01])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))
    code = section(
        10,
        vec([
            uleb(len(root_body)) + root_body,
            uleb(len(mid_body)) + mid_body,
            uleb(len(leaf_body)) + leaf_body,
        ]),
    )
    return MAGIC + types + funcs + exports + code


ROOT_DESC_I64 = (
    b"\x01\x01\x7e" + b"\x42\x06\x21\x00" + b"\x03\x40" + SITE
    + b"\x20\x00\x10\x01\x7d\x22\x00" + b"\x50\x45\x0d\x00"
    + b"\x0b\x41\x00\x0b"
)
ROOT_GT_I64 = (
    b"\x01\x01\x7e" + b"\x42\x06\x21\x00" + b"\x03\x40" + SITE
    + b"\x20\x00\x10\x01\x7d\x22\x00" + b"\x42\x00\x55\x0d\x00"
    + b"\x0b\x41\x00\x0b"
)
ROOT_ASC_I64 = (
    b"\x01\x01\x7e" + b"\x42\x02\x21\x00" + b"\x03\x40" + SITE
    + b"\x20\x00\x10\x01\x7c\x22\x00" + b"\x42\x08\x54\x0d\x00"
    + b"\x0b\x41\x00\x0b"
)
ROOT_WRITES_GLOBAL = (
    b"\x01\x01\x7e" + b"\x42\x06\x21\x00" + b"\x03\x40" + SITE
    + b"\x42\x03\x24\x00"
    + b"\x20\x00\x10\x01\x7d\x22\x00" + b"\x50\x45\x0d\x00"
    + b"\x0b\x41\x00\x0b"
)
ROOT_I32_WRAP = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" + b"\x03\x40" + SITE
    + b"\x20\x00\x10\x01\xa7\x6b\x22\x00" + b"\x0d\x00"
    + b"\x0b\x41\x00\x0b"
)
ROOT_I32_DIRECT = (
    b"\x01\x01\x7f" + b"\x41\x06\x21\x00" + b"\x03\x40" + SITE
    + b"\x20\x00\x10\x01\x6b\x22\x00" + b"\x0d\x00"
    + b"\x0b\x41\x00\x0b"
)
CALLEE_TWO = b"\x00\x42\x02\x0b"
CALLEE_MUT_READ = b"\x00\x23\x00\x0b"
CALLEE_I32_TWO = b"\x00\x41\x02\x0b"
CALLEE_BLOCK = b"\x00\x02\x7e\x42\x02\x0b\x0b"
CHAIN_MIDDLE = b"\x00\x10\x02\x0b"
GLOBAL_MUT_I64_SIX = b"\x01\x7e\x01\x42\x06\x0b"
GLOBAL_MUT_I64_TWO = b"\x01\x7e\x01\x42\x02\x0b"

FIXTURE_MODULES = (
    ("call-step-i64-desc", module2(ROOT_DESC_I64, CALLEE_TWO)),
    ("call-step-i64-gt", module2(ROOT_GT_I64, CALLEE_TWO)),
    ("call-step-i64-asc", module2(ROOT_ASC_I64, CALLEE_TWO)),
    ("call-step-i64-chain", module3(ROOT_DESC_I64, CHAIN_MIDDLE, CALLEE_TWO)),
    ("call-step-mut",
     module2(ROOT_DESC_I64, CALLEE_MUT_READ, False, GLOBAL_MUT_I64_SIX)),
    ("call-step-written-global",
     module2(ROOT_WRITES_GLOBAL, CALLEE_MUT_READ, False, GLOBAL_MUT_I64_TWO)),
    ("call-step-block-callee", module3(ROOT_DESC_I64, CALLEE_BLOCK, CALLEE_TWO)),
    ("call-step-i32-wrap", module2(ROOT_I32_WRAP, CALLEE_TWO)),
    ("call-step-i32-direct", module2(ROOT_I32_DIRECT, CALLEE_I32_TWO, True)),
)


def run_fixtures(binary):
    work = Path(tempfile.mkdtemp(prefix="lf_gc_c94_baseline_"))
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
        binary, "gc-run", str(originals["call-step-i64-desc"]),
        str(metered["call-step-i64-desc"]), "--export", "run",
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
        default=str(ROOT / "docs/evidence/gc_phase_c94_baseline.txt"),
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
        for fixture in FIXTURE_NAMES:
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

        for fixture, bound, static, bodies, edges, executions in BOUND:
            expect(fixture, {
                "shape": "branch-graph", "shape_reason": "bounded-loop",
                "static_cost_total": static, "expected_charge": bound,
                "bound": bound, "bound_kind": "branch-upper-bound",
                "site_count": 1, "reachable_body_count": bodies,
                "reachable_site_count": 1, "call_edge_count": edges,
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

    if record.get("contract") != "gc_phase_c94_test 168/168 cases passed":
        failures.append("contract record does not pin 168/168 cases")
    if record.get("external") != "wasm-tools validate 18/18 modules agreed":
        failures.append("external differential record is not 18/18")

    for failure in failures:
        print(f"gc-phase-c94-baseline: FAILED: {failure}")
    if failures:
        return 1
    print(
        "gc-phase-c94-baseline: ok "
        f"({files} files, digest {digest[:12]}..., "
        f"layout {layout_sha[:12]}..., "
        f"contract 168/168, external 18/18)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
