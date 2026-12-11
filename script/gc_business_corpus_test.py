#!/usr/bin/env python3
"""Business-level Wasm-GC coverage test.

Meters five real MoonBit `wasm-gc` programs plus a GC constant-expression
fixture under `gc-restricted-2`, checks the independent erasure/charge
verifier, and runs the original and metered modules on V8.  The five business
programs cover Map/String hashing, enum dispatch, closure capture, string
indexing and nested arrays; the constant-expression fixture exercises
`struct.new`/`array.new_fixed` in globals and typed-reference element
segments.

Fixtures are built by `examples/moonbit_gc/build_business.sh`; hashes are
pinned to the locked toolchain.  Regenerate before updating constants.

Usage: python3 script/gc_business_corpus_test.py [--cli PATH]
Exit: 0 all cases passed; 1 failure; 77 node or CLI unavailable (not executed).
"""
import argparse
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIXTURES = ROOT / "examples/moonbit_gc"

# name, file, sha256, printed, gc sites, instrumented sites, precharge, runtime, static
CASES = (
    ("map", "business/business_map.wasm",
     "e4520ed8e1e1e056e1866eb3bcf4295afa40954472c788ffe5d6520e3fd90f40",
     "3\n3\n", 128, 128, 448, 6, 1961),
    ("enum", "business/business_enum.wasm",
     "e58471fab8d4179c067bb18ad1453ae152a10faff3f33eacdb7b16d1f7020256",
     "24\n", 45, 45, 180, 4, 949),
    ("closure", "business/business_closure.wasm",
     "69809ac166fdc80043889de0d420dc070d5f3ba34b20d1f36a854fac85e8b866",
     "34\n", 49, 49, 187, 5, 973),
    ("string", "business/business_string.wasm",
     "f4bff1d42b7e43cc681a20ba85ba87fad9336c10b0457dc7b3f7816a3e4f41ba",
     "3\n", 34, 34, 158, 4, 921),
    ("nested", "business/business_nested.wasm",
     "7004b315e9837d89c669fb90f1e7eb35080bb73f2aa446936192aede90300513",
     "6\n", 46, 46, 174, 4, 938),
    ("const-expr", "const_expr.wasm",
     "d92ad5f09248a0d9672371eacab12236e72f1897c11980f31ecc739056d97ef7",
     "", 1, 1, 3, 0, 12),
)
COUNT = 0


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def main():
    global COUNT
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        print(f"gc-business-corpus: not executed (CLI missing: {cli})")
        return 77
    if shutil.which("node") is None:
        print("gc-business-corpus: not executed (node unavailable)")
        return 77

    def case(label, condition, detail=""):
        global COUNT
        if not condition:
            raise AssertionError(label + (": " + detail if detail else ""))
        COUNT += 1

    def json_stdout(label, *argv):
        rc, out, err = run(cli, *argv, "--json")
        if rc != 0:
            raise AssertionError(f"{label} exited {rc}: {(err or out).strip()[:200]}")
        try:
            return json.loads(out)
        except json.JSONDecodeError:
            raise AssertionError(f"{label} did not emit JSON: {out[:200]!r}")

    work = Path(tempfile.mkdtemp(prefix="liwenfuel-business-"))
    try:
        for name, rel, digest, printed, gc_sites, sites, pre, runtime, static in CASES:
            path = FIXTURES / rel
            case(f"{name} fixture exists", path.is_file(), str(path))
            case(f"{name} pinned hash", sha256(path) == digest)
            module_sha = digest

            # The default profile stays fail-closed for every GC fixture.
            rc, out, err = run(cli, "gc-admit", path, "--json")
            rejected = json.loads(out) if out.strip() else {}
            case(
                f"{name} default profile rejects",
                rc == 3 and rejected.get("status") == "rejected"
                and rejected.get("code") == "LF-E002",
                f"exit={rc}",
            )

            admit = json_stdout(
                f"{name} admit", "gc-admit", path, "--profile", "gc-restricted-2"
            )
            case(f"{name} admit status", admit["status"] == "accepted-decode")
            case(f"{name} admit hash", admit["module_sha256"] == module_sha)

            cost = json_stdout(
                f"{name} cost", "gc-cost-sites", path,
                "--profile", "gc-restricted-2",
            )
            case(f"{name} cost sites", cost["body_count"] > 0)
            case(
                f"{name} cost resolves gc sites",
                cost["resolved_sites"] + cost["unresolved_sites"] == gc_sites,
                str(cost["resolved_sites"]),
            )

            metered = work / f"{name}.metered.wasm"
            report = work / f"{name}.instrument.json"
            inst = json_stdout(
                f"{name} instrument", "gc-instrument", path,
                "--profile", "gc-restricted-2", "-o", metered,
                "--report", report,
            )
            case(f"{name} instrument sites", inst["site_count"] == sites)
            case(f"{name} precharge sites", inst["precharge_sites"] == pre)
            case(f"{name} runtime sites", inst["runtime_sites"] == runtime)

            check = json_stdout(
                f"{name} check", "gc-check-instrument", path, metered,
                "--profile", "gc-restricted-2",
            )
            case(
                f"{name} check verified",
                check["expected_sites"] == sites
                and check["checked_sites"] == sites
                and check["mismatches"] == [],
            )

            run_report = json_stdout(
                f"{name} run", "gc-run", path, metered,
                "--profile", "gc-restricted-2", "--export", "_start",
                "--engine", "v8",
            )
            case(f"{name} run status", run_report["status"] == "passed")
            case(
                f"{name} erased bytes equal",
                run_report["erased_bytes_equal"] is True
                and run_report["erased_sha256"] == module_sha,
            )
            case(
                f"{name} static cost",
                run_report["static_cost_total"] == static,
                str(run_report["static_cost_total"]),
            )
            engine = run_report["engines"][0]
            case(f"{name} original completed", engine["original"]["class"] == "completed")
            case(f"{name} metered completed", engine["metered"]["class"] == "completed")
            case(
                f"{name} printed output",
                engine["original"]["printed"] == printed
                and engine["metered"]["printed"] == printed,
                repr(engine["original"]["printed"]),
            )
    finally:
        shutil.rmtree(work, ignore_errors=True)

    print(f"gc-business-corpus: {COUNT}/{COUNT} checks passed")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as error:
        print(f"gc-business-corpus: FAIL: {error}")
        sys.exit(1)
