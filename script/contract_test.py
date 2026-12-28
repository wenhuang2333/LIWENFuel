#!/usr/bin/env python3
"""C0 contract identity contract test.

Feeds canonical WIT contract descriptions to `liwenfuel contract-id`. Positive
cases require input-order and whitespace invariance; negative cases change a
semantic field, duplicate a name, add an unknown field, use an unknown
canonicalization, or exceed input limits.

Usage: python3 script/contract_test.py [--cli PATH]
"""
import argparse
import copy
import json
import subprocess
import tempfile
from pathlib import Path

try:
    import jsonschema
except ImportError:
    jsonschema = None


def schema_validator(name):
    if jsonschema is None:
        return None
    root = Path(__file__).resolve().parent.parent
    schema = json.loads((root / "contracts/schemas" / name).read_text())
    jsonschema.Draft202012Validator.check_schema(schema)
    return jsonschema.Draft202012Validator(schema)


def validate(validator, value, label):
    if validator is None:
        return
    errors = sorted(validator.iter_errors(value), key=lambda e: list(e.path))
    if errors:
        detail = "\n".join(f"  {list(e.path)}: {e.message}" for e in errors[:5])
        raise AssertionError(f"{label} violates its schema:\n{detail}")


def base_contract():
    return {
        "schema_version": "contract-description-v1",
        "canonicalization": "wit-canonical-v1",
        "package": {"namespace": "acme", "name": "demo", "version": "1.0.0"},
        "types": [
            {"name": "point", "definition": "record { x: u32, y: u32 }"},
            {"name": "color", "definition": "enum { red, green, blue }"},
        ],
        "dependencies": [
            {"name": "dep:a", "contract_sha256": "1" * 64},
            {"name": "dep:b", "contract_sha256": "2" * 64},
        ],
        "worlds": [
            {
                "name": "demo",
                "imports": [{"name": "log", "signature": "(string) -> ()"}],
                "exports": [
                    {"name": "run", "signature": "(u32) -> u32"},
                    {"name": "reset", "signature": "() -> ()"},
                ],
            },
            {
                "name": "admin",
                "imports": [],
                "exports": [{"name": "status", "signature": "() -> u32"}],
            },
        ],
    }


def run(cli, argv):
    return subprocess.run(
        [str(cli), *argv], text=True, capture_output=True, timeout=60
    )


def write(work, name, value):
    path = work / name
    path.write_text(json.dumps(value, indent=2) + "\n")
    return path


def contract_id(cli, path):
    result = run(cli, ["contract-id", str(path), "--json"])
    if result.returncode != 0:
        raise AssertionError(
            f"{path.name}: expected exit 0, got {result.returncode}\n"
            f"{result.stdout}{result.stderr}"
        )
    try:
        report = json.loads(result.stdout)
    except json.JSONDecodeError as exc:
        raise AssertionError(
            f"{path.name}: contract-id did not emit JSON: {exc}\n{result.stdout}"
        )
    return report


def main():
    description_validator = schema_validator("contract-description.schema.json")
    report_validator = schema_validator("contract-report.schema.json")
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli", default="_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        raise SystemExit(f"CLI not found: {cli}")

    cases = 0
    with tempfile.TemporaryDirectory(prefix="liwenfuel-contract-") as directory:
        work = Path(directory)
        base = base_contract()
        validate(description_validator, base, "base contract description")
        base_path = write(work, "base.json", base)
        base_report = contract_id(cli, base_path)
        validate(report_validator, base_report, "base contract report")
        if "rule_sha256" in base_report or "rule_sha256" in base:
            raise AssertionError("contract identity must not carry the Core rule identity")
        cases += 1

        reordered = copy.deepcopy(base)
        reordered["types"].reverse()
        reordered["dependencies"].reverse()
        reordered["worlds"].reverse()
        for world in reordered["worlds"]:
            world["exports"].reverse()
            world["imports"].reverse()
        reordered_path = write(work, "reordered.json", reordered)
        validate(description_validator, reordered, "reordered contract")
        if contract_id(cli, reordered_path)["contract_sha256"] != base_report["contract_sha256"]:
            raise AssertionError("input array order changed the contract identity")
        cases += 1

        compact = work / "compact.json"
        compact.write_text(json.dumps(base, separators=(",", ":")))
        if contract_id(cli, compact)["contract_sha256"] != base_report["contract_sha256"]:
            raise AssertionError("JSON whitespace changed the contract identity")
        cases += 1

        changed = copy.deepcopy(base)
        changed["worlds"][0]["exports"][0]["signature"] = "(u64) -> u64"
        changed_path = write(work, "changed-signature.json", changed)
        if contract_id(cli, changed_path)["contract_sha256"] == base_report["contract_sha256"]:
            raise AssertionError("changed export signature kept the same identity")
        cases += 1

        changed = copy.deepcopy(base)
        changed["types"][0]["definition"] = "record { x: u64, y: u64 }"
        changed_path = write(work, "changed-type.json", changed)
        if contract_id(cli, changed_path)["contract_sha256"] == base_report["contract_sha256"]:
            raise AssertionError("changed type definition kept the same identity")
        cases += 1

        changed = copy.deepcopy(base)
        changed["dependencies"][0]["contract_sha256"] = "3" * 64
        changed_path = write(work, "changed-dependency.json", changed)
        if contract_id(cli, changed_path)["contract_sha256"] == base_report["contract_sha256"]:
            raise AssertionError("changed dependency kept the same identity")
        cases += 1

        changed = copy.deepcopy(base)
        changed["package"]["version"] = "2.0.0"
        changed_path = write(work, "changed-package.json", changed)
        if contract_id(cli, changed_path)["contract_sha256"] == base_report["contract_sha256"]:
            raise AssertionError("changed package version kept the same identity")
        cases += 1

        duplicate = copy.deepcopy(base)
        duplicate["worlds"][0]["exports"][1]["name"] = "run"
        duplicate_path = write(work, "duplicate.json", duplicate)
        result = run(cli, ["contract-id", str(duplicate_path)])
        if result.returncode != 2:
            raise AssertionError(f"duplicate export: expected 2, got {result.returncode}")
        cases += 1

        unknown = copy.deepcopy(base)
        unknown["extra"] = True
        unknown_path = write(work, "unknown-field.json", unknown)
        result = run(cli, ["contract-id", str(unknown_path)])
        if result.returncode != 2:
            raise AssertionError(f"unknown field: expected 2, got {result.returncode}")
        cases += 1

        unsupported = copy.deepcopy(base)
        unsupported["canonicalization"] = "wit-canonical-v2"
        unsupported_path = write(work, "unsupported.json", unsupported)
        result = run(cli, ["contract-id", str(unsupported_path)])
        if result.returncode != 6:
            raise AssertionError(
                f"unknown canonicalization: expected 6, got {result.returncode}"
            )
        cases += 1

        malformed = work / "malformed.json"
        malformed.write_text('{"schema_version": "contract-description-v1"')
        result = run(cli, ["contract-id", str(malformed)])
        if result.returncode != 2:
            raise AssertionError(f"malformed JSON: expected 2, got {result.returncode}")
        cases += 1

        huge = copy.deepcopy(base)
        huge["types"] = [
            {"name": f"t{index}", "definition": "u32"} for index in range(10001)
        ]
        huge_path = write(work, "too-many-types.json", huge)
        result = run(cli, ["contract-id", str(huge_path)])
        if result.returncode != 7:
            raise AssertionError(f"resource limit: expected 7, got {result.returncode}")
        cases += 1

    print(f"contract: {cases} cases passed (identity and rejection controls)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
