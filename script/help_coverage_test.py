#!/usr/bin/env python3
"""Assert that every dispatched CLI subcommand appears in `--help`.

The command inventory is read from `cmd/liwenfuel/main.mbt`'s `match cmd`
arms; `--help`, version aliases and the fallback are excluded. A subcommand
that exists but is missing from `print_usage()` makes `--help` incomplete,
which this test fails on.

Usage: python3 script/help_coverage_test.py [--cli PATH]
Exit: 0 all dispatched subcommands are documented; 1 missing; 77 CLI missing.
"""
import argparse
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
MAIN = ROOT / "cmd/liwenfuel/main.mbt"
ALIASES = {"--help", "-h", "help", "--version", "-V"}


def dispatched_commands() -> set:
    text = MAIN.read_text(encoding="utf-8")
    start = text.index("let result = match cmd {")
    end = text.index("\n  }\n  result", start)
    body = text[start:end]
    names = set()
    for match in re.finditer(r'^\s*"([^"]+)"\s*=>', body, re.MULTILINE):
        names.add(match.group(1))
    return names - ALIASES


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = pathlib.Path(args.cli).resolve()
    if not cli.is_file():
        print("help-coverage: not executed (CLI missing)")
        return 77
    expected = dispatched_commands()
    if not expected:
        print("help-coverage: FAILED (no subcommands parsed from main.mbt)")
        return 1
    proc = subprocess.run([str(cli), "--help"], capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        print("help-coverage: FAILED (--help exited %d)" % proc.returncode)
        return 1
    help_text = proc.stdout
    missing = sorted(
        name for name in expected
        if re.search(r"^\s+" + re.escape(name) + r"(?:\s|$)", help_text, re.MULTILINE)
        is None
    )
    if missing:
        print("help-coverage: FAILED (missing from --help: %s)" % ", ".join(missing))
        return 1
    print("help-coverage: %d/%d subcommands documented" % (len(expected), len(expected)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
