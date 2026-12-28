"""Replay the gc-restricted-2 conservative static bound.

Checks the five instrumented-static vector-pack fixtures, an acyclic branch
fixture, three unbounded controls, and the runtime edge: a straight-line export
charged exactly the bound passes at fuel = bound and is an expected fuel
exhaustion at bound - 1.

Usage: python3 script/gc_bound_test.py [--cli PATH] [--pack FILE] [--probe FILE]
Exit: 0 all cases pass; 1 mismatch; 77 dependency missing.
"""
import argparse
import json
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def run(cli, *argv):
    return subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False,
    )


def report(cli, module, *extra):
    proc = run(cli, "gc-bound", module, "--json", *extra)
    try:
        return proc.returncode, json.loads(proc.stdout)
    except json.JSONDecodeError:
        return proc.returncode, None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--pack", default=str(ROOT / "tests/vectors/gc/vector-pack-v2.json"))
    parser.add_argument("--probe", default=str(ROOT / "examples/moonbit_gc/probe.wasm"))
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    pack_path = Path(args.pack).resolve()
    probe = Path(args.probe).resolve()
    if not cli.is_file() or not pack_path.is_file() or not probe.is_file():
        return 77

    pack = json.loads(pack_path.read_text())
    cases = {case["name"]: case for case in pack["cases"]}
    checks = []

    with tempfile.TemporaryDirectory(prefix="gc-bound-") as tmp:
        work = Path(tmp)
        media = {}
        for name in ("resolved-fixed", "resolved-zero", "resolved-array-new",
                     "resolved-fill", "ref-i31", "unresolved-new"):
            case = cases[name]
            module = work / f"{name}.wasm"
            module.write_bytes(bytes.fromhex(case["source"]["bytes"]))
            media[name] = module

        expected = {
            "resolved-fixed": 9,
            "resolved-zero": 6,
            "resolved-array-new": 11,
            "resolved-fill": 11,
            "ref-i31": 2,
        }
        for name, bound in expected.items():
            rc, body = report(cli, media[name])
            checks.append((f"{name}-rc", rc == 0, f"rc={rc}"))
            checks.append((f"{name}-kind", (body or {}).get("kind") ==
                           "straight-line-static", str((body or {}).get("kind"))))
            checks.append((f"{name}-bound", (body or {}).get("bound") == bound,
                           str((body or {}).get("bound"))))

        rc, body = report(cli, media["unresolved-new"])
        checks.append(("unresolved-rc", rc == 3, f"rc={rc}"))
        checks.append(("unresolved-reason",
                       (body or {}).get("reason") == "runtime-length-site",
                       str((body or {}).get("reason"))))

        acyclic = work / "acyclic-branch.wasm"
        acyclic.write_bytes(bytes.fromhex(
            "0061736d01000000010401600000030201000707010372756e00000a0e010c00"
            "0240d070fb14700d000b0b"))
        rc, body = report(cli, acyclic)
        checks.append(("acyclic-rc", rc == 0, f"rc={rc}"))
        checks.append(("acyclic-kind",
                       (body or {}).get("kind") == "acyclic-static",
                       str((body or {}).get("kind"))))
        checks.append(("acyclic-bound",
                       (body or {}).get("bound") ==
                       (body or {}).get("gc_cost", 0) +
                       (body or {}).get("core_cost", 0) and
                       (body or {}).get("bound", 0) > 0,
                       str((body or {}).get("bound"))))
        acyclic_metered = work / "acyclic-branch.metered.wasm"
        proc = run(cli, "gc-instrument", acyclic, "--profile",
                   "gc-restricted-2", "-o", acyclic_metered)
        checks.append(("acyclic-instrument-rc", proc.returncode == 0,
                       f"rc={proc.returncode}"))
        acyclic_run = run(cli, "gc-run", acyclic, acyclic_metered,
                          "--export", "run", "--profile", "gc-restricted-2",
                          "--fuel", "100", "--engine", "v8")
        checks.append(("acyclic-run",
                       "acyclic-static-upper" in acyclic_run.stdout and
                       "-> passed" in acyclic_run.stdout,
                       acyclic_run.stdout.strip()[-200:]))

        call = work / "direct-call.wasm"
        call.write_bytes(bytes.fromhex(
            "0061736d0100000001040160000003030200000707010372756e00000a09020400"
            "10010b02000b"))
        rc, body = report(cli, call)
        checks.append(("call-rc", rc == 0, f"rc={rc}"))
        checks.append(("call-kind",
                       (body or {}).get("kind") == "acyclic-static",
                       str((body or {}).get("kind"))))
        checks.append(("call-bound", (body or {}).get("bound") == 5,
                       str((body or {}).get("bound"))))

        call_gc = work / "direct-call-gc.wasm"
        call_gc.write_bytes(bytes.fromhex(
            "0061736d0100000001040160000003030200000707010372756e00000a0f020400"
            "10010b0800d070fb14701a0b"))
        rc, body = report(cli, call_gc)
        checks.append(("call-gc-bound", (body or {}).get("bound") == 9,
                       str((body or {}).get("bound"))))
        call_gc_metered = work / "direct-call-gc.metered.wasm"
        proc = run(cli, "gc-instrument", call_gc, "--profile",
                   "gc-restricted-2", "-o", call_gc_metered)
        checks.append(("call-gc-instrument-rc", proc.returncode == 0,
                       f"rc={proc.returncode}"))
        call_gc_run = run(cli, "gc-run", call_gc, call_gc_metered,
                          "--export", "run", "--profile", "gc-restricted-2",
                          "--fuel", "9", "--engine", "v8")
        checks.append(("call-gc-run",
                       "acyclic-static-upper" in call_gc_run.stdout and
                       "charged=9" in call_gc_run.stdout and
                       "-> passed" in call_gc_run.stdout,
                       call_gc_run.stdout.strip()[-200:]))

        double = work / "double-call.wasm"
        double.write_bytes(bytes.fromhex(
            "0061736d0100000001040160000003030200000707010372756e00000a11020600"
            "100110010b0800d070fb14701a0b"))
        rc, body = report(cli, double)
        checks.append(("double-call-bound", (body or {}).get("bound") == 18,
                       str((body or {}).get("bound"))))

        recursive = work / "recursive.wasm"
        recursive.write_bytes(bytes.fromhex(
            "0061736d01000000010401600000030201000707010372756e00000a0601040010"
            "000b"))
        rc, body = report(cli, recursive)
        checks.append(("call-cycle-rc", rc == 3, f"rc={rc}"))
        checks.append(("call-cycle-reason",
                       (body or {}).get("reason") == "call-cycle",
                       str((body or {}).get("reason"))))

        imported = work / "imported-call.wasm"
        imported.write_bytes(bytes.fromhex(
            "0061736d01000000010401600000020701016d01660000030201000707010372756e"
            "00010a0601040010000b"))
        rc, body = report(cli, imported)
        checks.append(("import-call-rc", rc == 3, f"rc={rc}"))
        checks.append(("import-call-reason",
                       (body or {}).get("reason") == "import-call",
                       str((body or {}).get("reason"))))

        rc, body = report(cli, probe, "--export", "_start")
        checks.append(("probe-rc", rc == 3, f"rc={rc}"))
        checks.append(("probe-reason",
                       (body or {}).get("reason") == "control-flow",
                       str((body or {}).get("reason"))))

        rc, body = report(cli, media["resolved-fixed"], "--export", "missing")
        checks.append(("missing-rc", rc == 3, f"rc={rc}"))
        checks.append(("missing-reason",
                       (body or {}).get("reason") == "export-not-found",
                       str((body or {}).get("reason"))))

        metered = work / "resolved-fixed.metered.wasm"
        proc = run(cli, "gc-instrument", media["resolved-fixed"], "--profile",
                   "gc-restricted-2", "-o", metered)
        checks.append(("instrument-rc", proc.returncode == 0,
                       f"rc={proc.returncode}"))
        exact = run(cli, "gc-run", media["resolved-fixed"], metered,
                    "--export", "run", "--profile", "gc-restricted-2",
                    "--fuel", "9", "--engine", "v8")
        checks.append(("run-exact", "charged=9" in exact.stdout and
                       "-> passed" in exact.stdout, exact.stdout.strip()[-160:]))
        below = run(cli, "gc-run", media["resolved-fixed"], metered,
                    "--export", "run", "--profile", "gc-restricted-2",
                    "--fuel", "8", "--engine", "v8")
        checks.append(("run-below", "expected-difference" in below.stdout and
                       "static charge 9" in below.stdout,
                       below.stdout.strip()[-200:]))

    failures = [item for item in checks if not item[1]]
    for name, ok, detail in checks:
        print(f"  {'ok' if ok else 'FAIL'} {name}: {detail}")
    if failures:
        print(f"gc-bound: {len(checks) - len(failures)}/{len(checks)} cases passed")
        return 1
    print(f"gc-bound: {len(checks)}/{len(checks)} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
