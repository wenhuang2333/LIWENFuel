#!/usr/bin/env python3
"""LFS-2 cross-engine differential harness (Doc 10 §4, Doc 08 §5).

Detects every engine it knows about and runs the same governed fixtures on each:

  D1  return value + canonical NaN bits
  D2  fuel ledger and cutoff: budget F completes, F-1 yields G_STATUS 1
  D3  stack depth: minimal limit D completes, the D+1 requirement yields
      G_STATUS 2; a 10,000-deep `return_call` chain stays at constant depth
  D4  memory quota: `memory.grow(0xFFFFFFFF)` yields G_STATUS 3
  D5  trace-v1: `__lf_trace_get` / `__lf_trace_edges_get` are readable and
      deterministic, and the digest changes with the executed path

V8 (Node) exposes the ledger through `script/v8_exec.mjs`. wasm5 is
process-per-call and exposes only stdout, so it contributes D1 and the tail
call's return value; the four budget dimensions are reported `n/o`
(not observable) rather than guessed. wasmoon and wasmtime are probed and
reported as unavailable when absent. A check is only marked `ok` when it ran.

Exit: 0 every observable check passed, 1 a check failed, 2 missing CLI/tool.
"""

from __future__ import annotations

import argparse
import json
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent
DEFAULT_CLI = ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
V8_EXEC = HERE / "v8_exec.mjs"

NAN32_CANON = 0x7FC00000
START_FUEL = 100_000_000


class Failure(Exception):
    pass


def run(argv, env=None, timeout=120):
    return subprocess.run(
        [str(a) for a in argv], capture_output=True, text=True, env=env, timeout=timeout
    )


def cli_govern(cli, src, dst, policy_path):
    proc = run([cli, "govern", src, "-o", dst, "--policy", policy_path, "--json"])
    if proc.returncode != 0:
        raise Failure("govern failed for %s: %s" % (src, proc.stderr[:400]))
    report = json.loads(proc.stdout)
    if report.get("ok") is not True:
        raise Failure("govern self-check failed for %s" % src)
    return report


def policy_json(**kw):
    return {
        "schema_version": "policy-v1",
        "fuel": {
            "enforcement": "strict",
            "start_fuel": START_FUEL,
            "max_segment_cost": 1000,
        },
        "memory_quota": {
            "max_pages": kw.get("max_pages", 64),
            "on_exceed": "trap_status",
            "enforce_static_initial": True,
        },
        "table_quota": {"max_elems": 1024, "on_exceed": "trap_status"},
        "stack_depth": (
            {"mode": "unit_depth", "max_limit": 256, "elide_leaf": False}
            if kw.get("stack", True)
            else None
        ),
        "determinism": {
            "canonicalize_nan": kw.get("nan", True),
            "reject_nondet_imports": True,
            "reject_mutable_imported_globals": True,
            "forbid_floats": False,
        },
        "capability": {
            "allow_modules": [],
            "deny_modules": [],
            "deny_patterns": [],
            "max_imported_functions": 1024,
            "forbid_start_function": False,
            "forbid_mutable_imported_globals": True,
        },
        "opt": (
            {
                "coalesce": True,
                "max_coalesce_slack": 16,
                "loop_consolidate": False,
                "leaf_stack_elision": False,
                "nan_lattice_elision": False,
            }
            if kw.get("opt", True)
            else None
        ),
        "trace": {
            "enabled": bool(kw.get("trace", False)),
            "mode": "digest",
            "include_edges": True,
        },
    }


WAT = {
    "nan": """(module
  (func (export "run") (result i32)
    f32.const 0
    f32.const 0
    f32.div
    i32.reinterpret_f32))
""",
    "loop": """(module
  (func (export "run") (param $n i32) (result i32)
    (local $i i32) (local $acc i32)
    i32.const 0 local.set $i
    block
      loop
        local.get $i local.get $n i32.ge_u br_if 1
        local.get $acc local.get $i i32.add local.set $acc
        local.get $i i32.const 1 i32.add local.set $i
        br 0
      end
    end
    local.get $acc))
""",
    "rec": """(module
  (func $rec (param $n i32) (result i32)
    local.get $n i32.eqz
    if (result i32)
      i32.const 0
    else
      local.get $n i32.const 1 i32.sub call $rec
      local.get $n i32.add
    end)
  (func (export "run") (param $n i32) (result i32)
    local.get $n call $rec))
""",
    "tail": """(module
  (func $sum (param $n i32) (param $acc i32) (result i32)
    local.get $n i32.eqz
    if (result i32)
      local.get $acc
    else
      local.get $n i32.const 1 i32.sub
      local.get $acc local.get $n i32.add
      return_call $sum
    end)
  (func (export "run") (param $n i32) (result i32)
    local.get $n i32.const 0 call $sum))
""",
    "mem": """(module
  (memory 1)
  (func (export "run") (result i32)
    i32.const -1
    memory.grow))
""",
    "trace": """(module
  (func (export "run") (param $n i32) (result i32)
    (local $i i32) (local $acc i32)
    i32.const 0 local.set $i
    block
      loop
        local.get $i local.get $n i32.ge_u br_if 1
        local.get $i i32.const 1 i32.and
        if
          local.get $acc local.get $i i32.add local.set $acc
        else
          local.get $acc i32.const 1 i32.add local.set $acc
        end
        local.get $i i32.const 1 i32.add local.set $i
        br 0
      end
    end
    local.get $acc))
""",
}


def v8_run(wasm, invoke="run", args=(), env_extra=None):
    env = dict(os.environ)
    env.update({k: str(v) for k, v in (env_extra or {}).items()})
    proc = run(["node", V8_EXEC, wasm, invoke, *map(str, args)], env=env)
    if proc.returncode != 0:
        raise Failure("v8_exec exited %d: %s" % (proc.returncode, proc.stderr[:300]))
    line = proc.stdout.strip().splitlines()[-1] if proc.stdout.strip() else ""
    try:
        return json.loads(line)
    except ValueError as error:
        raise Failure("v8_exec did not emit JSON: %r" % line[:200]) from error


def wasm5_run(wasm5, wasm, invoke="run", args=()):
    proc = run([wasm5, wasm, "--invoke", invoke, *map(str, args)])
    if proc.returncode != 0:
        raise Failure("wasm5 exited %d: %s" % (proc.returncode, proc.stderr[:300]))
    lines = [ln.strip() for ln in proc.stdout.splitlines() if ln.strip()]
    if not lines:
        raise Failure("wasm5 printed no result")
    return lines[-1]


def find_engine(env_var, binary_name):
    configured = os.environ.get(env_var)
    if configured is not None and configured != "":
        candidate = pathlib.Path(configured)
        return str(candidate) if candidate.is_file() and os.access(candidate, os.X_OK) else None
    return shutil.which(binary_name)


def detect_engines():
    engines = {}

    node = shutil.which("node")
    if node:
        engines["v8 (node)"] = {
            "available": True,
            "detail": "%s, %s" % (node, (run([node, "--version"]).stdout or "").strip()),
        }
    else:
        engines["v8 (node)"] = {"available": False, "detail": "node not on PATH"}

    wasm5 = find_engine("LIWENFUEL_WASM5", "wasm5")
    engines["wasm5"] = (
        {"available": True, "detail": wasm5}
        if wasm5
        else {"available": False, "detail": "wasm5 not set (LIWENFUEL_WASM5) or on PATH"}
    )

    wasmoon = find_engine("LIWENFUEL_WASMOON", "wasmoon")
    if not wasmoon and not os.environ.get("LIWENFUEL_WASMOON"):
        probe = run(["node", "-e", "process.stdout.write(require.resolve('wasmoon'))"])
        if probe.returncode == 0 and probe.stdout.strip():
            wasmoon = probe.stdout.strip()
    engines["wasmoon"] = (
        {"available": True, "detail": wasmoon}
        if wasmoon
        else {"available": False, "detail": "wasmoon not set (LIWENFUEL_WASMOON), on PATH, or in node_modules"}
    )

    wasmtime = find_engine("LIWENFUEL_WASMTIME", "wasmtime")
    if wasmtime:
        engines["wasmtime"] = {"available": True, "detail": wasmtime}
    elif os.environ.get("LIWENFUEL_WASMTIME"):
        engines["wasmtime"] = {
            "available": False,
            "detail": "LIWENFUEL_WASMTIME is not an executable file",
        }
    else:
        probe = run(
            [sys.executable, "-c",
             "import importlib.metadata as m; print(m.version('wasmtime'))"]
        )
        if probe.returncode == 0 and probe.stdout.strip():
            engines["wasmtime"] = {
                "available": True,
                "detail": "python wasmtime %s" % probe.stdout.strip(),
            }
        else:
            engines["wasmtime"] = {
                "available": False,
                "detail": "no wasmtime CLI (LIWENFUEL_WASMTIME or PATH) and no Python wasmtime package",
            }
    return engines


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", type=pathlib.Path, default=DEFAULT_CLI)
    parser.add_argument("--keep", action="store_true")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)

    cli = args.cli.resolve()
    if not cli.is_file():
        parser.exit(2, "missing CLI: %s\nbuild it with: moon build --target native cmd/liwenfuel\n" % cli)
    for tool in ("wasm-tools", "node"):
        if not shutil.which(tool):
            parser.exit(2, "missing required tool: %s\n" % tool)

    work = pathlib.Path(tempfile.mkdtemp(prefix="crosscheck-v2-"))
    engines = detect_engines()
    checks = {}
    details = {}
    failures = []

    def need(engine):
        return engines.get(engine, {}).get("available", False)

    def record(dim, engine, value, detail):
        checks.setdefault(dim, {})[engine] = value
        details.setdefault(dim, {})[engine] = detail

    try:
        # Compile fixtures and govern each for the dimension it exercises.
        src = {}
        for name, wat in WAT.items():
            wat_path = work / (name + ".wat")
            wat_path.write_text(wat)
            wasm_path = work / (name + ".wasm")
            proc = run(["wasm-tools", "parse", wat_path, "-o", wasm_path])
            if proc.returncode != 0:
                raise Failure("wasm-tools parse failed for %s: %s" % (name, proc.stderr[:300]))
            src[name] = wasm_path

        specs = {
            "nan": policy_json(),
            "loop": policy_json(opt=False),
            "rec": policy_json(opt=False),
            "tail": policy_json(opt=False),
            "mem": policy_json(opt=False, max_pages=4),
            "trace": policy_json(opt=False, trace=True),
        }
        governed = {}
        for name, spec in specs.items():
            ppath = work / (name + ".policy.json")
            ppath.write_text(json.dumps(spec, sort_keys=True))
            dst = work / (name + ".gov.wasm")
            cli_govern(cli, src[name], dst, ppath)
            governed[name] = dst

        # D1: return value and canonical NaN bits.
        v8_nan = v8_run(governed["nan"], "run", (), {"LF_START_FUEL": START_FUEL})
        v8_bits = int(v8_nan.get("result"))
        if v8_bits != NAN32_CANON:
            failures.append("D1 v8: NaN bits 0x%08x != 0x%08x" % (v8_bits, NAN32_CANON))
        record("D1", "v8 (node)", "ok" if v8_bits == NAN32_CANON else "FAIL",
               "0x%08x" % v8_bits)
        if need("wasm5"):
            w5_bits = int(wasm5_run(engines["wasm5"]["detail"], governed["nan"], "run"))
            ok = w5_bits == NAN32_CANON
            if not ok:
                failures.append("D1 wasm5: NaN bits 0x%08x" % w5_bits)
            record("D1", "wasm5", "ok" if ok else "FAIL", "0x%08x" % w5_bits)

        # D2: fuel ledger and the exact cutoff.
        base = v8_run(governed["loop"], "run", [10], {"LF_START_FUEL": START_FUEL})
        fuel_used = int(base["fuelBefore"]) - int(base["fuel"])
        at_f = v8_run(governed["loop"], "run", [10],
                      {"LF_START_FUEL": START_FUEL, "LF_BUDGET": fuel_used})
        below = v8_run(governed["loop"], "run", [10],
                       {"LF_START_FUEL": START_FUEL, "LF_BUDGET": fuel_used - 1})
        ok = (
            at_f.get("class") == "completed"
            and int(at_f.get("fuel", -1)) == 0
            and below.get("trapped") is True
            and below.get("status") == 1
            and below.get("class") == "fuel_exhausted"
        )
        if not ok:
            failures.append(
                "D2 v8: F=%d completes=%s fuel=%s; F-1 status=%s class=%s"
                % (fuel_used, at_f.get("class"), at_f.get("fuel"),
                   below.get("status"), below.get("class"))
            )
        record("D2", "v8 (node)", "ok" if ok else "FAIL",
               "F=%d, F-1 -> G_STATUS 1" % fuel_used)
        for engine in ("wasm5", "wasmoon", "wasmtime"):
            if need(engine):
                record("D2", engine, "n/o", "no post-call ledger through this interface")

        # D3: stack depth D vs D+1, plus the 10,000-deep return_call chain.
        minimal = None
        for depth in range(1, 65):
            probe = v8_run(governed["rec"], "run", [8],
                           {"LF_START_FUEL": START_FUEL, "LF_DEPTH": depth})
            if not probe.get("trapped"):
                minimal = depth
                break
        if minimal is None:
            failures.append("D3 v8: run(8) never completed within LF_DEPTH 64")
            record("D3", "v8 (node)", "FAIL", "no completing depth <= 64")
        else:
            deeper = v8_run(governed["rec"], "run", [9],
                            {"LF_START_FUEL": START_FUEL, "LF_DEPTH": minimal})
            tail = v8_run(governed["tail"], "run", [10000],
                          {"LF_START_FUEL": START_FUEL, "LF_DEPTH": 8})
            ok = (
                deeper.get("trapped") is True
                and deeper.get("status") == 2
                and tail.get("class") == "completed"
                and int(tail.get("result")) == 50005000
            )
            if not ok:
                failures.append(
                    "D3 v8: D=%d; D+1 requirement status=%s; tail-10000 class=%s result=%s"
                    % (minimal, deeper.get("status"), tail.get("class"), tail.get("result"))
                )
            record("D3", "v8 (node)", "ok" if ok else "FAIL",
                   "D=%d, D+1 -> G_STATUS 2, return_call 10000 -> 50005000" % minimal)
        if need("wasm5"):
            tail_text = wasm5_run(engines["wasm5"]["detail"], governed["tail"], "run", [10000])
            ok = tail_text == "50005000"
            if not ok:
                failures.append("D3 wasm5: return_call 10000 -> %s" % tail_text)
            record("D3", "wasm5", "ok" if ok else "FAIL",
                   "return_call 10000 -> %s (depth status n/o)" % tail_text)
        for engine in ("wasmoon", "wasmtime"):
            if need(engine):
                record("D3", engine, "n/o", "no depth-limit hook through this interface")

        # D4: memory quota (CM-14.1 charges requested work before quota check).
        # With fuel above 200 + 0xFFFFFFFF*8192 (~35.18T), the grow reaches the
        # quota guard and yields G_STATUS 3; with 100M fuel, dynamic charging
        # exhausts fuel first and yields G_STATUS 1.
        mem_quota_fuel = 40_000_000_000_000
        mem = v8_run(governed["mem"], "run", (),
                     {"LF_START_FUEL": START_FUEL, "LF_BUDGET": mem_quota_fuel,
                      "LF_MEM_PAGES": 1})
        mem_cm14 = v8_run(governed["mem"], "run", (),
                          {"LF_START_FUEL": START_FUEL, "LF_MEM_PAGES": 1})
        ok = (
            mem.get("trapped") is True and mem.get("status") == 3
            and mem_cm14.get("trapped") is True and mem_cm14.get("status") == 1
        )
        if not ok:
            failures.append(
                "D4 v8: 40T status=%s class=%s; 100M(CM-14.1) status=%s class=%s"
                % (mem.get("status"), mem.get("class"),
                   mem_cm14.get("status"), mem_cm14.get("class"))
            )
        record("D4", "v8 (node)", "ok" if ok else "FAIL",
               "memory.grow(0xFFFFFFFF): 40T -> G_STATUS 3, 100M -> G_STATUS 1 (CM-14.1)")
        for engine in ("wasm5", "wasmoon", "wasmtime"):
            if need(engine):
                record("D4", engine, "n/o", "no memory-cap hook through this interface")

        # D5: trace-v1 digest and edge counter.
        t16a = v8_run(governed["trace"], "run", [16],
                      {"LF_START_FUEL": START_FUEL, "LF_TRACE": 1})
        t16b = v8_run(governed["trace"], "run", [16],
                      {"LF_START_FUEL": START_FUEL, "LF_TRACE": 1})
        t8 = v8_run(governed["trace"], "run", [8],
                    {"LF_START_FUEL": START_FUEL, "LF_TRACE": 1})
        h16a, h16b, h8 = t16a.get("traceHash"), t16b.get("traceHash"), t8.get("traceHash")
        e16 = t16a.get("traceEdges")
        ok = (
            h16a is not None and e16 is not None
            and h16a == h16b
            and h16a != h8
            and int(e16) > 0
        )
        if not ok:
            failures.append(
                "D5 v8: hash16=%s/%s hash8=%s edges=%s" % (h16a, h16b, h8, e16)
            )
        record("D5", "v8 (node)", "ok" if ok else "FAIL",
               "hash=%s edges=%s, path-sensitive" % (h16a, e16))
        for engine in ("wasm5", "wasmoon", "wasmtime"):
            if need(engine):
                record("D5", engine, "n/o", "trace globals are not exposed by this interface")

        # Mark engines that were detected but had no adapter exercised.
        for engine in ("wasmoon", "wasmtime"):
            if need(engine):
                for dim in ("D1", "D2", "D3", "D4", "D5"):
                    checks.setdefault(dim, {}).setdefault(engine, "n/a")
                    details.setdefault(dim, {}).setdefault(
                        engine, "engine detected but no adapter for this dimension")

        if args.json:
            print(json.dumps({
                "engines": engines,
                "checks": checks,
                "details": details,
                "failures": failures,
                "ok": not failures,
            }, indent=2, sort_keys=True))
        else:
            print("engines")
            for name, info in engines.items():
                print("  %-12s %-11s %s"
                      % (name, "available" if info["available"] else "unavailable",
                         info["detail"]))
            print()
            print("%-4s %-14s %-14s %-14s %-14s %-14s"
                  % ("", "v8 (node)", "wasm5", "wasmoon", "wasmtime", "detail"))
            for dim in ("D1", "D2", "D3", "D4", "D5"):
                row = []
                for engine in ("v8 (node)", "wasm5", "wasmoon", "wasmtime"):
                    if not need(engine):
                        row.append("-")
                    else:
                        row.append(checks.get(dim, {}).get(engine, "-"))
                detail = details.get(dim, {}).get("v8 (node)", "")
                print("%-4s %-14s %-14s %-14s %-14s %s"
                      % (dim, row[0], row[1], row[2], row[3], detail))
            print()
            print("D1 canonical NaN   D2 fuel cutoff   D3 stack depth   "
                  "D4 memory quota   D5 trace-v1")
            print("ok = verified, n/o = not observable through that engine, "
                  "n/a = engine detected but no adapter, - = unavailable")
            print()
            if failures:
                print("crosscheck_v2: FAIL")
                for item in failures:
                    print("  " + item)
            else:
                observed = sum(
                    1 for dim in checks.values() for v in dim.values() if v == "ok"
                )
                print("crosscheck_v2: PASS (%d observable checks passed)" % observed)
        return 0 if not failures else 1
    finally:
        if args.keep:
            print("crosscheck_v2: work directory %s" % work, file=sys.stderr)
        else:
            shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
