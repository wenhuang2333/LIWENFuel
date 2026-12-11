#!/usr/bin/env python3
"""Independent check of the V8 executor's `printed` / `result` split.

Builds a module that imports `spectest.print_char`, prints the three UTF-8
bytes of U+4E2D, and returns i32 7. The executor must report the full character
in `printed` (`printed_hex` in JSON) while keeping the return value in
`result`; the old single-field path either masked the bytes to 8 bits or
discarded stdout when a value was returned.

Usage:
  python3 script/v8_printed_test.py [--executor PATH]
Exit: 0 all cases passed, 1 failure, 77 node missing.
"""
import argparse
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
DEFAULT_EXECUTOR = ROOT / "script/v8_exec.mjs"
CHECKS = 0
FAILURES = []


def check(label, condition, detail=""):
    global CHECKS
    CHECKS += 1
    if not condition:
        FAILURES.append(label + (": " + detail if detail else ""))


def uleb(value):
    out = []
    while True:
        byte = value & 0x7F
        value >>= 7
        if value:
            byte |= 0x80
        out.append(byte)
        if not value:
            return out


def section(section_id, payload):
    return [section_id, *uleb(len(payload)), *payload]


def printed_module():
    """() -> i32: print U+4E2D through spectest.print_char, return 7."""
    header = [0x00, 0x61, 0x73, 0x6D, 0x01, 0x00, 0x00, 0x00]
    types = [
        0x02,
        0x60, 0x00, 0x01, 0x7F,
        0x60, 0x01, 0x7F, 0x00,
    ]
    imports = [
        0x02,
        0x08, *b"spectest", 0x0A, *b"print_char", 0x00, 0x01,
        0x08, *b"spectest", 0x09, *b"print_i32", 0x00, 0x01,
    ]
    funcs = [0x01, 0x00]
    exports = [0x01, 0x03, *b"run", 0x00, 0x02]
    # i32.const uses signed LEB; 228/184/173 need their two-byte forms.
    body = [
        0x41, 0xE4, 0x01, 0x10, 0x00,
        0x41, 0xB8, 0x01, 0x10, 0x00,
        0x41, 0xAD, 0x01, 0x10, 0x00,
        0x41, 0x07,
        0x0B,
    ]
    code = [0x01, len(body) + 1, 0x00, *body]
    return bytes(
        header
        + section(0x01, types)
        + section(0x02, imports)
        + section(0x03, funcs)
        + section(0x07, exports)
        + section(0x0A, code)
    )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--executor", default=str(DEFAULT_EXECUTOR))
    # The gate's assurance loop passes --cli to every script; this check runs
    # the executor directly and does not need the CLI.
    parser.add_argument("--cli", default=None, help=argparse.SUPPRESS)
    args = parser.parse_args()

    node = shutil.which("node")
    if node is None:
        print("v8-printed: not executed (node missing)")
        return 77
    executor = pathlib.Path(args.executor)
    if not executor.is_file():
        print("v8-printed: not executed (executor missing)")
        return 77

    with tempfile.TemporaryDirectory(prefix="liwenfuel_v8printed_") as tmp:
        module = pathlib.Path(tmp) / "printed.wasm"
        module.write_bytes(printed_module())
        proc = subprocess.run(
            [node, str(executor), str(module), "run"],
            capture_output=True,
            text=True,
            check=False,
        )
        check("executor exits 0", proc.returncode == 0, proc.stderr.strip())
        document = {}
        if proc.returncode == 0:
            try:
                document = json.loads(proc.stdout)
            except json.JSONDecodeError as error:
                check("executor emits JSON", False, str(error))
        check("executor reports ok", document.get("ok") is True,
              json.dumps(document.get("error")))
        check("result keeps the return value",
              str(document.get("result")) == "7",
              str(document.get("result")))
        check("printed keeps the full character", document.get("printed") == "中",
              repr(document.get("printed")))
        check("printed_hex carries the exact UTF-8 bytes",
              document.get("printed_hex") == "e4b8ad",
              str(document.get("printed_hex")))

    if FAILURES:
        print("v8-printed: %d/%d cases passed" % (CHECKS - len(FAILURES), CHECKS))
        for failure in FAILURES:
            print("  FAIL " + failure)
        return 1
    print("v8-printed: %d/%d cases passed" % (CHECKS, CHECKS))
    return 0


if __name__ == "__main__":
    sys.exit(main())
