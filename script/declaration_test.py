#!/usr/bin/env python3
"""Check that every CLI source file is declared native-only and report the
workspace non-native check boundary.

The CLI package imports native-only services, so its executable has no main on
wasm/wasm-gc/js. Every source file must still carry an explicit target mapping;
the only expected workspace error on those targets is [4067] at the package
declaration, not a per-file inference.

Exit: 0 declarations complete and the expected error is exact; 1 drift.
"""

import argparse
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PKG = ROOT / "cmd/liwenfuel/moon.pkg"
PREVIOUSLY_MISSING = (
    "gc_check_cost.mbt",
    "gc_check_type.mbt",
    "gc_type_check.mbt",
    "v8_exec_embed.mbt",
    "v8_script.mbt",
)
CHECKS = 0


def check(label, condition, detail=""):
    global CHECKS
    CHECKS += 1
    if not condition:
        raise AssertionError(f"{label}: {detail}" if detail else label)


def run(*argv):
    proc = subprocess.run(list(map(str, argv)), capture_output=True, text=True,
                          check=False, cwd=str(ROOT))
    return proc.returncode, proc.stdout + proc.stderr


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--moon", default="moon")
    parser.add_argument("--cli", default=None,
                        help="accepted for gate symmetry; this check uses moon")
    args = parser.parse_args()

    text = PKG.read_text()
    mapped = set(re.findall(r'"([^"]+\.mbt)"\s*:\s*\[\s*"native"\s*\]', text))
    on_disk = {path.name for path in (ROOT / "cmd/liwenfuel").glob("*.mbt")}
    check("every CLI source is declared", on_disk <= mapped,
          str(sorted(on_disk - mapped)))
    check("every declaration names a source", mapped <= on_disk,
          str(sorted(mapped - on_disk)))
    for name in PREVIOUSLY_MISSING:
        check(f"{name} declared", name in mapped)

    for target in ("wasm", "wasm-gc", "js"):
        rc, output = run(args.moon, "check", "--target", target)
        errors = [line for line in output.splitlines() if re.match(r"^Error: \[", line)]
        check(f"{target} check fails only at the package boundary",
              rc == 1 and len(errors) == 1 and errors[0] == "Error: [4067]",
              f"rc={rc} errors={errors[:3]}")
        check(f"{target} missing main is reported",
              any(phrase in output for phrase in (
                  "Missing main function in the main package.",
                  "Executable packages must define a `fn main` entry point.",
              )),
              target)

    rc, output = run(args.moon, "check", "--target", "native", "cmd/liwenfuel")
    check("native CLI check", rc == 0, output.splitlines()[-1] if output else "")

    print(f"release-declarations: {len(on_disk)}/{len(on_disk)} CLI source files "
          f"declared native-only")
    print("release-declarations: workspace wasm/wasm-gc/js checks each report only "
          "the expected [4067] native-only executable error")
    print(f"release-declarations: {CHECKS}/{CHECKS} cases passed")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except AssertionError as error:
        print(f"release-declarations: FAILED: {error}")
        raise SystemExit(1)
