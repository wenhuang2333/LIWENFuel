"""Exercise component-check against the five composition counterexamples.

Builds small version 13 / layer 1 components with independent bytes and asks
the CLI to localize each change:

- replaced inner core module        -> core_modules[0].sha256
- rewritten wiring / alias name     -> aliases[0].name
- rewritten export name             -> exports[0].name
- changed string-encoding option    -> canons[0].options
- removed post-return               -> canons[0].options
- added nested component bytes      -> nested_component_digests

Usage: python3 script/component_check_test.py [--cli PATH]
Exit: 0 all cases pass; 1 mismatch; 77 CLI missing.
"""
import argparse
import json
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

HEADER = bytes.fromhex("0061736d0d000100")
CORE_MODULE = bytes.fromhex("01080061736d01000000")
CORE_MODULE_REPLACED = bytes.fromhex("01090061736d0100000000")
CORE_INSTANCE = bytes.fromhex("020401000000")


def alias(name: bytes) -> bytes:
    payload = bytes([1, 0, 0, 1, 0, len(name)]) + name
    return bytes([0x06, len(payload)]) + payload


def canon(options: bytes) -> bytes:
    payload = bytes([1, 0x00, 0x00, 0x00]) + options + bytes([0x00])
    return bytes([0x08, len(payload)]) + payload


def export(name: bytes) -> bytes:
    body = bytes([0, len(name)]) + name + bytes([1, 0, 0])
    payload = bytes([1]) + body
    return bytes([0x0B, len(payload)]) + payload


def component(module=CORE_MODULE, alias_name=b"add3",
              options=bytes([1, 0x00]), export_name=b"add3",
              nested=b""):
    return b"".join([
        HEADER, module, CORE_INSTANCE, alias(alias_name), canon(options),
        export(export_name), nested,
    ])


NESTED = bytes([0x04, 0x03, 0x00, 0x61, 0x73])

BASE = component()

CASES = [
    ("inner-module-replaced", BASE, component(module=CORE_MODULE_REPLACED),
     "core_modules[0].sha256"),
    ("wiring-aliased-renamed", BASE, component(alias_name=b"mul3"),
     "aliases[0].name: add3 -> mul3"),
    ("export-renamed", BASE, component(export_name=b"mul3"),
     "exports[0].name: add3 -> mul3"),
    ("string-encoding-changed", BASE, component(options=bytes([1, 0x01])),
     "canons[0].options: utf8 -> utf16"),
    ("post-return-removed", component(options=bytes([2, 0x00, 0x05, 0x01])),
     BASE, "canons[0].options: utf8 post-return=1 -> utf8"),
    ("nested-component-added", BASE, component(nested=NESTED),
     "nested_component_digests.length: 0 -> 1"),
]


def run(cli, expected, actual):
    proc = subprocess.run(
        [str(cli), "component-check", str(expected), str(actual), "--json"],
        capture_output=True, text=True, check=False,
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
    if not cli.is_file():
        return 77

    checks = []
    with tempfile.TemporaryDirectory(prefix="component-check-") as tmp:
        work = Path(tmp)
        expected = work / "expected.component.wasm"
        expected.write_bytes(component())

        rc, out, err = run(cli, expected, expected)
        checks.append(("identical", rc == 0, f"rc={rc} stderr={err.strip()}"))
        if out.strip():
            report = json.loads(out)
            checks.append(("identical-status", report.get("status") == "identical",
                           str(report.get("status"))))
            checks.append(("identical-empty",
                           report.get("differences") == [],
                           str(report.get("differences"))))
        else:
            checks.append(("identical-status", False, "no json"))

        for name, expected_bytes, actual_bytes, needle in CASES:
            case_expected = work / f"{name}.expected.component.wasm"
            case_expected.write_bytes(expected_bytes)
            actual = work / f"{name}.component.wasm"
            actual.write_bytes(actual_bytes)
            rc, out, err = run(cli, case_expected, actual)
            checks.append((name + "-rc", rc == 3, f"rc={rc} stderr={err.strip()}"))
            paths = []
            if out.strip():
                report = json.loads(out)
                paths = report.get("differences", [])
                checks.append((name + "-status",
                               report.get("status") == "changed",
                               str(report.get("status"))))
            checks.append((name + "-path",
                           any(needle in item for item in paths),
                           " | ".join(paths)[:240]))

    failures = [item for item in checks if not item[1]]
    for name, ok, detail in checks:
        print(f"  {'ok' if ok else 'FAIL'} {name}: {detail}")
    if failures:
        print(f"component-check: {len(checks) - len(failures)}/{len(checks)} "
              f"cases passed")
        return 1
    print(f"component-check: {len(checks)}/{len(checks)} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
