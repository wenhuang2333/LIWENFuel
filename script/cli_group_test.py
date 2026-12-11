#!/usr/bin/env python3
"""Verify grouped CLI entry points dispatch exactly like the flat commands.

`liwenfuel gc <sub> ...` and `liwenfuel component <sub> ...` are non-breaking
aliases for the historical `gc-*` / `component-*` commands. The mapping is read
from `cmd/liwenfuel/main.mbt`, and for every mapped subcommand the grouped and
flat invocations must produce identical exit code, stdout and stderr. Unknown
subcommands must fail closed with exit 1.

Usage: python3 script/cli_group_test.py [--cli PATH]
Exit: 0 all checks passed; 1 mismatch; 77 CLI missing.
"""
import argparse
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
MAIN = ROOT / "cmd/liwenfuel/main.mbt"


def mapping(func_name: str, next_func: str) -> list[tuple[str, str]]:
    text = MAIN.read_text(encoding="utf-8")
    start = text.index("fn " + func_name)
    end = text.index("fn " + next_func, start)
    body = text[start:end]
    pairs = re.findall(r'"([^"]+)"\s*=>\s*"([^"]+)"', body)
    if not pairs:
        raise SystemExit("cli-group: no mapping parsed from " + func_name)
    return pairs


def run(cli: pathlib.Path, argv: list[str]) -> subprocess.CompletedProcess:
    return subprocess.run(
        [str(cli)] + argv,
        capture_output=True,
        text=True,
        stdin=subprocess.DEVNULL,
        timeout=60,
        check=False,
    )


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = pathlib.Path(args.cli).resolve()
    if not cli.is_file():
        print("cli-group: not executed (CLI missing)")
        return 77

    checks = 0
    for group, sub, full in [
        ("gc", s, f) for s, f in mapping("gc_group_argv", "component_group_argv")
    ] + [
        ("component", s, f) for s, f in mapping("component_group_argv", "regroup_argv")
    ]:
        grouped = run(cli, [group, sub])
        flat = run(cli, [full])
        if (grouped.returncode, grouped.stdout, grouped.stderr) != (
            flat.returncode,
            flat.stdout,
            flat.stderr,
        ):
            print(
                "cli-group: FAILED %s %s != %s (rc %d vs %d)"
                % (group, sub, full, grouped.returncode, flat.returncode)
            )
            return 1
        checks += 1

    # Positive paths: a mapping with real arguments and stable JSON output.
    for grouped_argv, flat_argv, needle in [
        (["gc", "profile", "--json"], ["gc-profile", "--json"], '"gc-profile-v1"'),
        (
            ["component", "inspect", "examples/component/moonbit-add.component.wasm"],
            ["component-inspect", "examples/component/moonbit-add.component.wasm"],
            "component",
        ),
    ]:
        grouped = run(cli, grouped_argv)
        flat = run(cli, flat_argv)
        if grouped.returncode != 0 or grouped.stdout != flat.stdout or grouped.stderr != flat.stderr:
            print("cli-group: FAILED positive path %s" % " ".join(grouped_argv))
            return 1
        if needle not in grouped.stdout:
            print("cli-group: FAILED output for %s missing %r" % (" ".join(grouped_argv), needle))
            return 1
        checks += 1

    # Unknown subcommands fail closed and still show help.
    for group in ("gc", "component"):
        proc = run(cli, [group, "definitely-not-a-subcommand"])
        if proc.returncode != 1 or "unknown %s subcommand" % group not in proc.stderr:
            print("cli-group: FAILED unknown subcommand handling for %s" % group)
            return 1
        checks += 1

    print("cli-group: %d/%d checks passed" % (checks, checks))
    return 0


if __name__ == "__main__":
    sys.exit(main())
