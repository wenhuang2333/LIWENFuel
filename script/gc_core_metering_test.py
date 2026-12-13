#!/usr/bin/env python3
"""Reproduce the gc-restricted-2 Core-metering acceptance case.

Builds a valid Wasm-GC module whose exported `run(n)` executes one Core loop
iteration per count and then performs one `struct.new` / `struct.get` pair.
Under the old GC-site-only metering, a million Core loop iterations cost
nothing; with Core precharge they must drain a budget of 10 and trap.

The module is generated in-process, so the check does not depend on external
wasm tools; `node` is required for the V8 differential.

Exit: 0 all checks passed; 1 drift; 77 dependency missing.
"""

import argparse
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def uleb(value):
    out = bytearray()
    while True:
        byte = value & 0x7F
        value >>= 7
        if value:
            out.append(byte | 0x80)
        else:
            out.append(byte)
            return bytes(out)


def section(section_id, payload):
    return bytes([section_id]) + uleb(len(payload)) + payload


def vector(items):
    return uleb(len(items)) + b"".join(items)


def poc_module():
    struct_def = b"\x5f" + uleb(1) + b"\x7f\x00"
    types = vector([
        b"\x4e" + vector([struct_def]),
        b"\x60" + vector([b"\x7f"]) + vector([b"\x7f"]),
    ])
    funcs = vector([uleb(1)])
    exports = vector([uleb(3) + b"run" + b"\x00" + uleb(0)])
    body = bytearray(b"\x01\x01\x7f")           # one i32 local
    body += b"\x20\x00\x21\x01"                  # i = n
    body += b"\x02\x40\x03\x40"                  # block { loop {
    body += b"\x20\x01\x45"                      # i == 0
    body += b"\x0d\x01"                          # br_if 1 (exit block)
    body += b"\x20\x01\x41\x01\x6b\x21\x01"      # i = i - 1
    body += b"\x0c\x00"                          # br 0
    body += b"\x0b\x0b"                          # } }
    body += b"\x41\x29"                          # i32.const 41
    body += b"\xfb\x00\x00"                      # struct.new 0
    body += b"\xfb\x02\x00\x00"                  # struct.get 0 0
    body += b"\x0b"                              # end
    code = vector([uleb(len(body)) + bytes(body)])
    return (b"\x00asm\x01\x00\x00\x00" + section(1, types) +
            section(3, funcs) + section(7, exports) + section(10, code))


def run_json(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv), "--json"],
        capture_output=True, text=True, check=False,
    )
    if proc.returncode != 0:
        raise AssertionError(
            f"{argv[0]} exited {proc.returncode}: {proc.stderr.strip()[:200]}"
        )
    return json.loads(proc.stdout)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--node", default="node")
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        return 77
    node = shutil.which(args.node)
    if node is None:
        return 77

    with tempfile.TemporaryDirectory(prefix="lf-gc-core-") as tmp:
        work = Path(tmp)
        original = work / "poc.wasm"
        metered = work / "poc.metered.wasm"
        original.write_bytes(poc_module())

        admit = run_json(cli, "gc-admit", original, "--profile", "gc-restricted-2")
        assert admit["status"] == "accepted-decode", admit
        report = run_json(
            cli, "gc-instrument", original, "--profile", "gc-restricted-2",
            "-o", metered,
        )
        assert report["core_charge_sites"] > 0, "Core instructions were not charged"
        assert report["core_static_cost_total"] > 0, report
        check = run_json(
            cli, "gc-check-instrument", original, metered,
            "--profile", "gc-restricted-2",
        )
        assert check["status"] == "verified", check
        assert check["erased_bytes_equal"] is True, check
        assert check["checked_core_sites"] == check["expected_core_sites"], check

        run = run_json(
            cli, "gc-run", original, metered, "--export", "run",
            "--profile", "gc-restricted-2", "--arg", "1000000",
            "--fuel", "10", "--engine", "v8",
        )
        engines = run.get("engines", [])
        assert engines, run
        metered_side = engines[0]["metered"]
        assert metered_side["class"] == "fuel_exhausted", metered_side
        assert metered_side["status"] == "1", metered_side

        # N-01 regression: a dynamic Core instruction inside an otherwise
        # zero-cost segment must still fail closed on both instrument and check.
        grow_mod = work / "zero_seg_grow.wasm"
        grow_body = bytes([
            0x00, 0x41, 0x0A, 0x02, 0x00, 0x40, 0x00, 0x0B,
            0x1A, 0xD0, 0x6E, 0xFB, 0x14, 0x6E, 0x0B,
        ])
        grow_mod.write_bytes(
            b"\x00asm\x01\x00\x00\x00"
            + section(1, vector([b"\x60\x01\x7f\x01\x7f", b"\x60\x00\x01\x7f"]))
            + section(3, vector([uleb(1)]))
            + section(5, vector([b"\x00\x01"]))
            + section(7, vector([uleb(3) + b"run" + b"\x00" + uleb(0)]))
            + section(10, vector([uleb(len(grow_body)) + grow_body]))
        )
        for subcmd in (
            ["gc-instrument", grow_mod, "--profile", "gc-restricted-2", "-o", work / "grow.m.wasm"],
            ["gc-check-instrument", grow_mod, grow_mod, "--profile", "gc-restricted-2"],
        ):
            proc = subprocess.run(
                [str(cli), *map(str, subcmd), "--json"],
                capture_output=True, text=True, check=False,
            )
            assert proc.returncode == 2, (subcmd, proc.returncode, proc.stdout, proc.stderr)
            assert "memory.grow" in (proc.stderr + proc.stdout), (proc.stdout, proc.stderr)

        print(
            "gc-core-metering: ok "
            f"(core sites {report['core_charge_sites']}, "
            f"core cost {report['core_static_cost_total']}, "
            f"charged {metered_side['charged']} under budget 10, "
            f"class {metered_side['class']}, "
            "zero-seg dynamic rejected)"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
