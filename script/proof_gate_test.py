#!/usr/bin/env python3
"""Proof gate admission contract test (long-term plan §6.2).

Builds a Coverage Proof and a Bound Proof, derives policies from the proof
artifact identities, and checks that proof-gate admits only a verified proof
whose identities match the policy. Negative controls cover identity drift,
format drift, tampered proofs, swapped artifacts, proposition mismatch and
malformed policies.

Usage: python3 script/proof_gate_test.py [--cli PATH]
"""
import argparse
import copy
import json
import subprocess
import tempfile
from pathlib import Path

try:
    import jsonschema
except ImportError:  # recorded as a skip; the gate checks still run
    jsonschema = None

ROOT = Path(__file__).resolve().parent.parent
CASES = 0
COMMON = [
    "cost_model_id",
    "rule_id",
    "rule_sha256",
    "ruleset_sha256",
    "support_profile",
    "support_profile_sha256",
    "abi_version",
    "abi_sha256",
]


def schema_validator(name):
    if jsonschema is None:
        return None
    schema = json.loads((ROOT / "contracts/schemas" / name).read_text())
    jsonschema.Draft202012Validator.check_schema(schema)
    return jsonschema.Draft202012Validator(schema)


def validate(validator, value, label):
    if validator is None:
        return
    errors = sorted(validator.iter_errors(value), key=lambda e: list(e.path))
    if errors:
        detail = "\n".join(f"  {list(e.path)}: {e.message}" for e in errors[:5])
        raise AssertionError(f"{label} violates its schema:\n{detail}")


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


def section(sid, payload):
    return bytes([sid]) + uleb(len(payload)) + payload


def vec(items):
    return uleb(len(items)) + b"".join(items)


def name(s):
    raw = s.encode()
    return uleb(len(raw)) + raw


def module(func_types, exports, bodies, memory=False):
    types = section(
        1,
        vec(
            [
                bytes([0x60, len(params), *params, len(results), *results])
                for params, results in func_types
            ]
        ),
    )
    funcs = section(3, vec([bytes([0x00]) for _ in bodies]))
    mem = section(5, bytes([0x01, 0x00, 0x01])) if memory else b""
    exps = section(
        7,
        vec([name(n) + bytes([0x00]) + uleb(index) for n, index in exports]),
    )
    code = section(10, vec([uleb(len(b)) + b for b in bodies]))
    return b"\0asm\x01\0\0\0" + types + funcs + mem + exps + code


def add_module():
    # run() -> i32 { 1 + 2 }
    return module(
        [([], [0x7F])],
        [("run", 0)],
        [bytes([0x00, 0x41, 0x01, 0x41, 0x02, 0x6A, 0x0B])],
    )


def countdown_module():
    # run(n: i32) -> i32 { while (n != 0) { drop 7; n -= 1 }; n }
    return module(
        [([0x7F], [0x7F])],
        [("run", 0)],
        [
            bytes(
                [
                    0x00,
                    0x02,
                    0x40,
                    0x03,
                    0x40,
                    0x20,
                    0x00,
                    0x45,
                    0x0D,
                    0x01,
                    0x41,
                    0x07,
                    0x1A,
                    0x20,
                    0x00,
                    0x41,
                    0x01,
                    0x6B,
                    0x21,
                    0x00,
                    0x0C,
                    0x00,
                    0x0B,
                    0x0B,
                    0x20,
                    0x00,
                    0x0B,
                ]
            )
        ],
    )


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def policy(proposition, fmt, artifact):
    identities = {key: artifact[key] for key in COMMON}
    if proposition == "coverage":
        identities.update(
            {
                "enforcement": artifact["enforcement"],
                "policy": artifact["policy"],
                "emit": artifact["emit"],
            }
        )
    return {
        "schema_version": "proof-gate-policy-v1",
        "proposition": proposition,
        "accepted_formats": [fmt],
        "required_identities": identities,
    }


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2) + "\n")
    return path


def main():
    global CASES
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")

    policy_validator = schema_validator("proof-gate-policy.schema.json")
    report_validator = schema_validator("proof-gate-report.schema.json")
    error_validator = schema_validator("proof-gate-error.schema.json")

    def case(label, condition):
        global CASES
        if not condition:
            raise AssertionError(label)
        CASES += 1

    def gate(policy_path, proof_path, *modules):
        rc, out, err = run(
            cli, "proof-gate", policy_path, proof_path, *modules, "--json"
        )
        try:
            document = json.loads(out)
        except json.JSONDecodeError as exc:
            raise AssertionError(
                f"proof-gate did not emit JSON: {exc}\n{out}{err}"
            )
        return rc, document

    with tempfile.TemporaryDirectory(prefix="liwenfuel-gate-") as directory:
        work = Path(directory)

        original = work / "add.wasm"
        original.write_bytes(add_module())
        metered = work / "add.metered.wasm"
        rc, out, err = run(cli, "instrument", original, "-o", metered)
        case("coverage fixture instruments", rc == 0)
        proof_path = work / "coverage.json"
        rc, out, err = run(cli, "prove", original, metered, "-o", proof_path)
        case("coverage proof is emitted", rc == 0 and proof_path.exists())
        coverage = json.loads(proof_path.read_text())
        coverage_policy = write_json(
            work / "policy-coverage.json",
            policy("coverage", "coverage-v1", coverage["artifact"]),
        )
        validate(policy_validator, json.loads(coverage_policy.read_text()), "coverage policy")

        rc, report = gate(coverage_policy, proof_path, original, metered)
        case("coverage policy admits a verified proof", rc == 0)
        validate(report_validator, report, "coverage admitted report")
        case("coverage decision is admitted", report["decision"] == "admitted")
        case("coverage check is verified", report["check_result"] == "verified")
        case(
            "coverage proof digest is echoed",
            report["proof_sha256"] == coverage["proof_sha256"],
        )
        case(
            "all three gate checks pass",
            [check["status"] for check in report["checks"]] == ["pass", "pass", "pass"],
        )
        case("coverage report has no mismatches", report["mismatches"] == [])
        case("policy digest is present", len(report["policy_sha256"]) == 64)
        case(
            "coverage artifact echo carries glue strategy",
            report["artifact"]["enforcement"] == coverage["artifact"]["enforcement"]
            and report["artifact"]["emit"] == coverage["artifact"]["emit"],
        )
        case(
            "coverage report echoes the independent checker checks",
            report["proof_checks"]
            == ["PB-101", "PB-102", "PB-103", "PB-104", "PB-105", "PB-106"],
        )
        case(
            "coverage report echoes the checker assumption set",
            report["assumptions"] == coverage["checker"]["assumptions"],
        )

        rc2, report2 = gate(coverage_policy, proof_path, original, metered)
        case(
            "gate decision is deterministic",
            rc2 == 0 and report2["proof_sha256"] == report["proof_sha256"],
        )
        out_file = work / "gate-report.json"
        rc, out, err = run(
            cli,
            "proof-gate",
            coverage_policy,
            proof_path,
            original,
            metered,
            "-o",
            out_file,
        )
        case("gate report file is written", rc == 0 and out_file.exists())
        validate(report_validator, json.loads(out_file.read_text()), "gate report file")

        # Bound proof and its policy.
        bound_original = work / "countdown.wasm"
        bound_original.write_bytes(countdown_module())
        bound_proof = work / "bound.json"
        rc, out, err = run(
            cli,
            "prove-bound",
            bound_original,
            "--export",
            "run",
            "--param",
            "0:0:100",
            "-o",
            bound_proof,
        )
        case("bound proof is emitted", rc == 0 and bound_proof.exists())
        bound = json.loads(bound_proof.read_text())
        bound_policy = write_json(
            work / "policy-bound.json",
            policy("bound", "bound-v1", bound["artifact"]),
        )
        validate(policy_validator, json.loads(bound_policy.read_text()), "bound policy")
        rc, report = gate(bound_policy, bound_proof, bound_original)
        case("bound policy admits a verified proof", rc == 0)
        validate(report_validator, report, "bound admitted report")
        case("bound decision is admitted", report["decision"] == "admitted")
        case(
            "bound artifact echo leaves coverage-only fields null",
            report["artifact"]["enforcement"] is None
            and report["artifact"]["policy"] is None
            and report["artifact"]["emit"] is None,
        )
        case(
            "bound report echoes the independent checker checks",
            report["proof_checks"]
            == ["PB-201", "PB-202", "PB-203", "PB-204", "PB-205", "PB-206"],
        )
        case(
            "bound report echoes the checker assumption set",
            report["assumptions"] == bound["checker"]["assumptions"],
        )

        # Negative: identity drift.
        wrong_rule = copy.deepcopy(json.loads(coverage_policy.read_text()))
        wrong_rule["required_identities"]["rule_sha256"] = "0" * 64
        wrong_rule_path = write_json(work / "policy-wrong-rule.json", wrong_rule)
        rc, report = gate(wrong_rule_path, proof_path, original, metered)
        case("rule identity drift is rejected", rc == 3)
        validate(report_validator, report, "rule drift report")
        case("rule drift decision is rejected", report["decision"] == "rejected")
        case(
            "rule drift fails the identity check",
            any(c["id"] == "PG-403" and c["status"] == "fail" for c in report["checks"]),
        )
        case(
            "rule drift names the field",
            [m["field"] for m in report["mismatches"]] == ["rule_sha256"]
            and report["mismatches"][0]["actual"] == coverage["artifact"]["rule_sha256"],
        )

        wrong_profile = copy.deepcopy(json.loads(coverage_policy.read_text()))
        wrong_profile["required_identities"]["support_profile_sha256"] = "2" * 64
        wrong_profile_path = write_json(work / "policy-wrong-profile.json", wrong_profile)
        rc, report = gate(wrong_profile_path, proof_path, original, metered)
        case("profile identity drift is rejected", rc == 3)
        case(
            "profile drift names the field",
            [m["field"] for m in report["mismatches"]] == ["support_profile_sha256"],
        )

        # Negative: format drift.
        wrong_format = copy.deepcopy(json.loads(coverage_policy.read_text()))
        wrong_format["accepted_formats"] = ["coverage-v2"]
        wrong_format_path = write_json(work / "policy-wrong-format.json", wrong_format)
        rc, report = gate(wrong_format_path, proof_path, original, metered)
        case("format drift is rejected", rc == 3)
        case(
            "format drift fails PG-401",
            any(c["id"] == "PG-401" and c["status"] == "fail" for c in report["checks"]),
        )

        # Negative: tampered proof and swapped artifact.
        tampered = copy.deepcopy(coverage)
        tampered["proof_sha256"] = "f" * 64
        tampered_path = write_json(work / "coverage-tampered.json", tampered)
        rc, report = gate(coverage_policy, tampered_path, original, metered)
        case("tampered proof is rejected", rc == 3)
        validate(report_validator, report, "tampered proof report")
        case(
            "tampered proof is a counterexample",
            report["check_result"] == "counterexample",
        )
        case(
            "tampered proof fails PG-402",
            any(c["id"] == "PG-402" and c["status"] == "fail" for c in report["checks"]),
        )
        case(
            "tampered proof reports the checks passed before PR-106",
            report["proof_checks"]
            == ["PB-101", "PB-102", "PB-103", "PB-104", "PB-105"],
        )

        rc, report = gate(coverage_policy, proof_path, bound_original, metered)
        case("swapped original is rejected", rc == 3)
        case(
            "swapped original is a counterexample",
            report["check_result"] == "counterexample",
        )

        unsupported = copy.deepcopy(coverage)
        unsupported["format"] = "coverage-v2"
        unsupported_path = write_json(work / "coverage-format-v2.json", unsupported)
        rc, report = gate(coverage_policy, unsupported_path, original, metered)
        case("unsupported proof format is rejected", rc == 6)
        validate(report_validator, report, "unsupported format report")
        case(
            "unsupported proof format is unknown-format",
            report["check_result"] == "unknown-format" and report["format"] is None,
        )

        # Negative: malformed proof and proposition mismatch.
        malformed_proof = work / "proof-broken.json"
        malformed_proof.write_text("{not json")
        rc, report = gate(coverage_policy, malformed_proof, original, metered)
        case("malformed proof is rejected", rc == 2)
        validate(report_validator, report, "malformed proof report")
        case("malformed proof result is reported", report["check_result"] == "malformed")
        case("malformed proof has no artifact", report["artifact"] is None)
        case(
            "malformed proof reports no passed checks and the checker assumptions",
            report["proof_checks"] == []
            and report["assumptions"] == coverage["checker"]["assumptions"],
        )

        rc, report = gate(bound_policy, proof_path, original)
        case("coverage proof under a bound policy is rejected", rc == 2)
        case(
            "proposition mismatch is not admitted",
            report["decision"] == "rejected" and report["format"] is None,
        )

        # Negative: bound format and expression drift.
        bound_format = copy.deepcopy(json.loads(bound_policy.read_text()))
        bound_format["accepted_formats"] = ["bound-v2"]
        bound_format_path = write_json(work / "policy-bound-format.json", bound_format)
        rc, report = gate(bound_format_path, bound_proof, bound_original)
        case("bound format drift is rejected", rc == 3)
        case(
            "bound format drift fails PG-401",
            any(c["id"] == "PG-401" and c["status"] == "fail" for c in report["checks"]),
        )

        bound_tampered = copy.deepcopy(bound)
        bound_tampered["claim"]["expression_hash"] = "3" * 64
        bound_tampered_path = write_json(work / "bound-tampered.json", bound_tampered)
        rc, report = gate(bound_policy, bound_tampered_path, bound_original)
        case("tampered bound proof is rejected", rc == 3)
        case(
            "tampered bound proof is a counterexample",
            report["check_result"] == "counterexample",
        )

        # Negative: policy-level failures.
        broken_policy = work / "policy-broken.json"
        broken_policy.write_text("{not json")
        rc, out, err = run(
            cli, "proof-gate", broken_policy, proof_path, original, metered, "--json"
        )
        case("malformed policy is rejected", rc == 2)
        validate(error_validator, json.loads(out), "malformed policy error")

        unknown_policy = copy.deepcopy(json.loads(coverage_policy.read_text()))
        unknown_policy["schema_version"] = "proof-gate-policy-v2"
        unknown_policy_path = write_json(work / "policy-schema-v2.json", unknown_policy)
        rc, out, err = run(
            cli, "proof-gate", unknown_policy_path, proof_path, original, metered, "--json"
        )
        case("unknown policy schema is unknown-format", rc == 6)
        validate(error_validator, json.loads(out), "unknown policy schema error")

        missing_policy = copy.deepcopy(json.loads(coverage_policy.read_text()))
        del missing_policy["required_identities"]["emit"]
        missing_policy_path = write_json(work / "policy-missing-emit.json", missing_policy)
        rc, out, err = run(
            cli, "proof-gate", missing_policy_path, proof_path, original, metered, "--json"
        )
        case("missing policy identity is malformed", rc == 2)
        validate(error_validator, json.loads(out), "missing identity error")

        rc, out, err = run(
            cli, "proof-gate", coverage_policy, proof_path, original, "--json"
        )
        case("coverage gate without metered module is malformed", rc == 2)
        validate(error_validator, json.loads(out), "missing metered error")

        empty_formats = copy.deepcopy(json.loads(coverage_policy.read_text()))
        empty_formats["accepted_formats"] = []
        empty_formats_path = write_json(work / "policy-no-format.json", empty_formats)
        rc, out, err = run(
            cli, "proof-gate", empty_formats_path, proof_path, original, metered, "--json"
        )
        case("empty accepted formats is malformed", rc == 2)
        validate(error_validator, json.loads(out), "empty formats error")

        print(f"proof-gate: {CASES} cases passed (admission and rejection controls)")


if __name__ == "__main__":
    main()
