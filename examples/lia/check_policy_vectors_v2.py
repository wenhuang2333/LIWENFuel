#!/usr/bin/env python3
"""Replay examples/lia/policy-vectors-v2.json against a LIWENFuel CLI.

Every vector embeds its Wasm module (base64) and the policy-v1 document it is
checked against. The checker decodes the module, runs `govern` or `bound --v2`,
and compares the exit status and the named JSON fields with the recorded
expectation.

Usage:
    python3 examples/lia/check_policy_vectors_v2.py --cli /path/to/liwenfuel

Exit status: 0 when every case matches, 1 otherwise.
"""

import argparse
import base64
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

EXPECTED_SCHEMA = "lia-policy-vectors-v2"
EXPECTED_POLICY_SCHEMA = "policy-v1"


class CaseError(Exception):
    pass


def load_vectors(path):
    document = json.loads(path.read_text(encoding="utf-8"))
    if document.get("schema_version") != EXPECTED_SCHEMA:
        raise CaseError(f"unsupported vector schema: {document.get('schema_version')!r}")
    if document.get("policy_schema_version") != EXPECTED_POLICY_SCHEMA:
        raise CaseError("vectors do not declare policy-v1")
    vectors = document.get("vectors")
    if not isinstance(vectors, list) or not vectors:
        raise CaseError("vectors must be a non-empty array")
    return document


def decode_module(module, directory, tag):
    data = base64.b64decode(module["wasm_base64"], validate=True)
    if len(data) != module["bytes"]:
        raise CaseError(f"{tag}: decoded size {len(data)} != declared {module['bytes']}")
    path = directory / f"{tag}.wasm"
    path.write_bytes(data)
    return path


def run_case(cli, case, module, policy, directory, tag):
    module_path = decode_module(module, directory, tag)
    policy_path = directory / f"{tag}.policy.json"
    policy_path.write_text(json.dumps(policy, sort_keys=True) + "\n", encoding="utf-8")
    export = case["export"]
    expect = case["expect"]
    if case["command"] == "govern":
        governed = directory / f"{tag}.governed.wasm"
        witness = directory / f"{tag}.witness.json"
        arguments = [cli, "govern", str(module_path), "-o", str(governed),
                     "--witness", str(witness), "--policy", str(policy_path), "--json"]
    elif case["command"] == "bound":
        arguments = [cli, "bound", str(module_path), "--v2", "--export", export]
        for param in case.get("params", []):
            arguments += ["--param", param]
        arguments.append("--json")
    else:
        raise CaseError(f"{tag}: unknown command {case['command']!r}")

    result = subprocess.run(arguments, capture_output=True, text=True)
    if result.returncode != expect["exit_code"]:
        raise CaseError(
            f"{tag}: exit {result.returncode} != expected {expect['exit_code']}; "
            f"stderr={result.stderr.strip()!r}"
        )
    for needle in expect.get("stderr_contains", []):
        if needle not in result.stderr:
            raise CaseError(f"{tag}: stderr does not contain {needle!r}: {result.stderr.strip()!r}")
    if result.returncode != 0:
        return
    try:
        report = json.loads(result.stdout)
    except ValueError as error:
        raise CaseError(f"{tag}: stdout is not JSON: {error}") from error
    if case["command"] == "govern":
        passes = report.get("enabled_passes") or []
        for needle in expect.get("enabled_passes_contains", []):
            if needle not in passes:
                raise CaseError(f"{tag}: enabled_passes {passes} lacks {needle!r}")
    else:
        for key in ("status", "fuel_poly", "fuel_upper", "max_depth"):
            if key in expect and report.get(key) != expect[key]:
                raise CaseError(f"{tag}: {key} {report.get(key)!r} != {expect[key]!r}")
        reason = (report.get("explanation") or {}).get("reason_code")
        if "explanation_reason_code" in expect and reason != expect["explanation_reason_code"]:
            raise CaseError(
                f"{tag}: reason {reason!r} != {expect['explanation_reason_code']!r}"
            )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--vectors", default=os.environ.get(
        "LIWENFUEL_POLICY_VECTORS", "examples/lia/policy-vectors-v2.json"))
    parser.add_argument("--cli", default=os.environ.get("LIWENFUEL_BIN", "liwenfuel"))
    arguments = parser.parse_args()
    cli = arguments.cli
    if not Path(cli).is_file() and not any(
        (Path(directory) / cli).is_file() for directory in os.environ.get("PATH", "").split(os.pathsep)
    ):
        print(f"policy-vectors-v2: CLI not found: {cli}", file=sys.stderr)
        return 1
    try:
        document = load_vectors(Path(arguments.vectors))
    except (OSError, ValueError, CaseError) as error:
        print(f"policy-vectors-v2: {error}", file=sys.stderr)
        return 1

    cases = 0
    failures = 0
    with tempfile.TemporaryDirectory(prefix="lia-policy-vectors-") as directory_name:
        directory = Path(directory_name)
        for vector in document["vectors"]:
            families = [
                (vector.get("policy"), vector.get("module"), vector.get("cases") or []),
                (
                    vector.get("companion_policy") or vector.get("policy"),
                    vector.get("companion_module") or vector.get("module"),
                    vector.get("companion_cases") or [],
                ),
            ]
            for policy, module, family_cases in families:
                if not family_cases:
                    continue
                if not isinstance(policy, dict) or not isinstance(module, dict):
                    print(f"policy-vectors-v2: {vector.get('id')}: incomplete family", file=sys.stderr)
                    failures += 1
                    continue
                for case in family_cases:
                    cases += 1
                    tag = f"{vector['id']}.{case['name']}"
                    try:
                        run_case(cli, case, module, policy, directory, tag)
                        print(f"PASS {tag}")
                    except (CaseError, KeyError, OSError, ValueError) as error:
                        failures += 1
                        print(f"FAIL {error}", file=sys.stderr)
    print(f"policy-vectors-v2: {cases - failures}/{cases} cases passed")
    return 0 if failures == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
