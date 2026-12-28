#!/usr/bin/env python3
"""Verify a release-bundle-v1 pairing record (long-term plan §6.3).

A bundle pairs one Feature Profile with specification text, canonical example
bytes, expected identities, positive and negative vectors, and the cost
baseline. The checker does not re-run the vectors: it verifies that each
referenced file is inside the repository, is a regular non-symlink file, has
the pinned digest, and that the identity, vector and baseline records agree
with each other. Replaying the vectors remains the job of their own scripts.

Usage: python3 script/release_bundle_check.py [--bundle PATH] [--root DIR]

Exit codes: 0 ok, 1 drift/inconsistency, 2 malformed input or missing file.
"""
import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

BUNDLE_SCHEMA = "release-bundle-v1"
IDENTITY_SCHEMA = "identity-manifest-v1"
PROOF_SCHEMA = "proof-vector-pack-v1"
BASELINE_SCHEMA = "cost-baseline-v1"
SHA256 = re.compile(r"[0-9a-f]{64}")
RULE_ID = re.compile(r"[0-9a-f]{16}")
BUNDLE_FIELDS = {
    "schema_version", "profile", "rule_id", "canonical_example",
    "identity", "vectors", "cost_baseline",
}
BUNDLE_OPTIONAL_FIELDS = {"spec"}
IDENTITY_KINDS = {
    "cost_model", "dynamic_cost", "enforcement_policy", "core_abi",
    "feature_profile", "ruleset", "metering_layout",
}
PROOF_FIELDS = {
    "cost_model_id": ("cost_model", "id"),
    "rule_sha256": ("cost_model", "sha256"),
    "ruleset_sha256": ("ruleset", "sha256"),
    "support_profile": ("feature_profile", "id"),
    "support_profile_sha256": ("feature_profile", "sha256"),
    "abi_version": ("core_abi", "id"),
    "abi_sha256": ("core_abi", "sha256"),
}


class CheckError(Exception):
    def __init__(self, message, code=1):
        super().__init__(message)
        self.code = code


def fail(message, code=1):
    raise CheckError(message, code)


def load_json(path, label):
    def unique(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError(f"duplicate key {key}")
            result[key] = value
        return result

    try:
        return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique)
    except FileNotFoundError:
        fail(f"{label} not found: {path}", 2)
    except (OSError, UnicodeError, ValueError) as error:
        fail(f"cannot read {label}: {error}", 2)


def object_field(document, key, label):
    value = document.get(key)
    if not isinstance(value, dict):
        fail(f"{label}.{key} is not an object", 2)
    return value


def string_field(document, key, label):
    value = document.get(key)
    if not isinstance(value, str) or not value:
        fail(f"{label}.{key} is not a non-empty string", 2)
    return value


def digest_field(document, key, label):
    value = string_field(document, key, label)
    if not SHA256.fullmatch(value):
        fail(f"{label}.{key} is not a SHA-256 digest", 2)
    return value


def checked_path(root, relative, expected, label):
    if not isinstance(relative, str) or not relative:
        fail(f"{label}.path is not a non-empty string", 2)
    candidate = Path(relative)
    if candidate.is_absolute() or relative.startswith(("/", "\\")) or ".." in candidate.parts:
        fail(f"{label}.path is not a repository-relative path: {relative}", 2)
    path = root / candidate
    try:
        resolved = path.resolve(strict=True)
    except OSError as error:
        fail(f"{label} cannot be resolved: {error}", 2)
    try:
        resolved.relative_to(root)
    except ValueError:
        fail(f"{label}.path escapes the repository root: {relative}", 2)
    probe = path
    while probe != root and probe != probe.parent:
        if probe.is_symlink():
            fail(f"{label}.path traverses a symlink: {relative}", 2)
        probe = probe.parent
    if not resolved.is_file():
        fail(f"{label} is not a regular file: {relative}", 2)
    actual = hashlib.sha256(resolved.read_bytes()).hexdigest()
    if actual != expected:
        fail(f"{label} digest mismatch: expected {expected}, got {actual}")
    return resolved


def checked_file_spec(root, parent, key, label):
    spec = object_field(parent, key, label)
    path = checked_path(root, string_field(spec, "path", f"{label}.{key}"),
                        digest_field(spec, "sha256", f"{label}.{key}"), f"{label}.{key}")
    return spec, path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle", default="tests/vectors/release/bundle-v1.json")
    parser.add_argument("--root", default=".")
    args = parser.parse_args()
    root = Path(args.root).resolve()
    bundle_path = Path(args.bundle).resolve()
    bundle = load_json(bundle_path, "release bundle")

    if (not isinstance(bundle, dict)
            or not BUNDLE_FIELDS.issubset(bundle)
            or set(bundle) - BUNDLE_FIELDS - BUNDLE_OPTIONAL_FIELDS):
        fail("release bundle fields do not match release-bundle-v1", 2)
    if bundle.get("schema_version") != BUNDLE_SCHEMA:
        fail("unsupported release bundle schema", 2)
    profile = string_field(bundle, "profile", "bundle")
    rule_id = string_field(bundle, "rule_id", "bundle")
    if not RULE_ID.fullmatch(rule_id):
        fail("bundle.rule_id is not a short rule id", 2)

    # Specification text (optional; prose specs may be kept outside the repo).
    if "spec" in bundle:
        _, spec_path = checked_file_spec(root, bundle, "spec", "bundle")
        spec_text = spec_path.read_text(encoding="utf-8")
        if "LFS-1" not in spec_text:
            fail("specification text does not declare LFS-1")

    # Canonical example bytes.
    example = object_field(bundle, "canonical_example", "bundle")
    example_path = checked_path(
        root,
        string_field(example, "path", "bundle.canonical_example"),
        digest_field(example, "sha256", "bundle.canonical_example"),
        "bundle.canonical_example",
    )
    metered_sha = digest_field(example, "metered_sha256", "bundle.canonical_example")
    vector_module = string_field(example, "vector_module", "bundle.canonical_example")

    # Published identity manifest and the expected identities.
    identity = object_field(bundle, "identity", "bundle")
    manifest_spec = object_field(identity, "manifest", "bundle.identity")
    checked_path(root, string_field(manifest_spec, "path", "bundle.identity.manifest"),
                 digest_field(manifest_spec, "sha256", "bundle.identity.manifest"),
                 "bundle.identity.manifest")
    manifest_sha = digest_field(manifest_spec, "manifest_sha256", "bundle.identity.manifest")
    manifest = load_json(
        root / string_field(manifest_spec, "path", "bundle.identity.manifest"),
        "identity manifest",
    )
    if not isinstance(manifest, dict) or manifest.get("schema_version") != IDENTITY_SCHEMA:
        fail("identity manifest has an unsupported schema", 2)
    if manifest.get("manifest_sha256") != manifest_sha:
        fail("identity manifest digest does not match the bundle declaration")
    manifest_entries = {}
    for entry in manifest.get("identities", []):
        if isinstance(entry, dict) and entry.get("kind") in IDENTITY_KINDS:
            manifest_entries[entry["kind"]] = entry
    expected = {}
    items = identity.get("identities")
    if not isinstance(items, list) or not items:
        fail("bundle.identity.identities is not a non-empty array", 2)
    for item in items:
        if not isinstance(item, dict):
            fail("bundle identity entry is not an object", 2)
        kind = string_field(item, "kind", "bundle identity")
        if kind not in IDENTITY_KINDS:
            fail(f"unknown identity kind {kind}", 2)
        if kind in expected:
            fail(f"duplicate identity kind {kind}", 2)
        entry = {
            "kind": kind,
            "id": string_field(item, "id", f"bundle identity {kind}"),
            "sha256": digest_field(item, "sha256", f"bundle identity {kind}"),
        }
        manifest_entry = manifest_entries.get(kind)
        if manifest_entry is None:
            fail(f"identity kind {kind} is missing from the identity manifest")
        if manifest_entry.get("id") != entry["id"]:
            fail(f"identity {kind} id does not match the identity manifest")
        if manifest_entry.get("sha256") != entry["sha256"]:
            fail(f"identity {kind} digest does not match the identity manifest")
        expected[kind] = entry
    if "feature_profile" not in expected:
        fail("bundle does not declare a feature_profile identity")
    if expected["feature_profile"]["id"] != profile:
        fail("bundle.profile does not match the feature_profile identity")
    missing = sorted(IDENTITY_KINDS - set(expected))
    if missing:
        fail("bundle identities are incomplete: " + ", ".join(missing))

    # Vector packs and their selected positive/negative cases.
    vectors = object_field(bundle, "vectors", "bundle")
    packs = vectors.get("packs")
    if not isinstance(packs, list) or not packs:
        fail("bundle.vectors.packs is not a non-empty array", 2)
    seen_cases = set()
    positive_count = 0
    negative_count = 0
    modules = {}
    for index, pack_spec in enumerate(packs):
        if not isinstance(pack_spec, dict):
            fail("vector pack entry is not an object", 2)
        label = f"bundle.vectors.packs[{index}]"
        path = checked_path(root, string_field(pack_spec, "path", label),
                            digest_field(pack_spec, "sha256", label), label)
        pack = load_json(path, "vector pack")
        if not isinstance(pack, dict) or pack.get("schema_version") != PROOF_SCHEMA:
            fail("vector pack has an unsupported schema", 2)
        cases = {}
        for case in pack.get("cases", []):
            if isinstance(case, dict) and isinstance(case.get("name"), str):
                cases[case["name"]] = case
        for group, wanted_result, wanted_exit in (
            ("positive", "verified", 0),
            ("negative", None, None),
        ):
            names = pack_spec.get(group)
            if not isinstance(names, list) or not names:
                fail(f"{label}.{group} is not a non-empty array", 2)
            for name in names:
                if not isinstance(name, str) or not name:
                    fail(f"{label}.{group} contains a non-string case name", 2)
                if name in seen_cases:
                    fail(f"vector case {name} is selected more than once")
                seen_cases.add(name)
                case = cases.get(name)
                if case is None:
                    fail(f"{group} vector case missing: {name}")
                expected_result = case.get("expected", {})
                result = expected_result.get("result")
                code = expected_result.get("exit")
                if group == "positive":
                    if result != wanted_result or code != wanted_exit:
                        fail(f"positive vector is not verified: {name}")
                    positive_count += 1
                else:
                    if result not in ("counterexample", "unknown-format") or not isinstance(code, int) or code == 0:
                        fail(f"negative vector is not a rejection: {name}")
                    negative_count += 1
                artifact = case.get("proof", {}).get("artifact")
                if not isinstance(artifact, dict):
                    fail(f"vector case has no proof artifact: {name}", 2)
                if artifact.get("rule_id") != rule_id:
                    fail(f"vector case {name} rule id does not match the bundle")
                for field, (kind, attribute) in PROOF_FIELDS.items():
                    if kind not in expected:
                        fail(f"bundle does not declare identity kind {kind}", 2)
                    if artifact.get(field) != expected[kind][attribute]:
                        fail(f"vector case {name} {field} does not match the bundle identity")
        pack_modules = pack.get("modules", {})
        if isinstance(pack_modules, dict) and vector_module in pack_modules:
            modules.setdefault(vector_module, []).append(pack_modules[vector_module])
    if len(modules.get(vector_module, [])) != 1:
        fail(f"canonical example module {vector_module} is not present in exactly one vector pack")
    module = modules[vector_module][0]
    if module.get("original", {}).get("sha256") != example.get("sha256"):
        fail("canonical example digest does not match the vector module original")
    if module.get("metered", {}).get("sha256") != metered_sha:
        fail("canonical example metered_sha256 does not match the vector module")

    # Cost baseline identity.
    baseline_spec, baseline_path = checked_file_spec(root, bundle, "cost_baseline", "bundle")
    if string_field(baseline_spec, "rule_id", "bundle.cost_baseline") != rule_id:
        fail("cost baseline rule_id does not match the bundle")
    if digest_field(baseline_spec, "rule_sha256", "bundle.cost_baseline") != expected["cost_model"]["sha256"]:
        fail("cost baseline rule_sha256 does not match the bundle identity")
    baseline = load_json(baseline_path, "cost baseline")
    if not isinstance(baseline, dict) or baseline.get("schema_version") != BASELINE_SCHEMA:
        fail("cost baseline has an unsupported schema", 2)
    if baseline.get("cost_model") != expected["cost_model"]["id"]:
        fail("cost baseline cost_model does not match the bundle identity")
    if baseline.get("rule_id") != rule_id:
        fail("cost baseline rule_id does not match the bundle")
    if baseline.get("rule_sha256") != expected["cost_model"]["sha256"]:
        fail("cost baseline rule_sha256 does not match the bundle identity")

    print("release-bundle: ok")
    print(f"  profile={profile}")
    if "spec" in bundle:
        print(f"  spec={bundle['spec']['path']} sha256={bundle['spec']['sha256']}")
    else:
        print("  spec=omitted")
    print(
        f"  example={example['path']} original={example['sha256']} "
        f"metered={metered_sha} module={vector_module}"
    )
    print(f"  identities={len(expected)} vector_packs={len(packs)} "
          f"positive={positive_count} negative={negative_count}")
    print(
        f"  cost_baseline={bundle['cost_baseline']['path']} "
        f"rule_id={rule_id}"
    )
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except CheckError as error:
        print(f"release-bundle: {error}", file=sys.stderr)
        sys.exit(error.code)
    except (KeyError, TypeError, AttributeError, ValueError) as error:
        print(f"release-bundle: malformed release bundle: {error}", file=sys.stderr)
        sys.exit(2)
