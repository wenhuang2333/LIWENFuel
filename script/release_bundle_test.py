#!/usr/bin/env python3
"""Contract test for the release-bundle-v1 pairing record (long-term plan §6.3).

The real bundle must pass. Mutated copies must fail on digest drift, identity
disagreement, positive/negative vector confusion, path escape and malformed
input. The checker is read-only; every mutation lives in a temporary file.

Usage: python3 script/release_bundle_test.py [--bundle PATH]
"""
import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CHECKER = ROOT / "script/release_bundle_check.py"
SCHEMA = ROOT / "contracts/schemas/release-bundle.schema.json"
CHECKS = 0


def case(label, condition, detail=""):
    global CHECKS
    if not condition:
        raise AssertionError(f"{label}: {detail}" if detail else label)
    CHECKS += 1


def run(bundle):
    return subprocess.run(
        [sys.executable, "-B", str(CHECKER), "--bundle", str(bundle), "--root", str(ROOT)],
        capture_output=True, text=True, check=False,
    )


def mutated(work, name, mutate):
    document = json.loads((ROOT / "tests/vectors/release/bundle-v1.json").read_text(encoding="utf-8"))
    mutate(document)
    path = work / f"{name}.json"
    path.write_text(json.dumps(document, indent=2) + "\n", encoding="utf-8")
    return path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle", default=str(ROOT / "tests/vectors/release/bundle-v1.json"))
    parser.add_argument("--cli", help="ignored; accepted for Gate 4e uniformity")
    args = parser.parse_args()
    bundle = Path(args.bundle).resolve()
    if not bundle.is_file():
        raise SystemExit(f"bundle not found: {bundle}")
    if not CHECKER.is_file():
        raise SystemExit(f"checker not found: {CHECKER}")

    first = run(bundle)
    result = first
    case("real bundle passes", result.returncode == 0, result.stderr)
    for token in (
        "release-bundle: ok",
        "profile=core-mvp.1",
        "identities=7",
        "vector_packs=1",
        "positive=2",
        "negative=6",
        "rule_id=29c4f2e4f979920a",
    ):
        case(f"summary reports {token}", token in result.stdout)
    case(
        "summary reports omitted spec",
        "spec=omitted" in result.stdout,
    )
    case(
        "summary pins the metered example",
        "b6c1149beea9dca6125dcd5f23f44fe2df6c5f2099670043a3051a866ec2f25b" in result.stdout,
    )

    with tempfile.TemporaryDirectory(prefix="liwenfuel-release-bundle-") as directory:
        work = Path(directory)

        def expect(name, mutate, code, needle):
            result = run(mutated(work, name, mutate))
            case(
                f"{name} exits {code}",
                result.returncode == code,
                f"exit={result.returncode} stderr={result.stderr}",
            )
            case(f"{name} explains the failure", needle in result.stderr, result.stderr)

        expect(
            "spec-drift",
            lambda d: d.update(spec={"path": "README.md", "sha256": "0" * 64}),
            1,
            "spec digest mismatch",
        )
        expect(
            "example-drift",
            lambda d: d["canonical_example"].update(sha256="0" * 64),
            1,
            "canonical_example digest mismatch",
        )
        expect(
            "metered-drift",
            lambda d: d["canonical_example"].update(metered_sha256="0" * 64),
            1,
            "metered_sha256 does not match the vector module",
        )
        expect(
            "profile-drift",
            lambda d: d.update(profile="core-mvp.2"),
            1,
            "profile does not match the feature_profile identity",
        )
        expect(
            "identity-drift",
            lambda d: d["identity"]["identities"][0].update(sha256="0" * 64),
            1,
            "identity cost_model digest does not match the identity manifest",
        )
        expect(
            "identity-missing",
            lambda d: d["identity"]["identities"].pop(4),
            1,
            "bundle does not declare a feature_profile identity",
        )
        expect(
            "identity-incomplete",
            lambda d: d["identity"]["identities"].pop(0),
            1,
            "bundle identities are incomplete: cost_model",
        )
        expect(
            "manifest-digest-drift",
            lambda d: d["identity"]["manifest"].update(manifest_sha256="0" * 64),
            1,
            "identity manifest digest does not match the bundle declaration",
        )
        expect(
            "manifest-file-drift",
            lambda d: d["identity"]["manifest"].update(sha256="0" * 64),
            1,
            "bundle.identity.manifest digest mismatch",
        )
        expect(
            "positive-missing",
            lambda d: d["vectors"]["packs"][0]["positive"].append("coverage-absent"),
            1,
            "positive vector case missing: coverage-absent",
        )
        def positive_negative_confusion(document):
            pack = document["vectors"]["packs"][0]
            pack["positive"][0] = "coverage-witness-tampered"
            pack["negative"].remove("coverage-witness-tampered")

        expect(
            "positive-negative-confusion",
            positive_negative_confusion,
            1,
            "positive vector is not verified",
        )

        def negative_positive_confusion(document):
            pack = document["vectors"]["packs"][0]
            pack["positive"].remove("coverage-add-verified")
            pack["negative"][0] = "coverage-add-verified"

        expect(
            "negative-positive-confusion",
            negative_positive_confusion,
            1,
            "negative vector is not a rejection",
        )
        expect(
            "duplicate-case",
            lambda d: d["vectors"]["packs"][0]["negative"].append("coverage-add-verified"),
            1,
            "selected more than once",
        )
        expect(
            "pack-drift",
            lambda d: d["vectors"]["packs"][0].update(sha256="0" * 64),
            1,
            "bundle.vectors.packs[0] digest mismatch",
        )
        expect(
            "baseline-rule-drift",
            lambda d: d["cost_baseline"].update(rule_sha256="0" * 64),
            1,
            "cost baseline rule_sha256 does not match the bundle identity",
        )
        expect(
            "path-escape",
            lambda d: d.update(spec={"path": "../doc/LIWENFuel_远期规划.md", "sha256": "0" * 64}),
            2,
            "not a repository-relative path",
        )
        expect(
            "absolute-path",
            lambda d: d.update(spec={"path": "/etc/hosts", "sha256": "0" * 64}),
            2,
            "not a repository-relative path",
        )
        expect(
            "missing-file",
            lambda d: d.update(spec={"path": "contracts/schemas/absent.schema.json", "sha256": "0" * 64}),
            2,
            "cannot be resolved",
        )
        expect(
            "extra-field",
            lambda d: d.update(extra=True),
            2,
            "fields do not match release-bundle-v1",
        )
        expect(
            "unsupported-schema",
            lambda d: d.update(schema_version="release-bundle-v9"),
            2,
            "unsupported release bundle schema",
        )

        malformed = work / "malformed.json"
        malformed.write_text("{", encoding="utf-8")
        result = run(malformed)
        case("malformed JSON exits 2", result.returncode == 2, result.stderr)
        case("malformed JSON is named", "cannot read release bundle" in result.stderr)

        duplicate = work / "duplicate.json"
        text = (ROOT / "tests/vectors/release/bundle-v1.json").read_text(encoding="utf-8")
        duplicate.write_text(
            text.replace('"profile": "core-mvp.1",', '"profile": "core-mvp.1",\n  "profile": "core-mvp.1",', 1),
            encoding="utf-8",
        )
        result = run(duplicate)
        case("duplicate key exits 2", result.returncode == 2, result.stderr)
        case("duplicate key is named", "duplicate key profile" in result.stderr)

        # A missing vector module in the canonical example pairing.
        def drop_module(document):
            # The checker reads the module list from the pack; rewrite a temporary
            # pack is not possible without also changing the digest, so this uses
            # a bundle whose vector_module name cannot be found.
            document["canonical_example"]["vector_module"] = "coverage-absent"

        expect(
            "module-missing",
            drop_module,
            1,
            "is not present in exactly one vector pack",
        )

        # Schema meta-validation and instance validation when jsonschema exists.
        case("schema file exists", SCHEMA.is_file())
        try:
            from jsonschema import Draft202012Validator
        except ImportError:
            Draft202012Validator = None
        if Draft202012Validator is not None:
            schema = json.loads(SCHEMA.read_text(encoding="utf-8"))
            Draft202012Validator.check_schema(schema)
            document = json.loads(bundle.read_text(encoding="utf-8"))
            errors = list(Draft202012Validator(schema).iter_errors(document))
            case("bundle matches the schema", not errors, str(errors[:1]))

        # Determinism and read-only behavior on a temporary copy.
        copy = work / "readonly.json"
        copy.write_bytes(bundle.read_bytes())
        before = copy.read_bytes()
        second = run(copy)
        case("checker output is deterministic", second.stdout == first.stdout)
        case("checker leaves the bundle unchanged", copy.read_bytes() == before)

    print(f"release-bundle: {CHECKS}/{CHECKS} checks passed")


if __name__ == "__main__":
    main()
