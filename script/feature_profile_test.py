#!/usr/bin/env python3
import argparse
import subprocess
import tempfile
from pathlib import Path


def run(cli, arguments):
    return subprocess.run(
        [str(cli), *arguments], text=True, capture_output=True, timeout=30
    )


def expect_rejection(cli, arguments, code):
    result = run(cli, arguments)
    output = result.stdout + result.stderr
    if result.returncode != 2 or code not in output:
        raise AssertionError(
            f"{arguments}: expected exit 2 with {code}, got {result.returncode}: {output}"
        )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli", default="_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        raise SystemExit(f"CLI not found: {cli}")

    component = b"\x00asm\x0d\x00\x01\x00"
    gc = (
        b"\x00asm\x01\x00\x00\x00"
        b"\x01\x04\x01\x60\x00\x00"
        b"\x03\x02\x01\x00"
        b"\x0a\x07\x01\x05\x00\xfb\x00\x0b\x0b"
    )
    core_v2 = b"\x00asm\x02\x00\x00\x00"
    with tempfile.TemporaryDirectory(prefix="liwenfuel-feature-profile-") as directory:
        root = Path(directory)
        component_path = root / "component.wasm"
        gc_path = root / "gc.wasm"
        core_v2_path = root / "core-v2.wasm"
        metered_path = root / "metered.wasm"
        component_path.write_bytes(component)
        gc_path.write_bytes(gc)
        core_v2_path.write_bytes(core_v2)

        expect_rejection(cli, ["inspect", str(component_path)], "LF-E002 component model")
        expect_rejection(cli, ["bound", str(component_path)], "LF-E002 component model")
        expect_rejection(
            cli,
            ["instrument", str(component_path), "-o", str(metered_path)],
            "LF-E002 component model",
        )
        if metered_path.exists():
            raise AssertionError("rejected component produced an instrumented module")
        expect_rejection(cli, ["inspect", str(gc_path)], "LF-E002")
        expect_rejection(cli, ["inspect", str(core_v2_path)], "LF-E001 unsupported version")

    print(
        "feature-profile: 5 cases passed "
        "(component inspect/bound/instrument, GC rejection, malformed-version control)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
