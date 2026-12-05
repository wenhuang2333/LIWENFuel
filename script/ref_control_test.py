#!/usr/bin/env python3
"""Check reference-type conditional branches against segment exactness.

`br_on_null` and `br_on_non_null` are conditional branches: a taken branch
skips the rest of the current segment. LFS-1 R2 therefore requires them to
terminate the segment, exactly like `br_if`; otherwise the taken path is
precharged for instructions it never executes, violating T-Exact.

The script builds four valid modules whose exported `run` reaches one of the
two instructions with a null or non-null reference, instruments and verifies
them, and executes them on the embedded V8 adapter. It pins the segment
layout, the static bound and the fuel actually consumed on each path.

Exit: 0 all checks passed; 1 mismatch; 77 node is unavailable.
"""

import argparse
import json
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CHECKS = 0


def check(condition, label):
    global CHECKS
    if not condition:
        raise AssertionError(label)
    CHECKS += 1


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


def section(index, payload):
    return bytes([index]) + uleb(len(payload)) + payload


def module(body, elem=False):
    """One exported `() -> i32` function with the given body."""
    header = b"\x00asm\x01\x00\x00\x00"
    types = section(1, b"\x01\x60\x00\x01\x7f")
    funcs = section(3, b"\x01\x00")
    exports = section(7, b"\x01\x03run\x00\x00")
    elem_sec = section(9, b"\x01\x03\x00\x01\x00") if elem else b""
    code = section(10, b"\x01" + uleb(len(body)) + body)
    return header + types + funcs + exports + elem_sec + code


# The four cases: name, body, element section, expected bound, expected
# charge points, expected max segment cost, expected fuel used.
CASES = [
    (
        "br_on_null-taken",
        b"\x00\x02\x40\xd0\x70\xd5\x00\x1a\x41\x01\x1a\x41\x02\x1a\x0b\x41\x09\x0b",
        False,
        9,
        3,
        5,
        4,
    ),
    (
        "br_on_null-fallthrough",
        b"\x00\x02\x40\xd2\x00\xd5\x00\x1a\x41\x01\x1a\x41\x02\x1a\x0b\x41\x09\x0b",
        True,
        11,
        3,
        5,
        11,
    ),
    (
        "br_on_non_null-taken",
        b"\x00\x02\x70\xd2\x00\xd6\x00\xd0\x70\x0b\x1a\x41\x09\x0b",
        True,
        8,
        3,
        5,
        7,
    ),
    (
        "br_on_non_null-fallthrough",
        b"\x00\x02\x70\xd0\x70\xd6\x00\xd0\x70\x0b\x1a\x41\x09\x0b",
        True,
        6,
        3,
        3,
        6,
    ),
]


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")
    if shutil.which("node") is None:
        raise SystemExit(77)

    work = Path(tempfile.mkdtemp(prefix="lf_refctl_"))
    for name, body, elem, bound, points, max_cost, fuel in CASES:
        original = work / (name + ".wasm")
        metered = work / (name + ".metered.wasm")
        report_path = work / (name + ".report.json")
        original.write_bytes(module(body, elem))

        rc, out, err = run(cli, "bound", original, "--export", "run", "--json")
        check(rc == 0, name + ".bound.exit")
        report = json.loads(out)
        check(report.get("result") == "Bounded", name + ".bound.result")
        check(report.get("bound") == bound, name + ".bound.value")

        rc, out, err = run(
            cli, "instrument", original, "-o", metered,
            "--start-fuel", "100", "--report", report_path,
        )
        check(rc == 0, name + ".instrument.exit: " + err.strip())
        plan = json.loads(report_path.read_text())["plan"]
        check(plan["charge_points"] == points, name + ".charge_points")
        check(plan["max_segment_cost"] == max_cost, name + ".max_segment_cost")

        rc, out, err = run(cli, "verify", metered, "--original", original)
        check(rc == 0, name + ".verify.exit: " + err.strip())
        check("verification_level=original-bound" in out, name + ".verify.level")

        rc, out, err = run(cli, "run", metered, "--invoke", "run", "--engine", "v8")
        check(rc == 0, name + ".run.exit: " + err.strip())
        match = re.search(r"used=(\d+)", out)
        check(match is not None, name + ".run.used")
        check(int(match.group(1)) == fuel, name + ".run.fuel")
        check("result: 9" in out, name + ".run.result")

        lazy_metered = work / (name + ".lazy.wasm")
        lazy_report = work / (name + ".lazy.json")
        rc, out, err = run(
            cli, "instrument", original, "-o", lazy_metered,
            "--start-fuel", "100", "--policy", "lazy", "--report", lazy_report,
        )
        check(rc == 0, name + ".lazy.exit: " + err.strip())
        lazy_plan = json.loads(lazy_report.read_text())["plan"]
        check(lazy_plan["max_overrun_fuel"] == bound, name + ".lazy.overrun")
        rc, out, err = run(cli, "verify", lazy_metered, "--original", original)
        check(rc == 0, name + ".lazy.verify: " + err.strip())

    print(
        f"ref-control: {CHECKS}/{CHECKS} checks passed "
        f"({len(CASES)} modules, segment-exact fuel on V8)"
    )


if __name__ == "__main__":
    try:
        main()
    except AssertionError as error:
        raise SystemExit(f"ref-control: FAILED: {error}")
