#!/usr/bin/env python3
"""Phase B step 2 contract: per-site GC cost derivation under gc-restricted-2.

`gc-cost-sites` binds every decoded 0xFB 0x00-0x17 instruction to its
`gc-cost-v2` rule. Static rules take the base price; `array.new_fixed`
takes the immediate element count; the remaining array rules take the
top-of-stack length operand, which is resolved only when the immediately
preceding instruction is a literal `i32.const`. A non-literal or negative
length leaves the site unresolved and the whole report without a total.

The real artifact `examples/moonbit_gc/probe.wasm` has 36 GC instructions:
32 resolve (static rules and one array.new_fixed) and four do not
(three array.new and one array.new_data), so the report is
`cost-unresolved` and `total_cost` is null. Fixtures are assembled from WAT
with `wasm-tools parse` and validated by the external validator.

Usage: python3 script/gc_phase_c101_test.py [--cli PATH] [--wasm-tools PATH]
Exit: 0 all cases passed; 1 failure; 77 dependency missing.
"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CASES = 0
FAILURES = []

PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
PROBE_SIZE = 4053
V2_COST_SHA = "0f942b9e8eed783ff6192e86231e02e51f408857a33fbe29b46857285823dd97"
PROBE_REPORT_SHA = "52462e8c52118e95c12b8d8f73bb7ba7eba5c5d08e4abed7fd9a2f718a394651"

WAT = {
    "resolved-array-new": """
(module
  (type $a (array i32))
  (func (export "run") (result i32)
    i32.const 4
    i32.const 5
    array.new $a
    array.len))
""",
    "resolved-zero": """
(module
  (type $a (array i32))
  (func (export "run") (result i32)
    i32.const 0
    i32.const 0
    array.new $a
    array.len))
""",
    "resolved-fixed": """
(module
  (type $a (array i32))
  (func (export "run") (result (ref $a))
    i32.const 1
    i32.const 2
    i32.const 3
    array.new_fixed $a 3))
""",
    "resolved-fill": """
(module
  (type $a (array (mut i32)))
  (func (export "run") (param $r (ref $a)) (result i32)
    local.get $r
    i32.const 0
    i32.const 7
    i32.const 3
    array.fill $a
    i32.const 0))
""",
    "unresolved-new": """
(module
  (type $a (array i32))
  (func (export "run") (param $n i32) (result i32)
    i32.const 0
    local.get $n
    array.new $a
    array.len))
""",
    "negative-length": """
(module
  (type $a (array i32))
  (func (export "run") (result (ref $a))
    i32.const 0
    i32.const -1
    array.new $a))
""",
    "unresolved-copy": """
(module
  (type $a (array (mut i32)))
  (func (export "run") (param $d (ref $a)) (param $s (ref $a)) (param $n i32)
    local.get $d
    i32.const 0
    local.get $s
    i32.const 0
    local.get $n
    array.copy $a $a))
""",
    "no-gc": """
(module
  (func (export "run") (result i32)
    i32.const 7))
""",
    "ref-i31": """
(module
  (func (export "run") (result (ref i31))
    i32.const 5
    ref.i31))
""",
}


def case(label, condition, detail=""):
    global CASES
    CASES += 1
    if not condition:
        FAILURES.append(label)
        print(f"  FAIL {label}: {detail}")


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def json_command(cli, *argv):
    rc, out, err = run(cli, *argv)
    doc = None
    if out.strip():
        try:
            doc = json.loads(out)
        except json.JSONDecodeError:
            doc = None
    return rc, doc, out, err


def by_name(doc, name):
    return [site for site in doc["sites"] if site["name"] == name]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    args = parser.parse_args()
    cli = Path(args.cli)
    external = shutil.which(args.wasm_tools) or (
        args.wasm_tools if Path(args.wasm_tools).exists() else None
    )
    if not cli.exists():
        print(f"gc-phase-c101: missing CLI {cli}")
        return 77
    if external is None:
        print("gc-phase-c101: not executed: wasm-tools unavailable")
        return 77

    # 0. The cost model identity and the real artifact are unchanged.
    rc, cost, _, _ = json_command(cli, "gc-cost", "--profile", "gc-restricted-2", "--json")
    case("cost model exit", rc == 0)
    case("cost model identity", cost["model_sha256"] == V2_COST_SHA, cost.get("model_sha256"))
    case("cost model receipt-ready", cost["receipt_ready_rules"] == 0)
    probe_bytes = PROBE.read_bytes()
    case("probe size", len(probe_bytes) == PROBE_SIZE, str(len(probe_bytes)))
    case(
        "probe sha256",
        hashlib.sha256(probe_bytes).hexdigest() == PROBE_SHA256,
    )
    verdict = subprocess.run(
        [external, "validate", str(PROBE)], capture_output=True, text=True, check=False
    )
    case("probe wasm-tools valid", verdict.returncode == 0, verdict.stderr.strip()[:120])

    # 1. Probe: only the literal lengths and immediates resolve.
    rc, doc, out, err = json_command(cli, "gc-cost-sites", str(PROBE), "--json")
    case("probe exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
    case("probe JSON", doc is not None, out.strip()[:120])
    if doc is not None:
        case("probe schema", doc["schema_version"] == "gc-cost-sites-v1")
        case("probe profile", doc["profile_version"] == "gc-restricted-2")
        case("probe cost model", doc["cost_model"] == "gc-cost-v2")
        case("probe cost model sha", doc["cost_model_sha256"] == V2_COST_SHA)
        case("probe module sha", doc["module_sha256"] == PROBE_SHA256)
        case("probe bodies", doc["body_count"] == 17, str(doc["body_count"]))
        case("probe instruction count", doc["gc_instruction_count"] == 36,
             str(doc["gc_instruction_count"]))
        case("probe resolved", doc["resolved_sites"] == 32, str(doc["resolved_sites"]))
        case("probe unresolved", doc["unresolved_sites"] == 4, str(doc["unresolved_sites"]))
        case("probe status", doc["status"] == "cost-unresolved", doc["status"])
        case("probe total cost is null", doc["total_cost"] is None, str(doc["total_cost"]))
        case("probe report sha", doc["report_sha256"] == PROBE_REPORT_SHA,
             doc["report_sha256"])
        fixed = by_name(doc, "array.new_fixed")
        case("probe fixed count", len(fixed) == 1, str(len(fixed)))
        if fixed:
            case("probe fixed units", fixed[0]["units"] == 3, str(fixed[0]["units"]))
            case("probe fixed cost", fixed[0]["cost"] == 6, str(fixed[0]["cost"]))
            case("probe fixed source", fixed[0]["source"] == "immediate-count")
        new = by_name(doc, "array.new")
        case("probe array.new count", len(new) == 3, str(len(new)))
        case(
            "probe array.new unresolved",
            all(site["cost"] is None and site["reason"] == "operand-length-not-literal"
                for site in new),
        )
        new_data = by_name(doc, "array.new_data")
        case("probe new_data count", len(new_data) == 1, str(len(new_data)))
        case(
            "probe new_data unresolved",
            bool(new_data) and new_data[0]["cost"] is None
            and new_data[0]["reason"] == "operand-length-not-literal",
        )
        case(
            "probe static sites resolved",
            all(site["cost"] is not None for site in doc["sites"]
                if site["source"] == "static"),
        )
    rc2, doc2, _, _ = json_command(cli, "gc-cost-sites", str(PROBE), "--json")
    case(
        "probe report deterministic",
        doc2 is not None and doc is not None
        and doc2["report_sha256"] == doc["report_sha256"],
    )

    # 2. Fixtures: literal lengths resolve, non-literal and negative do not.
    work = Path(tempfile.mkdtemp(prefix="gc-c101-"))
    expected = {}
    valid_modules = 1  # probe
    for name, wat in WAT.items():
        wat_path = work / f"{name}.wat"
        wasm_path = work / f"{name}.wasm"
        wat_path.write_text(wat)
        proc = subprocess.run(
            [external, "parse", str(wat_path), "-o", str(wasm_path)],
            capture_output=True, text=True, check=False,
        )
        case(f"{name} parses", proc.returncode == 0, proc.stderr.strip()[:120])
        if proc.returncode != 0:
            continue
        verdict = subprocess.run(
            [external, "validate", str(wasm_path)],
            capture_output=True, text=True, check=False,
        )
        case(f"{name} wasm-tools valid", verdict.returncode == 0,
             verdict.stderr.strip()[:120])
        if verdict.returncode == 0:
            valid_modules += 1
        if name == "ref-i31":
            continue
        rc, fixture, out, err = json_command(cli, "gc-cost-sites", str(wasm_path), "--json")
        case(f"{name} exit", rc == 0, f"exit={rc} {err.strip()[:120]}")
        case(f"{name} JSON", fixture is not None, out.strip()[:120])
        if fixture is not None:
            expected[name] = fixture

    def resolved(name, count, total):
        doc = expected.get(name)
        if doc is None:
            case(f"{name} report", False)
            return
        case(f"{name} status", doc["status"] == "cost-resolved", doc["status"])
        case(f"{name} count", doc["gc_instruction_count"] == count,
             str(doc["gc_instruction_count"]))
        case(f"{name} resolved", doc["resolved_sites"] == count, str(doc["resolved_sites"]))
        case(f"{name} unresolved", doc["unresolved_sites"] == 0)
        case(f"{name} total", doc["total_cost"] == total, str(doc["total_cost"]))

    resolved("resolved-array-new", 2, 9)
    resolved("resolved-zero", 2, 4)
    resolved("resolved-fixed", 1, 6)
    resolved("resolved-fill", 1, 6)
    doc = expected.get("resolved-array-new")
    if doc is not None:
        site = by_name(doc, "array.new")[0]
        case("array.new literal units", site["units"] == 5, str(site["units"]))
        case("array.new literal cost", site["cost"] == 8, str(site["cost"]))
        case("array.new reason", site["reason"] == "literal-length", site["reason"])
    doc = expected.get("resolved-zero")
    if doc is not None:
        site = by_name(doc, "array.new")[0]
        case("zero length units", site["units"] == 0, str(site["units"]))
        case("zero length base", site["cost"] == 3, str(site["cost"]))
    doc = expected.get("resolved-fill")
    if doc is not None:
        site = by_name(doc, "array.fill")[0]
        case("fill units", site["units"] == 3, str(site["units"]))
        case("fill cost", site["cost"] == 6, str(site["cost"]))
        case("fill operand", site["operand"] == "count", site["operand"])

    doc = expected.get("unresolved-new")
    if doc is not None:
        case("unresolved-new status", doc["status"] == "cost-unresolved", doc["status"])
        case("unresolved-new total", doc["total_cost"] is None)
        case("unresolved-new unresolved", doc["unresolved_sites"] == 1,
             str(doc["unresolved_sites"]))
        site = by_name(doc, "array.new")[0]
        case("unresolved-new reason",
             site["reason"] == "operand-length-not-literal", site["reason"])
    doc = expected.get("negative-length")
    if doc is not None:
        case("negative status", doc["status"] == "cost-unresolved", doc["status"])
        site = by_name(doc, "array.new")[0]
        case("negative reason", site["reason"] == "negative-length", site["reason"])
    doc = expected.get("unresolved-copy")
    if doc is not None:
        case("copy status", doc["status"] == "cost-unresolved", doc["status"])
        site = by_name(doc, "array.copy")[0]
        case("copy reason", site["reason"] == "operand-length-not-literal", site["reason"])
    doc = expected.get("no-gc")
    if doc is not None:
        case("no-gc status", doc["status"] == "no-gc-instructions", doc["status"])
        case("no-gc count", doc["gc_instruction_count"] == 0)
        case("no-gc total", doc["total_cost"] is None)

    # 3. Refusals: unsupported profile, undecodable GC op, bad bytes.
    rc, _, err = run(cli, "gc-cost-sites", str(PROBE), "--profile", "gc-restricted-1")
    case("v1 profile refused", rc == 1, f"exit={rc}")
    case("v1 profile message", "supports gc-restricted-2 only" in err, err.strip()[:120])
    ref_i31 = work / "ref-i31.wasm"
    if ref_i31.exists():
        rc, doc, out, err = json_command(cli, "gc-cost-sites", str(ref_i31), "--json")
        case("ref.i31 accepted", rc == 0, f"exit={rc} {err.strip()[:120]}")
        case("ref.i31 cost", doc is not None and doc.get("total_cost") == 1,
             str(doc.get("total_cost")) if doc else out[:120])
    rc, _, err = run(cli, "gc-cost-sites", str(work / "missing.wasm"))
    case("missing input", rc == 2, f"exit={rc}")
    bad = work / "bad.wasm"
    bad.write_bytes(b"\0asm\x01\0\0\0\x01")
    rc, _, err = run(cli, "gc-cost-sites", str(bad))
    case("bad module", rc == 2, f"exit={rc}")

    print(
        f"gc-phase-c101: external wasm-tools validate {valid_modules}/"
        f"{valid_modules} modules accepted"
    )
    print(
        f"gc-phase-c101: probe costs {doc2['resolved_sites'] if doc2 else '?'} resolved / "
        f"{doc2['unresolved_sites'] if doc2 else '?'} unresolved; "
        f"model {V2_COST_SHA[:12]}"
    )
    print(f"gc-phase-c101: {CASES - len(FAILURES)}/{CASES} cases passed")
    if FAILURES:
        print(f"gc-phase-c101: FAIL {len(FAILURES)} case(s)")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
