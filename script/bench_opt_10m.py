#!/usr/bin/env python3
"""LFS-2 B-2 10M-iteration multi-branch loop benchmark (V8 via bench_v8.mjs).

Builds a pure Core Wasm multi-branch integer hash loop in Python (no wat2wasm
dependency), runs `govern` + `verify --v2 --original --witness` for:
  - strict          (opt=null, enforcement=strict)
  - bounded_lazy    (opt=null, enforcement=bounded_lazy)
  - opt-v1          (coalesce=true, max_coalesce_slack=16, loop_consolidate=true,
                     leaf_stack_elision=true, nan_lattice_elision=false)

Then times `original` vs all three governed variants in-process on V8 via
`script/bench_v8.mjs` over >=10,000,000 loop iterations and verifies every
variant returns the exact same i32 hash.

Usage:
  python script/bench_opt_10m.py [--cli PATH] [--iters 10000000]
                                 [--samples 9] [--warmup 2] [--json OUT]
"""

from __future__ import annotations

import argparse
import datetime
import json
import pathlib
import platform
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent
DEFAULT_CLI = ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
V8_BENCH = HERE / "bench_v8.mjs"


def uleb(n: int) -> bytes:
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def sleb(n: int) -> bytes:
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if (n == 0 and (b & 0x40) == 0) or (n == -1 and (b & 0x40) != 0):
            out.append(b)
            return bytes(out)
        out.append(b | 0x80)


def section(sid: int, payload: bytes) -> bytes:
    return bytes([sid]) + uleb(len(payload)) + payload


def vec(items: list[bytes]) -> bytes:
    return uleb(len(items)) + b"".join(items)


def name(s: str) -> bytes:
    raw = s.encode("utf-8")
    return uleb(len(raw)) + raw


def build_multibranch_loop_wasm() -> bytes:
    """run(n: i32) -> i32: multi-branch FNV-like mixing loop over 0..n-1.

    Uses 4 locals: $n (0 param), $i (1), $h (2), $t (3).
    Each iteration checks ($i >=u $n), mixes ($h ^ $i) * 16777619, branches on
    ($i & 3) == 0 and ($i & 1) == 0 to create realistic intra-loop basic blocks
    for segment coalescing and loop-check consolidation, then increments $i.
    """
    types = section(1, vec([bytes([0x60, 0x01, 0x7F, 0x01, 0x7F])]))
    funcs = section(3, vec([bytes([0x00])]))
    exports = section(7, vec([name("run") + bytes([0x00]) + uleb(0)]))

    body = bytearray()
    body += bytes([0x01, 0x03, 0x7F])  # 1 local decl: 3 x i32 ($i=1, $h=2, $t=3)
    # i = 0; h = 2166136261 (signed i32: -2128831035)
    body += bytes([0x41]) + sleb(0) + bytes([0x21, 0x01])
    body += bytes([0x41]) + sleb(-2128831035) + bytes([0x21, 0x02])
    body += bytes([0x02, 0x40])  # block
    body += bytes([0x03, 0x40])  # loop
    # if (i >=u n) br 1
    body += bytes([0x20, 0x01, 0x20, 0x00, 0x4F, 0x0D, 0x01])
    # h = (h ^ i) * 16777619
    body += bytes([0x20, 0x02, 0x20, 0x01, 0x73])
    body += bytes([0x41]) + sleb(16777619) + bytes([0x6C, 0x21, 0x02])
    # if ((i & 1) == 0) { t = rotl(h, 5) + i; h = h ^ t } else { h = rotr(h, 3) + 17 }
    body += bytes([0x20, 0x01, 0x41, 0x01, 0x71, 0x45])  # i32.eqz
    body += bytes([0x04, 0x40])  # if
    body += bytes([0x20, 0x02, 0x41, 0x05, 0x77, 0x20, 0x01, 0x6A, 0x21, 0x03])
    body += bytes([0x20, 0x02, 0x20, 0x03, 0x73, 0x21, 0x02])
    body += bytes([0x05])  # else
    body += bytes([0x20, 0x02, 0x41, 0x03, 0x78, 0x41, 0x11, 0x6A, 0x21, 0x02])
    body += bytes([0x0B])  # end if
    # if ((i & 3) == 0) { h = h + 0x9e3779b9 }
    body += bytes([0x20, 0x01, 0x41, 0x03, 0x71, 0x45])
    body += bytes([0x04, 0x40])
    body += bytes([0x20, 0x02, 0x41]) + sleb(-1640531527) + bytes([0x6A, 0x21, 0x02])
    body += bytes([0x0B])
    # i = i + 1; br 0
    body += bytes([0x20, 0x01, 0x41, 0x01, 0x6A, 0x21, 0x01])
    body += bytes([0x0C, 0x00])
    body += bytes([0x0B, 0x0B])  # end loop, end block
    body += bytes([0x20, 0x02, 0x0B])  # return h

    code = section(10, vec([uleb(len(body)) + bytes(body)]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def make_policy(enforcement: str, opt: dict | None, start_fuel: int) -> dict:
    return {
        "schema_version": "policy-v1",
        "fuel": {
            "enforcement": enforcement,
            "start_fuel": start_fuel,
            "max_segment_cost": 1000,
        },
        "memory_quota": {
            "max_pages": 16,
            "on_exceed": "trap_status",
            "enforce_static_initial": True,
        },
        "table_quota": {"max_elems": 64, "on_exceed": "trap_status"},
        "stack_depth": {
            "mode": "unit_depth",
            "max_limit": 64,
            "elide_leaf": bool(opt and opt.get("leaf_stack_elision")),
        },
        "determinism": {
            "canonicalize_nan": False,
            "reject_nondet_imports": True,
            "reject_mutable_imported_globals": True,
            "forbid_floats": False,
        },
        "capability": {
            "allow_modules": [],
            "deny_modules": [],
            "deny_patterns": [],
            "max_imported_functions": 0,
            "forbid_start_function": False,
            "forbid_mutable_imported_globals": True,
        },
        "opt": opt,
        "trace": {"enabled": False, "mode": "digest", "include_edges": False},
    }


def run_cmd(argv: list[str], timeout: int = 300) -> subprocess.CompletedProcess:
    return subprocess.run(argv, capture_output=True, text=True, timeout=timeout, check=False)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", default=str(DEFAULT_CLI))
    parser.add_argument("--iters", type=int, default=10_000_000)
    parser.add_argument("--samples", type=int, default=9)
    parser.add_argument("--warmup", type=int, default=2)
    parser.add_argument("--json", default="")
    args = parser.parse_args()

    cli = pathlib.Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")

    start_fuel = 4_000_000_000_000  # well below FUEL_MAX (4.6e18) and far above 10M * ~50
    node_ver = run_cmd(["node", "--version"]).stdout.strip()
    moon_ver = run_cmd(["moon", "--version"]).stdout.strip()

    variants = [
        ("strict", make_policy("strict", None, start_fuel)),
        ("bounded_lazy", make_policy("bounded_lazy", None, start_fuel)),
        (
            "opt-v1",
            make_policy(
                "strict",
                {
                    "coalesce": True,
                    "max_coalesce_slack": 16,
                    "loop_consolidate": True,
                    "leaf_stack_elision": True,
                    "nan_lattice_elision": False,
                },
                start_fuel,
            ),
        ),
        (
            "bounded_lazy+opt-v1",
            make_policy(
                "bounded_lazy",
                {
                    "coalesce": True,
                    "max_coalesce_slack": 16,
                    "loop_consolidate": True,
                    "leaf_stack_elision": True,
                    "nan_lattice_elision": False,
                },
                start_fuel,
            ),
        ),
    ]

    with tempfile.TemporaryDirectory(prefix="lf_bench10m_") as td:
        work = pathlib.Path(td)
        orig = work / "multibranch.wasm"
        orig.write_bytes(build_multibranch_loop_wasm())
        orig_bytes = orig.stat().st_size

        def bench_wasm(path: pathlib.Path, label: str) -> dict:
            proc = run_cmd(
                [
                    "node",
                    str(V8_BENCH),
                    str(path),
                    "run",
                    json.dumps([args.iters]),
                    "--iters",
                    "1",
                    "--samples",
                    str(args.samples),
                    "--warmup",
                    str(args.warmup),
                ],
                timeout=300,
            )
            if proc.returncode != 0:
                raise SystemExit(f"bench_v8 failed for {label}: {proc.stderr or proc.stdout}")
            return json.loads(proc.stdout)

        results = {}
        orig_bench = bench_wasm(orig, "original")
        expected_result = orig_bench["result"]
        results["original"] = {
            "bytes": orig_bytes,
            "size_ratio": 1.0,
            "p50_ms": round(orig_bench["p50"], 4),
            "p95_ms": round(orig_bench["p95"], 4),
            "samples_ms": [round(x, 4) for x in orig_bench["samples"]],
            "result": expected_result,
            "verify_ok": None,
            "charge_points": 0,
            "coalesced_regions": 0,
            "elided_leaf_stack_funcs": 0,
            "elided_nan_sites": 0,
        }

        for label, pol in variants:
            pol_path = work / f"{label}.policy.json"
            gov_path = work / f"{label}.gov.wasm"
            wit_path = work / f"{label}.wit.json"
            pol_path.write_text(json.dumps(pol, indent=2) + "\n", encoding="utf-8")

            gp = run_cmd(
                [
                    str(cli),
                    "govern",
                    str(orig),
                    "-o",
                    str(gov_path),
                    "--policy",
                    str(pol_path),
                    "--witness",
                    str(wit_path),
                    "--json",
                ]
            )
            if gp.returncode != 0:
                raise SystemExit(f"govern failed for {label} (rc={gp.returncode}): {gp.stdout} {gp.stderr}")

            vp = run_cmd(
                [
                    str(cli),
                    "verify",
                    "--v2",
                    str(gov_path),
                    "--original",
                    str(orig),
                    "--policy",
                    str(pol_path),
                    "--witness",
                    str(wit_path),
                    "--json",
                ]
            )
            if vp.returncode != 0:
                raise SystemExit(f"verify --v2 failed for {label} (rc={vp.returncode}): {vp.stdout} {vp.stderr}")
            vdoc = json.loads(vp.stdout)
            if not vdoc.get("ok"):
                raise SystemExit(f"verify --v2 not ok for {label}: {vdoc}")

            gdoc = json.loads(gp.stdout)
            cert = gdoc.get("cert_v2", {})
            wit = json.loads(wit_path.read_text(encoding="utf-8"))
            funcs = wit.get("functions", [])
            b = bench_wasm(gov_path, label)
            if b["result"] != expected_result:
                raise SystemExit(
                    f"semantic mismatch for {label}: got {b['result']}, expected {expected_result}"
                )

            gov_bytes = gov_path.stat().st_size
            results[label] = {
                "bytes": gov_bytes,
                "size_ratio": round(gov_bytes / orig_bytes, 4),
                "p50_ms": round(b["p50"], 4),
                "p95_ms": round(b["p95"], 4),
                "samples_ms": [round(x, 4) for x in b["samples"]],
                "result": b["result"],
                "verify_ok": True,
                "charge_points": cert.get("charge_points"),
                "max_segment_cost": cert.get("max_segment_cost"),
                "max_overrun_fuel": cert.get("max_overrun_fuel"),
                "enabled_passes": cert.get("enabled_passes", []),
                "coalesced_regions": sum(len(f.get("coalesced_regions", [])) for f in funcs),
                "elided_leaf_stack_funcs": sum(1 for f in funcs if f.get("elided_leaf_stack")),
                "elided_nan_sites": sum(len(f.get("elided_nan_sites", [])) for f in funcs),
                "ratio_vs_original": round(b["p50"] / orig_bench["p50"], 4) if orig_bench["p50"] > 0 else None,
            }

        strict_p50 = results["strict"]["p50_ms"]
        orig_p50 = results["original"]["p50_ms"]
        for label in ("strict", "bounded_lazy", "opt-v1", "bounded_lazy+opt-v1"):
            cur = results[label]
            cur["overhead_vs_orig_ms"] = round(cur["p50_ms"] - orig_p50, 4)
            strict_ov = strict_p50 - orig_p50
            if strict_ov > 0:
                cur["overhead_reduction_vs_strict_pct"] = round(
                    (strict_p50 - cur["p50_ms"]) / strict_ov * 100.0, 2
                )
            else:
                cur["overhead_reduction_vs_strict_pct"] = None
            cur["speedup_vs_strict_pct"] = (
                round((strict_p50 - cur["p50_ms"]) / strict_p50 * 100.0, 2)
                if strict_p50 > 0
                else None
            )

        report = {
            "timestamp": datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=8))).isoformat(),
            "env": {
                "os": platform.platform(),
                "cpu": platform.processor(),
                "node": node_ver,
                "moon": moon_ver,
                "cli": str(cli.relative_to(ROOT)).replace("\\", "/") if cli.is_relative_to(ROOT) else str(cli),
                "wasm5": "unavailable",
                "wasmoon": "unavailable",
                "wasmtime": "unavailable",
            },
            "workload": {
                "name": "multibranch-fnv-loop",
                "iters": args.iters,
                "samples": args.samples,
                "warmup": args.warmup,
                "start_fuel": start_fuel,
                "expected_result": expected_result,
                "original_bytes": orig_bytes,
            },
            "results": results,
        }

    text = json.dumps(report, indent=2)
    if args.json:
        pathlib.Path(args.json).write_text(text + "\n", encoding="utf-8")
    print(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
