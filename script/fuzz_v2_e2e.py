#!/usr/bin/env python3
"""LFS-2 end-to-end property / fuzz harness (Doc 10 §3).

Generates randomized WebAssembly modules from a fixed seed, drives them through
the real CLI (`govern`, `verify --v2`, `bound --v2`, `admit`), the two external
validators (`wasm-tools validate --features all`, wabt `wasm-validate
--enable-all`) and the V8 runtime executor (`script/v8_exec.mjs`).

Five properties:

  P1  multi-pass reverse erasure identity   govern -> verify ok, erased == M0
  P2  bounded-slack monotonicity/exactness  F_strict <= F_opt <= F_strict + K*B;
                                            B == 0 and no trap -> F_opt == F_strict
  P3  IEEE-754 canonical NaN invariant      every NaN output is canonical
  P4  bound-v2 / admit-v2 soundness          admitted budgets hold in V8
  P5  external validator pass rate           100.0% over every governed module

Exit: 0 every property holds, 1 any violation, 2 missing tool/input.
Only the standard library is used. The seed is fixed by default so the run is
reproducible; `--seed` changes the sample space, never the assertions.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import pathlib
import random
import shutil
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent
DEFAULT_CLI = ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
V8_EXEC = HERE / "v8_exec.mjs"

F32_CANON = 0x7FC00000
F64_CANON = 0x7FF8000000000000
MASK32 = 0xFFFFFFFF


class Failure(Exception):
    pass


def run(argv, env=None, timeout=120, stdin=None):
    return subprocess.run(
        [str(a) for a in argv],
        input=stdin,
        capture_output=True,
        text=True,
        env=env,
        timeout=timeout,
    )


def sha256_file(path):
    return hashlib.sha256(pathlib.Path(path).read_bytes()).hexdigest()


def cli_json(cli, *args, expect=0):
    proc = run([cli, *args])
    if proc.returncode != expect:
        raise Failure(
            "CLI exit %d (expected %d): %s\n%s"
            % (proc.returncode, expect, " ".join(map(str, args)), proc.stderr[:600])
        )
    try:
        return json.loads(proc.stdout)
    except ValueError as error:
        raise Failure("CLI did not emit JSON: %s" % proc.stdout[:400]) from error


def policy(
    *,
    coalesce=True,
    slack=16,
    loop_consolidate=True,
    leaf=True,
    nan_lattice=True,
    trace=False,
    nan_canon=True,
    start_fuel=100_000_000,
    max_pages=64,
    max_segment_cost=1000,
    stack=True,
):
    return {
        "schema_version": "policy-v1",
        "fuel": {
            "enforcement": "strict",
            "start_fuel": start_fuel,
            "max_segment_cost": max_segment_cost,
        },
        "memory_quota": {
            "max_pages": max_pages,
            "on_exceed": "trap_status",
            "enforce_static_initial": True,
        },
        "table_quota": {"max_elems": 1024, "on_exceed": "trap_status"},
        "stack_depth": (
            {"mode": "unit_depth", "max_limit": 256, "elide_leaf": leaf}
            if stack
            else None
        ),
        "determinism": {
            "canonicalize_nan": nan_canon,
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
                "coalesce": coalesce,
                "max_coalesce_slack": slack,
                "loop_consolidate": loop_consolidate,
                "leaf_stack_elision": leaf,
                "nan_lattice_elision": nan_lattice,
            }
            if coalesce or loop_consolidate or leaf or nan_lattice
            else None
        ),
        "trace": (
            {"enabled": True, "mode": "digest", "include_edges": True}
            if trace
            else {"enabled": False, "mode": "digest", "include_edges": True}
        ),
    }


def write_policy(work, name, data):
    path = work / ("policy-%s.json" % name)
    path.write_text(json.dumps(data, separators=(",", ":")))
    return path


def compile_wat(work, name, text):
    wat = work / (name + ".wat")
    wasm = work / (name + ".wasm")
    wat.write_text(text)
    proc = run(["wasm-tools", "parse", str(wat), "-o", str(wasm)])
    if proc.returncode != 0:
        raise Failure("wasm-tools parse failed for %s:\n%s\n%s" % (name, text, proc.stderr))
    return wasm


def validate_both(wasm):
    """Return (ok, detail) after running both external validators."""
    a = run(["wasm-tools", "validate", "--features", "all", str(wasm)])
    if a.returncode != 0:
        return False, "wasm-tools: " + a.stderr.strip()[:300]
    b = run(["wasm-validate", "--enable-all", str(wasm)])
    if b.returncode != 0:
        return False, "wasm-validate: " + b.stderr.strip()[:300]
    return True, ""


def govern_verify(cli, work, name, orig, policy_path, opt_flags=()):
    metered = work / (name + ".gov.wasm")
    witness = work / (name + ".wit.json")
    cert = work / (name + ".cert.json")
    report = cli_json(
        cli,
        "govern", str(orig), "-o", str(metered),
        "--policy", str(policy_path),
        "--witness", str(witness),
        "--cert-out", str(cert),
        *opt_flags,
        "--json",
    )
    if report.get("verify_initial", {}).get("ok") is not True:
        raise Failure("govern self-check failed for " + name)
    verify = cli_json(
        cli,
        "verify", "--v2", str(metered),
        "--original", str(orig),
        "--policy", str(policy_path),
        "--witness", str(witness),
        "--json",
    )
    if verify.get("ok") is not True:
        raise Failure("verify_v2 failed for " + name + ": " + json.dumps(verify.get("violations")))
    if verify.get("erased_sha256") != sha256_file(orig):
        raise Failure("erased_sha256 != sha256(M0) for " + name)
    return metered, json.loads(witness.read_text()), report, verify


# ---------------------------------------------------------------------------
# Module generators
# ---------------------------------------------------------------------------

def gen_general(rng, memory):
    """Structured module: branch/loop/floats/optional call and memory.grow."""
    decl = "(memory 1 16)\n  " if memory else ""
    leaf = """
  (func $leaf (param $x i32) (result i32)
    local.get $x
    f32.convert_i32_s
    f32.const 1.5
    f32.mul
    f32.const 2.5
    f32.add
    f32.const 100.0
    f32.lt
    if (result i32)
      local.get $x
      i32.const 3
      i32.mul
    else
      local.get $x
      i32.const 5
      i32.sub
    end)
"""
    body = []
    body.append("local.get $n\n    call $leaf\n    local.set $acc")
    body.append("i32.const 0\n    local.set $i")
    body.append("block\n      loop")
    body.append("local.get $i\n        local.get $n\n        i32.ge_u\n        br_if 1")
    for _ in range(rng.randint(2, 5)):
        body.append(gen_stmt(rng, indent="        "))
    if memory and rng.random() < 0.4:
        body.append("i32.const 0\n        memory.grow\n        drop")
    body.append("local.get $i\n        i32.const 1\n        i32.add\n        local.set $i")
    body.append("br 0")
    body.append("end\n    end")
    if rng.random() < 0.5:
        body.append(
            "local.get $n\n    f32.convert_i32_s\n    f32.const 0.5\n"
            "    f32.mul\n    f32.const 1.25\n    f32.add\n    f32.const 50.0\n"
            "    f32.gt\n    if\n      local.get $acc\n      i32.const 1\n"
            "      i32.add\n      local.set $acc\n    end"
        )
    body.append("local.get $acc")
    return (
        "(module\n  %s%s\n  (func $run (export \"run\") (param $n i32) (result i32)\n"
        "    (local $i i32) (local $acc i32)\n    %s))\n"
        % (decl, leaf, "\n    ".join(body))
    )


def gen_stmt(rng, indent):
    kind = rng.randrange(6)
    if kind == 0:
        return "%slocal.get $acc\n%s i32.const %d\n%s i32.add\n%s local.set $acc" % (
            indent, indent, rng.randrange(32), indent, indent
        )
    if kind == 1:
        return "%slocal.get $acc\n%s i32.const %d\n%s i32.xor\n%s local.set $acc" % (
            indent, indent, rng.randrange(64), indent, indent
        )
    if kind == 2:
        return (
            "%sf32.const 1.5\n%sf32.const 2.5\n%sf32.add\n%sf32.const 100.0\n"
            "%sf32.ge\n%s drop" % (indent, indent, indent, indent, indent, indent)
        )
    if kind == 3:
        return (
            "%sf64.const 1.0\n%sf64.const 2.0\n%sf64.div\n%sf64.const 0.5\n"
            "%sf64.gt\n%s drop" % (indent, indent, indent, indent, indent, indent)
        )
    if kind == 4:
        return (
            "%sblock\n%slocal.get $i\n%s i32.const 1\n%s i32.and\n%s if\n"
            "%s  local.get $acc\n%s  i32.const 3\n%s  i32.add\n"
            "%s  local.set $acc\n%s end\n%s end"
            % ((indent,) * 11)
        )
    return (
        "%slocal.get $i\n%s i32.const 5\n%s i32.rem_u\n%s drop"
        % (indent, indent, indent, indent)
    )


def gen_acyclic(rng, equal_arms):
    """Acyclic branchy module for P2; no loops, so each region runs <= once."""
    stmts = []
    for _ in range(rng.randint(2, 5)):
        c1 = rng.randrange(1, 16)
        c2 = c1 if equal_arms else rng.randrange(1, 16)
        stmts.append(
            "local.get $a\n    i32.const %d\n    i32.and\n    if\n"
            "      local.get $a\n      i32.const %d\n      i32.add\n      local.set $a\n"
            "    else\n      local.get $a\n      i32.const %d\n      i32.add\n"
            "      local.set $a\n    end" % (rng.randrange(1, 8), c1, c2)
        )
    stmts.append(
        "block\n      local.get $a\n      i32.const 1\n      i32.and\n      if\n"
        "        local.get $a\n        i32.const 2\n        i32.mul\n"
        "        local.set $a\n      end\n    end"
    )
    return (
        "(module\n  (func $run (export \"run\") (param $x i32) (result i32)\n"
        "    (local $a i32)\n    local.get $x\n    local.set $a\n    %s\n"
        "    local.get $a))\n" % "\n    ".join(stmts)
    )


def gen_float_module():
    return """(module
  (func (export "run_f32") (param $bits i32) (result i32)
    local.get $bits
    f32.reinterpret_i32
    f32.const 1.0
    f32.mul
    i32.reinterpret_f32)
  (func (export "run_f64") (param $bits i64) (result i64)
    local.get $bits
    f64.reinterpret_i64
    f64.const 1.0
    f64.mul
    i64.reinterpret_f64))
"""


def gen_affine(init, step, cmp_op):
    return """(module
  (func $run (export "run") (param $n i32) (result i32)
    (local $i i32) (local $acc i32)
    i32.const %d
    local.set $i
    i32.const 0
    local.set $acc
    block
      loop
        local.get $i
        local.get $n
        %s
        br_if 1
        local.get $acc
        local.get $i
        i32.add
        local.set $acc
        local.get $i
        i32.const %d
        i32.add
        local.set $i
        br 0
      end
    end
    local.get $acc))
""" % (init, cmp_op, step)


# ---------------------------------------------------------------------------
# Runtime helpers
# ---------------------------------------------------------------------------

def v8_run(wasm, invoke="run", args=(), env_extra=None, timeout=120):
    env = dict(os.environ)
    if env_extra:
        env.update({k: str(v) for k, v in env_extra.items()})
    proc = run(["node", str(V8_EXEC), str(wasm), invoke, *map(str, args)], env=env, timeout=timeout)
    if proc.returncode != 0:
        raise Failure("v8_exec exited %d: %s" % (proc.returncode, proc.stderr[:400]))
    line = proc.stdout.strip().splitlines()[-1] if proc.stdout.strip() else ""
    try:
        return json.loads(line)
    except ValueError as error:
        raise Failure("v8_exec did not emit JSON: %r (%s)" % (proc.stdout[:200], error)) from error


def fuel_used(report, start_fuel):
    if report.get("fuel") is None or report.get("trapped"):
        raise Failure("execution did not complete: %s" % json.dumps(report)[:300])
    return start_fuel - int(report["fuel"])


# ---------------------------------------------------------------------------
# Properties
# ---------------------------------------------------------------------------

def property_1_and_5(cli, work, rng, out):
    name = "P1/P5"
    samples = 40
    validated = 0
    validated_ok = 0
    for i in range(samples):
        memory = rng.random() < 0.5
        wasm = compile_wat(work, "gen-%02d" % i, gen_general(rng, memory))
        pol = policy(
            slack=rng.choice([16, 64]),
            coalesce=True,
            loop_consolidate=True,
            leaf=rng.random() < 0.7,
            nan_lattice=rng.random() < 0.7,
            trace=rng.random() < 0.3,
        )
        ppath = write_policy(work, "gen-%02d" % i, pol)
        metered, witness, report, verify = govern_verify(cli, work, "gen-%02d" % i, wasm, ppath)
        # P5: every governed byte stream passes both external validators.
        for path in (wasm, metered):
            validated += 1
            ok, detail = validate_both(path)
            if ok:
                validated_ok += 1
            else:
                raise Failure("P5 validator rejected %s: %s" % (path.name, detail))
        # Runtime sanity: structured modules terminate for small n.
        execu = v8_run(
            metered, "run", [16],
            {"LF_START_FUEL": pol["fuel"]["start_fuel"], "LF_DEPTH": 256, "LF_MEM_PAGES": 64},
        )
        if execu.get("trapped"):
            raise Failure("P1 runtime trap for sample %d: %s" % (i, execu.get("class")))
    out[name] = {
        "modules": samples,
        "govern_verify_ok": samples,
        "validated_artifacts": validated,
        "validated_ok": validated_ok,
    }
    return validated, validated_ok


def property_2(cli, work, rng, out):
    name = "P2"
    cases = 0
    zero_slack_cases = 0
    max_slack_seen = 0
    start = 100_000_000
    for i in range(24):
        equal = i % 3 == 0
        wasm = compile_wat(work, "acyclic-%02d" % i, gen_acyclic(rng, equal))
        strict_pol = policy(
            coalesce=False, loop_consolidate=False, leaf=False, nan_lattice=False,
            start_fuel=start,
        )
        strict_path = write_policy(work, "acyclic-%02d-strict" % i, strict_pol)
        strict, _, _, _ = govern_verify(cli, work, "acyclic-%02d-strict" % i, wasm, strict_path)
        slack = 0 if equal else rng.choice([8, 16, 64])
        opt_pol = policy(
            coalesce=True, loop_consolidate=False, leaf=False, nan_lattice=False,
            slack=slack, start_fuel=start,
        )
        opt_path = write_policy(work, "acyclic-%02d-opt" % i, opt_pol)
        optd, witness, _, _ = govern_verify(cli, work, "acyclic-%02d-opt" % i, wasm, opt_path)
        x = rng.randrange(0, 128)
        env = {"LF_START_FUEL": start}
        f_strict = fuel_used(v8_run(strict, "run", [x], env), start)
        f_opt = fuel_used(v8_run(optd, "run", [x], env), start)
        regions = sum(len(f["coalesced_regions"]) for f in witness["functions"])
        b_max = int(witness.get("max_coalesce_slack", 0))
        if not (f_strict <= f_opt):
            raise Failure("P2 monotonicity broke: strict=%d opt=%d" % (f_strict, f_opt))
        if f_opt > f_strict + regions * b_max:
            raise Failure(
                "P2 slack bound broke: strict=%d opt=%d K=%d B=%d"
                % (f_strict, f_opt, regions, b_max)
            )
        if slack == 0:
            if f_opt != f_strict:
                raise Failure(
                    "P2 exactness broke at B=0: strict=%d opt=%d regions=%d"
                    % (f_strict, f_opt, regions)
                )
            zero_slack_cases += 1
        max_slack_seen = max(max_slack_seen, f_opt - f_strict)
        cases += 1
    out[name] = {
        "cases": cases,
        "exact_zero_slack_cases": zero_slack_cases,
        "max_observed_overcharge": max_slack_seen,
    }


def property_3(cli, work, rng, out):
    name = "P3"
    wasm = compile_wat(work, "floats", gen_float_module())
    pol = policy(coalesce=True, nan_lattice=False, trace=False)
    ppath = write_policy(work, "floats", pol)
    metered, _, _, _ = govern_verify(cli, work, "floats", wasm, ppath)
    ok, detail = validate_both(metered)
    if not ok:
        raise Failure("P3 governed float module invalid: " + detail)
    f32_inputs = [
        0x00000000, 0x80000000, 0x7F800000, 0xFF800000,
        0x7F800001, 0x7FC12345, 0xFFC00001, 0x7FFFFFFF, 0xFFF8DEAD,
    ]
    f64_inputs = [
        0x0000000000000000, 0x8000000000000000,
        0x7FF0000000000000, 0xFFF0000000000000,
        0x7FF0000000000001, 0x7FF8123456789ABC,
        0xFFF8000000000001, 0x7FFFFFFFFFFFFFFF,
        0xFFF8DEADBEEF0001,
    ]
    while len(f32_inputs) < 60:
        f32_inputs.append(rng.getrandbits(32))
    while len(f64_inputs) < 60:
        f64_inputs.append(rng.getrandbits(64))

    checked_nan = 0
    corrupted = 0
    for bits in f32_inputs:
        r = v8_run(metered, "run_f32", [bits])
        got = int(r["result"]) & MASK32
        nan = (got & 0x7F800000) == 0x7F800000 and (got & 0x7FFFFF) != 0
        if nan:
            if got != F32_CANON:
                corrupted += 1
                raise Failure("P3 f32 NaN 0x%08x -> 0x%08x (not canonical)" % (bits, got))
            checked_nan += 1
        else:
            want = (bits & MASK32)
            if got != want:
                raise Failure("P3 f32 non-NaN 0x%08x -> 0x%08x" % (want, got))
    for bits in f64_inputs:
        signed_bits = bits - (1 << 64) if bits >= (1 << 63) else bits
        r = v8_run(metered, "run_f64", ["i64:%d" % signed_bits])
        got = int(r["result"]) & 0xFFFFFFFFFFFFFFFF
        nan = (got & 0x7FF0000000000000) == 0x7FF0000000000000 and (got & 0xFFFFFFFFFFFFF) != 0
        if nan:
            if got != F64_CANON:
                corrupted += 1
                raise Failure("P3 f64 NaN 0x%016x -> 0x%016x (not canonical)" % (bits, got))
            checked_nan += 1
        else:
            if got != bits:
                raise Failure("P3 f64 non-NaN 0x%016x -> 0x%016x" % (bits, got))
    out[name] = {
        "f32_inputs": len(f32_inputs),
        "f64_inputs": len(f64_inputs),
        "nan_outputs_checked": checked_nan,
        "non_canonical": corrupted,
    }


def property_4(cli, work, rng, out):
    """Each dimension is checked against the budget that governs it.

    `bound --v2` measures the original module. The LFS-2 fuel ledger covers
    that cost, but the stack-depth pass inserts guard instructions that the
    original-cost bound does not model, so a single governed run cannot be
    held to `U_fuel` while its depth is also capped at `U_depth`. We therefore
    extract one budget per dimension from the same bound report and run the
    governance profile that dimension applies:

      fuel  coalescing on, stack guards off -> F_actual <= U_fuel
      depth stack guards on, generous fuel  -> runs with LF_DEPTH = U_depth
      mem   memory quota on, generous fuel  -> runs with LF_MEM_PAGES = U_mem
    """
    name = "P4"
    fuel_checks = 0
    depth_checks = 0
    mem_checks = 0
    admitted = 0
    max_fuel_ratio = 0.0
    combos = [(init, step, cmp_op)
              for init in (0, 1, 2)
              for step in (1, 2)
              for cmp_op in ("i32.ge_u", "i32.gt_u")]
    for i, (init, step, cmp_op) in enumerate(combos):
        bound_max = rng.choice([8, 16, 64, 256])
        wasm = compile_wat(work, "affine-%02d" % i, gen_affine(init, step, cmp_op))
        bound_path = work / ("affine-%02d.bound.json" % i)
        proc = run([cli, "bound", "--v2", str(wasm), "--param", "0:0:%d" % bound_max,
                    "--export", "run", "--report", str(bound_path), "--json"])
        if proc.returncode != 0:
            raise Failure("bound-v2 failed for affine-%02d: %s" % (i, proc.stderr[:300]))
        bound = json.loads(bound_path.read_text())
        if bound.get("status") != "bounded":
            raise Failure("affine-%02d not bounded: %s" % (i, bound.get("explanation")))
        u_fuel = int(bound["fuel_upper"])
        u_depth = max(1, int(bound["max_depth"]))
        u_mem = int(bound["max_mem_pages"])
        n = bound_max
        admit = cli_json(
            cli, "admit", "--bound", str(bound_path), "--original", str(wasm),
            "--arg", n, "--fuel", u_fuel, "--depth", u_depth,
            "--mem-pages", u_mem, "--json",
        )
        if admit.get("exit_code") != 0:
            raise Failure("admit rejected affine-%02d: %s" % (i, admit.get("violations")))
        admitted += 1

        # Fuel dimension: no stack guard instructions, no NaN-canon calls.
        fuel_pol = policy(
            coalesce=True, loop_consolidate=False, leaf=False, nan_lattice=False,
            nan_canon=False, stack=False, slack=16,
        )
        fuel_path = write_policy(work, "affine-%02d-fuel" % i, fuel_pol)
        metered, _, _, _ = govern_verify(cli, work, "affine-%02d-fuel" % i, wasm, fuel_path)
        execu = v8_run(
            metered, "run", [n],
            {"LF_START_FUEL": fuel_pol["fuel"]["start_fuel"], "LF_MEM_PAGES": 64},
        )
        if execu.get("trapped"):
            raise Failure("P4 fuel run trapped: affine-%02d class=%s"
                          % (i, execu.get("class")))
        used = int(execu["fuelBefore"]) - int(execu["fuel"])
        if used > u_fuel:
            raise Failure("P4 fuel bound broke: used=%d U=%d" % (used, u_fuel))
        if used > 0:
            max_fuel_ratio = max(max_fuel_ratio, used / u_fuel)
        fuel_checks += 1

        # Depth dimension: guard instructions present, fuel generous.
        depth_pol = policy(
            coalesce=False, loop_consolidate=False, leaf=False, nan_lattice=False,
            nan_canon=False, stack=True,
        )
        depth_path = write_policy(work, "affine-%02d-depth" % i, depth_pol)
        guarded, _, _, _ = govern_verify(cli, work, "affine-%02d-depth" % i, wasm, depth_path)
        depth_exec = v8_run(
            guarded, "run", [n],
            {"LF_START_FUEL": depth_pol["fuel"]["start_fuel"], "LF_DEPTH": u_depth,
             "LF_MEM_PAGES": 64},
        )
        if depth_exec.get("trapped"):
            raise Failure("P4 depth budget broke: affine-%02d U_depth=%d class=%s"
                          % (i, u_depth, depth_exec.get("class")))
        depth_checks += 1

        # Memory dimension: quota enforcement active, budget = U_mem.
        mem_pol = policy(
            coalesce=False, loop_consolidate=False, leaf=False, nan_lattice=False,
            nan_canon=False, stack=False, max_pages=max(u_mem, 1),
        )
        mem_path = write_policy(work, "affine-%02d-mem" % i, mem_pol)
        mem_metered, _, _, _ = govern_verify(cli, work, "affine-%02d-mem" % i, wasm, mem_path)
        mem_exec = v8_run(
            mem_metered, "run", [n],
            {"LF_START_FUEL": mem_pol["fuel"]["start_fuel"],
             "LF_MEM_PAGES": u_mem if u_mem > 0 else 1},
        )
        if mem_exec.get("trapped"):
            raise Failure("P4 memory budget broke: affine-%02d U_mem=%d class=%s"
                          % (i, u_mem, mem_exec.get("class")))
        mem_checks += 1
    out[name] = {
        "affine_programs": len(combos),
        "admitted": admitted,
        "fuel_bound_checks": fuel_checks,
        "depth_bound_checks": depth_checks,
        "memory_bound_checks": mem_checks,
        "max_fuel_ratio": round(max_fuel_ratio, 6),
    }


# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------

def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", type=pathlib.Path, default=DEFAULT_CLI)
    parser.add_argument("--seed", type=int, default=20261214)
    parser.add_argument("--keep", action="store_true", help="keep the work directory")
    args = parser.parse_args(argv)

    cli = args.cli
    if not cli.exists():
        parser.exit(2, "missing CLI: %s\nbuild it with: moon build --target native cmd/liwenfuel\n" % cli)
    for tool in ("wasm-tools", "wasm-validate", "node"):
        if not shutil.which(tool):
            parser.exit(2, "missing required tool: %s\n" % tool)

    rng = random.Random(args.seed)
    work = pathlib.Path(tempfile.mkdtemp(prefix="liwenfuel-fuzz-v2-"))
    summary = {"seed": args.seed, "properties": {}}
    try:
        _, p5_ok = property_1_and_5(cli, work, rng, summary["properties"])
        property_2(cli, work, rng, summary["properties"])
        property_3(cli, work, rng, summary["properties"])
        property_4(cli, work, rng, summary["properties"])
        p1 = summary["properties"]["P1/P5"]
        summary["properties"]["P5"] = {
            "artifacts": p1["validated_artifacts"],
            "passed": p5_ok,
            "pass_rate": round(100.0 * p5_ok / p1["validated_artifacts"], 2),
        }
        summary["ok"] = True
    except Failure as error:
        summary["ok"] = False
        summary["error"] = str(error)
        print(json.dumps(summary, indent=2))
        print("fuzz_v2_e2e: FAIL: %s" % error, file=sys.stderr)
        return 1
    finally:
        if args.keep:
            print("work directory: %s" % work, file=sys.stderr)
        else:
            shutil.rmtree(work, ignore_errors=True)

    print(json.dumps(summary, indent=2))
    p = summary["properties"]
    print("fuzz_v2_e2e: OK seed=%d" % args.seed)
    print("  P1  %d/%d modules: govern+verify ok, erased_sha256 == sha256(M0)"
          % (p["P1/P5"]["govern_verify_ok"], p["P1/P5"]["modules"]))
    print("  P2  %d acyclic cases (B=0 exact: %d), max overcharge %d fuel"
          % (p["P2"]["cases"], p["P2"]["exact_zero_slack_cases"],
             p["P2"]["max_observed_overcharge"]))
    print("  P3  %d f32 + %d f64 inputs, %d NaN outputs canonical, 0 non-canonical"
          % (p["P3"]["f32_inputs"], p["P3"]["f64_inputs"], p["P3"]["nan_outputs_checked"]))
    print("  P4  %d affine programs admitted, %d fuel + %d depth + %d memory V8 checks"
          % (p["P4"]["admitted"], p["P4"]["fuel_bound_checks"],
             p["P4"]["depth_bound_checks"], p["P4"]["memory_bound_checks"]))
    print("  P5  %d/%d governed+original artifacts valid (%.2f%%)"
          % (p["P5"]["passed"], p["P5"]["artifacts"], p["P5"]["pass_rate"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
