#!/usr/bin/env python3
"""LFS-2 reproducible benchmark suite B-1..B-6 (Doc 10 §4).

Every number in _build/evidence/benchmark-v2.md is measured by this run:

  B-1  1,000,000 host->wasm calls to a short leaf function; original vs
       Strict vs Coalesced(B=0) vs Coalesced(B=16)+leaf-stack elision
  B-2  10,000,000-iteration integer hash loop; Strict vs Loop-Consolidated
  B-3  float loop with 8 canonicalization sites; naive vs lattice elision,
       call-site count and runtime
  B-4  the five MoonBit wasm-gc business programs; gc-restricted-2 baseline
       vs Exact Coalescing, plus the independent V5 check
  B-5  1,070,954 B synthetic module; govern / verify_v2 / bound_v2 p50/p95
       and size inflation (release CLI when built, otherwise --cli)
  B-6  the bundled Studio core on a ~50 KB module; web_govern +
       web_verify_v2 end-to-end

Timings are wall clock in milliseconds. In-process V8 timings come from
script/bench_v8.mjs (the timer wraps only the exported calls, never
instantiation); CLI stage timings include process startup and are reported
as p50/p95 over repeated runs. Targets are the acceptance values in Doc 10;
they are reported, not used to turn a successful measurement into an error.

Usage: python3 script/benchmark_v2.py [--cli PATH] [--keep] [--json]
Exit: 0 measurements completed, 1 a fixture or measurement failed, 2 missing
      CLI or required tool.
"""

from __future__ import annotations

import argparse
import datetime
import json
import os
import pathlib
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent
DEBUG_CLI = ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
RELEASE_CLI = ROOT / "_build/native/release/build/cmd/liwenfuel/liwenfuel.exe"
V8_BENCH = HERE / "bench_v8.mjs"
WEB_BENCH = HERE / "bench_web_core.mjs"
GEN_LARGE = ROOT / "tests/large/gen_large.py"
OUT_MD = ROOT / "_build/evidence/benchmark-v2.md"
OUT_JSON = ROOT / "_build/evidence/benchmark-v2.json"


class Failure(Exception):
    pass


def run(argv, timeout=300):
    return subprocess.run(
        [str(a) for a in argv], capture_output=True, text=True, timeout=timeout
    )


def percentile(values, q):
    ordered = sorted(values)
    return ordered[min(len(ordered) - 1, int(q * len(ordered)))]


def summarize(samples):
    return {
        "samples": [round(x, 4) for x in samples],
        "p50": round(percentile(samples, 0.5), 4),
        "p95": round(percentile(samples, 0.95), 4),
    }


def timed(argv, warmup=1, samples=9):
    for _ in range(warmup):
        proc = run(argv)
        if proc.returncode != 0:
            raise Failure("warmup failed: %s\n%s" % (" ".join(map(str, argv)), proc.stderr[:400]))
    wall = []
    last = None
    for _ in range(samples):
        started = time.perf_counter()
        last = run(argv)
        wall.append((time.perf_counter() - started) * 1000.0)
        if last.returncode != 0:
            raise Failure("run failed: %s\n%s" % (" ".join(map(str, argv)), last.stderr[:400]))
    return summarize(wall), last


def policy(opt=None, *, nan=False, stack=True, start_fuel=4_000_000_000,
           max_pages=64, trace=False):
    return {
        "schema_version": "policy-v1",
        "fuel": {"enforcement": "strict", "start_fuel": start_fuel,
                 "max_segment_cost": 1000},
        "memory_quota": {"max_pages": max_pages, "on_exceed": "trap_status",
                         "enforce_static_initial": True},
        "table_quota": {"max_elems": 1024, "on_exceed": "trap_status"},
        "stack_depth": ({"mode": "unit_depth", "max_limit": 256,
                         "elide_leaf": bool(opt and opt.get("leaf_stack_elision"))}
                        if stack else None),
        "determinism": {"canonicalize_nan": nan,
                        "reject_nondet_imports": True,
                        "reject_mutable_imported_globals": True,
                        "forbid_floats": False},
        "capability": {"allow_modules": [], "deny_modules": [], "deny_patterns": [],
                       "max_imported_functions": 1024,
                       "forbid_start_function": False,
                       "forbid_mutable_imported_globals": True},
        "opt": opt,
        "trace": {"enabled": trace, "mode": "digest", "include_edges": True},
    }


STRICT = policy(None)
C0 = policy({"coalesce": True, "max_coalesce_slack": 0, "loop_consolidate": False,
             "leaf_stack_elision": False, "nan_lattice_elision": False})
C16 = policy({"coalesce": True, "max_coalesce_slack": 16, "loop_consolidate": False,
              "leaf_stack_elision": True, "nan_lattice_elision": False})
LOOP = policy({"coalesce": True, "max_coalesce_slack": 16, "loop_consolidate": True,
               "leaf_stack_elision": True, "nan_lattice_elision": False})
NAN_NAIVE = policy(None, nan=True)
NAN_LATTICE = policy({"coalesce": False, "max_coalesce_slack": 16,
                      "loop_consolidate": False, "leaf_stack_elision": False,
                      "nan_lattice_elision": True}, nan=True)

WAT_CALL1M = """(module
  (func $leaf (param $x i32) (result i32)
    local.get $x
%s)
  (func (export "run") (result i32)
    i32.const 7
    call $leaf
    i32.const 3
    i32.mul))
""" % ("\n".join(["    i32.const 1\n    i32.add"] * 10))

WAT_NUMERIC = """(module
  (func (export "run") (param $n i32) (result i32)
    (local $i i32) (local $h i32)
    i32.const 0 local.set $i
    i32.const 2166136261 local.set $h
    block
      loop
        local.get $i local.get $n i32.ge_u br_if 1
        local.get $h local.get $i i32.xor
        i32.const 16777619 i32.mul local.set $h
        local.get $h i32.const 13 i32.rotl local.set $h
        local.get $h local.get $i i32.add local.set $h
        local.get $i i32.const 1 i32.add local.set $i
        br 0
      end
    end
    local.get $h))
"""

WAT_NAN32 = """(module
  (func (export "run") (result i32)
    f32.const 0
    f32.const 0
    f32.div
    i32.reinterpret_f32))
"""


def float_wat():
    elidable = "\n".join("""        local.get $x
        local.get $y
        f32.add
        f32.const 0.5
        f32.lt
        local.get $acc
        i32.add
        local.set $acc""" for _ in range(4))
    kept = "\n".join("""        local.get $z
        f64.const 1.25
        f64.mul
        local.set $z""" for _ in range(4))
    return """(module
  (func (export "run") (param $n i32) (result i32)
    (local $i i32) (local $acc i32) (local $x f32) (local $y f32) (local $z f64)
    i32.const 0 local.set $i
    i32.const 0 local.set $acc
    f32.const 1.5 local.set $x
    f32.const 2.5 local.set $y
    f64.const 3.5 local.set $z
    block
      loop
        local.get $i local.get $n i32.ge_u br_if 1
%s
%s
        local.get $i i32.const 1 i32.add local.set $i
        br 0
      end
    end
    local.get $acc))
""" % (elidable, kept)


def compile_wat(work, name, text):
    wat_path = work / (name + ".wat")
    wasm_path = work / (name + ".wasm")
    wat_path.write_text(text)
    proc = run(["wasm-tools", "parse", wat_path, "-o", wasm_path])
    if proc.returncode != 0:
        raise Failure("wasm-tools parse failed for %s: %s" % (name, proc.stderr[:300]))
    return wasm_path


def govern(cli, src, dst, policy_obj, witness=None, cert=None):
    ppath = dst.with_suffix(".policy.json")
    ppath.write_text(json.dumps(policy_obj, sort_keys=True))
    argv = [cli, "govern", src, "-o", dst, "--policy", ppath, "--json"]
    if witness:
        argv += ["--witness", witness]
    if cert:
        argv += ["--cert-out", cert]
    proc = run(argv)
    if proc.returncode != 0:
        raise Failure("govern failed for %s: %s" % (src, proc.stderr[:400]))
    report = json.loads(proc.stdout)
    if report.get("ok") is not True:
        raise Failure("govern self-check failed for %s" % src)
    return report


def bench_v8(wasm, export, args, iters, samples=11, warmup=1):
    node = shutil.which("node")
    if not node:
        raise Failure("node is required for the runtime benchmarks")
    argv = [node, V8_BENCH, wasm, export, json.dumps(args),
            "--iters", str(iters), "--samples", str(samples), "--warmup", str(warmup)]
    proc = run(argv, timeout=600)
    if proc.returncode != 0:
        raise Failure("bench_v8 failed for %s: %s" % (wasm, proc.stderr[:400] or proc.stdout[:400]))
    data = json.loads(proc.stdout.strip().splitlines()[-1])
    if data.get("ok") is not True:
        raise Failure("bench_v8 reported %s" % data)
    return data


def count_canon_calls(path):
    proc = run(["wasm-tools", "print", path])
    if proc.returncode != 0:
        raise Failure("wasm-tools print failed for %s" % path)
    text = proc.stdout
    helpers = {}
    for match in re.finditer(
        r"\(func \(;(\d+);\) \(type \d+\) \(param (f32|f64)\) \(result \2\)", text
    ):
        helpers[match.group(1)] = match.group(2)
    counts = {}
    for match in re.finditer(r"call (\d+)", text):
        idx = match.group(1)
        if idx in helpers:
            counts[helpers[idx]] = counts.get(helpers[idx], 0) + 1
    return counts, sum(counts.values())


def find_engine(env_var, binary_name):
    configured = os.environ.get(env_var)
    if configured is not None and configured != "":
        candidate = pathlib.Path(configured)
        return str(candidate) if candidate.is_file() and os.access(candidate, os.X_OK) else None
    return shutil.which(binary_name)


def engine_versions():
    info = {}
    node = shutil.which("node")
    info["node"] = (run([node, "--version"]).stdout or "").strip() if node else "unavailable"
    moon = shutil.which("moon")
    if moon:
        proc = run([moon, "version"])
        info["moon"] = (proc.stdout or proc.stderr).strip().splitlines()[0] if (proc.stdout or proc.stderr).strip() else "present"
    else:
        info["moon"] = "unavailable"
    info["wasm5"] = "available" if find_engine("LIWENFUEL_WASM5", "wasm5") else "unavailable"
    info["wasmoon"] = "available" if find_engine("LIWENFUEL_WASMOON", "wasmoon") else "unavailable"
    info["wasmtime"] = "available" if find_engine("LIWENFUEL_WASMTIME", "wasmtime") else "unavailable"
    try:
        cpu = run(["sysctl", "-n", "machdep.cpu.brand_string"]).stdout.strip()
    except Exception:
        cpu = ""
    info["cpu"] = cpu or platform.processor() or "unknown"
    info["os"] = platform.platform()
    return info


def rel(path):
    try:
        return str(pathlib.Path(path).resolve().relative_to(ROOT))
    except ValueError:
        return str(path)


def write_markdown(results):
    eng = results["engines"]
    b = results["suites"]
    lines = []
    lines.append("# LFS-2 benchmark v2: B-1..B-6")
    lines.append("")
    lines.append("Generated by `python3 script/benchmark_v2.py` on %s."
                 % results["generated_at"])
    lines.append("Every value below was measured in that run; the raw samples are in "
                 "`_build/evidence/benchmark-v2.json`.")
    lines.append("")
    lines.append("## Environment")
    lines.append("")
    lines.append("```")
    lines.append("os:     %s" % eng["os"])
    lines.append("cpu:    %s" % eng["cpu"])
    lines.append("node:   %s" % eng["node"])
    lines.append("moon:   %s" % eng["moon"])
    lines.append("cli:    %s (stage timings)" % rel(results["cli"]["stage"]))
    lines.append("wasm5:  %s" % eng["wasm5"])
    lines.append("wasmoon:%s" % eng["wasmoon"])
    lines.append("wasmtime:%s" % eng["wasmtime"])
    lines.append("```")
    lines.append("")
    lines.append("Runtime timings are in-process V8 (Node) wall clock from "
                 "`script/bench_v8.mjs`; the timer wraps only the exported calls. "
                 "CLI stage timings include process startup and report p50/p95 over "
                 "repeated runs. B-4 sizes are exact byte counts. An unavailable "
                 "engine is reported as such, never estimated.")
    lines.append("")
    lines.append("## B-1: hot short calls (1,000,000 host calls)")
    lines.append("")
    lines.append("Each of 1,000,000 host calls invokes `run`, which calls one leaf "
                 "function containing ten `i32.add` operations.")
    lines.append("")
    lines.append("| variant | p50 (ms) | p95 (ms) | ratio vs original |")
    lines.append("| --- | ---: | ---: | ---: |")
    for key, label in (("original", "original"), ("strict", "Strict"),
                       ("coalesced_b0", "Coalesced(B=0)"),
                       ("coalesced_b16", "Coalesced(B=16) + leaf elision")):
        row = b["B-1"][key]
        ratio = row["p50"] / b["B-1"]["original"]["p50"] if b["B-1"]["original"]["p50"] else 0
        lines.append("| %s | %.3f | %.3f | %.2fx |" % (label, row["p50"], row["p95"], ratio))
    lines.append("")
    if eng["wasmoon"] == "available":
        lines.append("Target: %s." % b["B-1"]["target"])
    else:
        lines.append("Target: %s. wasmoon is unavailable in this environment; its "
                     "<= 1.35x target is not measured." % b["B-1"]["target"])
    lines.append("")
    lines.append("## B-2: numeric loop (10,000,000 iterations)")
    lines.append("")
    lines.append("| variant | p50 (ms) | p95 (ms) | ratio vs original |")
    lines.append("| --- | ---: | ---: | ---: |")
    for key, label in (("original", "original"), ("strict", "Strict"),
                       ("loop_consolidated", "Loop-Consolidated + B=16")):
        row = b["B-2"][key]
        ratio = row["p50"] / b["B-2"]["original"]["p50"] if b["B-2"]["original"]["p50"] else 0
        lines.append("| %s | %.3f | %.3f | %.2fx |" % (label, row["p50"], row["p95"], ratio))
    lines.append("")
    lines.append("Overhead reduction against Strict: **%s%%**. Target: %s."
                 % (b["B-2"]["savings_vs_strict_pct"], b["B-2"]["target"]))
    lines.append("")
    lines.append("## B-3: NaN canonicalization elision")
    lines.append("")
    lines.append("| variant | canonicalization calls | elided sites | runtime p50 (ms) |")
    lines.append("| --- | ---: | ---: | ---: |")
    for key, label in (("naive", "naive (all sites)"),
                       ("lattice", "lattice elision `opt-v1`")):
        row = b["B-3"][key]
        lines.append("| %s | %d | %d | %.3f |"
                     % (label, row["canon_calls"], row["elided_sites"],
                        row["runtime"]["p50"]))
    lines.append("")
    lines.append("Eliminated **%s%%** of canonicalization calls (target: %s). "
                 "Canonical NaN bits: V8 `0x%08x`, wasm5 `%s`, expected `0x%08x`."
                 % (b["B-3"]["eliminated_pct"], b["B-3"]["target"],
                    b["B-3"]["canonical_nan"]["v8"],
                    ("0x%08x" % b["B-3"]["canonical_nan"]["wasm5"])
                    if b["B-3"]["canonical_nan"]["wasm5"] is not None else "unavailable",
                    b["B-3"]["canonical_nan"]["expected"]))
    lines.append("")
    lines.append("## B-4: five MoonBit wasm-gc business programs")
    lines.append("")
    lines.append("| program | original (B) | gc-restricted-2 (B) | ratio | "
                 "Exact Coalescing (B) | ratio | V5 check p50 (ms) |")
    lines.append("| --- | ---: | ---: | ---: | ---: | ---: | ---: |")
    for row in b["B-4"]["programs"]:
        lines.append("| %s | %d | %d | %.3fx | %d | %.3fx | %.2f |"
                     % (row["name"], row["original_bytes"], row["baseline_bytes"],
                        row["baseline_ratio"], row["exact_bytes"],
                        row["exact_ratio"], row["v5_check"]["p50"]))
    lines.append("")
    lines.append("Target: %s." % b["B-4"]["target"])
    lines.append("")
    lines.append("## B-5: 1,070,954 B synthetic module")
    lines.append("")
    lines.append("| stage | p50 (ms) | p95 (ms) |")
    lines.append("| --- | ---: | ---: |")
    for key, label in (("govern", "govern (with opt-v1)"),
                       ("verify_v2", "verify_v2"), ("bound_v2", "bound_v2")):
        row = b["B-5"][key]
        lines.append("| %s | %.1f | %.1f |" % (label, row["p50"], row["p95"]))
    lines.append("")
    lines.append("Input %d B, governed %d B, inflation **%.3fx**. Target: %s."
                 % (b["B-5"]["module_bytes"], b["B-5"]["governed_bytes"],
                    b["B-5"]["inflation"], b["B-5"]["target"]))
    lines.append("")
    lines.append("## B-6: Studio web core on a 50 KB module")
    lines.append("")
    lines.append("| stage | p50 (ms) | p95 (ms) |")
    lines.append("| --- | ---: | ---: |")
    lines.append("| web_govern | %.3f | %.3f |"
                 % (b["B-6"]["govern"]["p50"], b["B-6"]["govern"]["p95"]))
    lines.append("| web_verify_v2 | %.3f | %.3f |"
                 % (b["B-6"]["verify_v2"]["p50"], b["B-6"]["verify_v2"]["p95"]))
    lines.append("| **total p50** | **%.3f** | |" % b["B-6"]["total_p50"])
    lines.append("")
    lines.append("Module size %d B. Target: %s."
                 % (b["B-6"]["module_bytes"], b["B-6"]["target"]))
    lines.append("")
    lines.append("## Verdicts")
    lines.append("")
    lines.append("| suite | status | measurement |")
    lines.append("| --- | --- | --- |")
    for row in results["verdicts"]:
        lines.append("| %s | %s | %s |" % (row["suite"], row["status"], row["detail"]))
    lines.append("")
    lines.append("The status column compares the measurement with the Doc 10 "
                 "acceptance target. A missed target is reported as `FAIL` with the "
                 "measured value; the harness itself exits 0 once all measurements "
                 "completed.")
    lines.append("")
    lines.append("## Reproduction")
    lines.append("")
    lines.append("```")
    lines.append("moon build --target native --release cmd/liwenfuel")
    lines.append("python3 script/benchmark_v2.py")
    lines.append("```")
    lines.append("")
    OUT_MD.write_text("\n".join(lines))


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", type=pathlib.Path, default=DEBUG_CLI)
    parser.add_argument("--keep", action="store_true")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)

    cli = args.cli.resolve()
    if not cli.is_file():
        parser.exit(2, "missing CLI: %s\nbuild it with: moon build --target native cmd/liwenfuel\n" % cli)
    for tool in ("node", "wasm-tools"):
        if not shutil.which(tool):
            parser.exit(2, "missing required tool: %s\n" % tool)

    stage_cli = RELEASE_CLI if RELEASE_CLI.is_file() else cli
    work = pathlib.Path(tempfile.mkdtemp(prefix="benchmark-v2-"))
    results = {"schema_version": "benchmark-v2",
               "generated_at": datetime.datetime.now().astimezone().isoformat(),
               "engines": engine_versions(),
               "cli": {"debug": str(cli), "stage": str(stage_cli)},
               "suites": {}}
    try:
        # ---------------- B-1 ----------------
        hot = compile_wat(work, "call1m", WAT_CALL1M)
        b1 = {}
        original = bench_v8(hot, "run", [], 1_000_000, samples=11, warmup=1)
        b1["original"] = summarize(original["samples"])
        for name, pol in (("strict", STRICT), ("coalesced_b0", C0), ("coalesced_b16", C16)):
            dst = work / ("call1m.%s.wasm" % name)
            govern(stage_cli, hot, dst, pol)
            data = bench_v8(dst, "run", [], 1_000_000, samples=11, warmup=1)
            b1[name] = summarize(data["samples"])
            if int(data["result"]) != int(original["result"]):
                raise Failure("B-1 result mismatch for %s" % name)
        b1["ratio_b16"] = round(b1["coalesced_b16"]["p50"] / b1["original"]["p50"], 3)
        b1["ratio_strict"] = round(b1["strict"]["p50"] / b1["original"]["p50"], 3)
        wasmoon_note = ("wasmoon <= 1.35x" if results["engines"]["wasmoon"] == "available"
                        else "wasmoon <= 1.35x; wasmoon unavailable")
        b1["target"] = "V8 <= 1.55x (%s)" % wasmoon_note
        results["suites"]["B-1"] = b1

        # ---------------- B-2 ----------------
        numeric = compile_wat(work, "numeric", WAT_NUMERIC)
        b2 = {}
        orig2 = bench_v8(numeric, "run", [10_000_000], 1, samples=15, warmup=5)
        b2["original"] = summarize(orig2["samples"])
        for name, pol in (("strict", STRICT), ("loop_consolidated", LOOP)):
            dst = work / ("numeric.%s.wasm" % name)
            govern(stage_cli, numeric, dst, pol)
            data = bench_v8(dst, "run", [10_000_000], 1, samples=15, warmup=5)
            b2[name] = summarize(data["samples"])
            if int(data["result"]) != int(orig2["result"]):
                raise Failure("B-2 result mismatch for %s" % name)
        overhead_strict = b2["strict"]["p50"] - b2["original"]["p50"]
        overhead_opt = b2["loop_consolidated"]["p50"] - b2["original"]["p50"]
        b2["savings_vs_strict_pct"] = (
            round(100.0 * (overhead_strict - overhead_opt) / overhead_strict, 1)
            if overhead_strict > 0 else None
        )
        b2["ratio_opt"] = round(b2["loop_consolidated"]["p50"] / b2["original"]["p50"], 3)
        b2["target"] = "overhead reduction 40%-65%, ratio <= 1.45x"
        results["suites"]["B-2"] = b2

        # ---------------- B-3 ----------------
        float_src = compile_wat(work, "float", float_wat())
        b3 = {}
        counts = {}
        for name, pol in (("naive", NAN_NAIVE), ("lattice", NAN_LATTICE)):
            dst = work / ("float.%s.wasm" % name)
            report = govern(stage_cli, float_src, dst, pol)
            witness = json.loads(report["opt_witness"])
            counts[name] = {
                "canon_calls": count_canon_calls(dst)[1],
                "elided_sites": sum(len(f["elided_nan_sites"]) for f in witness["functions"]),
            }
            data = bench_v8(dst, "run", [100_000], 1, samples=11, warmup=1)
            counts[name]["runtime"] = summarize(data["samples"])
            counts[name]["result"] = data["result"]
        b3.update(counts)
        naive_calls = counts["naive"]["canon_calls"]
        lattice_calls = counts["lattice"]["canon_calls"]
        b3["eliminated_pct"] = round(
            100.0 * (naive_calls - lattice_calls) / naive_calls, 1
        ) if naive_calls else None
        # canonical NaN bits on both available engines
        nan_src = compile_wat(work, "nan32", WAT_NAN32)
        nan_gov = work / "nan32.gov.wasm"
        govern(stage_cli, nan_src, nan_gov, NAN_NAIVE)
        nan_v8 = bench_v8(nan_gov, "run", [], 1, samples=1, warmup=0)
        nan_bits = int(nan_v8["result"])
        w5 = find_engine("LIWENFUEL_WASM5", "wasm5")
        nan_w5 = None
        if w5:
            proc = run([w5, nan_gov, "--invoke", "run"])
            nan_w5 = int(proc.stdout.strip().splitlines()[-1]) if proc.returncode == 0 else None
        b3["canonical_nan"] = {"v8": nan_bits, "wasm5": nan_w5,
                               "expected": 0x7FC00000}
        if nan_bits != 0x7FC00000 or (nan_w5 is not None and nan_w5 != 0x7FC00000):
            raise Failure("B-3 canonical NaN mismatch")
        b3["target"] = "eliminate 40%-65% of redundant canonicalization calls"
        results["suites"]["B-3"] = b3

        # ---------------- B-4 ----------------
        b4 = []
        names = ["closure", "enum", "map", "nested", "string"]
        for name in names:
            src = ROOT / ("examples/moonbit_gc/business/business_%s.wasm" % name)
            if not src.is_file():
                raise Failure("missing B-4 fixture: %s" % src)
            base = work / ("%s.base.wasm" % name)
            exact = work / ("%s.exact.wasm" % name)
            for extra, dst in (([], base), (["--exact"], exact)):
                proc = run([stage_cli, "gc-instrument", src, "--profile", "gc-restricted-2",
                            *extra, "-o", dst, "--json"])
                if proc.returncode != 0:
                    raise Failure("gc-instrument failed for %s: %s" % (name, proc.stderr[:300]))
            check, last = timed(
                [stage_cli, "gc-check-instrument", src, exact,
                 "--profile", "gc-restricted-2", "--exact", "--json"], warmup=1, samples=9
            )
            check_json = json.loads(last.stdout)
            if check_json.get("ok") is not True:
                raise Failure("V5 check failed for %s" % name)
            orig_size = src.stat().st_size
            base_size = base.stat().st_size
            exact_size = exact.stat().st_size
            b4.append({
                "name": name,
                "original_bytes": orig_size,
                "baseline_bytes": base_size,
                "exact_bytes": exact_size,
                "baseline_ratio": round(base_size / orig_size, 3),
                "exact_ratio": round(exact_size / orig_size, 3),
                "v5_check": check,
            })
        results["suites"]["B-4"] = {
            "programs": b4,
            "target": "exact inflation <= 1.55x, V5 check < 15 ms",
        }

        # ---------------- B-5 ----------------
        large_dir = work / "large"
        proc = run([sys.executable, "-I", GEN_LARGE, large_dir,
                    "--functions", "2200", "--ops", "160"])
        if proc.returncode != 0:
            raise Failure("gen_large failed: %s" % proc.stderr[:300])
        large = large_dir / "large_1mib.wasm"
        govd = work / "large.gov.wasm"
        wit = work / "large.wit.json"
        cert = work / "large.cert.json"
        large_policy = work / "large.policy.json"
        large_policy.write_text(json.dumps(LOOP, sort_keys=True))
        gov_time, gov_last = timed(
            [stage_cli, "govern", large, "-o", govd, "--policy", large_policy,
             "--witness", wit, "--cert-out", cert, "--json"], warmup=1, samples=9
        )
        ver_time, ver_last = timed(
            [stage_cli, "verify", "--v2", govd, "--original", large,
             "--policy", large_policy, "--witness", wit, "--json"],
            warmup=1, samples=9
        )
        bound_time, _ = timed(
            [stage_cli, "bound", "--v2", large, "--export", "run", "--json"],
            warmup=1, samples=9
        )
        gov_json = json.loads(gov_last.stdout)
        ver_json = json.loads(ver_last.stdout)
        if gov_json.get("ok") is not True or ver_json.get("ok") is not True:
            raise Failure("B-5 govern/verify did not report ok")
        results["suites"]["B-5"] = {
            "module_bytes": large.stat().st_size,
            "governed_bytes": govd.stat().st_size,
            "inflation": round(govd.stat().st_size / large.stat().st_size, 4),
            "govern": gov_time,
            "verify_v2": ver_time,
            "bound_v2": bound_time,
            "cli": str(stage_cli),
            "target": "govern <= 600 ms, verify_v2 <= 320 ms, inflation <= 1.08x",
        }

        # ---------------- B-6 ----------------
        web_dir = work / "web"
        proc = run([sys.executable, "-I", GEN_LARGE, web_dir,
                    "--functions", "104", "--ops", "160"])
        if proc.returncode != 0:
            raise Failure("gen_large (web) failed: %s" % proc.stderr[:300])
        web_module = web_dir / "large_1mib.wasm"
        web_policy = work / "web.policy.json"
        web_policy.write_text(json.dumps(C16, sort_keys=True))
        proc = run([shutil.which("node"), WEB_BENCH, web_module, web_policy, "9"], timeout=300)
        if proc.returncode != 0:
            raise Failure("B-6 harness failed: %s" % (proc.stderr[:400] or proc.stdout[:400]))
        web = json.loads(proc.stdout.strip().splitlines()[-1])
        if web.get("ok") is not True:
            raise Failure("B-6 harness reported %s" % web)
        results["suites"]["B-6"] = {
            "module_bytes": web_module.stat().st_size,
            "govern": {"p50": round(web["govern"]["p50"], 3),
                       "p95": round(web["govern"]["p95"], 3),
                       "samples": [round(x, 3) for x in web["govern"]["raw"]]},
            "verify_v2": {"p50": round(web["verify"]["p50"], 3),
                          "p95": round(web["verify"]["p95"], 3),
                          "samples": [round(x, 3) for x in web["verify"]["raw"]]},
            "total_p50": round(web["totalP50"], 3),
            "target": "govern + verify_v2 < 80 ms",
        }

        # ---------------- verdicts ----------------
        verdicts = []
        verdicts.append(("B-1", "PASS" if b1["ratio_b16"] <= 1.55 else "FAIL",
                         "coalesced B=16 ratio %.2fx vs <= 1.55x" % b1["ratio_b16"]))
        savings = b2["savings_vs_strict_pct"]
        verdicts.append(("B-2", "PASS" if (savings is not None and savings >= 40
                                           and b2["ratio_opt"] <= 1.45) else "FAIL",
                         "overhead reduction %.1f%%, ratio %.2fx" % (savings or 0, b2["ratio_opt"])))
        verdicts.append(("B-3", "PASS" if (b3["eliminated_pct"] is not None
                                           and 40 <= b3["eliminated_pct"] <= 65) else "FAIL",
                         "eliminated %.1f%% of canonicalization calls" % (b3["eliminated_pct"] or 0)))
        b4_ok = all(row["exact_ratio"] <= 1.55 and row["v5_check"]["p50"] < 15
                    for row in b4)
        worst = max(b4, key=lambda row: row["exact_ratio"])
        verdicts.append(("B-4", "PASS" if b4_ok else "FAIL",
                         "exact inflation %.3fx-%.3fx, V5 p50 <= %.2f ms"
                         % (min(r["exact_ratio"] for r in b4), worst["exact_ratio"],
                            max(r["v5_check"]["p50"] for r in b4))))
        b5 = results["suites"]["B-5"]
        b5_ok = (b5["govern"]["p50"] <= 600 and b5["verify_v2"]["p50"] <= 320
                 and b5["inflation"] <= 1.08)
        verdicts.append(("B-5", "PASS" if b5_ok else "FAIL",
                         "govern %.1f ms, verify_v2 %.1f ms, inflation %.3fx"
                         % (b5["govern"]["p50"], b5["verify_v2"]["p50"], b5["inflation"])))
        b6 = results["suites"]["B-6"]
        verdicts.append(("B-6", "PASS" if b6["total_p50"] < 80 else "FAIL",
                         "govern + verify_v2 %.1f ms vs < 80 ms" % b6["total_p50"]))
        results["verdicts"] = [{"suite": s, "status": st, "detail": d}
                               for s, st, d in verdicts]

        # ---------------- write evidence ----------------
        OUT_JSON.write_text(json.dumps(results, indent=2, sort_keys=True) + "\n")
        write_markdown(results)
        if args.json:
            print(json.dumps(results, indent=2, sort_keys=True))
        else:
            print("benchmark_v2: B-1..B-6 measured")
            print("%-4s %-6s %s" % ("suite", "status", "detail"))
            for suite, status, detail in verdicts:
                print("%-4s %-6s %s" % (suite, status, detail))
            print()
            print("evidence: %s" % OUT_MD.relative_to(ROOT))
            print("raw JSON: %s" % OUT_JSON.relative_to(ROOT))
        return 0
    finally:
        if args.keep:
            print("benchmark_v2: work directory %s" % work, file=sys.stderr)
        else:
            shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
